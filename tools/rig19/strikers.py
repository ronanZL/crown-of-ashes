"""Character choreography on top of arrow.bind. Units are cm and radians."""
from collections import Counter
from math import pi, sin
from mathutils import Matrix

if __package__:
    from . import arrow
else:
    import arrow

V, T, R, Z = arrow.V, arrow.T, arrow.R, arrow.Z
ease = arrow.ease


def _blend(a, b, u):
    return tuple(x+(y-x)*u for x,y in zip(a,b))


def _keys(t, *poses):
    for (a, start), (b, end) in zip(poses, poses[1:]):
        if t <= b:
            return _blend(start, end, ease(a,b,t))
    return poses[-1][1]


# Hip travel, crouch, shoulder turn, lean, chin, gaze, step.
# Lia adds bow height, extension, wrist flourish, tension, release.
# Leo adds right and left palm targets relative to the sternum.
SCOUT = (3, 5, -.18, .17, .04, -.51, 0, .16, .18, -.18, 0, 0)
GUARD = (5, 13, .24, .29, .14, -.42, 0, 25,-20,46, 49,14,37)

# Mid-gesture and settled poses. Lia checks the string, raises the bow,
# scans the clearing, lowers her gaze or folds over the bow.
HUNT = {
    'cool': ((-4,4,.18,-.08,.23,-.66,0,.62,.24,0,.34,0),
             (0,1,.14,.02,-.06,-.34,0,.29,.16,-.42,0,0)),
    'flash': ((-7,6,-.32,-.19,-.29,-.26,0,1,.39,1.58,0,1),
              (-3,2,-.18,-.10,-.12,-.48,0,.84,.24,.92,0,.8)),
    'boss': ((6,10,-.39,.24,.13,-.1,0,.65,.86,0,0,1),
             (4,5,-.31,.12,0,-.17,0,.57,.55,.14,0,1)),
    'somber': ((-2,4,.27,.02,.35,-.85,0,.32,.18,0,0,.65),
               (-4,5,.36,.07,.48,-.92,0,-.25,.06,-.2,0,.4)),
    'tired': ((8,22,-.2,.49,.53,-.51,0,-.34,.53,-.5,0,0),
              (5,14,-.16,.36,.33,-.46,0,-.13,.41,-.4,0,0)),
}

# Leo taps his gloves, salutes the crowd, squares up, pays respect,
# or drops both hands to his knees.
RING = {
    'cool': ((2,7,.54,.12,.19,-.68,0,30,-8,33,30,9,33),
             (-3,4,.48,.02,-.13,-.64,0,19,-23,42,32,21,5)),
    'flash': ((-5,12,.37,.14,.12,-.56,0,12,-24,21,26,21,19),
              (-6,3,.58,-.17,-.24,-.74,0,2,-26,83,28,18,12)),
    'boss': ((9,19,-.09,.38,.21,-.21,0,26,-19,42,64,9,41),
             (7,10,.54,.21,.09,-.3,0,23,-17,46,39,14,49)),
    'somber': ((1,6,.61,.11,.11,-.9,0,21,-13,34,19,21,-4),
               (-1,9,.64,.29,.47,-.84,0,24,-11,31,22,19,-12)),
    'tired': ((6,26,.45,.68,.51,-.38,0,22,-18,-12,41,16,-10),
              (4,18,.37,.51,.29,-.46,0,16,-20,-18,39,16,-12)),
}


def _lia(name, t, start, heavy):
    # Quick shots rise from cover. A power shot arcs above the eye line
    # before settling at the cheek. Keep a high bow for a second arrow.
    linked = name in arrow.LINK
    height = dict(follow=.52, second=.29, draw=.82, finish=.68, miss=.08,
                  riposte=-.18).get(name,.03)
    nock = (-6,12,-.26,.12,.12,-.35,0,height,.24,0,0,0)
    draw = ((-10,16,-.48,-.19,-.13,-.2,0,1,.9,.67,1,0) if heavy else
            (6,10,-.42,.08,.09,-.24,0,.85,.94,0,1,0))
    aim = (-4,5,-.37,-.05,.07,-.26,0,1,1,0,1,0)
    loose = (*aim[:10],0,1)
    trail = (-8,6,-.51,-.14,-.04,-.21,0,.97,.93,.23,0,1)
    return _keys(t,(0,start),(.18 if linked else .14,nock),
                 (.38 if heavy else .45,draw),(.54,aim),(.60,loose),
                 (.695,trail), (1,SCOUT))


