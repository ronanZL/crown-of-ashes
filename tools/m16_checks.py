"""Isolate each Godot run, require its own success marker and capture all failures."""
import argparse
import concurrent.futures
import os
import subprocess
import sys
import tempfile
from dev import ENGINE, ROOT, GAME, run, suites, extended_suites

DEST=ROOT/"builds"/"m16-logs"

def check(case):
    name, path, marker, *flags=case
    cmd=[ENGINE,"--headless","--path",GAME,"--fixed-fps","60","--script","../tests/"+path,"--quit-after","4800"]
    if flags:
        cmd+=["--",*flags]
    with tempfile.TemporaryDirectory(prefix=name+"-",dir=DEST) as folder:
        try:
            r=subprocess.run(cmd,cwd=ROOT,capture_output=True,creationflags=subprocess.CREATE_NO_WINDOW,
                timeout=300,env={**os.environ,"APPDATA":folder,"LOCALAPPDATA":folder,"TEMP":folder,"TMP":folder})
            log=r.stdout+r.stderr
            passed=r.returncode==0 and b"ERROR:" not in log and marker.encode() in log
        except subprocess.TimeoutExpired as exc:
            log=(exc.stdout or b"")+(exc.stderr or b"")+b"\nTIMEOUT"
            passed=False
        (DEST/(name+".txt")).write_bytes(log)
        print("PASS" if passed else "FAIL",name,flush=True)
        return passed

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("cases",nargs="*")
    parser.add_argument("--workers",type=int,default=3)
    args=parser.parse_args()
    cases=suites()+extended_suites()
    if args.cases:
        cases=[c for c in cases if c[0] in args.cases]
        if len(cases)!=len(set(args.cases)):
            raise SystemExit("Unknown case")
    DEST.mkdir(exist_ok=True,parents=True)
    run("import",[ENGINE,"--path",GAME,"--headless","--import"])
    with concurrent.futures.ThreadPoolExecutor(args.workers) as pool:
        results=list(pool.map(check,cases))
    print(sum(results),"of",len(results))
    sys.exit(int(not all(results)))

if __name__=="__main__":
    main()
