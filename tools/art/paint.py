"""Run python tools/art/paint.py to bake the ford and eight sprite strips. No dependencies."""
from pathlib import Path
from random import Random
from math import sin, cos, sqrt, ceil
from struct import pack
import zlib
import re

GAME = Path(__file__).resolve().parents[2] / "game"
ROWS = re.findall(r'"([frb.=#]{15})"', (GAME/"core/contracts/trial.gd").read_text("utf8"))
assert len(ROWS) == 12
rng = Random(7331)
r, pick = rng.randint, rng.choice


def start(w, h):
    global pixels, W, H
    W, H = w, h
    pixels = [[None]*w for _ in range(h)]


def save(name):
    def chunk(key, data):
        return pack(">I", len(data)) + key + data + pack(">I", zlib.crc32(key+data))
    raw = b"".join(b"\0"+b"".join(bytes.fromhex((c+"ff")[:8]) if c else bytes(4)
                                 for c in row) for row in pixels)
    png = b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", pack(">IIBBBBB", W,H,8,6,0,0,0))
    (GAME/"assets"/name).write_bytes(png+chunk(b"IDAT", zlib.compress(raw,9))+chunk(b"IEND",b""))


def box(x,y,w,h,c):
    left, right = max(0,x), min(W,x+w)
    if left < right:
        for j in range(max(0,y), min(H,y+h)):
            pixels[j][left:right] = [c]*(right-left)


def dot(x,y,c):
    box(x,y,1,1,c)


def oval(x,y,a,b,c):
    for j in range(-b,b+1):
        d = int((a+.35)*sqrt(1-(j/(b+.35))**2))
        box(x-d,y+j,2*d+1,1,c)


def line(x,y,u,v,c):
    n = max(abs(x-u),abs(y-v),1)
    for i in range(n+1):
        dot(round(x+(u-x)*i/n),round(y+(v-y)*i/n),c)


def poly(c,*points):
    edges = list(zip(points,points[1:]+points[:1]))
    for j in range(min(y for x,y in points),max(y for x,y in points)):
        cuts = sorted(ceil(x+(u-x)*(j-y)/(v-y)) for (x,y),(u,v) in edges
                      if min(y,v)<=j<max(y,v))
        for a,b in zip(cuts[::2],cuts[1::2]):
            box(a,j,b-a,1,c)
    for a,b in edges:
        line(*a,*b,c)


def cells(chars):
    for j,row in enumerate(ROWS):
        for i,k in enumerate(row):
            if k in chars:
                yield i*32,j*32


