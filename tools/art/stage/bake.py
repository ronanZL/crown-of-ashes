"""原创战斗纸偶。仅借用立绘色卡，像素坐标独立于地图与立绘。Python + Pillow."""
from math import sin, cos, tau
from pathlib import Path
from runpy import run_path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'game/assets/stage'
palette = run_path(str(ROOT / 'tools/art/portraits/bake.py'))
dark, lit = palette['dark'], palette['lit']
ink, ivory, gold, bronze = '#16152c', '#fff4cf', '#ffce64', '#a25832'
steel, shade, gleam = '#9eb5d3', '#465273', '#e2f9ff'
leather, boot, gem = '#854138', '#382338', '#48def4'


def start(w=64, h=64):
    global tile, d
    tile = Image.new('RGBA', (w, h))
    d = ImageDraw.Draw(tile)


def put(sheet, col, row):
    outline = Image.new('RGBA', tile.size, ink)
    outline.putalpha(tile.getchannel('A').filter(ImageFilter.MaxFilter(3)))
    outline.alpha_composite(tile)
    sheet.paste(outline, (col*tile.width, row*tile.height))


def p(c, *xy):
    d.polygon(xy, c)


def l(c, w, *xy):
    d.line(xy, c, width=w, joint='curve')


def o(c, x, y, a, b):
    d.ellipse((x-a, y-b, x+a, y+b), c)


def jewel(x, y, c):
    p(ink, x-4,y, x,y-5, x+4,y, x,y+5)
    p(gold, x-3,y, x,y-4, x+3,y, x,y+4)
    p(c, x-2,y, x,y-3, x+2,y, x,y+2)
    l(ivory, 1, x-1,y, x,y-2)


