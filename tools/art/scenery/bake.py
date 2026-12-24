"""Original pixel scenery. Run python tools/art/scenery/bake.py (Pillow 13)."""
from math import sin, cos, pi
from pathlib import Path
from random import Random
import re
from PIL import Image, ImageDraw

game = Path(__file__).resolve().parents[3] / "game"
out = game / "assets/scenery"
contract = (game / "core/contracts/campaign_maps.gd").read_text("utf8")
rows = re.findall(r'"([.#f=]+)"', contract.split("PALACE:")[1].split("] = [")[1].split("]")[0])
rng = Random(7823)
r, pick = rng.randint, rng.choice
ink, gold, light = "#13132a", "#c48951", "#ffdf92"


def start(w, h):
    global img, d
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)


def box(x, y, w, h, c):
    d.rectangle((x, y, x+w-1, y+h-1), c)


def oval(x, y, w, h, c):
    d.ellipse((x-w, y-h, x+w, y+h), c)


def band(x, y, width, colors):
    for i, color in enumerate(colors.split()):
        box(x, y+i, width, 1, "#"+color)


def star(x, y, radius, c):
    for i in range(4):
        a = i*pi/2
        d.polygon([(x+round(radius*k*cos(a+t)), y+round(radius*k*sin(a+t)))
                   for k, t in [(.29, -.78), (1, 0), (.29, .78), (0, 0)]], c)


def light_pool(x, y, width, height, color):
    for j in range(max(0, y-height), min(img.height, y+height)):
        for i in range(max(0, x-width), min(img.width, x+width)):
            f = 1-((i-x)/width)**2-((j-y)/height)**2
            if f > 0:
                rgb = img.getpixel((i, j))
                img.putpixel((i, j), tuple(round(a+b*f**3) for a,b in zip(rgb, color)))


def floor():
    for y in range(0, 384, 32):
        for x in range(0, 480, 32):
            box(x, y, 32, 32, "#333952")
            box(x, y, 31, 31, pick(["#454f6a","#414b65","#404a66","#434d69"]))
            box(x+1, y, 29, 1, "#545e79")
            if r(0, 3) == 0:
                u, v = x+r(4,18), y+r(6,24)
                d.line((u,v,u+6,v-3,u+9,v-3,u+12,v-5), "#505973")
                box(u+3,v,3,1,"#505973")
            for a in [-1, 1]:
                for b in [-1, 1]:
                    d.line((x+a*5,y,x,y+b*5), "#303751")
            oval(x,y,2,2,"#756476")
    for y in (48, 193, 298):
        light_pool(240,y,185,95,(10,21,33))
    for j, row in enumerate(rows):
        for i, tile in enumerate(row):
            if tile != "=":
                continue
            x, y = i*32, j*32
            box(x,y,32,32,"#80374e")
            for k in range(32):
                box(x,y+k,32,1,pick(["#81374d","#7c354d","#80394d"]))
            for a,b in [(1,0),(-1,0),(0,1),(0,-1)]:
                if 0 <= j+b < 12 and rows[j+b][i+a] == "=":
                    continue
                for k,c in enumerate([ink,"#472338",gold,"#855349","#592739","#a95450"]):
                    if a:
                        box(x+(k if a<0 else 31-k),y,1,32,c)
                    else:
                        box(x,y+(k if b<0 else 31-k),32,1,c)
            if i == 7 and j not in (2,5,9):
                for u in [x+7,x+24]:
                    for v in range(y+4,y+32,8):
                        d.line((u,v-2,u+1,v,u,v+2,u-1,v,u,v-2),"#ba7355")
            star(x+16,y+16,7,"#97424a")
            if i == 7 and j in (2,5,9):
                for radius,c in [(15,ink),(14,gold),(13,"#452939"),(11,"#9b6250"),(10,"#35283e")]:
                    oval(x+16,y+16,radius,radius,c)
                d.polygon((233,y+9,247,y+23,233,y+23,247,y+9),"#a65b41")
                star(240,y+16,13,"#e1a462")
                star(240,y+16,8,light)
                oval(240,y+16,2,2,"#b03538")
    for j in (361,369):
        d.line((232,j,240,j+5,248,j), light, 2)


