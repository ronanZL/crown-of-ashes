"""Original 96 x 112 pixel busts. Python 3.12 and Pillow 13."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageColor

OUT = Path(__file__).resolve().parents[3] / 'game/assets/portraits'
# Roster order. Hair, uniform, trim, eyes, skin, face, hair cut, garment.
CAST = """
386ed1 2753a6 f6c055 287cd4 1 lad swept royal
776363 416599 fabd54 5d819d 2 veteran swept plate
f5ab4f 487ccc fce694 39a393 0 girl braid knight
b94f29 355695 c67b3c 77422a 3 wide spikes smith
e85e28 1a755d f5bd61 1e8b69 2 girl tail hunter
e28b40 365f96 ffc45e 4176a0 1 long swept knight
94513b 247785 97fcea 2b7e99 0 lad mop scholar
df91b5 6a47a3 ffd272 8d4eac 0 woman waves scholar
733f3d 52688b f3b754 754026 2 wide crop heavy
ffda88 e4e4f4 50dec6 4da699 0 girl long veil
814458 403b6b ea4952 b36a46 2 sly fringe thief
f48a36 397b76 ffc265 418c65 1 boy spikes smith
c13c46 506ab7 f6b960 6455ad 1 girl tail knight
4e2c34 b44239 ffda83 9d4a34 4 wide crop fighter
f5c15e 465893 fff1af 5887b3 1 long waves knight
ad483d 298785 fbe280 428e6c 2 woman braid hunter
43234f d33a61 ffd679 a65799 3 woman waves dancer
5b94ed dfdcff f7c95c 3376cf 0 child curls royal
87d5ad 308866 d7fc80 3a9368 2 girl long leaf
c0a99a 544164 f6b549 60788a 2 elder swept heavy
ffd075 ba354e fbd775 9b393f 1 girl waves scale
67443b 64788c f99950 72513e 3 veteran crop heavy
662769 395b96 87f4fb 4b8db1 1 woman bob veil
adbacb 9f3043 e8c096 8d4250 2 long spikes wrap
33304c 54496a f74b58 b83b56 2 veteran swept scale
80deda 5367ba f6db94 b04d7c 0 girl long leaf
c8c3ce 396370 f5c978 626a80 2 elder bun wrap
b89bdf 513665 bbed8c 79a652 0 woman curls scholar
d9e4ff 417288 60ffff 21baca 5 doll bob machine
d1dcea 407593 f6be60 496695 2 elder mop fur
f57b63 357dc0 fff5a7 3497a1 1 girl tail knight
7b4633 347a5f f7cb4e 599249 1 lad spikes wrap
b63747 72455e ffc477 bd6940 3 woman tail merc
654785 392958 e779ee 9f65c7 0 sly fringe thief
""".strip().splitlines()

INK = '#19162e'
GOLD = '#efad49'
LIGHT = '#fff2b1'
WHITE = '#fff8f1'
LIP = '#813c49'
SKIN = ['#ffdbb9','#ffce9b','#efb180','#d28a5f','#ae684c','#f6e8e4']
SILVER = '#afcbe2'
MOODS = ('neutral','tense','smile','grief','angry','resolve')


def mix(c,b,t):
    a = ImageColor.getrgb(c) if isinstance(c,str) else c
    b = ImageColor.getrgb(b) if isinstance(b,str) else b
    return tuple(round(i*(1-t)+j*t) for i,j in zip(a,b))


def dark(c):
    return mix(c,INK,.49)


def lit(c):
    return mix(c,WHITE,.46)


def poly(c,*p,edge=None):
    d.polygon(p,fill=c,outline=edge)


def line(c,*p,w=1):
    d.line(p,c,width=w,joint='curve')


def box(c,x,y,w,h):
    d.rectangle((x,y,x+w-1,y+h-1),c)


def oval(c,x,y,w,h,edge=None):
    d.ellipse((x-w,y-h,x+w,y+h),fill=c,outline=edge)


def gem(x,y,w,h,c):
    poly(GOLD,x-w-2,y,x,y-h-2,x+w+2,y,x,y+h+2,edge=INK)
    poly(dark(c),x-w,y,x,y-h,x+w,y,x,y+h)
    poly(c,x-w,y,x,y-h,x+w,y,x,y+2)
    line(lit(c),x-w+1,y,x,y-h+1,w=2)
    box(WHITE,x-1,y-h+2,2,2)


def feather(x,y,u,v,c):
    k = 1 if u < x else -1
    poly(dark(c),x,y,u+k*2,v+9,u,v,u+k*10,v+8,x+3*k,y-12,x,y,edge=INK)
    poly(c,x,y-3,u+k*3,v+9,u+k*2,v+4,u+k*8,v+9,x+3*k,y-12)
    line(lit(c),x,y,u+k*3,v+6)
    for j in (8,14,20):
        if y-v>j+4:
            a = x+(u-x)*j//(y-v)
            line(dark(c),a,y-j,a+4*k,y-j+1)


def braid(x,y,side):
    for j in range(7):
        a,b = x+side*j,y+5*j
        oval(hs,a,b,5,5,INK)
        line(hair,a-3,b-2,a+2,b+2,w=3)
        line(hl,a+3,b-2,a,b+1,w=2)
    gem(a,b+5,3,3,trim)
    poly(hair,a,b+9,a-4,b+16,a+4,b+13,edge=INK)


def back():
    if cut in ('long','waves','curls','braid','bob'):
        stop = 64 if cut=='bob' else 103
        poly(hs,25,33,65,29,72,stop-20,80,stop,54,stop-6,24,stop,10,stop-5,18,stop-23)
        for x in (20,26,62,68):
            line(dark(hs),x,39,x-4,stop-13,x+2,stop-5,w=3)
        if cut in ('waves','curls'):
            for x in (22,68):
                for j in range(4):
                    a,b = x+(-1)**j*3,43+j*10
                    oval(hs,a,b,8,10)
                    d.arc((a-8,b-10,a+8,b+10),85,225,hair,width=3)
    if cut=='tail':
        # Long cavalry ponytail, short hunter's knot and low mercenary tie.
        x,y = {5:(24,34),13:(28,19),31:(22,25),33:(23,44)}[i]
        h = {5:28,13:59,31:48,33:51}[i]
        poly(hs,x+8,y+9,x-3,y-6,9,y,5,y+18,8,y+h-11,3,y+h,14,y+h-4,19,y+h-13,21,y+15)
        poly(hair,x,y+1,12,y+2,7,y+14,10,y+h-12,8,y+h-5,15,y+h-15,14,y+15)
        line(hl,9,y+23,9,y+13,14,y+5,x,y+2,w=2)
        line(trim,x-6,y-1,x-8,y+10,w=5)
    if i in (10,23):
        poly(dark(cloth),20,28,44,9,69,22,85,91,12,95)
        line(cloth,26,32,17,77,13,89,w=5)
    if i in (11,34):
        poly(dark(cloth),18,75,14,45,19,22,37,8,51,6,68,19,77,43,74,78)
    if cut=='bun':
        oval(hs,35,13,13,10,INK)
        oval(hair,32,11,9,6)
        line(hl,25,13,31,7,37,8,w=2)
        line(GOLD,17,9,49,18,w=2)
        box(trim,25,17,20,4)
    if i in (8,28):
        oval(dark(cloth),47,28,43,10,INK)
    if i in (5,16):
        for x in (9,15,21):
            line('#7f4331',x,50,x+9,88,w=2)
            feather(x+2,62,x-4,41,WHITE if i==5 else '#ed5344')
    if i in (4,12,32,33):
        line(INK,18,51,36,96,w=8)
        line('#844441',18,51,36,96,w=5)
        for j in range(4):
            line(trim,15+j*2,54+j*5,21+j*2,51+j*5)
        line(GOLD,11,77,42,64,w=4)
        gem(17,50,3,3,trim)


def body():
    w = {'wide':45,'elder':44,'veteran':44,'girl':35,'child':30,'boy':33,
         'lad':36,'sly':34,'woman':37,'long':40,'doll':32}[face]
    a,b = 47-w,47+w
    poly(cs,a,112,a+3,87,16,77,36,69,56,68,b-7,80,b,112)
    poly(cloth,a+9,112,17,83,39,69,66,76,b-8,88,b-3,112)
    poly(cs,24,85,38,96,42,112,25,112)
    poly(cs,68,84,72,107,83,111,71,112)
    box(INK,34,52,25,21)
    poly(shadow,35,52,57,55,58,70,65,75,53,92,28,75,35,68)
    poly(skin,52,64,57,60,57,71,61,75,53,85,45,77)
    line(INK,27,73,53,93,68,73,w=3)
    line(trim,27,71,53,91,68,72,w=2)
    if outfit in ('knight','plate','heavy','scale','royal','machine','merc'):
        # Breastplate, gorget and overlapping spaulders.
        metal = SILVER if i in (2,3,6,13,15,31) else cloth
        poly(dark(metal),27,84,54,94,75,82,83,112,29,112,edge=INK)
        poly(metal,31,91,52,100,71,91,68,110,46,107)
        line(lit(metal),32,94,52,101,69,94,w=2)
        for s in (-1,1):
            x = 47+s*min(w-11,29)
            if outfit=='merc' and s==1:
                continue
            y = 74 if outfit in ('plate','heavy') else 82
            oval(cs,x,100,11,19)
            for j in (2,1,0):
                u,v = x+s*2*j,y+j*9
                poly(dark(metal),u-13,v+12,u-9,v,u,v-6,u+11,v-2,u+14,v+11,u+4,v+16,edge=INK)
                poly(metal,u-12,v+9,u-8,v,u,v-5,u+9,v-2,u+11,v+6,u+3,v+10)
                line(lit(metal),u-11,v+5,u-7,v,u,v-4,u+8,v-2,w=2)
                line(trim,u-12,v+10,u+4,v+14,u+12,v+10,w=2)
                box(LIGHT,u-5,v,4,2)
                if j==0:
                    gem(u+1,v+5,3,4,trim)
        if outfit=='scale':
            for j in range(3):
                for x in range(28,73,10):
                    y = 94+7*j
                    poly(cs,x-5,y,x,y+8,x+5,y,edge=INK)
                    line(trim,x-4,y+1,x,y+6,x+4,y+1)
            for x in (9,77):
                poly(cloth,x-4,85,x-3,65,x+11,83,edge=INK)
                line(trim,x-3,68,x+8,81,w=2)
        if outfit in ('heavy','plate'):
            poly(cs,28,66,48,78,67,66,68,83,51,95,28,81,edge=INK)
            line(trim,28,67,48,80,66,67,w=3)
            for x in (35,41,57,63):
                oval(GOLD,x,80+min(x-35,63-x),2,2,INK)
        if outfit=='royal':
            poly(cloth,9,76,34,67,47,82,36,90,17,99,4,111,edge=INK)
            line(trim,10,79,33,71,41,82,16,96,w=2)
            gem(33,81,6,8,'#dc3d5f')
            for j in (0,4):
                line(GOLD,35,85+j,50,94+j,64,90+j,75,82+j)
        if outfit=='machine':
            for x in (39,45,51,57):
                box(INK,x,66,4,17)
                box(trim,x,70,2,11)
            oval(INK,51,95,12,12,GOLD)
            gem(51,95,6,9,trim)
    elif outfit in ('scholar','veil','leaf','dancer'):
        for s in (-1,1):
            x = 48+s*(w-4)
            poly(cs,x,112,x-7*s,79,46+16*s,65,49+8*s,89,52,110)
            line(trim,x-6*s,111,x-10*s,83,46+16*s,67,49+8*s,89,52,108,w=2)
            line(lit(cloth),x-13*s,106,46+16*s,77,52,101,w=2)
        if outfit=='veil':
            line(GOLD,39,79,53,92,65,79,w=2)
            if i==10:
                box(GOLD,50,91,5,20)
                box(GOLD,44,96,17,4)
        if outfit=='leaf':
            for j in range(4):
                for s in (-1,1):
                    x,y = 49+s*(25-j*5),68+j*7
                    poly(cloth,x,y,x+10*s,y-5,x+6*s,y+10,x-6*s,y+11,edge=INK)
                    line(trim,x+7*s,y,x-4*s,y+9)
        if outfit=='dancer':
            for j in range(4):
                line(GOLD,26,76+j*4,52,88+j*5,70,76+j*4)
                for x in (32,43,62):
                    oval(LIGHT,x,78+j*4+min(x-32,62-x)//2,2,2,GOLD)
        gem(52,89,6,9,trim)
    elif outfit in ('smith','fighter'):
        poly(dark(trim),20,75,33,71,72,112,49,112,edge=INK)
        line(trim,23,76,61,112,w=5)
        if outfit=='smith':
            box('#754035',34,94,37,18)
            line('#ba683c',32,93,69,93,77,75,w=6)
            for x in (38,66):
                oval(GOLD,x,96,3,3,INK)
        else:
            for x in (15,80):
                for j in range(4):
                    line('#ffebc4',x-9,88+j*6,x+9,82+j*6,w=4)
            gem(50,94,8,8,GOLD)
    else:
        for j in range(3):
            line(cs,26,73+j*10,60,96+j*8,70,75+j*9,w=8)
            line(trim,26,72+j*10,60,95+j*8,70,74+j*9,w=2)
        if outfit=='hunter':
            line('#733638',71,78,31,112,w=10)
            line('#ba7242',71,76,31,110,w=6)
            gem(55,91,4,5,GOLD)
        if outfit=='thief' or i in (24,32):
            poly(cs,20,66,41,77,68,68,71,80,47,97,18,82,edge=INK)
            line(cloth,21,69,44,83,68,71,w=6)
            line(trim,23,78,48,90,63,83,w=2)
            gem(29,79,4,4,trim)
    if i in (2,5,20,25,30):
        fur = {2:'#e6d6b4',5:'#d49352',20:'#76647b',25:'#53415e',30:'#dce8fe'}[i]
        for s in (-1,1):
            for j in range(9):
                x,y = 47+s*(19+2*j),66+j*2
                poly(dark(fur),x-4,y+11,x-6*s,y-1,x+9*s,y-5,x+5*s,y+4,x+9*s,y+11,edge=INK)
                poly(fur,x-2*s,y+6,x-5*s,y,x+6*s,y-3,x+2*s,y+2,x+5*s,y+8)
                line(lit(fur),x-3*s,y+1,x+5*s,y-3)


def insignia():
    # Collar, cords, travel gear and personal tokens worn over the uniform.
    if i in (1,3,6,13,15,18,21,31):
        lining = {1:'#c43045',3:'#3465a7',6:'#7a3039',13:'#b33542',
                  15:'#4c57a3',18:'#ebe2ff',21:'#751e3c',31:'#edf6ff'}[i]
        poly(dark(lining),31,64,52,78,65,65,69,77,51,91,31,73,edge=INK)
        line(lining,32,66,52,80,65,68,w=5)
        line(trim,32,65,52,79,65,66)
        if i==13:
            poly(lining,34,68,25,70,7,88,31,82,46,110,56,88,edge=INK)
            line('#fa7a56',10,86,28,74,36,76,49,90,w=2)
            gem(34,78,4,4,GOLD)
        elif i==31:
            # Wax-sealed dispatch on a dark courier strap.
            line('#73394a',71,75,35,112,w=8)
            line(GOLD,74,77,38,112)
            poly('#fbdca3',36,96,55,89,60,101,41,108,edge=INK)
            line('#936044',37,96,51,99,55,90)
            oval('#b7213e',50,98,3,3,INK)
            box('#fc644b',49,96,2,1)
        elif i==15:
            for j in range(3):
                feather(45,90+j*5,16-j*4,72+j*5,GOLD)
        elif i==6:
            poly('#234675',9,79,33,80,35,98,24,110,11,100,edge=INK)
            line(GOLD,10,79,32,80,33,98,24,107,12,99,10,79,w=2)
            line(SILVER,14,94,18,90,27,90,31,94,w=2)
            line(SILVER,16,86,16,97,18,97,18,91)
            line(SILVER,27,86,27,97)
        else:
            gem(52,81,4,5,iris)
    if i in (7,8,10,23,28,34):
        line(cs,32,68,39,77,52,82,65,69,w=6)
        line(trim,32,68,41,78,51,81,65,69,w=2)
        if i==7:
            for x in (27,32):
                line('#673e38',x,92,x+3,112,w=6)
                line('#ffe9b3',x,92,x+3,112,w=4)
                box(GOLD,x-2,99,6,3)
            feather(30,103,15,73,WHITE)
        if i==8:
            for j in range(3):
                line(GOLD,19,88+j*5,35,98+j*4,48,90+j*4)
            gem(26,92,3,4,'#aa5bc6')
        if i==10:
            line(GOLD,23,68,28,76,50,90,72,75,73,65,w=3)
            for x in (28,34,40,60,66):
                oval(WHITE,x,77+min(x-28,66-x)//2,2,2,INK)
        if i==23:
            poly('#edecf4',16,77,27,61,35,75,48,88,32,86,edge=INK)
            line('#7492c0',21,76,34,82,25,69,33,79,w=2)
            gem(28,79,5,7,trim)
        if i in (28,34):
            for j in range(4):
                x = 19+j*6
                y = 81+j*5
                oval(INK,x,y,4,6,GOLD)
                box(trim,x-1,y-2,2,3)
            if i==28:
                for j in range(3):
                    line('#d4cebc',62,92+j*5,79,80+j*5,w=3)
    if i==12:
        poly('#ab5e38',16,77,28,70,37,81,32,95,11,91,edge=INK)
        line('#ffcf76',14,86,28,74,35,82,w=2)
        oval(GOLD,24,86,4,4,INK)
    if i==9:
        for x in (18,76):
            box(INK,x-7,82,16,11)
            for j in range(3):
                box(trim,x-6+5*j,83,3,9)
        poly(cloth,30,95,48,98,67,95,61,111,35,111,edge=INK)
        line(GOLD,34,99,49,102,63,99,w=2)
        box(GOLD,47,101,5,11)
    if i==22:
        for s in (-1,1):
            x = 47+32*s
            poly(SILVER,x-8,77,x+s*9,57,x+7,79,edge=INK)
            line(WHITE,x,74,x+s*7,62,w=2)
    if i==16:
        for j in range(5):
            oval(GOLD,53+j*4,83-j*2,3,4,INK)
    if i==26:
        for j in range(3):
            for s in (-1,1):
                x = 48+s*(24+j*4)
                gem(x,84+j*7,3,6,hair)
    if i==33:
        line('#472937',68,74,29,112,w=9)
        line('#bf7746',68,74,29,112,w=5)
        gem(53,89,5,5,GOLD)


def features():
    # Asymmetric three-quarter face. Lower lids, nose and jaw vary with age.
    young = face in ('child','boy','girl','lad','doll')
    mature = face in ('elder','veteran','wide')
    feminine = face in ('girl','woman','doll','child')
    w = 22 if mature else 17 if face=='child' else 19
    w += {5:1,8:-1,11:-1,14:1,17:1,19:-1,23:1,24:-1,26:-1,33:1}.get(i,0)
    chin = 68 if mature else 66 if face in ('woman','long','sly') else 63
    j = 10 if mature else 5 if not feminine else 3
    a,b = 48-w,48+w
    poly(shadow,a,30,44,18,b-5,25,b,39,b-1,52,54+j,chin-4,53,chin,
         48-j,chin-2,a+2,53,edge=INK)
    poly(skin,a+5,33,45,23,b-4,28,b-1,40,b-2,52,53+j,chin-5,
         53,chin-2,49-j,chin-4,a+7,51)
    poly(mix(skin,WHITE,.20),43,29,61,30,63,39,46,39)
    poly(mix(shadow,skin,.66),a+5,38,42,34,49,39,43,41,a+6,41)
    oval(shadow,a,47,5,7,INK)
    line(skin,a+2,52,a-2,49,a-3,44,a+1,44,w=2)
    line(dark(shadow),a,50,a+1,47,a-1,46)
    if i in (2,4,9,20,22,25,27,30):
        length = {2:4,4:5,9:2,20:10,22:4,25:2,27:11,30:15}[i]
        poly(hs,a+2,43,a+11,55,46,60,54,61,62,58,b-1,52,62,chin+length-4,
             55,chin+length,47,chin+length-2,43,chin+length,32,64,a+4,57)
        for x in (36,40,44,50,55,60):
            y = chin+length-abs(53-x)//2
            line(hair,x-2,60-abs(52-x)//3,x,y-3,w=2)
        if i in (2,20,27,30):
            line(hs,39,59,48,54,54,54,62,56,64,59,w=3)
            line(hair,40,58,48,54,53,54)
    if i in (22,24,25,33):
        u = 41 if i!=25 else 60
        line('#994c4b',u+4,29,u-4,51,w=2)
        line(lit(skin),u+5,30,u-3,51)
    if i==29:
        for x in (35,64):
            line('#907d96',x,49,x,53,52,65)
            box(trim,x-1,50,3,2)
    if i in (5,7,12,13,32):
        for u,v in [(36,49),(39,50),(43,49),(61,49),(63,50)]:
            box(mix(shadow,skin,.28),u,v,1,1)
    if mature:
        line(shadow,32,46,36,45,39,47)
        line(shadow,42,51,39,57)
        line(shadow,60,51,63,55)
        if face=='elder':
            line(shadow,41,32,53,33,59,32)
            line(shadow,39,34,50,35)
    if i in (8,16,17,23,28,33):
        box(INK,39 if i%2 else 61,50 if i!=17 else 53,2,1)
    # Eyes and brows change independently from the mouth.
    y = 44 if young else 42
    for s in (-1,1):
        x = 42 if s<0 else 61
        span = 6 if s<0 else 4
        inner,outer = x-s*(span-1),x+s*span
        h = 6 if young else 5 if feminine else 3 if mature else 4
        h += {6:-1,7:1,8:-1,11:-1,18:1,21:-1,23:-1,24:-1,28:-1,31:1,32:1,33:-1}.get(i,0)
        if mood=='tense':
            h += 1
        if mood in ('resolve','angry'):
            h = max(3,h-2)
        slope = {'neutral':0,'smile':-1,'angry':3,'grief':-3,'tense':-2,'resolve':2}[mood]
        if mood=='neutral' and i in (6,11,14,20,21,24,25,28,33,34):
            slope = 1
        line(shadow,outer,y-3,x,y-4,inner,y-2,w=2)
        if mood in ('smile','grief'):
            k = -2 if mood=='smile' else 2
            line(INK,outer+s,y+1,x,y+k,inner,y+1,w=2)
            if mood=='grief':
                line('#b9edff',outer-s,y+2,outer-s,y+8,w=2)
                box(WHITE,outer-s,y+5,1,2)
                oval('#aeedfe',outer-s,y+9,1,2)
            else:
                for u in range(3):
                    line('#e17b77',x-4+3*u,y+5,x-5+3*u,y+7)
        else:
            t = y-h//2
            poly(WHITE,outer,t+1,x,t,inner,t+1,inner-2*s,t+h,outer-2*s,t+h)
            u = x+(2 if s<0 else 0)+(1 if mood=='resolve' else 0)
            oval(INK,u-1,t+h//2,3 if s<0 else 2,h//2)
            box(iris,u-2,t+1,4 if s<0 else 3,h-1)
            box(INK,u-1,t+1,2,h-2)
            box(lit(iris),u-1,t+h-1,2,1)
            box(WHITE,u-2,t+1,2 if h>4 else 1,2 if h>4 else 1)
            line(INK,outer+s,t-1,x,t-1,inner,t+max(0,slope-1),w=2)
            line(dark(shadow),outer-s,t+h,outer-3*s,t+h+1)
            if feminine:
                line(INK,outer+2*s,t-2,outer-s,t+1,w=2)
                box(INK,outer+s,t+1,2,1)
            if mood=='angry':
                line(INK,inner,t+1,x,t-1,w=2)
        brow_y = y-7 if young else y-6
        if mood=='tense':
            brow_y -= 1
        line(dark(hs),outer,brow_y-slope//2,x,brow_y-1,inner,brow_y+slope,
             w=3 if mature else 2)
        if i in (2,20,27,30):
            line(hair,outer,brow_y-slope//2,x,brow_y-2,inner,brow_y+slope-1)
    line(shadow,53,44 if mature else 47,56,50,53,51,w=2 if mature else 1)
    line(lit(skin),54,47,55,49)
    if mood=='tense':
        poly('#c6f6ff',33,38,31,43,33,45,35,43)
        box(WHITE,32,41,1,2)
    y = 56 if mature or not young else 55
    mouth = LIP if feminine else '#6b343a'
    if mood=='angry':
        poly('#712739',46,y+2,49,y-2,58,y-2,60,y+3,55,y+4,edge=INK)
        line(WHITE,49,y-1,57,y-1)
        line('#f68180',50,y+2,57,y+2)
    elif mood=='smile':
        poly(mouth,46,y-1,52,y+1,59,y-1,56,y+3,51,y+3)
        line(WHITE,49,y+1,56,y+1)
    elif mood=='grief':
        line(mouth,47,y+2,51,y,55,y,58,y+2,w=2)
    elif mood=='tense':
        oval(mouth,53,y+1,3,2)
        box(WHITE,51,y,4,1)
    elif mood=='resolve':
        line(INK,47,y+1,50,y,57,y)
        box(dark(shadow),50,y+1,5,1)
    else:
        if i in (3,5,8,11,12,16,17,23,32,33):
            line(mouth,46,y-2,50,y+1,55,y+1,58,y)
        elif i in (2,6,13,15,20,21,22,24,25,28,30,34):
            line(mouth,47,y+1,51,y,57,y+1)
        elif i in (7,18,26,29):
            line(mouth,50,y,55,y)
        else:
            line(mouth,47,y,54,y+1,58,y)
        if feminine:
            box('#df7779',51,y+2,5,1)
    if i in (3,5,8,13,16,17,18,19,21,23,26,28,31,33):
        oval(GOLD,a,53,2,2,INK)
        gem(a,59,2,4,trim)


def hairstyle():
    # Individual locks are tapered polygons with a lit ridge and a shadow edge.
    def lock(x,y,u,v,w):
        poly(hs,x-w,y+1,x,y-3,x+w,y,x+w-1,y+6,u,v,u-w//2,v-4)
        poly(hair,x-w+1,y+1,x,y-2,x+w-2,y,x+w-2,y+4,u,v-2)
        line(hl,x-w+2,y+1,x-1,y,x+1,y+1)
    poly(hs,22,41,21,26,27,16,41,11,56,12,68,21,72,34,67,43,63,32,
         53,28,42,32,33,34,30,49,26,41)
    poly(hair,23,36,24,25,32,16,43,13,58,15,67,24,66,31,54,26,37,31,31,41,28,37)
    if cut in ('mop','spikes'):
        for x,y in [(25,34),(26,25),(31,19),(41,15),(51,16),(59,19),(64,24)]:
            if cut=='spikes':
                poly(hs,x+6,y+5,x-10,y-10,x+3,y-3,x+9,y+5)
                line(hair,x-6,y-7,x+6,y+4,w=3)
            else:
                oval(hs,x,y,8,7)
                oval(hair,x-1,y-1,7,5)
        for x in range(29,69,8):
            lock(x,25,x+(i%5)-4,32+(x+i)%7,6)
        lock(25,34,31,46,5)
    elif cut in ('long','bob'):
        for x in (24,68):
            s = -1 if x==24 else 1
            poly(hs,x-4,27,x+6,28,x+4+s*3,57,x+s*8,67,x-5,58)
            line(hair,x,27,x-2,46,x+3*s,60,w=4)
            line(hl,x-1,34,x-2,46,x+2*s,55)
        if cut=='bob':
            for x in range(29,69,7):
                lock(x,24,x-2,36 if i==29 else 33,6)
            if i==29:
                box(hair,28,25,39,9)
                line(hl,34,26,45,24,61,26,w=2)
        else:
            lock(42,21,28,53,8)
            lock(47,20,39,36,9)
            lock(53,20,67,34,8)
            if i==26:
                lock(55,21,51,39,6)
    elif cut=='fringe':
        for j in range(4):
            lock(34+j*7,22,26+j*5,48-j*4,8)
        lock(61,21,68,40,7)
        lock(22,30,26,57,5)
    elif cut=='crop' or face in ('elder','veteran'):
        poly(hs,24,35,22,21,29,16,26,11,44,13,61,10,58,14,67,16,70,26,
             67,37,61,25,53,25,47,29,39,25,32,29,30,42,27,45)
        poly(hair,23,29,26,19,32,17,29,14,47,16,59,13,57,17,67,19,65,27,
             61,23,54,22,47,26,40,22,31,26,27,39)
        for x in (31,38,46,54,62):
            line(hl,x-4,17,x,20,x+1,22)
        if face!='wide':
            line(hl,25,31,27,40,30,44,w=3)
    else:
        lock(32,23,30,48 if cut!='braid' else 41,7)
        if i in (8,13,16,21,31,33):
            lock(38,21,34,38,8)
            lock(46,21,44,34,8)
            lock(53,20,65,32,8)
            lock(62,21,69,43,6)
        else:
            lock(41,21,32,39,9)
            lock(49,21,43,38,8)
            lock(54,20,55,34,7)
            lock(61,23,68,41,7)
        if cut in ('waves','curls'):
            for x in (23,69):
                for j in range(3 if cut=='curls' else 2):
                    a,b = x+(-1)**j*2,42+j*14
                    d.arc((a-7,b-10,a+5,b+5),115,375,hair,width=4)
                    d.arc((a-7,b-10,a+5,b+5),150,290,hl,width=2)
    if cut=='braid':
        braid(22,44,-1 if i==3 else 1)
    if i==18:
        braid(22,53,1)
        braid(71,53,-1)
    if i==1:
        for x,y in ((27,21),(37,16),(51,17)):
            poly(hair,x+7,y+1,x-11,y-10,x+4,y-5,x+13,y+5)
            line(hl,x-7,y-8,x+6,y-2)
    if cut!='crop':
        line(hl,26,23,35,18,45,16,52,17,w=2)
        box(lit(hl),35,18,4,2)


def headdress():
    if i in (1,18,21):
        if i==1:
            poly(GOLD,20,26,15,12,25,20,27,8,32,20,41,15,35,28,edge=INK)
            line(LIGHT,19,17,26,24,28,14)
            gem(29,25,3,4,'#f53e4a')
        else:
            if i==21:
                for x,s in ((24,-1),(68,1)):
                    poly(GOLD,x,29,x+15*s,5,x+13*s,24,x+21*s,21,x+5*s,34,edge=INK)
                    line('#b73843',x+12*s,12,x+5*s,26,w=3)
            poly(GOLD,27,22,24,10,38,17,48,4,57,17,69,10,65,24,50,28,edge=INK)
            line(LIGHT,27,14,38,20,48,8,57,20,65,14,w=2)
            gem(49,21,5,8,'#b82d52' if i==21 else '#48ccef')
    if i in (2,6,9,15,22,25):
        metal = {2:'#98adc9',6:'#6793b6',9:'#899cb3',15:'#e9bb62',
                 22:'#74808b',25:'#48435e'}[i]
        if i in (2,6,25):
            plume = {2:'#4883d6',6:'#dd453d',25:'#922d52'}[i]
            poly(dark(plume),47,18,39,4,22,3,10,9,6,27,17,18,29,13,42,22,edge=INK)
            line(plume,9,20,16,10,30,7,43,14,w=5)
            line(lit(plume),12,13,21,7,33,6)
        if i==15:
            for j in range(3):
                feather(27,35+j*3,5+j*2,6+j*9,trim)
            line(GOLD,24,30,49,25,67,29,w=3)
            gem(27,32,4,5,'#51b1ec')
            return
        poly(dark(metal),19,42,20,23,27,14,40,9,55,10,67,17,73,28,72,45,65,33,
             51,30,34,32,29,41,edge=INK)
        poly(metal,22,32,24,21,34,14,44,11,56,12,66,19,70,30,50,26)
        line(lit(metal),25,24,32,17,44,13,54,14,w=3)
        poly(dark(metal),20,32,32,32,30,45,33,61,20,53,edge=INK)
        line(metal,23,36,24,50,30,55,w=3)
        line(trim,20,33,51,28,72,32,w=3)
        if i in (9,22):
            poly(metal,20,23,28,14,58,13,71,21,70,31,50,26,23,32,edge=INK)
            for x in range(29,66,6):
                line(INK,x,18,x+1,24,w=3)
                line(lit(metal),x+2,18,x+3,24)
            if i==22:
                poly('#dbc5ac',43,21,56,3,56,23,edge=INK)
                line(WHITE,53,11,47,20)
        elif i==25:
            for s in (-1,1):
                x = 46+23*s
                poly(metal,x,38,x+12*s,29,x+16*s,8,x+5*s,19,x-5*s,21,edge=INK)
                line(trim,x,32,x+9*s,24,x+14*s,12,w=2)
            gem(52,28,4,6,trim)
        else:
            line(trim,43,10,51,17,52,28,w=4)
            gem(52,27,3,4,'#2d7aa6')
    if i in (3,5,13,16,31,33):
        if i==5:
            poly('#31559c',19,36,21,20,35,10,55,11,67,20,39,19,edge=INK)
            line('#71a7ef',22,29,31,18,55,13,w=2)
        if i in (3,13,33):
            line(trim,10,19 if i!=33 else 46,23,30,19,49,w=4)
            gem(24,32,4,5,cloth)
        if i==16:
            oval(cloth,43,18,26,10,INK)
            line(trim,17,19,42,26,65,22,w=3)
        if i in (5,16,31):
            for j in range(3 if i==31 else 1):
                feather(23,38+j*3,6+j*2,9+j*9,WHITE if i==31 else '#ed7054')
            gem(23,37,3,4,trim)
    if i in (4,12,14,24,32):
        if i in (4,14,24):
            poly(cloth,21,25,49,28,68,24,68,31,50,33,21,31,edge=INK)
            line(lit(cloth),22,27,50,30,66,26)
            if i!=4:
                poly(cloth,22,28,5,21,11,32,20,31,7,52,16,49,edge=INK)
            if i==14:
                box(trim,44,28,10,4)
        elif i==12:
            line(trim,26,34,35,28,w=3)
            box(WHITE,31,30,2,2)
        else:
            line('#edd9a3',33,54,40,51,w=3)
            line('#96604b',36,51,37,54)
    if i==7:
        poly(cloth,18,27,22,15,15,10,38,5,64,11,70,22,39,22,edge=INK)
        line(trim,19,25,43,19,68,21,w=3)
        line(GOLD,16,10,9,24,10,33,w=2)
        oval(trim,10,34,3,4,INK)
        for x in (42,61):
            d.ellipse((x-8,37,x+8,51),outline=INK,width=2)
            d.arc((x-8,37,x+8,51),170,290,trim,width=2)
            line(WHITE,x-6,43,x-3,40)
        line(INK,50,43,53,43,w=2)
    if i in (8,28):
        poly(cloth,18,26,35,10,30,4,53,8,69,25,edge=INK)
        if i==28:
            poly(cs,31,13,19,5,51,6,66,24,edge=INK)
        line(trim,23,21,44,18,66,21,w=4)
        poly(cs,4,27,28,20,61,20,91,30,63,27,39,26,18,30,edge=INK)
        line(lit(cloth),5,26,31,20,60,20,88,29,w=2)
        gem(29,22,5,6,trim)
        if i==28:
            oval(WHITE,64,23,6,5,INK)
            for x in (60,65):
                box(INK,x,22,3,3)
            box(WHITE,61,27,6,3)
    if i in (10,23,11,34):
        line(cs,14,67,18,30,28,17,43,11,59,15,70,27,75,63,w=9)
        line(cloth,14,62,18,29,31,15,43,11,59,15,70,27,75,59,w=6)
        line(trim,20,56,23,30,32,20,44,15,58,19,67,29,71,49,w=2)
        if i==10:
            box(GOLD,42,12,5,16)
            box(GOLD,37,17,15,4)
        if i==23:
            feather(23,30,8,6,trim)
            gem(23,31,4,5,cloth)
        if i==34:
            oval(GOLD,23,29,7,8,INK)
            oval(cloth,26,26,5,7)
        if i==11:
            line(GOLD,21,34,27,29,w=3)
            line(GOLD,21,40,27,35,w=3)
    if i==17:
        for x,s in ((24,-1),(69,1)):
            poly(cloth,x,29,x+s*17,16,x+s*17,31,x+s*7,34,x+s*16,60,x+s*7,55,edge=INK)
            gem(x,30,4,4,GOLD)
        line(GOLD,26,25,50,30,67,24,w=2)
        gem(51,30,3,4,'#d04464')
    if i in (19,26):
        poly(shadow,25,44,10,36,17,48,26,52,edge=INK)
        line(skin,25,45,13,39,19,47,w=2)
        gem(22,51,2,3,trim)
        for x,s in ((27,-1),(66,1)):
            if i==19:
                line(INK,x,27,x+s*10,17,x+s*13,4,w=6)
                line(SILVER,x,27,x+s*10,17,x+s*13,4,w=4)
                line(WHITE,x+s*9,19,x+s*4,9,w=3)
                line(WHITE,x+s*10,16,x+s*19,11,w=3)
            else:
                poly(GOLD,x,28,x+s*12,24,x+s*18,7,x+s*9,16,x,17,edge=INK)
                line(LIGHT,x+2*s,22,x+11*s,18,x+15*s,12,w=2)
        gem(50,26,3,5,trim)
    if i==29:
        for x in (24,70):
            for j in range(4):
                d.regular_polygon((x,41,10),4,rotation=j*22.5,fill=cs)
            oval(cloth,x,41,7,7,GOLD)
            oval(trim,x,41,4,4,INK)
            box(WHITE,x-1,39,2,2)
        gem(48,22,3,6,trim)


def portrait(number, expression):
    global d,i,mood,hair,cloth,trim,iris,skin,face,cut,outfit,hs,hl,cs,shadow
    i,mood = number,expression
    h,c,t,e,s,face,cut,outfit = CAST[i-1].split()
    hair,cloth,trim,iris = ['#'+color for color in (h,c,t,e)]
    skin = SKIN[int(s)]
    hs,hl,cs = dark(hair),lit(hair),dark(cloth)
    shadow = mix(skin,'#68243d',.39)
    art = Image.new('RGBA',(96,112))
    d = ImageDraw.Draw(art)
    back()
    body()
    insignia()
    features()
    hairstyle()
    headdress()
    # Permanent identifying details independent of mood.
    if i==20:
        line('#914944',35,31,41,38,w=2)
        line('#914944',43,46,47,53,w=2)
        gem(52,85,5,6,'#bf3441')
    if i==30:
        line(hl,45,63,46,75,50,80,w=2)
        line(hl,55,63,55,78,w=2)
        line(hl,61,63,58,73,w=2)
        for x in (30,67):
            poly(WHITE,x-3,86,x+1,99,x+4,86,edge=INK)
    if i==27:
        line(INK,48,74,51,87,55,74,w=3)
        line(hair,49,73,51,85,54,74,w=2)
    alpha = art.getchannel('A')
    outline = Image.new('RGBA',art.size,INK)
    outline.putalpha(alpha.filter(ImageFilter.MaxFilter(3)))
    outline.alpha_composite(art)
    return outline


if __name__=='__main__':
    assert len(CAST)==34
    sheet = Image.new('RGBA',(1200,1972))
    for n in range(34):
        frames = [portrait(n+1,key) for key in MOODS]
        assert len({frame.tobytes() for frame in frames})==6
        for j,frame in enumerate(frames):
            sheet.paste(frame,((n%2*6+j)*100+2,n//2*116+2))
    sheet.save(OUT/'portraits.png')
