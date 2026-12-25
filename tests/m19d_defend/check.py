"""blender -b --factory-startup --python-exit-code 1 -P tests/m19d_defend/check.py"""
from pathlib import Path
import runpy
import sys

import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path('tools/rig19').resolve()))
import defend
import pipeline

model = runpy.run_path('tools/prince/model.py')
Z = Vector((0, 0, 1))


def check(actor):
    parts, motion = pipeline.bind(actor, model['parts'], model['frames']())
    idle = motion[0][1]
    before = np.array([list(m.values()) for _, m in motion])
    result = defend.build(actor, motion)
    assert np.array_equal(before, [list(m.values()) for _, m in motion])
    assert [n for n, _ in result] == [n for n in ('shield', 'parry', 'ready') for _ in range(21)]
    ids = {id(mat) for _, m in result for mat in m.values()}
    assert len(ids) == 63*len(parts)
    assert ids.isdisjoint(id(mat) for _, m in motion for mat in m.values())
    verts = {k: np.array(v) for k, (v, _, _) in parts.items() if len(v)}
    scale = {2: 1.025, 11: .975}.get(actor, 1)
    low = []
    for index, (name, m) in enumerate(result):
        i = index % 21
        assert tuple(m) == tuple(idle) and set(m) == set(parts)
        assert np.isfinite(list(m.values())).all()
        if i in (0, 20):
            assert m == idle
        for k, v in verts.items():
            h = float(np.min(v @ np.array(m[k][2][:3])) + m[k][2][3])
            if k.startswith('Foot'):
                assert abs(h) < .001
            else:
                low.append((h, k, name, i))
        def close(a, b):
            assert (a-b).length < .001, (actor, name, i, a, b)
        for s in 'RL':
            assert m['Foot'+s] == idle['Foot'+s]
            close(m['Arm'+s] @ (30*scale*Z), m['Cuff'+s].translation)
            for bone, end in (('Thigh', 'Shin'), ('Shin', 'Foot')):
                length = (idle[bone+s].translation-idle[end+s].translation).length
                close(m[bone+s] @ (length*Z), m[end+s].translation)
        right, left = [m['Cuff'+s] @ (27*scale*Z) for s in 'RL']
        if actor == 14:
            assert m['Sword'] == m['CuffR'] and m['KnucklesL'] == m['CuffL']
        elif actor == 5:
            close(left, m['Sword'].translation)
            close(right, m['Arrow'].translation)
            for tag, sign in (('Top', 1), ('Bottom', -1)):
                close(right, m['String'+tag].translation)
                close(m['String'+tag] @ Z, m[tag] @ Vector((-15, 0, sign*51)))
        else:
            close(right, m['Sword'].translation)
            if actor in (3, 4):
                close(left, m['Sword'] @ ((38 if actor == 3 else 20)*Z))
        if actor == 26:
            for key in ('Wyrm', 'Jaw'):
                close(m['Sword'] @ (idle['Sword'].inverted() @ idle[key].translation), m[key].translation)
        for key in ('LegacyL', 'OpenL', 'SoftL', 'TightL'):
            close(m['CuffL'] @ (idle['CuffL'].inverted() @ idle[key].translation), m[key].translation)
        for parent, key in [('Chest', 'Head'), ('Head', 'Locks'), ('Chest', 'Cape0')] + [
                ('Cape'+str(j), 'Cape'+str(j+1)) for j in range(6)]:
            close(m[parent] @ (idle[parent].inverted() @ idle[key].translation), m[key].translation)
    assert min(low)[0] > 0, (actor, min(low))
    for name in ('shield', 'parry', 'ready'):
        poses = [m for clip, m in result if clip == name]
        delta = np.array([list(m.values()) for m in poses]) - np.array(list(idle.values()))
        travel = np.linalg.norm(delta.reshape(21, -1), axis=1)
        assert travel[10] > 30
        if name == 'parry':
            assert travel.argmax() == 10, (actor, travel)
        for key in ('Waist', 'Chest', 'Head', 'CuffR', 'CuffL', 'ShinR', 'ShinL'):
            assert (poses[10][key].translation-idle[key].translation).length > 1, (actor, name, key)
    print('M19D_DEFEND_OK', actor, 'minimum non-foot clearance (cm)', min(low), flush=True)


for actor in pipeline.ACTORS:
    check(actor)
