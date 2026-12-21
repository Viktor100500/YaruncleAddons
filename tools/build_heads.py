"""Build one model per outfit that carries every head the player can have.

The game script then shows one head and hides the rest by giving them an
invisible texture, so there is no separate model per outfit and head pair.

Usage: python3 build_heads.py --base EXTRACTED_GAMEDATA --out DIR VISUAL [VISUAL ...]
VISUAL is an outfit's actor_visual, for example actors\\stalker_neutral\\stalker_neutral_1
"""
import argparse
import copy
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import splice_ogf as ogf  # noqa: E402

MO2 = os.path.expanduser('~/Library/Application Support/CrossOver/Bottles/STALKER/drive_c/Games/GAMMA')

# id: (face texture, model to take it from). The face part includes the neck.
FACES = {
    'f00': ('act_face_00', 'stalker_dolg/stalker_dolg_sunrise_sts_4'),
    'f01': ('act_face_01', 'stalker_merc/3_5'),
    'f03': ('act_face_03', 'stalker_ecologist/stalker_ecolog_stslc_3'),
    'f04': ('act_face_04', 'stalker_bandit/stalker_band_brokenexolight_2'),
    'f07': ('act_face_07', 'stalker_neutral/stalker_neutral_exolight_battle_helm_5'),
    'camo': ('act_face_camo', 'stalker_isg/stalker_isg_tactical_lc_1'),
    'dolg': ('act_face_dolg_01', 'stalker_dolg/2_24'),
    'greh1': ('act_face_greh_01', 'stalker_greh/stalker_greh_dynamic_lc_2'),
    'greh6': ('act_face_greh_06', 'stalker_greh/stalker_greh_sunrise_new_3'),
    'greh8': ('act_face_greh_08', 'stalker_greh/stalker_greh_1b_face_08'),
    'hero': ('act_face_hero', 'stalker_renegade/stalker_dynamic_renegade_lc_4'),
    'isg': ('act_face_isg_01', 'stalker_merc/stalker_merc_ps5_alternate_5'),
    'max': ('act_face_max', 'stalker_renegade/stalker_renegade_sun_head_3'),
    'mono2': ('act_face_mono_02', 'stalker_monolith/2_ballon'),
    'mono3': ('act_face_mono_03', 'stalker_monolith/2_ballon_1'),
    'paint': ('act_face_painted_01', 'stalker_neutral/2_face_ballon_1'),
    'rngd1': ('act_face_rngd_01', 'stalker_renegade/stalker_renegade_veteran_2'),
    'rngd2': ('act_face_rngd_02', 'stalker_merc/stalker_merc_nbc_suit_7'),
    'army2': ('act_face_soldier_02', 'stalker_soldier/1_4'),
    'army3': ('act_face_soldier_03', 'stalker_soldier/4_13'),
    'army4': ('act_face_soldier_04', 'stalker_soldier/stalker_soldier1g_ppm'),
}
# id: (model that wears the helmet, helmet item sections that look like it)
HELMETS = {
    'sphere': ('stalker_soldier/stalker_soldier_4', ('helm_battle', 'helm_spartan')),
    'sphere08': ('stalker_soldier/3_2', ('helm_tactic', 'helm_metro')),
    'steel': ('stalker_nebo/stalker_nebo2a', ('helm_hardhat', 'helm_hardhat_snag', 'helm_ach7', 'helm_ach7ex')),
    'pbf': ('stalker_neutral/stalker_neutral_2', ('helm_respirator',)),
}


class Source:
    """Finds a model the way the game would: the highest priority mod wins."""

    def __init__(self, base, profile, mo2):
        with open(os.path.join(mo2, 'profiles', profile, 'modlist.txt'), encoding='utf-8-sig') as handle:
            enabled = [line.rstrip('\r\n')[1:] for line in handle if line.startswith('+')]
        self.roots = [os.path.join(mo2, 'mods', name, 'gamedata', 'meshes') for name in enabled]
        self.roots.append(os.path.join(base, 'meshes'))

    def find(self, visual):
        relative = visual.replace('\\', '/') + '.ogf'
        for root in self.roots:
            path = os.path.join(root, relative)
            if os.path.isfile(path):
                return path
        raise FileNotFoundError(relative)


def is_face(part):
    return part.texture.lower().replace('/', '\\').startswith('act\\act_face')


def head_parts(source, open_faced):
    """[(head id, [Part with skeleton bone names still in the donor's order], donor model)]"""
    result = []
    for ident, (texture, visual) in FACES.items():
        model = ogf.Model(source.find('actors/' + visual))
        parts = [p for p in model.parts if p.texture.lower() == 'act\\' + texture]
        assert parts, 'no %s in %s' % (texture, visual)
        result.append((ident, parts, model))
    for ident, (visual, _) in HELMETS.items():
        model = ogf.Model(source.find('actors/' + visual))
        parts = []
        for part in model.parts:
            part.keep(lambda t: model.head_share(part, t) > 0.5)
            if part.triangles and not is_face(part):
                parts.append(part)
        if any(is_face(p) for p in ogf.Model(source.find('actors/' + visual)).parts):
            open_faced.add(ident)  # the donor's face shows, so the player's face goes under it
        result.append((ident, parts, model))
    return result


