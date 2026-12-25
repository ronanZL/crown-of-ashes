"""Local evasions in centimetres. The arena owns horizontal travel."""
from math import pi, sin
from typing import NamedTuple

from mathutils import Matrix, Vector

from footwork import _leg


class _Style(NamedTuple):
    drop: float
    fold: float
    arch: float
    turn: float
    lift: float
    # Arm swing relative to chest, in clip order.
    guard: tuple


_STYLES = {
    1:  _Style(34, .56, .59,  .30, 19, (-.30, .23, -.36)),  # sword
    2:  _Style(28, .45, .46,  .20, 14, ( .12, .40,  .10)),  # high guard
    11: _Style(12, .44, .82, .26, 21, (-.15, 1.24, -.12)),  # reverse grip
    3:  _Style(31, .48, .52,  .17, 16, ( .03, .47,  .08)),  # lance
    4:  _Style(27, .40, .57, -.24, 15, ( .19, .33,  .15)),  # axe
    5:  _Style(32, .49, .63,  .39, 20, (-.34, .45, -.23)),  # bow
    14: _Style(30, .53, .76, -.50, 24, (-.51, .10, -.39)),  # fists
    7:  _Style(31, .54, .55, -.36, 17, (-.43, .17, -.32)),  # tome
    10: _Style(29, .44, .49,  .26, 15, (-.96, .65, -.45)),  # staff
    26: _Style(33, .50, .61, -.28, 18, (-.57, .32, -.49)),  # stone
}
_T = Matrix.Translation
_R = Matrix.Rotation
_BODY = {'Waist', 'Hem', 'Chest', 'Head', 'Locks'}
_BODY.update(k+s for k in ('Foot', 'Thigh', 'Shin') for s in 'LR')


def _pose(src, style, clip, i):
    m = {k: v.copy() for k, v in src.items()}
    if i in (0, 20):
        return m
    t = i/20
    pulse = sin(pi*t)**2
    # Tuck quickly, then take longer to straighten. All peaks are frame 10.
    weight = pulse**(.72 if i < 10 else 1.08)
    turn = style.turn*weight
    if clip == 'duck':
        shift = Vector((-9, 2, -style.drop))*weight
        pitch, roll = style.fold*weight, -.24*turn
    elif clip == 'lean':
        shift = Vector((-12*weight, 15*turn, -13*weight))
        pitch, roll = -style.arch*weight, -turn
        turn *= -1
    else:
        # Push off the forward boot, pulling the rear knee out and up.
        back = min('LR', key=lambda s: src['Foot'+s].translation.x)
        side = 1 if back == 'L' else -1
        foot = m['Foot'+back]
        lift = pulse**1.6
        foot.translation += Vector((-15, side*9, style.lift))*lift
        m['Foot'+back] = foot @ _R(.32*lift, 4, 'Y')
        shift = Vector((0, -side*7*weight, -10*weight))
        pitch, roll = .31*weight, side*.24*weight
        turn *= 1.25

    for s in 'LR':
        hip = src['Thigh'+s].translation
        knee = src['Shin'+s].translation
        ankle = src['Foot'+s].translation
        _leg(m, s, shift, (knee-hip).length, (ankle-knee).length)
    for key in ('Waist', 'Hem'):
        m[key].translation += shift
    m['Hem'] = m['Hem'] @ _R(.18*weight, 4, 'Y')
    pivot = src['Chest'].translation
    torso = (_T(pivot+shift) @ _R(roll, 4, 'X') @ _R(pitch, 4, 'Y')
             @ _R(turn, 4, 'Z') @ _T(-pivot))
    m['Chest'] = torso @ src['Chest']
    neck = src['Head'].translation
    gaze = torso @ _T(neck) @ _R(-.55*pitch, 4, 'Y') @ _R(-.6*turn, 4, 'Z') @ _T(-neck)
    for key in ('Head', 'Locks'):
        m[key] = gaze @ src[key]

    # Hinge both arms around their common shoulder line. This also carries
    # every attachment (bowstring, off-hand gloves, jaw) with the grip.
    shoulder = src['ArmR'].translation
    axis = src['ArmL'].translation - shoulder
    angle = style.guard[('duck', 'lean', 'step').index(clip)]*pulse
    arms = torso @ _T(shoulder) @ _R(angle, 4, axis) @ _T(-shoulder)
    for key in m:
        if key not in _BODY and not key.startswith('Cape'):
            m[key] = arms @ src[key]

    # Transport actual link offsets, including short capes and tall rigs.
    anchor = torso @ src['Cape0'].translation
    for j in range(7):
        key = f'Cape{j}'
        flare = (.78 if clip == 'duck' else .38) * weight
        swing = _R(flare*(.86+.05*j), 4, 'Y')
        m[key] = swing @ src[key]
        m[key].translation = anchor
        if j < 6:
            anchor += swing.to_3x3() @ (src[f'Cape{j+1}'].translation-src[key].translation)
    return m


def build(actor, motion):
    """Build three independent reactions from the bound idle guard."""
    idle = next(pose for name, pose in motion if name == 'idle')
    return [(clip, _pose(idle, _STYLES[actor], clip, i))
            for clip in ('duck', 'lean', 'step') for i in range(21)]
