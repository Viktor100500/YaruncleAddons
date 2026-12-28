"""Personal, complete MO2 helmet build. Never publish the output directory."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

import build_heads as heads
import helmet_inventory
import package


def canonical(value):
    value = value.strip().strip('"').replace('\\', '/').lower()
    if value.endswith('.ogf'):
        value = value[:-4]
    if '..' in value.split('/') or value.startswith('/') or ':' in value:
        raise ValueError('Unsafe visual: ' + value)
    return value


def insensitive(root, relative, directories=None):
    """Resolve Windows asset names on Linux; ambiguous case is an error."""
    path = Path(root)
    for part in relative.replace('\\', '/').split('/'):
        if not path.is_dir():
            return None
        if directories is None:
            matches = [p for p in path.iterdir() if p.name.casefold() == part.casefold()]
        else:
            if path not in directories:
                entries = {}
                for entry in path.iterdir():
                    entries.setdefault(entry.name.casefold(), []).append(entry)
                directories[path] = entries
            matches = directories[path].get(part.casefold(), [])
        if len(matches) > 1:
            raise ValueError('Ambiguous case: ' + str(path / part))
        if not matches:
            return None
        path = matches[0]
    return path if path.is_file() else None


class Sources:
    def __init__(self, mo2, profile, base, extracted=()):
        names = [s[1:] for s in (Path(mo2) / 'profiles' / profile / 'modlist.txt').read_text(encoding='utf-8-sig').splitlines() if s.startswith('+')]
        # MO2 writes highest priority first; overwrite is above all mods.
        self.roots = [Path(mo2) / 'overwrite' / 'gamedata']
        self.roots += [Path(mo2) / 'mods' / n / 'gamedata' for n in names]
        self.roots += [Path(base)]
        self.fallback = list(map(Path, extracted))
        self.used = {}
        self.resolved = {}
        self.directories = {}
        self.config_roots = []
        self.unpack = None

    def find(self, visual):
        visual = canonical(visual)
        if visual in self.resolved:
            return self.resolved[visual]
        relative = 'meshes/' + visual + '.ogf'
        for kind, roots in [('active', self.roots), ('archive', self.fallback)]:
            for root in roots:
                p = insensitive(root, relative, self.directories)
                if p:
                    self.used[canonical(visual)] = {'kind': kind, 'path': str(p), 'sha256': hashlib.sha256(p.read_bytes()).hexdigest()}
                    self.resolved[visual] = str(p)
                    return str(p)
        if self.unpack:
            unpack, self.unpack = self.unpack, None
            unpack()
            return self.find(visual)
        raise FileNotFoundError(relative)

    def texture(self, name):
        relative = 'textures/' + canonical(name) + '.dds'
        for root in self.roots + self.fallback:
            path = insensitive(root, relative, self.directories)
            if path:
                return str(path)
        raise FileNotFoundError(relative + '; supply unpacked textures with --extracted')

    def visuals(self):
        # Resolve filesystem overrides first, then enumerate every actor_visual
        # assignment, including inherited outfit base sections. No old catalog.
        files = {}
        for root in self.roots + self.config_roots:
            config = root / 'configs'
            if config.is_dir():
                for p in sorted(config.rglob('*')):
                    if p.is_file() and p.suffix.lower() == '.ltx':
                        files.setdefault(p.relative_to(config).as_posix().casefold(), p)
        result = set()
        for p in files.values():
            text = p.read_bytes().decode('utf-8-sig', errors='replace')
            for line in text.splitlines():
                m = re.match(r'^\s*actor_visual\s*=\s*([^;]+)', line, re.I)
                if m:
                    result.add(canonical(m[1]))
        return sorted(result)


def unpack_archive(args, archive):
    archive = Path(archive)
    if not archive.is_file():
        raise FileNotFoundError(archive)
    out = args.work / 'archives' / archive.name
    out.mkdir(parents=True, exist_ok=True)
    def native(p):
        p = str(Path(p).resolve())
        if args.wine:
            return subprocess.check_output([args.winepath, '-w', p], text=True).strip()
        return p
    command = ([args.wine] if args.wine else []) + [str(Path(args.converter).resolve()), '-unpack', '-xdb', native(archive), '-dir', native(out)]
    subprocess.run(command, cwd=out, check=True)
    return out


def unpack_archives(args, source):
    for name in ('meshes_actors.db0', 'meshes.db0'):
        source.fallback.append(unpack_archive(args, Path(args.db) / name))
    # New extraction directories were not present during previous lookups.
    source.directories.clear()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--mo2', required=True, type=Path)
    p.add_argument('--profile', required=True)
    p.add_argument('--base', required=True, type=Path, help='loose gamedata; archived configs are supplied with --configs-db or --db')
    p.add_argument('--extracted', action='append', default=[], type=Path, help='archive extraction root containing meshes/')
    p.add_argument('--work', required=True, type=Path, help='new private output directory')
    p.add_argument('--db', type=Path, help='Anomaly/db/meshes directory')
    p.add_argument('--configs-db', type=Path, help='configs.db0; defaults to ../configs/configs.db0 beside --db')
    p.add_argument('--converter', help='stock converter.exe or native compatible unpacker')
    p.add_argument('--wine', help='Wine executable when using converter.exe on Unix')
    p.add_argument('--winepath', default='winepath', help='winepath from the same Wine prefix')
    p.add_argument('--expected-models', type=int, default=201)
    p.add_argument('--expected-heads', type=int, help='optional reviewed exact count; the donor catalog sets the default')
    p.add_argument('--extracted-configs', action='append', default=[], type=Path, help='pre-extracted root containing configs/')
    p.add_argument('--lua-runner', nargs='+', help='LuaJIT command, e.g. luajit; required for full combination validation')
    p.add_argument('--allow-unavailable', action='append', default=[], help='explicit exact section exclusion; generates partial coverage report')
    p.add_argument('--expected-list', type=Path, help='optional reviewed exact actor_visual list')
    p.add_argument('--version', default='0.2.0')
    args = p.parse_args()
    if args.work.exists():
        p.error('--work must be a new directory; previous output is never reused')
    args.work.mkdir(parents=True)
    report = {'complete': False, 'missing': [], 'sources': {}, 'errors': []}
    source = Sources(args.mo2, args.profile, args.base, args.extracted)
    source.config_roots.extend(args.extracted_configs)
    try:
        if (args.db or args.configs_db) and not args.converter:
            raise ValueError('Archive inputs require --converter')
        if args.converter and not (args.db or args.configs_db):
            raise ValueError('--converter requires --db or --configs-db')
        configs_db = args.configs_db or (args.db.parent / 'configs' / 'configs.db0' if args.db else None)
        if configs_db:
            extracted = unpack_archive(args, configs_db)
            if not (extracted / 'configs').is_dir():
                raise ValueError('Config extraction did not produce configs/')
            source.config_roots.append(extracted)
            report['configs_archive'] = {'name': configs_db.name, 'sha256': hashlib.sha256(configs_db.read_bytes()).hexdigest()}
        if args.db:
            source.unpack = lambda: unpack_archives(args, source)
        wanted = source.visuals()
        (args.work / 'actor_visuals.txt').write_text('\n'.join(wanted) + '\n')
        report['visuals'] = wanted
        if len(wanted) != args.expected_models:
            raise ValueError(f'Expected {args.expected_models} models, found {len(wanted)}; review actor_visuals.txt and configs')
        if args.expected_list:
            expected = {canonical(v) for v in args.expected_list.read_text().splitlines() if v.strip()}
            report['extra'] = sorted(set(wanted) - expected)
            report['absent'] = sorted(expected - set(wanted))
            if report['extra'] or report['absent']:
                raise ValueError('Actor visual composition differs from --expected-list')
        inventory = helmet_inventory.build_inventory(source)
        if not inventory['outfits'] or not inventory['helmets'] or inventory['warnings']:
            raise ValueError('Empty or unresolved equipment inventory: ' + repr(inventory['warnings']))
        donors_by_section = {section: (ident, model) for ident, (model, sections) in heads.HELMETS.items() for section in sections}
        for helmet in inventory['helmets']:
            donor = donors_by_section.get(helmet['section'])
            helmet.update(available=donor is not None, donor_id=donor[0] if donor else '', donor_model=donor[1] if donor else '', analogue=getattr(heads, 'HELMET_ANALOGUES', {}).get(helmet['section'], ''), unavailable_reason=getattr(heads, 'UNAVAILABLE_HELMETS', {}).get(helmet['section'], ''))
        helmet_inventory.write_reports(inventory, args.work / 'inventory')
        (args.work / 'inventory.json').write_text(json.dumps(inventory, indent=2, sort_keys=True) + '\n')
        mapped = {s for _, sections in heads.HELMETS.values() for s in sections}
        missing_helmets = sorted(h['section'] for h in inventory['helmets'] if h['section'] not in mapped)
        if sorted(args.allow_unavailable) != missing_helmets:
            raise ValueError('Wearable helmets without reviewed donors: ' + ', '.join(missing_helmets))
        documented = getattr(heads, 'UNAVAILABLE_HELMETS', {})
        if any(s not in documented for s in missing_helmets):
            raise ValueError('Unreviewed missing donor sections')
        report['unavailable_helmets'] = {s: documented[s] for s in missing_helmets}
        report['donor_analogues'] = getattr(heads, 'HELMET_ANALOGUES', {})
        report['coverage_complete'] = not missing_helmets
        report['helmet_sections'] = sorted(mapped)
        report['inventory_counts'] = {k: len(inventory[k]) for k in ('outfits', 'helmets', 'pairs')}
        donors = ['actors/' + v for _, v in heads.FACES.values()] + ['actors/' + v for v, _ in heads.HELMETS.values()]
        for visual in sorted(set(wanted + donors)):
            try:
                source.find(visual)
            except FileNotFoundError:
                report['missing'].append(visual)
        if report['missing']:
            raise ValueError('Missing source models; supply --extracted or --db/--converter')
        donor_heads = heads.head_parts(source)[0]
        if args.expected_heads is not None and len(donor_heads) != args.expected_heads:
            raise ValueError('Unexpected head count: ' + str(len(donor_heads)))
        output = args.work / 'gamedata'
        # Reuse the generator with exactly the preflighted inventory and resolver.
        old_source, old_argv = heads.Source, sys.argv
        try:
            heads.Source = lambda *unused: source
            sys.argv = ['build_heads.py', '--base', str(args.base), '--mo2', str(args.mo2), '--profile', args.profile, '--out', str(output), '--list', str(args.work / 'actor_visuals.txt')]
            heads.main()
        finally:
            heads.Source, sys.argv = old_source, old_argv
        generated_catalog = (output / 'scripts/trio_head_data.script').read_text()
        helmet_block = generated_catalog.split('\nhelmets = ', 1)[1].split('\nmasks = ', 1)[0]
        generated_helmets = dict(re.findall(r'\["([^"]+)"\]="([^"]+)"', helmet_block))
        expected_helmets = {section: donor[0] for section, donor in donors_by_section.items()}
        if generated_helmets != expected_helmets:
            raise ValueError('Generated helmet catalog differs from reviewed section-to-donor map')
        generated_heads = [(i, int(front), int(back), o == 'true') for i, front, back, o in re.findall(
            r'\["id"\]="([A-Za-z0-9]+)",\["front"\]=(\d+),\["back"\]=(\d+),\["open"\]=(true|false)', generated_catalog)]
        if generated_heads != [(h.ident, len(h.front), len(h.back), h.open) for h in donor_heads]:
            raise ValueError('Generated head order/parts/open flags differ from real donors')
        report['catalog_mapping_validation'] = 'passed'
        assets = package.local_heads(output)
        actual = len([n for n in assets if n.endswith('.ogf')])
        if actual != len(wanted):
            raise ValueError(f'Incomplete generation: {actual}/{len(wanted)}; no ZIP produced')
        if not args.lua_runner:
            raise ValueError('--lua-runner required to validate all real catalog combinations before packaging')
        import os
        fixture = args.work / 'inventory.lua'
        runtime_inventory = {'outfits': [{'section': o['section'], 'actor_visual': o['actor_visual'], 'helmet_avaliable': o['allows_helmet']} for o in inventory['outfits']], 'pairs': inventory['pairs']}
        fixture.write_text('return ' + heads.lua(runtime_inventory) + '\n')
        subprocess.run(args.lua_runner + [str(Path(__file__).resolve().parents[1] / 'tests/head_catalog.lua')],
            cwd=Path(__file__).resolve().parents[1], check=True,
            env=dict(os.environ, HEAD_CATALOG=str(output / 'scripts/trio_head_data.script'), HEAD_INVENTORY=str(fixture)))
        report['combination_validation'] = 'passed'
        package.package(args.version, output)
        report.update(complete=True, models=actual, heads=len(donor_heads))
    except Exception as error:
        report['errors'].append(str(error))
        raise
    finally:
        report['sources'] = source.used
        (args.work / 'sources.json').write_text(json.dumps(report, indent=2, sort_keys=True) + '\n')


if __name__ == '__main__':
    main()
