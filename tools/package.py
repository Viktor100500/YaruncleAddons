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


def package(version):
    if not re.fullmatch(r"\d+\.\d+\.\d+(?:-rc\.\d+)?", version):
        sys.exit("Expected X.Y.Z or X.Y.Z-rc.N")
    if git("status", "--porcelain", "--", "gamedata", "tools/status_art.py"):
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
    # Generate the original status artwork from committed source, never from game files.
    from status_art import textures
    generated = textures()
    if seen.intersection(name.casefold() for name in generated):
        sys.exit("Generated HUD texture would overwrite a committed file")
    entries.extend((name, None) for name in sorted(generated))
    # The F8 menu cannot draw without its sheets; never ship an archive that lacks them.
    missing = [n for n in ("win", "ui", "fig")
               if f"gamedata/textures/ui/trio_health/trio_health_{n}.dds" not in seen]
    if "gamedata/scripts/trio_health_atlas.script" in seen and missing:
        sys.exit("Healing menu textures are not committed (see research/healing-menu/README.md): "
                 + ", ".join(missing))
    out = root / "dist" / version
    out.mkdir(parents=True, exist_ok=True)
    archive = out / f"YaruncleAddons-{version}.zip"
    manifest = []
    with ZipFile(archive, "w") as z:
        for name, oid in entries:
            data = generated[name] if oid is None else git("cat-file", "blob", oid)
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
    if len(sys.argv) != 2:
        sys.exit("Usage: python3 tools/package.py VERSION")
    package(sys.argv[1])
