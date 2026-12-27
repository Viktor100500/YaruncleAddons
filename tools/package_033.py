"""Rebuild 0.3.3 from tracked sources and the release resource archive."""
from argparse import ArgumentParser
from pathlib import Path
from subprocess import check_output
from zipfile import ZipFile, ZIP_DEFLATED

parser = ArgumentParser()
parser.add_argument("archive", type=Path)
parser.add_argument("--patch", action="store_true")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
out = root / "dist/0.3.3"
out.mkdir(exist_ok=True, parents=True)
assets = {row.split("  ", 1)[1] for row in (root / "tools/assets-032.sha256").read_text().splitlines()}
tracked = check_output(["git", "ls-files", "-z", "--", "gamedata", "docs/fieldkit"], cwd=root)
sources = set(tracked.decode().strip("\0").split("\0"))
targets = {"YaruncleAddons-0.3.3.zip": sources | assets}
if args.patch:
    targets["YaruncleAddons-Patch-0.3.2-to-0.3.3.zip"] = set((root / "tools/patch-033.txt").read_text().splitlines())
with ZipFile(args.archive) as archive:
    for name, entries in targets.items():
        with ZipFile(out / name, "x", ZIP_DEFLATED) as dest:
            for key in sorted(entries):
                data = (root / key).read_bytes() if key in sources else archive.read(key)
                dest.writestr(key, data)
