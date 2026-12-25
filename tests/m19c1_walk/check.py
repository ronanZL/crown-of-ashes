"""Blender -b --factory-startup --python-exit-code 1 -P tests/m19c1_walk/check.py"""
from pathlib import Path
import runpy
import sys

import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path('tools/rig19').resolve()))
import pipeline
import footwork

model = runpy.run_path('tools/prince/model.py')
names = ('approach', 'retreat', 'stumble', 'back_strike', 'back_critical', 'back_miss')


def check(actor):
    parts, motion = pipeline.bind(actor, model['parts'], model['frames']())
    original = np.array([list(m.values()) for _, m in motion])
    result = footwork.build(actor, motion)
    assert np.array_equal(original, [list(m.values()) for _, m in motion])
    assert [k for k, _ in result] == [k for k in names for _ in range(21)]
    assert all(set(m) == set(parts) for _, m in result)
    ids = {id(mat) for _, m in result for mat in m.values()}
    assert len(ids) == len(result)*len(parts)
    assert ids.isdisjoint(id(mat) for _, m in motion for mat in m.values())
    matrices = np.array([list(m.values()) for _, m in result])
    assert np.isfinite(matrices).all()
    verts = {k: np.array(v) for k, (v, _, _) in parts.items()}
    scale = {2: 1.055, 11: .945}.get(actor, 1)
    mins = []
    for j, name in enumerate(names):
        poses = [m for k, m in result if k == name]
        clip, index = (('idle', 0) if j < 3 else ('critical', 47) if j == 4 else ('strike', 39))
        anchor = [m for k, m in motion if k == clip][index]
        assert poses[0] == poses[-1] == anchor
        assert max((m['Head'].translation-anchor['Head'].translation).length for m in poses) > 4
        distance = 90 if j == 0 else -60
        grounded = []
        for i, m in enumerate(poses):
            low = {k: float(np.min(v @ np.array(m[k][2][:3])) + m[k][2][3]) for k,v in verts.items() if len(v)}
            mins.append(min((h,k,name,i) for k,h in low.items() if not k.startswith('Foot')))
            stance = {}
            for side in 'LR':
                boot = 'Foot'+side
                assert low[boot] >= -.001
                if low[boot] < .03:
                    stance[side] = m[boot].translation.x + distance*i/20
                for bone, end, length in [('Thigh','Shin',45), ('Shin','Foot',43)]:
                    gap = (m[bone+side] @ Vector((0,0,length*scale)) - m[end+side].translation).length
                    assert gap < .001, (actor,name,i,side,bone,gap)
            assert stance, (actor,name,i)
            if i:
                assert any(abs(x-grounded[-1].get(s,999)) < .001 for s,x in stance.items()), (actor,name,i)
            grounded.append(stance)
        for side in 'LR':
            assert any(set(g) == {side} for g in grounded)
        assert tuple(poses[0]) == tuple(anchor)
        for side in 'LR':
            travel = [m['Foot'+side].translation.x + distance*i/20 for i,m in enumerate(poses)]
            assert min(np.diff(travel)*np.sign(distance)) >= -.001
    assert min(mins)[0] > 0, (actor, min(mins))
    for normal, stumble in (('retreat', 'stumble'), ('back_strike', 'back_miss')):
        a, b = [[m['Head'].translation for k,m in result if k == n] for n in (normal, stumble)]
        assert max((x-y).length for x,y in zip(a,b)) > 7
    print('M19C1_WALK_OK', actor, 'minimum non-foot clearance (cm)', min(mins))


for actor in (1, 2, 11, 3, 4, 14):
    check(actor)
