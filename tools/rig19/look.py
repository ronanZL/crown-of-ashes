"""Costumes in prince/model.py bone space (+X forward, centimetres)."""
from copy import deepcopy
from math import cos, pi, sin

from mathutils import Vector


class Mesh:
    def __init__(self, parts, bone, replace=True):
        if replace:
            parts[bone] = ([], [], [])
        self.vertices, self.faces, self.colors = parts[bone]

    def loft(self, color, *levels, n=10):
        """Closed stack of elliptical sections from low to high local Z."""
        start = len(self.vertices)
        first = len(self.faces)
        for j, (x, y, z, w, d) in enumerate(levels):
            for i in range(n):
                a = 2*pi*i/n
                self.vertices.append((x+w*cos(a), y+d*sin(a), z))
                if j:
                    u = start+(j-1)*n+i
                    v = start+(j-1)*n+(i+1)%n
                    self.faces.extend([(u,v,v+n), (u,v+n,u+n)])
        end = len(self.vertices)-n
        for i in range(1,n-1):
            self.faces.extend([(start,start+i+1,start+i), (end,end+i,end+i+1)])
        self.colors.extend([color]*(len(self.faces)-first))

    def oval(self, color, x,y,z, w,d,h, n=10):
        self.loft(color, *((x,y,z+h*t,w*r,d*r)
                           for t,r in [(-1,.06),(-.66,.78),(0,1),(.66,.78),(1,.06)]), n=n)

    def rod(self, color, a, b, radius):
        delta = Vector(b)-Vector(a)
        rot = Vector((0,0,1)).rotation_difference(delta)
        self.loft(color, (0,0,0,radius,radius), (0,0,delta.length,radius,radius), n=6)
        self.vertices[-12:] = [tuple(Vector(a)+rot@Vector(v)) for v in self.vertices[-12:]]

    def line(self, color, radius, *path):
        for a,b in zip(path,path[1:]):
            self.rod(color,a,b,radius)


INK = '21192e'
GOLD = 'eab451'
STEEL = 'c8cbe1'
BLUE = '333e79'
HOOD = '342747'
WINE = '961c44'
RED = 'de3658'
LEATHER = '533339'


def _face(parts, knight):
    head = Mesh(parts,'Head')
    hair = Mesh(parts,'Locks')
    skin = 'e2a577' if knight else 'f1ab76'
    brow = '483034' if knight else '421529'
    head.loft(skin, (5,0,-14,6 if knight else 4,5), (2,0,-10,10,9),
              (0,0,0,13,12), (0,0,11,11,10), n=12)
    head.oval(skin,12,0,-4,2.9,2,2)
    head.oval(brow,-4,0,5,16,15,14)
    for s in (-1,1):
        head.oval(skin,-3,s*12,-3,3,2.5,4)
        head.oval(INK,11,s*6,-1,2.4,3.6,2.1)
        head.oval('ffefdc',11.6,s*6,-1.6,2,3.1,1.6)
        head.oval('415489' if knight else 'ae5215',12.6,s*5.7,-1.5,1.5,1.8,1.8)
        head.oval('fffbea',13.8,s*6,-.9,.55,.55,.55)
        head.rod(brow,(13,s*2.5,1),(9,s*10,2.6),1.25 if knight else .85)
    head.line(INK,.55,(11,-4,-7.6 if knight else -7),(12,0,-8),(11,4,-8))
    if knight:
        # Squared beard, moustache and scar crossing the right brow.
        head.loft('664641',(3,0,-16,6,6),(2,0,-13,10,10),(1,0,-9,10,11))
        head.line('a45547',.62,(11,-6,8),(12,-7,2.5))
        head.rod('a45547',(11,-7,-3),(10,-6,-7),.6)
        for s in (-1,1):
            head.line('694842',1.45,(13,0,-6),(11,s*6,-7),(8,s*7,-11))
            head.rod('694842',(2,s*11,-1),(3,s*9,-12),2.1)
            for i in range(3):
                hair.loft('d9d3db' if i==1 else 'ab9ca9',
                          (3,s*12,-2+i*2,.2,.2),(1,s*13,2+i*2,6,2),
                          (-16,s*10,5+i*3,.2,.2),n=6)
            for i in range(4):
                y = s*(2+i*3)
                head.loft(['80574a','62403b'][i%2],(10-i,y,7-i,.2,.2),
                          (7-i,y,13-i,8,4),(-5,y,19-i,10,4),
                          (-17-i,y,22-i*2,.2,.2),n=7)
                hair.loft(brow,(-14,y,-6+i,.2,.2),(-14,y,5,7,4),
                          (-23,y,9+i*2,.2,.2),n=6)
    else:
        # Dark hood behind the fringe, folded cheeks with a continuous piping.
        head.loft(HOOD,(-10,0,-17,10,20),(-9,0,4,15,21),(-5,0,17,17,18),
                  (0,0,23,13,11),(5,0,25,7,4),n=12)
        for s in (-1,1):
            head.loft(HOOD,(-5,s*16,-17,13,6),(-6,s*18,-8,10,5),
                      (-5,s*17,7,14,4),(0,s*12,18,13,5),(6,s*4,24,8,4))
            head.line(RED,1.05,(8,s*16,-17),(4,s*18,-8),(9,s*17,7),
                      (13,s*12,18),(14,s*4,24),(14,0,24))
            for i in range(3):
                hair.loft('791836' if i%2 else '54152f',
                          (7-i*5,s*13,-9+i,.1,.1),(4-i*4,s*13,5,5,3),
                          (7,s*8,16,4,4),n=7)
        for i,y in enumerate((-11,-7,-2,3,8,12)):
            head.loft(['711532','a5294a'][i%2],(15-abs(y)*.35,y-2,[0,4,2,-5,2,-2][i],.1,.1),
                      (12-abs(y)*.25,y,9,4,4),(7,y-4,18,6,5),(3,-4,21,.1,.1),n=7)
        head.oval(GOLD,6,-17,-5,1.9,1.3,1.9)
        head.rod(GOLD,(6,-17,-5),(8,-18,-14),.9)
        head.rod(GOLD,(8,-18,-13),(11,-18,-13),.9)


