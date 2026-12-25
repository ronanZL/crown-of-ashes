"""Noel, Cecilia and Lumina. World matrices in cm, camera on -Y."""
from copy import deepcopy
from itertools import groupby
from math import pi, sin, cos
from mathutils import Matrix, Vector

if __package__:
    from .look import Mesh
else:
    from look import Mesh

T = Matrix.Translation
R = Matrix.Rotation
GOLD, IVORY, INK = 'edb955', 'fff1cf', '27213b'
# Mantle, lining, tunic, hair base, highlights, crystal
COLORS = {
    'magic': ('18575d','102f40','e1c8a3','603022','ac592e','43e7cc'),
    'staff': ('fff5e9','b3a3bd','328384','ae6229','ffd674','75dfae'),
    'dragon': ('4933a1','221f5a','738be7','22607a','62dbce','fa91ed'),
}


def _dress(kind, parts):
    cloth, dark, tunic, hair, light, gem = COLORS[kind]
    mage, nun = kind == 'magic', kind == 'staff'
    palette = dict(zip(('3946af','293787','343999','222552','c9d9f1','ad2544',
                        '126ce1','374586','eeeaf9','56333c','343e99','434ead',
                        '168bf5','244399','a9b8d9','d6e3fa'),
                       (cloth,dark,cloth,dark,tunic,cloth,gem,cloth,dark,INK,
                        hair,light,gem,gem,'ffc999','ffdcbb')))
    for bone,(verts,_,colors) in parts.items():
        if bone == 'Head':
            palette_head = {**palette,'222552':hair}
            colors[:] = [palette_head.get(c,c) for c in colors]
        else:
            colors[:] = [palette.get(c,c) for c in colors]
        if bone.startswith('Cape'):
            verts[:] = [(x,y*.72,z) for x,y,z in verts]
    waist = Mesh(parts,'Waist')
    waist.loft(INK,(0,0,4,15,17),(0,0,10,14,16))
    waist.oval(GOLD,14,0,7,3,6,5,4)
    hem = Mesh(parts,'Hem')
    length = 26 if mage else 46 if nun else 33
    hem.loft(cloth,(0,0,-length,25,28),(0,0,-10,18,21),(0,0,6,13,16))
    hem.loft(GOLD,(0,0,-length,25.5,28.5),(0,0,3-length,24.5,27.5))
    chest = Mesh(parts,'Chest',False)
    chest.rod(GOLD,(17,0,16),(17,0,34),1.3)
    chest.rod(GOLD,(17,-5,25),(17,5,25),1.2)
    head = Mesh(parts,'Head',False)
    locks = Mesh(parts,'Locks')
    if mage:
        head.loft(cloth,(-3,0,10,18,16),(-9,0,18,21,18),(-7,0,24,13,11))
        head.rod(GOLD,(-25,-7,17),(-28,-9,2),1)
        head.oval(GOLD,-28,-9,1,3,3,6)
        head.line(light,1.6,(10,0,14),(14,0,24),(10,0,27),(8,0,24))
        chest.loft(IVORY,(15,-10,31,2,4),(17,-13,46,2,4),n=4)
    if nun:
        head.loft(cloth,(-10,0,-12,12,20),(-7,0,12,16,21),(0,0,23,15,15),(1,0,26,7,6))
    for s in (-1,1):
        if mage:
            path = [(14,s*6+5*cos(i*pi/6),-1+5*sin(i*pi/6)) for i in range(13)]
            head.line(INK,.65,*path)
            head.rod(INK,(14,s*11,0),(1,s*15,1),.7)
            for i in range(5):
                locks.oval(hair if i%2 else light,5-5*i,13*s,4-i,5,4,7)
        elif nun:
            locks.loft(cloth,(-25,17*s,-40,9,8),(-15,17*s,-12,13,6),
                       (-7,17*s,10,14,5),(0,10*s,23,10,5))
            locks.line(GOLD,1,(-16,17*s,-40),(-2,18*s,-12),(7,18*s,10),(12,0,23))
            for i in range(3):
                locks.loft(light if i%2 else hair,(7-i*4,15*s,-30+i*5,.3,.3),
                           (2-i*4,14*s,-12,5,4),(5-i*4,12*s,11,5,4))
        else:
            head.loft(GOLD,(-3,12*s,8,5,5),(-10,19*s,16,4,4),
                      (-20,21*s,14+4,3,3),(-26,23*s,26,.2,.2))
            head.rod(GOLD,(-12,20*s,16),(-14,21*s,24),1.7)
            head.loft('ffc596',(-1,s*13,-6,4,4),(-13,s*24,3,.2,.2))
            head.oval(GOLD,1,17*s,-10,2,2,5,4)
            for i in range(4):
                locks.loft(light if i%2 else hair,(-42-i*5,s*(18+i),-57+i*10,.2,.2),
                           (-25-i*4,s*17,-28+i*6,9,5),(-8-i*3,s*13,-5,8,5),
                           (-4,s*10,14,6,5))
            locks.loft(light,(7,s*16,-34,.3,.3),(2,s*16,-14,4,4),(5,s*13,11,5,4))


