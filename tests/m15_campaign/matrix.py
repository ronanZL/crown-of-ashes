"""固定策略战役压力测试。每个进程使用独立存档，保留失败现场。"""
import argparse
import concurrent.futures
from pathlib import Path
import json
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from setup import EXE


def exercise(case):
    seed, route, harbor, tactical, folder = case
    label = f"{seed}-{'port' if harbor else 'snow'}-{route}-{'tactical' if tactical else 'classic'}"
    cmd = [EXE["godot"], "--headless", "--path", "game", "--fixed-fps", "60",
           "--script", "../tests/integration/full_run.gd", "--quit-after", "3600",
           "--", f"--seed={seed}", "--branch-" + route]
    if harbor:
        cmd.append("--harbor")
    if tactical:
        cmd.append("--tactical")
    try:
        p = subprocess.run(cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=240)
        log = p.stdout
        code = p.returncode
    except subprocess.TimeoutExpired as error:
        log = error.stdout or b""
        code = -1
    (folder / (label + ".log")).write_bytes(log)
    data = log.decode("utf-8", "replace")
    chapters = re.findall(r"^结算 (\d+) T(\d+) .*?\[(\d+), (\d+), (\d+)\] 等级 (.*)$", data, re.M)
    errors = [line for line in data.splitlines() if "ERROR:" in line]
    ok = code == 0 and not errors and "FULL_RUN_OK" in data and len(chapters) == 20
    fault = code not in [0, 1] or "SCRIPT ERROR:" in data or (not ok and not errors)
    result = dict(seed=seed, route=route, harbor=harbor, tactical=tactical, complete=ok,
                  fault=fault, exit=code, chapters=chapters, error=errors[:1])
    print(label, "pass" if ok else "fault" if fault else "stopped", len(chapters), errors[:1], flush=True)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--workers", type=int, default=4)
    parser.add_argument("--count", type=int, default=20)
    parser.add_argument("--tactical", action="store_true")
    parser.add_argument("--out", default="m15-matrix")
    args = parser.parse_args()
    folder = ROOT / "builds" / args.out
    folder.mkdir(parents=True, exist_ok=True)
    cases = [(47 + i, "ABCS"[i % 4], (i % 8) in (1, 3, 4, 6), args.tactical, folder)
             for i in range(args.count)]
    with concurrent.futures.ThreadPoolExecutor(args.workers) as pool:
        results = list(pool.map(exercise, cases))
    (folder / "summary.json").write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    print("Finished", sum(r["complete"] for r in results), "of", len(results))
    sys.exit(int(any(not r["complete"] for r in results)))
