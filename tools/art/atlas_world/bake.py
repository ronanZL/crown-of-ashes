"""Python 3.12 + Pillow 13.0.0. Rebuild all seven regions without external art."""
from math import sin, cos, pi
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw, ImageColor
from vistas import REGIONS, paint

OUT = Path(__file__).resolve().parents[3] / 'game/assets/atlas_world'
NAMES = ['cells', 'fort', 'west', 'ruins', 'snow', 'port', 'elm']
# Floor, path, masonry, foliage, water, heraldry
PALETTES = [
    '484458 8e776a 50495a 3b8473 22617b b28c48',
    '83834b b88c59 786860 49783e 367887 923c33',
    '65617c 964364 817d9c 2f7565 315885 3956ae',
    '77716f ab9281 817780 55807b 387580 488793',
    'c4daed 9899af 526683 357092 397eaa 932c40',
    'd2af70 b7824b 9a6954 398966 187e98 187398',
    'a7a559 d49667 a37c6d 759339 319197 ac352f',
]
INK, GOLD, LIGHT = '#201c35', '#f7b650', '#fff1ba'


def tone(color, factor):
    return tuple(min(255, int(c * factor)) for c in ImageColor.getrgb(color))


def start(w, h, color):
    global img, d
    img = Image.new('RGB', (w, h), color)
    d = ImageDraw.Draw(img)


def rect(x, y, w, h, color):
    d.rectangle((x, y, x+w-1, y+h-1), color)


def oval(x, y, w, h, color):
    d.ellipse((x-w, y-h, x+w, y+h), color)