def _weapon(kind, parts):
    w = Mesh(parts,'Sword')
    gem = COLORS[kind][-1]
    if kind == 'magic':
        # Open codex, gilt spine, raised corners and bookmark.
        for s in (-1,1):
            w.loft('762e32',(8*s,2,3,12,6),(8*s,2,24,12,6),n=4)
            w.loft(IVORY,(8*s,4,5,11,5),(8*s,4,25,11,5),n=4)
            for z in (4,23):
                w.rod(GOLD,(0,-2,z),(19*s,2,z),1)
            w.oval(GOLD,9*s,-4,14,5,1,7,4)
            w.oval(gem,9*s,-5,14,3,1,5,4)
        w.rod(GOLD,(0,-2,2),(0,-2,25),2)
        w.rod('e74542',(13,2,5),(15,2,-8),1.4)
    elif kind == 'staff':
        w.rod('70402d',(0,0,-69),(0,0,48),2.2)
        for z in (-69,-9,9,47):
            w.oval(GOLD,0,0,z,3.3,3.3,5)
        for s in (-1,1):
            w.line(GOLD,2,(0,0,46),(13*s,0,61),(0,0,79))
            w.line(IVORY,2,(5*s,0,52),(18*s,0,57),(22*s,0,65))
        w.oval(gem,0,0,62,6,5,12,6)
        w.rod(GOLD,(-8,0,62),(8,0,62),1)
    else:
        w.oval(gem,0,0,13,9,7,13,5)
        for s in (-1,1):
            w.line(GOLD,1.8,(0,0,0),(10*s,0,12),(6*s,0,22))
        skull = Mesh(parts,'Wyrm')
        jaw = Mesh(parts,'Jaw')
        skull.oval('326698',0,0,7,24,17,19)
        skull.loft('51bdbc',(25,0,0,23,12),(22,0,9,26,13),(15,0,17,14,11))
        jaw.oval('347897',23,0,-4,26,12,5)
        jaw.oval('982356',25,0,0,21,10,2)
        for s in (-1,1):
            skull.loft(GOLD,(0,s*12,15,7,6),(-19,s*16,26,5,4),(-34,s*20,37,.2,.2))
            skull.oval('ffec86',13,s*14,12,6,3,4)
            skull.oval(INK,15,s*16,12,1,1.5,4)
            skull.rod('83ead9',(20,s*14,15),(-12,s*19,24),3)
            for x in (23,32,41):
                skull.loft(IVORY,(x,s*8,-7,.2,.2),(x,s*8,2,3,3),n=5)


