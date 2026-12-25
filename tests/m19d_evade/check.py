"""blender -b --factory-startup --python-exit-code 1 -P tests/m19d_evade/check.py"""
from pathlib import Path
import runpy
import sys

import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path('tools/rig19').resolve()))
import evade
import pipeline

model = runpy.run_path('tools/prince/model.py')
CLIPS = ('duck', 'lean', 'step')


def check(actor):
    parts, motion = pipeline.bind(actor, model['parts'], model['frames']())
    before = np.array([list(m.values()) for _, m in motion])
    bank = evade.build(actor, motion)
    assert np.array_equal(before, [list(m.values()) for _, m in motion])
    assert [k for k, _ in bank] == [k for k in CLIPS for _ in range(21)]
    idle = next(m for k, m in motion if k == 'idle')
    assert all(tuple(m) == tuple(idle) for _, m in bank)
    ids = {id(v) for _, m in bank for v in m.values()}
    assert len(ids) == len(bank)*len(parts)
    assert ids.isdisjoint(id(v) for _, m in motion for v in m.values())
    assert np.isfinite([list(m.values()) for _, m in bank]).all()
    if actor in pipeline.WEAPONS:
        assert np.isfinite(pipeline.traces(actor, bank)).all()

    vertices = {k: np.array(v) for k, (v, _, _) in parts.items() if v}
    scale = {2: 1.055, 11: .945}.get(actor, 1)
    attachments = set(parts) - {'Waist', 'Hem', 'Chest', 'Head', 'Locks'}
    attachments -= {k+s for k in ('Foot', 'Thigh', 'Shin') for s in 'LR'}
    attachments -= {f'Cape{i}' for i in range(7)}
    for clip in CLIPS:
        poses = [m for name, m in bank if name == clip]
        assert poses[0] == poses[-1] == idle
        heads = [m['Head'].translation for m in poses]
        if clip == 'duck':
            assert heads[0].z - heads[10].z > 24
            assert np.argmin([v.z for v in heads]) == 10
        elif clip == 'lean':
            assert heads[0].x - heads[10].x > 30
            assert abs(heads[0].y - heads[10].y) > 6
            assert np.argmin([v.x for v in heads]) == 10
        else:
            assert all(m['Waist'].translation.x == idle['Waist'].translation.x for m in poses)
            heights = [max(m['Foot'+s].translation.z for s in 'LR') for m in poses]
            assert np.argmax(heights) == 10 and heights[10] - heights[0] >= 14
        for i, m in enumerate(poses):
            context = actor, clip, i
            low = {k: (v @ np.array(m[k][2][:3])).min()+m[k][2][3] for k,v in vertices.items()}
            assert min(low.values()) > -.001, (context, min(low, key=low.get), min(low.values()))
            planted = 0
            for s in 'LR':
                boot = 'Foot'+s
                if abs(low[boot]) < .001:
                    assert m[boot] == idle[boot], context
                    planted += 1
                for a,b,length in [('Thigh','Shin',45), ('Shin','Foot',43)]:
                    tip = m[a+s] @ Vector((0,0,length*scale))
                    assert (tip-m[b+s].translation).length < .001, (context, a+s)
            assert planted >= (1 if clip == 'step' else 2), context

            # Verify shoulder sockets, both grips and even hidden accessories.
            chest = m['Chest'] @ idle['Chest'].inverted()
            for k in ('ArmL', 'ArmR', 'Head', 'Cape0'):
                assert (chest @ idle[k].translation - m[k].translation).length < .001, (context, k)
            swing = m['ArmR'] @ idle['ArmR'].inverted()
            for k in attachments:
                assert np.allclose(swing @ idle[k], m[k], atol=.001, rtol=0), (context, k)
            for j in range(6):
                k, child = f'Cape{j}', f'Cape{j+1}'
                tip = m[k] @ (idle[k].inverted() @ idle[child].translation)
                assert (tip-m[child].translation).length < .001, (context, k)
    print('M19D_EVADE_OK', actor)


for actor in (1, 2, 11, 3, 4, 5, 14, 7, 10, 26):
    check(actor)
