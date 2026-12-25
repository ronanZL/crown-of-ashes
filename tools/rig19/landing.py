"""Bruno's airborne chops after guards.personalize. World units are cm."""
from collections import Counter
from mathutils import Vector

# Existing axe._attack adds this much lift to the pelvis before guards.
LIFT = {'critical': 77, 'second': 77*.72, 'finish': 77*.9, 'riposte': 77*.42}
Z = Vector((0, 0, 1))
SOLE = Vector((18, 0, -9))  # Front of the boot band in prince/model.py


def _ease(a, b, t):
    u = min(1, max(0, (t-a)/(b-a)))
    return u*u*(3-2*u)


def _height(t):
    if t <= .39:
        return 85*(1-((t-.39)/.20)**2)
    if t <= .60:
        return 85-73*((t-.39)/.21)**2
    return 12*((.66-t)/.06)**2 if t < .66 else 0


def _pose(src, t, lift):
    from motion import ik
    height = _height(t)
    old = lift*max(0, 1-((t-.39)/.20)**2)
    # Unfold the legs on descent, then flex through the landing.
    sink = 4*_ease(.66, .73, t)*(1-_ease(.73, .78, t))
    dz = height - 8*(height/85)**2 - old - sink
    m = {key: mat.copy() for key, mat in src.items()}
    for key in ('Waist', 'Chest', 'Head', 'Locks', 'Hem', *(f'Cape{i}' for i in range(7))):
        m[key].translation.z += dz

    # Let the haft rise with the shoulders, easing back to the exact authored
    # contact and follow-through while the arms absorb the height difference.
    shaft = m['Sword']
    shaft.translation.z += dz*(1-_ease(.49, .60, t))
    for side, sign, gap in [('R', -1, 0), ('L', 1, 20)]:
        foot = m['Foot'+side]
        # Compensate for the pitched sole rotating around the ankle.
        foot.translation.z = height - (foot.to_3x3() @ SOLE).z
        ik(m, 'Thigh'+side, 'Shin'+side, m['Waist'] @ Vector((0, sign*9, 0)),
           foot.translation, Vector((1, sign*.55, 0)), 45, 43)
        grip = shaft @ (gap*Z)
        ik(m, 'Arm'+side, 'Cuff'+side, m['Chest'] @ Vector((0, sign*20, 30)),
           grip, Vector((-.55, sign*1.28, -.59)), 30, 27)
    m['LegacyL'] = m['CuffL'].copy()
    for key in ('OpenL', 'SoftL', 'TightL'):
        m[key].translation = shaft @ (20*Z)
    return m


def personalize(actor, motion):
    frames = list(motion)
    if actor != 4:
        return frames
    counts = Counter(name for name, _ in frames)
    seen = Counter()
    for i, (name, src) in enumerate(frames):
        if name in LIFT and counts[name] > 1:
            t = seen[name]/(counts[name]-1)
            seen[name] += 1
            if .19 < t < .78:
                frames[i] = name, _pose(src, t, LIFT[name])
    return frames
