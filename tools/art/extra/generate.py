"""Rebuild with Python 3.12 and Pillow 13.0.0. Original project drawing primitives only."""
from pathlib import Path
from math import sin, cos, pi
from random import Random
import sys
from PIL import Image, ImageColor

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[2] / 'game/assets/extra'
sys.path.insert(0, str(HERE.parent / 'atlas_world'))
import bake as p
import riders

# Floor, path, masonry, foliage, water, heraldry, sky, horizon, shadow, terrain style
REGIONS = [
    ('vengeance','926747 d8a455 573641 8a5833 456285 b82933 5a2f50 ffad56 40243b',1),
    ('evidence','756480 b79a79 504261 368879 345481 536abe 1c234c f89c71 2e284c',2),
    ('tomb','506670 8a918e 353853 399673 2a4d79 62f5d4 181c42 67d2c1 18243b',3),
    ('village','87a253 dbb574 995b40 54873f 398994 c44843 507a9d ffd6a1 493b4b',6),
    ('ward','748680 b4aa88 455961 558873 306777 278672 21314b a3c9bc 233641',0),
    ('workshop','63516a 9c715a 46384a 669584 3b5e80 4de5ff 251f46 fc9b52 291d36',0),
    ('summit','bfdae6 919db7 44527b 378898 326c99 975042 375384 f4cbca 394367',4),
    ('convoy','a5a058 dba267 84563f 608449 2b8298 4169a8 598dc1 f7d477 514355',1),
    ('woodland','508461 9eb665 345947 7bb644 217481 d5e75b 1c475c c7f49a 173d41',1),
    ('crossing','719062 d7a678 70556a 467456 297b98 944f42 635888 ffb784 433853',3),
    ('blizzard','98b5d5 d5edf9 4e6992 3b7398 265995 a43659 19376d a9f0ff 213562',4),
    ('harbor','bd995b 99643f 6e4656 408561 127f99 f9bc58 394d82 ff8b62 342f54',5),
    ('siege','847366 b6926d 605561 567049 3d7183 9b333f 432d42 da815a 352634',3),
    ('relic','61788a 90aeb4 404561 3f8c86 345287 97e5fa 1e204d 9a8ada 232341',2),
]
box,oval,tone = p.rect,p.oval,p.tone
cream,gold,ink = p.LIGHT,p.GOLD,p.INK


