"""Blender --background --factory-startup --python-exit-code 1 -P tests/m19_body/check.py"""
from collections import defaultdict
from pathlib import Path
import sys

from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools'))
from prince.model import parts
import motion
from rig19.body import adapt
from rig19.look import dress

Z = Vector((0, 0, 1))
TIP = Z * 112
FRAMES = list(motion.frames())
assert len(FRAMES) == 757


def tree(mesh, pose, key):
    vertices, faces, _ = mesh[key]
    return BVHTree.FromPolygons([pose[key] @ Vector(v) for v in vertices],
                                faces, all_triangles=True)


def stance(mesh, clips):
    # M18-E victory clearance on the supplied prince outfit.
    for name in ('cool', 'boss', 'flash', 'somber', 'tired'):
        for i, m in enumerate(clips[name]):
            assert (m['Sword'] @ TIP).z > 15
            glove, = [k for k in ('OpenL', 'SoftL', 'TightL', 'LegacyL')
                      if m[k].to_scale().x > .5]
            hull = {k: tree(mesh, m, k) for k in ('Chest', 'Waist', 'Hem', 'Sword', 'ThighL', 'ThighR')}
            for bone in ('CuffL', glove, 'CuffR', 'Sword'):
                arm = tree(mesh, m, bone)
                for key, solid in hull.items():
                    if key == 'Sword' and bone in ('CuffR', 'Sword'):
                        continue
                    assert not arm.overlap(solid), (name, i, bone, key)


def attacks(clips):
    worst = 0
    for name in motion.sword.ATTACKS:
        clip = clips[name]
        hit = round(.60 * (len(clip)-1))
        tips = [m['Sword'] @ TIP for m in clip]
        ref = motion.pose(name, .60)['Sword'] @ TIP
        worst = max(worst, (tips[hit] - ref).length)
        assert min(p.z for p in tips) > 0
        if name == 'strike':
            assert all(tips[i].z > tips[i+1].z for i in range(24, 39))
        if name in ('follow', 'draw', 'miss'):
            assert tips[hit-3].y > tips[hit].y > tips[hit+3].y
    assert worst < .001, worst
    for first, links in [('strike', ('follow', 'second', 'miss')), ('critical', ('draw', 'finish'))]:
        clip = clips[first]
        for link in links:
            assert clip[round(.78 * (len(clip)-1))] == clips[link][0]
            assert ((clips[link][0]['Sword'] @ TIP) - (clips[link][1]['Sword'] @ TIP)).length < 8
    return worst


def check(actor, leg, arm, spine, width, girth):
    mesh, poses = adapt(parts, FRAMES, actor)
    assert list(mesh) == list(parts)
    assert [k for k, _ in poses] == [k for k, _ in FRAMES]
    for key, (v, f, c) in mesh.items():
        a, b, d = parts[key]
        assert v is not a and f is not b and c is not d
        assert f == b and c == d and len(v) == len(a)
        if actor == 1 or key.startswith(('Sword', 'Foot')):
            assert v == a
    for key, axis, scale in [('Chest', 1, width), ('Chest', 2, spine), ('ThighR', 2, leg),
                             ('CuffL', 2, arm), ('ArmL', 0, girth), ('ShinR', 1, girth)]:
        assert all(abs(v[axis] - p[axis]*scale) < 1e-5
                   for v, p in zip(mesh[key][0], parts[key][0]))
    clips = defaultdict(list)
    errors = defaultdict(float)

    def gap(label, a, b):
        errors[label] = max(errors[label], (a-b).length)

    for (name, m), (_, src) in zip(poses, FRAMES):
        clips[name].append(m)
        assert list(m) == list(src)
        for k in m:
            assert m[k] is not src[k]
            if actor == 1 or k.startswith('Foot'):
                assert m[k] == src[k]
        for side in 'LR':
            gap('knee', m['Thigh'+side] @ (Z*45*leg), m['Shin'+side].translation)
            gap('ankle', m['Shin'+side] @ (Z*43*leg), m['Foot'+side].translation)
            gap('elbow', m['Arm'+side] @ (Z*30*arm), m['Cuff'+side].translation)
        gap('grip', m['CuffR'] @ (Z*27*arm), m['Sword'].translation)
        for i in range(6):
            gap('cape', m[f'Cape{i}'] @ (Z*15*spine), m[f'Cape{i+1}'].translation)
        for key in ('LegacyL', 'SoftL', 'OpenL', 'TightL'):
            assert m[key].to_3x3() == src[key].to_3x3()
            gap('glove', m[key].translation - m['CuffL'].translation,
                (src[key].translation - src['CuffL'].translation)*arm)
    assert max(errors.values()) < .001, errors
    idle = poses[0][1]
    top = max((idle['Head'] @ Vector(v)).z for v in mesh['Head'][0])
    assert abs(top - {1: 179, 2: 188, 11: 170}[actor]) < 1
    tip_error = attacks(clips)
    stance(mesh, clips)
    if actor!=1:
        costume, dressed = adapt(dress(parts,actor), FRAMES, actor)
        assert dressed == poses
        stance(costume, clips)
    print(actor, 'frames', len(poses), 'height', top, 'max contact error', tip_error, dict(errors))


check(1, 1, 1, 1, 1, 1)
check(2, 1.055, 1.025, 1.075, 1.15, 1.12)
check(11, .945, .975, .925, .89, .89)
print('M19_BODY_OK')
