"""Blender -b --factory-startup --python-exit-code 1 -P tests/m19c_blades/check.py [-- --sheet]"""
from collections import defaultdict
from pathlib import Path
import runpy
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path('tools').resolve()))
from rig19 import blades, body, look

model = runpy.run_path('tools/prince/model.py')
source = list(model['frames']())
Z = Vector((0,0,1))


def check(actor, frames, scale):
    clips = defaultdict(list)
    errors, heights, turns, wrists = [], [], [], []
    cloth, clearances = [], []
    assert len(frames) == len(source) == 757
    for (name,m),(original,src) in zip(frames,source):
        i = len(clips.get(name,()))
        assert name == original and tuple(m) == tuple(src)
        assert np.isfinite(list(m.values())).all()
        if name in blades.REACTIONS:
            if not scale:
                assert m == src
            continue
        arm = scale.arm if scale else 1
        leg = scale.leg if scale else 1
        for side in 'LR':
            foot = m['Foot'+side].translation
            assert foot.z == 9 and (not i or foot == clips[name][0]['Foot'+side].translation)
            for bone,length,goal in [('Arm',30*arm,m['Cuff'+side].translation),
                                     ('Thigh',45*leg,m['Shin'+side].translation),
                                     ('Shin',43*leg,foot)]:
                errors.append(((m[bone+side]@(length*Z)-goal).length,name,i,bone))
        errors.append(((m['CuffR']@(27*arm*Z)-m['Sword'].translation).length,name,i,'grip'))
        if not scale:
            errors.append(((m['Chest']@Vector((0,-20,30))-m['ArmR'].translation).length,name,i,'shoulder'))
        tip = m['Sword']@(112*Z)
        hand = m['CuffL']@(27*arm*Z)
        clearances.append(((m['Sword'].translation-hand).length,name,i))
        if scale:
            cloth.append((min((m['Cape6']@Vector(v)).z for v in parts['Cape6'][0]),name,i))
        heights.append((tip.z,name,i))
        wrists.append((np.degrees((m['Sword'].to_3x3()@Z).angle(m['CuffR'].to_3x3()@Z)),name,i))
        if i:
            turns.append(((tip-clips[name][-1]['Sword']@(112*Z)).length,name,i))
        clips[name].append(m)
    for name,prev in blades.LINKS.items():
        assert clips[name][0] == clips[prev][39 if prev=='strike' else 47]
    print(actor,bool(scale),'joint',max(errors),'tip',min(heights),'step',max(turns),'wrist',max(wrists))
    print('cape',min(cloth, default=None),'free hand',min(clearances))
    assert max(errors)[0] < .001
    assert min(heights)[0] > 0 and (not scale or min(cloth)[0] > 0)
    assert min(clearances)[0] > 30 and max(wrists)[0] < 40
    assert max(turns)[0] < 72
    for name in ('strike','critical','riposte',*blades.LINKS):
        for key in ('Waist','Chest','Head','ArmL','CuffL','ArmR','CuffR','Sword','FootL','FootR'):
            assert clips[name][-1][key] == clips['idle'][0][key], (name,key)
    return clips


def preview(m):
    points,faces,colors = [],[],[]
    for bone,(verts,tris,rgb) in parts.items():
        faces.extend(tuple(i+len(points) for i in f) for f in tris)
        points.extend(m[bone]@Vector(v) for v in verts)
        colors.extend(rgb)
    tree = BVHTree.FromPolygons(points,faces,all_triangles=True)
    tile = np.full((270,400,4),.18,dtype='f')
    tile[:,:,3] = 1
    light = Vector((.45,-.45,.85)).normalized()
    palette = {c:(np.array(list(bytes.fromhex(c)))/255)**2.2 for c in set(colors)}
    for y in range(270):
        for x in range(400):
            _,normal,index,_ = tree.ray_cast((x-190,-500,y-6),(0,1,0))
            if index is not None:
                tile[y,x,:3] = palette[colors[index]]*(.4+.6*max(0,normal.dot(light)))
    return tile



def tip(m):
    return m['Sword']@(112*Z)


rows = []
reference = defaultdict(list)
for name,m in source:
    reference[name].append(m)
assert blades.personalize(1,source) == source
for actor in (2,11):
    motion = blades.personalize(actor,source)
    standard = check(actor,motion,None)
    for name,clip in standard.items():
        if name in blades.REACTIONS: continue
        assert max((tip(a)-tip(b)).length for a,b in zip(clip,reference[name])) > 35, name
    reference = standard
    parts,frames = body.adapt(look.dress(model['parts'],actor),motion,actor)
    clips = check(actor,frames,body._BUILDS[actor])
    _,baseline = body.adapt(model['parts'],source,actor)
    for name in ['strike','critical','riposte',*blades.LINKS]:
        i = round(.6*(len(clips[name])-1))
        src = [m for n,m in source if n==name][i]
        assert src['Sword'] == standard[name][i]['Sword']
        expected = [m for n,m in baseline if n==name][i]
        for z in (0,10,112):
            assert (expected['Sword']@(z*Z)-clips[name][i]['Sword']@(z*Z)).length < .001
    if '--sheet' in sys.argv:
        for samples in [[('idle',0),('strike',19),('strike',30),('critical',25),('critical',46)],
                        [(n,len(clips[n])-1) for n in blades.ENDINGS[actor]]]:
            rows.append(np.hstack([preview(clips[n][i]) for n,i in samples]))
if rows:
    sheet = np.vstack(rows[::-1])
    out = Path('builds/m19c-blades.png').resolve()
    out.parent.mkdir(exist_ok=True)
    image = bpy.data.images.new('blades',sheet.shape[1],sheet.shape[0],float_buffer=True)
    image.pixels.foreach_set(sheet.ravel())
    image.save(filepath=str(out))
print('PASS')
