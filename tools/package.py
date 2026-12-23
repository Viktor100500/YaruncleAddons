"""Build a deterministic MO2 archive of committed addon files."""
import hashlib
import re
import subprocess
import sys
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]


def git(*args):
    return subprocess.check_output(["git", *args], cwd=root)


def package(version, base=None):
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
    # Include the installer and hash-only source manifest, never the player's audio.
    for name in ("tools/install_voice_ru.py", "tools/voice_ru_sources.json", "docs/voice-ru.md"):
        oid = git("rev-parse", commit + ":" + name).decode().strip()
        entries.append((name, oid))
    # Binary models are not kept in git: take them from a previous release ZIP.
    previous = ZipFile(base) if base else None
    if previous:
        tracked = {name for name, _ in entries}
        entries.extend((i.filename, None) for i in previous.infolist()
                       if i.filename.startswith("gamedata/meshes/")
                       and i.filename not in tracked and not i.is_dir())
        entries.sort(key=lambda e: e[0])
    out = root / "dist" / version
    out.mkdir(parents=True, exist_ok=True)
    archive = out / f"YaruncleAddons-{version}.zip"
    manifest = []
    with ZipFile(archive, "w") as z:
        for name, oid in entries:
            data = previous.read(name) if oid is None else git("cat-file", "blob", oid)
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
    if len(sys.argv) not in (2, 4) or (len(sys.argv) == 4 and sys.argv[2] != "--base"):
        sys.exit("Usage: python3 tools/package.py VERSION [--base PREVIOUS_RELEASE.zip]")
    package(sys.argv[1], sys.argv[3] if len(sys.argv) == 4 else None)
