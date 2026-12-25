"""One-hand sword poses. Right hand owns the hilt, the free palm counterbalances."""
from math import pi, sin, cos
from mathutils import Matrix, Vector

V = lambda *v: Vector(v)
T = Matrix.Translation
R = lambda a, axis: Matrix.Rotation(a, 4, axis)
ATTACKS = {"strike", "critical", "follow", "second", "draw", "finish", "miss", "riposte"}


def ease(a, b, t):
    p = min(1, max(0, (t-a)/(b-a)))
    return p*p*(3-2*p)


def key(name, t):
    # The end of a linked first hit (0.78) is also the following clip's initial pose.
    stab = name in ("critical", "second", "riposte")
    second = name in ("draw", "finish", "second", "follow", "miss")
    loaded = ease(0, .24 if stab else .40, t)
    slash = ease(.48 if stab else .405, .60, t)
    recover = ease(.78, 1, t)
    late = ease(.60, .78, t)
    drive = slash*(1-recover)
    wind = loaded*(1-slash)
    ready = loaded*(1-recover)
    sprint = 0 if second or stab else sin(pi*min(1,t/.5))**2
    start = 1-ease(0,.28,t) if second else 0
    reverse = name in ("follow","draw","miss")
    # grip, pitch, azimuth, spine yaw, forward lean, hip advance, hip height
    idle = (26,-21,96, .48,0,-1.02,.05,0,91)
    guard = (-15,-27,89, .084,0,-.64,.32,-10,72)
    windup = (-14,-29,146, 2.27,-.12,-1.36,.30,-6,77)
    cut = (74,-24,131, -.21,.02,.15,.27,12,76)
    pierce = (86,-21,89, .108,0,-1.30,.29,25,62)
    low = (29,-19,78, -.70,.52,.53,.54,13,70)
    extended = (69,-23,98, .02,0,-1.09,.30,18,67)
    origin = extended if name in ("draw","finish") else low
    if stab:
        windup,cut,low = guard,pierce,extended
        if name=="riposte":
            windup = (-20,-28,86,.12,0,-.84,.25,-13,64)
    elif reverse:
        windup = (21,-15,91,-.24,1.92,.69,.56,4,69)
        if name=="miss":
            windup = (3,-17,90,-.39,2.25,.84,.65,7,65)
        if name=="draw":
            windup = (43,-16,116,.15,1.55,.64,.44,6,71)
        cut = (80,-16,112,.08,0,-.19,.43,13,73)
        low = (6,-48,102,-.19,-2.18,-1.38,.25,0,76)
    elif name=="finish":
        windup = (-16,-29,151,2.5,-.33,-1.68,.16,-12,71)
        low = (59,-35,75,-.59,1.0,.72,.65,17,61)
    def mix(a,b,u):
        return tuple(x+(y-x)*u for x,y in zip(a,b))
    body = mix(mix(idle,origin,start),windup,loaded)
    body = mix(mix(mix(body,cut,slash),low,late),idle,recover)
    gx,gy,gz,pitch,azimuth,yaw,lean,dx,z = body
    # Lead hips into the release, then open the chest. Blade lags the shoulder.
    torque = sin(pi*slash)
    if not stab:
        pitch += torque*(.12 if reverse else .33)
        yaw += torque*(-.27 if reverse else .29)
    hip = V(dx+torque*4,0,z-4*sprint)
    pelvis = -.73+max(ready,start)*.74+(.39 if not reverse else -.39)*torque
    waist = T(hip)@R(pelvis,'Z')
    chest = T(hip+V(0,0,9))@R(lean,'Y')@R(yaw,'Z')
    head = T(chest@V(1,0,56))@R(-lean*.14,'Y')@R(-.84+.72*max(ready,start),'Z')@Matrix.Scale(1.11,4)
    palm = (chest@V(20,15,10)).lerp(V(55,12,134),wind)
    palm = palm.lerp(V(-55,12,152 if stab else 122),drive)
    if reverse: palm = palm.lerp(V(8,32,137),wind)
    if second: palm = palm.lerp(V(-55,12,152 if name in ("draw","finish") else 122),start)
    # Swap the leading foot during launch, then plant right with a bent knee.
    feet = {}
    for side,s in [('R',-1),('L',1)]:
        step = ease(.48,.60,t) if stab else ease(.12,.56,t)
        spread = max(step*(1-recover),start)
        endpoint = (56 if s<0 else -43) if stab else (49 if s<0 else -39)
        if name=="riposte" and s<0: endpoint = 52
        x = 21*s*(1-spread)+endpoint*spread
        lift = sin(pi*spread)*(16 if s<0 else 6)
        if stab and not second:
            x -= wind*9
            lift *= (1-wind)
            if s<0:
                x += 31*wind
            else:
                x -= 47*wind
        if second:
            prev = 56 if name in ("draw","finish") else 49
            x = (prev if s<0 else (-43 if prev==56 else -39))*(1-loaded)+endpoint*loaded
            if s<0: x -= 16*wind
            x = x*(1-recover)+21*s*recover
            lift = 9*sin(pi*recover)
        joint = waist@V(0,s*9,0)
        limit = max(0,87.99**2-(joint.z-9-lift)**2-(joint.y-s*10)**2)**.5
        x = min(joint.x+limit,max(joint.x-limit,x))
        feet[side] = V(x,s*10,9+lift)
    blade = T(V(gx,gy,gz))@R(azimuth,'Z')@R(pi/2-pitch,'Y')
    return waist,chest,head,blade,palm,feet,sprint,drive

