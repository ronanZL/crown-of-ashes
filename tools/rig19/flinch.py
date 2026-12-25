"""Impact responses for bound foot soldiers. Units are cm and radians."""
from math import atan2, sqrt

from mathutils import Matrix, Vector

if __package__:
    from .footwork import _leg
else:
    from footwork import _leg

_T = Matrix.Translation
_Z = Vector((0, 0, 1))
# Recoil, knee compression, shoulder twist, weapon swing, off-hand swing.
# Positive swing lowers a forward point. Kyle carries his blade in reverse.
_STYLE = {
    1:  (1.00, 1.00, .26, .23, -.38),
    2:  (.74, .83, -.19, .32, -.24),
    11: (1.15, .62, .39, .17, .36),
    3:  (.86, .90, .20, .32, 0),
    4:  (.78, 1.16, -.24, .48, 0),
    5:  (1.08, 1.04, -.32, -.27, 0),
    14: (.93, 1.24, .42, -.39, .35),
    7:  (1.14, .98, -.30, .42, -.52),
    10: (.90, 1.10, .18, -.23, -.36),
    26: (.82, .78, -.37, -.46, .43),
}


def _r(angle, axis='Y'):
    return Matrix.Rotation(angle, 4, axis)


def _ease(i, start, end):
    t = min(1, max(0, (i-start)/(end-start)))
    return t*t*(3-2*t)


def _pulse(i, peak, end):
    return _ease(i, 0, peak) - _ease(i, peak, end)


def _arms(m, src, body, actor, swing, free):
    # Both hands on the same object rotate about the shoulder line. This
    # keeps the nock, both string segments and shaft grips in register.
    paired = actor in (3, 4, 5)
    right = src['ArmR'].translation
    left = src['ArmL'].translation
    axis = (left-right).normalized() if paired else 'Y'
    weapon = body @ _T(right) @ _r(swing, axis) @ _T(-right)
    off = weapon if paired else body @ _T(left) @ _r(free) @ _T(-left)
    for key in ('ArmL', 'CuffL', 'LegacyL', 'OpenL', 'SoftL', 'TightL', 'KnucklesL'):
        if key in m:
            m[key] = off @ src[key]
    for key in ('ArmR', 'CuffR', 'Sword', 'Top', 'Bottom', 'StringTop',
                'StringBottom', 'Arrow', 'Wyrm', 'Jaw'):
        if key in m:
            m[key] = weapon @ src[key]


def _cape(m, src, body, wave, land):
    anchor = body @ src['Cape0'].translation
    spread = _ease(anchor.z, src['Cape0'].translation.z, 38)
    for j in range(7):
        key = 'Cape'+str(j)
        mat = src[key]
        # As the hips sink, trail the cloth behind the shoulders and
        # progressively lay the twisted strips flat on the floor.
        rot = _r(wave(j)) @ mat.to_3x3().to_4x4()
        rest = -1.57 - min(.42, max(0, anchor.z-9)/((7-j)*16))
        target = _r(-1.61+(rest+1.61)*land) @ Matrix.Diagonal((*mat.to_scale(), 1))
        rot = rot.lerp(target, max(land, spread))
        rot.translation = anchor
        m[key] = rot
        if j < 6:
            joint = mat.inverted() @ src['Cape'+str(j+1)].translation
            anchor = rot @ joint


def _pose(actor, src, clip, i):
    m = {k: v.copy() for k, v in src.items()}
    if i == 0 or (i == 20 and clip != 'fall'):
        return m
    recoil, knees, twist, weapon, free = _STYLE[actor]
    falling = clip == 'fall'
    brace = clip == 'armor'
    force = {'light': .47, 'heavy': 1, 'armor': .68, 'fall': .86}[clip]
    hit = force*_pulse(i, 6, 14 if falling else 16)
    sink = force*_pulse(i, 7, 19)
    lag = force*_pulse(i, 8, 20)
    recover = 0 if falling else force*(_ease(i, 9, 14)-_ease(i, 14, 20))
    drop = _ease(i, 5, 15) if falling else 0
    land = _ease(i, 9, 18) if falling else 0
    bounce = _pulse(i-17, 1, 3) if falling and i >= 17 else 0

    hip = src['Waist'].translation
    shift = Vector((-14*recoil*hit, 11*twist*sink, -knees*(24 if brace else 16)*sink))
    if falling:
        back = {2: 42, 11: 34}.get(actor, 55)
        shift = shift.lerp(Vector((-back-hip.x, 0, (30 if actor in (7, 10, 26) else 26)-hip.z)), drop)
    lengths = {}
    for side in 'LR':
        a, b, c = (src[k+side].translation for k in ('Thigh', 'Shin', 'Foot'))
        lengths[side] = ((b-a).length, (c-b).length)
        delta = a+shift-c
        reach = sum(lengths[side])-.01
        shift.z += min(0, sqrt(reach**2-delta.xy.length_squared)-delta.z)
    for side in 'LR':
        _leg(m, side, shift, *lengths[side])
    if actor == 11 and falling:
        # Open the folded knee outwards over the tucked rear heel.
        root = m['ThighL'].translation
        axis = (m['FootL'].translation-root).normalized()
        roll = _T(root) @ _r(-1.34*drop, axis) @ _T(-root)
        for key in ('ThighL', 'ShinL'):
            m[key] = roll @ m[key]
    m['Waist'].translation += shift
    hem = .14*(lag-hit)
    if falling and actor in (7, 10, 26):
        hem -= 1.59*_ease(i, 4, 13)
    m['Hem'] = _T(hip+shift) @ _r(hem) @ _T(-hip) @ src['Hem']

    chest = src['Chest']
    pivot = chest.translation
    up = chest.to_3x3() @ _Z
    pitch = -(.14 if brace else .51)*recoil*hit + .12*recover
    pitch -= (1.63+atan2(up.x, up.z))*land
    yaw = twist*hit*(1.65 if brace else 1)
    body = _T(pivot+shift) @ _r(yaw, 'Z') @ _r(pitch) @ _T(-pivot)
    m['Chest'] = body @ chest
    neck = src['Head'].translation
    nod = .27*sink-.30*hit+.16*lag+.25*land+.09*bounce
    head = body @ _T(neck) @ _r(nod) @ _T(-neck)
    m['Head'] = head @ src['Head']
    trail = {3: 1.15, 5: 1.38, 14: .6, 10: .75, 26: 1.0}.get(actor, 0)
    m['Locks'] = head @ _T(neck) @ _r(.32*(lag-hit)-trail*land) @ _T(-neck) @ src['Locks']
    swing = weapon*lag - .12*recover
    if brace:
        swing = -.32*hit + weapon*(lag-hit)
    if actor == 11:
        swing = weapon*lag + .58*hit
    swing += {11: 2.58, 3: -.92, 4: .37, 5: .31, 10: .14}.get(actor, .44)*land
    settle = _ease(i, 14, 20) if falling else 0
    swing -= {1: .85, 2: .84, 4: .57, 14: 1.05, 7: .8, 26: .88}.get(actor, 0)*settle
    off = free*lag+.39*land-(1.45 if actor == 11 else 1.03)*settle
    _arms(m, src, body, actor, swing, off)
    _cape(m, src, body, lambda j: force*(.35*_pulse(i-j*.4, 8, 17)-.19*hit), land)
    return m


def build(actor, motion):
    """Build four independent 21-frame responses from the bound idle guard."""
    idle = next(m for name, m in motion if name == 'idle')
    return [(clip, _pose(actor, idle, clip, i))
            for clip in ('light', 'heavy', 'armor', 'fall') for i in range(21)]
