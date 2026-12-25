"""Mounted world poses in cm, before the horse's root transform."""
from collections import Counter
from math import pi, sin, sqrt

from mathutils import Matrix, Vector
from motion import ik, smooth

T = Matrix.Translation
Z = Vector((0, 0, 1))
SEAT = 160 * Z
PIVOT = 169 * Z
LINK = dict(follow='strike', second='strike', miss='strike', draw='critical', finish='critical')
HEAVY = {'critical', 'second', 'finish', 'riposte'}
ATTACK = HEAVY | set(LINK) | {'strike'}
LOWER = ('Waist', 'Hem', 'Thigh', 'Shin', 'Foot')


def rot(a, axis='Y'):
    return Matrix.Rotation(a, 4, axis)


def balance(pose, clip, t):
    """Pitch the seated upper body as one unit, keeping both stirrups planted."""
    angle = {'start': .31, 'brake': -.34, 'rear': .49}[clip]
    weight = smooth(0, .40, t) * (1 - smooth(.57, 1, t))
    delta = T(PIVOT) @ rot(angle * weight) @ T(-PIVOT)
    m = {k: v.copy() if k.startswith(LOWER) or not weight else delta @ v
         for k, v in pose.items()}
    if weight:
        # Keep the eyes forward and let the cape stream clear of the croup.
        pivot = m['Head'].translation.copy()
        turn = T(pivot) @ rot(-.74*angle*weight) @ T(-pivot)
        for key in ('Head', 'Locks'):
            m[key] = turn @ m[key]
        shift = m['Cape0'].translation - pose['Cape0'].translation
        for j in range(7):
            key = 'Cape'+str(j)
            m[key] = T(shift) @ pose[key]
    return m


def _seat(m):
    m['Waist'] = T(SEAT)
    m['Hem'] = T(SEAT) @ Matrix.Diagonal((1, 1, .74, 1))
    for side, s in [('L', 1), ('R', -1)]:
        hip = Vector((0, s*10, 160))
        knee = Vector((26, s*35, 160-sqrt(45**2-26**2-25**2)))
        ankle = Vector((9, s*34, knee.z-sqrt(43**2-17**2-1)))
        for key, a, b in [('Thigh', hip, knee), ('Shin', knee, ankle)]:
            m[key+side] = T(a) @ Z.rotation_difference(b-a).to_matrix().to_4x4()
        m['Foot'+side] = T(ankle) @ rot(.16*s, 'Z') @ rot(-.09)


def _trunk(m, lean, twist, wave, chin):
    chest = T(PIVOT) @ rot(lean) @ rot(twist, 'Z')
    head = T(chest @ Vector((1, 0, 56))) @ rot(chin) @ rot(-.50, 'Z') @ Matrix.Scale(1.11, 4)
    m.update(Chest=chest, Head=head, Locks=head @ rot(-.38*lean))
    anchor = chest @ Vector((-10, 0, 36))
    for j in range(7):
        angle = 1.10 + .05*j + .33*max(0, lean) + .12*sin(wave-.69*j)
        cape = T(anchor) @ rot(angle-pi)
        m['Cape'+str(j)] = cape
        anchor = cape @ (15*Z)


def _hand(m, side, target):
    s = -1 if side == 'R' else 1
    shoulder = m['Chest'] @ Vector((0, s*20, 30))
    ik(m, 'Arm'+side, 'Cuff'+side, shoulder, target, Vector((-.62, s, -.86)), 30, 27)
    return m['Cuff'+side] @ (27*Z)


def _keys(t, *keys):
    for (a, start), (b, end) in zip(keys, keys[1:]):
        if t <= b:
            u = smooth(a, b, t)
            return tuple(x+(y-x)*u for x, y in zip(start, end))
    return keys[-1][1]


# Lean, shoulder yaw, grip xyz, elevation, sweep. The lance is couched
# outside the near knee so its point can pass beside the horse's head.
READY = {
    1: (.10, -.31, 28, -33, 183, .68, -.20),
    3: (.09, -.26, 18, -36, 185, .49, 0),
    4: (.13, -.56, 21, -25, 185, .77, -.15),
    # For the bow the last five channels are lift, reach, draw, release and salute.
    5: (.10, -1.17, .32, .16, 0, 0, 0),
}


