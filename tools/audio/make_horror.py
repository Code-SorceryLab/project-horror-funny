"""Horror background beds for Horror Funny. Mixes sfxwright synth stems (stems/) with dissonant drones.
Run: python3 make_horror.py -> horror_raw/*.wav (60 s, not yet looped; loop with `sfx loop`)."""
import os, glob
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter, fftconvolve, resample_poly

SR, DUR = 44100, 60.0
N = int(SR * DUR)
t = np.arange(N) / SR
HERE = os.path.dirname(os.path.abspath(__file__))
ST, OUT = os.path.join(HERE, "stems"), os.path.join(HERE, "horror_raw")
os.makedirs(OUT, exist_ok=True)


def load(p):
    sr, x = wavfile.read(p)
    x = x.astype(np.float64)  # scale does not matter: normalised below
    if x.ndim > 1: x = x.mean(1)
    if sr != SR: x = resample_poly(x, SR, sr)
    return x / (np.max(np.abs(x)) + 1e-9)


def fit(x):  # tile or cut a stem to the bed length
    return np.tile(x, int(np.ceil(N / len(x))))[:N]


def lp(x, f): return lfilter(*butter(2, f / (SR / 2)), x)
def hp(x, f): return lfilter(*butter(2, f / (SR / 2), "high"), x)
def slow(rate, lo, hi, ph=0.0): return lo + (hi - lo) * (0.5 + 0.5 * np.sin(2 * np.pi * rate * t + ph))


rng = np.random.default_rng(13)
IR = load(os.path.join(ST, "hall_ir.wav"))
WIND, WHISPER = fit(load(f"{ST}/wind.wav")), fit(load(f"{ST}/whisper.wav"))
SHEPARD, BUBBLES, SUB = fit(load(f"{ST}/shepard.wav")), fit(load(f"{ST}/bubbles.wav")), load(f"{ST}/subdrop.wav")
SET = {k: [load(p) for p in sorted(glob.glob(f"{ST}/{k}/*.wav"))] for k in ("hinge", "scrape", "creak", "impact")}


def drone(root, ratios, amp, wobble=0.004):
    """Detuned cluster: each partial beats against a twin, the swell is slow and uneven."""
    out = np.zeros(N)
    for i, r in enumerate(ratios):
        f = root * r
        for d in (1 - wobble, 1 + wobble):
            ph = 2 * np.pi * np.cumsum(f * d * slow(0.013 * (i + 1), 0.995, 1.005)) / SR
            out += np.sin(ph) * slow(0.021 + 0.007 * i, 0.2, 1, i)
    return out / len(ratios) * amp


def scatter(buf, sounds, count, gain, pitch=(0.6, 1.0), keep_clear=2.0):
    """Place one-shots at random times; varispeed pitch-down makes them feel bigger and farther."""
    for _ in range(count):
        s = sounds[rng.integers(len(sounds))]
        s = resample_poly(s, 100, int(100 * rng.uniform(*pitch)))  # longer = lower
        at = int(rng.uniform(keep_clear, DUR - keep_clear - len(s) / SR) * SR)
        buf[at:at + len(s)] += s[:N - at] * gain * rng.uniform(0.5, 1)


def verb(x, wet):  # big concrete space from the synthesized IR
    w = fftconvolve(x, IR)[:N]
    return x * (1 - wet) + w / (np.max(np.abs(w)) + 1e-9) * np.max(np.abs(x)) * wet * 1.5


def bed(name, L, R):
    st = np.stack([L, R], 1)
    st *= 0.7 / np.max(np.abs(st))
    wavfile.write(f"{OUT}/hz_{name}.wav", SR, (st * 32767).astype(np.int16))
    print(name)


def stereo(fx_fn, wet):
    a, b = np.zeros(N), np.zeros(N)
    fx_fn(a, b)
    return verb(a, wet), verb(b, wet)


TRITONE = [1, 1.0595, 1.414, 2.828]  # root, minor 2nd, tritone, high tritone


def atrium():  # huge empty space: wind through the stairwell, far metal, the whole building groaning
    a, b = stereo(lambda a, b: (scatter(a, SET["scrape"], 4, .25, (.4, .6)), scatter(b, SET["creak"], 5, .3, (.4, .7)),
                                scatter(a, SET["impact"], 2, .2, (.5, .6))), .8)
    d = drone(36.7, TRITONE, .5)
    bed("atrium", a + d + lp(WIND, 900) * .25, b + d + lp(np.roll(WIND, SR * 7), 900) * .25)


