"""Procedural background loops for Horror Funny. Run: python3 make_bgs.py -> wav/*.wav (seamless 32 s loops)."""
import numpy as np
from scipy.io import wavfile
from scipy.signal import lfilter, butter
import os

SR, DUR = 44100, 32.0
N = int(SR * DUR)
t = np.arange(N) / SR
rng = np.random.default_rng(7)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "wav")
os.makedirs(OUT, exist_ok=True)


def lp(x, f, o=2): return lfilter(*butter(o, f / (SR / 2)), x)
def hp(x, f, o=2): return lfilter(*butter(o, f / (SR / 2), "high"), x)
def bp(x, lo, hi): return lfilter(*butter(2, [lo / (SR / 2), hi / (SR / 2)], "band"), x)
def noise(): return rng.standard_normal(N)
def tone(f, a=1.0): return a * np.sin(2 * np.pi * f * t)  # f must make whole cycles in DUR for loop safety
def q(f): return round(f * DUR) / DUR  # snap freq so the loop is seamless
def lfo(rate, lo=0.0, hi=1.0): return lo + (hi - lo) * (0.5 + 0.5 * np.sin(2 * np.pi * q(rate) * t))


def env(length, a=0.005, r=0.3):
    n = int(length * SR); e = np.ones(n)
    na, nr = max(1, int(a * SR)), min(n, int(r * SR))
    e[:na] = np.linspace(0, 1, na); e[-nr:] *= np.exp(-np.linspace(0, 6, nr))
    return e


def place(buf, snd, at):
    i = int(at * SR) % N
    for k in range(len(snd)):  # wraps around the loop point
        buf[(i + k) % N] += snd[k]


def blip(f, length, a=0.005, r=None, kind="sin", glide=0.0):
    n = int(length * SR); tt = np.arange(n) / SR
    ph = 2 * np.pi * np.cumsum(f * (1 + glide * tt / length)) / SR
    w = np.sin(ph) if kind == "sin" else np.sign(np.sin(ph)) * 0.5 if kind == "sq" else 2 * (ph / (2 * np.pi) % 1) - 1
    return w * env(length, a, r or length)


def loopify(x, fade=1.5):
    """Crossfade the tail into the head so any non-periodic content wraps cleanly."""
    m = int(fade * SR); x = x.copy()
    w = np.linspace(0, 1, m)
    x[:m] = x[:m] * w + x[-m:] * (1 - w)
    return x[:N - m]  # head already holds the blended tail


def save(name, L, R=None):
    R = L if R is None else R
    st = np.stack([loopify(L), loopify(R)], 1)
    st /= np.max(np.abs(st)) / 0.7  # about -3 dBFS peak, headroom for game mixer
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (st * 32767).astype(np.int16))
    print(name, f"{len(st)/SR:.1f}s")


def room_tone(lvl=0.05, cut=400): return lp(noise(), cut) * lvl


