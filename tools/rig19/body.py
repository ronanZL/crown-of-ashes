"""Retarget prince rigid parts in Blender. Local +Z runs along each limb, in cm."""
from copy import deepcopy
from math import sqrt
from typing import NamedTuple

from mathutils import Vector


class _Build(NamedTuple):
    leg: float
    pelvis: float
    spine: float
    depth: float
    shoulders: float
    arm: float
    girth: float


_BUILDS = {
    2: _Build(1.055, 1.07, 1.075, 1.11, 1.15, 1.025, 1.12),
    11: _Build(.945, .94, .925, .90, .89, .975, .89),
}
_Z = Vector((0, 0, 1))
_TIP = _Z * 112
_GLOVES = ('LegacyL', 'SoftL', 'TightL', 'OpenL')


def _scale(key, b):
    if key == 'Chest':
        return b.depth, b.shoulders, b.spine
    if key in ('Waist', 'Hem'):
        return b.depth, b.pelvis, 1
    if key.startswith(('Thigh', 'Shin')):
        return b.girth, b.girth, b.leg
    if key.startswith(('Arm', 'Cuff')) or key == 'LegacyL':
        return b.girth, b.girth, b.arm
    if key.startswith('Cape'):
        return 1, b.shoulders, b.spine
    return 1, 1, 1


def _legs(m, b):
    # Solve a shared hip height under both reach limits, in pelvis space
    # so the same construction works during knockdown. Keep both shoes fixed.
    up = m['Waist'].to_3x3() @ _Z
    rise = 88 * (b.leg - 1)
    hips = {}
    for side, sign in (('L', 1), ('R', -1)):
        hip = m['Waist'] @ Vector((0, sign * 9 * b.pelvis, 0))
        hips[side] = hip
        delta = hip - m['Foot' + side].translation
        height = delta.dot(up)
        horizontal_sq = delta.length_squared - height**2
        rise = min(rise, sqrt((88 * b.leg - .01)**2 - horizontal_sq) - height)
    shift = up * rise
    for side, hip in hips.items():
        hip += shift
        thigh, shin = m['Thigh' + side], m['Shin' + side]
        ankle = m['Foot' + side].translation
        axis = (ankle - hip).normalized()
        # Recover the bend plane from the animated knee, retaining axial roll.
        a, c = thigh.to_3x3() @ _Z, shin.to_3x3() @ _Z
        bend = a - c
        pole = (bend - axis * bend.dot(axis)).normalized()
        length = (ankle - hip).length
        along = (length**2 + (45**2 - 43**2) * b.leg**2) / (2 * length)
        knee = hip + axis * along + pole * sqrt((45 * b.leg)**2 - along**2)
        for bone, old, start, end in ((thigh, a, hip, knee), (shin, c, knee, ankle)):
            bone[:] = old.rotation_difference(end - start).to_matrix().to_4x4() @ bone
            bone.translation = start
    return shift


def _sword_arm(m, shoulder, b):
    upper, lower, blade = m['ArmR'], m['CuffR'], m['Sword']
    target = blade @ _TIP
    # Swing the entire chain together to preserve the authored elbow and
    # wrist angles. Allow a few cm of shoulder travel at full extension.
    arm = (upper.to_3x3() @ _Z * 30 + lower.to_3x3() @ _Z * 27) * b.arm
    reach = arm + blade.to_3x3() @ _TIP
    # Blend from chest clearance in guard to tip alignment on forward strikes.
    weight = min(1, max(0, (target.x - 125) / 45))
    weight = weight**2 * (3 - 2 * weight)
    clearance = max(0, b.depth - 1) * 20 * (1 - weight)
    shoulder += m['Chest'].to_3x3() @ Vector((clearance, 0, 0))
    aim = target - shoulder
    turn = reach.rotation_difference(reach.lerp(aim, weight)).to_matrix().to_4x4()
    shoulder += aim.normalized() * (weight * max(-3.5, min(3.5, aim.length - reach.length)))
    for bone, length in ((upper, 30), (lower, 27), (blade, 0)):
        bone[:] = turn @ bone
        bone.translation = shoulder
        shoulder = bone @ (_Z * (length * b.arm))


def _pose(m, b):
    shift = _legs(m, b)
    chest = m['Chest']
    basis = chest.to_3x3()
    for key in ('Waist', 'Hem', 'Chest'):
        m[key].translation += shift
    for key in ('Head', 'Locks'):
        m[key].translation += shift + basis @ (_Z * (56 * (b.spine - 1)))
    anchor = chest @ Vector((-10 * b.depth, 0, 36 * b.spine))
    for i in range(7):
        cape = m[f'Cape{i}']
        cape.translation = anchor
        anchor = cape @ (_Z * (15 * b.spine))

    width = 20 * (b.shoulders - 1)
    height = 30 * (b.spine - 1)
    _sword_arm(m, m['ArmR'].translation + shift + basis @ Vector((0, -width, height)), b)
    upper, lower = m['ArmL'], m['CuffL']
    upper.translation += shift + basis @ Vector((0, width, height))
    elbow = upper @ (_Z * (30 * b.arm))
    for key in _GLOVES:
        glove = m[key]
        glove.translation = elbow + (glove.translation - lower.translation) * b.arm
    lower.translation = elbow


def adapt(parts, frames, actor):
    """Return independent local meshes and world poses, in original insertion order."""
    if actor not in (1, 2, 11):
        raise ValueError(f'Unsupported rig actor {actor!r}')
    meshes = deepcopy(parts)
    poses = []
    if actor != 1:
        build = _BUILDS[actor]
        for key, (vertices, _, _) in meshes.items():
            x, y, z = _scale(key, build)
            if (x, y, z) != (1, 1, 1):
                vertices[:] = [(u*x, v*y, w*z) for u, v, w in vertices]
    for name, source in frames:
        pose = {key: matrix.copy() for key, matrix in source.items()}
        if actor != 1:
            _pose(pose, build)
        poses.append((name, pose))
    return meshes, poses