def cafeteria():  # dead food court: fridge hum gone sour, a tray scrape, distant whispers
    hum = (np.sin(2 * np.pi * 60 * t) * .2 + np.sin(2 * np.pi * 63.6 * t) * .15) * slow(0.05, .4, 1)
    a, b = stereo(lambda a, b: (scatter(a, SET["scrape"], 5, .3, (.7, 1)), scatter(b, SET["impact"], 3, .2, (.6, .9))), .6)
    w = hp(WHISPER, 400) * slow(0.03, 0, .35)
    bed("cafeteria", a + hum + w + drone(49, [1, 1.0595, 1.5], .25), b + hum + np.roll(w, SR * 11) + drone(49, [1, 1.0595, 1.5], .25))


def lecture_hall():  # empty seats: one hinge that keeps squealing, low breath, sudden sub hits
    a, b = stereo(lambda a, b: (scatter(a, SET["hinge"], 4, .22, (.5, .8)), scatter(b, SET["creak"], 6, .3, (.5, .9)),
                                scatter(a, [SUB], 2, .6, (1, 1)), scatter(b, [SUB], 1, .6, (1, 1))), .7)
    br = lp(WHISPER, 500) * slow(0.18, 0, .5)  # breathing at about 11 per minute
    d = drone(41.2, TRITONE, .4)
    bed("lecture_hall", a + d + br, b + d + np.roll(br, SR // 2))


def chem_lab():  # bubbling that is too slow, fume hood roar, alien whine that beats against itself
    hood = lp(WIND, 1500) * .3
    whine = drone(880, [1, 1.0297], .12, 0.002) * slow(0.04, 0, 1)
    a, b = stereo(lambda a, b: scatter(a, SET["scrape"], 3, .2, (.5, .7)), .6)
    bub = lp(BUBBLES, 1200) * .5
    bed("chem_lab", a + hood + bub + whine + drone(55, TRITONE, .3), b + hood + np.roll(bub, SR * 5) + whine + drone(55, TRITONE, .3))


def office_hallway():  # carpet hall: buzzing tube that flickers, door creaks, something drags past
    flick = (rng.random(int(DUR * 8)) > .93).repeat(SR // 8)[:N]  # random dropouts in the buzz
    flick = np.pad(flick, (0, N - len(flick))).astype(float)
    buzz = (np.sign(np.sin(2 * np.pi * 120 * t)) * .04 + np.sin(2 * np.pi * 240 * t) * .03) * (1 - flick)
    buzz = lp(buzz, 2500)
    a, b = stereo(lambda a, b: (scatter(a, SET["creak"], 5, .35, (.6, 1)), scatter(b, SET["scrape"], 3, .3, (.3, .45)),
                                scatter(a, SET["hinge"], 2, .2, (.6, .8))), .5)
    d = drone(46.2, TRITONE, .35)
    bed("office_hallway", a + d + buzz, b + d + buzz * .7)


def combat_hallway():  # pressure bed for fights: endless rising Shepard tone, pulse, metal hits
    pulse = np.sin(2 * np.pi * 45 * t) * (np.sin(2 * np.pi * 1.6 * t) > .7) * .5  # 96 BPM thrum
    pulse = lp(pulse, 120)
    a, b = stereo(lambda a, b: (scatter(a, SET["impact"], 6, .35, (.6, .8)), scatter(b, SET["scrape"], 5, .3, (.5, .8))), .5)
    sh = hp(SHEPARD, 80) * .35
    bed("combat_hallway", a + pulse + sh + drone(36.7, TRITONE, .3), b + pulse + np.roll(sh, SR // 4) + drone(36.7, TRITONE, .3))


def dean_boss():  # the Dean: everything at once, heartbeat that speeds up and slows, whispers both sides
    rate = slow(0.02, 1.0, 1.8)  # beats per second drift
    beat = np.zeros(N)
    pos = 0.0
    while pos < DUR - 1:
        i = int(pos * SR)
        for off, g in ((0, 1), (0.22, .6)):
            j = i + int(off * SR); n = int(.15 * SR)
            beat[j:j + n] += np.sin(2 * np.pi * 48 * np.arange(n) / SR) * np.exp(-np.arange(n) / SR * 25) * g
        pos += 1 / rate[i]
    a, b = stereo(lambda a, b: (scatter(a, SET["impact"], 4, .4, (.4, .6)), scatter(b, SET["scrape"], 4, .3, (.35, .5)),
                                scatter(a, [SUB], 3, .6, (1, 1))), .6)
    w = hp(WHISPER, 300) * .4
    sh = hp(SHEPARD, 60) * .25
    d = drone(30.9, TRITONE + [5.657], .55)
    bed("dean_boss", a + d + beat * .6 + w + sh, b + d + beat * .6 + np.roll(w, SR * 3) + np.roll(sh, SR))


for f in (atrium, cafeteria, lecture_hall, chem_lab, office_hallway, combat_hallway, dean_boss):
    f()
