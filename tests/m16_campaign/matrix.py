"""Repeat the same 50 deployments against both policies in isolated test saves."""
from pathlib import Path
import argparse
import concurrent.futures
import sys
import json
import re

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests"))
from m15_campaign.matrix import exercise

def play(case):
    seed, route, port, tactical, folder = case
    row = exercise(case)
    name = f"{seed}-{'port' if port else 'snow'}-{route}-{'tactical' if tactical else 'classic'}"
    log = (folder / (name+'.log')).read_text(encoding="utf8", errors="replace")
    errors = [s for s in log.splitlines() if "ERROR:" in s]
    defeat = len(errors)==1 and errors[0].startswith('ERROR: defeat T') and row['exit']==1
    row['status'] = 'ending' if row['complete'] else 'defeat' if defeat else 'fault'
    row['case'] = name
    row['errors'] = errors
    return row

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--workers',type=int,default=5)
    parser.add_argument('--count',type=int,default=50)
    parser.add_argument('--case',action='append',help='Replay a case such as 51-port-A-tactical')
    args = parser.parse_args()
    dst = ROOT / ("builds/m16-replay" if args.case else "builds/m16-matrix")
    dst.mkdir(exist_ok=True, parents=True)
    cases = [(47+i,'ABCS'[i%4],i%8 in (1,3,4,6),t,dst) for i in range(args.count) for t in [False,True]]
    if args.case:
        cases = []
        for label in args.case:
            match = re.fullmatch(r'(\d+)-(port|snow)-([ABCS])-(classic|tactical)',label)
            if not match:
                parser.error("Invalid case: " + label)
            seed, site, route, policy = match.groups()
            cases.append((int(seed),route,site=="port",policy=="tactical",dst))
    with concurrent.futures.ThreadPoolExecutor(args.workers) as pool:
        results = list(pool.map(play,cases))
    lines = ['种子\t难度\t第九章\t计划议案\t已结算章节数（含序章）\t结果']
    for r in results:
        outcome = {'ending':'后日谈','fault':'异常','defeat':'战败'}[r['status']]
        if r['status']=='defeat':
            msg = r['errors'][0]
            outcome = '第%d章 '%len(r['chapters'])+msg.split('defeat ')[1].split(' ')[0]+' '+re.split(r'[}\]] ',msg)[-1]
        lines.append('\t'.join([str(r['seed']),'战术' if r['tactical'] else '经典','金港' if r['harbor'] else '雪堡',r['route'],str(len(r['chapters'])),outcome]))
    (dst/'results.tsv').write_text('\n'.join(lines)+'\n',encoding='utf8')
    (dst/'summary.json').write_text(json.dumps(results,ensure_ascii=False),encoding='utf8')
    for policy in (False,True):
        print("tactical",policy,{k:sum(r['status']==k and r['tactical']==policy for r in results) for k in ('ending','defeat','fault')})
    sys.exit(int(any(r['status']=='fault' for r in results)))
