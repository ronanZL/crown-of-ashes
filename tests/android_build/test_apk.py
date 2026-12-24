"""Integration tests against the most recent local M11 debug build."""
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/android"))
import build


class AndroidBuild(unittest.TestCase):
    def test_signed_package(self):
        apk = build.HOME / "CrownOfAshes-M11-debug.apk"
        with tempfile.TemporaryDirectory(dir=build.HOME) as directory:
            work = Path(directory)
            build.sign(work, apk, verify_only=True)
            build.check_contents(apk)
            changed = work / "changed.apk"
            shutil.copy2(apk, changed)
            with ZipFile(changed, "a") as package:
                package.writestr("assets/changed", b"test")
            with self.assertRaisesRegex(SystemExit, "Invalid APK signature"):
                build.sign(work, changed, verify_only=True)

    def test_missing_scene(self):
        with tempfile.TemporaryDirectory(dir=build.HOME) as directory:
            apk = Path(directory) / "missing.apk"
            with ZipFile(apk, "w") as package:
                package.writestr("assets/scenes/start.tscn.remap", "invalid")
            with self.assertRaisesRegex(ValueError, "Missing resource path"):
                build.check_contents(apk)


if __name__ == "__main__":
    unittest.main()
