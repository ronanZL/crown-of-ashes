"""Acting layer after arcane.bind. Targets in camera-aligned cm from chest centre."""
from itertools import groupby
from math import pi, sin

from mathutils import Matrix, Vector

if __package__:
    from .arcane import LINK
else:
    from arcane import LINK

T, R = Matrix.Translation, Matrix.Rotation

# Spine pitch/yaw offsets, gaze pitch, grip xyz, implement pitch, free hand xyz.
# Each row is a complete gesture so both hands can lead the recovery together.
NOEL = {
    'idle': (.16,.15,.48, 32,-26,-12,-.43, 38,-11,1),
    'strike': (.24,.24,.56, 36,-24,-15,-.64, 35,-14,4),
    'critical': (-.15,-.27,-.32, 35,-29,14,.29, 48,13,31),
    'follow': (.09,.23,.31, 32,-30,4,-.52, 48,-6,13),
    'second': (-.14,-.26,-.23, 26,-36,13,.59, 39,22,37),
    'draw': (.26,.17,.42, 31,-25,-29,-.87, 44,-10,-12),
    'finish': (-.16,.08,-.4, 34,-26,18,-.32, 48,6,26),
    'miss': (.17,-.22,.31, 19,-40,-11,-.19, 54,18,-20),
    'riposte': (.21,.24,.38, 34,-26,-6,.11, 51,2,6),
    # Check a footnote, show off, salute, close to chest, lose the line.
    'cool': (.09,.12,.28, 34,-25,-14,-.55, 26,-4,22),
    'flash': (-.13,.22,-.24, 42,-24,12,.24, 57,16,19),
    'boss': (-.08,-.13,.05, 24,-32,-8,-.18, 36,6,34),
    'somber': (.12,.19,.18, 21,-21,-19,-.12, 29,-12,-7),
    'tired': (.17,.12,.17, 12,-38,-41,.78, 26,-4,23),
}
CECILIA = {
    'idle': (.04,.32,.23, 29,-19,-17,.02, 28,-11,-5),
    'strike': (.16,.3,.34, 30,-17,-11,-.05, 30,-12,1),
    'critical': (-.08,.41,-.25, 39,-21,15,.08, 40,-14,6),
    'follow': (.07,.23,.16, 41,-26,-14,.42, 54,1,-4),
    'second': (-.09,.56,-.27, 34,-21,18,.16, 57,7,21),
    'draw': (.19,.38,.43, 32,-20,-29,.02, 31,-12,-15),
    'finish': (-.13,.28,-.28, 41,-24,17,.23, 26,-4,4),
    'miss': (.05,.25,.24, 33,-28,-16,.68, 52,4,11),
    'riposte': (.14,.42,.13, 40,-24,-18,.69, 54,7,0),
    # Blessing, invocation, vigil, prayer, lean into the staff.
    'cool': (.01,.31,.08, 34,-23,-26,.06, 51,3,-8),
    'flash': (-.14,.37,-.18, 41,-24,16,.18, 54,9,21),
    'boss': (-.07,.29,.0, 42,-22,-32,0, 23,-4,-6),
    'somber': (.14,.33,.18, 29,-19,-20,.03, 29,-12,-9),
    'tired': (.13,.34,.12, 35,-20,-36,-.05, 34,-16,-25),
}
LUMINA = {
    'idle': (-.08,-.19,-.16, 19,-33,9,.16, -14,40,-28),
    'strike': (-.04,-.22,-.19, 23,-32,13,.27, -23,41,-19),
    'critical': (-.16,-.21,-.37, 15,-38,27,.46, -29,44,7),
    'follow': (.14,.23,.15, 37,-30,-8,.71, -7,44,-35),
    'second': (-.14,-.18,-.32, 31,-38,17,.25, -25,40,23),
    'draw': (.19,.22,.28, 31,-29,-23,.34, 26,9,-24),
    'finish': (-.08,-.24,-.26, 12,-36,32,.65, -31,42,13),
    'miss': (.06,.16,.06, 34,-33,8,.17, 16,46,25),
    'riposte': (.24,.11,.31, 26,-30,-11,.33, -23,40,-13),
    # Listen to the stone, call upward, dismiss, remember, cradle.
    'cool': (-.05,-.13,-.08, 21,-32,10,.11, -19,38,-31),
    'flash': (-.18,-.21,-.39, 23,-38,28,.26, -27,46,18),
    'boss': (-.14,-.27,-.08, 42,-25,-3,1.1, -25,36,-17),
    'somber': (.03,.19,.04, 24,-23,-8,.22, 30,-10,2),
    'tired': (.08,.24,.06, 31,-21,-27,.32, 38,-11,-19),
}
SCORES = {7:NOEL, 10:CECILIA, 26:LUMINA}
STRONG = {'critical','second','finish','riposte'}
CASTS = set(LINK) | STRONG | {'strike'}
PALMS = {7: ((62,5,9),(54,10,33)), 10: ((56,4,-19),(49,1,6)),
         26: ((-18,52,-14),(-26,45,15))}