def _attack(actor, name, t, start):
    heavy = name in HEAVY
    if actor == 5:
        aim = (.04, -1.39, 1, 1, 1, 0, 0)
        loose = (*aim[:4], 0, 1, 0)
        return _keys(t, (0, start), (.15, READY[5]), (.40 if heavy else .47, aim),
                     (.54, aim), (.60, loose), (.70, loose), (1, READY[5]))
    if actor == 1:
        load = (-.12, -.85, -19, -51, 222 if heavy else 208, .43, -2.12)
        hit = (.51 if heavy else .34, .69, 69, -44, 189, -.09, 0)
        through = (.47, .89, 54, -46, 178, -.24, .16)
        return _keys(t, (0, start), (.35, load), (.44, load),
                     (.6, hit), (.71, through), (1, READY[1]))
    if actor == 4:
        load = (-.31 if heavy else -.14, -.74, 5, -24, 230, 2.48 if heavy else 2.04, -.14)
        hit = (.65 if heavy else .46, -.53, 44, -28, 183, -.12 if heavy else .02, -.14)
    else:
        load = (.21, -.62, -18, -37, 186, .03, 0)
        hit = (.82, .42, 81, -37, 174, -.045, 0) if heavy else (.44, .30, 61, -37, 182, 0, 0)
    return _keys(t, (0, start), (.31, load), (.43 if heavy else .38, load),
                 (.60, hit), (.66, hit), (1, READY[actor]))


def _melee(m, actor, x, y, z, pitch, yaw):
    grip = Vector((x, y, z))
    shaft = rot(yaw, 'Z') @ rot(pi/2-pitch)
    if actor == 4:
        # Project the rear grip into the intersection of both arm reaches.
        gap = shaft.to_3x3() @ (20*Z)
        for _ in range(4):
            for s, offset in [(-1, 0*Z), (1, gap)]:
                delta = grip + offset - m['Chest'] @ Vector((0, s*20, 30))
                grip -= delta.normalized() * max(0, delta.length-56.9)
        _hand(m, 'L', grip+gap)
    else:
        _hand(m, 'L', Vector((36, 9, 178)))
    m['Sword'] = T(_hand(m, 'R', grip)) @ shaft


def _bow(m, name, t, up, extend, pull, release, salute):
    import arrow
    base = T(Vector((0, -20, 179)))
    snap = show = 0
    if name in ATTACK:
        snap = sin(pi*smooth(.60, .68, t)) - .42*sin(pi*smooth(.68, .77, t))
        show = smooth(.07, .20, t) if t <= .60 else 0
    arrow.archery(m, base, up, extend, pull, snap, release, max(.00001, show), salute)
    if .54 < t < .60 and name in ATTACK:
        anchor = m['Sword'] @ Vector((-64, -4, 5))
        _hand(m, 'R', anchor.lerp(base @ Vector((-13, -21, 42)), release))


REACT = dict(light=-.19, heavy=-.49, armor=-.12, hurt=-.37, duck=.72,
             lean=-.55, step=.31, dodge=-.41, shield=.23, parry=-.16,
             ready=.15, block=.19, fall=1.02, defeat=1.02)
WIN = dict(cool=.53, flash=.96, boss=.72, somber=-.24, tired=-.47)


def _pose(actor, name, t, src, start):
    m = src.copy()
    _seat(m)
    c = _attack(actor, name, t, start) if name in ATTACK else READY[actor]
    lean, twist, *weapon = c
    wave = 2*pi*t if name == 'idle' else 0
    fall = name in ('fall', 'defeat')
    u = smooth(.08, .91, t) if fall else sin(pi*t)**2
    win = WIN.get(name, 0)*smooth(.10, .77, t)
    lean += .018*sin(wave) + REACT.get(name, 0)*u - .24*win
    guard = u if name in ('shield', 'parry', 'ready', 'block') else 0
    _trunk(m, lean, twist+.46*guard, wave, -.1*lean + (.85*u if fall else 0))
    if actor == 5:
        weapon[0] += .58*guard + .42*win
        weapon[4] += win
        _bow(m, name, t, *weapon)
    else:
        weapon[2] += 23*guard + 29*win
        weapon[3] += .89*guard + win - (.95*u if fall else 0)
        _melee(m, actor, *weapon)
    m['LegacyL'] = m['CuffL'].copy()
    for key in ('OpenL', 'SoftL', 'TightL'):
        m[key] = m['CuffL'] @ Matrix.Scale(.00001, 4)
    return c, m


def mount(actor, parts, motion):
    """Retarget the bound bank and appended responses without changing its timeline."""
    counts = Counter(name for name, _ in motion)
    seen, anchors, out = Counter(), {}, []
    for name, src in motion:
        i = seen[name]
        seen[name] += 1
        start = anchors[LINK[name]][0] if name in LINK else READY[actor]
        c, m = _pose(actor, name, i/(counts[name]-1), src, start)
        if name in LINK and not i:
            m = {k: v.copy() for k, v in anchors[LINK[name]][1].items()}
        if (name, i) in (('strike', 39), ('critical', 47)):
            anchors[name] = c, m
        out.append((name, m))
    return parts, out