def _armor(parts, knight):
    chest = Mesh(parts,'Chest')
    hem = Mesh(parts,'Hem')
    waist = Mesh(parts,'Waist')
    base = BLUE if knight else INK

    chest.loft(base,(0,0,0,11,15),(0,0,30,13,21),(0,0,39,9,14))
    chest.loft('e2a577',(0,0,35,6,6),(0,0,47,6,6))
    waist.loft(LEATHER,(0,0,4,15,18),(0,0,11,15,18))
    waist.oval(GOLD,15,0,8,2,6,4,4)
    waist.oval(base,17,0,8,1,3,2,4)
    waist.rod(base,(5,17,8),(-57,19,-21),3.6 if knight else 2.7)
    for i in (0,.16,.93):
        waist.rod(GOLD,(5-62*i,17+2*i,8-29*i),(2-62*i,17+2*i,6-29*i),4 if knight else 3)
    if knight:
        chest.loft(STEEL,(1,0,1,13,16),(3,0,24,15,22),(1,0,35,13,21))
        for z in (3,10):
            chest.loft('8b91ae',(1,0,z,15,18),(1,0,z+5,14,18))
        chest.loft(BLUE,(-2,0,32,15,21),(-4,0,45,15,18))
        chest.loft(GOLD,(-4,0,44,15.5,18.5),(-4,0,46,15.5,18.5))
        for s in (-1,1):
            chest.rod(GOLD,(18,0,21),(11,s*18,32),1.6)
        chest.oval(GOLD,18,0,26,2,5,7,4)
        chest.oval(BLUE,20,0,26,1,3,4,4)
        hem.loft(BLUE,(0,0,-19,19,24),(0,0,9,12,16))
        hem.loft(GOLD,(0,0,-19,19.5,24.5),(0,0,-17,19.5,24.5))
        for s in (-1,1):
            for i in range(3):
                hem.loft(STEEL if i%2==0 else '979ebc',
                         (0,s*(22-i*2),-14+i*6,13,4),(0,s*(20-i*2),-7+i*6,11,4))
    else:
        chest.rod(LEATHER,(10,-13,1),(14,14,32),3)
        chest.rod(GOLD,(14,-2,13),(14,2,17),3.4)
        chest.oval(HOOD,-3,0,34,19,28,9)
        for s in (-1,1):
            chest.rod(WINE,(17,0,30),(-2,s*24,36),2)
        chest.oval(GOLD,17,0,32,3,6,6,4)
        chest.oval(RED,19,0,32,2,4,4,4)
        hem.loft(HOOD,(0,0,-8,16,21),(0,0,8,12,16))
        waist.loft(WINE,(0,0,0,16,19),(0,0,5,16,19))
        waist.oval(LEATHER,4,-18,2,7,5,7)
        waist.oval(GOLD,6,-23,3,1.5,1,1.5)
    for side in 'LR':
        arm = Mesh(parts,'Arm'+side)
        arm.loft(base,(0,0,0,7,7),(0,0,13,8,8),(0,0,30,6,6))
        arm.oval(INK,0,0,29,6.3,6.3,5)
        if knight:
            arm.oval(STEEL,0,0,1,14,14,12)
            for z,r in [(4,14),(11,11)]:
                arm.loft(STEEL,(0,0,z,r,r),(0,0,z+6,r-2,r-2))
                arm.loft(GOLD,(0,0,z,r+.4,r+.4),(0,0,z+2,r+.4,r+.4))
            shin = Mesh(parts,'Shin'+side,False)
            shin.oval(STEEL,4,0,2,6,8,10)
            shin.loft(STEEL,(0,0,7.8,8.6,8.6),(0,0,32,5.9,5.9),n=12)
        else:
            arm.oval(LEATHER,0,0,3,9,9,8)
            for z in (8,17,21):
                arm.loft(WINE,(0,0,z,8.3,8.3),(0,0,z+2,8.3,8.3))


