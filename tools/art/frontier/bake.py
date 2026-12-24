"""Run python tools/art/frontier/bake.py with Pillow 13.0.0."""
import re
from math import sin
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw
from actors import company

game = Path(__file__).resolve().parents[3] / 'game'
out = game / 'assets/frontier'
contract = (game / 'core/contracts/frontier.gd').read_text('utf8')
rng = Random(88)
r, pick = rng.randint, rng.choice
ink, gold, light = '#292038', '#fbb451', '#fff2af'


def box(x,y,w,h,c):
    d.rectangle((x,y,x+w-1,y+h-1),c)


def oval(x,y,w,h,c):
    d.ellipse((x-w,y-h,x+w,y+h),c)


def flag(x,y,w):
    box(x-1,y,2,2*w,ink)
    box(x,y,1,2*w,gold)
    for i in range(w):
        a = y+int(1.6*sin(5*i/w))
        h = w*2//3 + (abs(i-w//2)//3 if i>w//2 else 0)
        box(x+i+1,a,1,h, '#ab2542' if i*3//w!=1 else '#711e40')
        box(x+i+1,a,1,1,'#ff7755')
        box(x+i+1,a+h-2,1,1,gold)
    oval(x,y-1,1,1,light)
    d.polygon([(x+w//2,y+1),(x+w//2+2,y+4),(x+w//2,y+6),(x+w//2-2,y+4)],light)


def pine(x,y,h,snow):
    box(x-1,y-h//2,3,h//2,'#463049')
    for j in range(3):
        b = y-h*j//5-3
        a = b-h//2
        w = h*(5-j)//16
        for k,c in enumerate(('#253658','#245666','#498883','#90babe','#d6eef8','#ffffff') if snow
                             else ('#283642','#265146','#38805b','#71a449','#bfcf57')):
            z = w-k
            if z<1:
                break
            p = b-k*2
            d.polygon([(x,a),(x+z,p),(x,p+2),(x-z,p)],c)
            for i in range(4):
                dx = r(-z,z)
                box(x+dx,p+1-abs(dx)//3,2,r(1,3),c)


def rubble(x,y,snow):
    for dx,dy,w in [(-7,0,8),(4,-3,10),(9,6,6),(-3,7,8)]:
        a,b = x+dx,y+dy
        d.polygon([(a-w,b+4),(a-w+2,b-4),(a+2,b-w),(a+w,b),(a+w-1,b+6),(a-3,b+8)],'#393449')
        d.polygon([(a-w+1,b+4),(a-w+2,b-4),(a+2,b-w),(a+4,b),(a-3,b+6)],'#71748b')
        d.polygon([(a-w+1,b-1),(a-2,b-w),(a+3,b-w),(a+w,b-1),(a,b-3),(a-4,b+1)],'#e8f8ff' if snow else '#b6a490')


def masonry(x,y,n,m):
    box(x,y,n*10,m*5,'#302b44')
    for j in range(m):
        for i in range(n+j%2):
            a,b = x+10*i-5*(j%2),y+5*j
            w = min(x+n*10,a+9)-max(x,a)
            box(max(x,a),b,w,4,pick(['#58506a','#504962','#645972']))
            box(max(x,a),b,w,1,'#877681')
    for i in range(n):
        a = x+i*10
        box(a,y-5,7,6,'#3a344f')
        box(a,y-5,6,4,'#9a8290')
        box(a,y-5,7,1,'#f4bd87')
    box(x,y+1,10*n,1,'#b59585')


def landmark(key,x,y):
    oval(x,y+9,15,5,'#49334a')
    if key in ('REFUGEES','HAVEN','DEPOT'):
        snow = key=='DEPOT'
        box(x-11,y,23,11,'#864441' if snow else '#ba7546')
        box(x-5,y,9,11,ink)
        d.polygon([(x-15,y+2),(x-5,y-11),(x+6,y-11),(x+15,y+2)],ink)
        d.polygon([(x-13,y),(x-5,y-10),(x+6,y-10),(x+13,y)],'#f5feff' if snow else '#ffe49c')
        d.polygon([(x-10,y),(x-4,y-9),(x,y)],'#c5875a')
        if key=='HAVEN':
            box(x+5,y-9,3,8,'#a83237')
            box(x+3,y-7,7,3,'#a83237')
        elif snow:
            flag(x+4,y-14,10)
        else:
            for i in (-11,7):
                oval(x+i,y+6,3,4,'#79423a')
                oval(x+i,y+4,3,3,'#ffcb87')
    elif key=='CART':
        for i in (-11,-4,3):
            oval(x+i+2,y-2,4,7,'#834738')
            oval(x+i+2,y-4,3,5,'#ffd279')
            box(x+i,y-10,5,2,'#ad6538')
        box(x-14,y,28,8,ink)
        for j in (1,4):
            box(x-13,y+j,26,2,'#c87b3c')
        for i in (-8,8):
            for w,c in [(5,ink),(4,gold),(3,'#683741'),(1,light)]:
                oval(x+i,y+8,w,w,c)
    elif key=='ASH':
        for i in (-4,4):
            d.line((x+i*2,y-9,x-i,y+10),ink,4)
            d.line((x+i*2,y-9,x-i,y+10),light,2)
            box(x-i-4,y+4,9,2,gold)
    else:
        for j in range(3):
            box(x-14+j*2,y+8-j*3,29-j*4,2,'#ffd88a')
        flag(x-7,y-14,15)
        d.polygon([(x-5,y-8),(x,y-6),(x+7,y-8),(x+6,y+1),(x,y+6),(x-5,y+1)],ink)
        d.polygon([(x-4,y-6),(x,y-5),(x+6,y-6),(x+5,y),(x,y+4),(x-4,y)],gold)
        box(x-1,y-4,3,6,"#aa2641")


def field(name,index):
    global d
    rows = re.findall(r'"([.#f=rb]+)"',contract.split('const '+name+':')[1].split('] = [')[1].split(']')[0])
    assert len(rows)==15 and all(len(row)==20 for row in rows)
    img = Image.new('RGB',(640,480),['#7b9b54','#c8ddec','#897477'][index])
    d = ImageDraw.Draw(img)
    snow = index==1
    for _ in range(2200):
        x,y = r(0,639),r(0,479)
        c = pick([['#71934d','#86a250','#95ac57','#709153'],
                  ['#b2cce3','#bad3e8','#dceef7','#d3e8fa'],
                  ['#796674','#947d7b','#a58a7d','#806e75']][index])
        oval(x,y,r(4,23),r(2,8),c)
        for i in range(4):
            box(x+r(-15,15),y+r(-10,10),r(1,5),2,c)
    for i in range(1550):
        x,y = r(0,639),r(0,479)
        c = pick([['#5b804a','#b2bd60','#d5d56a'],['#fffaff','#95b7da'],['#b89d89','#635868']][index])
        box(x,y,r(1,5),1,c)
        if index==0:
            d.line((x,y,x-2,y-3,x+1,y,x+2,y-4),c)
    cells = [(x*32+16,y*32+16,ch) for y,row in enumerate(rows) for x,ch in enumerate(row)]
    for w,c in zip((14,13,11,9),[['#617545','#ad904e','#c49a5e','#daaf6d'],
                                  ['#f7ffff','#96aecb','#938f9f','#afa7a8'],
                                  ['#665363','#d2ab81','#766472','#b69481']][index]):
        for x,y,ch in cells:
            if ch!='=':
                continue
            oval(x,y,w,w,c)
            for a,b in [(0,1),(1,0),(0,-1),(-1,0)]:
                u,v = x//32+a,y//32+b
                if 0<=u<20 and 0<=v<15 and rows[v][u] in '=b':
                    d.line((x,y,x+16*a,y+16*b),c,w*2+1)
                    if a==1 and ch=="=" and v<14 and rows[v][u]=="=" and rows[v+1][u-1:u+1]=="==":
                        box(x,y,32,32,c)
    for x,y,ch in cells:
        if ch=='=':
            for i in range(16):
                box(x+r(-11,9),y+r(-11,11),r(1,4),1,pick([['#ae804e','#f1c684'],['#797991','#d4c9be'],['#8b716e','#d8b294']][index]))
            if snow and y//32==7:
                for j in (-6,5):
                    box(x-16,y+j,32,2,'#837f8c')
                    box(x-16,y+j+2,32,1,'#cfc2b5')
    if index==0:
        for y in range(480):
            box(256,y,64,1,'#287895')
            for side in (-1,1):
                width = int(3*sin(y/11)+2*sin(y/6))+r(7,9)
                for n,c in [(width+6,'#389da5'),(width,'#83d6be'),(width-2,'#f7edb4'),(width-3,'#5a4d42'),(width-5,'#739044')]:
                    if n>0:
                        box(256 if side<0 else 320-n,y,n,1,c)
        for _ in range(600):
            box(r(268,303),r(0,479),r(1,8),1,pick(['#61bdc1','#26678a','#3897a7','#bcf5da']))
    for x,y,ch in cells:
        if ch=='f':
            oval(x,y+11,15,5,['#446243','#7699bf','#514658'][index])
            for dx,dy,h in [(-7,-3,24),(7,0,26),(0,3,29)]:
                pine(x+dx,y+dy+12,h,snow)
        if ch=='#':
            if index==2:
                box(x-16,y-16,32,32,ink)
                masonry(x-15,y-10,3,5)
                if (x//32+y//32)%3==0:
                    flag(x-6,y-11,12)
                else:
                    box(x-2,y-6,4,13,ink)
                    box(x-4,y-3,8,2,ink)
            else:
                rubble(x,y,snow)
    for key in [['REFUGEES','ASH','HAVEN'],['CART','DEPOT'],['CITADEL']][index]:
        u,v = map(int,re.search(r'const '+key+r' := Vector2i\((\d+),(\d+)\)',contract).groups())
        landmark(key,u*32+16,v*32+16)
    if index==0:
        bridges = [(x-16,y-16) for x,y,ch in cells if ch=='b' and rows[y//32][x//32-1]!='b']
        for x,y in reversed(bridges):
            if y==bridges[0][1]:
                broken = img.copy()
                brush = ImageDraw.Draw(broken)
                for side in (-1,1):
                    for j in range(1,30,3):
                        a = x if side==1 else x+63
                        b = a+side*r(4,17)
                        brush.line((a,y+j,b,y+j),ink,3)
                        brush.line((a,y+j-1,b-side*2,y+j-1),'#ca834c')
                broken.save(out/'broken.png')
            box(x,y,64,32,ink)
            for i in range(x,x+64,4):
                box(i,y+2,3,27,pick(['#b57447','#da9955','#c08750']))
                box(i,y+4,1,22,'#f9c774')
            for j in (2,27):
                box(x,y+j,64,3,'#663e38')
                box(x,y+j,64,1,gold)
                for i in range(x+2,x+62,11):
                    oval(i,y+j,2,2,ink)
                    oval(i,y+j-1,1,1,light)
    img.save(out/(name.lower()+'.png'))


def backdrop(index):
    global d
    img = Image.new('RGB',(320,180))
    d = ImageDraw.Draw(img)
    sky,far,near,base,shade,lit = [
        ('#725786 #a06886 #cb8280 #ffac76 #ffd483 #ffe4a6','#ac6066','#6b445d','#b37550','#79454a','#e29a57'),
        ('#394375 #50629b #798fc0 #b3cde4 #e1eff9 #f5ffff','#889cc4','#485580','#bfdaf4','#788cbb','#f4ffff'),
        ('#383058 #63456e #a3536a #df6763 #ff915e #ffbc72','#8a4b62','#442f50','#976367','#5a4058','#d59370')
    ][index]
    for j,c in enumerate(sky.split()):
        box(0,j*14,320,30,c)
        for _ in range(20):
            box(r(0,319),j*14- r(1,5),r(2,37),1,c)
    oval(216,48,20,20,'#fffef4' if index==1 else '#fff7ad')
    for i in range(40):
        x,y = r(-10,319),r(22,71)
        box(x,y,r(8,42),1,lit)
    for i in range(-30,360,39):
        h = r(17,46) if index==1 else r(45,65)
        d.polygon([(i-61,95),(i-14,h+9),(i-9,h+10),(i,h),(i+53,95)],far)
        if index==1:
            d.polygon([(i-14,h+9),(i-9,h+10),(i,h),(i+15,h+15),(i+4,h+9),(i+7,h+17),(i-2,h+8),(i-7,h+15)],'#e0edf9')
    for x in range(-5,330,4):
        y = int(73+10*sin(x/33)+7*sin(x/81))+r(-4,3)
        d.polygon([(x-9,98),(x,y),(x+10,98)],near)
    box(0,95,320,85,base)
    if index==0:
        box(0,89,320,34,'#44758b')
        for _ in range(310):
            box(r(0,319),r(89,123),r(2,12),1,pick(['#75a6ac','#ffba78','#355472']))
        for x in range(0,320,36):
            box(x,77,6,26,'#4c3242')
            d.line((x+2,96,x+21,81),near,4)
            d.line((x+2,96,x-15,81),near,4)
            box(x,66,4,12,ink)
            box(x,66,4,2,gold)
        for y in (69,74,77,80):
            box(0,y,320,3,ink)
            box(0,y,320,1,lit)
        for x in (0,35,293,318):
            pine(x,123,r(50,94),False)
    elif index==1:
        for x in range(-5,340,9):
            pine(x,r(98,109),int(20+abs(x-160)/4)+r(0,25),True)
        for x in (0,15,305,320):
            pine(x,132,112,True)
        for _ in range(280):
            box(r(0,319),r(0,118),1,1,'#ffffff')
    else:
        masonry(0,80,32,8)
        for x in (10,67,222,280):
            flag(x+9,18,24)
            masonry(x,46,3,15)
            box(x+11,55,7,19,ink)
            box(x+12,56,2,16,'#ffab54')
            d.polygon([(x+6,80),(x+24,80),(x+24,106),(x+15,115),(x+6,106)],'#932844')
            d.polygon([(x+15,84),(x+20,94),(x+15,104),(x+10,94)],gold)
        for j in range(4):
            box(0,116+3*j,320,3,near)
            box(0,116+3*j,320,1,lit)
    for i in range(390):
        x,y = r(-9,318),r(123 if index!=2 else 128,179)
        box(x,y,r(1,18),r(1,2),pick([lit,shade,base]))
    if index==2:
        for j in range(5):
            y = 130+j*10
            box(0,y,320,1,shade)
            box(0,y+1,320,1,lit)
            for x in range(j%2*15,320,35):
                d.line((x,y,x+(x-160)//15,y+10),shade)
    else:
        for x in range(-4,330,10):
            y = r(168,184)
            oval(x,y,17,6,shade)
            if index==0:
                for i in range(7):
                    d.line((x,y,x+r(-9,9),y-r(5,16)),near,2)
            else:
                oval(x,y-2,16,5,lit)
    img.resize((640,360),Image.Resampling.NEAREST).save(out/f'duel_{index+2}.png')


if __name__=='__main__':
    for index,name in enumerate(('BRIDGE','NORTH','KEEP')):
        field(name,index)
        backdrop(index)
    company().save(out/'company.png')
