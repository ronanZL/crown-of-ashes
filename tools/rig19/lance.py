"""艾琳娜 · 白蔷薇。Local +Z runs from the rear fist to the spear point (cm)."""
from collections import Counter
from copy import deepcopy
from math import pi, sin
from mathutils import Matrix, Vector

if __package__:
    from .look import Mesh
else:
    from look import Mesh

T = Matrix.Translation
R = lambda a, axis: Matrix.Rotation(a, 4, axis)
V = lambda *xyz: Vector(xyz)
TIP = 158
GOLD, WHITE, BLUE, JADE = 'f4bd54', 'eef4ff', '333e90', '16b6ae'
LINK = dict(follow='strike', second='strike', miss='strike', draw='critical', finish='critical')
HEAVY = {'critical','second','finish','riposte'}
VICTORY = dict(cool=1.36, flash=1.55, boss=1.14, tired=-.45, somber=.70)


def point(kind, pose):
    shaft = pose['Sword']
    return shaft.translation.copy(), shaft @ V(0,0,TIP)


def _dress(source):
    parts = deepcopy(source)
    palette = {'3946af':BLUE, '293787':'202761', '343999':'303675',
               'ad2544':'253580', '126ce1':JADE, '244399':'087975',
               'c9d9f1':'e2e6fa', '56333c':'46304b', 'eeeaf9':'363658',
               '222552':'22285b', 'ffbf91':'ffcd9e'}
    for bone,(verts,faces,colors) in parts.items():
        colors[:] = [palette.get(c,c) for c in colors]
        if bone.startswith('Cape'):
            verts[:] = [(x,y*.68,z) for x,y,z in verts]
    # Replace the scabbard with a blue sash and gilt clasp.
    belt = Mesh(parts,'Waist')
    belt.loft(BLUE,(0,0,4,15,17),(0,0,11,14,16))
    belt.oval(GOLD,13,0,7,3,6,5,4)
    belt.oval(JADE,15,0,7,2,4,3,4)
    # Retain the face and eyes, remove the diadem and fringe.
    verts,faces,colors = parts['Head']
    keep = [(f,c) for f,c in zip(faces,colors) if c not in ('434ead','f4b843','168bf5')]
    used = sorted({i for f,c in keep for i in f})
    index = {i:j for j,i in enumerate(used)}
    parts['Head'] = ([verts[i] for i in used], [tuple(index[i] for i in f) for f,c in keep],
                     ['a35628' if c=='22285b' else c for f,c in keep])
    head = Mesh(parts,'Head',False)
    hair = Mesh(parts,'Locks')
    for s in (-1,1):
        for i in range(5):
            y = s*(2+3*i)
            hair.loft('ffc35a' if i%2 else 'e69736',
                      (14-i*5,y,-1-i*2,.2,.2),(10-i*4,y,8,6,4),
                      (1-i*2,y*.76,16,9,5),(-3,y*.35,21-i,.5,1),n=8)
        hair.loft(GOLD,(6,s*11,-16,.25,.25),(6,s*13,3,3,3),(4,s*11,12,4,4))
        for j in range(3):
            head.loft(WHITE,(-3,s*16,1+j,2,1),(-7,s*17,3+3*j,6,2),
                      (-14-j,s*16,6+5*j,.2,.2),n=6)
        head.oval(JADE,-3,s*18,4,2,1.5,2)
        hair.oval(BLUE,-18,s*6,-6,5,7,5)
    for j in range(8):
        hair.oval('ffc35a' if j%2 else 'd88730',-18-j*3+(-1)**j*2,-6,-9-j*4,
                  6-j*.32,6-j*.32,6)
    hair.oval(BLUE,-41,-6,-40,4,4,4)
    hair.loft(GOLD,(-50,-6,-49,4,3),(-42,-6,-41,2,2))
    spear = Mesh(parts,'Sword')
    spear.rod('392453',(0,0,-52),(0,0,121),2.35)
    spear.rod('8194c1',(0,-2,-52),(0,-2,120),.72)
    for z in (-53,-9,52,102,112,118):
        spear.rod(GOLD,(0,0,z),(0,0,z+3),3.25)
    spear.loft(WHITE,(0,0,116,2,2),(0,0,128,8,4),(0,0,TIP,.08,.08),n=4)
    spear.rod('5774aa',(0,-4,127),(0,-.5,153),.85)
    for s in (-1,1):
        spear.line(GOLD,1.65,(0,0,117),(s*8,0,121),(s*10,0,127))
    spear.oval(JADE,0,-3,120,4,2,6,4)
    return parts


def _ease(a,b,t):
    u = max(0,min(1,(t-a)/(b-a)))
    return u*u*(3-2*u)


