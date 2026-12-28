"""Read-only MO2/LTX equipment inventory; generated reports are private game data."""
import argparse
import csv
import fnmatch
import json
from pathlib import Path, PurePosixPath
import re


def config_files(source):
    files = {}
    for root in source.roots + source.config_roots:
        config = root / "configs"
        if config.is_dir():
            for path in sorted(config.rglob("*")):
                if path.is_file() and path.suffix.lower() == ".ltx":
                    files.setdefault(path.relative_to(config).as_posix().lower(), path)
    return files


class Database:
    def __init__(self, files):
        self.files = files
        self.sections = {}
        self.loaded = set()
        self.warnings = []
        self.patch_files = []
        self.resolved = {}

    def load(self, name):
        name = name.replace(chr(92), "/").lower()
        if name in self.loaded:
            return
        self.loaded.add(name)
        if name not in self.files:
            self.warnings.append("missing include: " + name)
            return
        current = None
        path = self.files[name]
        for number, raw in enumerate(path.read_text(encoding="utf-8-sig", errors="replace").splitlines(), 1):
            line = raw.split(";", 1)[0].strip()
            if not line or line.startswith("--"):
                continue
            inc = re.match(r'#include\s+"([^"]+)"', line)
            if inc:
                target = str(PurePosixPath(name).parent / inc[1].replace(chr(92), "/")).lower()
                matches = sorted(k for k in self.files if fnmatch.fnmatchcase(k, target) and str(PurePosixPath(k).parent) == str(PurePosixPath(target).parent))
                if not matches:
                    self.warnings.append("missing include: " + target)
                for child in matches:
                    self.load(child)
                continue
            header = re.match(r"(!{0,2})\[([^]]+)\]\s*(?::\s*(.*))?", line)
            if header:
                op, current, parents = header.groups()
                current = current.strip().lower()
                if op == "!!":
                    self.sections.pop(current, None)
                    current = None
                    continue
                entry = self.sections.setdefault(current, {"parents": [], "values": {}, "origins": {}, "defined": name + ":" + str(number), "history": []})
                entry["history"].append(name + ":" + str(number))
                if parents is not None:
                    incoming = [s.strip().lower() for s in parents.split(",") if s.strip()]
                    if not op:
                        entry["parents"] = incoming
                    else:
                        for parent in incoming:
                            if parent.startswith("!"):
                                entry["parents"] = [p for p in entry["parents"] if p != parent[1:]]
                            elif parent not in entry["parents"]:
                                entry["parents"].append(parent)
                continue
            if current is None:
                continue
            entry = self.sections[current]
            if line.startswith("!") and "=" not in line:
                key = line[1:].strip().lower()
                entry["values"].pop(key, None)
                entry["origins"].pop(key, None)
            elif "=" in line:
                key, value = line.split("=", 1)
                key = key.strip().lower()
                if key.startswith((">", "<")):
                    continue  # List edits do not affect equipment identity/restrictions.
                entry["values"][key] = value.strip().strip(chr(34))
                entry["origins"][key] = name + ":" + str(number)
        # DLTX patches follow their target in lexical filename order.
        stem = PurePosixPath(name).stem
        directory = PurePosixPath(name).parent
        if not stem.startswith("mod_"):
            patches = sorted(k for k in self.files if PurePosixPath(k).parent == directory and PurePosixPath(k).name.startswith("mod_" + stem + "_") and k.endswith(".ltx"))
            for patch in patches:
                self.patch_files.append(patch)
                self.load(patch)

    def resolve(self, name, trail=()):
        if name in self.resolved:
            return self.resolved[name]
        if name in trail:
            raise ValueError("Inheritance cycle: " + " -> ".join(trail + (name,)))
        if name not in self.sections:
            return {}, {}
        entry = self.sections[name]
        values, origins = {}, {}
        for parent in entry["parents"]:
            pv, po = self.resolve(parent, trail + (name,))
            values.update(pv)
            origins.update(po)
        values.update(entry["values"])
        origins.update(entry["origins"])
        self.resolved[name] = (values, origins)
        return values, origins


def build_inventory(source):
    files = config_files(source)
    database = Database(files)
    database.load("system.ltx")
    helmets, outfits, service = [], [], []
    fields = ("class", "slot", "$spawn", "kind", "inv_name", "visual", "actor_visual", "helmet_avaliable", "backpack_avaliable", "upgrades", "installed_upgrades", "repair_type")
    for name in sorted(database.sections):
        values, origins = database.resolve(name)
        equipment = values.get("class", "").upper()
        if equipment not in ("E_HLMET", "EQU_STLK", "E_STLK"):
            continue
        entry = database.sections[name]
        item = {"section": name, **{k: values.get(k) for k in fields}, "parents": entry["parents"], "defined": entry["defined"], "history": entry["history"], "origins": {k: origins.get(k) for k in fields}}
        is_service = name in ("tch_helmet", "outfit_base", "without_outfit") or (equipment != "E_HLMET" and not values.get("actor_visual"))
        item["classification"] = "service" if is_service else "equippable_section"
        if is_service:
            service.append(item)
        elif equipment == "E_HLMET":
            helmets.append(item)
        else:
            item["allows_helmet"] = values.get("helmet_avaliable", "true").lower() not in ("false", "0", "off", "no")
            item["integrated_by_config"] = not item["allows_helmet"]
            outfits.append(item)
    pairs = [{"outfit": o["section"], "helmet": h["section"], "actor_visual": o["actor_visual"], "allowed": o["allows_helmet"], "reason": "config_allows_separate_helmet" if o["allows_helmet"] else "helmet_avaliable=false", "game_verified": False} for o in outfits for h in helmets]
    relevant_files = sorted(set(e["defined"].rsplit(":", 1)[0] for e in helmets + outfits + service) | set(database.patch_files))
    return {"schema": 1, "method": "MO2 first-active-file, system include graph, DLTX lexical patches, recursive inheritance; static config eligibility only", "helmets": helmets, "outfits": outfits, "service": service, "pairs": pairs, "patch_files": database.patch_files, "warnings": sorted(set(database.warnings)), "sources": {k: str(files[k]) for k in relevant_files}, "unknowns": ["No in-game or network acceptance", "Availability in trade/loot/story is not inferred from spawn sections", "Script runtime callbacks and engine upgrades require playtest", "Visual clipping and donor resemblance require visual acceptance"]}


def write_reports(inventory, output):
    output.mkdir(parents=True, exist_ok=True)
    (output / "inventory.json").write_text(json.dumps(inventory, ensure_ascii=False, indent=2) + "\n")
    for name in ("helmets", "outfits", "pairs", "service"):
        rows = [{k: v for k, v in row.items() if not isinstance(v, (dict, list))} for row in inventory[name]]
        if not rows:
            continue
        with (output / (name + ".csv")).open("w", newline="", encoding="utf-8-sig") as stream:
            writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)


def main():
    from build_local import Sources
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mo2", type=Path, required=True)
    parser.add_argument("--profile", required=True)
    parser.add_argument("--base", type=Path, required=True)
    parser.add_argument("--configs", type=Path, action="append", default=[], help="Already extracted root containing configs/")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    source = Sources(args.mo2, args.profile, args.base)
    source.config_roots.extend(args.configs)
    inventory = build_inventory(source)
    write_reports(inventory, args.out)
    print(json.dumps({k: len(inventory[k]) for k in ("helmets", "outfits", "service", "pairs")}))


if __name__ == "__main__":
    main()
