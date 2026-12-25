"""Lia and Leo. Rigid attachments in centimetres, looking along +X."""
from collections import Counter
from copy import deepcopy
from math import pi, sin
from mathutils import Matrix, Vector

if __package__:
    from .look import Mesh
else:
    from look import Mesh

T = Matrix.Translation
R = lambda angle, axis='Y': Matrix.Rotation(angle, 4, axis)
V = lambda *xyz: Vector(xyz)
Z = V(0,0,1)
LINK = dict(follow='strike', second='strike', miss='strike', draw='critical', finish='critical')
ATTACK = {'strike','critical','riposte',*LINK}
WIN = dict(cool=.55, flash=1., boss=.78, tired=-.48, somber=-.23)
GOLD, DARK = 'ffda83', '39202b'


def ease(a,b,t):
    u = min(1,max(0,(t-a)/(b-a)))
    return u*u*(3-2*u)


def costume(parts, bow):
    hair, cloth, shade, trim, skin, eye = (
        ('e85e28','1a755d','10443f','f5bd61','efb180','1e8b69') if bow else
        ('4e2c34','b44239','6e2030',GOLD,'ae684c','9d4a34'))
    # Strip the prince's diadem, including its isolated vertices.
    vertices,faces,colors = parts['Head']
    keep = [(f,c) for f,c in zip(faces,colors) if c not in ('f4b843','168bf5')]
    ids = sorted({i for f,_ in keep for i in f})
    index = {v:i for i,v in enumerate(ids)}
    parts['Head'] = ([vertices[i] for i in ids],
                     [tuple(index[i] for i in f) for f,_ in keep],[c for _,c in keep])
    palette = {'3946af':cloth,'293787':shade,'343999':cloth,'222552':shade,
               'ad2544':cloth,'f4b843':trim,'eeeaf9':'413542','ffbf91':skin,
               '244399':eye,'434ead':hair,'126ce1':eye,'374586':trim}
    for bone,(verts,_,colors) in parts.items():
        palette['c9d9f1'] = cloth
        if bone.startswith('Arm'):
            palette['c9d9f1'] = '975739' if bow else skin
        elif bone.startswith('Cuff'):
            palette['c9d9f1'] = '54382f' if bow else 'ffebcb'
        palette['222552'] = ('ac381f' if bow else DARK) if bone=='Head' else shade
        colors[:] = [palette.get(c,c) for c in colors]
        if bone.startswith('Cape'):
            verts[:] = [(x,y*(.7 if bow else .37),z) for x,y,z in verts]
        if bone.startswith('Arm'):
            girth = .87 if bow else 1.12
            verts[:] = [(x*girth,y*girth,z) for x,y,z in verts]
    # Rebuild the belt without a sword sheath.
    belt = Mesh(parts,'Waist')
    belt.loft(DARK,(0,0,4,15,18),(0,0,11,15,18))
    belt.oval(trim,15,0,8,3,7,5,6)
    belt.oval(cloth,18,0,8,1,4,3,4)
    head = Mesh(parts,'Head',False)
    locks = Mesh(parts,'Locks')
    if bow:
        locks.oval(trim,-17,0,14,5,7,6)
        for i in range(3):
            locks.loft([hair,'bd4120','ff8937'][i],(-43+i*4,0,-21+i*6,.2,.2),
                       (-33+i*3,0,2,7,6),(-27,0,16,10,8),(-23,0,22,3,3))
        for s in (-1,1):
            locks.loft(hair,(3,14*s,-16,.2,.2),(1,14*s,5,5,3),(-3,8*s,16,5,6))
        head.line(trim,1.2,(-4,-14,7),(-16,-17,20),(-21,-17,24))
    else:
        head.loft(cloth,(0,0,4,17,16),(0,0,10,17,16))
        for i in range(-3,4):
            locks.loft(hair if i%2 else '65333b',(-6,i*4,5,11,5),
                       (-6,i*4,16-abs(i),10,4),(-9,i*4,23-abs(i)*2,3,2),n=7)
        for s in (-1,1):
            locks.rod(cloth,(-15,0,7),(-34,s*7,2+s*5),2.4)
        for key in ('Sword','KnucklesL'):
            glove = Mesh(parts,key)
            glove.loft(shade,(0,0,16,7,7),(0,0,24,8,8),(0,0,33,9,9),(0,0,37,6,6))
            glove.oval(cloth,0,0,30,10,10,9)
            for z in (17,22):
                glove.loft(trim,(0,0,z,8,8),(0,0,z+2,8,8))
            for i in range(-1,2):
                glove.oval(trim,i*5,0,36,2.6,6,4,6)
        return
    grip = Mesh(parts,'Sword')
    grip.rod(DARK,(0,0,-12),(0,0,12),2.6)
    for sign,tag in ((1,'Top'),(-1,'Bottom')):
        grip.rod(trim,(0,0,sign*6),(0,0,sign*12),3.6)
        limb = Mesh(parts,tag)
        limb.line('784229',2.4,(0,0,0),(4,0,sign*16),(-1,0,sign*32),(-15,0,sign*51))
        limb.line(trim,1.25,(0,-2,0),(4,-2,sign*16),(-1,-2,sign*32),(-15,-2,sign*51))
        limb.line(trim,1.7,(-15,0,sign*51),(-12,0,sign*57))
        limb.oval(eye,3,0,sign*15,4,3,6)
        Mesh(parts,'String'+tag).rod('fff0be',(0,0,0),(0,0,1),.65)
    arrow = Mesh(parts,'Arrow')
    arrow.rod('ffdf9a',(0,0,0),(72,0,0),1.15)
    arrow.oval('e94e30',7,0,0,7,1.8,3)
    arrow.oval('dbffff',74,0,0,7,2,4,6)


