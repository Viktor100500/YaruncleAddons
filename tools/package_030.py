from contextlib import ExitStack
from hashlib import sha256, file_digest
from pathlib import Path
from subprocess import check_output
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import os
import sys

os.chdir(Path(__file__).resolve().parents[1])
version = Path("gamedata/yaruncle-version.txt").read_text().strip()
if version not in ("0.3.0", "0.3.1"):
    sys.exit("Unexpected build version")
out = Path("dist") / version
out.mkdir(parents=True, exist_ok=True)


def sources(*paths):
    files = check_output(["git", "ls-files", "-z", "--", *paths]).decode().split("\0")
    return {k: Path(k) for k in files if k}


def build(name, entries, expected):
    target = out / name
    hashes = {}
    if len(set(k.lower() for k in entries)) != len(entries):
        raise ValueError("Conflicting Windows paths")
    with ZipFile(target, "x", allowZip64=False) as archive:
        for k, src in sorted(entries.items()):
            data = src.read(k) if isinstance(src, ZipFile) else src.read_bytes()
            hashes[k] = sha256(data).hexdigest()
            if k in expected and hashes[k] != expected[k]:
                raise ValueError(k)
            archive.writestr(ZipInfo(k), data, compress_type=ZIP_DEFLATED, compresslevel=6)
    with ZipFile(target) as archive:
        if hashes != {k: sha256(archive.read(k)).hexdigest() for k in archive.namelist()}:
            raise ValueError("Archive verification failed")
    with target.open("rb") as stream:
        print(file_digest(stream, "sha256").hexdigest(), name, len(entries), target.stat().st_size)
    return "".join(f"{v}  {k}\n" for k, v in hashes.items())


if sys.argv[1:] == ["--patch"] and version == "0.3.1":
    base = Path("dist/0.3.0/files.sha256")
    def manifest(path):
        return {k: v for v, k in (line.split("  ", 1) for line in path.read_text().splitlines())}
    before, after = manifest(base), manifest(out / "files.sha256")
    delta = {k for k in after if before.get(k) != after[k]}
    if before.keys() != after.keys() or delta != {"gamedata/scripts/trio_health_ui.script", "gamedata/yaruncle-version.txt"}:
        sys.exit("Unexpected changes for 0.3.0 patch")
    build("YaruncleAddons-Patch-0.3.0-to-0.3.1.zip", {k: Path(k) for k in delta}, after)
elif sys.argv[1:] == ["--plugin"]:
    build("YaruncleUpdater-MO2.zip", {"plugins/YaruncleUpdater.py": Path("mo2/YaruncleUpdater.py")}, {})
else:
    entries = sources("gamedata", "docs/fieldkit")
    expected = {}
    for row in Path("tools/assets-030.sha256").read_text().splitlines():
        digest, k = row.split("  ", 1)
        expected[k] = digest
    with ExitStack() as stack:
        for path in sys.argv[1:]:
            src = stack.enter_context(ZipFile(path))
            for k in src.namelist():
                if k in expected and sha256(src.read(k)).hexdigest() == expected[k]:
                    entries[k] = src
        missing = expected.keys() - entries.keys()
        if missing:
            sys.exit(f"Missing or changed assets: {len(missing)}, including {min(missing)}")
        manifest = build(f"YaruncleAddons-{version}.zip", entries, expected)
        (out / "files.sha256").write_text(manifest, encoding="utf8")
