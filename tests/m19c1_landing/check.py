"""Run Blender -b --factory-startup --python-exit-code 1 -P tests/m19c1_landing/check.py"""
from collections import defaultdict
from pathlib import Path
import runpy
import sys

import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path('tools').resolve()))
from rig19 import axe, guards, landing

model = runpy.run_path('tools/prince/model.py')
parts, bank = axe.bind('axe', model['parts'], list(model['frames']()))
base = guards.personalize(4, bank)
assert landing.personalize(3, iter(base)) == base
result = landing.personalize(4, base)
assert isinstance(result, list) and len(result) == len(base) == 757
clips = defaultdict(list)
errors = []
Z = Vector((0, 0, 1))
for (name, m), (prior, src) in zip(result, base):
    assert name == prior and list(m) == list(src)
    assert np.isfinite(list(m.values())).all()
    i = len(clips[name])
    clips[name].append(m)
    if name not in ('critical', 'second', 'finish', 'riposte'):
        assert m == src
        continue
    n = 60 if name in ('critical', 'riposte') else 50
    if i/n <= .19 or i/n >= .78:
        assert m == src
    if i/n == .60:
        assert np.array_equal(m['Sword'], src['Sword'])
    for side, sign, gap in [('R', -1, 0), ('L', 1, 20)]:
        for bone, length, end in [
            ('Thigh'+side, 45, m['Shin'+side].translation),
            ('Shin'+side, 43, m['Foot'+side].translation),
            ('Arm'+side, 30, m['Cuff'+side].translation),
            ('Cuff'+side, 27, m['Sword'] @ (gap*Z))]:
            errors.append(((m[bone] @ (length*Z)-end).length, name, i, bone))
        assert m['Foot'+side].translation.xy == src['Foot'+side].translation.xy

for name, prior in axe.LINKS.items():
    assert clips[name][0] == clips[prior][39 if prior == 'strike' else 47]
print('max error', max(errors))
for name in ('critical', 'second', 'finish', 'riposte'):
    frames = clips[name]
    n = len(frames)-1
    hips = [m['Waist'].translation.z for m in frames]
    land, low, link = (round(t*n) for t in (.66, .73, .78))
    assert hips[land] > hips[low] < hips[link]
    assert abs(hips.index(min(hips))/n-.73) <= 1/n
    hit = round(.60*n)
    tips = [axe.point('axe', m)[1].z for m in frames]
    assert tips[hit-1] > tips[hit] > tips[hit+1] and min(tips) > 0
    for side in 'LR':
        key = 'Foot'+side
        sole = [min((m[key] @ Vector(v)).z for v in parts[key][0]) for m in frames]
        peak = sole.index(max(sole))
        assert abs(peak/n-.39) <= 1/n and abs(sole[peak]-85) < .3
        assert abs(sole[hit]-12) < .001
        assert all(abs(z) < .001 for z in sole[:int(.19*n)+1]+sole[land:link+1])
        assert all(z > 0 for z in sole[int(.19*n)+1:land])
        assert all(a < b for a, b in zip(sole[int(.19*n):peak], sole[int(.19*n)+1:peak+1]))
        assert all(a > b for a, b in zip(sole[peak:land], sole[peak+1:land+1]))
        print(name, side, 'peak', round(sole[peak], 2), 'contact', sole[hit])
assert max(errors)[0] < .01
