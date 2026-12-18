"""Decals for the dread props: a blood pool (blood.png) and a handprint (hand.png). Seeded, made by code.
Run: python3 prototype/tools/make_dread_textures.py prototype/textures
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1] if len(sys.argv) > 1 else "prototype/textures"
rng = np.random.default_rng(3620)

# blood pool: overlapping blobs, dark at the middle, a few splashes, a hard edge after a blur
S = 128
m = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(m)
for _ in range(14):
    r = int(rng.integers(10, 30)); x, y = rng.normal(S / 2, 14, 2)
    d.ellipse([x - r, y - r * 0.8, x + r, y + r * 0.8], fill=255)
for _ in range(18):
    r = int(rng.integers(2, 6)); a = rng.uniform(0, 2 * np.pi); dist = rng.uniform(34, 58)
    x, y = S / 2 + np.cos(a) * dist, S / 2 + np.sin(a) * dist
    d.ellipse([x - r, y - r, x + r, y + r], fill=255)
m = m.filter(ImageFilter.GaussianBlur(2.5)).point(lambda v: 255 if v > 110 else 0)
yy, xx = np.mgrid[0:S, 0:S]
center = np.clip(1.0 - np.hypot(xx - S / 2, yy - S / 2) / 60.0, 0, 1)
rgba = np.zeros((S, S, 4), np.uint8)
rgba[..., 0] = (70 + 60 * (1 - center)).astype(np.uint8)
rgba[..., 1] = 4
rgba[..., 2] = 4
rgba[..., 3] = np.array(m)
Image.fromarray(rgba).save(f"{out}/blood.png")

# handprint: a palm and 5 fingers, smeared down a little
H = 64
h = Image.new("L", (H, H), 0)
d = ImageDraw.Draw(h)
d.ellipse([18, 30, 46, 58], fill=255)                                # palm
for (x, y, w, ln) in [(19, 12, 6, 20), (26, 6, 6, 26), (33, 5, 6, 27), (40, 9, 6, 23), (9, 30, 6, 16)]:
    d.rounded_rectangle([x, y, x + w, y + ln], radius=3, fill=255)
h = h.filter(ImageFilter.GaussianBlur(1.2)).point(lambda v: 255 if v > 100 else 0)
a = np.array(h)
for k in range(1, 6):                                                   # the smear
    a = np.maximum(a, np.roll(a, k, axis=0) * (rng.random(a.shape) < 0.5))
rgba = np.zeros((H, H, 4), np.uint8)
rgba[..., 0] = 110; rgba[..., 1] = 6; rgba[..., 2] = 6; rgba[..., 3] = a
Image.fromarray(rgba).save(f"{out}/hand.png")
print("blood.png hand.png")
