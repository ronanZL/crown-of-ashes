"""Run Blender -b --python-exit-code 1 -P tests/m19b_axe/check.py from repository root."""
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
from rig19 import axe

model = runpy.run_path('tools/prince/model.py')
source = list(model['frames']())
parts,frames = axe.bind('axe',model['parts'],source)
assert list(parts)==list(model['parts']) and len(parts)==27
assert len(frames)==757 and [n for n,_ in frames]==[n for n,_ in source]
for bone,(vertices,faces,colors) in parts.items():
    assert len(faces)==len(colors) and np.isfinite(vertices).all()
    mesh = bpy.data.meshes.new(bone)
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    assert not mesh.validate() and all(p.area>0 for p in mesh.polygons),bone
    bpy.data.meshes.remove(mesh)

clips = defaultdict(list)
errors = []
for name,m in frames:
    assert set(m)==set(parts) and np.isfinite(list(m.values())).all()
    for side,z in [('R',0),('L',20)]:
        for bone,length,goal in [('Cuff',27,m['Sword']@Vector((0,0,z))),
                                 ('Shin',43,m['Foot'+side].translation)]:
            err = (m[bone+side]@Vector((0,0,length))-goal).length
            errors.append((err,name,len(clips[name]),bone+side))
    clips[name].append(m)
print('max error',max(errors))
assert len(clips)==18
for name,prev in axe.LINKS.items():
    assert clips[name][0]==clips[prev][39 if prev=='strike' else 47]
for name in ['strike','critical','riposte',*axe.LINKS]:
    clip = clips[name]
    i = round(.6*(len(clip)-1))
    grip,tip = axe.point('axe',clip[i])
    print(name,tuple(grip),tuple(tip))
    assert axe.point('axe',clip[i-1])[1].z>tip.z>axe.point('axe',clip[i+1])[1].z
    assert tip.x>145 and 75<tip.z<115
    edge = clip[i]['Sword'].to_3x3()@Vector((1,0,0))
    assert edge.x>0 and edge.z<-.9
apex,land = clips['critical'][23],clips['critical'][43]
assert min(apex['Foot'+s].translation.z for s in 'LR')>75
assert axe.point('axe',apex)[0].z>apex['Head'].translation.z+12
assert axe.point('axe',apex)[1].z>axe.point('axe',apex)[0].z+90
assert land['Waist'].translation.z<62
for s in 'LR':
    assert abs(land['Foot'+s].translation.z-9)<.01
    assert (land['Thigh'+s].translation-land['Foot'+s].translation).length<75


def preview(m):
    points,faces,colors = [],[],[]
    for bone,(verts,tris,rgb) in parts.items():
        faces.extend(tuple(i+len(points) for i in f) for f in tris)
        points.extend(m[bone]@Vector(v) for v in verts)
        colors.extend(rgb)
    tree = BVHTree.FromPolygons(points,faces,all_triangles=True)
    tile = np.full((360,340,4),.18,dtype='f')
    tile[:,:,3] = 1
    light = Vector((.45,-.45,.85)).normalized()
    palette = {c:(np.array(list(bytes.fromhex(c)))/255)**2.2 for c in set(colors)}
    for y in range(360):
        for x in range(340):
            _,normal,index,_ = tree.ray_cast((x-145,-500,y-12),(0,1,0))
            if index is not None:
                tile[y,x,:3] = palette[colors[index]]*(.4+.6*max(0,normal.dot(light)))
    return tile


samples = [('idle',0),('strike',20),('flash',40),('critical',23),('critical',36),('critical',42)]
tiles = [preview(clips[n][i]) for n,i in samples]
sheet = np.vstack([np.hstack(tiles[3:]),np.hstack(tiles[:3])])
out = Path('builds/m19b-axe.png').resolve()
out.parent.mkdir(exist_ok=True)
image = bpy.data.images.new('axe',1020,720,float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
image.save(filepath=str(out))
assert max(errors)[0]<.01
print('PASS',out)
