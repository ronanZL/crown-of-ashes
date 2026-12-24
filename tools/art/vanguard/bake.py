"""Bake original articulated map sprites. Run with Python + Pillow."""
from pathlib import Path
from runpy import run_path
from PIL import Image, ImageDraw, ImageFilter

here = Path(__file__).resolve()
portrait = run_path(str(here.parents[1] / "portraits/bake.py"))
mix = portrait["mix"]
sheet = Image.new("RGBA", (48*42, 40*62))
ink, steel, light, gold, white = "#171427", "#687298", "#bcd7ed", "#ffbd48", "#fff6d7"
red, wine, cyan = "#ec3940", "#7a1834", "#60faff"
cast = portrait["CAST"] + [
    f"{hair} db3238 ffb949 e47236 2 wide crop {job}" for hair, job in zip(
        ["9a422a","5d6077","812339","985c44","493249","ce6639","7158a1","dec497"],
        ["raider","guard","hood","soldier","captain","fighter","mage","veil"])]


def begin():
    global tile, d
    tile = Image.new("RGBA", (48,40))
    d = ImageDraw.Draw(tile)


def put(col,row,outline=True):
    if outline:
        mask = tile.getchannel("A")
        assert all(0 < v < bound for v,bound in zip(mask.getbbox(),(48,40,48,40))), (col,row,mask.getbbox())
        border = Image.new("RGBA",tile.size,ink)
        border.putalpha(mask.filter(ImageFilter.MaxFilter(3)))
        border.alpha_composite(tile)
        sheet.paste(border,(48*col,40*row))
    else:
        sheet.paste(tile,(48*col,40*row))


def pts(p):
    return [(x+24,y+20) for x,y in zip(p[::2],p[1::2])]


def line(c,*p,w=1):
    d.line(pts(p),c,w)


def poly(c,*p):
    d.polygon(pts(p),c)


def box(c,x,y,w=1,h=1):
    d.rectangle(pts((x,y,x+w-1,y+h-1)),c)


def oval(c,x,y,w,h):
    d.ellipse(pts((x-w,y-h,x+w,y+h)),c)


