"""Installer invariants using synthetic bytes only; no game resources or profile writes."""
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("voice_install", ROOT / "tools/install_voice_ru.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class InstallTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.source = self.root / "unpacked"
        self.destination = self.root / "mod"
        self.rel = "sounds/characters_voice/human/killer_1/fight/attack/attack_1.ogg"
        self.target = "characters_voice/trio_voice_ru/killer_1/fight/attack/attack_1.ogg"
        p = self.source / self.rel
        p.parent.mkdir(parents=True)
        p.write_bytes(b"synthetic-test-original-not-game-audio")
        self.row = dict(source=self.rel, target=self.target, sha256=hashlib.sha256(p.read_bytes()).hexdigest())
        self.manifest = self.root / "manifest.json"
        self.save()

    def save(self):
        self.manifest.write_text(json.dumps(dict(version=1, files=[self.row])))

    def run_install(self, verify=False):
        return module.install(self.source, self.destination, self.manifest, verify)

    def test_copy_idempotent_and_verify(self):
        self.assertEqual(self.run_install(), 1)
        self.assertEqual(self.run_install(), 1)
        self.assertEqual(self.run_install(True), 1)
        self.assertEqual((self.destination / "gamedata/sounds" / self.target).read_bytes(), (self.source / self.rel).read_bytes())

    def test_mo2_import(self):
        archive = self.root / "originals.zip"
        self.assertEqual(module.make_mod_zip(self.source, archive, self.manifest), 1)
        with module.zipfile.ZipFile(archive) as z:
            self.assertEqual(z.namelist(), ["gamedata/sounds/" + self.target])
            self.assertEqual(z.read(z.namelist()[0]), (self.source / self.rel).read_bytes())
        with self.assertRaises(FileExistsError):
            module.make_mod_zip(self.source, archive, self.manifest)

    def test_wrong_archive_never_writes(self):
        (self.source / self.rel).write_bytes(b"English-replacement")
        with self.assertRaisesRegex(ValueError, "SHA256 mismatch"):
            self.run_install()
        self.assertFalse(self.destination.exists())

    def test_missing_archive_never_writes(self):
        (self.source / self.rel).unlink()
        with self.assertRaisesRegex(ValueError, "Missing original"):
            self.run_install()
        self.assertFalse(self.destination.exists())

    def test_verify_never_installs(self):
        with self.assertRaisesRegex(ValueError, "not installed"):
            self.run_install(True)
        self.assertFalse(self.destination.exists())

    def test_refuse_different_existing_resource(self):
        dest = self.destination / "gamedata/sounds" / self.target
        dest.parent.mkdir(parents=True)
        dest.write_bytes(b"preserve-me")
        with self.assertRaisesRegex(ValueError, "different resource"):
            self.run_install()
        self.assertEqual(dest.read_bytes(), b"preserve-me")

    def test_private_namespace_and_no_traversal(self):
        for target in ("../escape.ogg", "characters_voice/human/killer_1/attack.ogg", "characters_voice/trio_voice_ru/killer_3/attack.ogg"):
            self.row["target"] = target
            self.save()
            with self.assertRaises(ValueError):
                self.run_install()
        self.assertFalse(self.destination.exists())


if __name__ == "__main__":
    unittest.main()
