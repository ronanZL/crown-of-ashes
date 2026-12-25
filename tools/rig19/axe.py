"""Bruno, actor 04. World centimetres, local axe +Z along haft, +X into cut."""
from collections import Counter
from copy import deepcopy
from math import cos, pi, sin, sqrt
from mathutils import Matrix, Vector

if __package__:
    from .look import Mesh
else:
    from look import Mesh

T = Matrix.Translation
Z = Vector((0, 0, 1))
TIP = Vector((25, 0, 112))
LINKS = {'follow':'strike', 'second':'strike', 'miss':'strike',
         'draw':'critical', 'finish':'critical'}
VICTORY = {'cool':1.15, 'flash':1.58, 'boss':.88, 'somber':.34, 'tired':.12}


def _costume(parts):
    parts = deepcopy(parts)
    copper, blue, leather = 'c67b3c', '355695', '69382b'
    palette = {'f4b843':copper, '3946af':blue, '293787':'213962', '343999':'2b497d',
               '222552':'253451', 'eeeaf9':'403747', 'b4aec8':'605465',
               'c9d9f1':'8795a8'}
    for bone,(verts,_,colors) in parts.items():
        colors[:] = [palette.get(c,c) for c in colors]
        if bone.startswith(('Arm','Thigh')):
            verts[:] = [(x*1.13,y*1.12,z) for x,y,z in verts]
    # Replace the circlet, scabbard and breastplate with cropped hair and smith's apron.
    head = Mesh(parts,'Head')
    head.loft('de9460',(5,0,-14,7,6),(2,0,-9,12,11),(0,0,1,14,13),(0,0,11,12,11))
    head.oval('e9a06a',13,0,-4,3,2,2)
    head.oval('873521',-3,0,6,17,15,14)
    hair = Mesh(parts,'Locks')
    belt = Mesh(parts,'Waist')
    belt.loft(leather,(0,0,4,16,19),(0,0,11,16,19))
    belt.oval(copper,16,0,7,2,6,5,6)
    body = Mesh(parts,'Chest')
    body.loft(blue,(0,0,0,13,16),(0,0,30,16,24),(0,0,39,10,16))
    body.loft(leather,(6,0,1,9,16),(6,0,28,12,21))
    body.rod('de9460',(0,0,35),(0,0,47),7)
    body.oval('243960',0,0,38,14,19,6)
    head.rod('532521',(12,-4,-8),(12,4,-8),.65)
    for s in (-1,1):
        body.rod('945338',(16,s*9,24),(4,s*15,38),3)
        body.oval(copper,18,s*9,26,1.5,2,2)
        head.oval('de9460',-2,13*s,-3,3,3,4)
        head.oval('321c20',12,6*s,-1,2.6,3.6,2.6)
        head.oval('fff4dd',12.6,6*s,-1.5,2.3,3.3,1.9)
        head.oval('77422a',14,6*s,-1.5,1.5,2,2)
        head.oval('fff4dd',15,6*s,-.8,.7,.7,.7)
        head.rod('532521',(14,3*s,1),(10,10*s,3),1.35)
        for i in range(5):
            x = 11-6*i
            hair.loft('b94f29' if i%2 else 'd86832',
                      (x,10*s,3-i,.4,.4),(x-1,10*s,11,7,6),
                      (x-8,12*s,22-i*2,.2,.2),n=7)
    for x in (-11,-3,5,12):
        hair.loft('c75628',(x,0,6,5,8),(x,0,15,7,9),(x-5,0,26,.3,.3),n=7)
    axe = Mesh(parts,'Sword')
    axe.rod('744332',(0,0,-14),(0,0,107),2.65)
    axe.rod('392336',(0,0,-9),(0,0,34),2.85)
    for z in (-14,33,78,104):
        axe.rod(copper,(0,0,z),(0,0,z+4),3.8)
    axe.rod('404559',(0,0,83),(0,0,104),6)
    # Flare a single cheek toward a thin curved silver cutting edge.
    for color,sections in [
        ('58657d',[(0,94,10,5),(12,93,12,4),(21,92,20,2)]),
        ('e1f2ff',[(21,92,20,2),(25,91,21,.45)])]:
        start = len(axe.vertices)
        axe.loft(color,*[(z,0,x,h,w) for x,z,h,w in sections],n=8)
        axe.vertices[start:] = [(x,-y,z) for z,y,x in axe.vertices[start:]]
    axe.rod(copper,(5,-4,94),(5,4,94),4)
    return parts


