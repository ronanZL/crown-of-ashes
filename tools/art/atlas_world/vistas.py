"""Late chapters, then A/B/C/S finales. Six terrain and four landscape colors each."""
from math import sin, cos, pi
from PIL import Image, ImageDraw, ImageColor

REGIONS = [
    ('ravine',    'b26b47 dfaa66 824340 71843d 267a87 942b41', '614365 ffd282 a25854 46293e'),
    ('frontier',  '87939a c1a886 544f61 45746d 3d6688 90294d', '353e65 e3bbad 71617e 342943'),
    ('archive',   '9a7b69 c19e72 674451 488164 326888 335c9e', '382e56 f4b473 956361 412844'),
    ('grove',     '428265 96ad61 545542 60b842 1c6b80 5dfad2', '16394e b8f7a2 368775 133f44'),
    ('founders',  'ba976c e2bd84 785965 62a875 3399ae 88fff1', '447ab0 fff1b6 758aa9 463c66'),
    ('council',   '816173 533e74 544459 527b69 305a80 8b4270', '443362 ecb18c 99677b 3b2a4c'),
    ('march',     'c6d9ed 8fa3be 5f7598 457897 2d73a4 a73148', '1d3853 e7f4ff 91b0cb 244465'),
    ('rampart',   '91b9d2 cce7fc 364e79 386886 285d99 9a2c53', '141f58 75d1e2 52699a 202650'),
    ('crown',     '53516a 9d354e 3a3450 41617e 2f4b77 a92440', '261d3e d54d4f 6b354a 221930'),
    ('standard',  '9b994f d5a357 745039 657933 398590 bd302d', '96495b ffde76 c67546 62343b'),
    ('comrades',  '687768 9d9380 51434b 397466 396980 665b9d', '26364b b9c6c4 687792 253342'),
    ('dawn',      '895657 cc7b54 57394a 833e42 544265 bd293d', '462044 ff9158 a93a42 3c1e35'),
    ('ring',      '345453 6b9171 514362 4d9983 263a66 7ffad5', '151536 7573a4 3d4774 181837'),
    ('sanctuary', 'c0a57c e5c895 886a75 47886b 4592ad 547bb4', '446a97 ffe2aa ba9281 71465c'),
    ('covenant',  '887897 b5905d 483554 46797a 554186 c67696', '582958 fbd484 af6273 432544'),
    ('forgotten', '645671 917e83 40384c 5b7c79 3c4e85 e2ae4c', '201c42 c38c77 614363 261f40'),
    ('resonance', '456d86 709fad 30395d 357c85 1e4778 69ffe7', '10244d 69dcd6 336692 152b58'),
    ('balance',   '46406b 7072ba 292348 5a83a3 20255b f0c85e', '090e31 7857ad 473886 15103d'),
]
GOLD, CREAM, ICE = '#ffb956', '#fff1bf', '#89f9ff'


