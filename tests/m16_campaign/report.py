"""Keep the first attempt and optional replays side by side, without rerolling losses."""
import argparse
import csv
import json
import re
from collections import Counter
from pathlib import Path


def replay(path):
    log = path.read_text(encoding="utf8")
    errors = [line for line in log.splitlines() if "ERROR:" in line]
    if len(errors) == 1 and errors[0].startswith("ERROR: defeat T"):
        return "战败", len(re.findall(r"^结算 ", log, re.M)), errors[0]
    if not errors and "FULL_RUN_OK" in log and len(re.findall(r"^结算 ", log, re.M)) == 20:
        return "后日谈", 20, ""
    raise ValueError(f"Unresolved replay {path}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("first", type=Path, help="Initial matrix folder containing summary.json")
    parser.add_argument("replays", type=Path, help="Only completed --case runs with verified exit status")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    items = json.loads((args.first / "summary.json").read_text(encoding="utf8"))
    if len(items) != 100 or len({x["case"] for x in items}) != 100:
        raise ValueError("Expected 100 distinct attempts")
    result, totals = [], Counter()
    for x in items:
        policy = "战术" if x["tactical"] else "经典"
        branch = x["route"]
        case = x["case"]
        done = len(x["chapters"])
        msg = x["errors"][0] if x["errors"] else ""
        state = {"defeat": "战败", "ending": "后日谈", "fault": "中断"}[x["status"]]
        final, count, note = state, done, msg
        if state == "中断":
            final, count, note = replay(args.replays / (case + ".log"))
            totals["复测"] += 1
        totals[policy, final] += 1
        totals[branch, final] += 1
        if final == "战败":
            totals["败于", count] += 1
            note = "第%d章 %s %s" % (count, note.split("defeat ")[1].split()[0], re.split(r"[}\]] ", note)[-1])
        result.append([case, x["seed"], policy, "金港" if x["harbor"] else "雪堡",
                       branch, done, state, msg if state == "中断" else "", count, final, note or "—"])
    with args.output.open("w", encoding="utf8", newline="") as stream:
        out = csv.writer(stream, delimiter="\t", lineterminator="\n")
        out.writerow(["用例", "种子", "敌军", "第九章", "计划议案", "首跑结算数", "首跑", "中断信息",
                      "最终结算数", "最终", "失败原因"])
        out.writerows(result)
    print(totals)


if __name__ == "__main__":
    main()
