"""Planted defensive reactions for the bound M19 rigs. World cm, radians."""
from math import sqrt
from mathutils import Matrix, Vector

if __package__:
    from .footwork import _leg
else:
    from footwork import _leg

R = Matrix.Rotation
T = Matrix.Translation
Z = Vector((0, 0, 1))

# Hip advance/drop, trunk pitch/yaw, main wrist dx/dz and weapon pitch
# change, off hand dx/dz. Two-handed weapons use the shaft instead.
# High guard, outside cut, reverse knife, spear, axe, bow, boxing cover,
# codex, staff and dragon stone.
_SHIELD = {
    1: (4, 10, .16, .25, 10, 28, -.92, 15, 24),
    2: (5, 12, .23, -.26, 14, 13, -.42, 22, 30),
    11: (-6, 7, -.21, .38, 49, 35, 1.05, -20, 34),
    3: (3, 9, .16, .29, 14, 9, -.51, 0, 0),
    4: (-3, 14, .12, .32, 23, 19, -.32, 0, 0),
    5: (-5, 12, -.12, .24, 9, 22, -.78, 0, 0),
    14: (-4, 11, .13, .27, 1, 16, 0, -12, 21),
    7: (-4, 8, .09, .32, 4, 22, .24, 28, 17),
    10: (2, 9, .12, .35, 12, 14, -.39, 21, 14),
    26: (-6, 10, -.13, -.31, 10, 15, -.39, 24, 28),
}

_PARRY = {
    1: (8, 12, .22, .63, 19, 40, -.53, -9, 12),
    2: (8, 10, .16, .56, 16, 29, .57, -21, 12),
    11: (9, 6, -.28, .69, 87, 44, 1.94, -28, 18),
    3: (6, 11, .18, .52, 13, 26, .32, 0, 0),
    4: (7, 13, .24, .63, 19, 32, .48, 0, 0),
    5: (-9, 14, -.22, .58, 8, 32, .59, 0, 0),
    14: (6, 14, .19, -.53, -10, 12, 0, 19, 29),
    7: (-6, 11, -.18, -.54, -14, 13, -.49, 37, 34),
    10: (6, 12, .14, .55, 14, 26, .83, -6, 17),
    26: (5, 13, .18, .61, 26, 28, .63, -15, 18),
}

_READY = {
    1: (-8, 13, -.13, -.43, -49, 48, -1.63, 26, 14),
    2: (-7, 15, -.16, -.54, -55, 35, -1.28, 22, 26),
    11: (-10, 5, .18, -.34, 19, 16, .58, -9, 18),
    3: (-7, 10, -.09, -.34, -21, 23, .61, 0, 0),
    4: (-9, 12, -.34, -.43, -46, 54, -1.18, 0, 0),
    5: (-4, 8, -.21, -.27, 18, 32, -.52, 0, 0),
    14: (-8, 15, -.18, -.57, -29, -10, 0, 13, 18),
    7: (-6, 9, -.12, .31, -11, 17, .48, 3, 42),
    10: (-7, 12, -.18, -.39, -45, 24, -.67, 16, 22),
    26: (-9, 13, .21, -.43, -12, -9, -.52, -5, 14),
}


def _pulse(i, rise, release):
    u = min(1, i/rise, (20-i)/(20-release))
    return u*u*(3-2*u)


def _arm(m, side, shoulder, wrist, scale, swivel):
    # Carry the idle bend plane through the sweep, retaining the cuff roll.
    upper, lower = m['Arm'+side], m['Cuff'+side]
    old = lower @ (27*scale*Z) - upper.translation
    axis = wrist - shoulder
    length = axis.length
    axis.normalize()
    pole = old.rotation_difference(axis) @ (lower.translation - upper.translation)
    pole = R(swivel, 3, axis) @ (pole - axis*pole.dot(axis)).normalized()
    a, b = 30*scale, 27*scale
    along = (length**2+a*a-b*b)/(2*length)
    elbow = shoulder + along*axis + sqrt(a*a-along*along)*pole
    for bone, start, end in ((upper, shoulder, elbow), (lower, elbow, wrist)):
        turn = (bone.to_3x3() @ Z).rotation_difference(end-start)
        bone[:] = turn.to_matrix().to_4x4() @ bone
        bone.translation = start