def _ease(a,b,t):
    u = min(1,max(0,(t-a)/(b-a)))
    return u*u*(3-2*u)


def _ik(m,upper,lower,a,b,pole,h,k):
    d = b-a
    u = d.normalized()
    mid = (d.length_squared+h*h-k*k)/(2*d.length)
    joint = a+mid*u+(pole-u*pole.dot(u)).normalized()*sqrt(max(0,h*h-mid*mid))
    for bone,p,q in ((upper,a,joint),(lower,joint,b)):
        m[bone] = T(p) @ Z.rotation_difference(q-p).to_matrix().to_4x4()


def _rot(angle,axis='Y'):
    return Matrix.Rotation(angle,4,axis)


# Hip advance, height, lean, yaw, rear hand relative to shoulder centre, pitch, spread.
READY = Vector((0,91,.05,-1.02,21,-14,-30,.64,0))
LOW = Vector((12,68,.55,-.36,30,-11,-22,-.35,1))
DEEP = Vector((14,59,.68,-.36,30,-11,-20,-.37,1))


def _attack(m,name,t):
    heavy = name in ('critical','second','finish','riposte')
    source = LINKS.get(name)
    start = (DEEP if source=='critical' else LOW) if source else READY
    load = _ease(0,.19,t)
    lift_start = {'riposte':.09, 'follow':.10, 'miss':.18, 'finish':.13}.get(name,.15)
    raise_up = _ease(lift_start,.39,t)
    release = _ease(.44 if heavy else .42,.65,t)
    recover = _ease(.79,1,t)
    wind = Vector((-5,72,-.15,-.22,26,-2,46,2.31,1)) if heavy else Vector(
                  (-6,81,-.08,-.4,26,-14,33,1.98,1))
    crouch = Vector((-6,64 if heavy else 79,.32,-.7,23,-15,-15,1.08,.65))
    hit = Vector((14,68,.43,-.36,32,-11,-7,.17,1))
    low = DEEP if heavy else LOW
    # Continue through contact at 60%, then compress the knees.
    contact = _ease(.44 if heavy else .42,.65,.60)
    if name=='miss':
        low = DEEP
    body = start.lerp(crouch,load).lerp(wind,raise_up)
    body = body.lerp(hit,min(1,release/contact))
    follow = max(0,(release-contact)/(1-contact))
    body = body.lerp(low,.55*follow+.45*_ease(.60,.71,t)).lerp(READY,recover)
    dx,z,lean,yaw,x,y,h,pitch,spread = body
    x += 13*sin(pi*raise_up) + 10*sin(pi*min(1,release/contact))
    # Retract before lifting back to guard.
    x -= 10*sin(pi*recover)
    if source:
        x -= 8*sin(pi*load)
    air = max(0,1-((t-.39)/.20)**2) if heavy else 0
    air *= {'riposte':.42, 'second':.72, 'finish':.9}.get(name,1)
    hip = Vector((dx,0,z+air*77))
    m['Waist'] = T(hip) @ _rot(-.7956+.42*spread,'Z')
    chest = T(hip+9*Z) @ _rot(lean) @ _rot(yaw,'Z')
    m['Chest'] = chest
    m['Head'] = T(chest@Vector((1,0,56))) @ _rot(-.12*lean) @ _rot(-.84+.48*spread,'Z') @ Matrix.Scale(1.11,4)
    m['Locks'] = m['Head'] @ _rot(.18*air)
    m['Hem'] = m['Waist'] @ _rot(.28*air+.16*spread)
    for s,side in ((-1,'R'),(1,'L')):
        # Widen in flight, or step one boot at a time for grounded chops.
        step = _ease(.19,.56,t) if heavy else _ease(.02,.18,t) if s<0 else _ease(.18,.37,t)
        plant = 1 if source else step
        reset = _ease(.79,.90,t) if s>0 else _ease(.90,1,t)
        stance = plant*(1-reset)
        lift = 7*sin(pi*reset) if heavy else 7*sin(pi*stance)
        foot = Vector((s*(21+16*stance)+air*(12*s-8),s*9,9+lift+air*(84+7*s)))
        m['Foot'+side] = T(foot) @ _rot(.45*s,'Z') @ _rot(air*(.48-.28*s))
        _ik(m,'Thigh'+side,'Shin'+side,m['Waist']@Vector((0,s*9,0)),foot,
            Vector((1,s*.32,0)),45,43)
    anchor = chest @ Vector((-10,0,36))
    for i in range(7):
        angle = .31+.034*i+.12*sin(2*pi*t-i*.57)+air*.76+.62*spread
        cape = T(anchor) @ _rot(-pi+angle) @ _rot(.13*i,'Z')
        m[f'Cape{i}'] = cape
        anchor = cape @ (15*Z)
    return Vector((x,y,h)),pitch


