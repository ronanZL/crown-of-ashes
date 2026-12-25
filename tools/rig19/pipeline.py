"""Shared 27-bone motion bank. No character copies of the animation keys."""
from pathlib import Path
import sys
import importlib

ACTORS = {1: 'Adrian', 2: 'Roland', 11: 'Kyle'}
WEAPONS = {3:('lance','lance'),4:('axe','axe'),5:('bow','arrow'),14:('fist','arrow'),
           7:('magic','arcane'),10:('staff','arcane'),26:('dragon','arcane')}
ACTORS.update({i:kind.title() for i,(kind,_) in WEAPONS.items()})


def traces(actor,motion):
    kind,module=WEAPONS[actor]
    point=importlib.import_module(module).point
    return [[round(float(x),2) for v in point(kind,pose) for x in (v.x,-v.z)]
            for _,pose in motion]


CLIPS = ('idle','strike','critical','follow','second','draw','finish','miss','riposte',
         'hurt','block','dodge','defeat','cool','flash','boss','somber','tired')


def options():
    args = [s for s in sys.argv if s.startswith('--actor=')]
    actor = int(args[0].split('=')[1]) if args else 1
    if actor not in ACTORS:
        raise ValueError('Unknown rig actor')
    base = Path('builds')
    dst = Path('game/assets/prince')
    if actor!=1:
        base /= f'rig19/hero{actor}'
        dst = Path(f'game/assets/rig19/hero{actor}')
    base.mkdir(parents=True,exist_ok=True)
    return actor,base,dst


def bind(actor,parts,frames):
    import numpy as np
    motion=list(frames)
    bones=tuple(parts)
    if actor in WEAPONS:
        kind,module=WEAPONS[actor]
        sequence=[name for name,_ in motion]
        parts,motion=importlib.import_module(module).bind(kind,parts,motion)
        if [name for name,_ in motion]!=sequence:
            raise ValueError('Weapon changed clip timing')
        if tuple(parts)[:len(bones)]!=bones:
            raise ValueError('Original bone order changed')
        bones=tuple(parts)
    elif actor!=1:
        from look import dress
        from body import adapt
        source=[name for name,_ in motion]
        parts,motion=adapt(dress(parts,actor),motion,actor)
        if source!=[name for name,_ in motion]:
            raise ValueError('Retargeting changed clip timing')
    if tuple(parts)!=bones or len(bones)>32:
        raise ValueError('Bone order or shader capacity mismatch')
    if tuple(dict.fromkeys(name for name,_ in motion))!=CLIPS:
        raise ValueError('Incomplete motion bank')
    for i,(name,pose) in enumerate(motion):
        if set(pose)!=set(bones) or not np.isfinite(np.array([pose[b] for b in bones])).all():
            raise ValueError((name,i,'Invalid pose'))
    return parts,motion
