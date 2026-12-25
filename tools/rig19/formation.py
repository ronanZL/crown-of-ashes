"""Bake horse and rider together for correct depth at the saddle and reins."""
from itertools import groupby
from mathutils import Matrix, Vector
from pipeline import responses

ATTACK = ('strike','critical','follow','second','draw','finish','miss','riposte')


def assemble(actor, parts, motion, mounted, hostile):
    if hostile:
        import foe
        parts = foe.dress(actor, parts)
    motion = motion + responses(actor, motion)
    if mounted:
        import horse, rider
        parts, motion = rider.mount(actor, parts, motion)
        parts = {**parts, **horse.parts()}
        idle = motion[0][1]
        for clip in ('start','rear','brake','back'):
            for j in range(17):
                pose = rider.balance(idle,clip,j/16) if clip!='back' else idle
                motion.append((clip,pose))
    assert len(parts)<=64
    samples=[]
    for name,group in groupby(motion, key=lambda pair:pair[0]):
        bank=[pose for _,pose in group]
        # Keep .60 exact, preserve the original branch pose for chained attacks.
        last=30 if name in ATTACK else (16 if name=='idle' or name in ('start','rear','brake','back') else 12)
        if name in ('strike','critical'): last=40
        if hostile and name in ('cool','flash','boss','somber','tired'): continue
        for j in range(last+1):
            t=j/last
            idx=round(t*(len(bank)-1))
            if name in ('strike','critical') and j==round(.78*last):
                idx=39 if name=='strike' else 47
            pose=bank[idx]
            if mounted:
                clip,phase=steed(name,t,actor)
                mount,seat=horse.pose(clip,phase)
                root=Matrix.Translation(Vector(seat)-Vector((0,0,160)))
                pose={**{key:root@mat for key,mat in pose.items()},**mount}
            assert pose.keys()==parts.keys(),name
            samples.append((name,pose))
    return parts,samples


def steed(name,t,actor):
    if name in ('start','rear','brake','back','idle','fall'): return name,t
    if name in ('heavy','armor','light','hurt'): return 'hit',t
    if name in ('shield','parry','step'): return 'brake',t
    if name in ATTACK and actor!=5:
        if t<.6:
            return 'run',t/.6
        return 'brake',(t-.6)/.4
    return 'idle',t
