"""Blender -b --python-exit-code 1 -P tests/m19e_rider/check.py -- 3 --preview"""
import json
import runpy
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
base = runpy.run_path('tools/prince/model.py')
sys.path.insert(0, str(Path('tools/rig19').resolve()))
import pipeline
import rider

Z = Vector((0, 0, 1))


def preview(actor, parts, clips):
    samples = []
    for name, t in [('idle', 0), ('strike', .32), ('strike', .6),
                    ('critical', .33), ('critical', .54), ('critical', .62),
                    ('start', .5), ('brake', .5), ('rear', .5)]:
        if name not in clips:
            clips[name] = [rider.balance(clips['idle'][0], name, t)]
        seq = clips[name]
        pose = seq[round(t*(len(seq)-1))]
        samples.append({k: list(map(list, v)) for k, v in pose.items()})
    subprocess.run(['python', 'tests/m19e_rider/preview.py', str(actor)],
                   input=json.dumps([parts, samples]), text=True, check=True)


def check(actor):
    parts, bank = pipeline.bind(actor, base['parts'], base['frames']())
    bank += pipeline.responses(actor, bank)
    meshes, mounted = rider.mount(actor, parts, bank)
    assert tuple(meshes) == tuple(parts)
    assert [n for n, _ in bank] == [n for n, _ in mounted]
    clips = defaultdict(list)
    for (name, m), (_, src) in zip(mounted, bank):
        assert tuple(m) == tuple(src) and np.isfinite(np.array(list(m.values()))).all()
        clips[name].append(m)
        assert m['Waist'].translation == 160*Z
        for s in 'LR':
            assert (m['Shin'+s] @ (43*Z) - m['Foot'+s].translation).length < .001
            assert abs(m['Shin'+s].translation.y) >= 34
        if actor != 5:
            assert (m['CuffR'] @ (27*Z) - m['Sword'].translation).length < .001
        if actor == 4:
            error = (m['CuffL'] @ (27*Z) - m['Sword'] @ (20*Z)).length
            assert error < .001, (name, error)
        if actor == 5:
            assert (m['CuffL'] @ (27*Z) - m['Sword'].translation).length < .001
            for tag, sign in [('Top', 1), ('Bottom', -1)]:
                string = m['String'+tag]
                assert string.translation == m['Arrow'].translation
                assert (string @ Z - m[tag] @ Vector((-15, 0, 51*sign))).length < .001
    idle = clips['idle'][0]
    for name, sign in [('start', 1), ('brake', -1), ('rear', 1)]:
        for t in (0, 1):
            assert rider.balance(idle, name, t) == idle
        peak = rider.balance(idle, name, .5)
        assert sign*(peak['Head'].translation.x-idle['Head'].translation.x) > 10
        for k in ('Waist', 'FootR', 'FootL'):
            assert peak[k] == idle[k]
    for name in ('light', 'heavy', 'armor', 'fall', 'duck', 'lean', 'step', 'shield', 'parry', 'ready'):
        assert clips[name][0] == idle and clips[name][10] != idle
        if name != 'fall':
            assert clips[name][-1] == idle
    for name, prior in rider.LINK.items():
        assert clips[name][0] == clips[prior][39 if prior == 'strike' else 47]
    if actor == 3:
        for name in ('strike', 'critical'):
            tips = [m['Sword'] @ (158*Z) for m in clips[name]]
            print(name, tips[0], tips[round(.32*(len(tips)-1))], max(tips, key=lambda v:v.x))
            assert max(p.x for p in tips) > (230 if name == 'critical' else 215)
            assert all(p.y < -32 for p in tips)
    elif actor == 5:
        for name in ('strike', 'critical'):
            seq = clips[name]
            for i, m in enumerate(seq):
                if .47 <= i/(len(seq)-1) <= .54:
                    assert (m['Sword'] @ Z - m['Sword'].translation - Z).length < .001
                    assert (m['CuffR'] @ (27*Z) - m['Arrow'].translation).length < .001
    else:
        seq = clips['critical']
        load, hit = [seq[round((len(seq)-1)*t)]['Sword'] for t in (.36, .60)]
        if actor == 1:
            assert (load @ (112*Z)).y < -120 and (hit @ (112*Z)).x > 170
        else:
            assert (load @ (112*Z)).z - (hit @ (112*Z)).z > 120
    if '--preview' in sys.argv:
        preview(actor, meshes, clips)
    print('RIDER_OK', actor, len(mounted))


args = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
for actor in [int(arg) for arg in args if arg.isdigit()] or [3, 1, 4, 5]:
    check(actor)
