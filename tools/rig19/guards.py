"""World-space pose pass after lance/axe.bind. Units are cm and radians."""
from collections import Counter
from math import pi, sin, sqrt
from mathutils import Matrix, Vector

T = Matrix.Translation
Z = Vector((0, 0, 1))
LINK = dict(follow='strike', second='strike', miss='strike', draw='critical', finish='critical')
HEAVY = {'critical', 'second', 'finish', 'riposte'}

# Hip x/z, forward bend, shoulder yaw, gaze pitch, grip x/z, weapon elevation.
# Elena salutes, presents the standard, stands watch, rests or bows.
KNIGHT = {
    'idle': (-3, 92, -.04, -.94, -.09, 10, 96, .66),
    'cool': (-3, 94, -.06, -.74, -.14, 22, 103, 1.49),
    'flash': (3, 91, -.12, -.55, -.28, 23, 114, .92),
    'boss': (7, 83, .15, -1.14, -.05, 20, 110, .04),
    'tired': (6, 77, .43, -.90, .39, 24, 83, -.34),
    'somber': (1, 90, .28, -.72, .58, 34, 94, 1.47),
}
# Bruno shoulders the axe, hoists it, bars the way, sags or lowers the edge.
SMITH = {
    'idle': (-4, 82, .23, -.61, .08, 20, 93, 1.04),
    'cool': (-5, 88, -.04, -.54, -.11, 22, 124, 2.03),
    'flash': (2, 93, -.14, -.32, -.34, 15, 162, 1.28),
    'boss': (7, 73, .36, -.44, -.03, 39, 91, .25),
    'tired': (5, 67, .64, -.53, .55, 41, 70, -.36),
    'somber': (-4, 83, .31, -.78, .67, 16, 84, -.50),
}


def _rot(angle, axis='Y'):
    return Matrix.Rotation(angle, 4, axis)


def _ease(a, b, t):
    u = min(1, max(0, (t-a)/(b-a)))
    return u*u*(3-2*u)


def _guard(knight, name, t):
    poses = KNIGHT if knight else SMITH
    rest = Vector(poses['idle'])
    if name == 'idle':
        breath = sin(2*pi*t)
        return rest + breath * Vector(
            (0, 1, -.025, .04, -.03, 1, 2, .04) if knight else
            (2, 3, -.07, .08, -.05, 3, 5, .10))
    # Draw in to salute or brace the weight before the final extension.
    prep = Vector((0, 87, .10, -1.11, .13, -6, 107, .32) if knight else
                  (-8, 68, .47, -.84, .35, 13, 79, .50))
    quiet = name in ('somber', 'tired')
    if quiet:
        prep = rest.lerp(prep, .35)
    pose = rest.lerp(prep, _ease(0, .26, t))
    pose = pose.lerp(Vector(poses[name]), _ease(.26, .91 if quiet else .72, t))
    if name == 'flash':
        pose[7] += .40*sin(pi*_ease(.26, .84, t))
    if name == 'tired':
        pose[1] -= 6*sin(pi*_ease(.64, 1, t))
    return pose


# Offsets from weapon-specific attack curves. The contact pose is locked.
def _attack(knight, name, t, base_grip, rest):
    heavy = name in HEAVY
    source = LINK.get(name)
    strength = dict(follow=.62, second=.83, miss=1.12, draw=.74,
                    finish=1.18, riposte=.69).get(name, 1)
    ready = Vector(KNIGHT['idle'] if knight else SMITH['idle'])
    ready -= Vector((0, 91, .05, -1.02, -.006, 5, 102, .24) if knight else
                    (0, 91, .05, -1.02, -.006, base_grip.x, base_grip.z, .64))
    brace = _ease(0, .18, t)*(1-_ease(.19, .33, t))
    wind = _ease(.13, .32 if knight else .39, t)*(1-_ease(.44, .59, t))
    settle = _ease(.61, .73, t)*(1-_ease(.79, 1, t))
    if source:
        settle += 1-_ease(0, .18, t)
    if knight:
        # Withdraw the point under a high elbow, then drive on a level line.
        coil = Vector((-4, -5, -.17, -.23, .05, -10, 0, 0) if heavy else
                      (-3, -4, -.12, -.17, .04, -8, 0, 0))
        offset = coil * (strength*wind)
        offset += Vector((0, 0, -.06, 0, -.11, 0, 7, .12)) * brace
        offset += Vector((-3, 2, -.11, .12, -.07, -6, 0, 0)) * settle
    else:
        # Sink over the back leg, arch under the haft, absorb with both knees.
        offset = Vector((-4, -7, .19, -.16, .14, -5, -7, -.31)) * (brace*strength)
        offset += Vector((-3, 0, -.17, .13, .19, -9, 1, .24)) * (wind*strength)
        offset += Vector((2, -6, .13, .09, .22, 1, -2, -.04)) * settle
    return offset + ready*rest


