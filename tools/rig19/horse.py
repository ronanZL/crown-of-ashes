"""Bay charger. World +X forward, +Z up, centimetres. No scene side effects."""
from functools import cache
from math import asin, atan2, cos, pi, sin, sqrt, tau
from mathutils import Matrix, Vector

if __package__:
    from .look import Mesh
else:
    from look import Mesh

T = Matrix.Translation
R = Matrix.Rotation
BAY, DARK = 'a35139', '733738'
HAIR, GLOSS, INK = '271c32', '46304a', '161328'
GOLD, JADE, BLUE, NAVY = 'f4bd54', '16b6ae', '333e90', '202761'
HIDE, CREAM = '493042', 'fff0cf'
SIDES = (('L', 1), ('R', -1))
LEGS = (('F', 55, 114, 32, 39), ('B', -54, 120, 43, 44))
CLIPS = ('idle', 'run', 'rear', 'start', 'brake', 'back', 'hit', 'fall')


def _body(out):
    m = Mesh(out, 'HBody')
    # Cross sections from dock through loin, ribs and brisket.
    m.loft(BAY, *((-z, 0, x, h, w) for x, z, h, w in [
        (-80,115,6,6), (-75,116,19,17), (-60,115,30,24), (-44,114,30,25),
        (-25,113,26,22), (0,110,30,26), (29,111,34,26), (49,114,34,24),
        (63,111,27,19), (71,111,11,10)]), n=16)
    m.vertices[:] = [(x,y,-a) for a,y,x in m.vertices]
    # Padded saddle with raised cantle and pommel.
    m.loft(NAVY, (0,0,133,37,24), (0,0,140,38,23), (0,0,144,32,17))
    m.loft(HIDE, (0,0,142,30,18), (0,0,148,25,15))
    for x,h in [(-25,157),(24,154)]:
        m.loft(HIDE, (x,0,143,7,17), (x,0,h-2,4,15), (x,0,h,3,10))
        m.rod(GOLD,(x,-11,h),(x,11,h),1.3)
    for _,s in SIDES:
        # Pointed caparison, piping, diamond and breast strap.
        m.loft(BLUE, (-22,s*25,87,1,1), (-13,s*25,105,25,2),
               (-5,s*24,126,35,3), (-3,s*17,141,33,4), n=12)
        m.line(GOLD,1.45,(-38,s*26,107),(-22,s*26,88),(11,s*26,106))
        m.line(JADE,1.6,(-37,s*27,113),(-22,s*27,95),(9,s*27,110))
        for c,y,w,h in [(GOLD,27,8,12),(JADE,28,5,8)]:
            m.oval(c,-21,s*y,115,w,1.5,h,4)
        m.line(HIDE,3,(15,s*18,140),(14,s*27,111),(13,s*19,88),(12,0,80))
        m.line(NAVY,3.7,(24,s*21,138),(50,s*25,116),(70,s*13,105),(72,0,102))
        m.line(GOLD,1.2,(24,s*24,139),(50,s*28,117),(71,s*15,106),(74,0,103))
        m.oval(GOLD,50,s*28,117,6,2,7,8)
        m.oval(JADE,50,s*30,117,4,1,5,4)
    m.oval(GOLD,73,0,103,3,8,10,6)
    m.oval(JADE,76,0,103,2,5,7,4)


def _head(out):
    n = Mesh(out,'HNeck')
    n.loft(BAY,(48,0,108,18,13),(51,0,129,25,21),(56,0,148,23,18),
           (66,0,166,18,14),(77,0,181,15,11),(83,0,188,8,8),n=14)
    # Overlapping swept mane locks.
    for i in range(7):
        x,z = 37+5*i, 149+6*i
        n.loft(GLOSS if i%3==1 else HAIR,
               (x-18,0,z-7,.4,.5),(x-6,0,z-3,11,8),(x+4,0,z+4,8,7),
               (x+7,0,z+7,2,3),n=8)
        for s in (-1,1):
            n.loft(HAIR if i%2 else GLOSS,
                   (x-5,s*(14-i),z-10,.2,.2),(x+2,s*(11-i*.7),z,7,4),
                   (x+7,s*4,z+6,4,4),n=6)
    h = Mesh(out,'HHead')
    h.loft(BAY,(104,0,145,6,6),(99,0,155,13,10),(90,0,166,16,13),
           (90,0,180,15,13),(87,0,190,12,10),(84,0,194,6,6),n=14)
    h.loft(HIDE,(106,0,140,6,6),(107,0,144,10,9),(106,0,150,10,10),
           (103,0,154,8,9))
    h.loft(CREAM,(114,0,152,1,2),(106,0,167,1.3,2),(104,0,181,2,5),
           (99,0,188,1,1),n=8)
    h.loft(NAVY,(104,0,152,11,11),(101,0,157,12,11))
    h.loft(GOLD,(103,0,153,11.6,11.5),(102,0,154,11.6,11.5))
    for _,s in SIDES:
        h.loft(BAY,(84,s*6,188,5,4),(85,s*7,197,4,3),(89,s*10,206,.4,.4),n=7)
        h.loft(DARK,(88,s*7,194,1,2),(89,s*8,198,1,2),(89,s*10,204,.2,.2),n=6)
        h.oval(INK,98,s*11,177,3.6,2,2.7,8)
        h.oval(CREAM,99,s*12.8,178,1,.6,.9,6)
        h.oval(INK,113,s*7,148,2.5,1.6,2,7)
        h.line(INK,.8,(98,s*7,145),(108,s*9,143),(116,s*4,144))
        h.line(HIDE,2,(82,s*8,192),(88,s*14,179),(98,s*11,148))
        h.line(GOLD,1.3,(86,s*14,182),(97,s*12,184),(103,0,181))
        h.oval(GOLD,89,s*15,178,4,1.6,4)
        h.oval(JADE,89,s*16,178,2.5,1,2.5)
        h.oval(GOLD,98,s*12,148,3.7,1.6,3.7)
    h.loft(HAIR,(104,-4,183,.3,.3),(98,-2,191,6,7),(88,0,196,7,6))
    h.oval(JADE,104,0,182,2,4,6,4)