# Elevation and yaw in degrees, keyed on the whole arm. Only the
# forearm carries the sword. Wrist offsets describe the small trailing angle.
# time, upper pitch/yaw, forearm pitch/yaw, wrist pitch/yaw
CUT = [
    (.34,   0,-124, 114, 0, 10,0),
    (.41,   4,-112, 109, 0, 11,0),
    (.48,    7,-79,  81, 1, 10,0),
    (.54,   12,-35,  39, 2,  8,0),
    (.60,   4,-15,  -1, 1, -2,0),
    (.68, -37,-27, -20, 8, -3,2),
    (.78, -57,-63, -21,20, -2,1),
]
SWEEP = [
    (0, *CUT[-1][1:]),
    (.20,-46,-91,-18,48,-4,3),
    (.39,-35,-104,-14,67,-4,5),
    (.50, -57,-31, -1,49, 0,6),
    (.60,  -5,-11,  5, 3, 0,2),
    (.69, -18,-42,  1,-48,-2,-4),
    (.78, -32,-82, -9,-84,-2,-6),
]


def curve(keys, t):
    # Shape-preserving Hermite interpolation, with no overshoot on reversals.
    if t <= keys[0][0]:
        return keys[0][1:]
    if t >= keys[-1][0]:
        return keys[-1][1:]
    i = next(j for j in range(len(keys)-1) if t <= keys[j+1][0])
    a,b = keys[i:i+2]
    dt = b[0]-a[0]
    u = (t-a[0])/dt
    def slope(j,k):
        x,y = keys[j:j+2]
        return (y[k]-x[k])/(y[0]-x[0])
    def tangent(j,k):
        if j==0 or j==len(keys)-1:
            return 0
        l,r = slope(j-1,k),slope(j,k)
        return 2*l*r/(l+r) if l*r>0 else 0
    return [a[k]+(b[k]-a[k])*u*u*(3-2*u)+dt*u*(1-u)*(
        (1-u)*tangent(i,k)-u*tangent(i+1,k)) for k in range(1,len(a))]


def cut_arm(m,name,t):
    if name not in ('strike','follow','miss','draw','second'):
        return
    if name=='second':
        # Release the low guard into the existing critical chamber.
        weight = 1-ease(0,.20,t)
        angles = CUT[-1][1:]
    else:
        weight = 1-ease(.78,1,t)
        if name=='strike':
            weight *= ease(0,.34,t)
            angles = curve(CUT,t)
        else:
            if name=='draw':
                weight *= ease(0,.36,t)
            angles = curve(SWEEP,t)
    if weight<=0:
        return
    up,uy,fp,fy,lag,turn = angles
    def direction(p,y):
        p,y = p*pi/180,y*pi/180
        return V(cos(p)*cos(y),cos(p)*sin(y),sin(p))
    z = V(0,0,1)
    joint = m['ArmR'].translation
    for bone,length,p,y in [('ArmR',30,up,uy),('CuffR',27,fp,fy),('Sword',0,fp+lag,fy+turn)]:
        original = m[bone].to_quaternion()
        target = direction(p,y)
        if bone=='Sword':
            rot = (R(y*pi/180,'Z')@R(pi/2-p*pi/180,'Y')).to_quaternion()
        else:
            rot = z.rotation_difference(target)
        orientation = original.slerp(rot,weight)
        m[bone] = T(joint)@orientation.to_matrix().to_4x4()
        joint = joint+(orientation@z)*length

