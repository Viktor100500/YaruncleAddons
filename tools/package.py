"""Build a deterministic MO2 archive of committed addon files."""
import argparse
import hashlib
import re
import subprocess
import sys
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]

# Helmet work stays in git but is not released until its fixes are in (0.2.3).
# Remove these prefixes to ship it again.
NOT_RELEASED = ("gamedata/scripts/trio_head", "gamedata/textures/trio/",
                "gamedata/meshes/trio_head/")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=root)


def package(version, base=None, overlays=()):
    if not re.fullmatch(r"\d+\.\d+\.\d+(?:-rc\.\d+)?", version):
        sys.exit("Expected X.Y.Z or X.Y.Z-rc.N")
    if git("status", "--porcelain", "--", "gamedata"):
        sys.exit("Commit or set aside pending gamedata changes first")
    commit = git("rev-parse", "HEAD").decode().strip()
    entries = []
    seen = set()
    for row in git("ls-tree", "-rz", commit, "--", "gamedata/").split(b"\0"):
        if not row:
            continue
        meta, name = row.decode().split("\t", 1)
        mode, kind, oid = meta.split()
        key = name.casefold()
        if (mode != "100644" or kind != "blob" or key in seen or
                any(c in name for c in "\\\r\n\t:") or
                key.endswith(("/axr_options.ltx", "/modxml_xrr_test.script",
                              ".log", ".bak", ".exe", ".dll", ".zip"))):
            sys.exit(f"Review unexpected entry: {name!r}")
        seen.add(key)
        entries.append((name, oid))
    if not entries:
        sys.exit("No committed gamedata files, refusing empty release")
    # Binary models are not kept in git: take them from a previous release ZIP.
    previous = ZipFile(base) if base else None
    if previous:
        tracked = {name for name, _ in entries}
        entries.extend((i.filename, None) for i in previous.infolist()
                       if i.filename.startswith("gamedata/meshes/")
                       and i.filename not in tracked and not i.is_dir())
        entries.sort(key=lambda e: e[0])
    # Overlays are MO2 ZIPs with generated models or assets that are not kept
    # in git. Their gamedata/ files replace or extend the list; later ones win.
    sources = {name: (previous if oid is None else oid) for name, oid in entries}
    for overlay in overlays:
        z_in = ZipFile(overlay)
        for i in z_in.infolist():
            if i.filename.startswith("gamedata/") and not i.is_dir():
                sources[i.filename] = z_in
    entries = sorted((name, source) for name, source in sources.items()
                     if not name.startswith(NOT_RELEASED))
    out = root / "dist" / version
    out.mkdir(parents=True, exist_ok=True)
    archive = out / f"YaruncleAddons-{version}.zip"
    manifest = []
    with ZipFile(archive, "w") as z:
        for name, oid in entries:
            data = oid.read(name) if isinstance(oid, ZipFile) else git("cat-file", "blob", oid)
            info = ZipInfo(name)
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            z.writestr(info, data, compress_type=ZIP_DEFLATED)
            manifest.append(f"{hashlib.sha256(data).hexdigest()}  {name}\n")
    with ZipFile(archive) as z:
        if z.testzip() is not None:
            sys.exit("ZIP integrity failure")
    (out / "files.sha256").write_text("".join(manifest), encoding="utf8")
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    (out / "SHA256SUMS").write_text(f"{digest}  {archive.name}\n")
    print(commit, archive, digest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("--base", type=Path, help="previous release ZIP that provides the models")
    parser.add_argument("--overlay", type=Path, action="append", default=[], help="extra MO2 ZIP, repeatable")
    args = parser.parse_args()
    package(args.version, args.base, args.overlay)