def _hands(m, src, actor, body, shift, controls, sweep, draw):
    dx, dz, angle, lx, lz = controls
    scale = {2: 1.025, 11: .975}.get(actor, 1)
    shoulders = {s: body @ src['Arm'+s].translation for s in 'RL'}
    old = src['Sword']
    grip = old.translation if actor != 14 else src['CuffR'] @ (27*Z)
    wrist = {'R': grip + shift + Vector((dx, -11*abs(sweep), dz)),
             'L': src['CuffL'] @ (27*scale*Z) + shift + Vector((lx, 13*sweep, lz))}
    turn = R(.39*sweep, 4, 'Z') @ R(angle, 4, 'Y')
    weapon = turn @ old
    coupled = actor in (3, 4, 5)
    if actor in (3, 4):
        wrist['L'] = wrist['R'] + turn.to_3x3() @ (src['CuffL'] @ (27*Z) - grip)
    if actor == 5:
        wrist['L'] = wrist['R']
        nock = old.inverted() @ src['StringTop'].translation - Vector((38*draw, 0, 0))
        wrist['R'] = wrist['L'] + weapon.to_3x3() @ nock
    # Constrain both hands as one assembly when they share a handle.
    for _ in range(8):
        for s in 'RL':
            d = wrist[s] - shoulders[s]
            excess = d.length - 56.98*scale
            if excess > 0:
                for key in ('RL' if coupled else s):
                    wrist[key] -= excess*d.normalized()
    for s in 'RL':
        _arm(m, s, shoulders[s], wrist[s], scale, .29*sweep)
    weapon.translation = wrist['L' if actor == 5 else 'R']
    m['Sword'] = weapon
    if actor == 14:
        m['Sword'] = m['CuffR'].copy()
        m['KnucklesL'] = m['CuffL'].copy()
    elif actor == 5:
        for tag, sign in (('Top', 1), ('Bottom', -1)):
            limb = weapon @ T(sign*10*Z) @ R(-sign*.28*38/49*draw, 4, 'Y')
            m[tag] = limb
            delta = limb @ Vector((-15, 0, sign*51)) - wrist['R']
            m['String'+tag] = (T(wrist['R']) @ Z.rotation_difference(delta).to_matrix().to_4x4()
                               @ Matrix.Diagonal((1, 1, delta.length, 1)))
        m['Arrow'] = T(wrist['R']) @ turn @ src['Arrow'].to_3x3().to_4x4()
    elif actor == 26:
        for key in ('Wyrm', 'Jaw'):
            m[key] = weapon @ old.inverted() @ src[key]
    for key in ('LegacyL', 'OpenL', 'SoftL', 'TightL'):
        m[key] = m['CuffL'] @ src['CuffL'].inverted() @ src[key]


def _pose(actor, src, name, profile, i):
    m = {k: v.copy() for k, v in src.items()}
    if i in (0, 20):
        return m
    x, drop, lean, yaw, *arms = profile[actor]
    if name == 'shield':
        weight, hands = _pulse(i, 7, 13), _pulse(i, 6, 12)
        sweep = 0
    elif name == 'parry':
        weight, hands = _pulse(i, 10, 10), _pulse(i, 10, 10)**2
        # Load across the line first, then turn the striking surface out.
        sweep = hands - .36*_pulse(i*2, 9, 9) if i < 10 else hands
        # Lead with the edge on entry, peel off low on the return.
        arc = weight*(1-weight)*(1 if i < 10 else -1)
        arms[1] += 32*arc
        arms[2] -= .85*arc
        arms[4] -= 20*arc
    else:
        weight, hands = _pulse(i, 9, 12), _pulse(i, 12, 13)
        sweep = -.45*hands
    shift = Vector((x*weight, 3*sweep, -drop*weight))
    for key in ('Waist', 'Hem'):
        m[key].translation += shift
    for side in 'RL':
        hip, knee, ankle = [src[k+side].translation for k in ('Thigh', 'Shin', 'Foot')]
        _leg(m, side, shift, (knee-hip).length, (ankle-knee).length)
    pivot = src['Chest'].translation
    spin = yaw*(sweep if name == 'parry' else weight)
    body = (T(pivot+shift) @ R(lean*weight, 4, 'Y') @ R(spin, 4, 'Z') @ T(-pivot))
    m['Chest'] = body @ src['Chest']
    neck = body @ src['Head'].translation
    gaze = T(neck) @ R(-.74*spin, 4, 'Z') @ R((.09-.72*lean)*weight, 4, 'Y') @ T(-neck)
    for key in ('Head', 'Locks'):
        m[key] = gaze @ body @ src[key]
    anchor = body @ src['Cape0'].translation
    for j in range(7):
        key = 'Cape'+str(j)
        lag = weight if name == 'parry' else _pulse(i, 10+.65*j, 13+.5*j)
        m[key] = R(.15*weight+.09*lag, 4, 'Y') @ src[key]
        m[key].translation = anchor
        if j < 6:
            anchor = m[key] @ (src[key].inverted() @ src['Cape'+str(j+1)].translation)
    _hands(m, src, actor, body, shift, [v*hands for v in arms], sweep,
           hands if name == 'ready' else 0)
    return m


def build(actor, motion):
    idle = next(m for name, m in motion if name == 'idle')
    return [(name, _pose(actor, idle, name, profile, i))
            for name, profile in (('shield', _SHIELD), ('parry', _PARRY), ('ready', _READY))
            for i in range(21)]
