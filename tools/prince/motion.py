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

# Arm pitch comes from the silhouette, with a slight forearm turn toward
# the viewer. Keep the elbow outside the ribs throughout the sword flick.
def free_arm(m, name, t, finish):
    cuff = m['CuffL']
    style = 'LegacyL'
    if finish:
        amp = dict(cool=1,flash=1.22,boss=.86,tired=.38,somber=.15)[name]
        open_arm = smooth(0,.27,t)
        swing = smooth(.28,.56,t)*(1-smooth(.56,.91,t))
        trail = smooth(.35,.63,t)*(1-smooth(.63,.97,t))
        rest = smooth(.55,.98,t)
        tired = name=='tired'
        upper = V(.48+.24*swing*amp, .14+.11*swing, -.88+.12*swing*amp)
        lower = V(.17+.46*trail*amp, -.17-.07*trail, -.97+.18*trail*amp)
        if name in ('flash','boss'):
            # Lead with the elbow before curling the fist across the breastplate.
            boss = name=='boss'
            lead = smooth(.47,.76 if boss else .68,t)
            curl = smooth(.53,.85 if boss else .75,t)
            upper = upper.normalized().slerp(V(.38,-.72,-.61).normalized() if boss
                        else V(.57,-.58,-.68).normalized(),lead)
            goal = V(-.77,-.52,.39) if boss else V(-.60,-.70,.48)
            via = V(.28,-1,.08).normalized()
            lower = lower.normalized().slerp(via,curl).slerp(via.slerp(goal.normalized(),curl),curl)
        elif name=='cool':
            upper.x += .08*rest
            lower.x += .12*rest
            lower.y += .06*rest
        else:
            lower.x += .04*rest
            upper.x -= .10*rest
        shoulder = m['ArmL'].translation
        shoulder.z -= open_arm*(1.8+(.8 if tired else 0)*rest)
        for bone,direction,length in [('ArmL',upper,30),('CuffL',lower,27)]:
            # Approach the same ready hand position from outside the belt.
            old = V(.48,.23,-.88) if bone=='ArmL' else V(-.42,-.88,.18)
            old.normalize()
            axis = old.slerp(direction.normalized(),open_arm).normalized()
            m[bone] = T(shoulder)@Z.rotation_difference(axis).to_matrix().to_4x4()
            shoulder += axis*length
        cuff = m['CuffL']
        if t>=.12:
            style = 'SoftL' if t<.28 else 'OpenL'
            if name=='somber':
                style = 'SoftL' if t<.29 else ('TightL' if t<.71 else 'OpenL')
            if t>=(.63 if name=='flash' else .71) and name not in ('tired','somber'):
                style = 'TightL' if name in ('flash','boss') else 'SoftL'
    # The local finger axis follows the wrist; thumb points toward the camera.
    z = (cuff.to_3x3()@Z).normalized()
    y = z.cross(V(0,1,0)).normalized()
    x = y.cross(z)
    hand = T(cuff@V(0,0,23))@Matrix((x,y,z)).transposed().to_4x4()
    hand = hand@R(.98 if style!='OpenL' else .66,'Z')@Matrix.Diagonal((1.18,1.12,1.08,1))
    hidden = T(cuff@V(0,0,18))@Matrix.Scale(.00001,4)
    for key in ('LegacyL','OpenL','SoftL','TightL'):
        m[key] = (cuff if key=='LegacyL' else hand) if key==style else hidden


def salute(m,name,t,breath):
    # Sweep toward the lens, then extend out to the sword side. Keep a
    # little wrist lead so the blade clears the ground even at full reach.
    begin,end,upper,lower,edge = {
        'cool': (.345,.59,30,46,61),
        'flash': (.315,.55,34,49,66),
        'boss': (.36,.65,32,47,62),
        'tired': (.28,.67,25,41,56),
        'somber': (.22,.74,26,42,55),
    }[name]
    u = smooth(begin,end,t)
    if not u: return
    strength = dict(cool=1,flash=1.48,boss=.88,tired=.4,somber=.18)[name]
    def pulse(delay):
        x=t-end-delay
        return strength*(smooth(-.13,0,x)-1.35*smooth(0,.095,x)+.35*smooth(.095,.21,x))
    joint=m['ArmR'].translation
    for key,angle,depth,length in [
            ('ArmR',upper+2*pulse(-.04),-.26,30),
            ('CuffR',lower+4*pulse(-.02)+.4*breath,-.35,27),
            ('Sword',edge+7*pulse(0)+.66*breath,-.37,0)]:
        r=angle*pi/180
        axis=V(-sin(r),depth,-cos(r)).normalized()
        # Blend directions in two arcs to avoid an antipodal flip at mid-swing.
        old=m[key].to_3x3()@Z
        via=V(.02,-1,-.23 if key=='Sword' else -.38).normalized()
        direction=old.slerp(via,u).slerp(via.slerp(axis,u),u).normalized()
        if key=='Sword':
            # Settle the wrist progressively through the release.
            forearm=m['CuffR'].to_3x3()@Z
            direction=direction.slerp(forearm,.48*sin(pi*u))
            pitch=atan2(direction.z,direction.xy.length)
            rotation=R(atan2(direction.y,direction.x),'Z')@R(pi/2-pitch,'Y')
        else:
            rotation=Z.rotation_difference(direction).to_matrix().to_4x4()
        m[key]=T(joint)@rotation
        joint=joint+direction*length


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
        grip+=V(-10,0,23)*lift*weight
        angle+=.31*lift*weight
        turn=-.23*sweep+.26*lift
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
    if finish:
        settle=smooth(.51,.92,t)
        bob+=settle*dict(cool=7.4,flash=7.2,boss=7.6,tired=3.6,somber=6)[name]
        lean-=.06*settle
        turn+=.09*settle
    yaw=-1.02+1.0*turn+.25*reach
    hip=V(-6*stagger+7*reach,0,91+bob)
    waist=T(hip)@R(yaw*.78,'Z')
    chest=T(hip+V(0,0,9))@R(lean,'Y')@R(yaw,'Z')
    if finish:
        breath=sin(pi*smooth(.62,1,t))*(2.9 if name=='tired' else 1.45)
        chest=T(V(0,0,breath))@chest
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
        if finish and side=='R':
            elbow=V(-.5,-1,-.4)
        ik(m,'Arm'+side,'Cuff'+side,chest@V(0,s*20,30),grip if s<0 else palm,elbow,30,27)
    sword.cut_arm(m,name,t)
    free_arm(m,name,t,finish)
    if finish:
        salute(m,name,t,breath)
        drift=sin(2*pi*smooth(.39,1,t))
        m['Locks']=m['Locks']@R(.12*drift,'Y')
    cape=chest@V(-10,0,36)
    for i in range(7):
        delay=i*.023
        flare=(smooth(.40+delay,.62+delay,t)*(1-smooth(.71+delay,.95+delay,t))) if action else 0
        p=.31+.034*i+.58*flight+.34*reach+.50*flare+.12*sin(2*pi*t-i*.57)+lift*.28
        if finish:
            p+=.38*sin(pi*smooth(.31+delay,.84+delay,t))-.08*sin(pi*smooth(.78+delay,1,t))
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
