"""Build and inspect an isolated APK without replacing the coordinator's output."""
import sys
import tempfile
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/android"))
import build


def main():
    build.HOME.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=build.HOME) as directory:
        work = Path(directory)
        build.export(work, bridge=True)
        build.add_bridge(work)
        apk = work / "bridge.apk"
        build.sign(work, apk)
        build.check_contents(apk, bridge=True)
        print("BRIDGE_APK_OK")


if __name__ == "__main__":
    main()