def _pose(knight, name, t, src, base_grip, start, idle):
    from motion import ik
    m = src.copy()
    attack = name not in KNIGHT
    gap = 38 if knight else 20
    if attack:
        rest = (0 if name in LINK else 1-_ease(0, .19, t)) + _ease(.79, 1, t)
        dx, dz, bend, twist, nod, gx, gz, tilt = _attack(knight, name, t, base_grip, rest)
        hip = src['Waist'].translation + Vector((dx, 0, dz))
        waist = _rot(.78*twist, 'Z') @ src['Waist']
        chest = _rot(bend) @ src['Chest'] @ _rot(twist, 'Z')
        head = _rot(nod) @ src['Head'] @ _rot((.16 if knight else .41)*rest, 'Z')
        shaft = _rot(-tilt) @ src['Sword']
        grip = src['Sword'].translation + Vector((gx, 0, gz))
        if not knight:
            grip.y += (-14-base_grip.y)*rest
        if knight:
            gap = (src['Sword'].inverted() @ (src['CuffL'] @ (27*Z))).z
            if name not in LINK:
                gap -= 1-_ease(0, .20, t)
            gap -= _ease(.79, 1, t)
        elif name in HEAVY:
            tuck = _ease(.20, .39, t)*(1-_ease(.39, .57, t))
            for side, x, z in [('L', 8, 15), ('R', -11, 7)]:
                foot = src['Foot'+side].copy()
                foot.translation += Vector((x, 0, z))*tuck
                m['Foot'+side] = foot
    else:
        x, z, lean, yaw, gaze, g, h, pitch = _guard(knight, name, t)
        hip = Vector((x, 0, z))
        waist = _rot(.78*yaw, 'Z')
        chest = _rot(lean) @ _rot(yaw, 'Z')
        head = _rot(gaze) @ _rot(-.68 if knight else -.43, 'Z') @ Matrix.Scale(1.11, 4)
        grip = Vector((g, -25 if knight else -14, h))
        shaft = _rot(pi/2-pitch)

    # Keep boots planted and lower the shared pelvis at full extension.
    sides = [('R', -1), ('L', 1)]
    for side, s in sides:
        ankle = m['Foot'+side].translation
        d = hip + waist.to_3x3() @ Vector((0, s*9, 0)) - ankle
        hip.z = min(hip.z, ankle.z + sqrt(87.95**2-d.xy.length_squared))
    waist.translation = hip
    chest.translation = hip + 9*Z
    head.translation = chest @ Vector((1, 0, 56))
    m.update(Waist=waist, Chest=chest, Head=head)
    # Blend cloth in its attachment space so the chain stays connected.
    ref = start if t < .5 else idle
    weight = 1-_ease(0, .16, t) if t < .5 else _ease(.84, 1, t)
    if not attack:
        weight = 0
    for parent, key in [('Waist', 'Hem'), ('Head', 'Locks')]:
        local = src[parent].inverted() @ src[key]
        if weight:
            local = local.lerp(ref[parent].inverted() @ ref[key], weight)
        m[key] = m[parent] @ local
    anchor = chest @ Vector((-10, 0, 36))
    for i in range(7):
        cape = src[f'Cape{i}'].copy()
        if weight:
            cape = cape.lerp(ref[f'Cape{i}'], weight)
        cape.translation = anchor
        m[f'Cape{i}'] = cape
        anchor = cape @ (15*Z)

    axis = shaft.to_3x3() @ Z
    shoulders = [chest @ Vector((0, s*20, 30)) for _, s in sides]
    for _ in range(4):
        for i, shoulder in enumerate(shoulders):
            d = grip + i*gap*axis - shoulder
            if d.length > 56.98:
                grip -= d.normalized()*(d.length-56.98)
    shaft.translation = grip
    m['Sword'] = shaft
    for i, (side, s) in enumerate(sides):
        ik(m, 'Thigh'+side, 'Shin'+side, waist @ Vector((0, s*9, 0)),
           m['Foot'+side].translation, Vector((1, s*(.24 if knight else .55), 0)), 45, 43)
        pole = Vector((-.8, s*.68, -.76) if knight else (-.55, s*1.28, -.59))
        ik(m, 'Arm'+side, 'Cuff'+side, shoulders[i], grip+i*gap*axis, pole, 30, 27)
    m['LegacyL'] = m['CuffL'].copy()
    for key in ('OpenL', 'SoftL', 'TightL'):
        m[key] = T(grip+gap*axis) @ Matrix.Scale(.00001, 4)
    return m


def personalize(actor, motion):
    if actor not in (3, 4):
        return motion
    base_grip = next(m['Sword'].translation for name, m in motion if name == 'strike')
    idle = next(m for name, m in motion if name == 'idle')
    counts = Counter(name for name, _ in motion)
    seen, anchors, result = Counter(), {}, []
    for name, src in motion:
        i = seen[name]
        seen[name] += 1
        if name in LINK and i == 0:
            pose = {k:v.copy() for k,v in anchors[LINK[name]].items()}
        elif name in KNIGHT or name in LINK or name in ('strike', 'critical', 'riposte'):
            start = anchors[LINK[name]] if name in LINK else idle
            pose = _pose(actor == 3, name, i/(counts[name]-1), src, base_grip, start, idle)
        else:
            pose = src
        if (name, i) in (('strike', 39), ('critical', 47)):
            anchors[name] = pose
        result.append((name, pose))
    return result