def head(i,side,back):
    hair,coat,trim,eye,tone,face,cut,job = cast[i].split()
    a,c,t,e = ["#"+v for v in (hair,coat,trim,eye)]
    skin = portrait["SKIN"][int(tone)]
    if job in ("guard","soldier","captain"):
        a = steel
    if job in ("hood","thief","veil","mage"):
        a = c
    shadow,hi = mix(a,ink,.52),mix(a,white,.46)
    x = 2 if side else 0
    begin()
    if cut in ("tail","braid","bun") or job in ("guard","captain"):
        plume = red if job in ("guard","captain") else a
        oval(mix(plume,ink,.46),-5,-3,3,3)
        if cut!="bun":
            poly(plume,-4,-5,-7,-5,-9,-1,-8,4,-10,5,-6,4,-6,-1)
            line(mix(plume,white,.4),-8,-3,-7,-5,-5,-5)
            if cut=="braid":
                box(t,-9,3,3)
        box(t,-5,-6,2,4)
    oval(shadow,0,0,6,6)
    oval(a,0,-1,6,5)
    if cut in ("long","waves","bob","curls"):
        length = {"long":10,"waves":8,"bob":5,"curls":6}[cut]
        for s in ([-1] if side else [-1,1]):
            poly(shadow,4*s,-3,6*s,-2,7*s,3,8*s,length,4*s,length-2,3*s,1)
            line(a,5*s,-2,5*s,3,7*s,length-1,w=2)
            line(hi,5*s,0,6*s,2)
            if cut in ("waves","curls"):
                oval(a,6*s,4,2,2)
                line(hi,7*s,3,6*s,4,7*s,5)
        if back:
            poly(a,-5,0,5,0,3,length-1,1,length-3,-1,length,-4,length-2)
            line(shadow,-3,2,-2,length-2,0,3)
    if not back:
        box(mix(skin,wine,.39),x-5,0,10,5)
        box(skin,x-4,1,9,3)
        box(skin,x-2,4,6)
        box(mix(skin,white,.42),x,4,3)
        for u in ([3] if side else [-2,2]):
            box(ink,u,1,2,2)
            box(e,u,2)
            box(white,u+1,1)
            box(ink,u-1,0,2)
        if side:
            box(skin,7,2)
            box(shadow,-3,0,3,4)
            box(skin,-2,2,2)
        if face in ("elder","veteran"):
            line(shadow,x-3,3,x-1,5,x+2,5,x+3,4,w=2)
            line(hi,x-2,4,x,5,x+2,4)
        elif job in ("thief","hood","mage"):
            box(mix(c,ink,.5),x-3,3,7,2)
            box(c,x-2,3,5)
    if job in ("guard","captain","soldier"):
        line(light,-5,-1,5,-1,w=2)
        box(ink,-3+x,1,7,2)
        box(red,x,1,2)
        box(gold,x,-3,1,6)
        box(white,-3,-4,5)
        if job=="captain":
            poly(red,-5,-4,-1,-8,4,-7,1,-5)
    elif job in ("veil","thief","hood","mage"):
        poly(a,-5,-2,-2,-6,3,-6,5,-2)
        line(t,-5,3,-4,-1,0,-4,4,-1,5,3)
        if back:
            poly(shadow,-4,0,4,0,0,4)
    else:
        if cut=="spikes" or job=="raider":
            poly(a,-5,1,-8,-3,-5,-3,-6,-7,-2,-5,0,-9,2,-5,6,-6,5,-2)
            line(hi,-5,-5,-3,-3,0,-7)
        elif cut=="swept":
            poly(a,-5,2,-9,0,-6,-1,-9,-5,-4,-4,-6,-7,1,-6,6,-3)
            line(shadow,-8,-4,-5,-2,-3,-2)
            line(hi,-5,-6,0,-5,4,-3)
        elif cut in ("mop","curls","waves"):
            for u in (-4,-1,2,4):
                oval(a,u,-4+int(abs(u)==4),2,2)
                box(hi,u-1,-5+int(abs(u)==4),2)
        elif cut=="crop":
            line(shadow,-5,0,-4,-3,4,-3,5,0)
        elif cut=="bob":
            line(hi,-5,1,-5,-3,0,-5,5,-3)
            box(t,-6,2,3)
        if not back:
            poly(a,-4,-2,5,-2,6,0,3,-1,1,1,1,-1,-3,2,-3,0,-5,2)
        else:
            line(a,-4,1,-2,3,-1,1,1,3,3,1,4,2,w=2)
        line(hi,-4,-2,-2,-4,1,-4)
        line(mix(a,ink,.28),-5,-1,-2,-2,0,-1,3,-3)
        if not back and cut in ("tail","braid","swept","long","waves"):
            poly(a,-4,-3,2,-2,-1,1,-1,-1,-4,3)
            line(hi,-4,0,-2,-2,0,-2)
        if cut in ("tail","braid","bun"):
            box(t,-7,-5,2,3)
            box(white,-7,-5)
            if cut=="braid":
                for v in range(-2,4,2):
                    line(hi,-9,v,-8,v+1,-7,v)
        box(hi,3,-3,2)
        box(white,-2,-3)
        if job in ("royal","leaf") or i==2:
            line(t,-5,-3,-4,0,-2,-1)
            box(white,-5,-3)
            if not side:
                line(t,5,-3,4,0,2,-1)
            if i==2:
                box(white,-5,-1,3,2)
                box(red,-4,0)
        if job in ("fighter","raider","smith","wrap"):
            box(red if i>=34 else t,-5,-2,11,2)
            box(white,-3,-2,3)
    if i in (7,27):
        poly(c,-7,-1,-3,-5,0,-9,6,-8,3,-7,5,-3,7,-2)
        line(t,-7,-1,1,-2,7,-2)
    if i in (18,25) or job=="raider":
        for s in (-1,1):
            line(gold,s*4,-2,s*6,-4,s*6,-6,w=2)
            box(white,s*6,-6)
    mode = side+2*back
    put(i,mode)
    # Wincing face and lowered fringe. Keep the rear pose readable at 1x.
    if back:
        line(shadow,-5,1,-3,3,0,2,3,3,5,1,w=2)
        line(hi,-3,1,0,2,3,1)
    elif job not in ("guard","captain","soldier"):
        for u in ([3] if side else [-2,2]):
            box(mix(skin,wine,.18),u,1,2,2)
            line(ink,u,1 if u<0 else 2,u+1,2 if u<0 else 1)
            box(mix(skin,red,.5),u,3,2)
    put(i,56+mode)

    begin()
    metal = job in ("knight","plate","guard","heavy","soldier","captain","machine","scale")
    width = 7 if job in ("plate","heavy","raider","captain","smith") else 6
    dark = mix(c,ink,.55)
    poly(dark,-width,-4,width,-4,4,1,5,4,-5,4,-4,1)
    box(c,-3,-3,7,6)
    line(light if metal else mix(c,white,.45),-3,-2,0,0,3,-2,w=2)
    box(ink,-4,1,9,2)
    box(t,x-1,1,2,2)
    box(white,x-1,1)
    for s in [-1,1]:
        u = s*width
        if metal:
            poly(steel,u-3,-2,u,-5,u+3,-2,u+3,1,u,2,u-3,1)
            line(light,u-3,-2,u,-5,u+3,-2,w=2)
            line(ink,u-3,-1,u,0,u+3,-1)
            line(t,u-3,0,u,1,u+3,0)
            box(white,u-1,-4,2)
            box(white,u,-2)
        else:
            oval(dark,u,-1,2,3)
            line(c,u-2,-1,u,-4,u+2,-1,w=2)
            line(t,u-2,-1,u,0,u+2,-1)
            box(white,u-1,-3,2)
        line(t,3*s,3,5*s,4)
    if side and metal:
        poly(ink,-6,-2,-1,-2,-1,2,-4,5,-7,2)
        poly(c,-6,-1,-2,-1,-2,2,-4,4,-6,2)
        line(t,-6,0,-4,2,-2,0)
        box(white,-4,0)
    put(i,3+side+2*back)
    for wind in range(3):
        begin()
        k = (0,2,4)[wind] + 2*side
        cloth = red if i>=34 or i==0 else c
        hem = 7-wind
        edge = -11-k
        fold = mix(cloth,ink,.46)
        poly(fold,-5,-4,5,-4,6-k,hem-1,2-k,hem-2,-2-k,hem,-9-k,hem-1,
             -7-k,hem-3,edge,hem-3-wind,edge+2,1-wind)
        poly(cloth,-4,-4,3,-4,1-k,hem-2,-7-k,hem-2,-4-k,2,edge+1,hem-4-wind)
        line(mix(cloth,white,.35),-4,-3,-7-k,1-wind,edge+1,2-wind)
        line(fold,-2,-2,-4-k,hem-3,-1-k,hem-4)
        line(t,-8-k,hem-1,-3-k,hem,1-k,hem-2)
        box(white,edge+1,hem-4-wind)
        if back:
            line(t,-2,-1,0,2,2,-1)
            box(white,0,-1)
        put(i,6+mode+wind*3 if wind<2 else 59+mode)


