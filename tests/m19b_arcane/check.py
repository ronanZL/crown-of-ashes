"""Run from the repository root in Blender 4.5 with --python-exit-code 1."""
import runpy
import sys
from copy import deepcopy
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path('tools').resolve()))
from rig19.arcane import bind, point

model = runpy.run_path('tools/prince/model.py')
original = model['parts']
baseline = deepcopy(original)



def preview(parts, pose, angle, width, height):
    points, triangles, colors = [], [], []
    for bone, (vertices, faces, rgb) in parts.items():
        transform = Matrix.Rotation(angle, 4, 'Z') @ pose[bone]
        offset = len(points)
        points.extend(transform @ Vector(v) for v in vertices)
        triangles.extend(tuple(i+offset for i in f) for f in faces)
        colors.extend(rgb)
    tree = BVHTree.FromPolygons(points, triangles, all_triangles=True)
    tile = np.empty((height,width,4), dtype='f')
    tile[:] = (.20,.23,.29,1)
    light = Vector((.45,-.45,.85)).normalized()
    palette = {c: (np.array(list(bytes.fromhex(c)))/255)**2.2 for c in set(colors)}
    for y in range(height):
        for x in range(width):
            _, normal, index, _ = tree.ray_cast(((x-width/2)+32,-500,y-10),(0,1,0))
            if index is not None:
                intensity = normal.dot(light)
                tile[y,x,:3] = palette[colors[index]] * (.32 if intensity<.04 else .65 if intensity<.45 else 1)
    return tile



source = list(model['frames']())
assert len(source) == 757
width,height = 280,270
samples = [('idle',0),('critical',21),('strike',30),('critical',36),('follow',11),('block',10),('flash',52)]
sheet = np.empty((height*3,width*len(samples),4),dtype='f')
for row,kind in enumerate(('dragon','staff','magic')):
    parts,bank = bind(kind,original,source)
    assert len(parts)<=32 and original==baseline
    assert [n for n,_ in bank]==[n for n,_ in source]
    for bone,(v,f,c) in parts.items():
        assert len(f)==len(c) and np.isfinite(v).all()
        mesh = bpy.data.meshes.new(bone)
        mesh.from_pydata(v,[],f)
        mesh.update()
        assert not mesh.validate() and all(p.area>0 for p in mesh.polygons),bone
        bpy.data.meshes.remove(mesh)
    clips = {}
    for name,m in bank:
        assert set(m)==set(parts) and np.isfinite(list(m.values())).all()
        a,b = point(kind,m)
        assert (b-a).length>0
        assert (m['CuffR']@Vector((0,0,27))-m['Sword'].translation).length<.001
        clips.setdefault(name,[]).append(m)
    assert len(clips)==18
    for name,clip in clips.items():
        path = [point(kind,p)[1] for p in clip]
        assert max((a-b).length for a,b in zip(path,path[1:]))<50,(kind,name)
        if name not in ("follow","miss","second","draw","finish"):
            assert (path[0]-point(kind,clips["idle"][0])[1]).length<.001,(kind,name)
    for name in ('follow','miss','second','draw','finish'):
        anchor = clips['critical'][47] if name in ('draw','finish') else clips['strike'][39]
        assert clips[name][0]==anchor
    for name in ('strike','critical','follow','second','draw','finish','miss','riposte'):
        clip = clips[name]
        a,b = point(kind,clip[round(.6*(len(clip)-1))])
        assert b.x>40 and b.z>45
        print(kind,name,*(tuple(round(x,1) for x in p) for p in (a,b)))
    for col,(name,i) in enumerate(samples):
        sheet[row*height:(row+1)*height,col*width:(col+1)*width] = preview(parts,clips[name][i],0,width,height)
out = Path('builds/m19b-arcane.png').resolve()
out.parent.mkdir(parents=True,exist_ok=True)
image = bpy.data.images.new('arcane',width*len(samples),height*3,float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
image.save(filepath=str(out))
print('PASS',out)
