"""Makes the prototype's small pixel textures (PS1 style: 64x64 or 128x128, few colours, no filtering).
All patterns are drawn here from noise and shapes. Run: python3 make_textures.py <out dir>"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..', 'textures')
rng = np.random.default_rng(7)


def noise(w, h, scale=1.0):
    return rng.normal(0.0, scale, (h, w))


def save(name, arr):
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGB')
    img = img.quantize(colors=24, dither=Image.Dither.NONE).convert('RGB')   # a small palette per texture
    img.save(os.path.join(OUT, name + '.png'))


def flat(w, h, rgb, n=8.0):
    a = np.zeros((h, w, 3)) + np.array(rgb, float)
    return a + noise(w, h, n)[..., None]


def brick():   # running bond, 4 rows x 2 bricks per 64 px
    w = h = 64
    a = flat(w, h, (150, 68, 46), 10)
    for row in range(4):
        y0 = row * 16
        a[y0:y0 + 2, :] = (95, 85, 78)
        off = 0 if row % 2 == 0 else 16
        for x in range(off, w + 32, 32):
            a[y0:y0 + 16, x % w:(x % w) + 2] = (95, 85, 78)
        for x in range(0, w, 32):
            shade = rng.uniform(-22, 18)
            a[y0 + 2:y0 + 16, (x + off + 2) % w:(x + off + 30) % w or w] += shade
    return a


def carpet():
    a = flat(64, 64, (62, 60, 58), 14)
    s = rng.random((64, 64)) < 0.06
    a[s] += 35
    return a


def tile_floor():   # big grey stone tiles, 2 x 2 per texture
    a = flat(64, 64, (118, 116, 110), 7)
    a[:, 31:33] = (80, 78, 74); a[31:33, :] = (80, 78, 74)
    for (y, x) in [(0, 0), (0, 32), (32, 0), (32, 32)]:
        a[y + 1:y + 31, x + 1:x + 31] += rng.uniform(-10, 10)
    return a


def concrete():
    a = flat(64, 64, (150, 148, 142), 9)
    for _ in range(14):
        y, x = rng.integers(0, 64, 2)
        a[y, x] -= 45
    return a


def wood_slat():   # vertical amber slats with dark gaps
    a = flat(64, 64, (176, 120, 62), 6)
    for x in range(0, 64, 8):
        a[:, x:x + 2] = (40, 28, 20)
        a[:, x + 2:x + 8] += rng.uniform(-14, 14)
    a += np.sin(np.linspace(0, 18, 64))[:, None, None] * 5
    return a


def wall_paint():
    a = flat(64, 64, (196, 192, 182), 4)
    a[48:, :] -= np.linspace(0, 18, 16)[:, None, None]   # grime near the floor
    return a


def ceiling_tile():
    a = flat(64, 64, (178, 176, 170), 5)
    a[::32, :] = (120, 118, 114); a[:, ::32] = (120, 118, 114)
    s = rng.random((64, 64)) < 0.1
    a[s] -= 20
    return a


def lab_floor():
    a = flat(64, 64, (108, 116, 112), 6)
    s = rng.random((64, 64)) < 0.08
    a[s] += rng.choice([-30, 30], size=s.sum())[:, None]
    return a


def door_wood():   # amber door, narrow window slit, push plate
    a = flat(64, 128, (184, 124, 58), 5)
    a += np.sin(np.linspace(0, 30, 64))[None, :, None] * 4
    a[20:70, 40:46] = (24, 30, 36)          # window slit
    a[20:22, 40:46] = a[68:70, 40:46] = (70, 70, 72)
    a[60:64, 6:14] = (180, 180, 184)        # handle
    a[:, :2] = a[:, -2:] = (60, 44, 28)
    return a


def cabinet():
    a = flat(64, 64, (166, 112, 58), 5)
    a[:, 31:33] = (60, 42, 24); a[:2, :] = a[-2:, :] = (60, 42, 24)
    a[28:36, 26:29] = a[28:36, 35:38] = (200, 200, 205)
    return a


def lab_bench():   # black resin top
    return flat(64, 64, (26, 26, 28), 5)


def metal():
    a = flat(64, 64, (150, 154, 158), 6)
    a += np.linspace(-10, 10, 64)[None, :, None]
    return a


def hood_panel():   # white fume-hood body with a vent grille
    a = flat(64, 64, (214, 214, 208), 4)
    for y in range(44, 60, 3):
        a[y, 8:56] = (150, 150, 148)
    return a


def glass():
    a = flat(32, 32, (40, 70, 78), 4)
    a[2:8, 2:4] += 40
    return a


def sofa():
    a = flat(32, 32, (40, 70, 58), 8)
    return a


def slime():   # green alien residue for the floor
    a = np.zeros((64, 64, 3)) + (10, 10, 10)
    yy, xx = np.mgrid[0:64, 0:64]
    m = np.zeros((64, 64))
    for _ in range(9):
        cy, cx, r = rng.integers(10, 54), rng.integers(10, 54), rng.integers(4, 13)
        m = np.maximum(m, 1.0 - np.hypot(yy - cy, xx - cx) / r)
    a[m > 0] = (60, 200, 70)
    a[m > 0.5] = (130, 255, 120)
    return a


def sign(text, fg, bg, w=128, h=32):
    img = Image.new('RGB', (w, h), bg)
    d = ImageDraw.Draw(img)
    tw = d.textlength(text)
    d.text(((w - tw) / 2, h / 2 - 6), text, fill=fg)
    return np.array(img, float)


def poster(title, lines, accent, seed):
    r = np.random.default_rng(seed)
    img = Image.new('RGB', (48, 64), (226, 222, 210))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 47, 12], fill=accent)
    d.text((3, 1), title, fill=(255, 255, 255))
    for k in range(lines):
        y = 17 + k * 6
        d.line([3, y, int(r.integers(18, 44)), y], fill=(70, 70, 80))
    d.rectangle([28, 44, 44, 60], fill=tuple(int(c * 0.7) for c in accent))
    return np.array(img, float)


def paper():   # the paper draft: lines of text with red pen marks
    img = Image.new('RGB', (48, 64), (236, 234, 226))
    d = ImageDraw.Draw(img)
    d.text((4, 2), 'DRAFT', fill=(30, 30, 30))
    for k in range(9):
        y = 16 + k * 5
        d.line([4, y, 44 - (k * 7) % 14, y], fill=(90, 90, 96))
    d.line([6, 30, 40, 36], fill=(200, 20, 20)); d.line([6, 36, 40, 30], fill=(200, 20, 20))
    d.text((20, 50), '?!', fill=(200, 20, 20))
    return np.array(img, float)


def card():   # the H200 access card face
    img = Image.new('RGB', (64, 40), (236, 238, 242))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 63, 9], fill=(16, 40, 96))
    d.text((3, 0), 'H200', fill=(255, 255, 255))
    d.rectangle([4, 14, 22, 34], fill=(150, 160, 170))
    for k in range(3):
        d.line([27, 16 + k * 6, 58, 16 + k * 6], fill=(60, 60, 70))
    d.rectangle([0, 36, 63, 39], fill=(230, 110, 20))
    return np.array(img, float)


def visitor():   # the open-house welcome banner
    img = Image.new('RGB', (128, 32), (18, 48, 110))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 26, 127, 31], fill=(232, 120, 24))
    d.text((14, 6), 'OPEN HOUSE  TODAY', fill=(255, 255, 255))
    return np.array(img, float)


def periodic():
    a = np.zeros((48, 96, 3)) + (230, 230, 225)
    cols = [(240, 120, 110), (250, 200, 90), (130, 200, 140), (120, 170, 230), (190, 150, 220)]
    for r in range(7):
        for c in range(18):
            if r == 0 and 0 < c < 17: continue
            if r in (1, 2) and 1 < c < 12: continue
            a[3 + r * 6:3 + r * 6 + 5, 3 + c * 5:3 + c * 5 + 4] = cols[(c + r) % 5]
    return a


def screen_static():
    v = rng.integers(20, 200, (32, 48))
    return np.repeat(v[..., None], 3, axis=2).astype(float) * np.array([0.8, 0.95, 1.0])


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in [brick, carpet, tile_floor, concrete, wood_slat, wall_paint, ceiling_tile, lab_floor, door_wood, cabinet,
              lab_bench, metal, hood_panel, glass, sofa, slime, paper, card, visitor, periodic, screen_static]:
        save(f.__name__, f())
    save('sign_paper', sign('PAPER', (255, 255, 255), (20, 70, 150), 64, 24))
    save('sign_cans', sign('CANS', (255, 255, 255), (20, 70, 150), 64, 24))
    save('sign_waste', sign('WASTE', (255, 255, 255), (30, 30, 34), 64, 24))
    save('poster_a', poster('SEMINAR', 5, (30, 90, 160), 1))
    save('poster_b', poster('MSc!', 6, (180, 50, 40), 2))
    save('poster_c', poster('LOST?', 4, (40, 130, 70), 3))
    print('textures in', os.path.abspath(OUT))


main()
