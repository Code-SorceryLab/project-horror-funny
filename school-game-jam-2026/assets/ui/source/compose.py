# Compose framed icon tiles, UI parts and the preview sheet from the Blender renders.
# Run: python3 compose.py <renders_dir> <ui_out_dir>
import glob, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance

REN, OUT = sys.argv[1], sys.argv[2]
SUP = '/System/Library/Fonts/Supplemental/'
F = lambda name, s: ImageFont.truetype(SUP + name, s)
DIN, ARB = 'DIN Condensed Bold.ttf', 'Arial Bold.ttf'


def background(w, h, seed):
    y, x = np.mgrid[0:h, 0:w]
    x, y = x / max(w - 1, 1), y / max(h - 1, 1)
    t = np.clip(1 - np.sqrt((x - 0.38) ** 2 + ((y - 0.32) * h / w) ** 2) / 0.9, 0, 1) ** 1.6
    base, hi = np.array([16, 19, 21.0]), np.array([50, 56, 60.0])
    return (base + (hi - base) * t[..., None]) * (1 - 0.18 * y)[..., None]


def edge_dist(w, h):
    y, x = np.mgrid[0:h, 0:w]
    d = np.stack([x, y, w - 1 - x, h - 1 - y])
    return d.min(0), d.argmin(0)


def inner_shadow(img, t):
    dmin, _ = edge_dist(img.shape[1], img.shape[0])
    k = 1 - 0.55 * np.exp(-np.clip(dmin - t, 0, None) / (t * 0.9))
    return img * k[..., None]


def grain(img, std, seed):
    rng = np.random.default_rng(seed)
    return img + rng.normal(0, std, img.shape[:2])[..., None]


def frame(w, h, t, seed):
    """Worn steel frame as RGBA: light top-left, dark bottom-right, rust specks, corner rivets."""
    rng = np.random.default_rng(seed)
    dmin, side = edge_dist(w, h)
    ring = dmin < t
    shade = np.where(side < 2, 1.15, 0.6)
    prof = 1 - np.abs((dmin + 0.5) / t - 0.55) * 0.7
    rgb = np.array([112, 117, 121.0]) * (shade * prof * (1 + rng.normal(0, 0.07, (h, w))))[..., None]
    rust = (rng.random((h, w)) < 0.05) & ring
    rgb[rust] = rgb[rust] * 0.5 + np.array([96, 52, 28]) * 0.5
    rgb[dmin == 0] = (6, 7, 7)
    rgb[dmin == t - 1] = (10, 11, 12)
    a = np.where(ring, 255, 0).astype(np.uint8)
    im = Image.fromarray(np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), a]), 'RGBA')
    d = ImageDraw.Draw(im)
    r = max(1.2, t * 0.28)
    for cx, cy in ((t / 2, t / 2), (w - t / 2, t / 2), (t / 2, h - t / 2), (w - t / 2, h - t / 2)):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(150, 155, 158, 255), outline=(30, 32, 34, 255))
        if t >= 6:
            d.ellipse([cx - r * 0.5, cy - r * 0.6, cx - r * 0.05, cy - r * 0.15], fill=(225, 228, 230, 255))
    return im


def thickness(size):
    return max(3, round(size * 0.035))


def tile(size, render=None, seed=0):
    t = thickness(size)
    img = inner_shadow(background(size, size, seed), t)
    base = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).convert('RGBA')
    if render is not None:
        it = render.crop(render.getbbox())
        box = size - 2 * t - 2 * round(size * 0.07)
        s = box / max(it.size)
        it = it.resize((max(1, round(it.width * s)), max(1, round(it.height * s))), Image.LANCZOS)
        rgb = ImageEnhance.Color(it.convert('RGB')).enhance(0.9)
        it = Image.merge('RGBA', (*rgb.split(), it.getchannel('A')))
        if size <= 64:
            it = it.filter(ImageFilter.UnsharpMask(radius=0.8, percent=70, threshold=0))
        px, py = (size - it.width) // 2, (size - it.height) // 2
        sh = Image.new('RGBA', (size, size), (0, 0, 0, 0))
        a = it.getchannel('A').point(lambda v: v * 0.7)
        sh.paste(Image.new('RGBA', it.size, (0, 0, 0, 255)), (px + round(size * 0.015), py + round(size * 0.025)), a)
        base = Image.alpha_composite(base, sh.filter(ImageFilter.GaussianBlur(size * 0.02)))
        base.alpha_composite(it, (px, py))
    arr = grain(np.asarray(base.convert('RGB')).astype(float), 5 if size > 64 else 2.5, seed + 1)
    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).convert('RGBA')
    out.alpha_composite(frame(size, size, t, seed + 2))
    return out


