"""Build separate synchronized mount, uniform and weapon layers."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'frontier'))
import actors as art

MOUNTS = ['horse','bird','wolf','stag','rhino','pegasus','red','griffin']
WEAPONS = ['sword','lance','axe','bow','fists','book','staff','stone']
# IDs 1–5, then 6–34 from the project's original sprite palette, then two militia.
COSTUMES = [
    '3b77ca 304ea8 f7c358 crown',
    '785455 4063a3 f3bc4b crest',
    'ffb751 477fcc ffe78a pony',
    'b94c2d 30579c c38945 band',
    'f27932 22846f f2be52 feather',
] + art.CAST + ['7b5544 4574af e4d196 visor', '5b3448 a33046 ffaf42 visor']
STRIDE = [0,0,-4,-1,4,1,-2,2,3,1,-3,0]
BOB = [0,1,0,-1,0,0,1,0,1,1,0,1]
LEAN = [0,0,0,0,0,0,-2,1,2,1,-3,-1]
ink, gold, white = art.ink, art.gold, art.white
box, oval, tint = art.box, art.oval, art.tint


def beast(index, f):
    m = MOUNTS[index]
    b = BOB[f]
    y = 24+b
    d = art.d
    if m != 'bird':
        art.mount(m, STRIDE[f], b, f, '#f3c051')
    if m == 'horse':
        d.line((12,y-2,8,y-2,4,y+4+STRIDE[f]//2), '#562e37', 3)
        d.line((28,y-4,31,y-8,31,y-10), '#5a2f37', 3)
        d.polygon([(29,y-4),(33,y-2),(31,y+4),(27,y+1)], '#33559b')
        d.line((28,y+1,31,y+4,33,y-2),gold)
        box(37,y-7,2,2,white)
    elif m=='bird':
        # Long neck and high beak clear the archer's outstretched hand.
        for j,s in ((18,-1),(25,1)):
            dx = STRIDE[f]*s
            v = 30 if dx>1 else 32
            d.line([(j,y),(j-2+dx,28),(j+dx,v)],'#ec9858',2)
            box(j+dx,v,5,1,gold)
        oval(23,y-1,11,4,'#9b273a')
        oval(25,y-2,9,3,'#ed4932')
        d.line([(30,y-1),(37,y-4),(39,y-12),(38,y-15)],'#aa4333',5)
        d.line([(32,y),(39,y-4),(40,y-13)],'#ffe1a0',2)
        oval(39,y-15,4,3,'#f35b31')
        box(41,y-15,5,2,gold)
        box(40,y-16,2,2,ink)
        box(41,y-16,1,1,white)
        d.line((38,y-17,34,y-20,32,y-19),'#ff6432',2)
        box(36,y-18,4,1,'#ffb450')
        for j,c in enumerate(('#832343','#ce3541','#fa7134','#f8bb56')):
            d.polygon([(20,y),(6+j,y-9+j*3),(10,y-2+j*2)],c)
        for j in range(3):
            d.line((20,y-2+j,12+j,y+j),'#ffbb6d')
    elif m=='wolf':
        d.line((16,y-2,8,y-2,4,y-6-STRIDE[f]//2),'#7988ac',4)
        box(3,y-8-STRIDE[f]//2,3,3,white)
        for j in (0,3,6):
            d.polygon([(31+j//2,y-4),(34,y+j-3),(26+j//2,y+j-1)],white)
        d.polygon([(32,y-4),(31,y-10),(36,y-5)],'#b9d9ed')
        box(39,y-2,4,2,ink)
        box(37,y-3,1,1,'#6affff')
        box(40,y,1,2,white)
    elif m=='stag':
        d.line((30,y,39,y-4),'#a47b5c',5)
        oval(40,y-5,4,3,'#b88358')
        box(41,y-6,2,2,ink)
        box(43,y-4,3,2,'#ffe2b5')
        for k in (37,41):
            d.line((k,y-7,k+2,y-13,k+1,y-18),'#c4ecff',2)
            d.line((k+2,y-12,k+4,y-16),white)
            d.line((k+1,y-14,k-1,y-17),white)
        for x in (14,17,26,28):
            box(x,y-1+x%2,2,1,white)
        d.line((29,y,33,y-3),'#49c597',2)
        box(34,y-3,2,2,gold)
    elif m=='rhino':
        for x in (13,27,32):
            d.polygon([(x-1,y-4),(x+4,y-5),(x+6,y+1),(x+3,y+5),(x-1,y+3)],'#44506c',ink)
            d.line((x,y-3,x+4,y-4,x+5,y), '#a7c7dd',2)
            box(x+1,y,2,2,gold)
        d.polygon([(38,y),(43,y-10),(42,y+1)],'#ffe5b9')
        d.line((38,y-1,43,y-10),white)
        box(36,y-3,2,2,ink)
        box(37,y-3,1,1,'#ff8b4b')
    elif m=='pegasus':
        d.line((28,y-4,31,y-8,30,y-10),'#799cc9',3)
        for k in range(3):
            d.line((14,y-3+k,8,y-2+k,5,y+2+k),'#d1ecff')
        d.line((29,y+1,32,y+4,34,y-1),gold,2)
        box(30,y+1,2,2,'#4aa9d7')
    elif m=='red':
        for j in range(3):
            d.polygon([(26+j,y-3),(28+j,y-9-j),(30+j,y-4)],'#ac3643')
        d.line((29,y-1,33,y-2,31,y+2,29,y+3),'#ffd187')
        d.line((34,y-6,39,y-7,42,y-5),'#ff8350')
        box(37,y-6,2,1,'#ffff8c')
    elif m=='griffin':
        for k in range(3):
            d.polygon([(35,y-8),(29,y-11+k*4),(32,y-4+k*3),(29,y-2+k*3),(36,y-4)],'#fff4ce')
        d.polygon([(38,y-6),(43,y-5),(41,y-1),(40,y-4),(38,y-4)],'#f5992c')
        box(36,y-6,2,1,ink)
        for k in range(2):
            box(33+k*2,y-8,2,1,gold)


def rider(index, f):
    h,c,t,style = COSTUMES[index].split()[:4]
    h,c,t = '#'+h,'#'+c,'#'+t
    x,y = 22+LEAN[f],12+BOB[f]
    shadow = tint(c,.58)
    d = art.d
    flutter = STRIDE[f]//2
    d.polygon([(x-1,y+4),(x-10,y+6+flutter),(x-13,y+11+flutter),(x-2,y+10)],shadow)
    d.line((x-2,y+4,x-10,y+6+flutter,x-12,y+9+flutter),t)
    oval(x,y+7,5,5,c)
    box(x-4,y+9,9,2,ink)
    box(x+2,y+9,2,2,gold)
    box(x-3,y+5,6,1,tint(c,1.35))
    d.line((x,y+11,x+3,y+12,23,y+16),shadow,4)
    box(22,y+15,6,2,ink)
    box(22,y+14,3,1,t)
    oval(x-4,y+6,3,3,c)
    box(x-6,y+4,4,1,t)
    box(x-6,y+9,3,2,art.skin)
    if index+1 in (2,6,9,20,22):
        d.polygon([(x-10,y+4),(x-3,y+3),(x-2,y+10),(x-6,y+13),(x-10,y+10)],c, gold)
        box(x-7,y+5,2,6,t)
        box(x-9,y+7,5,1,t)
    art.head(x,y,h,c,t,style,f>=10)
    if index==0:
        box(x-4,y-4,3,2,gold)
        box(x-2,y-4,1,1,'#df4754')
    elif index==1:
        box(x-2,y+3,6,2,h)
    elif index==3:
        box(x-3,y+3,7,2,'#703136')


def arm(index, f):
    kind = WEAPONS[index]
    x,y = 22+LEAN[f],12+BOB[f]
    u = x+(9 if f in (7,8) else 5 if f in (6,10) else 7)
    v = y+(4 if f in (6,7) else 7)
    if kind=='bow':
        u += 1
    if f==6 and kind in ('sword','lance','axe','staff'):
        u += 4
    if kind=='fists':
        u += 4 if f==8 else 1
        v -= 2
    art.d.line((x+3,y+7,u,v),'#6f4850',3)
    art.d.line((x+3,y+6,u,v-1),'#bcbfdb')
    trim = ['#80d0ff',gold,'#ff8643',gold,'#f0a965','#7bfaff','#87ff88','#b69aff'][index]
    art.weapon(u,v,kind,trim,f)
    if kind=='stone':
        art.d.polygon([(u+1,v-6),(u+4,v-3),(u+1,v),(u-2,v-3)],'#b07eff',white)
    if kind=='bow' and f in (7,8):
        box(40,v,5,1,white)
        box(43,v-1,1,3,white)
    if kind=='fists':
        box(u,v-2,4,1,white)
    box(u-1,v-1,3,3,art.skin)
    box(u-2,v-1,1,3,trim)


def build():
    layers = [(beast,8),(rider,36),(arm,8)]
    sheet = Image.new('RGBA',(12*48,26*40*2))
    for row,(draw,index) in enumerate((fn,j) for fn,n in layers for j in range(n)):
        for f in range(12):
            sprite = Image.new('RGBA',(48,40))
            art.d = ImageDraw.Draw(sprite)
            draw(index,f)
            x,y,u,v = sprite.getbbox()
            assert x>0 and y>0 and u<48 and v<35,(row,f,sprite.getbbox())
            mask = sprite.getchannel('A')
            outlined = Image.new('RGBA',sprite.size,ink)
            outlined.putalpha(mask.filter(ImageFilter.MaxFilter(3)))
            if f==10:
                sprite = Image.blend(sprite,Image.new('RGBA',sprite.size,'#ff8260'),.42)
                sprite.putalpha(mask)
            outlined.alpha_composite(sprite)
            if draw==beast:
                shadow = Image.new('RGBA',sprite.size)
                ImageDraw.Draw(shadow).ellipse((10,31,37,34),'#18152a84')
                shadow.alpha_composite(outlined)
                outlined = shadow
            sheet.paste(outlined,(f*48,row*40))
    return sheet
