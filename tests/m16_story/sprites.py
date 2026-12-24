"""Bake game sprites with the project's portrait primitives. Run from repository root."""
from pathlib import Path
from PIL import Image, ImageDraw
from random import Random
import runpy

out = Path('game/assets/vignettes')
source = Path('tools/art/portraits/bake.py')
cast = runpy.run_path(str(source))
# NPCs use existing costume patterns and their own palettes and profiles.
extras = [
    (27, 'b4c6e4 353888 f4bf50 3870ad 1 elder swept royal'),
    (22, '402d44 7d293b e59b57 683442 3 veteran crop heavy'),
    (23, 'c8ab98 606254 c98b5d 793f36 3 woman bun veil'),
    (30, '64423d 357175 c79556 335363 3 elder crop fur'),
    (4, '694033 7b4939 f9b56b 44697b 2 wide mop smith'),
    (12, 'c6925a 425778 ec8062 7680a6 1 child mop wrap'),
    (6, 'b4784a 366485 fbc76c 54607b 1 lad crop knight'),
    (15, '938586 583761 f8cb7a 633855 1 long swept scholar'),
    (11, '41384a 453f5a 937865 765854 2 sly fringe thief'),
    (8, '568fac 366e75 fdcb6d 4285a8 1 woman waves scholar'),
    (20, 'e6d7bd 6f5974 dfbe78 957147 1 elder swept scholar'),
    (7, '795e4b 487063 b5daa1 678356 2 lad mop scholar'),
    (24, '4e3845 71524d d89555 786753 3 long crop wrap'),
]
for i, row in extras:
    cast['CAST'][i-1] = row
# Closed eyelids use the same layering as open eyes, beneath hair and headwear.
def closed():
    code = source.read_text(encoding='utf8')
    start = code.index('            t = y-h//2')
    end = code.index('        brow_y =', start)
    scope = dict(__file__=str(source), __name__='blink')
    exec(compile(code[:start] + '            line(INK,outer+s,y,x,y+2,inner,y,w=2)\n' + code[end:], str(source), 'exec'), scope)
    return scope

