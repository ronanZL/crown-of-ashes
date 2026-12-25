"""From root: blender -b --factory-startup --python-exit-code 1 -P tests/m19c_guards/check.py"""
from collections import defaultdict
from pathlib import Path
import runpy
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path('tools').resolve()))
from rig19 import axe, guards, lance

model = runpy.run_path('tools/prince/model.py')
source = list(model['frames']())
Z = Vector((0, 0, 1))


def preview(parts, m):
    points, faces, colors = [], [], []
    for bone, (verts, tris, rgb) in parts.items():
        faces.extend(tuple(i+len(points) for i in f) for f in tris)
        points.extend(m[bone] @ Vector(v) for v in verts)
        colors.extend(rgb)
    tree = BVHTree.FromPolygons(points, faces, all_triangles=True)
    tile = np.full((190, 205, 4), .15, dtype='f')
    tile[:, :, 3] = 1
    light = Vector((.45, -.45, .85)).normalized()
    palette = {c:(np.array(list(bytes.fromhex(c)))/255)**2.2 for c in set(colors)}
    for y in range(190):
        for x in range(205):
            _, normal, index, _ = tree.ray_cast((2*x-152, -500, 2*y-8), (0, 1, 0))
            if index is not None:
                tile[y, x, :3] = palette[colors[index]]*(.42+.58*max(0, normal.dot(light)))
    return tile


def check(actor, kind, weapon):
    parts, bank = weapon.bind(kind, model['parts'], source)
    result = guards.personalize(actor, bank)
    assert len(result) == len(bank) == 757
    clips, originals = defaultdict(list), defaultdict(list)
    errors = []
    for (name, m), (prior, src) in zip(result, bank):
        assert name == prior and list(m) == list(src)
        assert np.isfinite(list(m.values())).all()
        if name in ('hurt', 'block', 'dodge', 'defeat'):
            assert m == src
        for side, sign in [('L', 1), ('R', -1)]:
            wrist = m['Sword'].inverted() @ (m['Cuff'+side] @ (27*Z))
            if side == 'L' and actor == 3:
                assert 30 < wrist.z < 48
                wrist.z = 0
            elif side == 'L':
                wrist.z -= 20
            ankle = m['Foot'+side].translation
            if src['Foot'+side].translation.z == 9:
                assert ankle == src['Foot'+side].translation
            err = max(wrist.length, (m['Shin'+side] @ (43*Z)-ankle).length,
                      (m['Thigh'+side] @ (45*Z)-m['Shin'+side].translation).length,
                      (m['Arm'+side] @ (30*Z)-m['Cuff'+side].translation).length,
                      (m['Chest'] @ Vector((0, sign*20, 30))-m['Arm'+side].translation).length)
            errors.append((err, name, len(clips[name]), side))
        clips[name].append(m)
        originals[name].append(src)
    for name, m in result:
        tip = weapon.point(kind, m)[1]
        assert 0 < tip.z < (268 if actor == 3 else 360), (name, tip)
    for name in ('idle', 'cool', 'flash', 'boss', 'tired', 'somber'):
        before = weapon.point(kind, originals[name][-1])[1]
        after = weapon.point(kind, clips[name][-1])[1]
        assert (after-before).length > 10, (name, before, after)
    print(kind, 'max joint error', max(errors))
    assert max(errors)[0] < .01
    for name, prior in axe.LINKS.items():
        assert clips[name][0] == clips[prior][39 if prior == 'strike' else 47]
    for name in ('strike', 'critical', 'riposte', *axe.LINKS):
        frames = clips[name]
        for key, rest in clips['idle'][0].items():
            assert np.allclose(frames[-1][key], rest, atol=.001), (name, key)
        n = len(frames)-1
        hit = round(.6*n)
        trace = [weapon.point(kind, m) for m in frames]
        assert trace[hit] == weapon.point(kind, originals[name][hit]), (name, trace[hit])
        if actor == 3:
            assert trace[hit][1].x == max(b.x for a, b in trace)
            for a, b in trace[round(.35*n):round(.77*n)+1]:
                assert abs(a.z-104) < .01 and abs(b.z-104) < .01, (name, a, b)
        else:
            assert trace[hit-1][1].z > trace[hit][1].z > trace[hit+1][1].z
    if actor == 4:
        apex, land = clips['critical'][23], clips['critical'][43]
        assert min(apex['Foot'+s].translation.z for s in 'LR') > 75
        assert apex['Sword'].translation.z > apex['Head'].translation.z+12
        assert land['Waist'].translation.z < 62
        assert all(abs(land['Foot'+s].translation.z-9) < .01 for s in 'LR')
    samples = [('idle', 0), ('strike', .32), ('critical', .39), ('critical', .60),
               ('critical', .73), ('finish', .28)]
    samples.extend((name, 1) for name in ('cool', 'flash', 'boss', 'tired', 'somber'))
    samples.append(('second', .4))
    tiles = [preview(parts, clips[n][round(t*(len(clips[n])-1))]) for n, t in samples]
    return [np.hstack(tiles[:6]), np.hstack(tiles[6:])]


rows = check(3, 'lance', lance) + check(4, 'axe', axe)
sheet = np.vstack(rows[::-1])
image = bpy.data.images.new('guards', sheet.shape[1], sheet.shape[0], float_buffer=True)
image.pixels.foreach_set(sheet.ravel())
out = Path('builds/m19c-guards.png').resolve()
out.parent.mkdir(exist_ok=True)
image.save(filepath=str(out))
print('PASS', out)
