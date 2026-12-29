"""Verify the complete 0.3.5 release and its patch over a known 0.3.4 ZIP."""
from pathlib import Path
import hashlib
import subprocess
import sys
import zipfile

root = Path(__file__).resolve().parents[1]
dist = root / "dist/0.3.5"


def digest(stream, size):
    h = hashlib.sha256()
    while size:
        block = stream.read(min(size, 1048576))
        if not block:
            raise ValueError("Unexpected EOF")
        h.update(block)
        size -= len(block)
    return h.hexdigest()


def archive(path):
    result = {}
    listing = subprocess.check_output(["7zz", "l", "-slt", "-ba", path], text=True)
    with subprocess.Popen(["7zz", "x", "-so", path], stdout=subprocess.PIPE) as proc:
        for entry in listing.strip().split("\n\n"):
            fields = dict(line.split(" = ", 1) for line in entry.splitlines() if " = " in line)
            name = fields["Path"]
            if name in result or fields.get("Attributes", "").startswith("D"):
                raise ValueError(name)
            result[name] = digest(proc.stdout, int(fields["Size"]))
        if proc.stdout.read(1) or proc.wait():
            raise ValueError(path)
    print(path.name, len(result), "files", flush=True)
    return result


def compare(actual, expected):
    mismatches = sorted(n for n in actual.keys() | expected.keys() if actual.get(n) != expected.get(n))
    if mismatches:
        raise ValueError(mismatches[:10])


if __name__ == "__main__":
    base = Path(sys.argv[1])
    with base.open("rb") as stream:
        if digest(stream, base.stat().st_size) != "3b631470ff4c2a0b16ee8e35b6fd53726c73b9ab2f1f4e3a44eb6cc9b23a7b4b":
            raise ValueError("Wrong 0.3.4 archive")
    with zipfile.ZipFile(base) as z:
        old = {n: hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist()}
    expected = {}
    for line in (root / "tools/assets-035.sha256").read_text().splitlines():
        sha, name = line.split("  ", 1)
        expected[name] = sha
    for folder in ("gamedata", "docs/fieldkit"):
        for file in (root / folder).rglob("*"):
            if file.is_file() and not file.name.startswith("."):
                expected[file.relative_to(root).as_posix()] = hashlib.sha256(file.read_bytes()).hexdigest()
    full = archive(dist / "YaruncleAddons-0.3.5.7z")
    compare(full, expected)
    delta = {n: h for n, h in full.items() if old.get(n) != h}
    if sorted(delta) != (root / "tools/patch-035.txt").read_text().splitlines():
        raise ValueError("Patch manifest mismatch")
    patch = archive(dist / "YaruncleAddons-0.3.4-to-0.3.5.7z")
    compare(patch, delta)
    compare(old | patch, full)
    print("Verified SHA-256 of every file. Patched 0.3.4 equals 0.3.5.")
