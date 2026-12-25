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
from rig19.mystics import personalize, CASTS, LINK

model = runpy.run_path('tools/prince/model.py')
original = model['parts']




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
            _, normal, index, _ = tree.ray_cast(((x-width/2)+52,-500,y-10),(0,1,0))
            if index is not None:
                intensity = normal.dot(light)
                tile[y,x,:3] = palette[colors[index]] * (.32 if intensity<.04 else .65 if intensity<.45 else 1)
    return tile






source = list(model['frames']())
samples = [('idle',16),('strike',17),('strike',30),('critical',23),('critical',30),
           ('critical',36),('second',16),*((n,-1) for n in ('cool','flash','boss','somber','tired'))]
width,height = 320,274
sheet = np.empty((height*3,width*len(samples),4),dtype='f')
for row,(actor,kind) in enumerate(((26,'dragon'),(10,'staff'),(7,'magic'))):
    parts,bank = bind(kind,original,source)
    before = deepcopy(bank)
    adapted = personalize(actor,bank)
    assert bank==before and len(adapted)==len(bank)==757
    clips = {}
    for (name,m),(old,p) in zip(adapted,bank):
        assert name==old and list(m)==list(p) and np.isfinite(list(m.values())).all()
        assert all(m[k]==p[k] for k in p if k.startswith(('Foot','Thigh','Shin')))
        for side,s in [('L',1),('R',-1)]:
            assert (m['Chest']@Vector((0,s*20,30))-m['Arm'+side].translation).length<.001
            assert (m['Arm'+side]@Vector((0,0,30))-m['Cuff'+side].translation).length<.001
        assert (m['CuffR']@Vector((0,0,27))-m['Sword'].translation).length<.001
        if name in ('hurt','block','dodge','defeat'):
            assert m==p
        clips.setdefault(name,[]).append((m,p))
    assert len(clips)==18
    for name,clip in clips.items():
        if name in LINK:
            assert clip[0][0]==clips[LINK[name]][47 if LINK[name]=='critical' else 39][0]
        else:
            assert clip[0][0]==clip[0][1]
        if name in CASTS:
            m,p = clip[round(.6*(len(clip)-1))]
            assert point(kind,m)==point(kind,p)
        path = [point(kind,m)[1] for m,_ in clip]
        jump = max((a-b).length for a,b in zip(path,path[1:]))
        palms = [m['CuffL']@Vector((0,0,27)) for m,_ in clip]
        hand = max((a-b).length for a,b in zip(palms,palms[1:]))
        assert jump < 35 and hand < 14, (kind,name,jump,hand)
        elbow = max(((a[k].translation-b[k].translation).length,k,i)
                    for i,((a,_),(b,_)) in enumerate(zip(clip,clip[1:]))
                    for k in ('CuffL','CuffR'))
        assert elbow[0]<19, (kind,name,elbow)
        if name in CASTS or name in ('idle','cool','flash','boss','somber','tired'):
            assert max((m['Sword'].translation-p['Sword'].translation).length for m,p in clip)>4
    for col,(name,i) in enumerate(samples):
        sheet[row*height:(row+1)*height,col*width:(col+1)*width] = preview(parts,clips[name][i][0],0,width,height)
out = Path('builds/m19c-mystics.png').resolve()
out.parent.mkdir(parents=True,exist_ok=True)
image = bpy.data.images.new('mystics',width*len(samples),height*3,float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
image.save(filepath=str(out))
print('PASS',out)
