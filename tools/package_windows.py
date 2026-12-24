"""Package a tested local Windows build and verify it outside the project."""
import argparse
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

from dev import BUILD, ROOT


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("milestone", choices=[f"M{i}" for i in range(4, 13)])
    tag = parser.parse_args().milestone
    target = ROOT / "builds" / f"CrownOfAshes-{tag}-Windows-x64.zip"
    with tempfile.TemporaryDirectory(dir=target.parent) as tmp:
        folder = Path(tmp)
        archive = folder / target.name
        with ZipFile(archive, "w", ZIP_DEFLATED, compresslevel=6) as package:
            for src in [BUILD, BUILD.with_suffix(".pck")]:
                package.write(src, src.name)
        with ZipFile(archive) as package:
            package.extractall(folder)
        result = subprocess.run([folder / BUILD.name, "--audio-driver", "Dummy", "--quit-after",
                                 "180", "--", "--smoke"], cwd=folder, capture_output=True,
                                timeout=60, creationflags=subprocess.CREATE_NO_WINDOW)
        log = (result.stdout + result.stderr).decode("utf8", "replace")
        print(log)
        if result.returncode or "ERROR:" in log or "COA_FRONTIER_OK" not in log or "COA_SMOKE_OK Windows" not in log:
            raise SystemExit("Extracted Windows package failed the smoke test")
        archive.replace(target)
    print(target, target.stat().st_size)


if __name__ == "__main__":
    main()
