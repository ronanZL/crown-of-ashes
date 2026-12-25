"""Blender 4.5 -b --factory-startup --python-exit-code 1 -P tests/m19b_arrow/check.py"""
import runpy
import sys
from collections import defaultdict
from copy import deepcopy
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path('tools').resolve()))
from rig19.arrow import bind, point

model = runpy.run_path('tools/prince/model.py')
parts = model['parts']
original = deepcopy(parts)
bank = list(model['frames']())
width,height = 264,244
sheet = np.empty((height*2,width*5,4),dtype='f')
sheet[:] = (.16,.2,.27,1)


def preview(tile,meshes,pose):
    points, triangles, colors = [], [], []
    for bone,(vertices,faces,rgb) in meshes.items():
        offset = len(points)
        points.extend(pose[bone]@Vector(v) for v in vertices)
        triangles.extend(tuple(i+offset for i in f) for f in faces)
        colors.extend(rgb)
    tree = BVHTree.FromPolygons(points,triangles,all_triangles=True)
    light = Vector((.45,-.45,.85)).normalized()
    palette = {c:(np.array(list(bytes.fromhex(c)))/255)**2.2 for c in set(colors)}
    for y in range(height):
        for x in range(width):
            _,normal,index,_ = tree.ray_cast((x-105,-500,y-12),(0,1,0))
            if index is not None:
                tile[y,x,:3] = palette[colors[index]]*max(.35,normal.dot(light))


for row,kind in enumerate(('fist','bow')):
    meshes,frames = bind(kind,parts,bank)
    assert parts==original and list(meshes)[:27]==list(parts) and len(meshes)<=32
    assert [n for n,_ in frames]==[n for n,_ in bank] and len(frames)==757
    for key,(vertices,faces,colors) in meshes.items():
        assert len(faces)==len(colors) and np.isfinite(vertices).all()
        mesh = bpy.data.meshes.new(key)
        mesh.from_pydata(vertices,[],faces)
        mesh.update()
        assert not mesh.validate() and all(p.area>0 for p in mesh.polygons),key
        bpy.data.meshes.remove(mesh)
    clips = defaultdict(list)
    for name,m in frames:
        assert set(m)==set(meshes) and np.isfinite(list(m.values())).all()
        clips[name].append(m)
    assert len(clips)==18
    for name in ('follow','second','miss','draw','finish'):
        prev = clips['critical'][47] if name in ('draw','finish') else clips['strike'][39]
        assert clips[name][0]==prev
    for name in ('strike','critical','follow','second','miss','draw','finish','riposte'):
        clip = clips[name]
        i = round(.6*(len(clip)-1))
        m = clip[i]
        a,b = point(kind,m)
        print(kind,name,tuple(round(v,2) for v in a),tuple(round(v,2) for v in b))
        assert b.x>a.x and b.x>80
        if kind=='bow':
            assert (m['Arrow']@Vector((81,0,0))-b).length<.01
            for j,p in enumerate(clip):
                t = j/(len(clip)-1)
                if .2<=t<=.54:
                    assert (p['CuffR']@Vector((0,0,27))-p['Arrow'].translation).length<.01,(name,t)
                if .07<=t:
                    for s,tag in ((1,'Top'),(-1,'Bottom')):
                        tip = p[tag]@Vector((-15,0,51*s))
                        assert (p['String'+tag]@Vector((0,0,1))-tip).length<.01
            full = clip[round(.525*(len(clip)-1))]
            nock = full['Arrow'].translation
            assert (full['CuffR']@Vector((0,0,27))-nock).length<.01
            assert (full['Sword'].translation-nock).length>63
            for tag in ('Top','Bottom'):
                assert (full['String'+tag].translation-nock).length<.01
            assert clip[i+1]['StringTop'].translation.x>m['StringTop'].translation.x
        else:
            side = 'L' if name in ('strike','draw','finish') else 'R'
            assert (m['Cuff'+side]@Vector((0,0,40))-b).length<.01
    for col,(name,i) in enumerate([('idle',0),('critical',31),('critical',36),('follow',24),('flash',51)]):
        preview(sheet[row*height:(row+1)*height,col*width:(col+1)*width],meshes,clips[name][i])
out = Path('builds/m19b-arrow.png').resolve()
out.parent.mkdir(parents=True,exist_ok=True)
image = bpy.data.images.new('arrow',width*5,height*2,float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
image.save(filepath=str(out))
print('PASS',out)
