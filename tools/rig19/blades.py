"""World-space one-handed sword choreography, before body.adapt (cm, degrees)."""
from collections import Counter
from math import atan2, degrees, pi, radians, sin, sqrt

from mathutils import Matrix, Vector

T = Matrix.Translation
Z = Vector((0, 0, 1))
LINKS = {'follow': 'strike', 'second': 'strike', 'miss': 'strike',
         'draw': 'critical', 'finish': 'critical'}
REACTIONS = {'hurt', 'block', 'dodge', 'defeat'}

# Hip x/height, spine pitch/yaw, gaze pitch, free-arm reach,
# upper arm, forearm and blade (each elevation, azimuth).
# Roland keeps the point up and checks his opponent with the free hand.
# Kyle conceals the blade behind his trailing shoulder, palm scouting ahead.
GUARD = {
    2: (0, 83, 2, -14, 0, .36, -58,-56, 34,0, 60,0),
    11: (-5, 66, 37,-49, -7, 1, -36,-148, -11,-154, -9,-166),
}

# Chamber, release and brake. The contact itself comes from the shared rig.
# A high chop drops through the target, a lateral cut checks across the hip.
HIGH = (-6,77,4,-38,-6,.96, -5,-113, 75,-32, 93,-42)
HEAVY = (-8,71,-11,-47,-8,1, 43,-129, 123,-4, 149,-5)
LOW = (14,66,30,23,9,-.45, -43,-32, -24,11, -32,19)
CROSS = (5,72,15,-18,1,.12, -44,-66, 3,-53, 8,-69)
BACK = (-12,56,42,-64,-8,.94, -24,-139, 1,-126, 6,-138)
COIL = (-13,52,47,-72,-6,1, -48,-132, 2,-9, 6,-7)
DART = (21,55,46,-37,-6,-1, -17,-29, 9,-9, 15,-4)
FLICK = (10,65,25,14,-9,-.8, -22,-37, 27,12, 44,18)


def _attack(actor, name):
    # Different preparations after a checked blow, a miss and a full lunge.
    if actor == 2:
        return {
            'strike': (.39, HIGH, LOW),
            'critical': (.43, HEAVY, (17,60,35,-30,12,-.7,-45,-41,-16,3,-23,6)),
            'riposte': (.32, (-9,74,4,-23,0,.55,-33,-78,56,-10,76,-14), CROSS),
            'follow': (.35, (1,64,24,13,5,.4,-50,-55,-9,35,-14,43), CROSS),
            'second': (.38, HIGH, LOW),
            'miss': (.32, (-9,68,17,-36,4,.7,-53,-92,15,-17,20,-21), FLICK),
            'draw': (.36, (2,68,13,-12,3,.4,-57,-70,-8,21,-17,35), FLICK),
            'finish': (.38, HEAVY, LOW),
        }[name]
    return {
        'strike': (.43, BACK, FLICK),
        'critical': (.46, COIL, DART),
        'riposte': (.41, (-14,57,18,-67,-5,.7,-27,-131,31,-39,42,-53), DART),
        'follow': (.41, (0,59,35,-15,0,.55,-46,-84,9,-61,15,-74), DART),
        'second': (.43, COIL, FLICK),
        'miss': (.37, BACK, DART),
        'draw': (.40, (-6,61,27,-49,-8,.8,-32,-115,33,-68,50,-78), CROSS),
        'finish': (.44, (-9,64,20,-61,-9,.9,7,-132,81,-33,98,-39), LOW),
    }[name]


# A guard captain's formal salute, versus a thief checking the escape route.
# Key the entire line of action for each ending, including fatigue and mourning.
ENDINGS = {
    2: {
        'cool': (HIGH, (0,84,0,-18,0,.1,-57,-56,4,0,19,0)),
        'flash': (HEAVY, (3,81,2,3,-6,.7,-32,-29,47,0,70,0)),
        'boss': ((0,81,0,-6,-4,.2,-19,-37,69,0,87,0),
                 (0,84,-4,-9,-9,0,-44,-63,57,0,81,0)),
        'somber': (CROSS, (0,82,9,-22,26,0,-63,-47,-17,0,-36,0)),
        'tired': (LOW, (8,70,23,-12,19,.25,-64,-45,-18,0,-27,0)),
    },
    11: {
        'cool': (FLICK, (-8,74,19,-58,-4,.45,-38,-134,12,-145,23,-158)),
        'flash': ((4,75,9,-22,-11,-.6,8,-57,65,-12,81,-9),
                  (6,62,39,-31,-6,.94,-23,-142,6,-159,14,-172)),
        'boss': (DART, (2,76,13,-36,-12,-.5,-31,-50,22,0,33,0)),
        'somber': (COIL, (-6,69,30,-60,24,.1,-57,-119,-19,-141,-25,-155)),
        'tired': (DART, (10,53,48,-32,20,.36,-56,-61,-5,-34,-14,-27)),
    },
}


def _rot(angle, axis='Y'):
    return Matrix.Rotation(radians(angle), 4, axis)


def _contact(m):
    def angles(key):
        v = m[key].to_3x3() @ Z
        return degrees(atan2(v.z, v.xy.length)), degrees(atan2(v.y, v.x))
    hip = m['Waist'].translation
    chest = m['Chest'].to_3x3()
    return (hip.x, hip.z, degrees(atan2(chest[0][2], chest[2][2])),
            degrees(atan2(chest[1][0], chest[1][1])), -3, -1,
            *angles('ArmR'), *angles('CuffR'), *angles('Sword'))


