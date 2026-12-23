"""Possessed variant of Cris's texture (face only) plus an emission mask for the glowing pupils.
Usage: python3 -I possessed_face.py SM_Cris.jpg SM_Cris_possessed.png SM_Cris_possessed_glow.png
Face positions are pixels in the 1672 x 941 sheet texture that the face UVs read (eyes at about (1229, 246) and (1284, 246))."""
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

src, out, glow_out = sys.argv[1], sys.argv[2], sys.argv[3]
EYES = [(1229, 246), (1284, 246)]
MOUTH_Y, MOUTH_X = 296, (1236, 1294)
NECK = [(1238, 322), (1262, 326), (1290, 322)]
random.seed(7)

im = Image.open(src).convert('RGB')
W, H = im.size
a = np.asarray(im).astype(np.float32)
yy, xx = np.mgrid[0:H, 0:W]

# sunken sockets: darken and cool a soft ellipse around each eye
for ex, ey in EYES:
    d = ((xx - ex) / 26.0) ** 2 + ((yy - ey) / 15.0) ** 2
    k = np.clip(1 - d, 0, 1) ** 1.5
    a = a * (1 - 0.55 * k[..., None]) + k[..., None] * np.array([18, 8, 26]) * 0.55
im = Image.fromarray(a.clip(0, 255).astype(np.uint8))

# veins: thin branching dark lines from the eye corners and up the neck
veins = Image.new('L', (W, H), 0); dv = ImageDraw.Draw(veins)
def branch(x, y, ang, length, depth):
    for _ in range(int(length)):
        nx, ny = x + math.cos(ang), y + math.sin(ang)
        dv.line([(x, y), (nx, ny)], fill=200 - depth * 40, width=1)
        x, y, ang = nx, ny, ang + random.uniform(-0.35, 0.35)
        if depth < 2 and random.random() < 0.05:
            branch(x, y, ang + random.choice([-0.9, 0.9]), length * 0.45, depth + 1)
for ex, ey in EYES:
    for ang in (math.radians(100), math.radians(140), math.radians(40), math.radians(-120)):
        sx = ex + (14 if math.cos(ang) > 0 else -14); branch(sx, ey + 4, ang, 22, 0)
for nx, ny in NECK:
    branch(nx, ny, math.radians(-90 + random.uniform(-20, 20)), 26, 0)
veins = veins.filter(ImageFilter.GaussianBlur(0.6))
vein_col = Image.new('RGB', (W, H), (52, 10, 28))
im = Image.composite(vein_col, im, veins.point(lambda v: int(v * 0.8)))

d = ImageDraw.Draw(im)
# a grin that is a little too wide: dark lines past the mouth corners, curling up
x0, x1 = MOUTH_X
d.line([(x0, MOUTH_Y), (x0 - 9, MOUTH_Y - 4), (x0 - 14, MOUTH_Y - 10)], fill=(40, 12, 16), width=2)
d.line([(x1, MOUTH_Y), (x1 + 9, MOUTH_Y - 4), (x1 + 14, MOUTH_Y - 10)], fill=(40, 12, 16), width=2)
# black eyes with a small pupil
glow = Image.new('L', (W, H), 0); dg = ImageDraw.Draw(glow)
for ex, ey in EYES:
    d.ellipse((ex - 15, ey - 6, ex + 15, ey + 6), fill=(8, 4, 6))
    d.ellipse((ex - 3, ey - 2.5, ex + 3, ey + 2.5), fill=(255, 70, 40))
    dg.ellipse((ex - 4, ey - 3, ex + 4, ey + 3), fill=255)        # glowing pupil
    dg.ellipse((ex - 15, ey - 6, ex + 15, ey + 6), outline=70)    # a faint rim
im.save(out)
glow.filter(ImageFilter.GaussianBlur(1.2)).save(glow_out)
print('saved', out, glow_out)
