"""Build a local Android test APK from tracked game files on Windows."""
import argparse
import hashlib
import os
import re
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools"))
sys.dont_write_bytecode = True
import setup

HOME = setup.ROOT / "android"
JAVA = Path(os.environ.get("COA_JDK", "D:/develop/Java/jdk21")) / "bin"
JAR = HOME / "apksig-8.13.2.jar"


def run(work, label, cmd, marker="", **kwargs):
    kwargs.setdefault("env", dict(os.environ, APPDATA=str(work), LOCALAPPDATA=str(work)))
    result = subprocess.run(cmd, cwd=work, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            timeout=180, creationflags=subprocess.CREATE_NO_WINDOW, **kwargs)
    output = result.stdout.decode("utf8", "replace")
    (work / (label + ".log")).write_bytes(result.stdout)
    if result.returncode or "ERROR:" in output or marker not in output:
        raise SystemExit(f"{label} exit={result.returncode}\n{output[-2000:]}")
    print("PASS", label, marker, flush=True)


def export(work):
    engine = setup.EXE["godot"]
    for exe in (engine, engine.with_name(engine.stem + "_console.exe")):
        shutil.copy2(exe, work)
    (work / "_sc_").touch()
    archive = setup.CACHE / "templates-4.8.tpz"
    if not setup.matches(archive, setup.PACKAGES["templates"][1]):
        raise SystemExit(f"Missing or invalid {archive}")
    with zipfile.ZipFile(archive) as tpz:
        dest = work / "editor_data/export_templates/4.8.stable"
        dest.mkdir(parents=True)
        with tpz.open("templates/android_debug.apk") as src, (dest / "android_debug.apk").open("wb") as dst:
            shutil.copyfileobj(src, dst)
    files = subprocess.check_output(["git", "ls-files", "-z", "game"], cwd=ROOT)
    for path in files.decode().split("\0"):
        if not path or path == "game/export_presets.cfg":
            continue
        (work / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / path, work / path)
    game = work / "game"
    shutil.copy2(HERE / "icon.svg", game)
    config = game / "project.godot"
    with config.open("a", encoding="utf8") as out:
        out.write("""
[application]
config/name="Crown of Ashes M11 Debug"
config/icon="res://icon.svg"
[display]
window/handheld/orientation=0
[input_devices]
pointing/emulate_mouse_from_touch=true
pointing/emulate_touch_from_mouse=false
""")
    cmd = [work / engine.name, "--headless", "--path", game]
    run(work, "import", cmd + ["--import"], "4.8.stable.official.6b1d9928d")
    shutil.copy2(ROOT / "tests/integration/controls.gd", work)
    run(work, "controls", cmd + ["--fixed-fps", "60", "--script", "../controls.gd",
                                 "--quit-after", "600"], "CONTROLS_OK")
    run(work, "smoke", cmd + ["--quit-after", "60", "--", "--smoke"], "COA_SMOKE_OK")
    plugin = game / "addons/coa_export"
    plugin.mkdir(parents=True)
    (plugin / ".gdignore").touch()
    shutil.copy2(HERE / "export.gd", plugin)
    (plugin / "plugin.cfg").write_text(
        '[plugin]\nname="COA"\ndescription="Android"\nauthor="COA"\nversion="1"\nscript="export.gd"\n')
    with config.open("a", encoding="utf8") as out:
        out.write('\n[editor_plugins]\nenabled=PackedStringArray("res://addons/coa_export/plugin.cfg")\n')
    run(work, "export", cmd + ["--editor", "--quit-after", "600", "--",
                               (work / "unsigned.apk").as_posix()], "ANDROID_EXPORT_OK")


def sign(work, apk, verify_only=False):
    if not JAR.exists():
        url = "https://dl.google.com/dl/android/maven2/com/android/tools/build/apksig/8.13.2/"
        subprocess.run(["curl.exe", "-fsSL", url + JAR.name, "-o", work / JAR.name], check=True)
        (work / JAR.name).replace(JAR)
    if not setup.matches(JAR, "c070ed1394629d74641aa0906f60b2ffa1ee77e6366a1f93437f59717b1aeb89"):
        raise SystemExit(f"Invalid SHA-256: {JAR}")
    key = HOME / "m11-debug.p12"
    password = HOME / "m11-debug.secret"
    if not verify_only and not key.exists() and not password.exists():
        with password.open("x") as stream:
            stream.write(secrets.token_hex(24))
    env = dict(os.environ, COA_LOCAL_PASS=password.read_text())
    if not verify_only and not key.exists():
        run(work, "key", [JAVA / "keytool.exe", "-genkeypair", "-alias", "coa",
                          "-keystore", key, "-storetype", "PKCS12", "-keyalg", "RSA",
                          "-keysize", "3072", "-validity", "10000", "-dname", "CN=COA Debug",
                          "-storepass:env", "COA_LOCAL_PASS"], env=env)
    command = [JAVA / "java.exe", "-cp", JAR, HERE / "Sign.java", key, apk]
    if not verify_only:
        command.append(work / "unsigned.apk")
    run(work, "signature", command, "APK_OK", env=env)
    print((work / "signature.log").read_text())


def check_contents(apk):
    with zipfile.ZipFile(apk) as package:
        names = set(package.namelist())
        if len(names) != len(package.infolist()) or package.testzip():
            raise ValueError("Duplicate entry or CRC mismatch")
        required = {"AndroidManifest.xml", "classes.dex", "resources.arsc", "assets/project.binary",
                    "assets/scenes/start.tscn.remap", "assets/scenes/start.gdc",
                    "assets/assets/army.png.import"}
        for abi in ("arm64-v8a", "x86_64"):
            required.add(f"lib/{abi}/libgodot_android.so")
        for name in names:
            if name.startswith("assets/") and name.endswith((".import", ".remap")):
                paths = re.findall(rb'^path[^=]*="res://([^"]+)"', package.read(name), re.M)
                if not paths:
                    raise ValueError(f"Missing resource path in {name}")
                required.update("assets/" + path.decode() for path in paths)
        for name in required:
            if name not in names or not package.getinfo(name).file_size:
                raise ValueError(f"Missing or empty APK entry: {name}")
        if b"coa_export" in package.read("assets/project.binary") or any(
                "coa_export" in name or name.endswith((".p12", ".secret", ".keystore")) for name in names):
            raise ValueError("Unexpected build files")
        print(f"PASS {len(names)} APK entries, {len(required)} required files")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", type=Path, help="check an existing local debug APK")
    args = parser.parse_args()
    HOME.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(dir=HOME))
    print(work, flush=True)
    apk = args.verify.resolve() if args.verify else work / "debug.apk"
    if not args.verify:
        export(work)
    sign(work, apk, bool(args.verify))
    check_contents(apk)
    with apk.open("rb") as stream:
        print("SHA256", hashlib.file_digest(stream, "sha256").hexdigest())
    if not args.verify:
        target = HOME / "CrownOfAshes-M11-debug.apk"
        apk.replace(target)
        apk = target
    print(apk)
    shutil.rmtree(work)


if __name__ == "__main__":
    main()
