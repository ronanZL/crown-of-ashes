import sword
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
    action=name in sword.ATTACKS
    finish=name in ('cool','boss','somber','tired','flash')
    flight=turn=reach=lift=kick=wind=stagger=duck=fall=0
    grip=V(26,-21,96)
    angle=.48
    twist=0
    lean=.05
    bob=sin(2*pi*t)*1.4 if name=='idle' else 0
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
    palm=chest@V(20,15,10)
    if action:
        waist,chest,head,blade,palm,feet,flight,reach=sword.key(name,t)
        m.update(Waist=waist,Chest=chest,Head=head)
    # Only the sword hand controls the blade.
    shoulder=chest@V(0,-20,30)
    delta=blade.translation-shoulder
    if delta.length>56.9:
        blade.translation=shoulder+delta.normalized()*56.9
    grip=blade.translation
    m['Sword']=blade
    m['Locks']=m['Head']@T(V(-5,0,6))@R(.29*flight+.18*reach+.06*sin(t*pi*2),'Y')@T(V(5,0,-6))
    m['Hem']=waist@R(.18*flight+.22*reach,'Y')
    for side,s in [('R',-1),('L',1)]:
        foot=feet[side] if action else V(s*21,s*9,9)
        ik(m,'Thigh'+side,'Shin'+side,waist@V(0,s*9,0),foot,V(1,s*.32,0),45,43)
        m['Foot'+side]=T(foot)@R(.45*s,'Z')@R((foot.z-9)*.026,'Y')
        elbow=V(-.6,s*.7,-1).lerp(V(-1.1,-.48,.12) if name in ('critical','second','riposte') else V(-.25,-1,-.37),smooth(0,.21,t)*(1-smooth(.75,1,t))) if action and s<0 else V(-.6,s*.55,-1)
        ik(m,'Arm'+side,'Cuff'+side,chest@V(0,s*20,30),grip if s<0 else palm,elbow,30,27)
    sword.cut_arm(m,name,t)
    cape=chest@V(-10,0,36)
    for i in range(7):
        delay=i*.023
        flare=(smooth(.40+delay,.62+delay,t)*(1-smooth(.71+delay,.95+delay,t))) if action else 0
        p=.31+.034*i+.58*flight+.34*reach+.50*flare+.12*sin(2*pi*t-i*.57)+lift*.28
        p=p*(1-fall)-.20*fall
        m['Cape'+str(i)]=T(cape)@R(-pi+p,'Y')@R(.13*i,'Z')
        cape=m['Cape'+str(i)]@V(0,0,15)
    if fall:
        for key in m:m[key]=T(V(0,0,28*fall))@R(-1.56*fall,'Y')@m[key]
    return m

def frames():
    for name,n in [('idle',32),('strike',51),('critical',61),('follow',41),('second',51),('draw',41),('finish',51),('miss',41),('riposte',61),
                   ('hurt',21),('block',21),('dodge',25),('defeat',31),('cool',47),('flash',53),
                   ('boss',55),('somber',37),('tired',37)]:
        # Carry the cape and elbow through the cut, even when a cut-in holds frame zero.
        source = {'follow':'strike','second':'strike','miss':'strike',
                  'draw':'critical','finish':'critical'}.get(name)
        if source:
            previous = pose(source,47/60 if source=='critical' else .78)
        for i in range(n):
            t = i/(n-1)
            m = pose(name,t)
            if source and t<.28:
                mix = smooth(0,.28,t)
                anchor = m['Cape0'].translation
                for j in range(7):
                    key = 'Cape'+str(j)
                    m[key] = previous[key].lerp(m[key],mix)
                    m[key].translation = anchor
                    anchor = m[key]@V(0,0,15)
                if i==0: m=previous
            yield name,m