def pillar(x,y,h):
    # y is the foot. The overhanging crown is drawn separately above the actors.
    oval(x,y-2,15,4,ink)
    box(x-10,y-h,21,h-4,ink)
    for offset,width,color in [(-9,18,"#343454"),(-8,13,"#595778"),(-7,4,"#9691a4"),
                               (-6,1,"#ccc1b5"),(-2,2,"#777492"),(3,1,"#86819a"),(7,1,"#67617b")]:
        box(x+offset,y-h,width,h-5,color)
    for dy in [y-h,y-10]:
        band(x-11,dy,23,"402c40 e5ae66 9b5741 312036")
    band(x-13,y-6,27,"b4a8a6 68627b 45445f 27263e 171529")
    band(x-14,y-h-6,29,"1a1830 918b98 57485c eabc74 916042 462942")
    if h > 40:
        d.polygon((x-8,y-h+4,x+8,y-h+4,x+8,y-24,x,y-16,x-8,y-24),ink)
        d.polygon((x-7,y-h+4,x+6,y-h+4,x+6,y-25,x,y-18,x-7,y-25),"#962b42")
        box(x-6,y-h+5,2,21,"#ca4951")
        d.line((x-5,y-34,x-3,y-29,x,y-36,x+3,y-29,x+5,y-34),light)
        box(x-4,y-27,9,1,gold)


