"""Install verified originals from the player's own unpacked Anomaly voice archive.
No download, game launch, archive modification or English fallback.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import tempfile
import zipfile


def safe_relative(value, prefix):
    value = str(value).replace("\\", "/")
    p = PurePosixPath(value)
    if p.is_absolute() or ".." in p.parts or not value.startswith(prefix) or p.suffix.lower() != ".ogg":
        raise ValueError("Unexpected voice resource path: " + value)
    return Path(*p.parts)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def install(unpacked, destination, manifest, verify_only=False):
    unpacked, destination = Path(unpacked).resolve(), Path(destination).absolute()
    data = json.loads(Path(manifest).read_text(encoding="utf8"))
    if data.get("version") != 1 or not data.get("files"):
        raise ValueError("Unsupported or empty original-voice manifest")
    jobs, seen = [], set()
    for row in data["files"]:
        src_rel = safe_relative(row["source"], "sounds/characters_voice/human/killer_")
        dst_rel = safe_relative(row["target"], "characters_voice/trio_voice_ru/killer_")
        if src_rel.parts[3] not in ("killer_1", "killer_3") or dst_rel.parts[2] != src_rel.parts[3]:
            raise ValueError("Original voice identity mismatch")
        expected = row["sha256"]
        if len(expected) != 64 or any(c not in "0123456789abcdef" for c in expected):
            raise ValueError("Invalid source digest")
        src = unpacked / src_rel
        dst = destination / "gamedata" / "sounds" / dst_rel
        if dst in seen:
            raise ValueError("Duplicate install target")
        seen.add(dst)
        if not src.is_file() or not src.resolve().is_relative_to(unpacked):
            raise ValueError("Missing original archive resource: " + str(src_rel))
        if digest(src) != expected:
            raise ValueError("Original archive SHA256 mismatch: " + str(src_rel))
        for parent in (dst, *dst.parents):
            if parent.is_symlink():
                raise ValueError("Symlink install target refused")
            if parent == destination:
                break  # System aliases above the chosen root (e.g. macOS /var) are irrelevant.
        if dst.exists() and (not dst.is_file() or digest(dst) != expected):
            raise ValueError("Existing different resource refused: " + str(dst_rel))
        if verify_only and not dst.is_file():
            raise ValueError("Original voice not installed: " + str(dst_rel))
        jobs.append((src, dst, expected))
    if not verify_only:
        # Only after all source and target checks; never replace an unrelated file.
        for src, dst, expected in jobs:
            if dst.exists():
                continue
            dst.parent.mkdir(parents=True, exist_ok=True)
            with tempfile.NamedTemporaryFile(dir=dst.parent, prefix=".voice-", delete=False) as f:
                tmp = Path(f.name)
                try:
                    with src.open("rb") as source:
                        shutil.copyfileobj(source, f)
                    f.flush()
                    os.fsync(f.fileno())
                except BaseException:
                    tmp.unlink(missing_ok=True)
                    raise
            try:
                if digest(tmp) != expected:
                    raise ValueError("Copied original failed verification")
                # Exclusive creation: a concurrent installer cannot overwrite a file.
                with dst.open("xb") as target, tmp.open("rb") as source:
                    shutil.copyfileobj(source, target)
            finally:
                tmp.unlink(missing_ok=True)
    return len(jobs)


def make_mod_zip(unpacked, archive, manifest):
    """Make a private MO2 import from a clean verified staging directory."""
    with tempfile.TemporaryDirectory() as directory:
        stage = Path(directory)
        count = install(unpacked, stage, manifest)
        with zipfile.ZipFile(archive, "x", compression=zipfile.ZIP_STORED) as output:
            for src in sorted(stage.rglob("*.ogg")):
                output.write(src, src.relative_to(stage).as_posix())
    return count


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--unpacked", type=Path, required=True, help="Own converter output containing sounds/")
    target = p.add_mutually_exclusive_group(required=True)
    target.add_argument("--mo2-zip", type=Path, help="Create a new private MO2 voice pack from verified originals")
    target.add_argument("--destination", type=Path, help="Separate local MO2 mod directory")
    p.add_argument("--manifest", type=Path, default=Path(__file__).with_name("voice_ru_sources.json"))
    p.add_argument("--verify-only", action="store_true")
    a = p.parse_args()
    try:
        if a.mo2_zip:
            if a.verify_only:
                p.error("--verify-only requires --destination")
            n = make_mod_zip(a.unpacked, a.mo2_zip, a.manifest)
            print(f"Packed {n} verified originals. Install and enable this local ZIP in MO2 on this machine.")
            return
        n = install(a.unpacked, a.destination, a.manifest, a.verify_only)
    except (ValueError, OSError, KeyError) as exc:
        p.exit(1, "Original voices unavailable: " + str(exc) + "\n")
    print(("Verified" if a.verify_only else "Installed and verified") + f" {n} original voice resources; restart the game after enabling this mod.")


if __name__ == "__main__":
    main()
