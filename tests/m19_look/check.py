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
from rig19.look import dress

model = runpy.run_path('tools/prince/model.py')
original = model['parts']
baseline = deepcopy(original)
poses = dict()
for name, pose in model['frames']():
    assert all(bone in pose for bone in original)
    if name in ('idle', 'boss', 'flash'):
        poses[name] = pose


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
            _, normal, index, _ = tree.ray_cast(((x-width/2)/2+10,-500,y/2-10),(0,1,0))
            if index is not None:
                intensity = normal.dot(light)
                tile[y,x,:3] = palette[colors[index]] * (.32 if intensity<.04 else .65 if intensity<.45 else 1)
    return tile


width, height = 520, 420
sheet = np.empty((height*3,width*3,4), dtype='f')
for row,actor in enumerate((11,2,1)):
    parts = dress(original,actor)
    assert list(parts) == list(original)
    assert (parts == original) == (actor == 1)
    assert parts == dress(original,actor)
    for bone, (vertices, faces, colors) in parts.items():
        assert all(a is not b for a,b in zip(parts[bone],original[bone]))
        assert vertices and faces and len(faces) == len(colors)
        assert all(len(c)==6 and len(bytes.fromhex(c))==3 for c in colors)
        assert np.isfinite(vertices).all()
        mesh = bpy.data.meshes.new(bone)
        mesh.from_pydata(vertices,[],faces)
        mesh.update()
        assert not mesh.validate(verbose=True), (actor,bone)
        assert all(p.area>0 for p in mesh.polygons), (actor,bone)
        bpy.data.meshes.remove(mesh)
    assert max(v[2] for v in parts['Sword'][0]) == 112
    for col,(name,angle) in enumerate([('idle',0),('boss',-1.13),('flash',.65)]):
        sheet[row*height:(row+1)*height,col*width:(col+1)*width] = preview(parts,poses[name],angle,width,height)
    print(actor, sum(len(f) for _,f,_ in parts.values()), 'triangles')
assert original == baseline
out = Path('builds/m19-look.png').resolve()
out.parent.mkdir(parents=True, exist_ok=True)
image = bpy.data.images.new('M19', width*3, height*3, float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
image.save(filepath=str(out))
print('PASS',out)
