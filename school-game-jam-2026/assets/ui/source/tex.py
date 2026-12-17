# Make the flat textures that the Blender item models use (labels, screens, pages, map).
# Run: python3 tex.py <out_dir>
import os, random, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
SUP = '/System/Library/Fonts/Supplemental/'
DIN = SUP + 'DIN Condensed Bold.ttf'
ARB = SUP + 'Arial Bold.ttf'
ARI = SUP + 'Arial Bold Italic.ttf'
F = lambda p, s: ImageFont.truetype(p, s)
rnd = random.Random(7)


def text_lines(d, x0, y0, x1, n, gap, h, col, short_every=4):
    for i in range(n):
        w = (x1 - x0) * (0.55 if i % short_every == short_every - 1 else rnd.uniform(0.82, 1.0))
        d.rectangle([x0, y0 + i * gap, x0 + w, y0 + i * gap + h], fill=col)


def card():
    im = Image.new('RGB', (1024, 640), '#e8ebee')
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 1024, 150], fill='#1f4e5a')
    d.text((44, 18), 'H200', font=F(DIN, 120), fill='#f2f4f5')
    d.text((330, 52), 'ACCESS  ·  LEVEL 3', font=F(ARB, 40), fill='#9fd0d8')
    d.rectangle([700, 200, 960, 500], fill='#b9c0c6')               # photo box
    d.ellipse([775, 235, 885, 345], fill='#6d767e')
    d.pieslice([725, 340, 935, 560], 180, 360, fill='#6d767e')
    d.rectangle([700, 500, 960, 520], fill='#e8ebee')
    text_lines(d, 330, 220, 640, 5, 52, 18, '#8a939b')
    for i in range(46):                                            # barcode
        x = 60 + i * 13
        d.rectangle([x, 560, x + rnd.choice([3, 5, 8]), 610], fill='#2b2f33')
    d.rectangle([0, 625, 1024, 640], fill='#1f4e5a')
    im.save(os.path.join(OUT, 'card.png'))


def paper():
    im = Image.new('RGB', (768, 1024), '#f1ece0')
    d = ImageDraw.Draw(im)
    d.text((70, 50), 'DRAFT  v7', font=F(ARB, 54), fill='#55595e')
    d.line([70, 130, 700, 130], fill='#8c9096', width=4)
    y = 170
    for block in range(5):
        for i in range(rnd.randint(3, 4)):
            bullet = block in (1, 3)
            x0 = 110 if bullet else 70
            if bullet:
                d.ellipse([75, y + 3, 91, y + 19], fill='#55595e')
            w = rnd.randint(380, 610)
            d.rectangle([x0, y, x0 + w, y + 18], fill='#9a9ea4')
            if bullet:                                             # red strike on bullets
                d.line([x0 - 10, y + 9, x0 + w + 10, y + 9], fill='#c4161c', width=6)
            y += 40
        y += 34
    red = '#c4161c'
    d.line([40, 160, 40, 980], fill=red, width=5)                  # margin line
    d.ellipse([330, 166, 620, 222], outline=red, width=6)          # circled phrase
    d.text((640, 300), '?', font=F(ARB, 110), fill=red)
    d.text((80, 900), 'REPHRASE', font=F(ARI, 64), fill=red)
    d.line([80, 975, 420, 965], fill=red, width=6)
    im.save(os.path.join(OUT, 'paper.png'))


def map_tex():
    W, H = 1400, 1000
    im = Image.new('RGB', (W, H), '#d9cfb2')
    d = ImageDraw.Draw(im)
    for x in range(0, W, 70):
        d.line([x, 0, x, H], fill='#cbbf9e', width=2)
    for y in range(0, H, 70):
        d.line([0, y, W, y], fill='#cbbf9e', width=2)
    d.polygon([(0, 140), (260, 90), (420, 230), (180, 330), (0, 300)], fill='#a9b98a')
    d.polygon([(900, 700), (1150, 640), (1400, 760), (1400, 1000), (980, 1000)], fill='#a9b98a')
    river = [(0, 620), (200, 560), (380, 640), (560, 590), (760, 700), (980, 610), (1180, 520), (1400, 560)]
    d.line(river, fill='#6f93a8', width=34, joint='curve')
    for y in (300, 820):
        d.line([0, y, W, y + 40], fill='#8a8576', width=16)
    for x in (330, 760, 1120):
        d.line([x, 0, x + 30, H], fill='#8a8576', width=16)
    for _ in range(26):                                            # building blocks
        x, y = rnd.randint(40, W - 120), rnd.randint(40, H - 120)
        d.rectangle([x, y, x + rnd.randint(40, 90), y + rnd.randint(30, 70)], fill='#8c7f66')
    route = [(140, 900), (340, 820), (360, 470), (770, 420), (800, 230), (1130, 180)]
    for (x0, y0), (x1, y1) in zip(route, route[1:]):              # dashed red route
        n = int(((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5 // 36)
        for k in range(0, n, 2):
            a, b = k / n, min(1, (k + 1) / n)
            d.line([x0 + (x1 - x0) * a, y0 + (y1 - y0) * a, x0 + (x1 - x0) * b, y0 + (y1 - y0) * b],
                   fill='#b3141b', width=14)
    x, y = 1130, 180
    d.line([x - 50, y - 50, x + 50, y + 50], fill='#b3141b', width=20)
    d.line([x - 50, y + 50, x + 50, y - 50], fill='#b3141b', width=20)
    im = im.filter(ImageFilter.GaussianBlur(1.2))
    im.save(os.path.join(OUT, 'map.png'))


def screen():
    im = Image.new('RGB', (1024, 640), '#06090d')
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 1024, 40], fill='#1a2a33')
    y = 70
    for i in range(11):
        w = rnd.randint(200, 760)
        d.rectangle([40, y, 40 + w, y + 16], fill='#2f8f5b' if i % 4 else '#4fb7d1')
        y += 44
    d.rectangle([40, y, 840, y + 20], fill='#a8191f')               # one red error line
    d.rectangle([40, y + 44, 62, y + 70], fill='#d8f5e0')            # cursor block
    im.save(os.path.join(OUT, 'screen.png'))


def keys():
    im = Image.new('RGB', (1024, 360), '#1d1f22')
    d = ImageDraw.Draw(im)
    for r in range(5):
        n = 14 - (r == 4) * 6
        kw = 1000 / n
        for k in range(n):
            x = 12 + k * kw
            d.rounded_rectangle([x + 4, 10 + r * 70, x + kw - 4, 10 + r * 70 + 60], 8, fill='#2e3136')
    im.save(os.path.join(OUT, 'keys.png'))


def floppy_label():
    im = Image.new('RGB', (560, 400), '#f3f1ea')
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 560, 44], fill='#c4161c')
    for y in range(110, 400, 56):
        d.line([20, y, 540, y], fill='#b7c6d8', width=3)
    d.text((40, 92), 'SAVE 01', font=F(ARI, 92), fill='#1f2a4d')
    d.text((44, 250), 'do not erase', font=F(ARI, 46), fill='#1f2a4d')
    im.save(os.path.join(OUT, 'floppy_label.png'))


for fn in (card, paper, map_tex, screen, keys, floppy_label):
    fn()
print('textures ok')
