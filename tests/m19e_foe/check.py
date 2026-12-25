"""Blender -b --factory-startup --python-exit-code 1 -P tests/m19e_foe/check.py [-- 3]"""
from copy import deepcopy
from pathlib import Path
import runpy
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path('tools/rig19').resolve()))
import foe
import pipeline

model = runpy.run_path('tools/prince/model.py')
actors = (3,1,4,5,7,2)
if '--' in sys.argv:
    actors = tuple(map(int, sys.argv[sys.argv.index('--')+1:]))
width, height = 370, 245


def sample(parts, pose):
    points, faces, colors = [], [], []
    for bone, (vertices, triangles, rgb) in parts.items():
        offset = len(points)
        points.extend(pose[bone] @ Vector(v) for v in vertices)
        faces.extend(tuple(offset+i for i in f) for f in triangles)
        colors.extend(rgb)
    tree = BVHTree.FromPolygons(points, faces, all_triangles=True)
    tile = np.empty((height,width,4), dtype='f')
    tile[:] = (.13,.17,.22,1)
    light = Vector((.45,-.45,.85)).normalized()
    palette = {c: np.array(list(bytes.fromhex(c)))/255 for c in set(colors)}
    for y in range(height):
        for x in range(width):
            _, normal, index, _ = tree.ray_cast((x-135,-500,y-12),(0,1,0))
            if index is None:
                continue
            if normal.y > 0:
                normal.negate()
            intensity = normal.dot(light)
            shade = (.52,.49,.68) if intensity < .04 else (.79,.78,.88) if intensity < .45 else 1
            tile[y,x,:3] = (palette[colors[index]] * shade)**2.2
    return tile


def check(actor):
    bound, motion = pipeline.bind(actor, model['parts'], model['frames']())
    before = deepcopy(bound)
    parts = foe.dress(actor, bound)
    assert tuple(parts) == tuple(bound) and bound == before
    assert parts == foe.dress(actor, bound)
    for bone, (vertices, faces, colors) in parts.items():
        assert all(a is not b for a,b in zip(parts[bone],bound[bone]))
        assert vertices and faces and len(faces) == len(colors)
        assert all(len(c)==6 and len(bytes.fromhex(c))==3 for c in set(colors))
        assert np.isfinite(vertices).all()
        if bone in ('Sword','Top','Bottom','StringTop','StringBottom','Arrow'):
            assert parts[bone][:2] == before[bone][:2]
        mesh = bpy.data.meshes.new(bone)
        mesh.from_pydata(vertices,[],faces)
        mesh.update()
        assert not mesh.validate(verbose=True), (actor,bone)
        assert all(p.area>0 for p in mesh.polygons), (actor,bone)
        bpy.data.meshes.remove(mesh)
    print('PASS', actor, sum(len(f) for _,f,_ in parts.values()), 'triangles')
    poses = [next(p for name,p in motion if name=='idle')]
    for clip,phase in (('strike',.55),('critical',.72)):
        bank = [p for name,p in motion if name==clip]
        poses.append(bank[round((len(bank)-1)*phase)])
    return np.hstack([sample(parts,p) for p in poses])


sheet = np.vstack([check(actor) for actor in actors][::-1])
out = Path('builds/m19e-foe.png').resolve()
out.parent.mkdir(parents=True, exist_ok=True)
image = bpy.data.images.new('M19E', sheet.shape[1], sheet.shape[0], float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
image.save(filepath=str(out))
print(out)