def parts():
    out = {}
    _body(out)
    _head(out)
    for side,_ in SIDES:
        for i in range(2):
            Mesh(out,'HRein'+side+str(i)).rod(HIDE,(0,0,0),(0,0,40),1.35)
    for i in range(3):
        m = Mesh(out,'HTail'+str(i))
        w = (6,10,9)[i]
        m.loft(HAIR,(0,0,-4,w*.7,w*.6),(0,0,12,w+2,w),
               (0,0,34 if i==2 else 29,.4 if i==2 else 8,.4 if i==2 else 7))
        for s in (-1,1):
            m.loft(GLOSS,(0,s*w*.5,0,3,2),(-3,s*w*.8,14,6,3),
                   (-7,s*5,33,.3,.3),n=6)
    for pair,_,_,a,b in LEGS:
        front = pair=='F'
        for side,_ in SIDES:
            key = 'H'+pair+side
            w = 15 if front else 19
            Mesh(out,key+'Upper').loft(BAY,(0,0,-16,6,6),(0,0,2,w,11),
                (0,0,17,w-1,10),(0,0,a,9,7),(0,0,a+5,4,4))
            Mesh(out,key+'Lower').loft(BAY,(0,0,-6,6,5),(0,0,6,10,8),
                (0,0,b-8,5,4.5),(0,0,b+4,5,4))
            m = Mesh(out,key+'Cannon')
            m.loft(DARK,(0,0,-5,5,4),(0,0,2,6,5.5),(0,0,12,4,3.8),(0,0,32,4,4))
            m.loft(CREAM,(0,0,23,4.2,4.2),(0,0,34,5.5,5))
            m.loft(GOLD,(0,0,20,4.6,4.6),(0,0,23,4.6,4.6))
            f = Mesh(out,key+'Foot')
            f.loft(CREAM,(4,0,-11,6,5),(0,0,-2,5,5),(0,0,4,4,4))
            f.loft(INK,(6,0,-16,8,7),(4,0,-9,6,6))
    # Fit the padded flanks and metalwork inside the rider's 52 cm clearance.
    vs = out['HBody'][0]
    vs[:] = [(x,y if abs(y)<=21 else y/abs(y)*(21+(abs(y)-21)*.5),z)
             for x,y,z in vs]
    return out


@cache
def _support_points():
    # The first contact moves from hoof to flank to tack during a fall.
    return {k: tuple(map(Vector,vs)) for k,(vs,_,_) in parts().items()}


def _pivot(point, angle, axis='Y'):
    p = Vector(point)
    return T(p) @ R(angle,4,axis) @ T(-p)


def _segment(start, end):
    delta = end-start
    return T(start) @ R(atan2(delta.x,delta.z),4,'Y')


def _leg(m,key,root,ankle,a,b,front,fold,toe):
    # Project the cannon towards the carpus (forward) or hock (back).
    # Limit flex so the proximal two links always meet at the elbow/stifle.
    sign = 1 if front else -1
    up = root-ankle
    d = up.length
    up.normalize()
    tangent = Vector((up.z,0,-up.x))*sign
    flex = min(fold, 2*asin(sqrt(max(0, ((a+b-.1)**2-(d-34)**2)/(136*d)))))
    joint = ankle + (up*cos(flex)+tangent*sin(flex))*34
    axis = joint-root
    length = axis.length
    axis.normalize()
    along = (length**2+a*a-b*b)/(2*length)
    bend = Vector((axis.z,0,-axis.x))*sign
    middle = root + along*axis + sqrt(max(0,a*a-along*along))*bend
    m[key+'Upper'] = _segment(root,middle)
    m[key+'Lower'] = _segment(middle,joint)
    m[key+'Cannon'] = _segment(joint,ankle)
    m[key+'Foot'] = T(ankle) @ R(toe,4,'Y')