def meadow():
    grass = "508658 639759 77a654 89b554 9abe59".split()
    for y in range(H):
        for x in range(W):
            light = sin(x/13+y/19)+cos(y/10-x/23)+sin(y/5+sin(x/6)*2)
            dot(x,y,grass[round(2.2+.60*light+r(-5,5)*.05)])
    for _ in range(5600):
        x,y = r(0,W),r(0,H)
        box(x,y,r(1,4),1,pick(grass[1:]))
        if r(0,4):
            continue
        box(x,y,4,1,"538354")
        for i in (0,2,3):
            line(x+i,y-1,x+i+i//2-1,y-r(1,3),pick(["b9d866","a7cd60","cdda69"]))
    for _ in range(90):
        x,y = r(0,W),r(0,H)
        petal = pick(["fff6c4","f9c552","ead9ff"])
        for i in range(r(3,7)):
            a,b = x+r(-6,6),y+r(-4,4)
            box(a,b,2,2,"40764c")
            box(a,b-1,2,1,petal)
            dot(a,b,"f69946")


def roads():
    mask = set()
    for x,y in cells("=b"):
        for i in range(-3,35):
            for j in range(-3,35):
                if x+i in range(W) and y+j in range(H) and (
                    (3<=i<29 and 0<=j<32 and x in (128,320)) or
                    (3<=j<29 and 0<=i<32 and y in (96,256))):
                    mask.add((x+i,y+j))
    for x,y in sorted(mask):
        if not all((x+i,y+j) in mask for i,j in ((1,0),(0,1),(-1,0),(0,-1))):
            oval(x,y,r(1,3),r(1,3),"968e55")
            oval(x,y,r(0,2),r(0,2),"bc9e63")
    for x,y in mask:
        dot(x,y,"b49362")
    for y in range(0,H,5):
        x = -r(1,10)
        while x<W:
            width = r(6,13)
            if (x+width//2,y+2) in mask:
                color = pick("e2c384 d7b880 dcbf8d cfa977 cba877".split())
                box(x,y+1,width-1,4,"96775b")
                box(x,y+1,width-1,3,color)
                box(x+1,y,width-3,4,color)
                box(x+1,y,width-4,1,"f2d69a")
                box(x+r(1,width-3),y+2,2,1,"c4a173")
                if not r(0,7):
                    line(x+2,y,x+4,y+3,"aa875e")
            x += width


def river():
    for y in range(H):
        for x in range(220,260):
            depth = abs(x-240+3*sin(y/13)+sin(y/4))
            dot(x,y,["2974a4","328ab1","40a6b7","62c5bc"][min(3,int(depth/5))])
    for _ in range(600):
        x,y = r(222,252),r(0,H)
        box(x,y,r(2,8),1,pick(["51b5c9","2a85af","75d2d1"]))
        if not r(0,5):
            box(x+3,y-1,3,1,"cbf6e4")
    for side in (-1,1):
        for y in range(0,H,2):
            x = 240+side*round(16+sin(y/9)*2+cos(y/4)+r(-1,1))
            for i,c in enumerate(["a9f3db","4aaca9","325665","705747","a47951","b7955b","557744","9cc255","6ea24d"]):
                box(x+side*(i-3),y,1,2,c)
            for d in range(6, 22-abs(x-240)):
                box(x+side*d,y,1,2,"6ea24d")
            if not r(0,4):
                box(x-side*4,y,r(2,4),1,"edffed")
                for k in range(4):
                    line(x,y,x+r(-3,3),y-r(2,6),pick(["426e4a","d2df71","9ac14f"]))
            if not r(0,12):
                a = x-side*4
                oval(a,y,3,2,"285b74")
                oval(a,y-1,2,1,"788e83")
                box(a-2,y-2,3,1,"c3c4a0")
                box(a-2,y+2,5,1,"d4fff6")


def bridge(y):
    box(217,y+1,46,31,"373c49")
    for x in range(218,262,4):
        box(x,y+2,3,26,pick(["bb7846","a46340","cf8e50"]))
        box(x,y+3,1,24,"e5ac65")
        box(x+2,y+r(5,16),1,6,"875037")
        for j in (6,24):
            dot(x+1,y+j,"523c36")
    for j in (y+1,y+26):
        box(216,j,48,4,"482e32")
        box(216,j,48,2,"ad6538")
        box(216,j,48,1,"fac278")
        for x in (216,230,244,258):
            box(x,j-3,6,9,"3c3136")
            box(x+1,j-2,4,7,"965334")
            box(x+1,j,1,4,"d68a49")
            box(x,j-3,6,3,"e7b467")
            box(x+1,j-2,3,1,"986039")
            box(x,j+2,6,1,"57606a")
            dot(x+1,j+2,"e6ecbd")


def elm(x,y):
    leaves = pick(["193f42 245947 32774a 579b46 8aba47 bfd857",
                   "173b42 205448 317650 449954 79b74b a6ce58"]).split()
    oval(x+2,y+12,13,4,"38694a")
    oval(x,y+11,8,3,"244b3e")
    poly("473735",(x-3,y),(x+3,y),(x+2,y+10),(x+6,y+12),(x-6,y+12),(x-3,y+9))
    box(x-2,y+5,2,7,"96603b")
    line(x-2,y+10,x-4,y+12,"d99755")
    line(x+1,y+8,x+5,y+4,"935b3c")
    oval(x,y,13,9,leaves[0])
    for i,j,size in [(0,3,6),(8,1,6),(-8,1,6),(6,-5,6),(-5,-5,7),(0,-9,6)]:
        a,b = x+i+r(-1,1),y+j+r(-1,1)
        size += r(-1,1) if abs(i)<7 else 0
        oval(a,b+1,size,size-1,leaves[0])
        for t in range(1,5):
            oval(a-t//3,b+2-t,size+1-t,size-t,leaves[t])
            for _ in range(9):
                u,v = a+r(t-size,size-t),b+2-t+r(-2,1)
                box(u,v,2,1,leaves[t+1 if v<b-t+2 else t])
        box(a-2,b-5,3,1,leaves[5])
        dot(a-3,b-4,leaves[5])
        for _ in range(7):
            u,v = a+r(-size+1,size-1),b+r(-4,0)
            box(u,v,2,1,leaves[3 if v>=b-1 else 5])
            dot(u-1,v+1,leaves[2 if v>=b-1 else 4])


def wall(x,y):
    oval(x+17,y+25,16,5,"47764b")
    box(x+1,y+6,30,20,"343745")
    for j in (20,14,8):
        for i in range(2,30,7):
            box(x+i,y+j,6,5,pick(["888982","74787b","9a9486"]))
            box(x+i,y+j,5,1,"cbc3a1")
            box(x+i+5,y+j+1,1,4,"545666")
            dot(x+i+1,y+j+3,"636674")
    for i in (0,11,22):
        box(x+i,y+3,10,9,"403d49")
        box(x+i+1,y+4,8,6,"99958b")
        box(x+i+1,y+4,8,3,"ddd0ad")
        box(x+i+1,y+4,8,1,"fff1c2")
        box(x+i+7,y+7,2,4,"636571")
    for _ in range(24):
        a,b = x+pick([2,26])+r(-2,3),y+r(15,26)
        box(a,b,3,2,"3a6147")
        box(a,b,2,1,"91af4f")


start(480,384)
meadow()
roads()
# Moss grows into broken paving near the shoulders.
for _ in range(420):
    if r(0,1):
        x,y = r(0,W),pick([99,124,259,284])+r(-2,2)
    else:
        x,y = pick([131,156,323,348])+r(-2,2),r(127,255)
    box(x,y,r(1,3),1,pick(["998957","b19e5c","8ca64c"]))
    if not r(0,3):
        box(x,y,3,1,"6b8b4e")
        line(x,y-1,x-1,y-2,"bcd462")
        dot(x+2,y-1,"a9bc55")
river()
for x,y in cells("b"):
    bridge(y)
for x,y in cells("#"):
    wall(x,y)
for x,y in cells("f"):
    elm(x+16,y+16)
assert all(all(row) for row in pixels)
save("ford.png")


# Sprites face right before the final mirror. All coordinates are local to a 32px cell.
ink, glint, gold, brass = "19162b","fffbe1","ffcd53","b66830"
steel = ["343652","606887","9badc5","dceaf2",glint]
blue = ["182958","194498","206ae0","40bfff","abf8ff"]
red = ["531633","971834","db2132","ff5542","ff9e67"]


def stamp(x,y,colors,*rows):
    for j,row in enumerate(rows):
        for i,key in enumerate(row):
            if key != ".":
                dot(x+i,y+j,colors[int(key)])


def horse(role, stride, dip, team):
    white = role == "elena"
    coat = (["524452","938493","cdbfba","f4e6cf","fffbe1"] if white else
            ["241d30","3d3041","66464a","9e6048","cc8654"] if role=="captain" else
            ["211f35","363044","514358","746073","978692"])
    y = 18+dip
    for i,x in enumerate([9,21,6,19]):
        foot = x+stride*(1 if i in (0,3) else -1)
        h = 25-int(foot>x)
        line(x,y,foot,h,ink)
        line(x+1,y,foot+1,h,coat[1 if i<2 else 3])
        box(foot,h,3,2,ink)
        box(foot,h,2,1,steel[2])
    poly(coat[1],(8,y-3),(4,y-3),(1,y),(1,y+6),(5,y+2))
    line(2,y,5,y-3,coat[3])
    oval(13,y,9,4,coat[1])
    oval(8,y,4,3,coat[2])
    box(6,y-2,4,1,coat[4])
    oval(20,y,4,4,coat[2])
    oval(21,y-1,2,2,coat[3])
    poly(team[0],(7,y-3),(19,y-3),(17,y+4),(9,y+5))
    box(9,y-2,8,6,team[2])
    box(9,y+3,8,1,gold)
    box(10,y,1,3,team[4])
    # Curved neck, tasselled bridle and chamfron
    stamp(18,y-9,coat+[ink,gold,team[2],glint],
          ".....3..3...", "...133333...", "..13224433..", ".1132262533.",
          ".1322262223.", "132322262223", "132232226665", "1322232.111.",
          "022223..035.", ".6622.......", "..766.......", "..77........")
    if role!="elena":
        stamp(18,y-3,steel+[gold,team[2]],"..223.","123432","012332","60122.","5601..",".56...")
        box(24,y-8,3,1,steel[3])
    line(17,y-4,25,y-2,brass)


def head(role,x,y,t,hurt):
    skin = [ink,"b95740","f39a5a","ffce88","fff4be"]
    oval(x,y,5,5,ink)
    stamp(x-4,y-2,skin,".22233333","122333343","122333033","122333033",
          ".112233332","..1123333","....1222")
    if hurt:
        box(x+1,y+1,3,1,ink)
        dot(x+2,y,skin[3])
    if role=="prince":
        stamp(x-6,y-6,["10183e","192a68","234095","386fc9","65bafa"],
              "..1..12.....","..12233222..",".1234443332.","1233322233221",
              ".12222122112","112211.11..1",".11101..1...","01100.......","..0.........")
        stamp(x-4,y-3,[brass,gold,glint],"1.1.2","01110",".00..")
    elif role=="elena":
        stamp(x-6,y-5,["6d353d","a85438","db823d","ffbf5b","ffe697"],
              "...233333..","..23444433.",".2333332233","12332221.23","1222211...2",
              "11221.1....","2121.......","211........")
        stamp(x-7,y-3,[steel[2],glint,gold,t[3]],".11.","1111","01211",".110","3.3.","..3.")
    elif role=="bow":
        stamp(x-7,y-5,t,"....2333332..","..2334443332.",".233322222232",
              ".232211100012","132210......1","12210........","22110........","12110........","110110.......")
    elif role=="axe":
        stamp(x-6,y-5,["402030","7d352d","ac5237"],"..1122222.","11221111221","01111111111")
        box(x-5,y-2,11,2,t[2])
        box(x-4,y-2,9,1,t[3])
        box(x,y+3,4,2,"68302b")
        box(x+2,y+2,3,1,"68302b")
    else:
        if role in ("captain","roland","lance"):
            poly(t[2],(x-1,y-3),(x-3,y-6),(x-8,y-6),(x-10,y-3),(x-6,y-4))
            box(x-7,y-6,4,1,t[4])
        metal = steel if role!="sword" else ["402339","67223a","aa2337","ec3843","ff9359"]
        stamp(x-5,y-5,metal,"...23332...",".12344332..","1234333322.",
              "12333332221","12222222222","01111000000","01110......",
              ".0120......","..01.......")
        box(x-4,y-1,10,1,gold if role in ("captain","roland") else t[3])
        if role in ("captain","lance","sword"):
            stamp(x-2,y+1,steel,".1233333",".1202021","..20202.","...111..")
            dot(x+2,y,t[4])
        if role=="captain":
            stamp(x+2,y-5,[gold,brass,glint],"2.2.2","10101","00000",".101.","..0..")


def weapon(role,x,y,action,t):
    if role=="fist":
        # Brass knuckle guards, one at the cheek and one extended on contact.
        guard = [ink,brass,gold,glint,steel[1]]
        for dx,dy in [(-8,1),[(0,-3),(-2,-4),(6,-1),(3,0)][action]]:
            line(x-3,y+1,x+dx,y+dy,steel[1])
            stamp(x+dx-2,y+dy-3,guard,".011110","0123232","4122221","4111110","044440.")
        return
    if role=="bow":
        a = x+4
        if action in (2,3):
            a -= 2
            y -= 2
        for i,c in enumerate([ink,brass,gold]):
            line(a+i-2,y-8,a+i+2,y-4,c)
            box(a+i+2,y-4,1,9,c)
            line(a+i+2,y+4,a+i-2,y+8,c)
        pull = x-(5 if action==1 else 1)
        for sign in (-1,1):
            line(pull,y,a-2,y+sign*8,glint)
        if action!=3:
            tip = a+7 if action==2 else a+6
            line(pull,y,tip,y,"ffe0a2")
            poly(steel[3],(tip-2,y-1),(tip,y),(tip-2,y+1))
        return
    spear = role in ("elena","captain","lance")
    axe = role=="axe"
    dx,dy = [(4,-9),(0,-10),(7,-2) if axe else (10,-2),(7,2) if axe else (9,2)][action]
    if spear:
        dx,dy = [(5,-12),(2,-12),(11,-2),(11,0)][action]
    a,b = x+dx,y+dy
    u,v = (1,0) if dy<-5 else (0,1)
    if spear or axe:
        for i,c in enumerate([ink,"bd7038",gold]):
            line(x-dx//2+u*i,y-dy//2+v*i,a+u*i,b+v*i,c)
        if axe:
            stamp(a-3,b-3,steel+[gold],"..23...4.",".12323344","012523334",
                  ".12223334","..01.1234",".......23")
        else:
            poly(steel[2],(a-u,b-v),(a+dx//4,b+dy//4),(a+3*u,b+3*v),(a-dx//5,b-dy//5))
            line(a+dx//4,b+dy//4,a+u,b+v,glint)
            box(a-dx//5,b-dy//5,3,2,t[2])
    else:
        for i,c in enumerate([steel[1],steel[3],glint]):
            line(x+u*i,y+v*i,a+u*i,b+v*i,c)
        line(x-2*u,y-2*v,x+4*u,y+4*v,gold)
    box(x,y,3,3,ink)
    box(x,y,2,2,steel[2])


def sprite(role,f):
    start(32,32)
    mounted = role in ("elena","roland","captain")
    t = blue if role in ("prince","elena","roland") else red
    hurt = f>=10
    action = [0]*6+[1,2,3,0,3,0]
    stride = [0,0,2,0,-2,0,0,1,2,0,-1,0][f]
    dip = [0,1,0,1,0,1,0,0,1,0,2,1][f]
    shift = [0,0,0,0,0,0,-1,2,2,1,-3,-1][f]
    x = (13 if mounted else 14)+shift
    y = (7 if mounted else 9)+dip
    if mounted:
        horse(role,stride,dip,t)
    else:
        for sign in (-1,1):
            foot = x+sign*(3+stride)
            h = 25-(stride*sign>0)
            box(foot-2,20,4,h-18,ink)
            box(foot-1,h-3,3,3,steel[1])
            box(foot-1,h-3,3,1,steel[3])
            box(foot-1,h,4,2,ink)
    trail = 2 if stride else 0
    end = y+(12 if mounted else 14)
    poly(t[0],(x,y+3),(x-6,y+3),(x-11,end-trail),(x-3,end),(x+1,y+7))
    poly(t[2],(x-4,y+4),(x-6,y+4),(x-11,end-1-trail),(x-6,end-2),(x-2,y+6))
    line(x-6,y+5,x-9,end-3-trail,t[3])
    line(x-10,end-1-trail,x-6,end-1,gold)
    if role=="elena":
        poly("d87640",(x-4,y-2),(x-9,y),(x-12,y+6),(x-8,y+5))
        line(x-9,y+1,x-11,y+5,"ffd87b")
    if role=="bow":
        for i in (0,2):
            line(x-8+i,y+2,x-4+i,y+10,brass)
            box(x-9+i,y+1,2,3,glint)
    armor = steel if mounted else t
    stamp(x-4,y+4,armor,".1233332.","122334432","112233332","011222221","011122211",
          "000000000","122222221","233211232")
    box(x-4,y+9,9,1,ink)
    box(x,y+9,2,1,gold)
    if mounted:
        box(x-2,y+10,4,5,ink)
        box(x-1,y+10,3,3,steel[2])
        box(x-1,y+13,4,1,gold)
    box(x-5,y+4,10,2,t[2])
    box(x-4,y+4,8,1,t[4])
    head(role,x,y,t,hurt)
    stamp(x-6,y+5,armor,".2332.","234432","123332","011110")
    dot(x-2,y+6,gold)
    if role in ("sword","captain","prince","roland"):
        stamp(x-6,y+8,[ink,t[1],t[2],t[3],gold if role!="sword" else steel[3]],
              ".4444.","433224","432124","422114",".4114.","..44..")
    hand, height = x+5,y+7
    if f in (7,8):
        hand = min(hand,17 if role in ("elena","lance","captain") else 19)
        if mounted:
            height = 9 if f==7 else 10
            hand = 17
        elif role=="bow":
            hand = 21
    if hurt:
        hand, height = x+4,y+8
    weapon(role,hand,height,0 if hurt else action[f],t)
    if f==10:
        # Recoil, with a warm rim light and two impact flecks.
        for row in pixels:
            for i,c in enumerate(row):
                if c and c!=ink:
                    row[i] = "".join(f"{(int(c[k:k+2],16)+light)//2:02x}"
                                     for k,light in zip((0,2,4),(255,157,119)))
        line(23,5,26,2,glint)
        line(25,8,29,7,gold)
    result = [[None]*32 for _ in range(32)]
    for j in range(28):
        for i in range(32):
            c = pixels[j][i]
            if c is None and any(pixels[v][u] for u,v in ((i-1,j),(i+1,j),(i,j+1),(i,j-1))
                                 if 0<=u<32 and 0<=v<32):
                c = ink
            if j in (25,26,27) and 5+abs(j-26)*3<=i<=26-abs(j-26)*3 and not c:
                c = "16182a88"
            result[j][i if t is blue else 31-i] = c
    return result


roles = "prince roland elena axe lance bow sword captain fist".split()
frames = [[sprite(role,f) for f in range(12)] for role in roles]
assert len({str(row[0]) for row in frames}) == len(roles)
for row in frames:
    assert len({str(row[f]) for f in (0,1,2,4,6,7,8,10,11)}) == 9
    assert all(not any(scan) for frame in row for scan in frame[28:])
start(32*12,32*len(roles))
for j,row in enumerate(frames):
    for i,frame in enumerate(row):
        for k,scan in enumerate(frame):
            pixels[j*32+k][i*32:i*32+32] = scan
save("army.png")