# Hip x/z, trunk pitch, lead foot x, rear grip x/z, shaft pitch, hand spacing.
READY = (0,91,.05,21,5,102,.24,39)
RELEASE = {'strike':(13,81,.20,43,26,104,0,39),
           'critical':(23,74,.34,60,40,104,0,36)}


def _attack(m,name,t,ik):
    heavy = name in HEAVY
    start = RELEASE[LINK[name]] if name in LINK else READY
    load = (-15,66,.32,21,-40,104,0,47) if heavy else (-8,80,.14,21,-26,104,0,45)
    hit = (36,68,.55,76,70,104,0,31) if heavy else (22,76,.36,54,51,104,0,34)
    end = RELEASE['critical' if heavy else 'strike']
    pull = _ease(0,.32 if heavy else .30,t)
    drive = _ease(.455 if heavy else .38,.60,t)
    relax = _ease(.61,.77,t)
    back = _ease(.79,1,t)
    x,z,lean,step,g,h,pitch,gap = [
        a+(b-a)*pull+(c-b)*drive+(d-c)*relax+(a0-d)*back
        for a,b,c,d,a0 in zip(start,load,hit,end,READY)]
    waist = T(V(x,0,z)) @ R(-1.02*.78,'Z')
    chest = T(V(x,0,z+9)) @ R(lean,'Y') @ R(-1.02,'Z')
    head = T(chest @ V(1,0,56)) @ R(-lean*.12,'Y') @ R(-.84,'Z') @ Matrix.Scale(1.11,4)
    carry = 1-pull if name in LINK else 0
    m.update(Waist=waist, Chest=chest, Head=head, Hem=waist @ R(.22*(carry+drive*(1-back)),'Y'))
    m['Locks'] = head @ R(.19*drive*(1-relax)-.12*pull*(1-drive),'Y')
    for side,s in [('L',1),('R',-1)]:
        lift = 8*(sin(pi*drive)+sin(pi*back)+sin(pi*pull)*(name in LINK))
        foot = V(step,9,9+lift) if s>0 else V(-21,-9,9)
        ik(m,'Thigh'+side,'Shin'+side,waist@V(0,s*9,0),foot,V(1,s*.32,0),45,43)
        m['Foot'+side] = T(foot) @ R(.45*s,'Z')
    anchor = chest @ V(-10,0,36)
    for j in range(7):
        flare = _ease(.39+j*.017,.60+j*.017,t)*(1-back)
        flare += carry
        angle = .31+.034*j+.68*flare+.12*sin(2*pi*t-j*.57)
        m['Cape'+str(j)] = T(anchor) @ R(angle-pi,'Y') @ R(.13*j,'Z')
        anchor = m['Cape'+str(j)] @ V(0,0,15)
    return T(V(g,-25,h)) @ R(pi/2-pitch,'Y'), gap


def _guard(m,name,t):
    x,z,pitch,gap = 5,102,.24,39
    fall = 0
    if name == 'idle':
        z += 1.4*sin(2*pi*t)
    elif name in VICTORY:
        u = _ease(.13,.84,t)
        pitch += (VICTORY[name]-pitch)*u
        x += (14 if name not in ('tired','somber') else 11)*u
        if name=='tired':
            z += 3*u
        gap -= 5*u
    else:
        u = sin(pi*t)
        x -= 17*u
        pitch += (.97 if name=='block' else .32)*u
        if name=='defeat':
            fall = _ease(.12,.95,t)
            x += 22*fall
            pitch += .45*fall
    return T(V(0,0,28*fall)) @ R(-1.56*fall,'Y') @ T(V(x,-25,z)) @ R(pi/2-pitch,'Y'),gap


def bind(kind, parts, motion):
    from motion import ik
    counts = Counter(name for name,_ in motion)
    seen = Counter()
    previous = {}
    result = []
    for name,pose in motion:
        i = seen[name]
        seen[name] += 1
        t = i/(counts[name]-1)
        m = pose.copy()
        if name in LINK or name in HEAVY or name=='strike':
            shaft,gap = _attack(m,name,t,ik)
        else:
            shaft,gap = _guard(m,name,t)
        m['Sword'] = shaft
        for side,s,offset in [('R',-1,0),('L',1,gap)]:
            shoulder = m['Chest'] @ V(0,s*20,30)
            target = shaft @ V(0,0,offset)
            ik(m,'Arm'+side,'Cuff'+side,shoulder,target,V(-.65,s*.85,-.8),30,27)
        m['LegacyL'] = m['CuffL']
        for key in ('OpenL','SoftL','TightL'):
            m[key] = T(m['CuffL'] @ V(0,0,18)) @ Matrix.Scale(.00001,4)
        if (name,i) in [('strike',39),('critical',47)]:
            previous[name] = m
        if i==0 and name in LINK:
            m = {k:v.copy() for k,v in previous[LINK[name]].items()}
        result.append((name,m))
    return _dress(parts),result