def flame(x, y, h):
    for i in range(5*h):
        a, b = x+r(-h, h), y+r(-2*h, 0)
        if 0 <= a < img.width and 0 <= b < img.height:
            red, g, blue = img.getpixel((a, b))
            img.putpixel((a, b), (min(255, red+52), min(255, g+14), blue))
    for i, c in enumerate(('#d53036', '#ff7023', '#ffb631', LIGHT)):
        w = max(1, (4-i)*h//9)
        d.polygon([(x-w,y), (x-w,y-h//2), (x-1,y-h+i), (x+w,y-h//2-1), (x+w,y)], c)
    rect(x-1,y-h//2,2,h//2,LIGHT)


def bricks(x, y, w, h, base, step=6):
    rect(x, y, w, h, tone(base, .45))
    for j in range(0, h, step):
        for i in range(-step if j//step%2 else 0, w, step*2):
            a = max(0, i)
            size = min(i+step*2-1,w)-a
            if size < 1:
                continue
            rect(x+a,y+j,size,min(h-j,step-1),tone(base, r(84,108)/100))
            rect(x+a,y+j,size,1,tone(base,1.28))
            if size > 4 and j+3 < h:
                rect(x+a+r(1,size-3),y+j+2,2,1,tone(base,.72))


def banner(x, y, w, h):
    d.polygon([(x-w,y), (x+w,y), (x+w,y+h-4), (x,y+h), (x-w,y+h-4)], GOLD)
    d.polygon([(x-w+1,y), (x+w-1,y), (x+w-1,y+h-5), (x,y+h-2), (x-w+1,y+h-5)], cloth)
    rect(x-w+2,y,2,h-5,tone(cloth,.68))
    rect(x-1,y+2,2,h-6,LIGHT)
    d.polygon([(x,y+2), (x+w-2,y+h//2), (x,y+h-4), (x-w+2,y+h//2)],GOLD)
    rect(x-w-1,y-1,2*w+3,2,GOLD)


def arch(x, y, radius, h, bars=False):
    for k, c in enumerate((INK,tone(stone,1.45),tone(stone,.85),INK)):
        oval(x,y,radius-k,radius-k,c)
        rect(x-radius+k,y,2*(radius-k)+1,h,c)
    if bars:
        for i in range(4-radius,radius-2,4):
            a = int(((radius-3)**2-i*i)**.5)
            rect(x+i,y-a,2,h+a,'#545366')
            rect(x+i,y-a,1,h+a,'#918591')
        for dy in (1,h-4):
            rect(x-radius+2,y+dy,radius*2-3,2,'#3b3648')


def pine(x, y, h):
    rect(x-1,y-h//2,3,h//2,'#553841')
    for j in range(3):
        a = y-h*j//5-2
        b = a-h//2
        w = (5-j)*h//17
        for k,c in enumerate(('#152d49','#245376','#7ba7c1','#d5e8fd','#f9ffff')):
            z = max(1,w-k)
            d.polygon([(x,b), (x+z,a-2*k), (x,a+2-2*k), (x-z,a-2*k)],c)
            for i in range(z):
                u = r(-z,z)
                rect(x+u,a-2*k-abs(u)//3,1,r(1,3),c)


def elm(x, y, w):
    rect(x-2,y-w,4,w,'#492d39')
    rect(x-1,y-w,1,w,'#d2ad8a')
    for dx,dy in [(-w//2,0),(w//2,0),(0,-w//2)]:
        a,b = x+dx,y-w+dy
        for k in range(4):
            z = max(1,w//2-k//2)
            c = tone(leaf,[.49,.77,1.08,1.41][k])
            oval(a,b-k,z,z,c)
            for _ in range(w):
                rect(a+r(-z,z),b-k+r(-z,0),2,2,c)
        if theme in (0,3,6):
            for _ in range(7):
                rect(a+r(-3,3),b-r(4,7),2,1,LIGHT if theme==6 else '#a7e7cd')


def ground(variant):
    start(32,32,floor)
    if theme in (0,2,5,9,11,12,15,20,21,22,23,24):
        bricks(0,0,32,32,floor,8)
        if variant==0:
            d.line((2,0,8,5,5,11,12,14),tone(floor,.6))
        if theme==2 and variant==2:
            d.polygon([(16,3),(28,16),(16,29),(4,16)],outline='#a59189')
    else:
        for _ in range(20):
            oval(r(0,31),r(0,31),r(2,7),r(1,4),tone(floor,r(91,108)/100))
        for _ in range(28):
            x,y = r(0,31),r(0,31)
            rect(x,y,r(1,4),1,tone(floor,choice([.78,1.17])))
            if theme in (1,6,10,16,17,19):
                d.line((x-2,y-2,x,y,x+1,y-3),tone(floor,.82))
        if theme==3 and variant%2==0:
            d.line((2,0,11,8,9,16,16,18,13,22),tone(floor,.63))


def landmark(v):
    """Only solid # cells receive architecture. No implied active objectives."""
    name = REGIONS[theme-7][0]
    if name in ('ravine','march','rampart'):
        for x in range(0,32,6):
            y = r(0,7)
            rect(x,y,6,29-y,tone(stone,r(6,10)/10))
            rect(x,y,2,r(8,19),tone(stone,1.3))
            rect(x,y,6,4,'#e1f6ff' if name!='ravine' else '#f2a965')
        if name=='rampart':
            for x in (4,15,25):
                d.polygon([(x-5,28),(x,r(1,10)),(x+4,28)],'#75b4dd')
                d.line((x-4,25,x,8,x,21),'#f3ffff',2)
    elif name in ('grove','ring'):
        for x in (6,18,26):
            d.line((x,0,x-3,14,x+3,23,x,29),tone(stone,.45),6)
            d.line((x,0,x-3,14,x+3,23,x,29),tone(stone,1.37),2)
        for _ in range(19):
            oval(r(0,31),r(0,10),4,3,tone(leaf,r(6,13)/10))
        if name=='ring':
            d.ellipse((9,10,23,24),outline=cloth,width=2)
        else:
            for _ in range(6):
                rect(r(2,30),r(8,19),2,2,'#b4ffd3')
    elif name=='archive':
        for y in (3,15):
            rect(2,y,28,11,INK)
            for x in range(3,29,3):
                h = r(6,10)
                rect(x,y+10-h,2,h,choice([cloth,'#ab4756','#528e88','#c3934b']))
                rect(x,y+8,2,1,LIGHT)
    elif name in ('standard','comrades','dawn'):
        if name=='dawn':
            arch(16,14,11,14,True)
            flame(6+v,21,16)
        else:
            for x in range(0,32,5):
                d.polygon([(x,28),(x,6),(x+2,r(0,4)),(x+4,6),(x+4,28)],tone(stone,1.32))
                rect(x,10,1,18,tone(stone,.52))
            rect(0,20,32,4,tone(stone,.55))
            if name=='standard':
                banner(16,4,7,21)
            else:
                for dx in (-1,1):
                    d.line((16+9*dx,6,16-8*dx,25),INK,4)
                    d.line((16+9*dx,6,16-8*dx,25),LIGHT,2)
    elif name=='resonance':
        # Recessed conduits, visually separate from objective icons.
        rect(0,7,32,16,INK)
        for y in (8,14,20):
            rect(0,y,32,2,tone(cloth,.56))
            rect(0,y,32,1,tone(cloth,.84))
        for x in (4,23):
            rect(x,4,5,22,stone)
            rect(x,4,1,22,tone(stone,1.8))
            for y in (5,23):
                rect(x+1,y,3,2,GOLD)
    elif name in ('founders','forgotten','balance'):
        for rad in (13,10,6):
            d.ellipse((16-rad,15-rad,16+rad,15+rad),fill=tone(stone,.6),outline=cloth)
        for j in range(8):
            a = j*pi/4
            rect(15+int(12*cos(a)),14+int(12*sin(a)),3,3,LIGHT)
        if name=='forgotten':
            d.line((14,1,17,9,12,18,16,23,13,29),INK,3)
        elif name=='balance':
            d.line((2,15,30,15),LIGHT)
            d.line((16,1,16,29),LIGHT)
        else:
            d.regular_polygon((16,15,6),8,fill=GOLD)
    else:
        for x in (0,26):
            rect(x,0,6,29,tone(stone,1.45))
            rect(x+2,3,3,22,tone(stone,.82))
        if name=='sanctuary':
            arch(16,12,9,15)
            for x in (11,15,19):
                rect(x,10,3,15,choice([GOLD,'#98efff','#ef798d']))
        elif name=='covenant':
            oval(16,14,10,10,GOLD)
            oval(16,14,8,8,INK)
            d.line((16,5,16,23),LIGHT,2)
            d.line((8,13,24,13),LIGHT,2)
        else:
            banner(16,4,8,21)
            if name=='crown':
                d.polygon([(10,10),(13,14),(16,9),(19,14),(22,10),(21,18),(11,18)],LIGHT)
            if name=='frontier':
                for x in (0,8,16,24):
                    rect(x,0,6,4,INK)
            if name=='council':
                rect(9,5,14,4,['#be5654','#4288aa','#6ca964','#a36ab3',GOLD][v%5])


def obstacle(v):
    bricks(0,0,32,32,stone)
    rect(0,29,32,3,INK)
    if theme>=7:
        landmark(v)
    elif theme==0:
        arch(16,13,12,15,True)
        rect(14,18,5,5,'#a16b40')
        rect(16,19,1,3,INK)
        if v%3==0:
            flame(4,23,9)
    elif theme in (1,3):
        rect(0,0,32,7,tone(floor,.72))
        for i in range(0,32,8):
            h = r(3,10)
            rect(i,h,7,7,stone)
            rect(i,h,7,2,tone(stone,1.53))
        for _ in range(12):
            x,y = r(1,30),r(23,30)
            oval(x,y,4,3,tone(stone,.47))
            oval(x-1,y-1,3,2,tone(stone,1.24))
        d.line((16,7,11,12,17,16,15,24),INK,2)
        if theme==3:
            d.line((16,7,11,12,17,16,15,24),'#96ecdf')
        else:
            for j in range(10):
                x = r(0,12)
                rect(x,7,2,r(4,13),tone(leaf,r(7,12)/10))
    elif theme in (5,6):
        rect(4,14,24,16,'#633646')
        for x in (6,18):
            rect(x,17,8,9,INK)
            rect(x+1,18,6,5,GOLD)
            rect(x+3,18,1,6,INK)
        roof = '#287789' if theme==5 else '#ad3e35'
        for j in range(5):
            rect(4-j,1+j*3,24+j*2,3,tone(roof,.69))
            rect(4-j,1+j*3,24+j*2,1,tone(roof,1.39))
        if theme==5:
            for j in range(8):
                rect(j*4,14,4,4, LIGHT if j%2 else cloth)
        elif v%3==0:
            flame(10,12,10)
    else:
        for x in range(0,32,8):
            rect(x,0,7,6,tone(stone,.88))
            rect(x,0,7,2,'#ecfbff' if theme==4 else LIGHT)
        for x in (1,26):
            rect(x,6,5,23,tone(stone,.68))
            rect(x,6,1,23,tone(stone,1.4))
        if v%3==0:
            banner(16,8,7,18)
        else:
            arch(16,14,7,12)
            rect(15,11,2,12,GOLD if theme==2 else '#9bbcd0')


def path(mask, bridge):
    if bridge:
        river(0)
    else:
        ground(2)
    # Draw nested linked regions. All continuations meet exactly at cell edges.
    base = '#ba7544' if bridge else road
    if bridge and theme >= 7:
        base = '#728eaa' if theme in (13,14,15) else '#ac8652' if theme>=19 else '#b46b42'
    for w,c in [(13,INK if bridge else tone(base,.65)),(11,tone(base,1.3)),(10,base)]:
        rect(16-w,16-w,2*w,2*w,c)
        for i,(x,y) in enumerate([(16,0),(31,16),(16,31),(0,16)]):
            if mask & (1<<i):
                d.line((16,16,x,y),c,w*2-1)
                if x==16:
                    rect(16-w,min(16,y),1,17,c)
                else:
                    rect(min(16,x),16-w,17,1,c)
    if bridge:
        vertical = mask in (1,4,5)
        for j in range(32):
            for i in range(32):
                a,b = (j,i) if vertical else (i,j)
                if img.getpixel((i,j))==ImageColor.getrgb(base):
                    if a%4 in (0,1):
                        d.point((i,j), (tone(base,.48) if a%4==0 else tone(base,1.53))
                                if theme >= 7 else ('#5b3638' if a%4==0 else '#ffbe68'))
                    elif a%8==3 and b in (8,23):
                        d.point((i,j),INK)
    else:
        for _ in range(23):
            rect(r(7,23),r(7,24),r(1,3),1,tone(base,choice([.86,1.15])))
        if theme==2:
            d.polygon([(16,11),(20,16),(16,21),(12,16)],outline='#dc9a60')
        if theme in (11,12,15,20,21,22,23,24):
            d.polygon([(16,10),(22,16),(16,22),(10,16)],outline=tone(road,1.36))
            rect(15,15,3,3,tone(road,1.46))


def river(mask):
    start(32,32,water)
    for _ in range(42):
        rect(r(0,31),r(0,31),r(2,7),1,tone(water,choice([.85,1.18,1.44])))
    for j in range(4):
        if mask & (1<<j):
            for x in range(32):
                h = r(4,6)
                rect(x,0,1,h,'#a1d7dc')
                rect(x,0,1,h-1,tone(water,1.3))
                rect(x,0,1,2,tone(stone,.68))
        img.paste(img.transpose(Image.Transpose.ROTATE_90))


def terrain(sheet):
    for row in range(4):
        for v in range(16):
            if row==0:
                ground(v%4)
                if 4<=v<8:
                    oval(16,26,14,5,tone(floor,.55))
                    if theme in (4,8,13,14,15):
                        pine(9,27,24)
                        pine(21,29,28)
                    else:
                        elm(10,26,10)
                        elm(21,29,10)
                elif v>=8:
                    obstacle(v)
            elif row==2:
                river(v)
            else:
                path(v,row==3)
            sheet.paste(img,(32*v,32*(theme*4+row)))


def sky():
    top, low, ridge = [
        ('#151429','#444259','#252235'), ('#685573','#e8af72','#986458'),
        ('#151738','#954766','#432d55'), ('#254354','#95bcaf','#506574'),
        ('#39497b','#c6e8ff','#829ec4'), ('#3186ae','#ffcf81','#8880a0'),
        ('#6c3458','#ff8e4b','#9a434d')][theme]
    a,b = ImageColor.getrgb(top),ImageColor.getrgb(low)
    for j in range(14):
        rect(0,j*8,320,80,tuple((x*(13-j)+y*j)//13 for x,y in zip(a,b)))
    if theme==2:
        oval(88,36,16,16,'#ffe8cc')
        oval(94,31,14,14,'#3c254b')
        for _ in range(120):
            rect(r(0,319),r(0,73),1,1,LIGHT)
    else:
        oval(208,49,21,21,LIGHT if theme!=4 else '#f4ffff')
    for _ in range(42):
        x,y = r(-20,319),r(14,78)
        rect(x,y,r(8,56),1,low)
    for i in range(-10,340,40):
        h = r(22,50) if theme==4 else r(60,80)
        d.polygon([(i-60,109),(i-12,h+13),(i-8,h+14),(i,h),(i+57,109)],ridge)
        if theme==4:
            d.polygon([(i-12,h+13),(i-8,h+14),(i,h),(i+20,h+22),(i+3,h+10),(i+4,h+18),(i-3,h+10)],'#daeefa')
    if theme!=4:
        for x in range(0,320,7):
            h = r(12,32)
            rect(x,109-h,8,h,ridge)
            if x%4==0:
                d.polygon([(x-1,109-h),(x+4,97-h),(x+9,109-h)],ridge)
            rect(x+2,112-h,1,3,low)


def columns():
    for x in (12,85,235,308):
        rect(x-9,0,18,122,INK)
        rect(x-7,0,13,121,stone)
        for i in (-6,-2,2):
            rect(x+i,0,2,120,tone(stone,1.43))
        for y in (3,16,101,111,118):
            rect(x-11,y,22,5,INK)
            rect(x-11,y,22,2,tone(stone,1.55))
        rect(x-5,72,11,7,INK)
        flame(x,73,16)


def fortress():
    snow = theme==4
    if snow:
        for x in range(0,320,9):
            pine(x,111,r(29,58))
    bricks(0,86,320,36,stone)
    for x in range(0,320,12):
        rect(x,80,9,8,stone)
        rect(x,80,9,2,'#faffff' if snow else '#b39165')
    arch(160,93,27,29,True)
    for x in (22,78,242,298):
        h = r(32,53) if snow else r(39,70)
        bricks(x-16,h,32,122-h,stone)
        for i in range(x-16,x+16,8):
            j = h-5 if snow else h-r(0,12)
            rect(i,j,6,9,stone)
            rect(i,j,6,3,'#f2faff' if snow else '#c0a777')
        if snow:
            banner(x,h+10,9,34)
            for i in range(x-16,x+16):
                rect(i,h,1,r(1,7),'#b1d4ef')
        else:
            arch(x,h+15,9,18)
            for i in range(10):
                rect(x+r(-16,-6),h,2,r(2,33),tone(leaf,r(5,13)/10))
            d.line((x+7,h+3,x+3,h+9,x+9,h+16,x+6,h+26),INK,2)
    if snow:
        for _ in range(380):
            rect(r(0,319),r(0,120),1,1,'#f2faff')
    else:
        for _ in range(68):
            x = choice([r(0,103),r(217,319)])
            y = r(108,123)
            oval(x,y,8,4,tone(stone,.53))
            oval(x-2,y-2,6,3,tone(stone,1.19))


def ship(x,y,h):
    d.polygon([(x-32,y-9),(x+28,y-9),(x+17,y+1),(x-25,y+1)],INK)
    rect(x-28,y-7,52,2,'#bc5740')
    for u in range(x-20,x+19,6):
        rect(u,y-4,2,2,GOLD)
    for u,v in [(x-12,y-h+14),(x+6,y-h)]:
        rect(u,v,2,y-v-5,'#663942')
        d.polygon([(u,v),(u-17,v+3),(u,v+6)],'#bb3943')
        d.line((u,v+5,u-16,y-9),INK)
        for j in range(2):
            a = v+9+j*16
            if a+14 > y-9:
                break
            rect(u-12,a,25,2,INK)
            d.polygon([(u-10,a),(u+10,a),(u+13,a+14),(u-11,a+12),(u-8,a+7)],LIGHT)
            d.polygon([(u+6,a),(u+10,a),(u+13,a+14),(u+5,a+12)],'#e4a863')
            d.polygon([(u,a+2),(u+4,a+7),(u,a+11),(u-4,a+7)],cloth)


def harbor():
    rect(0,94,320,32,water)
    for _ in range(380):
        rect(r(0,319),r(94,125),r(1,9),1,choice(['#56bec7','#18778f','#90ddce','#ffda89']))
    for x,y,h in [(55,106,64),(169,102,49),(263,112,80)]:
        ship(x,y,h)
    for x in (10,310):
        rect(x-4,20,8,111,'#512d39')
        rect(x-3,20,2,111,'#cd7747')
        for y in (31,34,37,107,110):
            rect(x-5,y,10,2,GOLD)
        for i in range(2):
            side = 1 if x<160 else -1
            d.line((x,33+i*4,x+side*24,50+i*4,x+side*56,56+i*4),INK)
    for x in (112,130,139):
        y = 29+int(sin(x)*5)
        d.line((x-4,y-2,x,y,x+4,y-2),INK)


def old_city():
    ruined = theme==3
    for x in range(-3,329,35):
        h = r(63,93)
        if ruined:
            bricks(x,h,30,119-h,stone)
            arch(x+14,h+12,10,115-h-12)
            for i in range(0,30,5):
                rect(x+i,h-6,5,r(4,14),tone(stone,.72))
            d.line((x+20,h,x+15,h+7,x+20,h+12),'#9ef1d0')
        else:
            bricks(x,h,32,120-h,stone)
            d.polygon([(x-3,h),(x+15,h-19),(x+34,h)],'#723244')
            for i in range(5):
                rect(x+3*i,h-i*3,31-6*i,2,'#cd5133')
            arch(x+15,h+9,7,112-h-9)
            rect(x+12,h+8,7,10,GOLD)
            if x%2:
                flame(x+7,h-6,25)
                flame(x+22,h,17)
    for x in (18,295):
        if ruined:
            d.line((x,120,x-3,76,x+6,45),INK,7)
            for j in range(7):
                a = x+r(-30,30)
                d.line((x,88-j*5,a,63-j*5,a+4,54-j*5),INK,3)
        else:
            elm(x,121,32)
    if ruined:
        # Memorial stone with an engraved list
        rect(139,50,42,73,INK)
        rect(142,51,36,70,'#425463')
        d.polygon([(139,51),(160,36),(180,51)],INK)
        for j in range(12):
            for a in (146,162):
                rect(a,61+j*4,r(6,12),1,'#8fb2ae')
        for j in range(3):
            rect(137-j*4,110+j*4,46+j*8,4,'#283744')
            rect(137-j*4,110+j*4,46+j*8,1,'#87a79d')
    for _ in range(170):
        rect(r(0,319),r(0,123),1,r(1,3),'#b3dfd7' if ruined else '#ffb236')


def duel():
    start(320,180,floor)
    sky()
    if theme==0:
        bricks(0,0,320,124,stone,9)
        for x in (48,160,272):
            arch(x,66,33,54,True)
            rect(x-6,85,12,11,'#975739')
            oval(x,89,2,2,INK)
            rect(x-1,89,3,5,INK)
        for x in (112,208):
            banner(x,18,11,46)
        columns()
    elif theme in (1,4):
        fortress()
    elif theme==2:
        bricks(0,57,320,67,stone,8)
        for x in (50,270):
            bricks(x-27,24,54,98,stone)
            d.polygon([(x-32,25),(x,1),(x+32,25)],'#282757')
            banner(x,30,13,52)
        arch(160,78,43,45,True)
        for j in range(3):
            rect(151,48+j*4,18,2,GOLD)
        for x in (110,210):
            banner(x,60,8,27)
            flame(x,108,15)
    elif theme==5:
        harbor()
    else:
        old_city()
    base = road if theme in (1,5) else floor
    rect(0,123,320,58,base)
    if theme in (0,2,3,5,6):
        for j in range(6):
            y = 123+j*10
            rect(0,y,320,2,tone(base,.54))
            rect(0,y+2,320,1,tone(base,1.36))
            for x in range(j%2*21,320,42 if theme!=5 else 96):
                d.line((x,y,x+(x-160)//14,y+10),tone(base,.54))
        if theme==2:
            d.polygon([(113,123),(207,123),(251,179),(69,179)],road)
            for i in (0,4):
                d.line((113+i,123,69+i,179),GOLD)
                d.line((207-i,123,251-i,179),GOLD)
    for _ in range(340):
        x,y = r(0,319),r(125,179)
        color = '#effaff' if theme==4 and y<130 else tone(base,choice([.87,1.1]))
        if theme!=2 or abs(x-160)>95:
            rect(x,y,r(1,10),1,color)
    if theme==0:
        for j in range(10):
            rect(0,160+j*2,320,2,tone(base,.92-j*.036))
    if theme==5:
        for x in (0,302):
            rect(x,112,18,19,INK)
            rect(x+1,113,16,16,'#955339')
            d.line((x+2,114,x+15,128),GOLD,2)
            d.line((x+15,114,x+2,128),GOLD,2)
    img.resize((640,360),Image.Resampling.NEAREST).save(OUT/(NAMES[theme]+'.png'))


if __name__=='__main__':
    palettes = PALETTES + [entry[1] for entry in REGIONS]
    sheet = Image.new('RGB',(512,128*len(palettes)))
    for theme,palette in enumerate(palettes):
        rng = Random(534+theme)
        r, choice = rng.randint, rng.choice
        floor,road,stone,leaf,water,cloth = ['#'+c for c in palette.split()]
        terrain(sheet)
        if theme < 7:
            duel()
        else:
            name, _, sky_colors = REGIONS[theme-7]
            paint(name, sky_colors, rng).save(OUT/(name+'.png'))
    sheet.save(OUT/'terrain.png')
