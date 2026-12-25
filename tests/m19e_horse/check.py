"""From repo root: blender -b --factory-startup --python-exit-code 1 -P tests/m19e_horse/check.py"""
from pathlib import Path
import runpy
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path('tools/rig19').resolve()))
import horse
import pipeline

parts = horse.parts()
assert len(parts)<=30 and parts==horse.parts()
print(len(parts),sum(len(f) for _,f,_ in parts.values()))
for name,(verts,faces,colors) in parts.items():
    assert name.startswith('H') and len(faces)==len(colors)>0
    assert np.isfinite(verts).all() and all(len(bytes.fromhex(c))==3 for c in colors)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    assert not mesh.validate(verbose=True) and min(p.area for p in mesh.polygons)>0
    bpy.data.meshes.remove(mesh)

rest,seat = horse.pose('idle',0)
assert seat==Vector((0,0,160))
ys = [(rest[k] @ Vector(v)).y for k,(vs,_,_) in parts.items() for v in vs]
assert abs(max(ys)-min(ys)-52)<.001, (min(ys),max(ys))
body = BVHTree.FromPolygons(*parts['HBody'][:2],all_triangles=True)
assert body.ray_cast((0,0,200),(0,0,-1))[0]==Vector((0,0,148))
assert set(horse.CLIPS)==set('idle run rear start brake back hit fall'.split())
for clip in horse.CLIPS:
    first = horse.pose(clip,0)[0]
    low = (100,)
    hooves = []
    for i in range(101):
        pose,pelvis = horse.pose(clip,i/100)
        assert tuple(pose)==tuple(parts) and np.isfinite(list(pose.values())).all()
        assert pelvis==pose['HBody'] @ Vector((0,0,160))
        hooves.append([pose[k].translation.z-16 for k in ('HFLFoot','HFRFoot','HBLFoot','HBRFoot')])
        for key,m in pose.items():
            vs = np.asarray(parts[key][0])
            low = min(low,(float((vs @ np.array(m[2][:3])).min()+m[2][3]),key,i))
        if i==100 and clip!='fall':
            assert np.allclose(list(pose.values()),list(first.values()),atol=1e-4)
        for pair,_,_,a,b in horse.LEGS:
            for side,_ in horse.SIDES:
                k = 'H'+pair+side
                for parent,child,length in [('Upper','Lower',a),('Lower','Cannon',b),('Cannon','Foot',34)]:
                    tip = pose[k+parent] @ Vector((0,0,length))
                    assert (tip-pose[k+child].translation).length<.001, (clip,i,k,parent)
    feet = np.array(hooves)
    if clip=='run':
        assert feet.min(axis=0).max()<.01 and feet.max(axis=0).min()>20
        assert feet.min(axis=1).max()>2
    if clip=='rear':
        assert feet[50,:2].min()>70 and feet[:,2:].max()<.01
    if clip=='fall':
        assert pelvis.z<40
    assert low[0]>-.001, (clip,low)
    if clip!='run':
        assert np.allclose(list(first.values()),list(rest.values()),atol=1e-4)
    print(clip,'minimum ground clearance',low)
# Temporary fit check with the existing lancer. No production retarget or bake.
model = runpy.run_path('tools/prince/model.py')
rider,frames = pipeline.bind(3,model['parts'],model['frames']())
strike = max((m for key,m in frames if key=='strike'),
             key=lambda m:(m['Sword'] @ Vector((0,0,158))).x)


def mounted(seat,base):
    transform = Matrix.Translation(seat-base['Waist'].translation)
    m = {k:transform @ v for k,v in base.items()}
    for side,s in horse.SIDES:
        hip = seat+Vector((0,9*s,0))
        knee = hip+Vector((24,24*s,-29.55))
        ankle = knee+Vector((-14,1*s,-40.65))
        for key,p,q in [('Thigh',hip,knee),('Shin',knee,ankle)]:
            m[key+side] = Matrix.Translation(p) @ (q-p).to_track_quat('Z','Y').to_matrix().to_4x4()
        m['Foot'+side] = Matrix.Translation(ankle)
    return m


def preview(clip,t,angle=0,with_rider=False):
    m,seat = horse.pose(clip,t)
    meshes = parts.copy()
    if with_rider:
        m.update(mounted(seat,strike if clip=='run' else frames[0][1]))
        meshes.update(rider)
    points,faces,colors = [],[],[]
    for bone,(vs,fs,cs) in meshes.items():
        tr = Matrix.Rotation(.13,4,'X') @ Matrix.Rotation(angle,4,'Z') @ m[bone]
        offset = len(points)
        points.extend(tr @ Vector(v) for v in vs)
        faces.extend(tuple(i+offset for i in f) for f in fs)
        colors.extend(cs)
    tree = BVHTree.FromPolygons(points,faces,all_triangles=True)
    light = Vector((.35,-.6,.85)).normalized()
    palette = {c:(np.array(list(bytes.fromhex(c)))/255)**2.2 for c in set(colors)}
    tile = np.empty((height,width,4),dtype='f')
    tile[:] = (.24,.31,.38,1)
    scale = .91 if clip in ('rear','run') else 1.03
    center = 0
    if with_rider:
        scale,center = (.71,44) if clip=='run' else (.82,0)
    for y in range(height):
        for x in range(width):
            _,n,j,_ = tree.ray_cast(((x-width/2)/scale+center,-500,(y-13)/scale),(0,1,0))
            if j is not None:
                tile[y,x,:3] = palette[colors[j]]*(.32+.68*max(0,n.dot(light)))
    return tile


width,height = 360,285
rows = [
    [('idle',0,0,True),('idle',0),('idle',.51,-.73),('rear',.5)],
    [('run',t) for t in (.08,.32,.54,.8)],
    [('start',.5),('brake',.5),('back',.36),('hit',.25)],
    [('run',.32,0,True),('fall',.45,-.6),('fall',.65,-.6),('fall',1,-.6)]]
sheet = np.vstack([np.hstack([preview(*args) for args in row]) for row in reversed(rows)])
out = Path('builds/m19e-horse.png').resolve()
out.parent.mkdir(parents=True,exist_ok=True)
image = bpy.data.images.new('Horse',width*4,height*len(rows),float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
image.save(filepath=str(out))
print('PASS',out)
