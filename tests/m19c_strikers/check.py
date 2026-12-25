"""Blender 4.5 -b --factory-startup --python-exit-code 1 -P tests/m19c_strikers/check.py"""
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
from rig19.arrow import bind, point, LINK, ATTACK, WIN, Z, V
from rig19.strikers import personalize

model = runpy.run_path('tools/prince/model.py')
parts = model['parts']
original = deepcopy(parts)
bank = list(model['frames']())
width,height = 244,222
sheet = np.empty((height*4,width*6,4),dtype='f')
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
            _,normal,index,_ = tree.ray_cast((x-91,-500,y-12),(0,1,0))
            if index is not None:
                tile[y,x,:3] = palette[colors[index]]*max(.35,normal.dot(light))



for row,(actor,kind) in enumerate(((5,'bow'),(14,'fist'))):
    meshes,frames = bind(kind,parts,bank)
    output = personalize(actor,frames)
    assert len(output)==len(frames)==757 and parts==original
    clips = defaultdict(list)
    for (name,m),(key,old) in zip(output,frames):
        assert name==key and tuple(m)==tuple(old) and np.isfinite(list(m.values())).all()
        clips[name].append(m)
        if name in ('hurt','dodge','block','defeat'):
            assert m==old
            continue
        def near(a,b):
            assert (a-b).length<.001,(kind,name,len(clips[name])-1,a,b)
        near(m['Chest']@V(1,0,56),m['Head'].translation)
        near(m['Chest']@V(-10,0,36),m['Cape0'].translation)
        for j in range(6):
            near(m['Cape'+str(j)]@(15*Z),m['Cape'+str(j+1)].translation)
        for side,s in [('R',-1),('L',1)]:
            near(m['Chest']@V(0,s*20,30),m['Arm'+side].translation)
            near(m['Arm'+side]@(30*Z),m['Cuff'+side].translation)
            near(m['Waist']@V(0,s*9,0),m['Thigh'+side].translation)
            near(m['Thigh'+side]@(45*Z),m['Shin'+side].translation)
            near(m['Shin'+side]@(43*Z),m['Foot'+side].translation)
        near(m['FootR'].translation,V(-21,-9,9))
        assert m['FootL'].translation.z>=9
        if actor==5:
            near(m['CuffL']@(27*Z),m['Sword'].translation)
            for tag,s in [('Top',1),('Bottom',-1)]:
                near(m['String'+tag].translation,m['Arrow'].translation)
                near(m['String'+tag]@Z,m[tag]@V(-15,0,51*s))
        else:
            assert m['Sword']==m['CuffR'] and m['KnucklesL']==m['CuffL']
    for name in LINK:
        assert clips[name][0]==clips[LINK[name]][39 if LINK[name]=='strike' else 47]
    for name in sorted(ATTACK):
        clip = clips[name]
        i = round(.60*(len(clip)-1))
        old = [p for n,p in frames if n==name][i]
        a,b = point(kind,clip[i])
        assert (a,b)==point(kind,old),(name,a,b,point(kind,old))
        if actor==5:
            near(clip[i]['Arrow']@V(81,0,0),b)
            for j,m in enumerate(clip):
                t = j/(len(clip)-1)
                if .20<=t<=.54:
                    near(m['CuffR']@(27*Z),m['Arrow'].translation)
                assert (m['Arrow'].to_scale().x>.001)==(.07<t<=.60)
            assert clip[i+1]['StringTop'].translation.x>clip[i]['StringTop'].translation.x
        else:
            side = 'L' if name in ('strike','draw','finish') else 'R'
            near(clip[i]['Cuff'+side]@(40*Z),b)
    for name,clip in clips.items():
        if name in ('hurt','dodge','block','defeat'):
            continue
        jump = max(((a[k]@(27*Z)-b[k]@(27*Z)).length,k,j)
                   for j,(a,b) in enumerate(zip(clip,clip[1:])) for k in ('CuffR','CuffL'))
        assert jump[0]<(23 if name in ATTACK else 8),(kind,name,jump)
        if name in ATTACK or name in WIN:
            if name not in LINK:
                assert clip[0]['Chest']==clips['idle'][0]['Chest']
            if name in ATTACK:
                assert clip[-1]['Chest']==clips['idle'][0]['Chest']
    print(kind,len(output),'frames verified')
    for j,(name,t) in enumerate([('idle',0),('strike',.37),('critical',.42),('critical',.6),
            ('follow',.2),('follow',.6),('cool',.41),*((n,1) for n in WIN)]):
        y,x = row*2+j//6,j%6
        clip = clips[name]
        preview(sheet[y*height:(y+1)*height,x*width:(x+1)*width],meshes,clip[round(t*(len(clip)-1))])
out = Path('builds/m19c-strikers.png').resolve()
out.parent.mkdir(parents=True,exist_ok=True)
image = bpy.data.images.new('strikers',width*6,height*4,float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
image.save(filepath=str(out))
print('PASS',out)
