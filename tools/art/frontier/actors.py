"""ID order starts at 06. Hair, uniform, trim, silhouette, weapon, mount."""
from PIL import Image, ImageDraw, ImageColor

CAST = """
e88e44 3969a0 ffc352 crest lance horse
915541 377987 9affed cap book -
edb2cf 644bb0 ffd56e witch book -
683741 586988 ffc65d visor lance -
ffe998 e0ebfa 56dec1 veil staff -
844364 353557 e44d50 hood knife -
fa953c 378379 f5b349 spikes axe -
bf4146 5065a1 ffb562 pony lance -
552c37 b34238 ffe390 band fists -
f7cf65 46589b fff6c0 wing sword griffin
ae5144 3c9189 ffe781 feather bow bird
482557 db465f ffdf71 ribbons saber -
659cf6 e6e3ff ffd963 crown staff -
9adbb1 2d8c67 cfff70 horns orb stag
c3b2aa 47385c f4ab4b beard lance -
ffe18d b63450 ffe274 crown lance red
654337 687289 f68f4d visor axe rhino
602669 365796 9cffff veil book horse
b2c6cb 9c3240 f2d0a3 band lance -
332d4c 504568 fa4862 crest lance black
8cf3ea 596fc1 ffe694 horns stone -
d5d2dc 39596b f2c477 bun saber -
c0a2f2 47365f d5fb81 witch skull -
e3eeff 47788c 51ffff gears fists -
d9e3ed 467d94 ffbb57 beard lance wolf
f78068 337fc2 ffffa4 pony lance pegasus
7b4732 338567 f9cc4e spikes sword -
b7394b 704455 ffc46f pony great -
664890 352657 ea7af6 hood orb -
""".strip().splitlines()

ink,white,gold,skin = '#221c35','#fffafa','#ffc450','#ffc48a'


def tint(c,k):
    return tuple(min(255,int(v*k)) for v in ImageColor.getrgb(c))


def box(x,y,w,h,c):
    d.rectangle((x,y,x+w-1,y+h-1),c)


def oval(x,y,w,h,c):
    d.ellipse((x-w,y-h,x+w,y+h),c)


def mount(m,s,b,f,trim):
    y = 24+b
    coat = dict(horse='#aa6242',griffin='#ffa933',bird='#cd3838',stag='#a47b5c',
                red='#e44436',black='#554369',rhino='#757f94',wolf='#99abc3',pegasus='#ecf8ff')[m]
    dark,shine = tint(coat,.54),tint(coat,1.32)
    dragon = m in ('red','black')
    beak = m in ('bird','griffin')
    if dragon:
        d.line([(21,y),(10,y+3),(4,y),(3,y-5)],dark,3)
        d.polygon([(2,y-4),(3,y-10),(6,y-6)],coat)
    else:
        d.polygon([(18,y-3),(12,y-4),(7,y-1),(5,y+5),(12,y+1),(8,y+4),(17,y)],dark)
        d.line((17,y-3,12,y-3,7,y),shine)
    for i in ([20,26] if m=='bird' else [15,19,28,32]):
        dx = s if i in (15,26,32) else -s
        foot = 32-(2 if dx>1 else 0)
        d.line([(i,y),(i+dx-1,29),(i+dx,foot)],dark if i in (19,28,20) else coat,3)
        box(i+dx-1,foot,4,1,gold if beak or dragon else ink)
    h = 6 if m=='rhino' else 4
    oval(23,y,11,h,dark)
    oval(23,y-1,10,h-1,coat)
    box(15,y-3,13,1,shine)
    box(19,y-4,9,8,ink)
    box(20,y-3,7,6,trim)
    a = y-8 if m=='bird' else y-2 if m in ('wolf','rhino') else y-5
    d.line((29,y,34,a),coat,4 if m=='bird' else 7)
    if m not in ('rhino','bird'):
        d.polygon([(29,y-1),(29,a-2),(34,a-5),(34,a+2)],dark)
        d.polygon([(32,a),(32,a-6),(36,a)],coat)
    oval(35,a,4,3,coat)
    box(35,a,6,3,gold if beak else coat)
    box(34,a-2,5,1,shine)
    box(36,a-1,2,2,ink)
    box(37,a-1,1,1,trim)
    box(39,a+2,2,1,ink)
    if dragon:
        d.polygon([(32,a-2),(29,a-7),(35,a-3)],gold)
        box(37,a+1,4,1,ink)
        for j in (37,39):
            box(j,a+2,1,1,white)
        for j in (7,11,15):
            d.line((j,y+1,j+1,y-2),shine)
    if m=='rhino':
        box(32,a-4,7,2,'#b4d3e3')
        d.polygon([(38,a+1),(42,a-5),(41,a+1)],white)
    if m=='stag':
        for i in (32,36):
            d.line((i,a-2,i-3,a-8,i-3,a-11),white)
            d.line((i-2,a-6,i+1,a-9),white)
    if m in ('horse','pegasus'):
        d.line((29,y+1,35,a+2,39,a+1,38,a-2),ink)
        box(34,a+2,2,2,gold)
    if dragon or m in ('griffin','pegasus'):
        t = (1,3,5,2)[f%4]
        if dragon:
            d.polygon([(21,y),(14,y-11-t),(5,y-14-t),(8,y-9),(4,y-4),(11,y-5),(11,y-1)],dark)
            d.line((20,y,14,y-11-t,5,y-14-t),coat,2)
            for i in (6,11,16):
                d.line((14,y-10-t,i,y-5),coat)
        else:
            for i in range(4):
                u,v = 4+i*2,y-13+i*4-t
                d.polygon([(21,y+1),(u+2,v+4),(u,v),(17,v+4)],'#91accd' if m=='pegasus' else dark)
                d.line((u,v,17,v+5,20,y),white if m=='pegasus' else '#fff398',2)


