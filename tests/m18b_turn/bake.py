"""Three original turn cels in company order. Run with Pillow from the repo root."""
from pathlib import Path
from runpy import run_path
from PIL import Image, ImageDraw, ImageFilter

palette = run_path("tools/art/portraits/bake.py")
dark, lit = palette["dark"], palette["lit"]
cast = palette["CAST"] + [
    "693745 b42f43 ffc357 e75434 2 wide crop helm",
    "4d3540 a52b47 ffd278 a34542 3 lad tail hunter",
    "5a3543 c43e30 ffea9c f68437 3 wide spikes fighter",
    "39324b 953259 f3a55d d93929 1 sly fringe scholar",
    "685342 348491 ddb967 329fa7 2 lad mop plate"]
ink, gold, light, iron, leather = "#16152c", "#ffce64", "#fff5d6", "#a6bedb", "#884437"
sheet = Image.new("RGBA", (384, len(cast)*64))


def start():
    global tile, d
    tile = Image.new("RGBA", (64, 64))
    d = ImageDraw.Draw(tile)


def put(col):
    frame = Image.new("RGBA", tile.size, ink)
    frame.putalpha(tile.getchannel("A").filter(ImageFilter.MaxFilter(3)))
    frame.alpha_composite(tile)
    sheet.paste(frame, (col*64, row*64))


def p(color, *points):
    d.polygon(points, color)


def l(color, width, *points):
    d.line(points, color, width, joint="curve")


def jewel(x, y, color):
    for size, fill in [(4, ink), (3, gold), (2, color)]:
        p(fill, x-size,y, x,y-size-1, x+size,y, x,y+size+1)
    d.point((x-1,y-1), light)


def portrait(k):
    start()
    # Neck at (24,30). The far cheek and eye disappear before the nose reaches profile.
    x = 29+k*2
    a = 17+k
    d.ellipse((11,6,34,28), dark(h))
    if cut in ("tail","braid","long","waves","curls","bun"):
        d.ellipse((5,7,17,19), dark(h))
        for i in range(1 if cut=="bun" else 6):
            u, v = 9+(0,3,1,-2)[i%4], 17+4*i
            d.ellipse((u-4,v-4,u+4,v+4), dark(h))
            d.ellipse((u-3,v-4,u+2,v+1), h)
            l(lit(h),1,u-2,v-2,u,v-3)
        l(t,2,14,10,14,17)
    p(dark(s),a-2,14,33,13,35,21,33,26,28+k,30,a,25)
    p(s,a,16,33,15,34,21,32,26,28+k,29,21+k,25)
    p(dark(s),x,21,x+2,23,x,23)
    l(light,1,x+1,22,x+2,22)
    l("#874142",1,x-3,25,x,25)
    if face in ("elder","veteran","wide") and row!=3:
        p(dark(h),a,21,26+k,26,32,26,31,30,28,32,a,26)
        l(lit(h),1,21,25,28,30,30,29)
    d.ellipse((12,6,33,17),h)
    p(h,12,17,8,9,17,10,19,4,24,9,31,8,37,14,32,13,35,17,
      x-2,14,x-5,18,x-6,15,a+1,21,a-1,18,a-2,27,14,24,10,26)
    if cut in ("swept","spikes","mop"):
        p(h,13,24,6,19,13,19,5,13,14,15,8,5,19,11,16,4,26,9,31,5,30,13)
    for j in (13,18,23,28):
        l(lit(h),2,j,13,j+2,11,j+3,11)
        l(dark(h),1,j-3,18,j,14)
    for u,w in [(x-6,5),(x+1,3-k)]:
        if w<2:
            continue
        l(light,3,u,21,u+w-1,21)
        l(e,2,u+w-2,20,u+w-2,22)
        l(ink,1,u-1,19,u+w-1,19,u+w-1,21)
        l(ink,1,u,17,u+w-1,18)
        d.point((u+w-2,20),light)
    l(t,2,a-3,22,a-2,25)
    if suit=="royal":
        p("#ae602d",14,15,13,9,21,12,x-2,6,x,12,34,9,33,14)
        l(gold,2,14,13,22,15,33,12)
        jewel(x-3,13,"#278ee8")
    if row in (0,2,4):
        for j in range(3):
            l(light,2,16-j,18-j,12-2*j,16-3*j)
        jewel(15,17,c)
    if row==1:
        l("#eee2d6",2,13,18,19,13)
        l("#974338",1,x-7,22,x-6,24)
    if row==3:
        l("#9d513f",1,21+k,24,23+k,22)
    if suit=="helm":
        d.ellipse((10,6,35,18),dark(iron))
        p(iron,12,14,18,8,26,7,34,14,x,12)
        l(lit(iron),2,16,12,22,8,29,10)
        p(ink,18+k,21,34,21,34,26,28+k,30,20+k,26)
        for j in range(23+k,34,3):
            l(iron,1,j,22,j,26)
        l(t,2,11,17,x,16,35,17)
        p(c,22,8,17,4,9,3,2,10,11,7,7,12,17,7)
        jewel(20,16,c)
    put(2*k)


def jacket(k):
    start()
    heavy = suit in ("heavy","plate","machine","helm")
    mail = iron if heavy or suit in ("knight","scale","royal") else c
    if row==3:
        mail = leather
    a = 9+k+(0 if heavy else 2)
    b = 39-k-(0 if heavy else 2)
    x = 27+k
    p(dark(c),a,10,24,7,b,11,b,21,32,28,34,36,14,36,16,27,a,20)
    p(dark(mail),a,12,b,12,b,20,x,28,a+2,22)
    p(mail,a+3,13,x,16,b-1,12,b-2,20,x,25,a+5,20)
    p(lit(mail),x,16,b-2,13,b-2,18,x,23)
    l(lit(mail),2,a+4,16,x-2,18)
    l(t,1,a+2,21,x,26,b-2,21)
    if row in (3,4) or suit=="hunter":
        l(ink,5,a+2,10,x+3,27)
        l(leather,3,a+2,10,x+3,27)
        l(t,1,a+3,10,x+4,27)
    scarf = "#cf3843" if row==0 else c
    p(dark(scarf),a-1,9,18,7,29,7,b,10,x,17,a,13)
    l(scarf,3,a,10,x,14,b,10)
    l(lit(scarf),1,a+1,9,x,12,b,9)
    jewel(x,15,"#49defc" if row==0 else t)
    l(ink,6,15,29,33,29)
    l(leather,4,15,29,33,29)
    l(gold,1,15,27,33,27)
    jewel(x-1,29,t)
    if row==3:
        p(dark(leather),15,32,32,32,35,47,15,49)
        p(leather,17,32,31,32,33,45,19,47)
        l(t,1,17,34,19,45,32,44)
    put(2*k+1)


for row, spec in enumerate(cast):
    hair, cloth, trim, eye, skin, face, cut, suit = spec.split()
    h,c,t,e = ["#"+v for v in (hair,cloth,trim,eye)]
    s = palette["SKIN"][int(skin)]
    for cel in range(3):
        portrait(cel)
        jacket(cel)
out = Path("game/assets/turn")
out.mkdir(exist_ok=True)
sheet.save(out/"quarter.png")
