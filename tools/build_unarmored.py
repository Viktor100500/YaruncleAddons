"""Private MO2 overlay for stock Anomaly player bodies, without the outfit pack."""
import argparse
import hashlib
from pathlib import Path
import shutil
import sys

from build_local import Sources
import build_heads as heads

# Measured in the bip01_head frame on the winning profile, in mm.
BODIES = {
    "stalker_hero/stalker_hero_1": (69, 162),
    "stalker_hero_coc/sviter_3": (57, 144),
    "stalker_neutral/stalker_neutral_0": (72, 117),
    "stalker_neutral/stalker_neutral_1": (63, 138),
    "stalker_bandit/stalker_bandit_a": (71, 144),
    "stalker_nebo/stalker_nebo_r2": (71, 144),
    "stalker_merc/stalker_mercen2a_mask": (45, 136),
    "stalker_neutral/stalker_neutral1b": (63, 138),
    "stalker_zombied/stalker_zombied_1": (68, 139),
}


def use_local_textures(root, destination):
    # The existing v6 skin textures may already be available locally.
    manifest = Path(__file__).with_name("helmets-v6.sha256")
    for row in manifest.read_text().splitlines():
        checksum, path = row.split("  ", 1)
        if not path.startswith("gamedata/textures/trio/"):
            continue
        source = root / path
        if hashlib.sha256(source.read_bytes()).hexdigest() != checksum:
            raise ValueError("Unexpected texture " + str(source))
        shutil.copyfile(source, Path(destination) / source.name)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--mo2", type=Path, required=True)
    p.add_argument("--profile", required=True)
    p.add_argument("--base", type=Path, required=True)
    p.add_argument("--extracted", type=Path, action="append", default=[])
    p.add_argument("--local-v6", type=Path)
    p.add_argument("--out", type=Path, required=True)
    args = p.parse_args()
    sources = Sources(args.mo2, args.profile, args.base, args.extracted)
    heads.Source = lambda *a: sources
    if args.local_v6:
        heads.write_textures = lambda find, dest: use_local_textures(args.local_v6, dest)
    heads.FACTION_FACES.update(hero="f07", hero_coc="f07", zombied="f07")
    visuals = ["actors/" + name for name in BODIES]
    for visual, (up, front) in zip(visuals, BODIES.values()):
        heads.TABLE[heads.short(visual)] = up / 1000, front / 1000, ""
    sys.argv = ["build_heads.py", "--base", str(args.base), "--out", str(args.out), *visuals]
    heads.main()
    for visual in visuals:
        if not (args.out / "meshes/trio_head" / (heads.model_name(visual) + ".ogf")).is_file():
            raise ValueError("Missing " + visual)
    with (args.out / "scripts/trio_head_data.script").open("a") as out:
        out.write("bare_only = true\n")


if __name__ == "__main__":
    main()
