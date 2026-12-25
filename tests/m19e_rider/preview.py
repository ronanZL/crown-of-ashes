"""Optional side-view contact sheet, drawn over a schematic horse. Requires Pillow."""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np

parts, samples = json.load(sys.stdin)
sheet = Image.new('RGB', (1200, 960), '#ced6db')
for i, pose in enumerate(samples):
    tile = Image.new('RGB', (400, 320), '#ced6db')
    draw = ImageDraw.Draw(tile)
    faces = []
    for k, (vs, fs, colors) in parts.items():
        mat = np.array(pose[k])
        points = np.array(vs) @ mat[:3,:3].T + mat[:3,3]
        for face, col in zip(fs, colors):
            poly = points[face]
            faces.append((poly[:,1].mean(), [(125+x, 345-z) for x,y,z in poly], '#'+col))
    horse = '#7c6762'
    faces.append((0, [(47,215),(175,204),(208,156),(239,150),(261,182),
                      (250,191),(225,184),(190,240),(155,265),(62,257)], horse))
    for _, poly, color in sorted(faces, reverse=True):
        draw.polygon(poly, fill=color)
    sheet.paste(tile, (400*(i%3), 320*(i//3)))
out = Path('builds/rig19')
out.mkdir(parents=True, exist_ok=True)
sheet.save(out/f'rider{sys.argv[1]}.png')
