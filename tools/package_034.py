"""Assemble the full MO2 release and the optional 0.3.3 incremental ZIP."""
from argparse import ArgumentParser
from pathlib import Path
from hashlib import sha256
from subprocess import check_output
from zipfile import ZipFile, ZIP_DEFLATED

parser = ArgumentParser()
parser.add_argument("archive", type=Path, help="full 0.3.3 or 0.3.4 resource ZIP")
parser.add_argument("--patch", action="store_true", help="requires the original 0.3.3 ZIP")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
out = root / "dist/0.3.4"
out.mkdir(parents=True, exist_ok=True)
assets = {}
for row in (root / "tools/assets-032.sha256").read_text().splitlines():
    digest, name = row.split("  ", 1)
    assets[name] = digest
paths = check_output(["git", "ls-files", "-z", "--", "gamedata", "docs/fieldkit"], cwd=root)
sources = set(paths.decode().strip("\0").split("\0"))
names = sorted(sources | set(assets))
if len(set(n.casefold() for n in names)) != len(names) or set(assets) & sources:
    raise ValueError("Conflicting assets")
if args.patch:
    with args.archive.open("rb") as stream:
        from hashlib import file_digest
        if file_digest(stream, "sha256").hexdigest() != "4f5287193e21976201ebf04c756ae236250b3389798356efc489e7dc8ef9aea6":
            raise ValueError("Patch requires the official full 0.3.3 ZIP")
with ZipFile(args.archive) as base:
    if args.patch and set(base.namelist()).difference(names):
        raise ValueError("A merge patch cannot remove files")
    delta = {}
    def payload(name):
        if name in sources:
            return (root / name).read_bytes()
        data = base.read(name)
        if sha256(data).hexdigest() != assets[name]:
            raise ValueError("Invalid resource " + name)
        return data
    with ZipFile(out / "YaruncleAddons-0.3.4.zip", "x", ZIP_DEFLATED, compresslevel=5) as full:
        for key in names:
            data = payload(key)
            full.writestr(key, data)
            if args.patch and key in sources and (key not in base.NameToInfo or base.read(key) != data):
                delta[key] = data
    if args.patch:
        with ZipFile(out / "YaruncleAddons-Patch-0.3.3-to-0.3.4.zip", "x", ZIP_DEFLATED) as patch:
            for key, data in delta.items():
                patch.writestr(key, data)
    print("Full:", len(names), "Patch:", len(delta))
