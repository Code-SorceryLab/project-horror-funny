"""OTU Closed House as a 1990s rental VHS box: front, spine, back, the flat print layout and a 3D view.

Front art: cover_art_cast.png (ChatGPT image generation from a line-up of the game's 3D models; no text in it). Logo: the game's
otu_logo.png. Back: in-game screenshots. Everything else is drawn here. Seeded, so each run is the same.
Run: /opt/anaconda3/bin/python3 make_box.py   (in this folder)
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps

rng = np.random.default_rng(1350)
FW, FH, SW = 900, 1500, 190              # front/back width, height, spine width (200 dpi, about 4.5 x 7.5 in)
SUP = "/System/Library/Fonts/Supplemental/"
TYPE = "otu_typewriter.ttf"                # the game's typewriter font (assets/fonts/veteran typewriter.ttf)


def font(name, size):
    return ImageFont.truetype(name if name.startswith("/") or os.path.exists(name) else SUP + name, size)


NARROW_B = lambda s: font("Arial Narrow Bold.ttf", s)
NARROW = lambda s: font("Arial Narrow.ttf", s)
IMPACT = lambda s: font("Impact.ttf", s)
TYPEW = lambda s: font(TYPE, s)
RED = (205, 28, 20)
BONE = (232, 224, 204)
GREEN = (120, 255, 140)


def grain(img, amount=10, lines=True):
    """Print grain, a little fade, faint scan lines: a box that sat in a shop window for a year."""
    a = np.asarray(img.convert("RGB")).astype(np.int16)
    a += rng.integers(-amount, amount + 1, a.shape[:2])[..., None]
    a = (a * 0.94 + 10).astype(np.int16)                        # faded blacks
    if lines:
        a[::3] = (a[::3] * 0.93).astype(np.int16)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def wear(img):
    """Scuffed edges and a few creases."""
    d = ImageDraw.Draw(img)
    w, h = img.size
    for _ in range(140):
        x = int(rng.choice([rng.integers(0, 14), rng.integers(w - 14, w)])) if rng.random() < 0.5 else int(rng.integers(0, w))
        y = int(rng.integers(0, h)) if x < 14 or x > w - 14 else int(rng.choice([rng.integers(0, 12), rng.integers(h - 12, h)]))
        r = int(rng.integers(1, 4))
        d.ellipse([x - r, y - r, x + r, y + r], fill=(200, 196, 186))
    crease = Image.new("L", img.size, 0)
    cd = ImageDraw.Draw(crease)
    for _ in range(3):
        x = int(rng.integers(40, w - 40))
        cd.line([(x, 0), (x + int(rng.integers(-60, 60)), h)], fill=26, width=2)
    return Image.composite(Image.new("RGB", img.size, (255, 255, 255)), img, crease)


def text_center(d, cx, y, s, f, fill, stroke=0, sfill=(0, 0, 0)):
    w = d.textlength(s, font=f)
    d.text((cx - w / 2, y), s, font=f, fill=fill, stroke_width=stroke, stroke_fill=sfill)


# ---------------- front ----------------
# cover_art_cast.png: ChatGPT's painting of the game's own cast, made from a line-up of our 3D models
art = Image.open("cover_art_cast.png").convert("RGB")
art = art.resize((FW, int(art.height * FW / art.width)), Image.LANCZOS)     # fit the width: keep every character
sky = tuple(int(v) for v in np.asarray(art)[:6].reshape(-1, 3).mean(0))
canvas = Image.new("RGB", (FW, FH), sky)
AY = 80
canvas.paste(art, (0, AY))
floor = tuple(int(v) for v in np.asarray(art)[-6:].reshape(-1, 3).mean(0))
ImageDraw.Draw(canvas).rectangle([0, AY + art.height, FW, FH], fill=floor)
front = grain(canvas, 8)
# a dark band at the top for the title, and at the bottom for the credit block
top = Image.new("L", (FW, FH), 0)
td = ImageDraw.Draw(top)
for y in range(430):
    td.line([(0, y), (FW, y)], fill=int(220 * (1 - y / 430) ** 1.4))
for y in range(FH - 210, FH):
    td.line([(0, y), (FW, y)], fill=int(235 * ((y - (FH - 210)) / 210) ** 1.2))
front = Image.composite(Image.new("RGB", (FW, FH), (4, 5, 8)), front, top)
fd = ImageDraw.Draw(front)
text_center(fd, FW / 2, 26, "CODE & SORCERY LAB PRESENTS", NARROW_B(30), (210, 205, 195))
logo = Image.open("otu_logo.png").convert("RGBA")
lw = FW - 70
logo = logo.resize((lw, int(logo.height * lw / logo.width)), Image.LANCZOS)
front.paste(logo, (35, 70), logo)
text_center(fd, FW / 2, 70 + logo.height + 4, "THE OPEN HOUSE IS OVER.  NOBODY LEFT.", TYPEW(30), BONE, 2)
# the rental sticker and the box badges
st = Image.new("RGBA", (230, 120), (0, 0, 0, 0))
sd = ImageDraw.Draw(st)
sd.rounded_rectangle([0, 0, 229, 119], radius=14, fill=(250, 214, 40), outline=(20, 20, 20), width=3)
text_center(sd, 115, 10, "OVERNIGHT", IMPACT(34), (20, 20, 20))
text_center(sd, 115, 48, "RENTAL", IMPACT(34), (20, 20, 20))
text_center(sd, 115, 88, "RETURN BY 11:58 PM", NARROW_B(20), (160, 10, 10))
st = st.rotate(9, expand=True, resample=Image.BICUBIC)
front.paste(st, (FW - st.width - 18, 590), st)
fd.rectangle([0, FH - 300, 22, FH - 40], fill=RED)                       # the colour stripe down the side
cred = ("CODE & SORCERY LAB  PRESENTS  A GAME JAM 2026 PRODUCTION  \"OTU CLOSED HOUSE\"  DESIGN SAFFRON  ANUSHKA  "
        "PROGRAMMING CHARON  MATT  ASSETS AL SHIFAN  KEVIN CHUA  QA SEBASTIAN  DOCUMENTATION DAN  "
        "SCORE AND SOUND BY THE LAB'S SYNTHESIZERS  FILMED ON LOCATION AT NIGHT  NO ONE WAS ALLOWED TO LEAVE")
words, line, lines = cred.split("  "), "", []
for w in words:
    if fd.textlength(line + "   " + w, font=NARROW(22)) > FW - 120:
        lines.append(line); line = w
    else:
        line = (line + "   " + w).strip()
lines.append(line)
for i, l in enumerate(lines):
    text_center(fd, FW / 2, FH - 150 + i * 26, l, NARROW(22), (190, 186, 178))
fd.rectangle([FW - 170, FH - 64, FW - 40, FH - 22], outline=(190, 186, 178), width=2)
text_center(fd, FW - 105, FH - 60, "PC  •  1 PLAYER", NARROW_B(24), (190, 186, 178))
front = wear(front)

# ---------------- spine ----------------
spine = Image.new("RGB", (SW, FH), (8, 8, 10))
sd = ImageDraw.Draw(spine)
sd.rectangle([0, 0, SW, 120], fill=RED)
text_center(sd, SW / 2, 30, "OTU", IMPACT(64), (10, 10, 10))
title = Image.new("RGBA", (FH - 420, SW), (0, 0, 0, 0))
tdd = ImageDraw.Draw(title)
tdd.text((10, 22), "OTU CLOSED HOUSE", font=IMPACT(118), fill=BONE)
title = title.rotate(90, expand=True)
spine.paste(title, (0, 150), title)
text_center(sd, SW / 2, FH - 230, "C&S", IMPACT(54), RED)
text_center(sd, SW / 2, FH - 166, "LAB", IMPACT(54), RED)
text_center(sd, SW / 2, FH - 90, "VHS", NARROW_B(36), (190, 186, 178))
spine = wear(grain(spine, 6, False))

# ---------------- back ----------------
back = Image.new("RGB", (FW, FH), (10, 11, 14))
bd = ImageDraw.Draw(back)
bd.rectangle([0, 0, FW, 150], fill=(16, 6, 6))
text_center(bd, FW / 2, 26, "SHE SAID TO STAY WITH THE GROUP.", IMPACT(52), RED)
text_center(bd, FW / 2, 88, "YOU DIDN'T.", IMPACT(52), BONE)
syn = ["You came for the open house at the Faculty of Science.",
       "The tour stopped for the professors' coffee break.",
       "Then the cups hit the floor, every head turned to you,",
       "and the front doors were chained from the outside.",
       "",
       "Now it is 11:58 PM. The lights hum. Someone down the",
       "hall is laughing and will not stop. Your professor wants",
       "to review your draft, and he does not take late work."]
for i, l in enumerate(syn):
    bd.text((60, 190 + i * 36), l, font=TYPEW(27), fill=(222, 216, 200))
shots = [("shot_jp.png", (60, 520), -3), ("shot_hall.png", (470, 560), 2.5), ("shot_atrium.png", (90, 830), 1.5),
         ("shot_puzzle.png", (480, 860), -2)]
for name, pos, rot in shots:
    s = Image.open(name).convert("RGB").resize((360, 203), Image.LANCZOS)
    s = ImageOps.expand(s, border=8, fill=(236, 232, 222)).convert("RGBA")
    s = s.rotate(rot, expand=True, resample=Image.BICUBIC)
    back.paste(s, pos, s)
feats = ["•  A PS1-era survival horror night on a real campus",
         "•  Fixed cameras, a camcorder with night vision, and a battery that runs out",
         "•  Possessed faculty who track you with their heads",
         "•  Cris's Red Pen Door: review the draft before he reviews you",
         "•  One save sheet. Every name on it crossed out."]
for i, l in enumerate(feats):
    bd.text((60, 1110 + i * 36), l, font=NARROW_B(27), fill=(210, 206, 196))
# the rating box, the barcode and the small print
bd.rectangle([60, 1310, 260, 1440], outline=BONE, width=3)
text_center(bd, 160, 1318, "RATED", NARROW_B(26), BONE)
text_center(bd, 160, 1346, "T", IMPACT(66), RED)
text_center(bd, 160, 1414, "FOR TERROR", NARROW_B(20), BONE)
bx = 640
bd.rectangle([bx - 10, 1310, bx + 210, 1440], fill=(240, 238, 230))
for k in range(60):
    if rng.random() < 0.55:
        w = int(rng.integers(1, 4))
        bd.rectangle([bx + k * 3.3, 1320, bx + k * 3.3 + w, 1410], fill=(10, 10, 10))
text_center(bd, bx + 100, 1414, "0 13 50 3620 3030", NARROW(20), (10, 10, 10))
small = ["Game jam 2026 prototype.", "Cover painting made with an AI", "image tool; the game screens are real.",
         "BE KIND. REWIND.", "DO NOT LEAVE THE GROUP."]
for i, l in enumerate(small):
    bd.text((290, 1312 + i * 26), l, font=NARROW(20), fill=(160, 158, 150))
back = wear(grain(back, 6))

# ---------------- outputs ----------------
front.save("front.png")
spine.save("spine.png")
back.save("back.png")
flat = Image.new("RGB", (FW * 2 + SW, FH), (0, 0, 0))
flat.paste(back, (0, 0)); flat.paste(spine, (FW, 0)); flat.paste(front, (FW + SW, 0))
flat.save("box_flat.png")


def coeffs(src, dst):
    """Perspective coefficients mapping dst corners to src corners (for Image.transform)."""
    m = []
    for (x, y), (u, v) in zip(dst, src):
        m.append([x, y, 1, 0, 0, 0, -u * x, -u * y]); m.append([0, 0, 0, x, y, 1, -v * x, -v * y])
    return np.linalg.solve(np.array(m, float), np.array(src, float).reshape(8)).tolist()


W, H = 1600, 1200
scene = Image.new("RGB", (W, H), (6, 7, 9))
glow = Image.new("L", (W, H), 0)
ImageDraw.Draw(glow).ellipse([300, 150, 1300, 1150], fill=70)
scene = Image.composite(Image.new("RGB", (W, H), (30, 46, 36)), scene, glow.filter(ImageFilter.GaussianBlur(160)))
fq = [(560, 140), (1180, 190), (1180, 1080), (560, 1110)]          # the front, turned a little away
sq = [(430, 120), (560, 140), (560, 1110), (430, 1080)]            # the spine, in shade
shadow = Image.new("L", (W, H), 0)
ImageDraw.Draw(shadow).polygon([(450, 1110), (1190, 1090), (1290, 1150), (520, 1170)], fill=170)
scene = Image.composite(Image.new("RGB", (W, H), (0, 0, 0)), scene, shadow.filter(ImageFilter.GaussianBlur(22)))
for img, quad, shade in [(front, fq, 1.0), (spine, sq, 0.62)]:
    src = [(0, 0), (img.width, 0), (img.width, img.height), (0, img.height)]
    warped = img.transform((W, H), Image.PERSPECTIVE, coeffs(src, quad), Image.BICUBIC)
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(quad, fill=255)
    if shade != 1.0:
        warped = Image.eval(warped, lambda v: int(v * shade))
    scene.paste(warped, (0, 0), mask)
sheen = Image.new("L", (W, H), 0)
ImageDraw.Draw(sheen).polygon([(700, 150), (820, 160), (660, 1100), (560, 1098)], fill=34)      # the plastic sleeve
scene = Image.composite(Image.new("RGB", (W, H), (255, 255, 255)), scene, sheen.filter(ImageFilter.GaussianBlur(18)))
grain(scene, 5, False).save("box_3d.png")
print("front.png spine.png back.png box_flat.png box_3d.png")
