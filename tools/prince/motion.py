from mathutils import Matrix,Vector
from math import pi,sin,cos,sqrt,atan2
V=lambda *v:Vector(v)
T=Matrix.Translation
R=lambda a,axis:Matrix.Rotation(a,4,axis)
Z=V(0,0,1)
def smooth(a,b,t):
    x=max(0,min(1,(t-a)/(b-a)))
    return x*x*(3-2*x)
def ik(m,b,c,a,target,pole,h,k):
    d=target-a
    l=max(abs(h-k)+.01,min(d.length,h+k-.01))
    u=d.normalized()
    mid=(h*h+l*l-k*k)/(2*l)
    joint=a+u*mid+(pole-u*pole.dot(u)).normalized()*sqrt(max(0,h*h-mid*mid))
    for key,p,q in [(b,a,joint),(c,joint,a+l*u)]:
        m[key]=T(p)@Z.rotation_difference(q-p).to_matrix().to_4x4()

def pose(name,t):
    m={}
    action=name in ('strike','critical','follow','second')
    crit=name in ('critical','second')
    follow=name in ('follow','second')
    finish=name in ('cool','boss','somber','tired','flash')
    flight=turn=reach=lift=kick=wind=stagger=duck=fall=0
    grip=V(26,-21,96)
    angle=.48
    twist=0
    lean=.05
    bob=sin(2*pi*t)*1.4 if name=='idle' else 0
    if action:
        # Frame 60% is contact. Chamber across the chest, release from a planted stance.
        turn=smooth(0,.24,t)*(1-smooth(.81,1,t))
        flight=0 if follow else smooth(.12,.29,t)*(1-smooth(.42,.58,t))
        reach=smooth(.44,.6,t)*(1-smooth(.65,.97,t))
        wind=smooth(0,.23,t)*(1-smooth(.43,.58,t))
        kick=sin(2*pi*(t-.12)/.41)*flight
        lean+=flight*.41+reach*.4
        chamber=V(40,-17,123) if crit else (V(26,-19,146) if follow else V(6,-21,105))
        grip=grip.lerp(chamber,wind).lerp(V(75,-7,115),reach)
        angle+=(1.08 if crit or follow else -.29)*wind-.46*reach
        if follow:
            twist=-1.36*wind+1.02*smooth(.60,.73,t)*(1-smooth(.73,1,t))
            angle-=1.14*smooth(.6,.74,t)*(1-smooth(.74,1,t))
        bob=-6*flight-5*wind-9*reach
    if finish:
        weight={'flash':1.22,'cool':1,'boss':.92,'somber':.08,'tired':.26}[name]
        lift=smooth(.05,.39,t)*(1-smooth(.4,.52,t))
        sweep=smooth(.39,.53,t)
        brake=sin(pi*smooth(.51,.71,t))
        grip+=V(-10,4,23)*lift*weight+V(-35,-21,-10)*sweep
        angle+=.54*lift*weight-(.99+.08*brake*weight)*sweep
        twist=-2.38*sweep
        turn=-.23*sweep+.26*lift
        if name=='boss':twist+=.18*smooth(.58,1,t)
        if name=='somber':
            angle=.48-1.13*smooth(.12,.93,t)
            grip=V(26,-21,96)+V(-2,0,-8)*sweep
            twist=-.15*sweep
        bob=-3*brake*weight-3*sweep
        duck={'boss':-.16,'somber':.4,'tired':.56}.get(name,0)*sweep
        lean+=duck*.43
    if name in ('hurt','block','dodge','defeat'):
        stagger=sin(pi*t)
        if name=='defeat': fall=smooth(.12,.95,t)
        lean-=stagger*({'block':.1,'hurt':.36,'dodge':.54,'defeat':.42}[name])
        bob=-stagger*8
        grip+=V(-12,-1,28)*stagger
        angle+=stagger*1.09
        turn=stagger*.35
    yaw=-1.02+1.0*turn+.25*reach
    hip=V(-6*stagger+7*reach,0,91+bob)
    waist=T(hip)@R(yaw*.78,'Z')
    chest=T(hip+V(0,0,9))@R(lean,'Y')@R(yaw,'Z')
    m['Waist']=waist
    m['Chest']=chest
    m['Head']=T(chest@V(1,0,56))@R(duck-lean*.12+.06*reach,'Y')@R(-.84+.81*turn,'Z')@Matrix.Scale(1.11,4)
    blade=T(grip)@R(twist,'Z')@R(pi/2-angle,'Y')
    # Clamp the weapon to the intersection of both reachable arm spheres.
    grips=[(-1,0)]
    if crit and .18<=t<=.76:grips.append((1,-10))
    for _ in range(4):
        for side,z in grips:
            delta=blade@V(0,0,z)-chest@V(0,side*20,30)
            if delta.length>56.9: blade.translation-=delta.normalized()*(delta.length-56.9)
    grip=blade.translation
    m['Sword']=blade
    for side,s in [('R',-1),('L',1)]:
        foot=V(s*(21+17*reach+kick*40-20*flight),s*9,9+max(0,s*sin(2*pi*(t-.12)/.41+pi/2))*29*flight)
        ik(m,'Thigh'+side,'Shin'+side,waist@V(0,s*9,0),foot,V(1,s*.32,0),45,43)
        m['Foot'+side]=T(foot)@R(.45*s,'Z')@R((foot.z-9)*.026,'Y')
        palm=grip if s<0 else chest@V(20,15,10)
        if s>0 and crit:
            palm=palm.lerp(blade@V(0,0,-10),smooth(0,.19,t)*(1-smooth(.74,.96,t)))
        if s>0 and not crit: palm+=V(-46,0,7)*max(reach,flight)
        ik(m,'Arm'+side,'Cuff'+side,chest@V(0,s*20,30),palm,V(-.6,s*.55,-1),30,27)
    cape=chest@V(-10,0,36)
    for i in range(7):
        p= .31+.034*i+.69*flight+.48*reach+.12*sin(2*pi*t-i*.57)+lift*.28
        p=p*(1-fall)-.20*fall
        m['Cape'+str(i)]=T(cape)@R(-pi+p,'Y')@R(.13*i,'Z')
        cape=m['Cape'+str(i)]@V(0,0,15)
    if fall:
        for key in m:m[key]=T(V(0,0,28*fall))@R(-1.56*fall,'Y')@m[key]
    return m

def frames():
    for name,n in [('idle',32),('strike',51),('critical',61),('follow',41),('second',51),
                   ('hurt',21),('block',21),('dodge',25),('defeat',31),('cool',47),('flash',53),
                   ('boss',55),('somber',37),('tired',37)]:
        for i in range(n):yield name,pose(name,i/(n-1))
