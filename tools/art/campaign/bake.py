"""python tools/art/campaign/bake.py   (Python 3, Pillow 13)"""
import re
from math import sin, cos
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

game = Path(__file__).resolve().parents[3] / "game"
out = game / "assets/campaign"
contract = (game / "core/contracts/campaign_maps.gd").read_text("utf8")
rng = Random(1294)
r, pick = rng.randint, rng.choice


def start(w, h):
    global art, pen
    art = Image.new("RGBA", (w, h))
    pen = ImageDraw.Draw(art)


def box(x, y, w, h, c):
    pen.rectangle((x, y, x+w-1, y+h-1), "#"+c)


def line(c, *points):
    pen.line(points, "#"+c)


def poly(c, *points):
    pen.polygon(points, "#"+c)


def oval(x, y, w, h, c):
    pen.ellipse((x-w, y-h, x+w, y+h), "#"+c)


def glow(x, y, radius):
    for j in range(max(y-radius, 0), min(y+radius, art.height)):
        for i in range(max(x-radius, 0), min(x+radius, art.width)):
            fall = 1-((j-y)**2+(i-x)**2)/radius**2
            if fall > 0:
                a, b, c, _ = art.getpixel((i, j))
                f = int(fall**3*12)
                art.putpixel((i, j), (min(a+11*f,255), min(b+4*f,255), c-f, 255))