def cursor(size=128):
    t = 6
    dmin, _ = edge_dist(size, size)
    glow = np.exp(-np.clip(dmin - t, 0, None) / 7.0) * 170
    a = np.where(dmin < t, 255, glow).astype(np.uint8)
    a[dmin == 0] = 160
    im = Image.fromarray(np.dstack([np.full((size, size, 3), (255, 207, 106), np.uint8), a]), 'RGBA')
    d = ImageDraw.Draw(im)
    L, W = 30, 10
    for cx, cy, sx, sy in ((0, 0, 1, 1), (size - 1, 0, -1, 1), (0, size - 1, 1, -1), (size - 1, size - 1, -1, -1)):
        for lx, ly in ((L, W), (W, L)):        # corner bracket: one horizontal and one vertical bar
            xa, ya = cx + sx * lx, cy + sy * ly
            d.rectangle([min(cx, xa), min(cy, ya), max(cx, xa), max(cy, ya)], fill=(255, 244, 214, 255))
    return im


def beat(u, kind):
    g = lambda c, w, a: a * np.exp(-((u - c) / w) ** 2)
    if kind == 'danger':
        return g(0.3, 0.02, 1.0) - g(0.36, 0.03, 0.55) + g(0.6, 0.09, 0.2)
    return g(0.15, 0.035, 0.12) - g(0.33, 0.012, 0.15) + g(0.36, 0.014, 1.0) - g(0.39, 0.012, 0.3) + \
        g(0.62, 0.06, 0.25 if kind == 'fine' else -0.18)


STATES = {  # word, colour, period px, amplitude px, bpm, noise
    'fine': ('FINE', (61, 220, 106), 96, 36, 72, 0.0),
    'caution': ('CAUTION', (240, 165, 49), 62, 30, 118, 1.2),
    'danger': ('DANGER', (229, 52, 43), 38, 34, 164, 2.6),
}