def body(m,bow,load,hit,heavy,right):
    from motion import ik
    if bow:
        shift, drop, yaw, lean = -4*load, 5*load, -.37*load, -.1*load
    else:
        shift = -(14 if heavy else 7)*load + (24 if heavy else 15)*hit
        drop = (22 if heavy else 11)*load + 12*hit
        yaw = (-.43*load+1.94*hit) if right else (.95*load-.34*hit)
        lean = .21*load+.34*hit
    hip = V(shift,0,91-drop)
    waist = T(hip)@R(-.7956+.44*yaw,'Z')
    chest = T(hip+Z*9)@R(.05+lean)@R(-1.02+yaw,'Z')
    head = T(chest@V(1,0,56))@R(-.006-.12*lean)@R(-.84+.58*(load+hit),'Z')@Matrix.Scale(1.11,4)
    m.update(Chest=chest, Waist=waist, Hem=waist@R(.22*hit),
             Head=head, Locks=head@R(.23*hit-.13*load))
    for side,s in [('R',-1),('L',1)]:
        foot = V(21*s,9*s,9)
        if not bow and s==1:
            foot += V(25*hit,0,9*sin(pi*hit))
        m['Foot'+side] = T(foot)@R(.45*s,'Z')
        ik(m,'Thigh'+side,'Shin'+side,waist@V(0,s*9,0),foot,V(1,s*.32,0),45,43)


def arm(m,side,target,pole):
    from motion import ik
    ik(m,'Arm'+side,'Cuff'+side,m['Chest']@V(0,20 if side=='L' else -20,30),
       target,pole,30,27)
    return m['Cuff'+side]@(27*Z)


def archery(m,base,up,extend,pull,snap,release,show,win):
    # The arrow passes just outside the grip. Both halves of the string
    # terminate at the same nock even as the recurve limbs spring forward.
    angle = .53*(1-up)-.32*win-.08*snap
    grip = arm(m,'L',base@V(38+33*extend,-10,5+30*up+15*win),V(-.4,.9,-1))
    bow = T(grip)@base.to_3x3().to_4x4()@R(angle)
    m['Sword'] = bow
    nock = bow@V(-15-49*pull+6*snap,-4,5)
    hand = nock.lerp(base@V(-13,-21,42),release)
    arm(m,'R',hand,V(-1,-1,-1+1.6*pull))
    for s,tag in ((1,'Top'),(-1,'Bottom')):
        limb = bow@T(Z*10*s)@R(s*(-.28*pull+.065*snap))
        m[tag] = limb
        delta = limb@V(-15,0,s*51)-nock
        m['String'+tag] = T(nock)@Z.rotation_difference(delta).to_matrix().to_4x4()@Matrix.Diagonal((1,1,delta.length,1))
    m['Arrow'] = T(nock)@bow.to_3x3().to_4x4()@Matrix.Scale(show,4)


