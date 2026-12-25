"""Shared 27-bone motion bank. No character copies of the animation keys."""
from pathlib import Path
import sys
import importlib

ACTORS = {1: 'Adrian', 2: 'Roland', 11: 'Kyle'}
WEAPONS = {3:('lance','lance'),4:('axe','axe'),5:('bow','arrow'),14:('fist','arrow'),
           7:('magic','arcane'),10:('staff','arcane'),26:('dragon','arcane')}
STYLES = {2:'blades',11:'blades',3:'guards',4:'guards',5:'strikers',14:'strikers',
          7:'mystics',10:'mystics',26:'mystics'}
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
    if '--steps' in sys.argv:
        base = Path(f'builds/rig19/steps{actor}')
        dst = Path(f'game/assets/rig19/steps{actor}')
    if '--responses' in sys.argv:
        base = Path(f'builds/rig19/responses{actor}')
        dst = Path(f'game/assets/rig19/responses{actor}')
    for mode in ('foe','ride','raider'):
        if '--'+mode in sys.argv:
            base = Path(f'builds/rig19/{mode}{actor}')
            dst = Path(f'game/assets/rig19/{mode}{actor}')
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
        motion=importlib.import_module(STYLES[actor]).personalize(actor,motion)
        if actor==4:
            from landing import personalize
            motion=personalize(actor,motion)
        if [name for name,_ in motion]!=sequence:
            raise ValueError('Weapon changed clip timing')
        if tuple(parts)[:len(bones)]!=bones:
            raise ValueError('Original bone order changed')
        bones=tuple(parts)
    elif actor!=1:
        from look import dress
        from body import adapt
        source=[name for name,_ in motion]
        motion=importlib.import_module(STYLES[actor]).personalize(actor,motion)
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
    starts={}
    for i,(name,_) in enumerate(motion):
        starts.setdefault(name,i)
    for after,before in [('follow','strike'),('miss','strike'),('second','strike'),
                         ('draw','critical'),('finish','critical')]:
        end=motion[starts[before]+(39 if before=='strike' else 47)][1]
        start=motion[starts[after]][1]
        for bone in bones:
            if not np.allclose(start[bone],end[bone],rtol=0,atol=1e-5):
                raise ValueError((actor,after,bone,'Broken link'))
    return parts,motion


def responses(actor, motion):
    import numpy as np
    clips = {'flinch':('light','heavy','armor','fall'),
             'evade':('duck','lean','step'), 'defend':('shield','parry','ready')}
    idle = next(pose for name,pose in motion if name=='idle')
    result = []
    for module, names in clips.items():
        bank = list(importlib.import_module(module).build(actor,motion))
        if [name for name,_ in bank]!=[key for key in names for _ in range(21)]:
            raise ValueError((actor,module,'Invalid reaction bank'))
        for i,(name,pose) in enumerate(bank):
            if tuple(pose)!=tuple(idle) or not np.isfinite(np.array(list(pose.values()))).all():
                raise ValueError((actor,name,i,'Invalid skeleton'))
            if i%21==0 or (i%21==20 and name!='fall'):
                for bone in idle:
                    if not np.allclose(pose[bone],idle[bone],rtol=0,atol=1e-4):
                        raise ValueError((actor,name,i,bone,'Broken stance'))
        result.extend(bank)
    return result