def _keys(actor, name, hit, starts):
    guard = GUARD[actor]
    if name == 'idle':
        return [(0,*guard), (1,*guard)]
    if name in ENDINGS[actor]:
        accent, rest = ENDINGS[actor][name]
        return [(0,*guard), (.43,*accent), (.89,*rest), (1,*rest)]
    when, chamber, brake = _attack(actor, name)
    start = starts[LINKS[name]] if name in LINKS else guard
    stop = .72 if actor == 11 and name not in ('strike','critical') else .78
    return [(0,*start), (when,*chamber), (.60,*_contact(hit)),
            (stop,*brake), (1,*guard)]


def _pose(actor, name, t, src, values):
    from motion import ik
    from sword import curve, ease
    m = {k: v.copy() for k,v in src.items()}
    x,h,pitch,yaw,nod,reach,up,uy,fp,fy,bp,by = values
    kyle = actor == 11
    if name == 'idle':
        sway = sin(2*pi*t)
        x += (8 if kyle else 1)*sway
        h += (3 if kyle else 1.2)*sin(4*pi*t if kyle else 2*pi*t)
        pitch += (5 if kyle else -1)*sway
        bp += (7 if kyle else 3)*sway
        reach -= .2*sway*sway
    # Keep the rear support and pelvis of the reference lunge at contact.
    # This also preserves body.adapt's reach-limited hip height.
    release = 0
    if name != 'idle' and name not in ENDINGS[actor]:
        release = ease(.4,.6,t)*(1-ease(.6,.78,t))
        # Drive the hips ahead of the hand, then let the elbow catch up.
        push = sin(pi*ease(.37,.60,t)) if t < .60 else 0
        x += (7 if kyle else 4)*push
        h -= (4 if kyle else 3)*push
        yaw += (8 if kyle else 13)*push
        up += (4 if kyle else 9)*push
    # Both boots remain planted. Lower the pelvis before full extension.
    pelvis = _rot(.32*yaw*(1-release)+degrees(.01)*release, 'Z')
    for side,s in [('R',-1),('L',1)]:
        foot = Vector(((-43 if kyle else -32) if s>0 else (45 if kyle else 39), s*10, 9))
        m['Foot'+side] = T(foot) @ _rot(s*22,'Z')
        delta = foot - (pelvis @ Vector((0,s*9,0)) + Vector((x,0,9)))
        h = min(h, 9+sqrt(87.8**2-delta.length_squared))
    hip = Vector((x,0,h))
    m['Waist'] = T(hip) @ pelvis
    m['Hem'] = m['Waist'] @ _rot(.36*pitch)
    for side,s in [('R',-1),('L',1)]:
        ik(m, 'Thigh'+side, 'Shin'+side, m['Waist'] @ Vector((0,s*9,0)),
           m['Foot'+side].translation, Vector((1,s*.37,0)),45,43)
    chest = T(hip+9*Z) @ _rot(pitch) @ _rot(yaw,'Z')
    m['Chest'] = chest
    head = T(chest @ Vector((1,0,56))) @ _rot(nod) @ _rot(.42*yaw-14,'Z') @ Matrix.Scale(1.11,4)
    m['Locks'] = head @ src['Head'].inverted() @ src['Locks']
    m['Head'] = head
    anchor = chest @ Vector((-10,0,36))
    for i in range(7):
        key = 'Cape'+str(i)
        # Lift the hanging cloth clear of the ground in deep crouches.
        fall = max(0, -(src[key].to_3x3() @ Z).z)
        cape = _rot(max(0, 85-h) * fall**3) @ src[key]
        m[key] = cape
        cape.translation = anchor
        anchor = cape @ (15*Z)

    joint = chest @ Vector((0,-20,30))
    for key,length,p,y in [('ArmR',30,up,uy),('CuffR',27,fp,fy),('Sword',0,bp,by)]:
        m[key] = T(joint) @ _rot(y,'Z') @ _rot(90-p)
        joint = m[key] @ (length*Z)

    # Sweep the free elbow outwards before folding the hand back to the belt.
    a,b,c,d = curve([(-1,-16,158,6,141), (0,-58,66,-12,124), (1,-32,23,15,2)], reach)
    shoulder = chest @ Vector((0,20,30))
    m['ArmL'] = T(shoulder) @ _rot(b,'Z') @ _rot(90-a)
    m['CuffL'] = T(m['ArmL'] @ (30*Z)) @ _rot(d,'Z') @ _rot(90-c)
    move = m['CuffL'] @ src['CuffL'].inverted()
    for key in ('LegacyL','SoftL','OpenL','TightL'):
        m[key] = move @ src[key]
    return m


def personalize(actor, motion):
    """Use the prince motion helpers loaded by model.py. Do not mutate the bank."""
    if actor not in GUARD:
        return motion
    from sword import curve
    counts = Counter(n for n,_ in motion)
    contacts = {}
    seen = Counter()
    for name,m in motion:
        if seen[name] == round(.6*(counts[name]-1)):
            contacts[name] = m
        seen[name] += 1
    seen.clear()
    out, starts, anchors, keys = [], {}, {}, {}
    for name,src in motion:
        i = seen[name]
        seen[name] += 1
        if name in REACTIONS:
            out.append((name,src))
            continue
        if name not in keys:
            keys[name] = _keys(actor,name,contacts[name],starts)
        t = i/(counts[name]-1)
        values = curve(keys[name],t)
        if i == 0 and name in LINKS:
            pose = {k:v.copy() for k,v in anchors[LINKS[name]].items()}
        else:
            pose = _pose(actor,name,t,src,values)
        if t == .6 and name != 'idle' and name not in ENDINGS[actor]:
            for key in ('ArmR','CuffR','Sword'):
                pose[key] = src[key].copy()
        if (name,i) in (('strike',39),('critical',47)):
            starts[name], anchors[name] = values, pose
        out.append((name,pose))
    return out