def head(x,y,hair,c,a,style,hurt):
    shade,glint = tint(hair,.57),tint(hair,1.4)
    if style in ('veil','witch','crown','horns','ribbons'):
        d.polygon([(x-5,y-1),(x+2,y),(x-2,y+10),(x-9,y+12)],c if style=='veil' else shade)
        d.line((x-5,y,x-7,y+9),hair)
    oval(x,y,5,5,shade)
    box(x-2,y,7,5,'#cb715d')
    box(x-1,y,6,4,skin)
    box(x+2,y+1,2,1 if hurt else 2,ink)
    if not hurt:
        box(x+2,y+1,1,1,white)
    box(x-5,y-3,10,3,hair)
    box(x-3,y-5,6,3,hair)
    box(x-4,y-3,6,1,glint)
    for i in (-4,-2,1,4):
        d.line((x+i,y-2,x+i-1,y+(2 if i<0 else 0)),hair,2)
    if style in ('crest','visor','wing'):
        oval(x,y-2,5,3,c)
        box(x-4,y-4,7,1,'#cde6ff')
        box(x-4,y-1,10,1,a)
        box(x-4,y,3,4,c)
        box(x-4,y,1,3,'#cde6ff')
        box(x+2,y-2,2,2,a)
        if style=='visor':
            box(x-1,y+2,7,3,'#8197ae')
            for j in (0,2,4):
                box(x+j,y+3,1,2,ink)
        else:
            d.polygon([(x,y-4),(x-3,y-8),(x-9,y-7),(x-11,y-3),(x-5,y-5)],'#ed4a49' if style=='crest' else white)
    elif style in ('witch','cap','hood'):
        d.polygon([(x-6,y-1),(x-5,y-6),(x-10,y-9),(x,y-8),(x+5,y-1)],c)
        box(x-6,y-3,10,1,a)
        box(x-9,y-2,17,2,tint(c,.68)) if style=='witch' else box(x-6,y-1,3,6,c)
        box(x-4,y-3,2,2,gold)
        if style=='cap':
            box(x+1,y,5,3,ink)
            box(x+2,y,3,2,a)
    elif style in ('pony','ribbons','bun'):
        oval(x-6,y-4,3,3,hair)
        box(x-5,y-5,2,4,a)
        if style!='bun':
            d.polygon([(x-6,y-6),(x-10,y-4),(x-12,y+5),(x-7,y+1)],hair)
            d.line((x-6,y-5,x-9,y-4,x-10,y),glint)
        if style=='ribbons':
            d.line((x-6,y-3,x-12,y-5,x-15,y-1),a,2)
    elif style=='crown':
        d.polygon([(x-5,y-6),(x-2,y-4),(x,y-8),(x+2,y-4),(x+5,y-6),(x+4,y-2),(x-4,y-2)],gold)
        box(x,y-4,2,2,'#d33755')
    elif style=='horns':
        for i in (-1,1):
            d.line((x+i*3,y-3,x+i*6,y-6,x+i*6,y-9),a,2)
    elif style=='beard':
        d.polygon([(x-3,y),(x,y+3),(x+5,y+3),(x+3,y+8),(x-2,y+5)],hair)
        box(x,y+4,4,1,glint)
    elif style in ('band','veil','gears','feather'):
        box(x-5,y-1,10,1,a)
        oval(x-4,y,2,2,c)
        box(x-5,y-1,2,2,a)
        if style=='feather':
            d.line((x-4,y,x-9,y-8),white,2)
        if style=='gears':
            box(x,y,5,2,ink)
            box(x+2,y,2,1,a)
    else:
        for j in (-4,-1,2):
            d.polygon([(x+j,y-3),(x+j-3,y-7),(x+j+3,y-4)],hair)