def _stride(phase,run):
    # Constant horizontal speed through stance. Swing passes under the body.
    stance = .24 if run else .57
    reach = 43 if run else -17
    if phase < stance:
        return reach*(1-2*phase/stance), 0
    u = (phase-stance)/(1-stance)
    return -reach*cos(pi*u), sin(pi*u)**2


def _ease(t):
    t = min(1,max(0,t))
    return t*t*(3-2*t)


def pose(clip,t):
    """Return world transforms and rider pelvis. HBody transforms rest-space cm."""
    if clip not in CLIPS:
        raise ValueError(clip)
    w = tau*t
    pulse = sin(pi*t)**2
    idle = pulse if clip=='idle' else 0
    run = float(clip=='run')
    rear = pulse if clip=='rear' else 0
    start = pulse if clip=='start' else 0
    push = start*_ease((t-.18)/.35)
    kick = start*_ease((t-.46)/.22)
    brake = pulse if clip=='brake' else 0
    back = pulse if clip=='back' else 0
    hit = _ease(t/.24)*_ease((1-t)/.76) if clip=='hit' else 0
    fall = _ease(t/.88) if clip=='fall' else 0
    pitch = .075*run*sin(w) - .64*rear + .13*start - .17*brake - .09*hit + .18*pulse*fall
    dx = -24*rear + 9*push - 14*brake - 15*hit - 18*back - 17*fall
    dz = 1.4*idle + run*(5*cos(w)-5) + 17*rear - 12*start + 6*push - 13*brake - 5*hit - 2*back - 12*fall
    body = T((dx,0,dz)) @ _pivot((0,0,115),pitch)
    neck = body @ _pivot((49,0,128),.13*idle+.16*run+.08*run*sin(w)-.1*rear+
                         .18*start-.18*brake-.23*hit+.39*fall) @ _pivot((49,0,128),.16*idle*sin(w),'Z')
    head = neck @ _pivot((84,0,178),.09*idle*sin(2*w)-.19*run+.21*rear+.17*hit+.31*fall)
    m = dict(HBody=body,HNeck=neck,HHead=head)
    for side,s in SIDES:
        bit = head @ Vector((98,s*12,148))
        pommel = body @ Vector((24,s*11,154))
        loop = bit.lerp(pommel,.52)+Vector((0,s*7,-14+8*run+9*rear))
        for i,(p,q) in enumerate(((bit,loop),(loop,pommel))):
            v = q-p
            m['HRein'+side+str(i)] = T(p) @ v.to_track_quat('Z','Y').to_matrix().to_4x4() @ Matrix.Diagonal((1,1,v.length/40,1))
    dock = body @ Vector((-72,0,130))
    for i in range(3):
        lag = w-.72*i
        sweep = .65*idle*sin(2*lag)+.17*run*sin(lag)
        angle = .78-.27*i + run*(.62+.19*i+.18*sin(lag)) + .43*start - .26*brake + .31*fall
        tail = T(dock) @ R(sweep,4,'X') @ R(-pi+angle,4,'Y')
        m['HTail'+str(i)] = tail
        dock = tail @ Vector((0,0,27))
    for pair,x,z,a,b in LEGS:
        front = pair=='F'
        for side,s in SIDES:
            root = body @ Vector((x,s*14,z))
            step,lift = _stride((t+(.68 if front else 0)+s*.08)%1,True)
            retreat,walk = _stride((2*t+(.23 if front else 0)+s*.25)%1,False)
            paw = idle*_ease((t-.24)*7)*_ease((.76-t)*7) if front and s<0 else 0
            ax = x + (0 if front else -8) + s*5 + run*step + back*(retreat-18) - 5*hit
            az = 16 + run*lift*(38 if front else 24) + back*walk*11 + 23*paw
            if front:
                ax += 15*brake + 23*push - 27*rear - 9*paw - 15*fall
                az += rear*(83+s*10*cos(2*w)) + start*16*_ease((.58-t)/.24) + 35*fall
            else:
                ax -= 32*push + 16*brake + 28*fall
                az += kick*18 + 28*fall
            ankle = Vector((ax,s*14,az))
            # Suspended hoof follows the shoulder at maximum extension.
            if (root-ankle).length > a+b+33.8:
                ankle = root + (ankle-root).normalized()*(a+b+33.8)
            fold = (.065 if front else .38)+(.97 if front else .32)*run*lift+.3*back*walk+1.21*paw+.8*fall
            if front:
                fold += (1.38+s*.25)*rear
            toe = .8*run*lift+.92*paw+.96*rear*front+.42*fall
            _leg(m,'H'+pair+side,root,ankle,a,b,front,fold,toe)
    if fall:
        roll = _ease((t-.14)/.74)
        collapse = _pivot((0,0,103),roll*pi/2,'X')
        m = {k:collapse @ v for k,v in m.items()}
        floor = min(min(map(mat[2].xyz.dot, _support_points()[k]))+mat[2][3]
                    for k,mat in m.items())
        for mat in m.values():
            mat.translation.z -= floor
    return m, m['HBody'] @ Vector((0,0,160))