def arch(x,y):
    box(x,y,32,32,ink)
    for k in range(3):
        for i in (0,16):
            box(x+i,y+5+k*9,15,8,pick(["#383656","#433e5d","#48405e"]))
    moon = (x//32, y//32) in [(6,0),(8,0),(1,0),(13,0),(2,11),(12,11),(4,11),(10,11)]
    glass = [(5,"#254779"),(4,"#4896b8"),(2,"#a8e0ed")] if moon else [
        (5,"#992637"),(4,"#ff7027"),(2,"#ffe47a")]
    for w,c in [(11,"#716980"),(10,"#514e70"),(8,ink)]+glass:
        d.polygon((x+16-w,y+28,x+16-w,y+17,x+16,y+17-w,x+16+w,y+17,x+16+w,y+28),c)
    box(x+15,y+12,2,17,"#452536")
    box(x+10,y+20,12,2,"#452536")
    band(x,y,32,"96859a 625976 48425e be8256 5d3a44 211c32")
    band(x,y+29,32,"685572 2a243d 16162c")
    for i in (x+1,x+28):
        box(i,y+6,3,23,"#272438")
        box(i,y+6,1,23,"#817189")
    if moon:
        light_pool(x+16,y+22,25,35,(2,23,46))
        if y == 0:
            light_pool(x+12,y+40,30,48,(4,22,37))
            for i in (10,17):
                for v in range(5,27):
                    a = x+i-v//4
                    for u in range(6):
                        rgb = img.getpixel((a+u,32+v))
                        img.putpixel((a+u,32+v),tuple(int(c+k*(1-v/27)) for c,k in zip(rgb,(13,36,46))))
    else:
        light_pool(x+16,y+22,24,32,(69,20,1))


def leaves(x,y,palette):
    for dx,dy,w in [(-7,0,7),(7,1,7),(0,2,8),(-4,-5,7),(5,-4,6),(1,-8,6)]:
        for k,c in enumerate(palette[:4]):
            oval(x+dx-k//2,y+dy-k,w-k,w-k,c)
        for _ in range(12):
            a,b = r(-4,4),r(-5,2)
            box(x+dx+a,y+dy+b,2,1,palette[r(2,4)])


night = ["#131d33","#173247","#1f4d59","#2f6870","#608990"]
start(480,384)
floor()
for j,row in enumerate(rows):
    for i,tile in enumerate(row):
        x,y = i*32,j*32
        if tile == "#":
            light_pool(x+18,y+29,48,27,(-44,-47,-55))
            light_pool(x+18,y+30,32,14,(-27,-27,-31))
        if tile == "f":
            oval(x+16,y+26,15,5,ink)
            oval(x+16,y+25,13,4,"#4a443e")
            box(x+13,y+14,6,13,"#302234")
            box(x+14,y+15,2,12,"#a45b3f")
            leaves(x+16,y+15,night)
for j,row in enumerate(rows):
    for i,tile in enumerate(row):
        if tile != "#":
            continue
        x,y = i*32,j*32
        if j == 3:
            continue
        if j == 4 and i in (5,9):
            pillar(x+16,y+31,56)
        elif (j == 7 and i in (6,8)) or (j in (0,11) and i in (5,9)):
            pillar(x+16,y+31,24)
        else:
            arch(x,y)
            if (i,j) in [(1,4),(14,4),(0,7),(3,11),(11,11),(14,1)]:
                for _ in range(22):
                    a,b = x+r(0,27),y+r(5,34)
                    w = r(3,9)
                    d.polygon((a,b,a+w,b-3,a+w-2,b+3,a+1,b+4),pick([ink,"#342034","#483044"]))
                    d.line((a,b,a+w,b-3),pick(["#d46639","#954040","#875465"]))
                for _ in range(12):
                    box(x+r(0,31),y+r(24,44),r(1,4),2,"#2d2639")
for x,y in [(16,48),(464,48),(43,145),(448,145),(20,239),(466,239),(115,367),(365,367),
            (176,111),(304,111),(208,238),(272,238)]:
    light_pool(x,y+4,62,68,(108,33,-8))
    light_pool(x,y+24,22,38,(32,12,0))
    oval(x,y+1,10,4,ink)
    oval(x,y,9,3,"#b65332")
    oval(x,y-1,8,2,"#ff992c")
    box(x-8,y+2,16,1,"#f49441")
img.save(game/"assets/campaign/palace.png")


# 8 flame phases, architectural silhouettes, three kinds of foliage and smoke.
start(256,64)
for frame in range(8):
    t = frame*pi/4
    x = 16+32*frame
    for dx,h,w,phase in [(-5,12,4,2),(5,13,4,4),(0,21,6,0)]:
        length = round(h+3*sin(t+phase))
        for k,c in enumerate(["#cb3037","#ff5b1e","#ffad23","#fff395"]):
            height = round(length*(1-.22*k))
            for j in range(height):
                f = j/height
                drift = int((3*sin(5*f-t+phase)+2)*f)
                width = max(0,round((w-k)*(1-f**1.6)))
                box(x+dx+drift-width,30-j,2*width+1,1,c)
    box(x+round(sin(t)*4),3+frame%3,1,2,"#ffbb4a")
# Raised, bevelled capitals and broken parapets.
for x in (0,32):
    box(x+2,40,28,13,ink)
    band(x+1,41,30,"c3b2ac 85839a 76768f 726f88 494767 29263e e2ab69 884749 4c3246")
    if x == 0:
        for u in (3,23):
            oval(u+3,42,3,3,ink)
            oval(u+3,41,2,2,"#a19baa")
            box(u+3,41,1,2,"#44344a")
        star(16,43,7,gold)
        star(16,43,5,light)
        oval(16,43,1,1,"#c03039")
    else:
        for u in (34,45,56):
            box(u,36,7,9,ink)
            band(u,37,6,"c7b2a4 82778a 75677d 514861 494159 332b42")
for k,palette in enumerate([night,["#34384c","#626478","#9ca1a7","#dbdfd6","#ffffe4"],
                            ["#192e4a","#25556b","#3f8491","#aed1df","#f2ffff"],
                            ["#393f52","#626478","#9297a0","#c5cacf","#ffffdf"]]):
    if k != 2:
        leaves(80+32*k,49,palette)
        if k in (3,5):
            for dx,dy in [(-7,-3),(6,-1),(-1,-7)]:
                x,y = 80+32*k+dx,49+dy
                oval(x,y,5,5,palette[2])
                oval(x,y-2,5,4,palette[3])
                oval(x-1,y-3,3,3,palette[4])
        continue
    for x,top in [(135,11),(152,8),(143,2)]:
        for level in range(3):
            y = 32+top+level*5
            for i,c in enumerate(palette):
                w = 5+level-i
                d.polygon((x,y-1,x-w,y+9-i,x,y+11-i,x+w,y+9-i),c)
            box(x-2,y+4,2,2,"#d9f4ff")
for u,v,w in [(200,51,6),(208,46,8),(216,50,6),(208,53,6)]:
    oval(u,v,w,w,"#25192b90")
for u,v,w in [(200,48,4),(208,43,6),(216,48,5)]:
    oval(u,v,w,w,"#78607188")
for k in range(16,0,-1):
    oval(240,48,k-1,k-1,(255,130,35,int(200*(1-k/16)**2)))
img.save(out/"details.png")