for i in range(len(cast)):
    for mode in range(3):
        head(i,mode==1,mode==2)


# Contact, passing, opposite contact, passing. One planted foot per beat.
# Rest, eight running beats, crouch, brace, inhale and exhale.
steps = [0,3,2,0,-2,-3,-2,0,2,1,2,0,0]
for mode in range(3):
    side, back = mode==1, mode==2
    for frame,step in enumerate(steps):
        walking = 1<=frame<=8
        for gait,stride in enumerate((5,3,4)):
            begin()
            for s in ((1,-1) if back else (-1,1)):
                swing = (frame-1 + (4 if s<0 else 0)) % 8
                lift = (0,0,0,0,0,2,3,1)[swing] if 1<=frame<=8 else int(frame==9 and s<0)
                if gait==1:
                    lift = min(lift,1)
                dx = s*(5 if frame==10 else 3)
                if side and walking:
                    dx = round(s*stride*step/3)
                depth = 0
                if not side and walking:
                    depth = round(s*step*(1 if not back else -1)/2)
                    dx += s*int(swing in (0,4))
                knee = dx//2+lift if side else dx+s*int(lift>0)
                y = -lift+min(0,depth)
                line(ink,s,-9,knee,y-4,dx,y,w=5)
                line(steel if s>0 else "#483d60",s,-9,knee,y-4,dx,y-1,w=3)
                box(light if depth>=0 else steel,knee-1,y-4,3,2 if gait==1 else 1)
                toe = dx-1 if side else dx-2
                box(ink,toe,y,5)
                box("#ad7757" if s>0 else "#73536b",toe,y-2,5,2)
                box(gold if gait==1 else light,toe+(1 if back else 3),y-2,2)
            put(frame+13*gait,12+mode)

        for beast,col in enumerate(["#b67045","#dd5455","#9baec8","#ce9653","#727a96",
                                    "#e1f5ff","#b33e55","#e99539","#756589","#eee3ce"]):
            begin()
            dark,hi = mix(col,ink,.5),mix(col,white,.57)
            bird,wing = beast==1,beast in (5,6,7)
            width = 10 if side else 9
            b = -7-int(frame in [3,7,11])+int(frame==9)
            if wing:
                for s in ([-1] if side else [-1,1]):
                    if frame not in range(1,9):
                        tip = 13 + int(frame==11)
                        poly(dark,3*s,b-3,tip*s,b-5,11*s,b,13*s,b+1,5*s,b+2)
                        for j in range(3):
                            line(hi,5*s,b-2+j*2,(tip-j)*s,b-5+j*2)
                        continue
                    y = (-14,-11,-6,-3,-2,-5,-9,-13)[frame-1]
                    poly(dark,3*s,b,17*s,y-4,15*s,y+2,18*s,y,14*s,y+6,9*s,b+2)
                    for j in range(3):
                        line(hi,5*s,b-3+j*2,(16-j)*s,y-3+j*3,w=2)
                if side:
                    # Near wing overlaps the saddle and the hem, behind the rider's boot.
                    put(26+frame,15+3*beast+mode)
                    begin()
            elif side:
                tail = step//2 + int(frame==12)*2
                poly(dark,-6,b-2,-11,b-3,-15,b+1-tail,-16,b+5-tail,-12,b+2,-13,b+5-tail,-8,b+1)
                line(hi,-8,b-2,-12,b-1,-14,b+1)
            for k in ([-1,1] if bird else [-2,2,-1,1]):
                x = (3*k if side and not bird else (4 if k>0 else -4))
                swing = (frame-1 + (4 if k in (-1,2) else 0)) % 8
                stride = (3,2,0,-2,-3,-1,1,3)[swing] if walking else 0
                dx = x+stride if side else x+(-1 if k<0 else 1)*int(abs(k)==2)
                y = -(0,0,0,0,1,3,3,1)[swing] if walking else 0
                if frame==9 or frame==12 and k==1:
                    y = -1
                if not side:
                    y += min(0,round(stride*(-1 if back else 1)/2))
                if wing and 1<=frame<=8:
                    dx = x-2 if side else x
                    y = -3
                joint = dx+int(y<0 and side)*(2 if k>0 else -1)
                line(dark,x,b,joint,y-3,dx,y,w=3)
                line(gold if bird else col,x,b,joint,y-3,dx,y-1)
                box(ink,dx-1,y,3)
                box(hi,dx-1,y-1,2)
            oval(dark,0,b,width,4)
            oval(col,0,b-1,width,3)
            line(hi,-width+2,b-2,0,b-4,5,b-3)
            box(ink,-4,b-4,9,7)
            box("#40578d",-3,b-4,7,6)
            line(gold,-3,b,0,b+2,3,b)
            if back:
                tail = step + int(frame==12)*2
                for s in (-1,1):
                    line(hi,6*s,b+1,8*s,b,8*s,b-2)
                poly(dark,-2,b,2,b,tail+2,-3,tail+3,-1,tail,-2,tail-1,0,tail-2,-3)
                line(hi,-1,b,tail-1,-3,tail,-2)
                box(gold,-1,b+1,3)
            else:
                sway = (0,1,1,0,-1,-1,0,1)[frame-1] if walking else int(frame==12)-int(frame==11)
                x = (13 if side else 0)+sway
                dip = (1,1,0,-1,1,1,0,-1)[frame-1] if walking else int(frame in (9,12))
                y = max(-12,b-(3 if beast in [2,4] else 4)+dip)
                if side:
                    poly(dark,x,y-3,x-5,y-2,x-8,b-1,x-3,b-2,x,b)
                    line(hi,x-2,y-2,x-4,y-1,x-6,b-2)
                line(dark,x//2,b,x,y,w=6)
                line(col,x//2+2,b,x+1,y,w=4)
                if not side:
                    put(frame,15+3*beast+mode)
                    begin()
                    y = b-2+dip
                oval(col,x,y,4,3)
                if side and beast in (0,5,8,9):
                    poly(col,x,y-2,x+3,y-2,x+6,y+2,x+5,y+4,x+2,y+4,x-1,y+1)
                    line(hi,x+3,y-1,x+5,y+2)
                    line(dark,x-3,y-1,x-5,y,x-4,y+1,x-7,y+3)
                if beast==3:
                    for s in (-1,1):
                        line(gold,x+2*s,y-2,x+5*s,y-6,w=2)
                        line(white,x+4*s,y-5,x+7*s,y-6)
                elif beast==4:
                    poly(white,x+2,y,x+7,y-5,x+6,y)
                else:
                    for s in (-1,1):
                        poly(dark,x+s,y-2,x+3*s,y-6,x+4*s,y-1)
                box(hi,x-2,y-2,5)
                for s in ([1] if side else [-1,1]):
                    box(ink,x+2*s,y-1,2,2)
                    box(white,x+2*s,y-1)
                nose = x+4 if side else x
                if side:
                    line("#67353c",x-4,y,x-1,y+2,x+3,y+1)
                    line(gold,x-2,y+2,5,b,1,b-2)
                if side and beast==7:
                    poly(gold,x+3,y,x+7,y+1,x+6,y+4,x+5,y+2,x+3,y+2)
                elif side and beast==6:
                    line(light,x-2,y-2,x-6,y-6,x-5,y-3,w=2)
                muzzle = y+2+int(side and beast in (0,5,8,9))
                oval(gold if bird or beast==7 else dark,nose,muzzle,2,1)
                box(ink,nose+1,muzzle)
                line(gold,x-3,y,x,y+2,x+1,y+2)
                box(white,x,y+1)
                if not side:
                    box(hi,x-1,y-2,2,3)
                    box(white,x,y-1)
                    box(ink,x-1,y+2,1)
                    put(frame+13,15+3*beast)
                    continue
            put(frame,15+3*beast+mode)

# Weapon frames originate at the wrist. Sheathed, draw, high guard,
# guard, extension, cut, low guard, recovery.
for kind in range(8):
    for f,(x,y) in enumerate([(-11,4),(0,-6),(2,-12),(6,-10),(12,-2),(9,6),(4,9),(-5,-10),(8,-7),(4,-11),(8,4)]):
        begin()
        if kind==0:
            line(steel,0,0,x,y,w=4)
            line(light,0,0,x,y,w=2)
            line(white,x//3,y//3,x,y)
            line(white,x,y,x+round(x/7),y+round(y/7))
            if not f:
                line("#824956",0,0,x,y,w=3)
                line("#cf915c",-2,1,x,y)
                box(gold,x,y,2)
            line(gold,(x-y)//4,(y+x)//4,(x+y)//4,(y-x)//4,w=2)
            box(white,x,y)
        elif kind in (1,2,6):
            if not f:
                x,y=2,-11
            line("#925433",-x//2,-y//2,x,y,w=2)
            line(gold,-x//2,-y//2,x,y)
            if kind==1:
                poly(steel,x-y//5,y+x//5,x+x//2,y+y//2,x+y//5,y-x//5)
                line(light,x,y,x+x//3,y+y//3,w=3)
                line(white,x,y,x+x//3,y+y//3)
                poly(wine,x,y,x-5,y+1,x-4,y+3,x-1,y+2)
                line(red,x,y,x-4,y+1,w=2)
                box(gold,x,y,2,2)
            elif kind==2:
                poly(steel,x-4,y-2,x+3,y-3,x+5,y+3,x+1,y+2,x-4,y+3,x-3,y)
                line(light,x-4,y-2,x+3,y-3,x+5,y+3,w=2)
                line(white,x+3,y-3,x+4,y,x+5,y+3)
                line(gold,x,y-2,x,y+2,w=2)
                box(white,x,y-1)
            else:
                oval(gold,x,y,3,3)
                oval(cyan,x,y,2,2)
                box(white,x,y,2)
        elif kind==3:
            pull = [0,1,4,2,0,0,0,3,0,0,0][f]
            line(light,-2,-8,-2-pull,0,-2,8)
            line(gold,-2,-8,2,-5,3,0,2,5,-2,8,w=2)
            for s in (-1,1):
                line(white,2,s*5,0,s*7,-2,s*8,-2,s*9)
                box(wine,2,s*3,2)
            if pull or f==4:
                line(white,-2-pull,0,7,0)
                box(light,6,-1,2,3)
        elif kind==4:
            oval(steel,1,0,3,3)
            box(gold,0,-2,4,2)
            box(white,2,-2,2)
        else:
            poly(wine,-4,0,-1,-1,0,0,4,-1,4,3,0,4,-4,3)
            line(white,-4,0,0,1,4,0)
            if f or kind==7:
                oval(cyan if kind==5 else red,1,-4,2,2)
                box(white,0,-5,2,2)
        box("#904442",-1,-1,3,3)
        box("#ffca85",-1,-1,3,2)
        put(f,45+kind)

for k,width in enumerate([8,10,13,9]):
    begin()
    oval((16,10,31,72),1,0,width+2,3)
    oval((12,6,22,136 if k!=3 else 76),0,0,width,2)
    if k!=3:
        oval((10,4,20,188),0,0,width-3,1)
    put(k,53,False)

# Free shoulder: sash, quiver, pauldron, tower shield, cavalry braid,
# flight feathers, stole and buckler. Advanced paths add a crested edge.
for tier,trim in enumerate([light,gold,cyan,"#ff8772"]):
    for kit in range(8):
        begin()
        if kit==0:
            line("#80453d",-5,-3,2,3,w=3)
            line(trim,-5,-4,2,2)
            poly(trim,-4,1,-8,6,-4,5,-2,1)
        elif kit==1:
            line("#995342",-9,-3,-5,5,w=5)
            for x,y in [(-13,-8),(-11,-10),(-9,-8)]:
                line(gold,x,y,-8,-2)
                line(trim,x,y,x+1,y+2,w=2)
            line(trim,-11,-3,-7,-4,w=2)
            line(trim,-9,1,-6,4,w=2)
        elif kit==2:
            poly(steel,-8,0,-7,-5,-4,-6,-2,-3,-3,2,-6,4)
            line(trim,-8,-2,-5,-4,-2,-2,w=2)
            line(white,-6,0,-5,2,-4,0)
        elif kit==3:
            poly(steel,-10,-4,-5,-6,-1,-4,-2,3,-6,7,-10,3)
            poly("#38446a",-9,-3,-5,-5,-2,-3,-3,2,-6,5,-9,2)
            line(trim,-9,-2,-6,1,-2,-2,w=2)
            line(white,-6,-3,-6,4)
        elif kit in (4,5):
            for j in range(3):
                line(trim if j!=1 else white,-3,-2+j*2,-8+j,-(7 if kit==5 else 4)+j*3,w=2)
            box(gold,-5,0,3,2)
        elif kit==6:
            poly("#503578",-6,-3,-2,-3,0,3,-4,7,-8,6)
            line(trim,-6,-3,-5,4,-3,6,w=2)
            box(white,-6,0,2,2)
        else:
            oval("#94512d",-6,1,4,4)
            oval(trim,-6,1,2,2)
        if tier:
            line(trim,-8,-4,-6,-7,-4,-4,w=2)
            box(white,-6,-6,2)
        put(kit+tier*8,54)

for index,color in enumerate(["#9a6039",steel,cyan,"#3f5078","#399782",gold]):
    begin()
    if index in (0,2):
        oval(color,-6,1,4,4)
        oval(white,-6,1,1,1)
    else:
        bottom = 7 if index==3 else 5
        poly(color,-10,-3,-6,-5,-3,-3,-3,bottom-3,-6,bottom,-10,bottom-3)
        line(white,-9,-2,-6,-4,-4,-2)
        line(gold,-6,-2,-6,bottom-1)
    put(index,55)

for i,color in enumerate(["#7799b5","#504457","#436e94","#66845b","#bc7350","#c99d55"]):
    begin()
    poly(color,-7,-3,-3,-3,0,0,4,-3,4,1,1,4,-3,3,-4,0,-7,0)
    line(light,-7,-3,-4,-4,-1,-1,3,-3)
    line(white if i%2 else gold,-3,0,0,2,3,0)
    box(white,-6,-3,2)
    put(6+i,55)

for mode in range(3):
    begin()
    for sign in ([1] if mode==1 else [-1,1]):
        x = 1 if mode==1 else sign*5
        line("#654451",x,3,x+sign,5,x,9,w=3)
        line(light,x,4,x+sign,5)
        box(ink,x-1,8,4,2)
        box(gold,x-1,10,4)
    put(12+mode,55)

sheet.save(here.parents[3]/"game/assets/vanguard/parts.png")