def fire(x, y, size):
    glow(x, y, size*4)
    for i in range(-size, size+1):
        h = r(2, 6)+int((size-abs(i))*(1+sin(i*1.5)))
        for k, c in enumerate(("cc3936", "ff6826", "ffb52c", "fff5a1")):
            box(x+i, y-h, 1, h, c)
            h = max(1, h*2//3)
        if r(0, 2) == 0:
            box(x+i+2, y-h-r(8, 16), 1, 2, "ffb643")


def tree(x, y, night):
    colors = ("101831 172744 1c3b54 265567 397389 6ea1ad" if night else pick([
        "1e3936 255344 3b7844 659640 9bb744 d4db6a",
        "1b3842 245649 307547 499349 80b84c bed964"])).split()
    oval(x, y+11, 14, 4, colors[1])
    box(x-3, y, 6, 13, "392836")
    line("aa6842" if not night else "4a4860", x-1,y,x-1,y+10,x-4,y+12)
    for dx, dy, radius in [(0,2,8), (8,0,6), (-8,0,6), (5,-6,6), (-5,-5,7), (0,-9,6)]:
        a, b = x+dx, y+dy
        for k in range(5):
            oval(a-k//3, b+2-k, radius-k, radius-k, colors[k])
            for _ in range(7):
                u = r(k-radius, radius-k)
                box(a+u, b-k+r(-2,2), 2, 1, colors[k+r(0,1)])
        box(a-2,b-5,3,1,colors[5])


def wall(x, y):
    box(x, y+1, 32, 33, "15142b")
    for j in range(4):
        for i in range(3+j%2):
            a = max(x, x+11*i-5*(j%2))
            b = y+7+j*6
            w = min(x+32, x+11*i+10-5*(j%2))-a
            box(a,b,w,5,pick(["393953","454661","393e5b"]))
            box(a,b,w,1,"5c6080")
            box(a+r(0,w-3),b+2,2,1,"353750")
    for j,c in enumerate(["8594ad","585e7a","444969","40415e","31314c","9a98aa","535379","222237"]):
        box(x,y+j,32,1,c)
    for i in range(x+1,x+32,8):
        box(i,y,6,6,"19192f")
        box(i,y,5,5,"52587a")
        box(i,y,5,2,"9caacc")
        box(i,y,1,5,"7e86a3")
    for i in (x+3,x+25):
        box(i,y+9,5,22,"222339")
        box(i,y+10,3,20,"535778")
        for j in (9,24,29):
            box(i-1,y+j,6,2,"727393")
    a = x+16
    if (x//32+y//32)%3:
        poly("261934", a-6,y+7,a+6,y+7,a+6,y+23,a,y+29,a-6,y+23)
        poly("952d48", a-5,y+7,a+4,y+7,a+4,y+22,a,y+27,a-5,y+22)
        box(a-4,y+8,2,14,"c54d53")
        line("edb86e",a-4,y+15,a-2,y+18,a,y+13,a+2,y+18,a+3,y+15)
        box(a-3,y+19,6,1,"edb86e")
        box(a-7,y+7,15,1,"ffcd83")
    else:
        box(a-3,y+10,7,16,"131429")
        box(a-1,y+11,3,13,"ff8845")
        box(a-1,y+16,3,2,"57354a")
        glow(a,y+16,20)


def palace():
    for j in range(0, art.height, 8):
        for i in range(-8 if j%16 else 0, art.width, 16):
            box(i,j,16,8,"292942")
            box(i,j,15,7,pick(["434866","494d6b","464965","404560"]))
            box(i+1,j,13,1,"595e7a")
            box(i+r(1,11),j+4,3,1,"383c58")
    for x,y in cells("="):
        box(x,y,32,32,"333451")
        for j in range(y,y+32,8):
            for i in range(x,x+32,16):
                box(i,j,15,7,pick(["696b86","626983","676e8a"]))
                box(i+1,j,13,1,"9196aa")
                box(i,j+1,1,5,"80869d")
                box(i+r(1,11),j+4,3,1,"585e7d")
        edges(x,y,["282944","cca373","876878","343651"])
        if x == 224 and y in (64,160,288):
            for size,c in [(15,"30314d"),(13,"c89965"),(12,"403c60"),(10,"2d3153")]:
                oval(x+16,y+16,size,size,c)
            for s in (-1,1):
                poly("ecc181",x+16,y+5,x+16+3*s,y+13,x+16+11*s,y+16,
                     x+16+3*s,y+19,x+16,y+27)
            oval(x+16,y+16,2,2,"b84652")
    for _ in range(1300):
        i,j = r(0,479),r(0,383)
        box(i,j,r(1,3),1,pick(["34364f","515372","6b6c86"]))
    for x,y in cells("f"):
        tree(x+16,y+16,True)
    for x,y in cells("#"):
        wall(x,y)
    for x,y in cells("#"):
        if x in (0,448,32,416) or (x in (160,288) and y in (0,224,352)):
            fire(x+r(11,20),y+r(10,17),r(8,12))
        elif y == 128:
            oval(x+16,y+24,7,4,"17172a")
            oval(x+16,y+22,6,3,"ba8256")
            fire(x+16,y+21,6)
    for j in (365,373):
        line("ffe2a2",232,j,240,j+5,248,j)
        line("d4a052",232,j+1,240,j+6,248,j+1)


def edges(x,y,colors):
    for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)):
        i,j = x//32+dx,y//32+dy
        if not (0<=i<len(rows[0]) and 0<=j<len(rows)) or rows[j][i] in "=b":
            continue
        for k,c in enumerate(colors):
            if dx:
                box(x+(k if dx<0 else 31-k),y,1,32,c)
            else:
                box(x,y+(k if dy<0 else 31-k),32,1,c)


def cottage(x,y,kind):
    dark = "382533"
    box(x+2,y+5,60,27,dark)
    box(x+5,y+14,54,15,"dfa76b")
    for i in (6,21,41,55):
        box(x+i,y+15,3,14,"6f4031")
        box(x+i,y+16,1,12,"9a5e38")
    for i in (11,45):
        box(x+i,y+18,8,9,dark)
        box(x+i+1,y+19,6,6,"ffcc62")
        box(x+i+3,y+19,1,6,"754232")
        box(x+i,y+21,8,1,"754232")
        box(x+i-1,y+26,10,1,"fff0aa")
    box(x+25,y+16,15,15,dark)
    for i in range(27,39,3):
        box(x+i,y+17,2,13,"99512f")
    box(x+35,y+23,2,2,"ffd867")
    box(x+23,y+30,19,2,"ba916c")
    roof = {"forge":"39374a 515668 8890a0","hut":"354339 55704c 99a465",
            "home":"842f2b bc5032 f28449"}[kind].split()
    for j in range(4,-1,-1):
        a,b = x+6-j,y+j*3
        box(a-1,b,54+j*2,6,dark)
        for i in range(a,a+52+2*j,5):
            box(i,b,5,4,roof[0])
            box(i,b,4,3,roof[1])
            box(i,b,3,1,roof[2])
    box(x+5,y,55,2,"ffb062")
    box(x+6,y+2,53,1,dark)
    if kind=="forge":
        box(x+7,y,14,27,"504454")
        for j in range(0,18,4):
            box(x+7,y+j,13,1,"99847c")
            box(x+10+j%8,y+j,1,4,dark)
        box(x+4,y,20,3,"322637")
        oval(x+14,y+22,7,6,dark)
        fire(x+14,y+26,6)
        poly(dark,x+28,y+7,x+44,y+7,x+42,y+11,x+38,y+12,x+40,y+16,
             x+31,y+16,x+33,y+12)
        box(x+28,y+7,16,2,"d7e7e4")
    if kind=="hut":
        for s in (-1,1):
            line("fff4bf",x+32,y+14,x+32+s*9,y+8,x+32+s*11,y+4)
            line("fff4bf",x+32+s*6,y+10,x+32+s*6,y+4)
            line("fff4bf",x+32+s*8,y+9,x+32+s*12,y+8)
        poly("ffe5b0",x+29,y+10,x+35,y+10,x+32,y+17)
    if (x,y) in ((32,384),(480,96)):
        fire(x+47,y+14,10)


def village():
    grass = "55804c 729648 8aa848 9eb34e b6be59".split()
    for y in range(art.height):
        for x in range(art.width):
            box(x,y,1,1,grass[round(2+.62*(sin(y/26+x/13+sin(y/9))+cos(y/13+sin(x/12)*2)+sin(x/31-y/35+cos(y/7))))])
    for _ in range(8600):
        x,y = r(0,639),r(0,479)
        box(x,y,r(2,5),1,pick(grass))
        if not r(0,4):
            line("d3d96b",x-1,y-2,x,y,x+2,y-3)
            if not r(0,4):
                box(x,y-3,2,2,pick(["ffefae","ff993f","f9efe8"]))
    for x,y in cells("="):
        box(x,y,32,32,"dcb070")
        edges(x,y,["91a14f","ad9953","bc9052","d19e5e"])
        for _ in range(56):
            a,b = x+r(0,29),y+r(0,31)
            box(a,b,r(1,5),1,pick(["eac47d","bc9256","d0a060","f3cf8b"]))
            if not r(0,8):
                box(a,b,4,2,"b38554")
                box(a,b,3,1,"ffe09c")
    for y in range(480):
        for s in (-1,1):
            bank = round(16+sin(y/10)+sin(y/5)+r(-1,1))
            for i in range(bank+6):
                box(336+s*i,y,1,1,["266ca2","2887ad","35a5b6","59c5c0",
                    "a7e6c7","35545a","624637","99704a","cba768","639044","98b34c"][max(i//5,i-bank+5)])
    for _ in range(680):
        box(r(322,345),r(0,479),r(2,7),1,pick(["68cacc","358eb1","95e3d8"]))
    for x,y in cells("b"):
        box(x-7,y,46,32,"3b2930")
        for i in range(x-6,x+38,4):
            box(i,y+2,3,27,pick(["ac693c","ce8043","b97743"]))
            box(i,y+2,1,27,"ecad67")
            box(i+1,y+r(6,17),1,6,"8e4f34")
        for j in (y+1,y+26):
            box(x-7,j,46,4,"452933")
            box(x-7,j,46,2,"b46532")
            box(x-7,j,46,1,"ffcb79")
            for i in range(x-8,x+40,14):
                box(i,j-2,6,8,"382735")
                box(i+1,j-1,4,6,"995036")
                box(i,j-2,6,3,"ffc976")
                box(i+1,j-1,3,1,"af6937")
                box(i,j+2,6,1,"788086")
    for x,y in cells("f"):
        tree(x+16,y+16,False)
    for x,y in cells("#"):
        if rows[y//32][x//32-1]!="#":
            cottage(x,y,{(192,64):"forge",(416,192):"hut"}.get((x,y),"home"))
    # Split rails frame the front gardens along the edges of passable tiles.
    for x,y in [(32,416),(480,416),(480,96),(416,224),(192,96)]:
        for i in (0,44):
            box(x+i,y+2,20,4,"583935")
            box(x+i,y+2,20,1,"ffcb77")
            for j in (1,9,16):
                box(x+i+j,y,3,8,"653b30")
                box(x+i+j,y,2,6,"b0743d")
                box(x+i+j,y,3,1,"f4c675")
                box(x+i+j,y+3,1,1,"593034")
    # Roadside signs leave the centre clear for the visiting unit.
    for x,y,kind in [(192,128,"forge"),(416,320,"hut"),(128,256,"home")]:
        x -= 4
        y += 9
        box(x+3,y-5,3,12,"513237")
        box(x,y-9,12,10,"382632")
        box(x+1,y-8,10,8,"9c4c30")
        if kind=="forge":
            poly("fff4ad",x+1,y-7,x+10,y-7,x+8,y-4,x+6,y-4,x+8,y-2,x+4,y-2,x+5,y-4)
        if kind=="hut":
            line("fff4ad",x+2,y-7,x+6,y-2,x+9,y-7)
            for i in (4,8):
                box(x+i,y-7,1,4,"fff4ad")
        if kind=="home":
            poly("fff4ad",x+1,y-5,x+5,y-8,x+10,y-5,x+9,y-5,x+9,y-2,x+3,y-2,x+3,y-5)
            box(x+5,y-4,2,3,"753d32")


def cells(symbol):
    for j,row in enumerate(rows):
        for i,ch in enumerate(row):
            if ch == symbol:
                yield i*32,j*32


for scene in (palace,village):
    name = scene.__name__
    block = contract.split("const "+name.upper()+":")[1].split("= [")[1].split("]")[0]
    rows = re.findall(r'"([frb.=#]+)"',block)
    start(len(rows[0])*32,len(rows)*32)
    scene()
    if scene == palace:
        # Keep consuming the original RNG sequence for village and recruits.
        import runpy
        runpy.run_path(str(Path(__file__).resolve().parents[1]/"scenery/bake.py"))
    else:
        art.save(out/(name+".png"))


ink, gold, white = "19162b","ffcd53","fffbe1"
blue = ["182958","194498","206ae0","40bfff","abf8ff"]
skin = "ffbd83"


def stamp(x,y,palette,*pattern):
    for j,row in enumerate(pattern):
        for i,c in enumerate(row):
            if c!=".":
                box(x+i,y+j,1,1,palette[int(c)])


def axe(x,y,f):
    # The blade rotates from behind the head to the end of the downswing.
    a,b = {6:(4,6),7:(24,6),8:(27,19),9:(25,13)}.get(f,(x+5,y-8))
    if f == 6:
        x -= 9
    line(ink,x-(a-x)//2,y-(b-y)//2,a,b)
    line("bf7135",x-(a-x)//2-1,y-(b-y)//2,a-1,b)
    line(gold,x,y,a,b)
    head = ["393854","626889","adbfda","e6faff",white,gold]
    if f==8:
        stamp(a-4,b-3,head,"..0101..","..1121..","22155122",".122221.",".012210.",
              "20111102","32222223",".433334.")
        line(white,27,7,30,12,30,16)
        line("89d9ff",25,8,28,12)
    else:
        stamp(a-3,b-4,head,"......23","....1234","22111223","11551223","01551223",
              "..011223","....1234","......23")
    box(x-2,y-1,4,3,"8f4931")
    box(x-2,y-1,3,2,skin)


def bow(x,y,f):
    draw = {6:6,7:11,8:1,9:4}.get(f,3)
    line("ffefba",x,y-9,x-draw,y,x,y+9)
    for i,c in enumerate((ink,"ce6b31",gold)):
        line(c,x+i,y-9,x+i+4,y-4,x+i+4,y+4,x+i,y+9)
    if f in (6,7,8):
        end = 30 if f==8 else x+7
        line(white,x-draw,y,end,y)
        poly("bffaff",end,y,end-3,y-2,end-3,y+2)
        box(x-draw-1,y-1,3,3,skin)
    box(x+2,y-1,4,3,"a65831")
    box(x+2,y-1,3,2,skin)


def frame(bruno,f):
    start(32,32)
    stride = [0,0,2,0,-2,0,0,1,2,0,-1,0][f]
    x = 14+[0,0,0,0,0,0,-1,1,2,1,-3,-1][f]
    y = 9+[0,1,0,1,0,1,0,0,1,0,2,1][f]
    for s in (-1,1):
        foot = x+s*(3+stride)
        h = 25-int(stride*s>0)
        box(foot-2,20,4,h-18,ink)
        box(foot-1,h-3,3,3,"85432e")
        box(foot-1,h-3,3,1,gold)
        box(foot-1,h,4,2,ink)
    tail = 22-abs(stride)-(f in (3,8))
    poly(blue[0],x,y+4,x-6,y+3,x-10,tail,x-5,tail+1,x+1,y+8)
    poly(blue[2],x-3,y+4,x-6,y+4,x-10,tail-1,x-5,tail,x,y+7)
    line(blue[3],x-5,y+5,x-8,tail-2)
    line(gold,x-10,tail,x-5,tail+1)
    stamp(x-4,y+4,blue,"122333332","223444432","122333332","112222221",
          "011222211","000000000","122222221","233211232")
    box(x,y+9,2,1,gold)
    if bruno:
        stamp(x-3,y+5,["542633","9a4827","c67639",gold],
              "2.....2","1211121","1222211","1311131","0003300","1222211","1111111")
        stamp(x-5,y-6,[ink,"6a2926","a74625","e27937",skin,"ffdda0",blue[2],blue[3]],
              "..2323232..",".233333332.","12222222221","16777777776","16666666661",
              "1124444454.","1444144104.",".142444404.",".1122444444","..12111114.",
              "...1122211.",".....1111..")
        stamp(x-7,y+5,blue,".23332.","2344432","1233321","0111110")
        box(x-6,y+9,4,3,skin)
        box(x-6,y+11,5,2,"603442")
        axe(x+5,y+7,f)
    else:
        for i in (0,2):
            line("894733",x-9+i,y+1,x-4+i,y+10)
            box(x-10+i,y,2,3,white)
        poly("762e26",x-3,y-4,x-8,y-5,x-10,y+3,x-6,y,x-4,y+2)
        line("ff9241",x-4,y-4,x-8,y-4,x-9,y)
        stamp(x-5,y-7,[ink,"8c3024","ca5325","ff9842",skin,"ffe2ab",blue[2],blue[3],"197468"],
              "...677766..","..67777666.",".6676666622","16662223333","1623332223.",
              "1623244554.","1622444444.","1624414404.",".121444484.",".121444445.",
              "..1244455..","..12266666.")
        stamp(x-6,y+5,blue,".2332.","234432","123332","011110")
        box(x-5,y+9,5,2,"9c5932")
        box(x-1,y+10,3,2,skin)
        hand = 23 if f in (7,8) else x+4
        box(x+4,y+6,hand-x,2,blue[2])
        bow(hand,14 if 6<=f<=8 else min(y+7,17),f)
    if f==10:
        for j in range(28):
            for i in range(32):
                a,b,c,alpha = art.getpixel((i,j))
                if alpha:
                    art.putpixel((i,j),((a+255)//2,(b+157)//2,(c+119)//2,255))
        line(white,23,5,26,2)
        line(gold,25,8,29,7)
    result = Image.new("RGBA",(32,32))
    d = ImageDraw.Draw(result)
    d.ellipse((5,25,26,27),"#16182a88")
    border = Image.new("RGBA",(32,32),"#"+ink)
    for offset in ((1,0),(-1,0),(0,1),(0,-1)):
        result.paste(border,offset,art)
    result.paste(art,(0,0),art)
    assert result.getbbox()[3]<=28
    return result


sheet = Image.new("RGBA",(384,64))
for row in range(2):
    for f in range(12):
        sheet.paste(frame(row==0,f),(32*f,32*row))
sheet.save(out/"recruits.png")
