"""Bake the original 8-frame cloth, water, leaf and light atlas with Pillow."""
from math import sin, tau
from pathlib import Path
from PIL import Image, ImageDraw

out = Path(__file__).resolve().parents[3] / "game/assets/scenery/weather.png"
img = Image.new("RGBA", (256, 128))
d = ImageDraw.Draw(img)
for frame in range(8):
    x = 32 * frame
    t = tau * frame / 8
    # Gilt swallowtail on a bronze staff, with a stitched lozenge.
    d.ellipse((x+2, 25, x+17, 28), "#15112c75")
    d.rectangle((x+5, 4, x+7, 26), "#241f36")
    d.line((x+6, 4, x+6, 25), "#e3a759")
    d.polygon([(x+6, 0), (x+9, 4), (x+6, 7), (x+3, 4)], "#47283b")
    d.line((x+6, 1, x+6, 5), "#ffdf82")
    for i in range(20):
        fold = sin(i*.42-t)
        y = 6 + round(fold*(i/9))
        h = 13 - max(0, i-13)*2
        u = x+8+i
        d.line((u, y, u, y+h), "#371b38")
        if h >= 3:
            d.line((u, y+1, u, y+h-1), "#ecac60")
            d.line((u, y+2, u, y+h-2),
                   "#e44a41" if fold > .35 else "#7e2545" if fold < -.35 else "#b62d40")
        if abs(i-6) <= 3:
            for sign in (-1, 1):
                d.point((u, y+6+sign*(3-abs(i-6))), "#ffe29d")
    # Broken crests and a submerged shadow, entirely inside one river tile.
    for j, (u, v) in enumerate([(9, 8), (21, 21), (16, 14)]):
        a = t + j*2.1
        u += x + round(3*sin(a))
        v += round(2*sin(a+1.3))
        w = 3 + round(2*sin(a+.7))
        d.line((u-w, v+2+32, u+w, v+2+32), "#18517790")
        d.line((u-w, v+32, u+w, v+32), (203, 255, 254, round(120+85*sin(a))))
        d.point((u+w+2, v+31), "#e4ffff95")
    x = 8 * frame
    w = round(1+sin(t))
    d.polygon([(x+1, 70), (x+3-w, 67-w), (x+6, 65), (x+4+w, 68+w)], "#ffce69")
    d.line((x, 71, x+4, 67), "#995135")
    d.line((x+4, 66, x+6, 65), "#fff7b5")

# Icy rim keeps near flakes visible over snow.
d.line((65, 68, 69, 66), "#516da4b0")
d.line((65, 67, 69, 65), "#fbffff")
d.rectangle((68, 64, 69, 65), "#ffffff")

# Strips of filtered daylight. Fade at all four edges.
for y in range(64):
    for x in range(64):
        u = x + y*.46
        beam = max(max(0, 1-abs(u-c)/w)*a for c, w, a in [(34, 7, 145), (45, 2, 100), (53, 5, 85)])
        img.putpixel((128+x, y+64), (255, 255, 255, round(beam*sin(y*tau/128)*sin(x*tau/128))))
img.save(out)
