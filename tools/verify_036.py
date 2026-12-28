"""Verify YaruncleAddons 0.3.6 and both direct MO2 updates."""
from pathlib import Path
from verify_035 import archive, compare, digest
import sys
import zipfile

root = Path(__file__).resolve().parents[1]
dist = root / "dist/0.3.6"


def zipped(path):
    with zipfile.ZipFile(path) as z:
        files = {}
        for item in z.infolist():
            if item.filename in files:
                raise ValueError(item.filename)
            with z.open(item) as fh:
                files[item.filename] = digest(fh, item.file_size)
        return files


def check(old, full, patch, version):
    diff = {n: h for n, h in full.items() if old.get(n) != h}
    if sorted(diff) != (root / f"tools/patch-{version}-036.txt").read_text().splitlines():
        raise ValueError("Incorrect manifest for " + version)
    compare(patch, diff)
    compare(old | patch, full)
    print(version, "verified", len(patch), "files")


def expected():
    data = {}
    for line in (root / "tools/assets-035.sha256").read_text().splitlines():
        h, n = line.split("  ", 1)
        data[n] = h
    for folder in ("gamedata", "docs/fieldkit"):
        for f in (root / folder).rglob("*"):
            if f.is_file() and not f.name.startswith("."):
                with f.open("rb") as stream:
                    data[f.relative_to(root).as_posix()] = digest(stream, f.stat().st_size)
    return data


if __name__ == "__main__":
    a, b = map(Path, sys.argv[1:])
    for path, h in [(a, "4f5287193e21976201ebf04c756ae236250b3389798356efc489e7dc8ef9aea6"),
                    (b, "72a20973ecf2886250c836a9c50311c013b6cd614cdffba057beea7d12f450d5")]:
        with path.open("rb") as stream:
            if digest(stream, path.stat().st_size) != h:
                raise ValueError(path)
    full = archive(dist / "YaruncleAddons-0.3.6.7z")
    compare(full, expected())
    check(archive(b), full, zipped(dist / "YaruncleAddons-Patch-0.3.5-to-0.3.6.zip"), "035")
    check(zipped(a), full, archive(dist / "YaruncleAddons-Patch-0.3.3-to-0.3.6.7z"), "033")