def gear(x,y,size,accent):
    for a in range(12):
        t = a*pi/6
        u,v = x+round(cos(t)*size),y+round(sin(t)*size)
        p.d.line((x,y,u,v),gold,max(size//4,2))
    for rad,c in [(size*4//5,ink),(size*2//3,'#c57540'),(size//2,ink),(size//4,accent)]:
        oval(x,y,rad,rad,c)


def crystal(x,y,h,c):
    w = max(2,h//3)
    p.d.polygon([(x-w,y),(x,y-h),(x+w,y),(x,y+h)],tone(c,.6),ink)
    p.d.polygon([(x-w+1,y),(x,y-h+2),(x,y+h-2)],c)
    p.d.line((x,y-h+1,x+w-1,y),cream)


def roof(x,y,w,c):
    box(x-w,y,w*2,18,'#643545')
    for j in range(4):
        a = x-w+1+j*w//2
        box(a,y+2,w//2-2,10,ink)
        box(a+1,y+4,max(1,w//2-4),6,cream)
    for j in range(6):
        a = w+4-j*2
        box(x-a,y-2*j,2*a,2,tone(c,.72))
        box(x-a,y-2*j,2*a,1,tone(c,1.28))


def obstruction(v):
    p.bricks(0,0,32,32,p.stone)
    box(0,29,32,3,ink)
    if name=='vengeance':
        for x in range(0,32,6):
            p.d.polygon([(x,29),(x,r(5,8)),(x+2,0),(x+5,7),(x+5,29)],'#98614a',ink)
        box(0,20,32,3,'#553345')
        p.banner(16,4,7,21)
    elif name=='evidence':
        p.arch(16,13,12,16)
        for x in (10,15,20):
            box(x,10,4,14,gold)
        box(8,17,16,2,ink)
        if v%2:
            p.banner(7,6,4,18)
    elif name=='tomb':
        for x in (4,27):
            p.d.line((x,26,16,19,x,2),cream,3)
        crystal(16,15,12,p.cloth)
    elif name in ('village','summit'):
        roof(16,12,12,'#cc5643' if name=='village' else '#accfe6')
        box(12,19,8,11,ink)
        if name=='summit':
            box(1,10,30,3,'#f4ffff')
        else:
            oval(26,15,3,4,'#fc4f38')
            box(25,14,2,3,gold)
    elif name=='ward':
        p.arch(16,13,11,16,True)
        box(10,8,13,14,'#e1ded1')
        box(14,9,5,12,p.cloth)
        box(11,13,11,4,p.cloth)
    elif name=='workshop':
        gear(12,13,12,p.cloth)
        gear(24,22,7,p.cloth)
    elif name in ('convoy','harbor'):
        for x,y in ((1,12),(15,12),(8,0)):
            box(x,y,15,16,ink)
            box(x+1,y+1,13,14,'#a7673e')
            p.d.line((x+1,y+1,x+13,y+14),gold,2)
            p.d.line((x+1,y+14,x+13,y+1),gold,2)
        if name=='harbor':
            box(0,2,32,6,'#196775')
            for x in range(0,32,8):
                box(x,2,4,6,cream)
    elif name=='woodland':
        for x in (4,12,21,28):
            p.d.line((x,0,x-3,15,x+2,27),ink,6)
            p.d.line((x,0,x-3,15,x+2,27),'#945842',3)
        for _ in range(18):
            oval(r(0,31),r(0,10),5,3,tone(p.leaf,r(6,13)/10))
        for _ in range(8):
            box(r(1,30),r(8,24),2,1,cream)
    elif name=='crossing':
        for x in (4,14,24):
            box(x,0,5,29,'#784639')
            box(x,1,1,27,'#d19e68')
        for y in (6,21):
            box(0,y,32,5,ink)
            box(0,y,32,2,'#ca9a69')
    elif name=='blizzard':
        for x in (5,14,23):
            h = r(1,10)
            p.d.polygon([(x-6,27),(x,h),(x+8,27)],'#82a6d2',ink)
            p.d.line((x-5,26,x,h,x+1,16),'#edfaff',2)
    elif name=='siege':
        box(0,0,32,6,ink)
        for x in range(0,32,8):
            box(x,r(0,4),6,7,p.stone)
        p.d.line((14,2,11,13,19,17,10,30),ink,3)
        if v%3==0:
            p.flame(18,25,4)
    else:
        p.d.ellipse((3,2,29,28),outline=p.cloth,width=2)
        for j in range(4):
            crystal(16+int(10*cos(j*pi/2)),15+int(10*sin(j*pi/2)),4,cream)


def tiles(sheet,idx):
    for row in range(4):
        for v in range(16):
            if row==0:
                p.ground(v%4)
                if v>=8:
                    obstruction(v)
                elif v>=4:
                    oval(16,26,14,5,tone(p.floor,.52))
                    if p.theme==4:
                        p.pine(10,27,25)
                        p.pine(22,28,28)
                    else:
                        p.elm(10,25,10)
                        p.elm(21,28,11)
            elif row==2:
                p.river(v)
            else:
                p.path(v,row==3)
                if row==1 and name in ('workshop','tomb','relic'):
                    p.d.polygon([(16,10),(22,16),(16,22),(10,16)],outline=p.cloth)
            sheet.paste(p.img,(32*v,32*(idx*4+row)))


def sky():
    p.start(320,180,sky_top)
    a,b = ImageColor.getrgb(sky_top),ImageColor.getrgb(horizon)
    for j in range(21):
        box(0,j*6,320,6,tuple((u*(20-j)+v*j)//20 for u,v in zip(a,b)))
    if name in ('tomb','relic'):
        for _ in range(230):
            box(r(0,319),r(1,110),1,1,cream)
    else:
        oval(207,49,21,21,cream)
        for _ in range(39):
            box(r(-11,319),r(13,91),r(9,43),1,horizon)
    for x in range(-20,360,32):
        y = r(28,61) if p.theme==4 else r(54,87)
        p.d.polygon([(x-49,121),(x,y),(x+57,121)],tone(horizon,.68))
        if p.theme==4:
            p.d.polygon([(x-16,y+20),(x,y),(x+20,y+20),(x+1,y+10),(x+4,y+19)],'#e4f4ff')


def wagon(x,y):
    box(x-21,y-18,42,17,ink)
    for j in range(3):
        box(x-20,y-16+j*5,40,3,'#b76c3e')
    oval(x,y-20,20,14,cream)
    box(x-20,y-21,41,5,cream)
    oval(x-10,y-21,9,10,shadow)
    box(x-19,y-22,19,7,shadow)
    for a in (x-12,x+12):
        for z,c in ((8,ink),(6,gold),(5,shadow),(2,cream)):
            oval(a,y,z,z,c)


def interior():
    p.bricks(0,0,320,124,p.stone,10)
    if name=='workshop':
        for x,y,h in [(50,43,30),(88,72,20),(259,64,44),(304,20,19)]:
            gear(x,y,h,p.cloth)
        for x in (7,124,196,312):
            box(x-4,0,8,122,ink)
            box(x-2,0,3,120,gold)
            box(x+1,0,1,120,p.cloth)
        oval(160,57,33,33,ink)
        p.d.ellipse((132,29,188,85),outline=p.cloth)
        crystal(160,57,22,p.cloth)
        for j in range(3):
            box(143-j*6,95+j*9,34+j*12,9,ink)
            box(143-j*6,95+j*9,34+j*12,2,gold)
        return
    for x in (43,160,277):
        p.arch(x,51,31,69)
        if name=='ward':
            box(x-21,42,43,46,'#729099')
            for u in (x-21,x,x+20):
                box(u,42,3,48,ink)
            box(x-21,62,42,3,ink)
            for u in (x-26,x+16):
                box(u,28,11,75,'#bbb7aa')
                box(u+2,28,2,73,'#738389')
        else:
            for y in range(39,119,14):
                for u in range(x-23,x+23,5):
                    box(u,y,4,11,pick(['#ad4851','#5276a1','#ab7440','#4f937c']))
                    box(u,y+2,4,1,gold)
                box(x-26,y+11,53,2,'#7c4a3b')
    if name=='ward':
        box(142,43,36,38,'#f3e6d3')
        box(158,48,4,29,p.cloth)
        p.d.polygon([(160,62),(146,56),(145,49),(155,52)],p.cloth)
        p.d.polygon([(160,62),(174,56),(175,49),(165,52)],p.cloth)
        p.d.line((148,66,160,72,172,66),p.cloth,3)
        oval(160,48,3,3,gold)
        for x in (15,249):
            box(x,95,56,15,'#adbab9')
            box(x+3,100,50,7,'#688087')
            for a in (x,x+52):
                box(a,86,3,37,shadow)
    else:
        box(118,93,84,28,shadow)
        p.d.polygon([(129,92),(149,69),(173,69),(191,92)],cream)
        for j in range(4):
            box(146-j*2,72+4*j,22+j,1,'#a37548')
        oval(172,87,4,4,'#bf3444')
        for x in (91,228):
            p.banner(x,12,14,56)
            p.flame(x,94,6)


def outskirts():
    if name=='vengeance':
        for x in range(0,320,6):
            y = r(86,106)
            p.d.line((x,y,x+6,y-21),shadow)
            oval(x,y,3,3,shadow)
            box(x-3,y+3,7,31,shadow)
        for x,h in [(36,28),(148,13),(266,38)]:
            box(x-1,h,3,123-h,ink)
            p.banner(x,h,16,52)
            p.d.line((x-10,h+20,x+10,h+37),cream,2)
            p.d.line((x+10,h+20,x-10,h+37),cream,2)
    elif name=='village':
        box(0,105,320,18,'#9b8658')
        for x in (12,43,276,302):
            p.elm(x,109,30)
        for x in (87,233):
            roof(x,89,29,'#99433d')
        for x in (125,192):
            box(x,49,6,75,'#852f29')
            oval(x+3,68,7,9,'#e12c2f')
            box(x+1,62,3,10,gold)
        box(113,46,96,6,shadow)
        box(119,54,83,4,'#c24a37')
        for _ in range(110):
            box(r(0,319),r(14,121),2,1,'#ffbdbe')
    elif name in ('tomb','relic'):
        if name=='tomb':
            for x,s in ((140,-1),(180,1)):
                p.d.line((x,101,x+37*s,70,x+53*s,27,x+36*s,45,x+20*s,49),shadow,10)
                for j in range(4):
                    a = x+s*(36+5*j)
                    p.d.line((a,68-j*9,a+s*16,57-j*11),cream,3)
            p.d.polygon([(123,60),(160,38),(197,60),(175,91),(169,112),(151,112),(145,91)],'#b2d5c5',shadow)
            for x in (142,178):
                oval(x,68,9,6,shadow)
                crystal(x,68,5,p.cloth)
            for x in (155,165):
                box(x,95,3,9,shadow)
        else:
            for radius in (42,36,23):
                p.d.ellipse((160-radius,58-radius,160+radius,58+radius),outline=p.cloth,width=2)
            for j in range(7):
                crystal(160+int(cos(j*2*pi/7)*42),58+int(sin(j*2*pi/7)*42),6,cream)
            crystal(160,58,18,p.cloth)
        for x in (17,66,254,303):
            y = r(39,76)
            p.bricks(x-8,y,16,122-y,p.stone)
            crystal(x,y-13,11,p.cloth)
    elif name in ('summit','blizzard'):
        for x in range(0,330,10):
            if name=='summit':
                p.pine(x,119,r(24,65))
            else:
                y = r(43,110)
                p.d.polygon([(x-12,125),(x,y),(x+15,125)],shadow)
                p.d.polygon([(x-11,124),(x,y),(x+1,118)],'#acc9f9')
        if name=='summit':
            p.bricks(111,93,98,30,p.stone)
            roof(160,87,49,'#bfe3ff')
            box(152,96,16,27,shadow)
            for x in (111,209):
                p.flame(x,111,6)
        for _ in range(310):
            x,y = r(0,319),r(0,120)
            p.d.line((x,y,x+(4 if name=='blizzard' else 1),y-1),'#f3ffff')
    elif name=='convoy':
        for x in range(0,320,16):
            p.elm(x,103,r(10,21))
        for x in (45,137,211,281):
            wagon(x,111)
        for x in (60,240):
            box(x,46,2,67,shadow)
            p.banner(x,46,9,32)
    elif name=='woodland':
        for x in range(0,336,12):
            p.elm(x,121,r(18,45))
        for x in (15,64,244,310):
            p.d.line((x-12,124,x+6,73,x-5,0),shadow,24)
            p.d.line((x-13,118,x+1,73,x-9,0),'#625039',4)
            for _ in range(14):
                a = x+r(-45,45)
                p.d.line((x,59,a,17),shadow,5)
                oval(a,r(0,18),24,17,pick(['#32704b',shadow,'#538949']))
        for _ in range(130):
            box(r(0,319),r(25,120),2,1,cream)
    elif name in ('crossing','harbor'):
        box(0,88,320,36,p.water)
        for _ in range(298):
            box(r(0,319),r(89,123),r(1,12),1,pick([horizon,'#6ccbc7','#306f90']))
        if name=='crossing':
            for x in range(0,320,56):
                box(x,68,8,40,shadow)
                p.d.line((x,93,x+24,73),shadow,4)
                p.d.line((x,93,x-24,73),shadow,4)
                box(x,52,4,16,shadow)
            for y in (55,66,71):
                box(0,y,320,4,shadow)
                box(0,y,320,1,gold)
            for x in (4,309):
                p.elm(x,121,39)
        else:
            p.ship(75,109,74)
            p.ship(250,101,60)
            box(150,39,20,63,cream)
            box(150,60,20,14,'#c43b47')
            box(146,34,28,6,shadow)
            box(153,20,14,14,gold)
            p.d.polygon([(146,20),(160,9),(174,20)],shadow)
            for x in (8,309):
                box(x,34,6,92,shadow)
                for y in (46,50,54):
                    box(x-1,y,8,2,gold)
    else:
        p.bricks(0,79,320,45,p.stone)
        for x in range(0,320,9):
            box(x,r(70,78),6,10,p.stone)
        for x in (26,122,198,295):
            y = r(40,62)
            p.bricks(x-15,y,30,123-y,p.stone)
            p.arch(x,y+16,10,16)
            p.d.line((x,y,x-9,y+13,x+6,y+25,x-4,y+39),ink,3)
        for x in (9,54,155,269,304):
            p.flame(x,118,r(7,11))


def duel():
    sky()
    if name in ('evidence','workshop','ward'):
        interior()
    else:
        outskirts()
    base = p.floor if p.theme==4 else p.road
    box(0,123,320,57,base)
    if name in ('ward','evidence','workshop','relic','tomb','harbor','crossing','siege'):
        for y in (123,131,142,157,177):
            box(0,y,320,2,shadow)
            box(0,y+2,320,1,tone(base,1.32))
        for x in range(-20,370,36):
            p.d.line((x,123,x+(x-160)//3,179),tone(base,.65))
    for _ in range(275):
        box(r(0,319),r(125,179),r(1,9),1,tone(base,pick([.82,1.16])))
    if name in ('woodland','village','convoy','vengeance'):
        for _ in range(230):
            x,y = r(0,319),r(168,186)
            p.d.line((x,y,x+r(-5,5),y-r(4,10)),shadow,2)
    p.img.resize((640,360),Image.Resampling.NEAREST).save(OUT/(name+'.png'))


if __name__=='__main__':
    sheet = Image.new('RGB',(512,128*len(REGIONS)))
    for idx,(name,palette,p.theme) in enumerate(REGIONS):
        p.rng = Random(901+idx)
        r,pick = p.r,p.choice = p.rng.randint,p.rng.choice
        p.floor,p.road,p.stone,p.leaf,p.water,p.cloth,sky_top,horizon,shadow = [
            '#'+item for item in palette.split()]
        tiles(sheet,idx)
        duel()
    sheet.save(OUT/'terrain.png')
    riders.build().save(OUT/'riders.png')