def _pose(name,t,src):
    m = {b:v.copy() for b,v in src.items()}
    tilt = Matrix.Identity(4)
    if name in LINKS or name in ('critical','strike','riposte'):
        offset,pitch = _attack(m,name,t)
    else:
        u = sin(pi*t)
        if name in VICTORY:
            u = VICTORY[name]*(.72*_ease(.05,.55,t)+.45*sin(pi*t))
        elif name=='idle':
            u = .035*sin(2*pi*t)
        elif name=='defeat':
            tilt = _rot(-1.56*_ease(.12,.95,t))
            u = -.35*_ease(0,.7,t)
        elif name=='block':
            u *= 1.35
        offset = Vector((21+4*u,-14,-30+24*u))
        pitch = .64+.62*u
    chest = m['Chest']
    grip = chest @ (30*Z) + tilt.to_3x3() @ offset
    rot = tilt @ _rot(pi/2-pitch)
    axis = rot.to_3x3() @ Z
    # Translate the whole haft inside both reach spheres, preserving hand spacing.
    shoulders = [chest @ Vector((0,s*20,30)) for s in (-1,1)]
    for _ in range(3):
        for i,a in enumerate(shoulders):
            delta = grip+axis*(20*i)-a
            if delta.length>56.9:
                grip -= delta.normalized()*(delta.length-56.9)
    m['Sword'] = T(grip) @ rot
    for i,side in enumerate(('R','L')):
        pole = tilt.to_3x3() @ Vector((-.55,1 if i else -1,-.75))
        _ik(m,'Arm'+side,'Cuff'+side,shoulders[i],grip+axis*(20*i),pole,30,27)
    m['LegacyL'] = m['CuffL'].copy()
    for b in ('OpenL','SoftL','TightL'):
        m[b] = T(grip+20*axis) @ Matrix.Scale(.00001,4)
    return m


def bind(kind,parts,motion):
    counts = Counter(name for name,_ in motion)
    index = Counter()
    result, anchors = [], {}
    for name,src in motion:
        i = index[name]
        index[name] += 1
        if name in LINKS and not i:
            pose = {k:v.copy() for k,v in anchors[LINKS[name]].items()}
        else:
            pose = _pose(name,i/(counts[name]-1),src)
        if (name,i) in (('strike',39),('critical',47)):
            anchors[name] = pose
        result.append((name,pose))
    return _costume(parts),result


def point(kind,pose):
    return pose['Sword'].translation,pose['Sword'] @ TIP
