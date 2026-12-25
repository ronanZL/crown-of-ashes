"""Run with python tests/m19_runtime/fixtures.py [godot-console.exe]."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[2]
engine = sys.argv[1] if len(sys.argv) > 1 else r"D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe"
(root / "builds").mkdir(exist_ok=True)
with tempfile.TemporaryDirectory(dir=root / "builds") as tmp:
    project = Path(tmp) / "game"
    shutil.copytree(root / "game", project, ignore=shutil.ignore_patterns(".godot"))
    source = project / "assets/prince"
    rigs = project / "assets/rig19"
    for hero in (2, 11):
        folder = rigs / f"hero{hero}"
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir(parents=True)
        shutil.copy(source / "edge160.png", folder)
        data = (source / "edge_frames160.gd").read_text(encoding="utf8")
        if hero == 2:
            shutil.copy(source / "edge160b.png", folder)
        else:
            # Exercise single-page addressing only. These samples are not visual references.
            rows = data.splitlines()
            for i, row in enumerate(rows):
                if row.count(",") == 7 and row.endswith(", 1],"):
                    rows[i] = rows[3]
            data = "\n".join(rows)
        (folder / "edge_frames160.gd").write_text(data, encoding="utf8")

    def run(*args, expect=None):
        result = subprocess.run([engine, "--headless", "--path", project, *args],
                                env=dict(os.environ, APPDATA=tmp), timeout=180,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                encoding="utf8", errors="replace")
        if result.returncode or "ERROR" in result.stdout or (expect and expect not in result.stdout):
            print(result.stdout[-3000:])
            raise SystemExit(1)
        if expect:
            print(expect, flush=True)

    run("--import")
    script = Path(__file__).with_name("check.gd").resolve()
    run("--script", script, "--", "fixtures", expect="M19_RUNTIME_OK fixtures")
    (rigs / "hero2/edge160b.png.import").unlink()
    (rigs / "hero2/edge160b.png").unlink()
    (rigs / "hero11/edge_frames160.gd").unlink()
    run("--script", script, "--", "missing", expect="M19_RUNTIME_OK missing")