def _leo(name, t, start, heavy):
    right = name in ('critical','riposte','follow','second','miss')
    # Slip under the return blow. A short lead feint masks the rear cross.
    slip = dict(follow=18, second=26, draw=11, finish=23, miss=29,
                riposte=24).get(name,15)
    weave = (-5,slip,.06,.37,.21,-.24,0,22,-21,44,52,11,45)
    rear = (-13,26,-.46,.24,.15,-.23,0,-8,-29,8,41,13,47)
    lead = (-9,19,.94,.18,.12,-.29,0,26,-18,48,12,29,21)
    coil = rear if right else lead
    if not heavy:
        coil = _blend(GUARD,coil,.56)
    # Match the bound jab/cross at contact, including the elbow pole.
    arm = (82,-12,34+7*heavy) if right else (82,12,34+7*heavy)
    hands = (*arm,23,15,45) if right else (32,-18,43,*arm)
    impact = (24 if heavy else 15,12,1.94 if right else -.34,.39,.09,-.26,1,*hands)
    cover = (12,17,.49,.32,.16,-.32,.67,27,-15,48,41,12,43)
    return _keys(t,(0,start),(.2,weave),(.41 if heavy else .37,coil),
                 (.60,impact),(.64,impact),(.79,cover),(1,GUARD))


def _controls(bow,name,t,start):
    ready = SCOUT if bow else GUARD
    if name=='idle':
        u = .5-.5*sin(2*pi*t+pi/2)
        if bow:
            return _blend(ready,(-2,2,-.34,.04,-.09,-.19,0,.43,.31,0,0,0),u)
        return _blend(ready,(-4,18,.02,.23,.06,-.22,0,18,-19,43,57,12,44),
                      u+.18*sin(4*pi*t)*u)
    if name in arrow.WIN:
        mid,end = (HUNT if bow else RING)[name]
        return _keys(t,(0,ready),(.41,mid),(.86,end))
    heavy = name in ('critical','second','finish','riposte')
    return (_lia if bow else _leo)(name,t,start,heavy)


def _pose(m, bow, c, name, t):
    from motion import ik
    x,drop,turn,lean,chin,gaze,step = c[:7]
    hip = V(x,0,91-drop)
    waist = T(hip)@R(-.7956+.44*turn,'Z')
    chest = T(hip+9*Z)@R(lean)@R(-1.02+turn,'Z')
    head = T(chest@V(1,0,56))@R(chin)@R(gaze,'Z')@Matrix.Scale(1.11,4)
    m.update(Waist=waist,Hem=waist@R(.22*step),Chest=chest,Head=head,
             Locks=head@R(.23*step-.6*lean))
    for side,s in [('R',-1),('L',1)]:
        foot = V(21*s,9*s,9)
        if s>0:
            foot += V(25*step,0,9*sin(pi*step))
        m['Foot'+side] = T(foot)@R(.45*s,'Z')
        ik(m,'Thigh'+side,'Shin'+side,waist@V(0,s*9,0),foot,V(1,s*.32,0),45,43)
    base = T(chest.translation)
    if bow:
        up,extend,win,pull,release = c[7:]
        snap = sin(pi*ease(.60,.68,t))-.42*sin(pi*ease(.68,.77,t))
        show = ease(.07,.20,t) if name in arrow.ATTACK and t<=.60 else 0
        arrow.archery(m,base,up,extend,pull,snap if name in arrow.ATTACK else 0,
                      release,max(.00001,show),win)
        if name in arrow.ATTACK and .54<t<.60:
            # Once free, the drawing hand travels back along the cheek.
            # Interpolating against the moving nock would drag it forward.
            anchor = m['Sword']@V(-64,-4,5)
            hand = anchor.lerp(base@V(-13,-21,42),release)
            arrow.arm(m,'R',hand,V(-1,-1,-1+1.6*pull))
    else:
        for side,s,target in [('R',-1,c[7:10]),('L',1,c[10:])]:
            arrow.arm(m,side,base@V(*target),V(-.6,.85*s,-1))
        m['Sword'] = m['CuffR'].copy()
        m['KnucklesL'] = m['CuffL'].copy()
    m['LegacyL'] = m['CuffL'].copy()
    for key in ('OpenL','SoftL','TightL'):
        m[key] = m['CuffL']@Matrix.Scale(.00001,4)
    anchor = chest@V(-10,0,36)
    for j in range(7):
        cape = m['Cape'+str(j)]
        cape.translation = anchor
        anchor = cape@(15*Z)


def personalize(actor, motion):
    if actor not in (5,14):
        return motion
    bow = actor==5
    counts = Counter(name for name,_ in motion)
    indices = Counter()
    anchors = {}
    result = []
    for name,source in motion:
        i = indices[name]
        indices[name] += 1
        if name not in arrow.ATTACK and name not in arrow.WIN and name!='idle':
            result.append((name,source))
            continue
        t = i/(counts[name]-1)
        start = SCOUT if bow else GUARD
        if name in arrow.LINK:
            start,prev = anchors[arrow.LINK[name]]
            if i==0:
                result.append((name,{k:v.copy() for k,v in prev.items()}))
                continue
        c = _controls(bow,name,t,start)
        m = {k:v.copy() for k,v in source.items()}
        _pose(m,bow,c,name,t)
        if (name,i) in (('strike',39),('critical',47)):
            anchors[name] = c,m
        result.append((name,m))
    return result