def point(kind, pose):
    grip = pose['Sword']
    if kind == 'dragon':
        return grip @ Vector((0,0,13)), pose['Wyrm'] @ Vector((49,0,-9))
    return grip.translation, grip @ Vector((0,0,25 if kind == 'magic' else 62))


LINK = {'follow': 'strike', 'second': 'strike', 'miss': 'strike',
        'draw': 'critical', 'finish': 'critical'}
# Wrist offsets from the shoulder centre, staff/book inclination, spine lean and yaw.
CAST = {
    'magic': [
        (28,-29,-22, 32,6,-10, -.18,.05,-1.02),
        (3,-36,-11, 42,5,14, -.55,-.16,-1.31),
        (48,-24,-9, 62,10,6, .31,.31,-.43)],
    'staff': [
        (29,-27,-24, 24,4,-8, .10,.05,-1.02),
        (39,-33,19, 28,-4,4, -.26,-.12,-.91),
        (42,-31,-30, 55,6,-14, 1.02,.21,-.34)],
    'dragon': [
        (21,-30,-10, 36,7,-25, .24,.05,-1.02),
        (31,-32,7, 19,36,-35, -.35,-.32,-1.46),
        (46,-17,-12, 0,52,-12, 1.22,.47,-.52)],
}
SALUTE = {'cool': (6,8,.22), 'boss': (4,19,-.17), 'flash': (10,27,.36),
          'somber': (-6,-5,-.14), 'tired': (0,-17,.31)}