def _cape(parts, knight):
    for i in range(7):
        panel = Mesh(parts,'Cape'+str(i))
        if knight:
            w = 22+i*1.7
            panel.loft(BLUE,(0,0,0,4,w),(0,0,16,4,w+1.7))
            for s in (-1,1):
                panel.rod(GOLD,(0,s*(w-1),-1),(0,s*(w+.7),17),2.2)
                panel.rod('505f9a',(-3,s*w*.55,0),(-3,s*(w+1.7)*.55,16),1.6)
            if i==6:
                panel.loft(GOLD,(0,0,13,4.4,w+2),(0,0,16.5,4.4,w+2))
        else:
            for s in (-1,1):
                w = [13,12,10,8,7,6,4,.3]
                y = [11,11,10,9,10,12,14,19]
                panel.loft(HOOD,(0,s*y[i],0,3,w[i]),(0,s*y[i+1],16,3,w[i+1]))
                panel.rod(RED,(0,s*(y[i]+w[i]-.6),-1),(0,s*(y[i+1]+w[i+1]-.6),17),1.4)


def _sword(parts, knight):
    blade = Mesh(parts,'Sword')
    blade.rod(LEATHER,(0,0,-17),(0,0,10),2)
    blade.oval(GOLD,0,0,-17,3,3,4,6)
    # Keep the cutting edge and trail anchors at z=10 and z=112.
    if knight:
        blade.loft('ecf5ff',(0,0,9,6,2),(0,0,26,6,2),(0,0,97,4,1),(0,0,112,.1,.1),n=4)
        for s in (-1,1):
            blade.line(GOLD,2.5,(0,0,11),(s*13,0,8),(s*17,0,13))
            blade.rod(BLUE,(0,s*2,14),(0,s*1,92),1.1)
        blade.oval(GOLD,0,0,11,6,4,8,4)
        blade.oval(BLUE,0,0,11,4,4.5,5,4)
    else:
        blade.loft('dfd9f3',(0,0,9,3.6,1.6),(0,0,90,2.5,1),(0,0,112,.1,.1),n=4)
        blade.line(GOLD,1.5,(0,0,-14),(-10,0,-9),(-11,0,6),(0,0,10),(9,0,14))
        blade.oval(WINE,0,0,10,4,3,5,4)


def dress(parts, actor):
    """Return fresh vertex, triangle and RGB lists in the original bone order."""
    if actor not in (1,2,11):
        raise ValueError(f'Unsupported actor {actor}')
    result = deepcopy(parts)
    if actor == 1:
        return result
    knight = actor == 2
    palette = {'eeeaf9':'404567','b4aec8':'686981','56333c':'403343'} if knight else {
        'eeeaf9':'46344b','b4aec8':INK,'56333c':LEATHER,'f4b843':WINE,
        'c9d9f1':'724245','222552':INK,'394466':INK,'a9b8d9':'754649',
        'd6e3fa':'976153','93a6d4':'754649','495681':LEATHER}
    for _,_,colors in result.values():
        colors[:] = [palette.get(c,c) for c in colors]
    _face(result,knight)
    _armor(result,knight)
    if knight:
        # Taper the lower cuirass so the enlarged gauntlets clear it when turning.
        vertices=result['Chest'][0]
        for i,(x,y,z) in enumerate(vertices):
            taper=max(0,min(1,(24-z)/9))
            vertices[i]=(x*(1-.24*taper),y*(1-.12*taper),z)
    _cape(result,knight)
    _sword(result,knight)
    return result