def _cue(name, t):
    """Gesture weight, release, and secondary wrist sweep."""
    from motion import smooth
    if name == 'idle':
        return sin(pi*t)**2, 0, sin(2*pi*t) if 0<t<1 else 0
    if name not in CASTS:
        return smooth(0,.29,t), 0, sin(pi*smooth(.06,.76,t))
    strong = name in STRONG
    start = .42 if strong else .36
    release = smooth(start,.60,t)
    gather = smooth(.01,.30,t)*(1-release)
    return gather, release*(1-smooth(.71,1,t)), sin(pi*smooth(.24,.60,t))


def _dragon(m, src, gather, fire, sweep, force):
    # Emerge horns first, uncoil from the stone, then hinge the lower jaw.
    stone = m['Sword'] @ Vector((0,0,13))
    old = src['Sword'] @ Vector((0,0,13))
    scale = 1 + gather*(.63+.52*force) + .22*sweep
    turn = R(-.32*gather+.19*sweep,4,'Y')
    wyrm = T(stone) @ turn @ Matrix.Scale(scale,4) @ T(-old) @ src['Wyrm']
    m['Wyrm'] = wyrm
    m['Jaw'] = wyrm @ R(.19*gather+.35*sweep+(.56+.15*force)*fire,4,'Y')


def _act(actor, name, t, src, prior):
    from motion import ik, smooth
    score = SCORES[actor]
    if name not in score:
        return src
    gather, fire, sweep = _cue(name,t)
    key = Vector(score[name])
    if name not in CASTS and name != 'idle':
        # Pass through the character's signature pose before the final tableau.
        key = Vector(score['idle']).lerp(key,smooth(.27,.84,t))
    force = float(name in STRONG)
    if prior:
        old_fire, old_force = prior
        blend = smooth(0,.28,t)
        force = old_force*(1-blend)+force*blend
        gather *= blend
        fire = old_fire*(1-blend)+fire*blend
    if not (gather or fire or sweep):
        return src
    m = src.copy()
    pivot = src['Chest'].translation
    body = T(pivot) @ R(key[0]*gather,4,'Y') @ R(key[1]*gather,4,'Z') @ T(-pivot)
    m['Chest'] = body @ src['Chest']
    for i in range(7):
        bone = f'Cape{i}'
        m[bone] = body @ src[bone]
    neck = body @ src['Head'].translation
    gaze = key[2]*gather + (.14 if actor==26 else -.1)*fire
    head = T(neck) @ R(gaze-key[0]*gather,4,'Y') @ T(-neck) @ body
    for bone in ('Head','Locks'):
        m[bone] = head @ src[bone]

    centre = m['Chest'] @ Vector((0,0,30))
    grip = src['Sword'].translation.lerp(centre+Vector(key[3:6]),gather)
    pitch = src['Sword'].to_euler().y
    pitch += (key[6]-pitch)*gather
    # Page flick, high blessing arc, and outward spiral of the stone.
    amplitude = .26 if name=='idle' else 1
    arc = amplitude*sweep
    grip += Vector({7:(8,0,10),10:(6,0,11),26:(12,-5,6)}[actor])*arc
    pitch += {7:.42,10:.18,26:-.32}[actor]*arc
    palm = src['CuffL'] @ Vector((0,0,27))
    if name not in CASTS and name!='idle':
        palm = centre+Vector({7:(32,6,-10),10:(24,4,-8),26:(36,7,-25)}[actor])
    palm = palm.lerp(centre+Vector(key[7:]),gather)
    low, high = map(Vector,PALMS[actor])
    palm = palm.lerp(centre+low.lerp(high,force),fire)
    palm.z += arc*({7:16,10:8,26:-13}[actor])
    for side, sign, target in [('R',-1,grip),('L',1,palm)]:
        pole = Vector((-.6,sign*.84,-1))
        if actor == 26 and side == 'L':
            # Keep the elbow behind her as the trailing arm passes the ribs.
            pole = pole.lerp(Vector((-1.5,0,-.4)),smooth(0,.34,gather+fire))
        ik(m,'Arm'+side,'Cuff'+side,m['Chest'] @ Vector((0,20*sign,30)),
           target,pole,30,27)
    wrist = m['CuffR'] @ Vector((0,0,27))
    m['Sword'] = T(wrist) @ R(pitch,4,'Y')
    if fire == 1:
        m['Sword'] = src['Sword']
    cuff = m['CuffL']
    for bone in ('LegacyL','SoftL','OpenL','TightL'):
        m[bone] = cuff @ src['CuffL'].inverted() @ src[bone]
    if actor==26:
        _dragon(m,src,gather if name in CASTS else 0,fire,arc if name in CASTS else 0,force)
        if fire == 1:
            m['Wyrm'] = src['Wyrm']
    return m


def personalize(actor, motion):
    if actor not in SCORES:
        return motion
    result, anchors = [], {}
    for name, rows in groupby(motion,key=lambda row:row[0]):
        clip = list(rows)
        previous = anchors.get(LINK.get(name))
        for i, (_,src) in enumerate(clip):
            t = i/(len(clip)-1)
            pose = previous[0] if previous and not i else _act(
                actor,name,t,src,previous[1] if previous else None)
            if i == {'strike':39,'critical':47}.get(name):
                anchors[name] = pose, (_cue(name,t)[1], float(name in STRONG))
            result.append((name,pose))
    return result