def _pose(kind, name, t, src, previous):
    from motion import ik, smooth
    m = src.copy()
    rest, load, hit = map(Vector, CAST[kind])
    attack = name in LINK or name in ('strike','critical','riposte')
    wind = fire = power = 0
    if attack:
        strong = name in ('critical','second','finish','riposte')
        power = 1.32 if strong else 1
        release = smooth(.46 if strong else .37,.60,t)
        wind = smooth(0,.32,t)*(1-release)
        fire = release*(1-smooth(.72,1,t))
        # Extra lift on the return stroke, low parry before a counter.
        arc = dict(follow=13,draw=-13,miss=21,second=-8,finish=9,riposte=-17).get(name,0)
        params = rest+(load-rest)*wind*power+(hit-rest)*fire
        params[2] += (min(arc,2) if kind=="magic" else arc)*wind + (arc*.55+9*(power-1))*fire
        params[6] += (.28*wind-.16*fire)*arc/16
        params[7] += (power-1)*fire*.35
        if strong:
            params[2] += (12 if kind != "staff" else -12)*fire
            params[5] += 29*fire
            params[6] += (.33 if kind == "magic" else -.23)*fire
        if previous:
            mix = smooth(0,.30,t)
            params = previous[1].lerp(params,mix)
            fire += previous[2]*(1-mix)
        hip = Vector((fire*13-wind*6,0,91-fire*12-wind*6))
        m['Waist'] = T(hip) @ R(.78*params[8],4,'Z')
        m['Hem'] = m['Waist'] @ R(.22*fire,4,'Y')
        m['Chest'] = T(hip+Vector((0,0,9))) @ R(params[7],4,'Y') @ R(params[8],4,'Z')
        m['Head'] = T(m['Chest']@Vector((1,0,56))) @ R(.11*wind-.1*fire,4,'Y') @ R(-.84+.36*fire,4,'Z') @ Matrix.Scale(1.11,4)
        m['Locks'] = m['Head'] @ R(.28*fire+.06*sin(2*pi*t),4,'Y')
        cape = m['Chest'] @ Vector((-10,0,36))
        for i in range(7):
            bone = 'Cape'+str(i)
            pitch = .31+.034*i+.12*sin(2*pi*t-i*.57)+fire*.66+wind*.14
            m[bone] = T(cape) @ R(-pi+pitch,4,'Y') @ R(.13*i,4,'Z')
            cape = m[bone] @ Vector((0,0,15))
        for s,side in [(-1,'R'),(1,'L')]:
            foot = Vector((s*(21+fire*10),s*9,9))
            m['Foot'+side] = T(foot) @ R(.45*s,4,'Z')
            ik(m,'Thigh'+side,'Shin'+side,m['Waist']@Vector((0,s*9,0)),foot,Vector((1,s*.32,0)),45,43)
    else:
        params = rest.copy()
        if name in SALUTE:
            x,z,angle = SALUTE[name]
            settle = smooth(.38,.84,t)
            flourish = sin(pi*smooth(.04,.66,t))
            params[0] += x*settle
            params[2] += z*settle+flourish*(18 if kind=='staff' else 10)
            params[6] += angle*settle-.36*flourish
        elif name != 'idle':
            recoil = sin(pi*t)
            params[0] += (12 if name=="block" else -8)*recoil
            params[2] += (26 if name=='block' else 13)*recoil
            params[6] -= .44*recoil
        else:
            params[2] += 1.6*sin(2*pi*t)
    centre = m['Chest'] @ Vector((0,0,30))
    fall = -1.56*smooth(.12,.95,t) if name=='defeat' else 0
    tilt = R(fall,4,'Y')
    for s,side,start in [(-1,'R',0),(1,'L',3)]:
        if side=='L' and name in SALUTE:
            # Transition into the authored victory gesture from the casting guard.
            mix_arm = smooth(0,.12,t)
            if mix_arm == 1:
                continue
            palm = m["CuffL"] @ Vector((0,0,27))
            params[3:6] = Vector(params[3:6]).lerp(palm-centre,mix_arm)
        target = centre + tilt @ Vector(params[start:start+3])
        ik(m,'Arm'+side,'Cuff'+side,m['Chest']@Vector((0,20*s,30)),target,
           tilt @ Vector((-.6,s*.84,-1)),30,27)
        cuff = m['Cuff'+side]
        if side=='R':
            grip = cuff @ Vector((0,0,27))
            m['Sword'] = T(grip) @ R(params[6]+fall,4,'Y')
        else:
            m['LegacyL'] = cuff
            for key in ('SoftL','TightL','OpenL'):
                m[key] = cuff @ Matrix.Scale(.00001,4)
            if attack:
                spread = smooth(.02,.30,wind+fire)
                m['OpenL'] = cuff @ T((0,0,23)) @ Matrix.Scale(max(.00001,spread),4)
                m['LegacyL'] = cuff @ T((0,0,27*spread)) @ Matrix.Scale(max(.00001,1-spread),4)
    if kind=='dragon':
        stone = m['Sword'] @ Vector((0,0,13))
        if previous:
            power += (previous[3]-power)*(1-mix)
        size = max(.00001,.27*wind+fire*(1+.34*(power-1)))
        m['Wyrm'] = T(stone+Vector((32,0,16))*size) @ R(-.35*wind,4,'Y') @ Matrix.Scale(size,4)
        m['Jaw'] = m['Wyrm'] @ R(.48*fire,4,'Y')
    if previous and t<.3:
        if t==0:
            m = {k:v.copy() for k,v in previous[0].items()}
        else:
            for k in ('Locks', *(f'Cape{i}' for i in range(7))):
                if k in m:
                    m[k] = previous[0][k].lerp(m[k],mix)
    return m, params, fire, power


def bind(kind, parts, motion):
    result = deepcopy(parts)
    _dress(kind,result)
    _weapon(kind,result)
    anchors = {}
    bank = []
    for name, rows in groupby(motion,key=lambda row:row[0]):
        clip = list(rows)
        previous = anchors.get(LINK.get(name))
        for i,(_,src) in enumerate(clip):
            state = _pose(kind,name,i/(len(clip)-1),src,previous)
            if i == {'strike':39,'critical':47}.get(name):
                anchors[name] = state
            bank.append((name,state[0]))
    return result,bank