def uniform(row, spec):
    hair, cloth, trim, eye, tone, face, cut, suit = spec.split()
    h, c, t, e = ['#'+v for v in (hair,cloth,trim,eye)]
    skin = palette['SKIN'][int(tone)]
    plate = suit in ('plate','heavy','scale','knight','machine','royal')
    mail = steel if plate else c
    # 侧脸、刘海与盔缨。锚点为颈部 (24,30)。
    start()
    o(dark(h),23,18,11,10)
    p(dark(skin),18,16,34,13,34,20,36,22,34,23,33,28,28,29,25,32,21,32)
    p(skin,21,17,33,16,33,20,35,22,33,22,32,27,29,28,23,25)
    l(ivory,1,34,22,35,22)
    l(boot,1,31,24,33,24)
    l(ink,1,27,17,32,19,34,18)
    l(ivory,3,28,21,32,21)
    l(e,2,31,20,31,22)
    l(ink,1,28,19,33,19,32,21)
    if face in ('elder','veteran','wide'):
        p(dark(h),23,22,29,26,33,25,32,30,29,32,24,28)
        l(h,1,26,26,30,29,32,28)
    o(h,22,14,10,7)
    p(h,13,16,8,9,17,11,20,5,23,9,33,9,38,14,34,13,35,17,30,13,26,20,25,16,21,24,20,21,15,29,15,24,10,25)
    if cut in ('braid','long','tail','waves','curls','bun'):
        o(dark(h),12,14,6,6)
        l(t,2,15,11,15,17)
        for j in range(6):
            x = 9+round(3*sin(j*1.4))
            o(dark(h),x,18+4*j,4,4)
            o(h,x-1,17+4*j,3,3)
            l(lit(h),1,x-2,16+4*j,x,15+4*j)
            if cut == 'bun':
                break
    if cut in ('swept','spikes','mop'):
        p(h,13,23,6,19,12,19,5,13,13,14,8,5,20,11,16,4,27,9,31,5,31,12)
        l(lit(h),1,11,9,17,13,15,9)
    for x in (14,19,24,29):
        l(lit(h),2,x,13,x+2,11,x+3,11)
        l(dark(h),1,x-2,21,x+1,16)
    l(t,2,17,22,19,25)
    if suit == 'royal':
        p(bronze,16,16,14,10,20,13,23,7,26,13,33,10,32,14)
        l(t,2,16,14,23,14,32,12)
        jewel(23,13,gem)
    if suit == 'helm':
        o(shade,23,16,12,10)
        p(steel,13,15,17,9,24,7,32,10,35,15,24,13)
        l(gleam,2,17,11,23,8,29,10)
        p(shade,13,17,24,17,25,23,20,29,16,25)
        p(ink,26,21,34,20,36,26,30,30,25,26)
        for x in (28,31,34):
            l(steel,1,x,23,x,26)
        l(t,2,13,17,28,16,36,17)
        p(dark(c),23,9,19,4,9,3,2,10,10,8,6,12,16,7)
        l(c,2,4,7,11,3,18,4,23,9)
        jewel(20,17,c)
    put(parts,0,row)

    # 胸甲与腰带。腰锚 (24,32)。
    start()
    p(dark(c),13,11,22,8,32,11,36,19,31,29,34,36,16,36,17,26)
    p(dark(mail),14,11,31,11,36,18,31,25,23,27,16,22)
    p(mail,18,12,30,12,35,18,30,22,24,24,20,21)
    l(lit(mail),2,21,16,31,15,34,18)
    l(t,1,17,20,24,25,32,22)
    l(ink,2,16,27,32,25)
    l(leather,3,16,30,32,28)
    l(gold,1,17,28,31,26)
    jewel(28,29,t)
    p(dark(c),12,8,29,7,34,11,28,16,15,13)
    l(c,3,13,9,26,12,32,10)
    l(lit(c),1,14,8,26,10,31,9)
    jewel(26,14,t)
    put(parts,1,row)
    # 袖、护臂、大腿、胫甲，原点 (16,8)，轴向下方。
    for k, color in enumerate((c,mail,boot,shade)):
        start()
        length = (13,13,16,16)[k]
        end = 8+length
        p(dark(color),11,6,17,4,21,7,20,end,13,end+1)
        p(color,14,6,19,6,20,11,18,end,15,end)
        l(lit(color),1,18,7,19,10,18,end-2)
        if k != 2:
            l(t,2,12,10,16,12,21,10)
            l(dark(color),1,13,14,17,16,20,14)
            l(t,1,13,end-2,19,end-2)
        if k == 3:
            o(mail,16,9,5,5)
            l(lit(mail),2,13,8,16,5,19,7)
            l(t,1,12,11,16,14,21,11)
        put(parts,2+k,row)
    start()
    p(boot,10,6,20,6,22,10,29,13,29,16,10,16)
    p(leather,12,7,19,7,23,13,12,13)
    l(mail,2,20,11,24,11,28,13)
    l(t,1,10,15,29,15)
    put(parts,6,row)
    start()
    o(boot,16,8,5,5)
    o(leather,17,7,4,3)
    l(t,1,14,7,15,5,20,5)
    l(ink,1,16,9,20,9)
    put(parts,7,row)
    start()
    width = 10 if plate else 7
    o(dark(mail),16,9,width,7)
    p(mail,16-width,10,11,4,18,3,23,7,21,10,13,12)
    l(lit(mail),2,10,7,14,4,19,4,22,6)
    l(t,2,16-width,11,13,14,22,11)
    l(ink,1,10,16,19,15,23,13)
    if plate:
        jewel(16,10,c)
    put(parts,8,row)
    # 战袍与斗篷分别随腰和肩摆动。
    start()
    bottom = 59 if suit in ('veil','scholar','wrap','dancer','leaf') else 47
    p(dark(c),15,32,32,30,38,bottom-6,28,bottom,20,bottom-5,7,bottom-2)
    p(c,17,32,26,32,21,bottom-8,10,bottom-5)
    p(c,28,32,32,32,36,bottom-8,31,bottom-6)
    l(t,2,8,bottom-4,20,bottom-7,28,bottom-2,37,bottom-8)
    if plate:
        for j in range(3):
            l(shade,3,14-j,33+4*j,21-j,35+4*j,26-j,33+4*j)
            l(steel,1,14-j,32+4*j,21-j,34+4*j,26-j,32+4*j)
    put(parts,9,row)
    start()
    p(dark(c),53,7,56,14,35,46,7,53,15,46,3,47,21,34,34,15)
    p(c,52,8,32,31,12,42,24,32,35,16)
    p(c,47,19,33,43,17,47,31,36)
    l(t,2,5,46,18,44,12,51,35,45,47,26)
    l(lit(c),1,19,36,35,17,48,11)
    l(lit(c),1,22,42,36,32,44,21)
    jewel(31,39,t)
    put(parts,10,row)
    # 箭筒、重甲护肩和龙角叠层。
    start()
    for x in (9,14,19):
        l(bronze,2,x,9,x,34)
        p(t,x-3,2,x,6,x+2,3,x+2,12,x,15,x-3,11)
        l(ivory,1,x,5,x,12)
    p(boot,5,17,23,17,21,49,8,49)
    p(leather,9,17,21,17,20,47,10,47)
    l(t,2,5,18,23,18)
    l(t,2,7,44,20,44)
    jewel(13,28,c)
    put(parts,11,row)
    start()
    p(shade,2,11,6,3,19,1,28,6,26,18,12,23,4,18)
    p(steel,3,11,6,4,19,2,26,7,22,12,12,15)
    l(gleam,2,5,8,9,4,20,3,25,6)
    l(t,2,3,11,12,16,26,11)
    l(steel,2,5,16,12,20,25,16)
    jewel(14,10,c)
    put(parts,12,row)
    start()
    p(bronze,20,22,9,17,2,2,14,12,23,14)
    p(gold,20,18,11,16,3,4,14,12,21,14)
    l(ivory,1,4,5,13,13,21,14)
    jewel(20,18,'#ef4128')
    put(parts,13,row)