def condition(kind, w=512, h=128):
    word, col, period, amp, bpm, noise = STATES[kind]
    t = 6
    img = inner_shadow(background(w, h, 3) * 0.75, t)
    im = Image.fromarray(np.clip(grain(img, 4, 5), 0, 255).astype(np.uint8)).convert('RGBA')
    d = ImageDraw.Draw(im)
    d.text((22, 12), 'CONDITION', font=F(ARB, 15), fill=(140, 147, 153))
    d.text((20, 38), word, font=F(DIN, 62), fill=col)
    d.text((22, 100), '%d BPM' % bpm, font=F(ARB, 16), fill=tuple(int(c * 0.75) for c in col))
    x0, y0, x1, y1 = 212, 16, w - 16, h - 16
    d.rectangle([x0, y0, x1, y1], fill=(5, 8, 7))
    for gx in range(x0, x1, 12):
        d.line([gx, y0, gx, y1], fill=tuple(int(c * 0.12) for c in col))
    for gy in range(y0, y1, 12):
        d.line([x0, gy, x1, gy], fill=tuple(int(c * 0.12) for c in col))
    rng = np.random.default_rng(len(kind))
    xs = np.arange(x0 + 2, x1 - 2)
    u = ((xs - x0) / period) % 1.0
    beats = ((xs - x0) // period).astype(int)
    scale = 1 + (rng.normal(0, 0.18, beats.max() + 1)[beats] if kind == 'danger' else 0)
    ys = (y0 + y1) / 2 + 8 - amp * beat(u, kind) * scale + rng.normal(0, noise, xs.size)
    head = x0 + (x1 - x0) * 0.78
    trace = Image.new('RGBA', im.size, (0, 0, 0, 0))
    td = ImageDraw.Draw(trace)
    for i in range(xs.size - 1):
        x = xs[i]
        if head <= x < head + 16:
            continue
        alpha = 0.3 + 0.7 * ((x - x0) / (head - x0)) ** 2 if x < head else 0.3
        td.line([x, ys[i], x + 1, ys[i + 1]], fill=(*col, int(255 * alpha)), width=3)
    hi = int(head - x0 - 3)
    hx, hy = xs[hi], ys[hi]
    td.ellipse([hx - 3, hy - 3, hx + 3, hy + 3], fill=(255, 255, 255, 255))
    im.alpha_composite(trace.filter(ImageFilter.GaussianBlur(4)))
    im.alpha_composite(trace)
    im.alpha_composite(frame(w, h, t, 9))
    return im


os.makedirs(OUT, exist_ok=True)
names = sorted(os.path.basename(f)[:-4] for f in glob.glob(os.path.join(REN, '*.png')))
names = [n for n in names if n.startswith('item_')] + [n for n in names if n.startswith('menu_')]
tiles = {}
for i, n in enumerate(names):
    r = Image.open(os.path.join(REN, n + '.png')).convert('RGBA')
    for size in (256, 64):
        im = tile(size, r, seed=i * 10)
        im.save(os.path.join(OUT, '%s_%d.png' % (n, size)))
        tiles[n, size] = im
slot, cur = tile(128, None, seed=500), cursor(128)
slot.save(os.path.join(OUT, 'ui_slot_128.png'))
cur.save(os.path.join(OUT, 'ui_cursor_128.png'))
strips = {k: condition(k) for k in STATES}
for k, im in strips.items():
    im.save(os.path.join(OUT, 'ui_condition_%s_512x128.png' % k))

# ---- preview sheet
M, LBL = 24, F(ARB, 14)
W = M + 6 * (256 + M)
H = 70 + 3 * (256 + 34) + (128 + 40) + (64 + 40) + (128 + 40) + M
sheet = Image.new('RGBA', (W, H), (14, 15, 16, 255))
d = ImageDraw.Draw(sheet)
d.text((M, 22), 'UI ICONS  ·  original survival-horror style  ·  256 px tiles', font=F(ARB, 22), fill=(220, 222, 224))
y = 70
for i, n in enumerate(names):
    x, yy = M + (i % 6) * (256 + M), y + (i // 6) * (256 + 34)
    sheet.alpha_composite(tiles[n, 256], (x, yy))
    d.text((x, yy + 262), n, font=LBL, fill=(160, 165, 170))
y += 3 * (256 + 34)
on = slot.copy()
on.alpha_composite(cur)
for j, (im, lab) in enumerate(((slot, 'ui_slot_128'), (cur, 'ui_cursor_128'), (on, 'cursor over slot'))):
    sheet.alpha_composite(im, (M + j * (128 + M), y))
    d.text((M + j * (128 + M), y + 134), lab, font=LBL, fill=(160, 165, 170))
y += 128 + 40
for i, n in enumerate(names):
    sheet.alpha_composite(tiles[n, 64], (M + i * 72, y))
d.text((M, y + 70), '64 px versions', font=LBL, fill=(160, 165, 170))
y += 64 + 40
for j, (k, im) in enumerate(strips.items()):
    sheet.alpha_composite(im, (M + j * (512 + M), y))
    d.text((M + j * (512 + M), y + 134), 'ui_condition_%s_512x128' % k, font=LBL, fill=(160, 165, 170))
sheet.convert('RGB').save(os.path.join(OUT, 'icons_preview.png'))
print('composed', len(names), 'icons')

# self-check: sizes, and each icon tile shows an item in its centre (an empty slot does not)
for n in names:
    for size in (256, 64):
        im = Image.open(os.path.join(OUT, '%s_%d.png' % (n, size)))
        assert im.size == (size, size), n
        assert np.asarray(im.convert('L'))[size // 4:-size // 4, size // 4:-size // 4].std() > 11, n + ' looks empty'
assert np.asarray(slot.convert('L'))[32:-32, 32:-32].std() < 11
print('self-check ok')
