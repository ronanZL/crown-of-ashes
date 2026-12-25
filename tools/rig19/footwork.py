"""In-place footwork for the bound M19 rigs. World units are centimetres."""
from math import pi, sin, sqrt

from mathutils import Matrix, Vector

_Z = Vector((0, 0, 1))
_LEGS = {part + side for part in ('Foot', 'Shin', 'Thigh') for side in 'LR'}


def _swing(frame, start, end):
    u = min(1, max(0, (frame - start) / (end - start)))
    return u*u*(3 - 2*u), sin(pi*u)**2


def _step(m, frame, distance, stumble):
    # Move the trailing boot first in the direction of travel. Together with
    # the external linear translation, each stance interval is stationary.
    first, second = sorted('LR', key=lambda s: distance*m['Foot'+s].translation.x)
    raised = m['Foot'+first].translation.z - 9 > 1
    switch = 8 if stumble else 10
    for side in (first, second):
        foot = m['Foot'+side]
        extra = 0
        if raised and side == first:
            # Fist contact is mid-kick. Catch weight on this boot between
            # two half steps so the rear leg can move without a flight phase.
            land, a = _swing(frame, 0, 5)
            kick, b = _swing(frame, 15, 20)
            travel, lift = (land + kick)/2, .45*(a + b)
            extra = (foot.translation.z - 9)*(1 - land + kick)
        elif raised:
            travel, lift = _swing(frame, 5, 15)
        elif side == first:
            travel, lift = _swing(frame, 0, switch)
        else:
            travel, lift = _swing(frame, switch, 20)
        pos = foot.translation
        pos.x += distance*(travel - frame/20)
        pos.z = 9 + extra + lift*(15 if stumble and side == first else 10)
        # Flatten tiny residual toe rotation at sword contact during stance.
        yaw = foot.to_euler().z
        m['Foot'+side] = (Matrix.Translation(pos) @ Matrix.Rotation(yaw, 4, 'Z')
                          @ Matrix.Rotation(.18*lift, 4, 'Y'))
    support = 1 if first == 'R' else -1
    if raised:
        return support*sin(3*pi*frame/20)
    phase = frame/switch if frame <= switch else 1 + (frame-switch)/(20-switch)
    return support*sin(pi*phase)


def _leg(m, side, shift, a, b):
    thigh, shin = m['Thigh'+side], m['Shin'+side]
    hip = thigh.translation + shift
    ankle = m['Foot'+side].translation
    # Transport the original knee plane and roll to the new hip-ankle axis.
    axis = ankle - hip
    length = axis.length
    axis.normalize()
    upper = thigh.to_3x3() @ _Z
    lower = shin.to_3x3() @ _Z
    old = upper*a + lower*b
    bend = old.rotation_difference(axis) @ (upper - lower)
    pole = (bend - axis*bend.dot(axis)).normalized()
    along = (a*a - b*b + length*length)/(2*length)
    knee = hip + axis*along + pole*sqrt(a*a - along*along)
    for bone, prev, start, end in ((thigh, upper, hip, knee), (shin, lower, knee, ankle)):
        bone[:] = prev.rotation_difference(end-start).to_matrix().to_4x4() @ bone
        bone.translation = start


def _pose(source, frame, distance, stumble):
    m = {key: mat.copy() for key, mat in source.items()}
    if frame in (0, 20):
        return m
    t = frame/20
    sway = _step(m, frame, distance, stumble)
    pulse = sin(pi*t)**2
    pitch = (.105 if distance > 0 else -.08)*pulse
    shift = Vector((0, 3*sway, 3*sway*sway - 3*pulse))
    if stumble:
        recoil = sin(2*pi*t)*sin(pi*t)
        pitch -= .24*max(0, recoil) + .035*min(0, recoil)
        shift.z -= 3*pulse
        shift.y += 5*pulse

    lengths = {}
    # Stay within both leg reach limits even on the shorter thief rig.
    for side in 'LR':
        hip = source['Thigh'+side].translation
        delta = hip + shift - m['Foot'+side].translation
        knee = source['Shin'+side].translation
        lengths[side] = ((knee - hip).length, (source['Foot'+side].translation - knee).length)
        reach = sum(lengths[side]) - .01
        shift.z += min(0, sqrt(reach**2 - delta.xy.length_squared) - delta.z)
    for side in 'LR':
        _leg(m, side, shift, *lengths[side])
    pivot = source['Chest'].translation
    swing = (Matrix.Translation(pivot + shift) @ Matrix.Rotation(pitch, 4, 'Y')
             @ Matrix.Rotation(.11*sway, 4, 'Z') @ Matrix.Translation(-pivot))
    for key in m:
        if key in ('Waist', 'Hem'):
            m[key].translation += shift
        elif key not in _LEGS:
            m[key] = swing @ source[key]
    return m


def build(actor, motion):
    """Return six independent 21-frame clips from a complete pipeline.bind bank."""
    if actor not in (1, 2, 11, 3, 4, 14):
        raise ValueError(f'Unsupported footwork actor {actor}')
    clips = {name: [] for name in ('idle', 'strike', 'critical')}
    for name, pose in motion:
        if name in clips:
            clips[name].append(pose)
    idle, strike, critical = clips['idle'][0], clips['strike'][39], clips['critical'][47]
    plan = (('approach', idle, 90, False), ('retreat', idle, -60, False),
            ('stumble', idle, -60, True), ('back_strike', strike, -60, False),
            ('back_critical', critical, -60, False), ('back_miss', strike, -60, True))
    return [(name, _pose(anchor, i, distance, stumble))
            for name, anchor, distance, stumble in plan for i in range(21)]