enemies = ['693745 b42f43 ffc357 e75434 2 wide crop helm',
           '4d3540 a52b47 ffd278 a34542 3 lad tail hunter',
           '5a3543 c43e30 ffea9c f68437 3 wide spikes fighter',
           '39324b 953259 f3a55d d93929 1 sly fringe scholar',
           '685342 348491 ddb967 329fa7 2 lad mop plate']
cast = palette['CAST'] + enemies
parts = Image.new('RGBA',(64*14,64*len(cast)))
for n, spec in enumerate(cast):
    uniform(n,spec)
parts.save(OUT/'company.png')

# 兵器沿正 X，握柄 (40,48)；弓弦由引擎随拉弓手绘制。
weapons = Image.new('RGBA',(128,96*8))
for n in range(8):
    start(128,96)
    if n in (0,1,2,5,6,7):
        a,b = [(28,51),(4,93),(16,86),(0,0),(0,0),(25,74),(13,78),(26,67)][n]
        l(boot,5,a,48,b,48)
        l(leather,3,a,48,b,48)
        l(gold,1,a,47,b,47)
        for x in range(34,47,3):
            l(bronze,1,x,46,x+2,50)
        jewel(a,48,gem)
    if n in (0,1):
        x = 51 if n == 0 else 97
        tip = 102 if n == 0 else 119
        p(shade,x,43,tip-12,45,tip,48,tip-12,51,x,53)
        p(gleam,x,43,tip-12,45,tip,48,x,48)
        l(steel,1,x,52,tip-11,50,tip,48)
        l(steel,1,x,46,x+16,46,x+21,48)
        p(bronze,x-3,48,x+4,36,x+5,43,x+2,48,x+5,53,x+4,60)
        l(gold,2,x+4,37,x-2,48,x+4,58)
        jewel(x,48,gem)
        if n == 1:
            l(gold,3,91,48,97,48)
            p('#bd2544',83,49,81,58,53,62,62,56,50,54)
            l('#ff8052',2,58,54,78,53,83,49)
            l(gold,2,85,45,85,51)
    elif n == 2:
        p(shade,72,45,67,34,87,39,90,47,84,54,98,69,81,73,64,68,57,61,72,60)
        p(steel,76,46,71,37,85,41,88,47,82,54,94,68,79,69,64,64,75,63)
        l(gleam,3,60,63,71,69,83,71,96,69)
        l(gold,2,71,61,81,59,89,61)
        l(gleam,2,69,35,86,40,89,45)
        jewel(80,48,'#ff7142')
    elif n == 3:
        for side in (-1,1):
            pts = (40,48,45,48+14*side,41,48+24*side,28,48+33*side,25,48+39*side)
            l(boot,6,*pts)
            l(bronze,4,*pts)
            l(gold,2,*pts)
            l(ivory,1,47,48+14*side,43,48+24*side,30,48+33*side)
            jewel(44,48+18*side,gem)
        l(leather,5,40,42,40,54)
    elif n == 4:
        p(bronze,29,39,42,41,49,38,53,44,52,55,42,57,29,54,34,49)
        p(gold,32,41,41,43,48,40,51,45,49,52,43,54,32,53,36,48)
        for y in (42,46,50,54):
            l(shade,3,46,y,52,y)
            l(gleam,1,47,y-1,52,y-1)
        jewel(40,48,'#e6402a')
    else:
        color = (gem,'#8affba','#ff7042')[n-5]
        for s in (-1,1):
            l(bronze,5,b-10,48,b+1,48+s*10,b+12,48+s*6)
            l(gold,2,b-10,47,b+1,47+s*10,b+12,47+s*6)
        p(color,b-4,48,b+4,41,b+15,48,b+4,55)
        l(ivory,2,b-2,48,b+4,43,b+9,46)
        if n == 6:
            o(bronze,82,48,13,13)
            o(gold,82,48,12,12)
            o(ink,82,48,10,10)
            l(ivory,2,72,44,76,39,82,37,89,40)
            l(gold,2,82,32,82,64)
            jewel(82,48,color)
        if n == 7:
            for side in (-1,1):
                p(bronze,63,48,69,48+side*14,91,48+side*19,78,48+side*10,85,48+side*7)
                l(gold,2,63,48,70,48+side*13,88,48+side*18)
                l('#e8412c',2,71,48+side*10,80,48+side*12)
            jewel(72,48,color)
    put(weapons,0,n)
