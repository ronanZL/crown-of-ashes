"""Run from repo root with Blender -b --python-exit-code 1 -P tests/m19b_lance/check.py."""
import runpy
import sys
from pathlib import Path
from collections import defaultdict

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path('tools').resolve()))
from rig19.lance import bind, point

base = runpy.run_path('tools/prince/model.py')
source = list(base['frames']())
parts,bank = bind('lance',base['parts'],source)
assert len(bank)==757 and list(parts)==list(base['parts']) and len(parts)<=32
assert [n for n,_ in source]==[n for n,_ in bank]
for bone,(vs,fs,cs) in parts.items():
    mesh = bpy.data.meshes.new(bone)
    mesh.from_pydata(vs,[],fs)
    mesh.update()
    assert not mesh.validate() and all(p.area>0 for p in mesh.polygons),bone
    assert len(fs)==len(cs)
    bpy.data.meshes.remove(mesh)
clips = defaultdict(list)
for name,m in bank:
    assert set(m)==set(parts) and np.isfinite(np.array(list(m.values()))).all()
    clips[name].append(m)
assert len(clips)==18
for name,frames in clips.items():
    for side in 'LR':
        def error(m):
            v = m['Sword'].inverted() @ (m['Cuff'+side] @ Vector((0,0,27)))
            if side=='L':
                assert 30<v.z<48
                return v.xy.length
            return v.length
        e = max(map(error,frames))
        assert e<.01,(name,side,e)
        for m in frames:
            ankle = m['Shin'+side] @ Vector((0,0,43))
            assert (ankle-m['Foot'+side].translation).length<.01,(name,side)
            a,b = point('lance',m)
            assert -226<b.x<250 and 0<b.z<268,(name,b)

for name,prior in dict(follow='strike',second='strike',miss='strike',draw='critical',finish='critical').items():
    assert clips[name][0]==clips[prior][39 if prior=='strike' else 47]
for name in ('strike','critical','follow','draw','miss','finish','second','riposte'):
    frames = clips[name]
    n = len(frames)-1
    trace = [point('lance',m) for m in frames]
    i = round(.60*n)
    print(name,*trace[i])
    assert trace[i][1].x==max(b.x for a,b in trace)
    assert trace[i][1].x-trace[round(.35*n)][1].x>70
    if name in ('follow','draw','miss','finish','second'):
        assert trace[0][1].x-trace[round(.35*n)][1].x>40
    for a,b in trace[round(.35*n):round(.77*n)+1]:
        assert abs(a.z-104)<.01 and abs(b.z-104)<.01

def sample(m):
    points,faces,colors = [],[],[]
    for key,(vs,fs,cs) in parts.items():
        offset = len(points)
        points.extend(m[key]@Vector(v) for v in vs)
        faces.extend(tuple(j+offset for j in f) for f in fs)
        colors.extend(cs)
    tree = BVHTree.FromPolygons(points,faces,all_triangles=True)
    tile = np.full((290,490,4),.16,dtype='f')
    tile[:,:,3] = 1
    palette = {c:(np.array(list(bytes.fromhex(c)))/255)**2.2 for c in set(colors)}
    light = Vector((.45,-.45,.85)).normalized()
    for y in range(290):
        for x in range(490):
            _,normal,k,_ = tree.ray_cast((x-235,-500,y-12),(0,1,0))
            if k is not None:
                tile[y,x,:3] = palette[colors[k]]*(.32 if normal.dot(light)<.04 else 1)
    return tile

sheet = np.vstack([np.hstack([sample(clips[name][i]) for name,i in row]) for row in [
    [('cool',-1),('flash',-1),('boss',-1)],
    [('tired',-1),('somber',-1),('defeat',-1)],
    [('idle',0),('critical',24),('critical',36)]]])
image = bpy.data.images.new('Lance',sheet.shape[1],sheet.shape[0],float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
out = Path('builds/m19b-lance.png').resolve()
out.parent.mkdir(exist_ok=True)
image.save(filepath=str(out))
print('PASS',out)