def build(source, visual, heads, cache):
    """Return (file contents, number of body parts, indices of the body's own neck skin)."""
    body = ogf.Model(source.find(visual))
    parts, neck = [], []
    for part in body.parts:
        part.keep(lambda t: body.head_share(part, t) <= 0.5 or body.is_neck(part, t))
        if part.triangles:
            if is_face(part):  # shown under helmets only, a face brings its own neck
                neck.append(len(parts))
            parts.append(part)
    body_count = len(parts)
    body_chunks = dict(body.chunks)
    key = (body_chunks[ogf.BONES], body_chunks[ogf.IKDATA])  # names/order and rest pose
    if key not in cache:
        prepared = []
        for _, donor_parts, donor in heads:
            table = [body.bones.index(name) for name in donor.bones]
            pose = ogf.moves(donor, body)
            for part in donor_parts:
                part = copy.deepcopy(part)
                if pose:
                    part.transfer(pose)
                part.remap(table)
                prepared.append(part)
        cache[key] = prepared  # Publish only the complete, successfully remapped set.
    parts += cache[key]
    low = [min(c) for c in zip(*(p.bounds()[0] for p in parts))]
    high = [max(c) for c in zip(*(p.bounds()[1] for p in parts))]
    out = []
    for ident, data in body.chunks:
        if ident == ogf.LODS:
            continue
        if ident == ogf.HEADER:
            version, kind, shader = struct.unpack_from('<BBH', data)
            data = ogf.header(version, kind, shader, low, high)
        elif ident == ogf.CHILDREN:
            data = ogf.pack(enumerate(p.build() for p in parts))
        out.append((ident, data))
    return ogf.pack(out), body_count, neck


def model_name(visual):
    return visual.replace('\\', '/').lower().replace('actors/', '').replace('/', '__')


def lua(value):
    if isinstance(value, bool):
        return 'true' if value else 'false'
    if isinstance(value, str):
        return '"%s"' % value.replace('\\', '\\\\')
    if isinstance(value, (list, tuple)):
        return '{%s}' % ','.join(lua(v) for v in value)
    if isinstance(value, dict):
        return '{%s}' % ','.join('[%s]=%s' % (lua(k), lua(v)) for k, v in value.items())
    return str(value)


def invisible_texture():
    """A 4x4 fully transparent 32-bit DDS."""
    pixel_format = struct.pack('<8I', 32, 0x41, 0, 32, 0x00FF0000, 0x0000FF00, 0x000000FF, 0xFF000000)
    head = struct.pack('<7I44x', 124, 0x100F, 4, 4, 16, 0, 0) + pixel_format + struct.pack('<5I', 0x1000, 0, 0, 0, 0)
    return b'DDS ' + head + bytes(4 * 4 * 4)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--base', required=True, help='unpacked game gamedata folder')
    parser.add_argument('--out', required=True, help='gamedata folder to write into')
    parser.add_argument('--mo2', default=MO2, help='MO2 directory containing profiles and mods')
    parser.add_argument('--profile', default='G.A.M.M.A S1632')
    parser.add_argument('--list', help='text file with one visual per line')
    parser.add_argument('visuals', nargs='*')
    args = parser.parse_args()
    if args.list:
        with open(args.list) as handle:
            args.visuals += handle.read().split()
    source = Source(args.base, args.profile, args.mo2)
    open_faced = set()
    heads = head_parts(source, open_faced)
    meshes = os.path.join(args.out, 'meshes', 'trio_head')
    os.makedirs(meshes, exist_ok=True)
    suits, total, cache = {}, 0, {}
    wanted = {v.replace('/', '\\').lower() for v in args.visuals}
    wanted = {v[:-4] if v.endswith('.ogf') else v for v in wanted}  # configs spell it both ways
    print(len(wanted), 'outfit models requested')
    for visual in sorted(wanted):
        try:
            data, body_count, neck = build(source, visual, heads, cache)
        except (FileNotFoundError, ValueError, AssertionError) as error:
            print('skipped', visual, type(error).__name__, error)
            continue
        with open(os.path.join(meshes, model_name(visual) + '.ogf'), 'wb') as handle:
            handle.write(data)
        total += len(data)
        suits[visual] = {'model': 'trio_head\\' + model_name(visual), 'body': body_count, 'neck': neck}
    order = [{'id': ident, 'parts': len(parts), 'face': ident in open_faced} for ident, parts, _ in heads]
    helmets = {section: ident for ident, (_, sections) in HELMETS.items() for section in sections}
    scripts = os.path.join(args.out, 'scripts')
    os.makedirs(scripts, exist_ok=True)
    with open(os.path.join(scripts, 'trio_head_data.script'), 'w') as handle:
        handle.write('-- Generated by tools/build_heads.py; do not edit.\n')
        handle.write('-- Each model lists its body parts first, then the heads in the order below.\n')
        handle.write('heads = %s\nhelmets = %s\nsuits = %s\n' % (lua(order), lua(helmets), lua(suits)))
    textures = os.path.join(args.out, 'textures', 'trio')
    os.makedirs(textures, exist_ok=True)
    with open(os.path.join(textures, 'invisible.dds'), 'wb') as handle:
        handle.write(invisible_texture())
    print(len(suits), 'models,', len(order), 'heads,', total // 1024, 'KB,', len(cache), 'rest poses')


if __name__ == '__main__':
    main()