# 1. Atrium: big airy space, HVAC, distant chatter, a slightly wrong low drone + reverb-ish shimmer
def atrium():
    L, R = room_tone(0.08, 300), room_tone(0.08, 300)
    chat = bp(noise(), 300, 1200) * lfo(0.37, 0.2, 1) * lfo(0.11, 0.3, 1) * 0.04
    L += chat; R += np.roll(chat, SR // 3)
    drone = tone(q(55), .05) + tone(q(55.4), .05) + tone(q(82.5), .025) * lfo(0.06)
    L += drone; R += drone
    for k in range(6):  # far-off elevator dings, one slightly detuned (comic wrongness)
        d = blip(q(880), 1.2, r=1.2) * .05 + blip(q(1108 if k % 3 else 1050), 1.2, r=1.2) * .04
        place(L if k % 2 else R, d, 2 + k * 5.1)
    save("bg_atrium", L, R)


# 2. Cafeteria (Al Dente): clatter, fridge hum, muzak-ish cheesy organ gone slightly off
def cafeteria():
    L, R = room_tone(0.06, 500), room_tone(0.06, 500)
    hum = tone(q(60), .03) + tone(q(120), .02); L += hum; R += hum
    notes = [261.6, 329.6, 392, 349.2, 293.7, 392, 329.6, 261.6]
    for i in range(16):  # lounge organ, every 4th note bends down (possessed jukebox)
        f = q(notes[i % 8]); s = blip(f, 1.6, .02, 1.4, "sin", -0.15 if i % 4 == 3 else 0) * .05
        s += blip(f * 2, 1.6, .02, 1.0) * .015
        place(L, s, i * 2.0); place(R, s * .8, i * 2.0 + .01)
    for _ in range(25):  # dish clinks
        c = hp(noise()[:int(.08 * SR)], 3000) * env(.08, .001, .08) * rng.uniform(.03, .1)
        place(L if rng.random() < .5 else R, c, rng.uniform(0, DUR))
    save("bg_cafeteria", L, R)


# 3. Lecture hall: empty room, projector fan, clock tick, occasional chair creak
def lecture():
    L = room_tone(0.04, 250); fan = bp(noise(), 150, 600) * .03 * lfo(0.5, .8, 1)
    L += fan + tone(q(110), .01)
    for i in range(32):  # clock tick-tock
        place(L, blip(2400 if i % 2 else 1900, .03, .001, .03, "sq") * .06, i * 1.0)
    for at in (7.3, 19.1, 26.4):  # creak
        place(L, blip(180, .9, .05, .9, "saw", .6) * .04, at)
    R = np.roll(L, 400)
    save("bg_lecture_hall", L, R)


# 4. Chem lab: fume hood roar, bubbling beakers, alien glow buzz
def lab():
    L, R = bp(noise(), 80, 900) * .06, bp(noise(), 80, 900) * .06
    buzz = tone(q(120), .02) * lfo(3, .5, 1) + tone(q(240), .01); L += buzz; R += buzz
    for _ in range(90):  # bubbles: rising pitch blips
        b = blip(rng.uniform(300, 900), rng.uniform(.03, .08), .002, None, "sin", rng.uniform(.5, 1.5)) * rng.uniform(.03, .08)
        place(L if rng.random() < .5 else R, b, rng.uniform(0, DUR))
    alien = tone(q(440), .012) * lfo(0.25) * lfo(5.5, .6, 1)  # warbly theremin wisp
    L += alien; R += np.roll(alien, SR // 2)
    save("bg_chem_lab", L, R)


# 5. Office hallway (carpet): muffled, fluorescent buzz, far typing, someone humming behind a door
def office_hall():
    L = room_tone(0.05, 200)
    L += (tone(q(120), .015) + tone(q(360), .006)) * lfo(0.9, .7, 1)
    for _ in range(60):  # muffled typing bursts
        place(L, lp(noise()[:int(.02 * SR)], 1500) * env(.02, .001, .02) * .05, rng.uniform(0, DUR))
    hm = [196, 220, 196, 174.6, 196, 0, 233, 220]
    for i, f in enumerate(hm * 2):
        if f: place(L, lp(blip(f, .9, .1, .8, "saw"), 600) * .035, i * 1.9 + 2)
    save("bg_office_hallway", L, np.roll(L, 300))


# 6. Combat hallway: driving tense pulse, comic boing stingers
def combat():
    L = room_tone(0.03, 300); bpm = 120; beat = 60 / bpm
    for i in range(int(DUR / beat)):
        place(L, blip(55 if i % 4 else 49, .25, .002, .25, "sin", -.5) * .35, i * beat)  # kick-ish
        if i % 2: place(L, hp(noise()[:int(.05 * SR)], 6000) * env(.05, .001, .05) * .05, i * beat)
        place(L, blip([110, 110, 131, 104][(i // 4) % 4], beat * .9, .005, beat * .8, "saw") * .06, i * beat + beat / 2)
    for at in (7.5, 23.5):  # silly descending wah
        place(L, blip(600, .6, .01, .6, "sq", -.7) * .04, at)
    R = np.roll(L, 200)
    save("bg_combat_hallway", L, R)


# 7. Dean boss: organ choir drone, heartbeat, alien chirps
def boss():
    L, R = room_tone(0.04, 200), room_tone(0.04, 200)
    for f, a in ((q(36.7), .12), (q(55), .08), (q(65.4), .05), (q(77.8), .05)):  # D minor-ish with tritone tint
        L += tone(f, a) * lfo(0.07, .6, 1); R += tone(f * 1.003, a) * lfo(0.09, .6, 1)
    for i in range(int(DUR / .8)):
        hb = blip(50, .15, .002, .15) * .3
        place(L, hb, i * .8); place(R, hb, i * .8); place(L, hb * .6, i * .8 + .22); place(R, hb * .6, i * .8 + .22)
    for _ in range(14):
        c = blip(rng.uniform(1500, 2500), .12, .002, .12, "sin", rng.choice([-.5, .8])) * .04
        place(L if rng.random() < .5 else R, c, rng.uniform(0, DUR))
    save("bg_dean_boss", L, R)


for f in (atrium, cafeteria, lecture, lab, office_hall, combat, boss):
    f()
