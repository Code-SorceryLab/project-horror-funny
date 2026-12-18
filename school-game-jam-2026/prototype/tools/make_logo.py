"""The game logo: OTU in rough pixel blocks with drips, CLOSED HOUSE under it. Original art, made by code.

Run: python3 prototype/tools/make_logo.py assets/ui
Writes otu_logo.png (1600 x 680, transparent). Seeded, so it is the same each run.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

out_dir = sys.argv[1] if len(sys.argv) > 1 else "assets/ui"
rng = np.random.default_rng(1350)
W, H = 1600, 680
CELL = 44
GLYPHS = {
    "O": [".#####.", "##...##", "##...##", "##...##", "##...##", "##...##", "##...##", "##...##", ".#####."],
    "T": ["#######", "#######", "..###..", "..###..", "..###..", "..###..", "..###..", "..###..", "..###.."],
    "U": ["##...##", "##...##", "##...##", "##...##", "##...##", "##...##", "##...##", "###.###", ".#####."],
}
BONE = (226, 218, 198, 255)
BLOOD = (128, 8, 8, 255)
DARK = (40, 4, 4, 255)

letters = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(letters)
total = 3 * 7 * CELL + 2 * CELL
x0 = (W - total) // 2
y0 = 40
bottoms = []                         # (x, y) of the lowest cells, where drips start
for i, ch in enumerate("OTU"):
    gx = x0 + i * 8 * CELL
    rows = GLYPHS[ch]
    for r, row in enumerate(rows):
        for c, v in enumerate(row):
            if v != "#":
                continue
            x, y = gx + c * CELL, y0 + r * CELL
            j = rng.integers(-3, 4, 4)
            d.rectangle([x + j[0], y + j[1], x + CELL + j[2], y + CELL + j[3]], fill=BONE)
            below = r + 1 >= len(rows) or rows[r + 1][c] != "#"
            if below:
                bottoms.append((x, y + CELL))

# grime: dark speckles and a few chipped holes in the letters
a = np.array(letters)
mask = a[..., 3] > 0
noise = rng.random(mask.shape)
grime = mask & (noise < 0.018)
a[grime] = (150, 140, 125, 255)
chips = mask & (noise > 0.99965)
for yy, xx in zip(*np.nonzero(chips)):
    r = int(rng.integers(2, 6))
    a[max(yy - r, 0):yy + r, max(xx - r, 0):xx + r, 3] = 0
letters = Image.fromarray(a)

# drips: from under the letters, red, with a round bead at the end
drips = Image.new("RGBA", (W, H), (0, 0, 0, 0))
dd = ImageDraw.Draw(drips)
for (x, y) in bottoms:
    for _ in range(int(rng.integers(0, 3))):
        cx = x + int(rng.integers(6, CELL - 6))
        w = int(rng.integers(6, 15))
        ln = int(rng.choice([rng.integers(20, 60), rng.integers(60, 170)], p=[0.6, 0.4]))
        top = y - 6
        ln = min(ln, y0 + 9 * CELL + 40 - top)     # stop above CLOSED HOUSE
        dd.rectangle([cx - w // 2, top, cx + w // 2, top + ln], fill=BLOOD)
        dd.ellipse([cx - w // 2 - 3, top + ln - w // 2, cx + w // 2 + 3, top + ln + w], fill=BLOOD)

# shadow: the letters offset, dark red, a little soft
shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
sa = np.array(letters)
sa[sa[..., 3] > 0] = DARK
shadow = Image.fromarray(sa).filter(ImageFilter.GaussianBlur(2))
canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
canvas.alpha_composite(shadow, (10, 10))
canvas.alpha_composite(letters)
canvas.alpha_composite(drips)

# CLOSED HOUSE, wide, in the game's typewriter font
font = ImageFont.truetype("assets/fonts/veteran typewriter.ttf", 104)
text = "C L O S E D   H O U S E"
td = ImageDraw.Draw(canvas)
tw = td.textlength(text, font=font)
ty = y0 + 9 * CELL + 70
td.text(((W - tw) / 2 + 5, ty + 5), text, font=font, fill=(0, 0, 0, 230))
td.text(((W - tw) / 2, ty), text, font=font, fill=(205, 28, 20, 255))
# a strike of tape damage through it
for k in range(3):
    yy = int(ty + 20 + rng.integers(0, 80))
    td.rectangle([0, yy, W, yy + int(rng.integers(1, 3))], fill=(0, 0, 0, 0))

# VHS: split the red and blue a few pixels apart
c = np.array(canvas).astype(np.int16)
r = np.roll(c[..., 0], 4, axis=1)
b = np.roll(c[..., 2], -4, axis=1)
c[..., 0] = np.maximum(c[..., 0], r) * (c[..., 3] > 0) + r * (c[..., 3] == 0)
c[..., 2] = b
c[..., 3] = np.maximum(c[..., 3], np.roll(c[..., 3], 4, axis=1))
img = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8))
img.save(f"{out_dir}/otu_logo.png")
print("otu_logo.png", img.size, "drips from", len(bottoms), "cells")
