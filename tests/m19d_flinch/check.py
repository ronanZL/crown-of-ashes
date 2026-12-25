"""Blender -b --factory-startup --python-exit-code 1 -P tests/m19d_flinch/check.py"""
from pathlib import Path
import runpy
import sys

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path('tools/rig19').resolve()))
import flinch
import pipeline

model = runpy.run_path('tools/prince/model.py')
clips = ('light', 'heavy', 'armor', 'fall')


def check(actor):
    parts, motion = pipeline.bind(actor, model['parts'], model['frames']())
    idle = motion[0][1]
    original = np.array([list(m.values()) for _, m in motion])
    result = flinch.build(actor, motion)
    assert np.array_equal(original, [list(m.values()) for _, m in motion])
    assert [k for k, _ in result] == [k for k in clips for _ in range(21)]
    assert all(tuple(m) == tuple(idle) for _, m in result)
    ids = {id(mat) for _, m in result for mat in m.values()}
    assert len(ids) == len(parts)*84
    assert ids.isdisjoint(id(mat) for _, m in motion for mat in m.values())
    bank = {k: np.array([m[k] for _, m in result]) for k in parts}

    # Test actual meshes, including long hair, robe, lance butt and cape tips.
    for k, (vertices, _, _) in parts.items():
        mats = bank[k]
        assert np.isfinite(mats).all()
        basis = mats[:, :3, :3]
        gram = basis.transpose(0, 2, 1) @ basis
        assert np.allclose(gram, gram[0], atol=.002), (actor, k)
        if vertices:
            for axis, start, end in ((2, 0, 270), (0, -228, 252)):
                points = mats[:, axis, :3] @ np.array(vertices).T + mats[:, axis, 3:4]
                assert start-.001 <= points.min() <= points.max() <= end+.001, (
                    actor, k, axis, points.min(), points.max())

    # Check the entire grip transform relative to each forearm, including
    # the off hand on two-handed weapons and all optional accessory bones.
    def attached(parent, children):
        delta = bank[parent] @ np.linalg.inv(bank[parent][0])
        for child in children:
            if child in bank:
                assert np.allclose(delta @ bank[child][0], bank[child], atol=.001), (actor, child)

    attached('CuffR', ('Sword', 'Wyrm', 'Jaw', 'Arrow', 'Top', 'Bottom', 'StringTop', 'StringBottom'))
    attached('CuffL', ('LegacyL', 'SoftL', 'OpenL', 'TightL', 'KnucklesL'))
    if actor in (3, 4, 5):
        attached('CuffL', ('Sword',))
    for parent, child in [('Chest', 'Head'), ('Chest', 'Cape0'), ('Head', 'Locks'),
                          ('Waist', 'Hem'), ('Chest', 'ArmL'), ('Chest', 'ArmR'),
                          ('Waist', 'ThighL'), ('Waist', 'ThighR')] + [
                              (f'Cape{j}', f'Cape{j+1}') for j in range(6)]:
        local = np.linalg.inv(bank[parent]) @ bank[child][:, :, 3:4]
        assert np.allclose(local, local[0], atol=.001), (actor, parent, child)
    leg = {2: 1.055, 11: .945}.get(actor, 1)
    arm = {2: 1.025, 11: .975}.get(actor, 1)
    for side in 'LR':
        foot = bank['Foot'+side]
        assert np.all(foot == foot[0])
        assert min(foot[0, 2, :3] @ np.array(parts['Foot'+side][0]).T + foot[0, 2, 3]) < .001
        for start, end, length in [('Thigh', 'Shin', 45*leg), ('Shin', 'Foot', 43*leg),
                                   ('Arm', 'Cuff', 30*arm)]:
            joint = bank[start+side] @ np.array([0, 0, length, 1])
            assert np.allclose(joint, bank[end+side][:, :, 3], atol=.001), (actor, start, side)

    peaks = {}
    for name in clips:
        poses = [m for k, m in result if k == name]
        assert poses[0] == idle
        if name == 'fall':
            assert poses[-1]['Head'].translation.z < 45
            assert poses[-1]['Waist'].translation.z < 32
            assert poses[11]['Waist'].translation.z < idle['Waist'].translation.z-10
            continue
        assert poses[-1] == idle
        travel = [(m['Head'].translation-idle['Head'].translation).length for m in poses]
        assert 5 <= np.argmax(travel) <= 7, (actor, name)
        peaks[name] = max(travel)
        assert poses[6]['Waist'].translation.z < idle['Waist'].translation.z-2
    assert peaks['heavy'] > 1.5*peaks['light'] > 15
    assert peaks['armor'] < peaks['heavy']
    print('M19D_FLINCH_OK', actor, {k: round(v, 1) for k, v in peaks.items()})


for actor in (1, 2, 11, 3, 4, 5, 14, 7, 10, 26):
    check(actor)
