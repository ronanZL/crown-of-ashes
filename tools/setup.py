"""Install pinned portable tools, without changing the system PATH."""
from pathlib import Path
import hashlib
import os
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(os.environ.get("COA_TOOLS", r"D:\develop\game-tools")).resolve()
CACHE = ROOT / "downloads"
GODOT = ROOT / "godot-4.8"
TEMPLATES = GODOT / "editor_data/export_templates/4.8.stable"
EXE = {
    "godot": GODOT / "Godot_v4.8-stable_win64.exe",
    "templates": TEMPLATES / "windows_release_x86_64.exe",
    "blender": ROOT / "blender-4.5.18-windows-x64/blender.exe",
    "krita": ROOT / "krita-x64-5.3.5/bin/krita.exe",
    "sprite": ROOT / "libresprite-1.3/libresprite.exe",
}
BASE = "https://godot-releases.nbg1.your-objectstorage.com/4.8-stable/Godot_v4.8-stable_"
PACKAGES = {
    "godot": (BASE + "win64.exe.zip", "a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001"),
    "templates": (BASE + "export_templates.tpz", "b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78"),
    "blender": ("https://mirrors.nju.edu.cn/blender/release/Blender4.5/blender-4.5.18-windows-x64.zip", "a30713554b8fe83e92114d7792a75cbc5204333b6edd886852c82195572a6c34"),
    "krita": ("https://mirrors.bfsu.edu.cn/kde/stable/krita/5.3.5/krita-x64-5.3.5.zip", "9a14d5c6330516d803f8a67c7edde50a49261064ec1e0f8318c75f35dfcf3e50"),
    "sprite": ("https://github.com/LibreSprite/LibreSprite/releases/download/v1.3/libresprite-v1.3-windows-x86_64.zip", "8408d2f962121948e9fbee053756b5e1e7e88d6d645120574d13fca66d475874"),
}


def matches(file, expected):
    if not file.is_file():
        return False
    with file.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest() == expected


def install(name):
    url, expected = PACKAGES[name]
    archive = CACHE / ("templates-4.8.tpz" if name == "templates" else url.split("/")[-1])
    CACHE.mkdir(parents=True, exist_ok=True)
    if not matches(archive, expected):
        temp = archive.with_suffix(".download")
        subprocess.run(["curl.exe", "-fL", "--retry", "3", "--connect-timeout", "25",
                        "-o", temp, url], check=True)
        if not matches(temp, expected):
            raise ValueError(f"SHA-256 mismatch: {temp}")
        temp.replace(archive)
    destination = {"godot": GODOT, "sprite": EXE["sprite"].parent}.get(name, ROOT)
    stamp = ROOT / f".{name}-{expected}.installed"
    needed = [EXE[name]]
    if name == "templates":
        needed.extend(TEMPLATES / f"windows_{mode}_x86_64{suffix}.exe"
                      for mode in ("debug", "release") for suffix in ("", "_console"))
    if not stamp.exists() or not all(p.is_file() for p in needed):
        with zipfile.ZipFile(archive) as package:
            if name == "templates":
                TEMPLATES.mkdir(exist_ok=True, parents=True)
                for member in package.namelist():
                    if (member.startswith("templates/windows_") and "x86_64" in member) or member == "templates/version.txt":
                        with package.open(member) as src, (TEMPLATES / Path(member).name).open("wb") as dst:
                            shutil.copyfileobj(src, dst)
            else:
                package.extractall(destination)
        if name == "godot":
            (GODOT / "_sc_").touch()
        for path in needed:
            if not path.is_file():
                raise FileNotFoundError(path)
        stamp.touch()
    print(f"OK {name} {EXE[name]}", flush=True)


if __name__ == "__main__":
    for tool in sys.argv[1:] or PACKAGES:
        install(tool)