def weapon(x,y,w,a,f):
    hit = f in (7,8)
    if w in ('book','orb','stone','skull'):
        if w=='book':
            d.line((x-4,y-4,x,y-2,x+5,y-4),white,3)
            d.line((x-4,y-3,x,y-1,x+5,y-3),'#9f3445',3)
            box(x,y-2,1,3,gold)
        else:
            oval(x+1,y-2,3,3,a)
            if w=='skull':
                for i in (-1,2):
                    box(x+i,y-2,2,2,ink)
            else:
                d.polygon([(x+1,y-6),(x+3,y-2),(x+1,y+1),(x-1,y-2)],white)
        u,v = x+2,y-9+(f%2)
        size = 5 if hit else 2
        d.line((u-size,v,u+size,v),a)
        d.line((u,v-size,u,v+size),a)
        oval(u,v,1,1,white)
        if hit:
            d.ellipse((u-5,v-5,u+5,v+5),outline=a)
    elif w=='bow':
        d.line((x-2,y-7,x+2,y-4,x+3,y,x+2,y+4,x-2,y+7),gold,2)
        d.line((x-2,y-7,x-(8 if f==6 else 3),y,x-2,y+7),white)
        d.line((x-6,y,x+6,y),white)
    elif w=='fists':
        oval(x+1,y-1,3,3,a)
        box(x,y-3,4,2,white)
        box(x+1,y,3,1,'#9c523d')
    else:
        u,v = {6:(-4,-11),7:(8,-6),8:(10,0),9:(8,4),10:(-2,-10)}.get(f,(4,-11))
        if w=='lance':
            u,v = {6:(-5,-13),7:(11,-10),8:(11,0),9:(11,5),10:(-2,-14)}.get(f,(4,-14))
        if w=='knife':
            u,v = u//2,v//2
        if w in ('lance','axe','staff'):
            d.line((x-u//2,y-v//2,x+u,y+v),'#9d5436',2)
            d.line((x-u//2,y-v//2,x+u,y+v),gold)
            if w=='lance':
                d.line((x+u*2//3,y+v*2//3,x+u,y+v),white,3)
                d.line((x+u,y+v,x+u+u//5,y+v+v//5),white)
                box(x+u//2-1,y+v//2,3,2,'#ef4440')
            elif w=='axe':
                d.polygon([(x+u-3,y+v-2),(x+u+1,y+v-1),(x+u+3,y+v-3),(x+u+3,y+v+4),(x+u-3,y+v+1)],'#ffc56d')
                box(x+u+3,y+v-2,1,6,white)
            else:
                oval(x+u,y+v,3,3,gold)
                oval(x+u,y+v,2,2,a)
                box(x+u,y+v-1,1,2,white)
        else:
            d.line((x,y,x+u,y+v),'#8bb4ce',4 if w=='great' else 2)
            d.line((x,y,x+u,y+v),white)
            if w=='saber':
                d.line((x+u,y+v,x+u-1,y+v-2),white)
            d.line((x-v//4,y+u//4,x+v//4,y-u//4),gold,2)


def frame(i,info,f):
    global d
    hair,c,a,style,w,m = info.split()
    hair,c,a = '#'+hair,'#'+c,'#'+a
    art = Image.new('RGBA',(48,40))
    d = ImageDraw.Draw(art)
    stride = [0,0,-3,0,3,1,-2,-1,2,1,-2,0][f]
    b = [0,1,0,-1,0,0,1,0,1,1,0,1][f]
    x = 22+[0,0,0,0,0,0,-2,1,2,1,-3,-1][f]
    y = (12 if m!='-' else 16)+b
    dark = tint(c,.56)
    if m!='-':
        mount(m,stride,b,f,a)
    else:
        for side in (-1,1):
            u = x+side*(3+stride)
            v = 32-(2 if side*stride>1 else 0)
            d.line((x+side*2,y+9,u,v),ink,4)
            box(u-1,v-3,3,3,'#854438')
            box(u-1,v-3,3,1,a)
            box(u-1,v,5,1,ink)
    flutter = f%3
    if w!='fists':
        d.polygon([(x-2,y+3),(x-12-flutter,y+9),(x-8,y+9),(x-13,y+13),(x,y+11)],dark)
        d.line((x-3,y+4,x-11-flutter,y+9),a)
    width = 6 if i in (9,20,22,33) else 4
    oval(x,y+7,width,5,c)
    box(x-width,y+6,3,6,dark)
    box(x-3,y+5,7,1,tint(c,1.45))
    box(x-4,y+10,9,2,ink)
    box(x,y+10,2,2,gold)
    if m!='-':
        box(x-2,y+9,4,6,dark)
        box(x-2,y+13,6,2,ink)
    elif w in ('staff','book','orb','skull','stone','saber'):
        d.polygon([(x-4,y+9),(x-7,y+14),(x+5,y+14),(x+3,y+9)],c)
        box(x-7,y+14,13,1,a)
        box(x-2,y+11,2,3,dark)
    if i in (9,6,20):
        h = 13 if i==9 else 8
        for j,color in enumerate([ink,gold,c]):
            d.polygon([(x-12+j,y+4+j),(x-2-j,y+4+j),(x-3-j,y+h),(x-7,y+h+3-j),(x-11+j,y+h)],color)
        box(x-8,y+6,2,h-5,a)
        box(x-10,y+7,6,1,a)
        if i==9:
            box(x-10,y+10,6,1,a)
            box(x-8,y+8,2,2,'#9f3244')
    else:
        oval(x-4,y+6,3,3,c)
        box(x-6,y+5,5,1,a)
        box(x-6,y+8,3,3,skin if w=='fists' else dark)
        if w=='fists':
            oval(x-4,y+5,3,3,a)
    head(x,y,hair,c,a,style,f>=10)
    u = x+(9 if f in (7,8) else 5 if f in (6,10) else 7)
    v = y+(4 if f in (6,7) else 7)
    d.line((x+3,y+7,u,v),dark,4)
    weapon(u,v,w,a,f)
    box(u-1,v-1,3,3,skin)
    box(u-2,v-1,1,3,a)
    left,top,right,bottom = art.getbbox()
    assert left>0 and top>0 and right<48 and bottom<=34,(i,f,art.getbbox())
    result = Image.new('RGBA',art.size)
    ImageDraw.Draw(result).ellipse((12,31,35,34),'#17132680')
    border = Image.new('RGBA',art.size,ink)
    for offset in ((1,0),(-1,0),(0,1),(0,-1)):
        result.paste(border,offset,art)
    if f==10:
        mask = art.getchannel('A')
        art = Image.blend(art,Image.new('RGBA',art.size,'#ff8065'),.42)
        art.putalpha(mask)
    result.paste(art,(0,0),art)
    return result


def company():
    sheet = Image.new('RGBA',(48*12,40*len(CAST)))
    for row,info in enumerate(CAST):
        frames = [frame(row+6,info,f) for f in range(12)]
        assert len({img.tobytes() for img in frames})==12,row+6
        for f,img in enumerate(frames):
            sheet.paste(img,(48*f,40*row))
    return sheet