weapons.save(OUT/'arms.png')

# 鞍点 (72,55)，蹄底 y=110。四足错相踏步，翼、尾和头颈独立起伏。
beasts = Image.new('RGBA',(160*16,120*8))
for n,color in enumerate(('96503b','b84a38','77889f','bc7445','686880','c4deef','428c82','ab713e')):
    c = '#'+color
    hi,lo = lit(c),dark(c)
    bird, wolf, elk, tank = n==1,n==2,n==3,n==4
    flying = n>=5
    for f in range(16):
        start(160,120)
        phase = f*tau/8
        run = f>=8
        lift = round(sin(phase)*(3 if run else 1.6))
        tail = 70+round(cos(phase)*6)
        p(lo,49,63,31,57,18,tail,4,tail+9,16,tail+9,9,tail+14,29,tail+8,38,67,48,71)
        l(c,3,44,63,32,60,18,tail+3,10,tail+6)
        l(hi,1,34,60,21,tail,16,tail+2)
        for side in (-1,1):
            for front in ((1,) if bird else (-1,1)):
                x = (71 if bird else 71+front*21)+side*4
                a = phase+(3.14 if side<0 else 0)+front*0.7
                stride = round(sin(a)*19) if run else side*8
                y = 107-(round(max(0,cos(a))*14) if run else 0)
                knee = x+front*6+stride//2
                leg = (x,70,knee,90 if not run else y-16,x+stride,y)
                w = 15 if tank else 8
                l(lo,w+3,*leg)
                if side>0:
                    l(c,w,*leg)
                    l(hi,2,x+2,76,knee+3,88 if not run else y-16)
                o(lo,knee,90 if not run else y-16,w//2,w//2)
                l(gold,2,x+stride-4,y-4,x+stride+4,y-4)
                p(boot,x+stride-5,y-2,x+stride+5,y-2,x+stride+9,y+3,x+stride-5,y+3)
                l(steel,1,x+stride,y-1,x+stride+6,y+1)
            if side<0:
                o(lo,70,71,37,19 if tank else 15)
                o(c,70,68,35,15)
                o(c,48,70,15,15)
                o(c,92,71,14,14)
                l(hi,3,36,67,42,59,54,56,80,57)
        # 颈部与侧面头骨
        x = 122 if wolf or tank else 114
        y = (28 if bird else 62 if wolf or tank else 40)+lift
        width = 9 if bird else 30 if tank else 19
        l(lo,width+5,90,73,x-8,y+3,x+3,y)
        l(c,width,91,68,x-8,y,x+4,y)
        l(hi,3,91,62,x-10,y-4,x,y-6)
        if not bird:
            p(lo,84,56,x-13,y-10,x,y-6,x-16,y+14,90,53,82,61)
            for j in range(4):
                l(hi,1,86+j*4,52-j*5,x-11+j*3,y-8)
            p(c,x-9,y-5,x-11,y-21,x+1,y-8,x+6,y-18,x+7,y-4)
            l(lo,2,x-8,y-15,x-5,y-7)
        o(c,x+2,y,12,10)
        p(c,x+4,y-8,x+24,y+6,x+21,y+14,x+2,y+10)
        p(lo,x-4,y+5,x+20,y+11,x+22,y+15,x+2,y+12)
        if bird or n==7:
            p(gold,x+8,y-2,x+22,y+2,x+27,y+12,x+18,y+8,x+8,y+9)
            l(ivory,2,x+10,y-1,x+21,y+3)
            p(gleam,x+7,y-7,x-18,y-15,x-10,y-5,x-18,y-6,x-8,y+1)
        else:
            o(boot,x+20,y+8,3,2)
            l(leather,3,x+14,y,x+9,y+11,x-3,y+13,83,67)
            l(gold,1,x+14,y,x+9,y+11,x-3,y+13,83,67)
        if elk:
            for j in (0,13):
                l(bronze,4,x-4+j,y-5,x-22+j,y-23,x-19+j,y-35)
                l(ivory,2,x-4+j,y-5,x-22+j,y-23,x-19+j,y-35)
                l(gold,2,x-17+j,y-18,x-31+j,y-25,x-34+j,y-32)
        if tank or n==6:
            p(steel,x+11,y+1,x+27,y-19,x+22,y+6)
            l(ivory,2,x+11,y+1,x+27,y-19)
        if wolf or n==6:
            p(ivory,x+14,y+10,x+16,y+17,x+19,y+11)
        l(ink,3,x+2,y-3,x+9,y)
        l(ivory,1,x+4,y-1,x+7,y)
        l(gold,2,x-5,y-8,x-2,y+7)
        jewel(x-3,y+3,gem)
        if flying:
            tip = 31+round(sin(phase)*14)
            for j in range(8):
                feather = '#488c85' if n==6 else '#bfd3ec' if n==5 else '#b77947'
                x,y = 5+j*5,tip+31-j*6
                p(dark(feather),66,60,x,y,x+8,y+12,57,73)
                p(feather,63,57,x+1,y+1,x+12,y+10,55,69)
                l(lit(feather),2,62,57,x+2,y+1)
            for j in range(5):
                x,y = 28+j*6,tip+24-j*4
                p(dark(feather),69,56,x,y,x+7,y+9,55,68)
                p(feather,65,55,x+1,y+1,x+11,y+8,57,64)
                l(lit(feather),2,63,55,x+1,y+1)
        p(boot,50,56,87,55,89,78,66,88,48,78)
        p('#283459',51,57,85,57,86,77,66,85,50,77)
        l(gold,2,50,75,66,83,86,75)
        l(bronze,5,52,54,68,57,86,54)
        jewel(55,69,gem)
        put(beasts,f,n)
beasts.save(OUT/'mounts.png')
