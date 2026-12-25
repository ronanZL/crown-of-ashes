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
    args=parser.parse_args()
    for actor in args.actors:
        flag=f'--actor={actor}'
        subprocess.run([args.blender,'-b','--factory-startup','--python-exit-code','1',
                        '-P','tools/prince/bake.py','--',flag],check=True)
        target=Path('game/assets/prince' if actor==1 else f'game/assets/rig19/hero{actor}')
        with tempfile.TemporaryDirectory(dir='builds') as folder:
            subprocess.run([sys.executable,'tools/prince/render.py',flag,'--out='+folder],check=True)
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
