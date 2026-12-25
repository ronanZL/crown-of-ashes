"""Run from the repository root. Supply Pillow, numpy and moderngl to Python."""
import argparse
from pathlib import Path
import subprocess
import sys
import tempfile
from pipeline import ACTORS, WEAPONS


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--blender',default='D:/develop/game-tools/blender-4.5.18-windows-x64/blender.exe')
    parser.add_argument('--actors',type=int,nargs='+',choices=ACTORS,default=[2,11,*WEAPONS])
    parser.add_argument('--check',action='store_true',help='Compare regenerated files without replacing game assets')
    variant=parser.add_mutually_exclusive_group()
    variant.add_argument('--responses',action='store_true',help='Bake individual defensive actions')
    variant.add_argument('--steps',action='store_true',help='Bake separate melee footwork pages')
    groups={'foe':[3,1,2,4,5,7],'ride':[3,1,4,5],'raider':[3,1,4,5]}
    for mode in groups:
        variant.add_argument('--'+mode,action='store_true')
    args=parser.parse_args()
    extra=['--steps'] if args.steps else []
    for mode,ids in groups.items():
        if getattr(args,mode):
            extra=['--'+mode]
            if '--actors' not in sys.argv: args.actors=ids
            if set(args.actors)-set(ids): parser.error('Unsupported formation')
    if args.responses:
        extra=['--responses']
        if '--actors' not in sys.argv:
            args.actors=list(ACTORS)
    if args.steps and '--actors' not in sys.argv:
        args.actors=[1,2,11,3,4,14]
    if args.steps and set(args.actors)-{1,2,11,3,4,14}:
        parser.error('Footwork requires melee actors')
    for actor in args.actors:
        flag=f'--actor={actor}'
        subprocess.run([args.blender,'-b','--factory-startup','--python-exit-code','1',
                        '-P','tools/prince/bake.py','--',flag,*extra],check=True)
        target=Path('game/assets/prince' if actor==1 else f'game/assets/rig19/hero{actor}')
        for mode in groups:
            if getattr(args,mode): target=Path(f'game/assets/rig19/{mode}{actor}')
        if args.steps:
            target=Path(f'game/assets/rig19/steps{actor}')
        if args.responses:
            target=Path(f'game/assets/rig19/responses{actor}')
        with tempfile.TemporaryDirectory(dir='builds') as folder:
            subprocess.run([sys.executable,'tools/prince/render.py',flag,*extra,'--out='+folder],check=True)
            files=sorted(Path(folder).iterdir())
            if not {'edge160.png','edge_frames160.gd'} <= {p.name for p in files}:
                raise SystemExit('Incomplete output')
            if args.check:
                for p in files:
                    dest=target/p.name
                    same=(p.read_text()==dest.read_text() if p.suffix=='.gd' else p.read_bytes()==dest.read_bytes())
                    if not same:
                        raise SystemExit('Mismatch: '+str(dest))
            else:
                target.mkdir(parents=True,exist_ok=True)
                for p in files:
                    p.replace(target/p.name)
        print('RIG19_OK',actor,ACTORS[actor])


if __name__=='__main__':
    main()