blink = closed()
sheet = Image.new('RGBA', (1152, 112*(17+len(extras))))
for index in range(34+len(extras)):
    if index == 34:
        blink['CAST'] = cast['CAST']
    number = index + 1 if index < 34 else extras[index-34][0]
    for frame, mood in enumerate(cast['MOODS']):
        for offset, module in [(0, blink), (len(extras), cast)]:
            if offset and index < 34:
                continue
            tile = module['portrait'](number, mood)
            d = ImageDraw.Draw(tile)
            if index == 34:
                d.polygon([(26,14),(37,21),(46,7),(54,20),(66,11),(63,25),(30,26)],'#faba43','#47274a')
                d.line((30,23,62,22),'#fff6aa',2)
                d.polygon([(46,14),(50,20),(46,25),(42,20)],'#4896de','#392862')
            k = index + offset
            sheet.paste(tile, ((k%2*6+frame)*96,k//2*112))
sheet.save(out/'players.png')

# Landscapes at 4x. Each strip has its own sky, rim light and terrain.
plates = Image.new('RGB',(320,110*9))
ink = '#17192e'
gold = '#ffcf76'
snow = '#fff1d3'

def box(x,y,w,h,c):
    d.rectangle((x,y,x+w-1,y+h-1),c)

def tower(x,y,w,c,roof=True):
    box(x-w,y,w*2,90,c)
    box(x-w,y,w,89,shade)
    box(x-w-1,y,w*2+2,3,c)
    if roof:
        d.polygon([(x-w-2,y),(x,y-2*w-6),(x+w+1,y)],ink)
        d.line((x-w-2,y,x,y-2*w-6),light)
        box(x,y-2*w-12,1,8,ink)
        d.polygon([(x+1,y-2*w-12),(x+9,y-2*w-10),(x+1,y-2*w-9)],'#bb3647')
    else:
        for a in range(x-w,x+w,4):
            box(a,y-2,2,3,c)
    for a in range(x-w+2,x+w-1,4):
        box(a,y+5,1,4,gold)
        box(a,y+15,1,3,ink)

def pine(x,y,h,c):
    box(x,y-h,2,h,c)
    for j in range(3):
        t = y-h+j*h//5
        w = h//9+j*2
        d.polygon([(x,t),(x-w,t+h//2),(x+1,t+h//2-2),(x+w,t+h//2)],c)

def cart(x,y):
    for a in range(4):
        d.ellipse((x+3+a*6,y-8,x+11+a*6,y+4),'#d69d64',ink)
    box(x,y,32,9,ink)
    for a in range(3):
        box(x+1,y+1+a*3,30,2,'#97534b')
    for a in (4,26):
        d.ellipse((x+a-5,y+4,x+a+5,y+14),'#bd7c51',ink,2)
        d.line((x+a-4,y+9,x+a+4,y+9),ink)
        d.line((x+a,y+5,x+a,y+13),ink)
    box(x+30,y+6,15,2,ink)

for n, palette in enumerate([
    '182553 9b6984 ffbe74 33355b 57507b',
    '422342 db4945 ffac56 452842 893746',
    '387599 f0ab6b ffea99 253951 476858',
    '294369 b2858b ffde89 293050 58627c',
    '496b99 d6e9f2 fff9de 344269 819bb6',
    '422958 f48957 ffd780 352843 674052',
    '162647 497c98 9ef7ed 1b2849 37516a',
    '212140 a44666 ffdf90 362647 704767',
    '294369 b2858b ffde89 293050 58627c',
]):
    broken = n == 3
    row = n
    if n == 8:
        n = 3
    r = Random(73+n)
    art = Image.new('RGB',(320,110))
    d = ImageDraw.Draw(art)
    top, bottom, light, shade, mid = ['#'+v for v in palette.split()]
    for y in range(110):
        box(0,y,320,1,cast['mix'](top,bottom,min(y//3/21,1)))
    for j in range(65):
        x,y = r.randrange(320),r.randrange(54)
        box(x,y,r.randrange(4,38),r.randrange(1,4),cast['mix'](bottom,top,.3+y%4*.11))
    sun = 185 if n in (2,4,6) else 135
    for radius in range(20,11,-2):
        d.ellipse((sun-radius,39-radius,sun+radius,39+radius),cast['mix'](light,bottom,(radius-12)/10))
    for layer,c in enumerate((cast['mix'](mid,bottom,.38),mid)):
        for x in range(-20,340,18):
            peak = r.randint(41,63)+layer*10
            d.polygon([(x-39,82),(x,peak),(x+44,82)],c)
            if n == 4:
                d.polygon([(x-10,peak+7),(x,peak),(x+14,peak+8),(x+2,peak+4)],snow)
        box(0,73,320,40,c)
    if n in (0,1,5,6,7):
        for x in range(0,320,9):
            box(x,r.randrange(63,74),9,48,shade)
            if r.random()<.4:
                tower(x,62,4,shade,False)
        if n in (0,1,6,7):
            for x,y,w in [(129,57,6),(187,53,7),(146,43,5),(174,42,5),(160,28,8)]:
                tower(x,50 if n == 6 and x == 160 else y,w,ink)
            box(135,61,51,42,ink)
            d.ellipse((153,67,167,83),light)
            box(153,75,15,25,light)
            for x in range(138,185,6):
                box(x,59,3,3,ink)
            if n == 6:
                box(159,0,2,29,light)
                d.polygon([(150,29),(158,27),(160,22),(162,27),(170,29),(162,31),(160,37),(158,31)],light)
                box(159,28,3,3,snow)
        if n == 5:
            for x in (115,195):
                tower(x,48,11,ink,False)
            box(152,31,2,65,ink)
            box(152,31,1,52,gold)
            d.polygon([(154,32),(167,36),(184,33),(198,39),(185,45),(193,53),(176,50),(164,54),(154,51)],'#a02e46',gold)
            d.polygon([(165,39),(171,45),(177,38),(175,47),(167,48)],gold)
            d.polygon([(150,32),(153,24),(156,32)],gold)
        box(0,83,320,28,ink)
        for x in range(0,320,12):
            box(x,78,8,6,ink)
            box(x,78,8,1,mid)
        if n == 1:
            for k,c in enumerate(('#be3544','#ff713d',gold)):
                for x in range(90,232,4):
                    h = r.randrange(17,42)-k*10
                    d.polygon([(x-5,93),(x+4,93-h),(x+3,86),(x+8,93),(x+5,110),(x-4,110)],c)
            for x in range(86,235,5):
                box(x,r.randrange(94,109),6,16,ink)
    else:
        for x in range(0,320,5):
            pine(x,80,r.randrange(8,29),shade)
        box(0,80,320,31,snow if n==4 else '#40647a')
        for j in range(195):
            box(r.randrange(320),r.randrange(81,110),r.randrange(2,16),1,r.choice([light,mid]))
        if n == 2:
            for x,y in [(170,59),(121,67),(142,54)]:
                box(x,y,26,21,'#d48b57')
                box(x+18,y-12,4,11,shade)
                d.polygon([(x-4,y),(x+10,y-13),(x+22,y-13),(x+30,y)],'#943e39',ink)
                d.line((x-4,y,x+10,y-13,x+22,y-13),gold)
                box(x+9,y+8,6,13,shade)
                box(x+18,y+5,4,6,gold)
                box(x+3,y+5,4,6,gold)
            box(0,77,320,6,'#68804c')
        if n == 3:
            for x in range(92,227,11):
                if broken and 146<x<173 and x!=147:
                    continue
                box(x,72,11,6,ink)
                box(x,72,10,1,light)
                box(x,66,2,9,ink)
                box(x,67,11,1,ink)
                if x%2:
                    box(x,77,4,20,shade)
            if broken:
                d.line((155,75,165,86),ink,3)
            for x in (136,142,148):
                d.line((x,67,x+3,79,x,83),'#ff4942',2)
        if n == 4:
            cart(142,73)
            for x in (133,182,190):
                d.ellipse((x-2,71,x+2,76),ink)
                d.polygon([(x,75),(x-4,86),(x+4,86)],'#872e48')
                box(x-2,86,4,3,ink)
    for x in list(range(0,108,6))+list(range(220,320,6)):
        pine(x,110,r.randrange(28,84),ink)
    for j in range(105):
        x,y = r.randrange(320),r.randrange(110)
        box(x,y,1,2 if n in (1,4) else 1,snow if n==4 else light)
    plates.paste(art,(0,row*110))
plates.save(out/'scenes.png')

# Objects passed from hand to hand in the five opening chapters.
objects = Image.new('RGBA',(96,80*5))
for n in range(5):
    d = ImageDraw.Draw(objects)
    y0 = 80*n
    def line(points, color, width=1):
        d.line([(x,y+y0) for x,y in points],color,width)
    def poly(points, color, edge=ink):
        d.polygon([(x,y+y0) for x,y in points],color,edge)
    def oval(x,y,w,h,c,edge=ink):
        d.ellipse((x-w,y0+y-h,x+w,y0+y+h),c,edge,2)
    oval(48,40,37,37,'#182242e8',gold)
    oval(48,40,34,34,'#283054','#885255')
    for x,y in [(19,40),(77,40),(48,11),(48,69),(28,20),(68,60),(28,60),(68,20)]:
        poly([(x-2,y),(x,y-3),(x+2,y),(x,y+3)],gold)
    if n==0:
        line([(21,67),(40,48)],ink,9)
        line([(21,67),(40,48)],'#94514c',5)
        for x in (23,27,31):
            line([(x-1,87-x),(x+3,91-x)],gold,2)
        poly([(32,46),(66,12),(80,8),(76,22),(42,56)],snow)
        poly([(37,51),(79,9),(75,21),(42,55)],'#7fafd6',None)
        line([(41,48),(71,18)],'#435380',2)
        poly([(16,34),(27,35),(39,45),(47,47),(53,58),(53,71),(45,58),(31,47)],gold)
        oval(37,51,7,7,gold)
        oval(37,51,4,5,'#55dcff')
        oval(20,68,5,5,gold)
    if n==1:
        for x,y in [(49,30),(61,47),(36,49)]:
            oval(x,y+3,16,11,'#a2563c')
            oval(x,y,16,10,'#ffb653')
            for k in (-6,0,6):
                line([(x+k+2,y-6),(x+k-2,y+4)],'#c06e43',3)
                line([(x+k+3,y-6),(x+k-1,y+4)],snow)
    if n==2:
        for x in (27,48,69):
            for points in [[(x,34),(x-9,29),(x-7,20),(x-2,25),(x+2,34),(x+7,23),(x+11,28),(x,34)],
                           [(x,33),(x-3,42),(x+1,53),(x-5,65)],[(x+1,33),(x+5,44),(x+3,57)]]:
                for color,width in [(ink,7),('#ee3741',4),('#ff9061',1)]:
                    line(points,color,width)
            oval(x,34,5,5,gold)
    if n==3:
        poly([(34,15),(45,18),(56,14),(62,16),(57,27),(69,48),(66,60),(55,65),(31,63),(25,55),(27,43),(39,28)],'#b46d48')
        poly([(43,28),(53,28),(62,48),(59,56),(33,57),(32,47)],'#ebbd76',None)
        line([(37,28),(57,27)],ink,5)
        line([(37,27),(57,26)],'#eb4346',2)
        for x in range(38,59,4):
            line([(x,19),(x+2,23)],'#633340',2)
        for x in (42,48,54):
            line([(x,54),(x,40)],'#935435')
            for y in (41,45,49):
                line([(x-2,y-2),(x,y),(x+2,y-2)],'#935435')
    if n==4:
        oval(48,12,6,7,gold)
        oval(48,12,3,4,ink)
        oval(48,42,27,27,gold)
        oval(48,42,23,23,'#eabe7c')
        for x,y in [(48,22),(48,62),(28,42),(68,42),(35,29),(61,55),(35,55),(61,29)]:
            line([(48,42),(x,y)],'#995944',2)
        poly([(42,39),(57,20),(54,45),(39,63)],'#315583')
        poly([(42,39),(57,20),(54,45)],'#ed4140')
        oval(48,42,4,4,gold)
objects.save(out/'tokens.png')
