"""Exercise the reversible QML pack lifecycle against an isolated temporary tree."""
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "mods/ru-keyboard/install-ui.sh"
REL = Path("packs/en/Skins/Embedded/EmbeddedMain.qml")


class LifecycleTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="prime4-ui-lifecycle-")
        self.root = Path(self.temp.name)
        self.mod = self.root / "mod"
        self.ui = self.root / "ui"
        self.dest = self.ui / REL
        self.patch = self.mod / "native-pack/Skins/Embedded/EmbeddedMain.qml"
        self.hashes = self.mod / "native-pack/hashes.txt"
        self.dest.parent.mkdir(parents=True)
        self.patch.parent.mkdir(parents=True)
        self.original = b"stock QML\n" + b"x" * 700_000
        self.translated = b"translated QML\n" + b"y" * 700_000
        self.dest.write_bytes(self.original)
        self.patch.write_bytes(self.translated)
        self.hashes.write_text(f"original={self.digest(self.original)}\ntranslated={self.digest(self.translated)}\n")

    def tearDown(self):
        self.temp.cleanup()

    @staticmethod
    def digest(value):
        return hashlib.sha256(value).hexdigest()

    def run_action(self, action, expect=0):
        env = os.environ | {
            "ENGINEX_MOD_DIR": str(self.mod),
            "ENGINEX_UI_ROOT": str(self.ui),
            "ENGINEX_MOD_ACTION": action,
        }
        run = subprocess.run(["/bin/sh", str(SCRIPT)], env=env, capture_output=True, text=True)
        self.assertEqual(run.returncode, expect, run.stderr or run.stdout)
        return run

    def test_install_disable_restores_exact_source(self):
        self.run_action("start")
        self.assertEqual(self.dest.read_bytes(), self.translated)
        backup = self.ui / "ru-keyboard-backup/EmbeddedMain.qml"
        self.assertEqual(backup.read_bytes(), self.original)
        self.run_action("start")  # idempotent on service boot
        self.run_action("stop")
        self.assertEqual(self.dest.read_bytes(), self.original)
        self.assertFalse((self.ui / "ru-keyboard-backup").exists())

    def test_refuses_unrecognized_resource_without_changing_it(self):
        changed = b"third-party QML"
        self.dest.write_bytes(changed)
        self.run_action("start", expect=1)
        self.assertEqual(self.dest.read_bytes(), changed)
        self.assertFalse((self.ui / "ru-keyboard-backup").exists())

    def test_refuses_another_overlay(self):
        overlay = self.ui / "mods-overlay/Skins/Embedded/EmbeddedMain.qml"
        overlay.parent.mkdir(parents=True)
        overlay.write_text("other mod")
        self.run_action("start", expect=1)
        self.assertEqual(self.dest.read_bytes(), self.original)

    def test_does_not_overwrite_changes_after_install(self):
        self.run_action("start")
        changed = b"changed after install"
        self.dest.write_bytes(changed)
        self.run_action("stop", expect=1)
        self.assertEqual(self.dest.read_bytes(), changed)
        self.assertEqual((self.ui / "ru-keyboard-backup/EmbeddedMain.qml").read_bytes(), self.original)


if __name__ == "__main__":
    unittest.main()