def paint(name, colors, rng):
    top, horizon, mid, dark = colors.split()
    top, horizon, mid, dark = ['#'+c for c in (top,horizon,mid,dark)]
    r, pick = rng.randint, rng.choice
    image = Image.new('RGB',(320,180))
    d = ImageDraw.Draw(image)

    def mix(c1,c2,t):
        a,b = ImageColor.getrgb(c1),ImageColor.getrgb(c2)
        return tuple(round(i+(j-i)*t) for i,j in zip(a,b))

    def box(x,y,w,h,c):
        d.rectangle((x,y,x+w-1,y+h-1),c)

    def disc(x,y,w,c):
        d.ellipse((x-w,y-w,x+w,y+w),c)

    def halo(x,y,w,c,n=1):
        d.ellipse((x-w,y-w,x+w,y+w),outline=c,width=n)

    def jewel(x,y,w,h,c):
        d.polygon([(x,y-h),(x+w,y),(x,y+h),(x-w,y)],c)
        d.line((x,y-h,x,y),CREAM)

    def spire(x,y,w,base=121):
        box(x-w,y,w*2,base-y,dark)
        box(x-w+2,y,w-2,base-y,mid)
        d.polygon([(x-w-2,y),(x,y-w*2),(x+w+2,y)],dark)
        d.line((x-w-2,y,x,y-w*2),horizon)
        for j in range(y+5,base-4,12):
            box(x-2,j,3,6,GOLD)
            box(x-w,j+7,w*2,2,dark)

    def standard(x,y,c,w=16):
        box(x-1,y,3,123-y,dark)
        box(x,y,1,123-y,GOLD)
        jewel(x,y,2,5,CREAM)
        for j in range(w):
            a = y+4+round(2*sin(j*6/w))
            h = w-abs(w//2-j)//2
            box(x+1+j,a,1,h,mix(c,dark,.28) if w//3<j<w*2//3 else c)
            box(x+1+j,a+h-2,1,1,GOLD)
        jewel(x+w//2,y+w//2+3,w//6,w//4,CREAM)

    def stairs(count):
        for j in range(count):
            y = 122-4*j
            box(48+j*8,y,224-16*j,4,dark)
            box(48+j*8,y,224-16*j,1,horizon)

    def pillars(xs):
        for x in xs:
            box(x-10,0,21,122,dark)
            for i in (-8,-4,0,4):
                box(x+i,0,3,120,mid)
                box(x+i,0,1,120,horizon)
            for y in (6,14,99,110,118):
                box(x-13,y,27,6,dark)
                box(x-13,y,27,1,GOLD)
                box(x-12,y+2,25,2,mid)

    def forest():
        for x in range(-5,340,12):
            y = r(41,83)
            box(x-4,y,9,124-y,mid)
            disc(x,y,18,mid)
        for x in (12,56,263,305):
            d.line((x-10,126,x+8,79,x,22,x+12,0),dark,23)
            d.line((x-14,120,x+1,79,x-6,22),top,4)
            for _ in range(11):
                a = x+r(-37,37)
                b = r(1,25)
                d.line((x,69,a,b),dark,5)
                disc(a,b,r(11,24),dark)
                box(a,b,1,r(22,55),dark)
        for _ in range(120):
            box(r(0,319),r(20,122),1,r(1,2),pick([ICE,CREAM,horizon]))

    def zodiac(x,y,radius,n,c):
        halo(x,y,radius+3,dark,3)
        halo(x,y,radius,c)
        halo(x,y,radius-5,c)
        for j in range(n):
            a = pi*2*j/n-pi/2
            u,v = x+round(radius*cos(a)),y+round(radius*sin(a))
            disc(u,v,5,dark)
            jewel(u,v,3,5,c)

    def ranks():
        for j in range(2):
            for x in range(0,320,6):
                y = r(95,103)+j*12
                c = mid if j==0 else dark
                d.line((x,y+6,x+4,y-r(10,24)),c)
                disc(x,y,3,c)
                box(x-3,y+3,7,14,c)

    for j in range(26):
        box(0,j*5,320,5,mix(top,horizon,min(1,j/21)))
    mystic = name in ('ring','forgotten','resonance','balance')
    if mystic:
        for _ in range(260):
            box(r(0,319),r(0,120),1,1,pick([ICE,CREAM,mid]))
    else:
        if name not in ('dawn','crown','covenant','archive','council'):
            disc(204,50,22,CREAM)
        for _ in range(47):
            box(r(-8,319),r(16,89),r(3,36),1,horizon)
    for x in range(-15,355,29):
        y = r(54,94)
        d.polygon([(x-51,125),(x,y),(x+62,125)],mid)
        if name in ('march','rampart'):
            d.polygon([(x-19,y+26),(x,y),(x+19,y+20),(x+1,y+10),(x+4,y+20)],'#d8edff')

    if name=='ravine':
        for x in (0,241):
            for a in range(x,x+80,8):
                y = int(12+58*min(a,320-a)/80)+r(-12,9)
                box(a,y,9,125-y,dark)
                box(a,y,3,r(22,52),mid)
                box(a,y,8,3,horizon)
        for i in range(168):
            y = 70+int(12*sin(pi*i/168))
            box(76+i,y,1,4,dark)
            box(76+i,y-8,1,1,dark)
            if i%9==0:
                box(76+i,y-10,1,10,dark)
        for x,y,w in [(155,36,22),(227,30,12),(113,48,9)]:
            d.polygon([(x-w,y-6),(x-5,y-4),(x,y),(x+6,y-5),(x+w,y-7),
                       (x+9,y),(x+5,y+5),(x+2,y+4),(x-4,y+9),(x-2,y+3)],dark)
    elif name=='frontier':
        box(0,78,320,44,dark)
        for x in range(0,320,10):
            box(x,72,7,9,dark)
        for x in (31,112,208,289):
            spire(x,54,15)
            standard(x,15,'#bb3452',21)
        box(136,78,48,46,mid)
        for x in range(138,184,6):
            box(x,78,3,46,dark)
        d.line((137,80,183,119),GOLD,3)
        d.line((137,119,183,80),GOLD,3)
    elif name=='archive':
        for x in range(0,320,40):
            box(x,4,40,120,dark)
            for j in range(5):
                y = 23+j*22
                for a in range(x+3,x+37,4):
                    h = r(11,19)
                    box(a,y-h,3,h,pick([mid,'#415974','#945147','#537364']))
                    box(a,y-4,3,1,GOLD)
                box(x,y,40,3,mid)
        pillars([12,118,202,308])
        box(128,12,64,102,dark)
        disc(160,48,28,horizon)
        for j in range(4):
            halo(160,48,25-5*j,GOLD)
        d.line((132,48,188,48),dark,3)
        box(159,15,3,83,dark)
        d.polygon([(133,83),(160,89),(187,83),(182,99),(160,103),(138,99)],CREAM)
        stairs(4)
    elif name in ('grove','ring'):
        forest()
        if name=='grove':
            for j in range(24):
                x = r(142,178)
                d.line((x+r(-78,78),126,x,83,x+r(-7,7),50,x+r(-88,88),-4),dark,5)
                d.line((x,80,x+r(-7,7),43),mid)
            for j in range(100):
                x = r(46,274)
                disc(x,r(0,18),r(4,14),pick(['#30735d','#469c67','#8ab94d']))
            jewel(160,65,8,22,ICE)
        else:
            disc(160,61,48,dark)
            halo(160,61,46,ICE,2)
            halo(160,61,39,mid)
            d.arc((127,28,193,94),70,310,CREAM,3)
            disc(160,61,26,top)
            stairs(3)
    elif name=='founders':
        for x in (27,76,244,293):
            spire(x,60,10)
        zodiac(160,46,32,8,GOLD)
        for j in range(8):
            x = 62+j*28
            box(x-6,82,13,37,dark)
            box(x-3,84,3,32,mid)
            jewel(x,75,5,10,ICE if j<7 else GOLD)
        stairs(3)
    elif name=='council':
        pillars([9,311])
        for j,c in enumerate(['#3852a3','#a63049','#c28a40','#23797b','#438349']):
            x = 48+j*56
            d.polygon([(x-18,0),(x+18,0),(x+18,56),(x,79),(x-18,56)],dark)
            d.polygon([(x-15,0),(x+15,0),(x+15,55),(x,73),(x-15,55)],c)
            jewel(x,38,10,21,CREAM)
            halo(x,38,13,GOLD)
        d.ellipse((23,87,297,141),fill=dark,outline=GOLD,width=3)
        d.ellipse((57,94,263,122),fill=mid,outline=CREAM)
    elif name=='march':
        for j in range(9):
            x = j*40
            y = r(81,107)
            d.polygon([(x-23,123),(x,y),(x+25,123)],dark)
            d.polygon([(x-16,116),(x,y),(x+16,114),(x+1,107)],'#e3f6ff')
            if j%3==0:
                standard(x,y-28,'#902e48',16)
        for _ in range(420):
            x,y = r(0,319),r(0,121)
            d.line((x,y,x-2,y+1),'#eeffff')
    elif name=='rampart':
        for x in range(0,340,18):
            h = r(27,79)
            d.polygon([(x-19,122),(x,h),(x+17,122)],dark)
            d.polygon([(x-17,121),(x,h),(x,100)],'#83bbef')
            d.line((x-17,121,x,h),ICE,2)
        for x in (60,130,190,260):
            spire(x,55,14)
        box(143,61,34,62,mid)
        for x in range(143,178,5):
            box(x,61,3,62,dark)
        jewel(160,70,10,25,ICE)
    elif name=='crown':
        pillars([22,73,247,298])
        for x in range(120,201,8):
            y = 15+abs(160-x)
            d.polygon([(x-5,104),(x,y),(x+5,104)],dark)
            box(x,y+4,1,87-y,GOLD)
        box(141,51,38,52,'#981f3d')
        for x in (132,180):
            box(x,76,9,26,dark)
            disc(x+4,75,5,GOLD)
        d.polygon([(143,26),(153,33),(160,19),(167,33),(177,26),(173,41),(147,41)],GOLD)
        stairs(6)
    elif name in ('standard','comrades'):
        ranks()
        if name=='standard':
            for x in (13,71,201,277):
                standard(x,r(47,68),'#a75133',23)
            standard(135,12,'#bc2c30',54)
        else:
            for x,s,c in [(128,1,'#4b76a5'),(192,-1,'#965168')]:
                d.line((x-31*s,123,x+45*s,26),dark,4)
                d.polygon([(x+42*s,28),(x+13*s,68),(x-27*s,52),(x-8*s,45),(x-16*s,27)],c)
            for _ in range(172):
                x,y = r(0,319),r(0,123)
                d.line((x,y,x-2,y+5),'#99b6bd')
    elif name=='dawn':
        disc(160,51,23,'#ff4628')
        for x in range(0,330,13):
            y = r(66,96)
            box(x,y,13,125-y,dark)
            for j in range(y+4,115,7):
                box(x+4,j,3,4,GOLD)
            d.polygon([(x,y),(x+r(0,13),y-r(8,28)),(x+12,y)],'#ff6937')
        for x in (23,136,184,297):
            spire(x,67,11)
        for _ in range(170):
            box(r(0,319),r(12,111),1,2,GOLD)
    elif name=='sanctuary':
        for x in range(0,330,28):
            spire(x,r(60,94),11)
        for x in (32,160,288):
            disc(x,66,26,GOLD)
            box(x-26,66,52,55,CREAM)
            jewel(x,34,3,13,CREAM)
            for i in range(x-20,x+21,10):
                box(i,75,5,46,dark)
                disc(i+2,75,2,dark)
        stairs(4)
    elif name=='covenant':
        pillars([17,79,241,303])
        zodiac(160,55,48,12,GOLD)
        for j in range(12):
            a = j*pi/6
            u,v = 160+round(39*cos(a)),55+round(39*sin(a))
            disc(u,v,9,dark)
            disc(u,v,7,['#f67474','#ffce70','#75ccea'][j%3])
        disc(160,55,21,dark)
        jewel(160,55,12,21,CREAM)
        box(126,93,68,12,dark)
        stairs(6)
    elif name=='forgotten':
        for x in (20,70,250,300):
            spire(x,r(38,77),8)
        zodiac(160,60,45,8,GOLD)
        disc(160,60,30,dark)
        d.line((151,8,170,39,149,52,164,90,155,111),top,9)
        jewel(160,60,10,23,ICE)
        stairs(3)
    elif name=='resonance':
        # Three detached groups mirror the two/three/two deployment.
        points = [(20,70),(56,48),(126,60),(160,30),(194,60),(264,48),(300,70)]
        d.line(points,ICE,2)
        for x,y in points:
            spire(x,y+19,8)
            halo(x,y,10,ICE)
            jewel(x,y,5,10,CREAM)
    elif name=='balance':
        for i in range(3):
            d.ellipse((9+i*25,33-i*7,311-i*25,91+i*7),outline=[ICE,GOLD,mid][i])
        zodiac(160,60,51,7,ICE)
        disc(160,60,37,dark)
        halo(160,60,32,GOLD)
        for i in range(2):
            d.regular_polygon((160,60,30),3,rotation=i*60,outline=ICE)
        jewel(160,60,12,23,CREAM)
        for x in (21,63,257,299):
            jewel(x,72,6,24,ICE)

    snow = name in ('march','rampart')
    natural = name in ('grove','ring','ravine','standard','comrades','march')
    base = '#c8e5fc' if snow else mid
    box(0,123,320,57,base)
    if not natural:
        for y in (123,130,140,154,173):
            box(0,y,320,2,dark)
            box(0,y+2,320,1,horizon)
        for x in range(-50,400,42):
            d.line((x,123,x+(x-160)//3,179),dark)
    for _ in range(250):
        box(r(0,319),r(124,179),r(1,8),1,mix(base,pick([dark,horizon]),.28))
    if name in ('council','crown','covenant'):
        d.polygon([(133,123),(187,123),(230,179),(90,179)],'#802742')
        for side in (-1,1):
            d.line((160+side*24,123,160+side*66,179),GOLD)
    if natural:
        for _ in range(230):
            x,y = r(0,319),r(167,189)
            d.line((x,y,x+r(-6,6),y-r(3,11)),dark,2)
    return image.resize((640,360),Image.Resampling.NEAREST)
