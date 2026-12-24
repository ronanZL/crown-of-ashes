"""Original 48 px relief stamps. Tile origin (8, 8), light from upper left."""
from pathlib import Path
from PIL import Image, ImageDraw

sheet = Image.new("RGBA", (384, 192))
ink = "#13132b"
shade = "#10132f72"


def stamp(index):
    global tile, d, slot
    slot = index % 8 * 48, index // 8 * 48
    tile = Image.new("RGBA", (48, 48))
    d = ImageDraw.Draw(tile)


def save():
    sheet.paste(tile, slot)


def band(x, y, w, colors):
    for j, c in enumerate(colors.split()):
        d.line((x, y+j, x+w-1, y+j), "#"+c)


# Wall face and cast shadow, separate so adjoining blocks share a plinth.
stamp(0)
d.polygon((8,38,39,38,47,47,15,47), "#11132f49")
d.polygon((8,38,39,38,44,44,12,44), shade)
band(8,36,32,"17162c80 f2c89490 261e3eb0 18132dde 18132dc0 14132b58")
for x in (11, 27):
    d.line((x,37,x+2,40), "#16132b99")
save()
stamp(1)
d.polygon((39,8,47,17,47,47,39,39), "#0f112d55")
d.polygon((39,8,43,14,43,43,39,39), shade)
d.rectangle((35,10,39,37), "#14112877")
d.line((39,9,39,39), ink)
save()
stamp(2)
d.rectangle((8,10,10,36), "#ffd79b44")
d.line((8,9,8,36), "#ffedc499")
save()
stamp(3)
d.ellipse((12,31,47,46), "#1319314b")
d.ellipse((12,31,39,42), "#10142c7a")
d.ellipse((15,34,36,39), "#10142c9a")
d.polygon((27,28,32,16,47,33,43,41,29,38), "#101c343a")
save()
# River banks, undercut bridge deck and broken foam on the lee side.
stamp(4)
for x, a in enumerate([156,137,120,100,88,73,65,45,30,15]):
    d.line((11+x,8,11+x,39),(10,23,48,a))
for x,y in [(12,9),(11,19),(13,32)]:
    d.line((x,y,x,y+5), "#b9ffed90")
save()
stamp(5)
band(8,10,32,"11132b90 11132b83 11132b64 11132b55 11132b44 11132b33 11132b22")
save()
stamp(6)
band(8,36,32,"ffc569bb 2c1732 170f2e 422334 201329 0b122cba 0b122c9a 0b122c7a 0b122c60 0b122c50 0b122c38 0b122c20")
for x in (10,34):
    band(x,35,4,"211735 f7bf73 a35638 351936 281836 281836 15213f 162341")
    band(x-2,43,6,"97f2eab0")
save()
stamp(7)
tile = sheet.crop((288,0,336,48)).transpose(Image.Transpose.TRANSPOSE)
save()
# Parapet and roofs extend across the northern boundary.
stamp(8)
band(8,3,32,"221f38 f4d6aa 9b94a0 837d91 756a81 48445f 2b273e c49b78 221932 1311298b 13112954")
for x in (9,20,31):
    band(x,0,8,"272337 eed3a7 a99ba1 827a90 685d74 473b58 211c37")
    d.line((x,1,x,5),"#ffe8bd")
    d.line((x+7,1,x+7,6),ink)
save()
for i, palette in enumerate(["f8b666 af4832 782c32 4f2131","a6e4e4 398495 235379 1d2448"]):
    stamp(9+i)
    light, mid, dark, base = palette.split()
    for j in range(4):
        x = 12-j
        band(x,2+j*3,48-2*x,f"{light} {mid} {dark} {base}")
        for u in range(x+3,48-x,6):
            d.line((u,3+j*3,u,4+j*3),"#"+dark)
    band(8,14,32,"2c1932 170f28 170f2880")
    d.polygon((28,3,35,3,39,14,33,14),"#190e3055")
    save()
# Shallow stone stairs with brass runners.
stamp(11)
for j in range(3):
    y = 23+j*5
    band(8,y,32,"fce1a5aa f5d8a638 28213c26 23193589 120f29bf")
    for x in (11,36):
        band(x,y,2,"ffebb6 c08452 9d6642 80503f 342038")
save()
stamp(12)
# Palace bevels around the existing octagonal marble inlay.
d.line((8,34,8,13,13,8,34,8),"#bacfe54e")
d.line((14,39,34,39,39,34,39,13),"#10183180")
d.line((10,32,10,14,14,10,33,10),"#12173330")
d.line((15,37,33,37,37,33,37,15),"#cee6ff25")
save()
for i in range(2):
    stamp(13+i)
    for j in range(4):
        x,y = 19+6*(j%2),10+j*7
        band(x,y,3,"251e3d61 251e3d6d 251e3d58 fff3cb55")
        band(x,y+4,2,"251e3d75 fff3cb77")
    if i:
        tile = tile.transpose(Image.Transpose.TRANSPOSE)
    save()
stamp(15)
d.polygon((9,10,35,10,47,46,26,46),"#9bd3ff24")
d.polygon((12,11,17,11,33,46,30,46),"#d3eaff33")
save()
# Two interrupted concentric ellipses. Keep highlights sparse.
for i in range(8):
    stamp(16+i)
    for frame in (i,(i+4)%8):
        w,h = 3+frame*2,2+frame
        box = (24-w,24-h,24+w,24+h)
        a = (8-frame)*24
        d.arc(box,16,133,(12,47,76,a))
        d.arc(box,182,284,(210,255,251,a))
        d.arc(box,320,353,(153,241,255,a))
    save()
sheet.save(Path(__file__).resolve().parents[3]/"game/assets/scenery/depth.png")