def boxing(m,base,right,load,hit,heavy,win,guard_up):
    for side,s in [('R',-1),('L',1)]:
        active = (side=='R')==right
        guard = V(39 if s>0 else 21,19*s,40 if s>0 else 38)
        chamber = V(-9 if heavy else 4,29*s,6 if heavy else 25)
        if active:
            guard = guard.lerp(chamber,load).lerp(V(82,12*s,34+7*heavy),hit)
        else:
            guard += V(4,0,5)*load+V(-14,0,-15)*hit
        guard += V(6,0,32 if side=='R' else -24)*win
        guard += V(-9,-7*s,12)*guard_up
        arm(m,side,base@guard,V(-.6,.85*s,-1))
    m['Sword'] = m['CuffR'].copy()
    m['KnucklesL'] = m['CuffL'].copy()


def bind(kind,parts,motion):
    if kind not in ('bow','fist'):
        raise ValueError(kind)
    bow = kind=='bow'
    parts = deepcopy(parts)
    costume(parts,bow)
    counts = Counter(name for name,_ in motion)
    indices = Counter()
    anchors = {}
    out = []
    for name,source in motion:
        i = indices[name]
        indices[name] += 1
        t = i/(counts[name]-1)
        m = {k:v.copy() for k,v in source.items()}
        heavy = name in ('critical','second','finish','riposte')
        right = name in ('critical','riposte','follow','second','miss')
        win = WIN.get(name,0)*ease(.15,.66,t)
        load = hit = up = extend = pull = snap = release = 0
        show = .00001
        if name in ATTACK:
            start = 0
            if bow and name in LINK:
                anchor_t = 47/60 if LINK[name]=='critical' else 39/50
                start = (1-ease(.66,1,anchor_t))*(1-ease(0,.18,t))
            ready = ease(0,.32 if heavy else .4,t)
            drive = ease(.48 if heavy else .41,.60,t)
            recover = 1-ease(.66,1,t)
            load = ready*(1-drive)
            hit = drive*recover
            if bow:
                up = (start+(1-start)*ready)*recover
                tension = ease(.16,.42 if heavy else .52,t)
                extend = (start+(1-start)*tension)*recover
                pull = tension*(1-ease(.54,.60,t))
                snap = sin(pi*ease(.60,.68,t))-.42*sin(pi*ease(.68,.77,t))
                release = start+ease(.54,.59,t)*recover
                show = max(.00001,ease(.07,.20,t)) if t<=.60 else .00001
                load,hit = up,0
            body(m,bow,load,hit,heavy,right)
        elif name in ('hurt','block','dodge'):
            up = sin(pi*t)*(.92 if name=='block' else .35)
            extend = .35*up
        base = T(m['Chest'].translation)
        if name=='defeat':
            base = base@R(-1.56*ease(.12,.95,t))
        if bow:
            archery(m,base,up,extend,pull,snap,release,show,win)
        else:
            boxing(m,base,right,load,hit,heavy,win,up)
        m['LegacyL'] = m['CuffL'].copy()
        for key in ('OpenL','SoftL','TightL'):
            m[key] = m['CuffL']@Matrix.Scale(.00001,4)
        anchor = m['Chest']@V(-10,0,36)
        for j in range(7):
            cape = m['Cape'+str(j)]
            cape.translation = anchor
            anchor = cape@(Z*(12 if bow else 8))
            cape @= Matrix.Diagonal((1,1,.8 if bow else 8/15,1))
        if name in LINK and (i==0 or (not bow and t<.22)):
            prev = anchors[LINK[name]]
            mix = ease(0,.22,t)
            m = {k:prev[k].lerp(v,mix) if i else prev[k].copy() for k,v in m.items()}
        if (name,i) in (('strike',39),('critical',47)):
            anchors[name] = m
        out.append((name,m))
    return parts,out


def point(kind,pose):
    if kind=='bow':
        # Keep the launch point stable after hiding the projectile.
        return pose['Sword'].translation, pose['Sword']@V(66,-4,5)
    if kind=='fist':
        glove = max((pose['Sword'],pose['KnucklesL']),key=lambda g:(g@(40*Z)).x)
        return glove@(17*Z),glove@(40*Z)
    raise ValueError(kind)
