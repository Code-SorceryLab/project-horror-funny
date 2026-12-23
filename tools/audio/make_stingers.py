"""Stylized courtroom-drama stingers with a horror tint, for Horror Funny. All sounds original.
Run: python3 make_stingers.py -> stingers/*.wav (44.1 kHz stereo)."""
import os
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter, fftconvolve, resample_poly

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "stingers")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(77)


def T(sec): return np.arange(int(sec * SR)) / SR
def lp(x, f, o=2): return lfilter(*butter(o, min(f, SR / 2.1) / (SR / 2)), x)
def hp(x, f, o=2): return lfilter(*butter(o, f / (SR / 2), "high"), x)
def bp(x, a, b): return lfilter(*butter(2, [a / (SR / 2), b / (SR / 2)], "band"), x)
def hz(semis_from_a4): return 440 * 2 ** (semis_from_a4 / 12)


def mix(*parts):
    """parts: (signal, start_sec, gain). Returns one buffer long enough for all."""
    n = max(int(s * SR) + len(x) for x, s, g in parts)
    out = np.zeros(n)
    for x, s, g in parts:
        i = int(s * SR); out[i:i + len(x)] += x * g
    return out


def saw(f, tt, detune=(-.008, -.003, 0, .004, .009)):
    return sum(2 * ((f * (1 + d) * tt + rng.random()) % 1) - 1 for d in detune) / len(detune)


def brass_stab(notes, dur=0.9, bright=1.0):
    """Orchestral brass hit: saw stack, filter that snaps open then closes, fast attack, short swell."""
    tt = T(dur)
    x = sum(saw(f, tt) for f in notes) / len(notes)
    cut = 400 + 5000 * bright * np.exp(-tt * 7)  # filter sweep done in blocks
    y = np.zeros_like(x); blk = 256
    for i in range(0, len(x), blk):
        b, a = butter(2, min(cut[i], SR / 2.2) / (SR / 2))
        y[i:i + blk] = lfilter(b, a, x[max(0, i - 2048):i + blk])[-len(x[i:i + blk]):]
    env = np.minimum(1, tt / 0.006) * np.exp(-tt * 2.2)
    return y * env


def timpani(f=65, dur=2.0, hard=1.0):
    tt = T(dur)
    modes = [(1, 1), (1.5, .6), (1.99, .4), (2.44, .25), (2.9, .15)]  # membrane-ish ratios
    x = sum(a * np.sin(2 * np.pi * f * r * tt * (1 + .03 * np.exp(-tt * 20))) * np.exp(-tt * (2 + 1.5 * r)) for r, a in modes)
    x += lp(rng.standard_normal(len(tt)), 900) * np.exp(-tt * 40) * .6 * hard
    return x


def crash(dur=2.5, swell=False):
    tt = T(dur)
    n = hp(rng.standard_normal(len(tt)), 3000)
    ring = np.sin(2 * np.pi * 3300 * tt) * np.sin(2 * np.pi * 5170 * tt)  # metallic shimmer
    x = n * (0.8 + 0.4 * ring)
    env = (tt / dur) ** 2.5 if swell else np.exp(-tt * 1.6) * np.minimum(1, tt / 0.002)
    return x * env


def bell(f, dur=2.0):
    tt = T(dur)
    parts = [(1, 1, 1.2), (2.76, .5, 2.5), (5.4, .3, 4), (8.93, .2, 6), (0.5, .3, 1.5)]
    return sum(a * np.sin(2 * np.pi * f * r * tt) * np.exp(-tt * d) for r, a, d in parts) * np.minimum(1, tt / 0.001)


def swoosh(dur=0.35, up=True, lo=400, hi=9000):
    tt = T(dur); n = rng.standard_normal(len(tt)); y = np.zeros_like(n); blk = 256
    for i in range(0, len(n), blk):
        k = i / len(n); k = k if up else 1 - k
        c = lo * (hi / lo) ** (k ** 1.5)
        y[i:i + blk] = bp(n[max(0, i - 2048):i + blk], c * .7, min(c * 1.4, SR / 2.2))[-len(n[i:i + blk]):]
    env = np.sin(np.pi * np.clip(tt / dur, 0, 1)) ** (0.5 if up else 2)
    return y * env


def sub_boom(dur=1.2, f0=80, f1=32):
    tt = T(dur)
    return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-tt * 8)) / SR) * np.exp(-tt * 3)


def blip(f, dur=0.045, wave="sq"):
    tt = T(dur)
    ph = f * tt
    x = np.sign(np.sin(2 * np.pi * ph)) * .5 if wave == "sq" else 2 * np.abs(2 * (ph % 1) - 1) - 1
    return lp(x, 4500) * np.minimum(1, tt / .002) * np.minimum(1, (dur - tt) / .008)


def warble(x, depth=0.004, rate=6):  # pitch wobble: alien / possessed
    n = np.arange(len(x)); d = depth * SR * np.sin(2 * np.pi * rate * n / SR)
    return np.interp(n + d, n, x)


def load_ir(name):
    sr, ir = wavfile.read(os.path.join(HERE, "stems", name))
    ir = ir.astype(float); ir = ir.mean(1) if ir.ndim > 1 else ir
    return ir / np.max(np.abs(ir))


PLATE, HALL = load_ir("plate_ir.wav"), load_ir("hall_ir.wav")


def save(name, x, wet=0.25, ir=PLATE, width=0.012):
    w = fftconvolve(x, ir) if wet else np.zeros(len(x))
    w *= np.max(np.abs(x)) / (np.max(np.abs(w)) + 1e-9)
    dry = np.pad(x, (0, len(w) - len(x)))
    L = dry + w * wet
    R = dry + np.roll(w, int(width * SR)) * wet  # offset reverb = width, dry stays centred (mono-safe)
    st = np.stack([L, R], 1)
    nz = np.where(np.abs(st).max(1) > 10 ** (-50 / 20) * np.abs(st).max())[0]  # cut the tail at -50 dB
    st = st[:nz[-1] + 1]
    fade = min(len(st) // 3, int(0.15 * SR)); st[-fade:] *= np.linspace(1, 0, fade)[:, None]
    st -= st.mean(0)
    st *= 0.89 / np.max(np.abs(st))  # -1 dBFS
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (st * 32767).astype(np.int16))
    print(f"{name:22s} {len(st) / SR:.2f}s")


if __name__ == "__main__":  # import this file for its tools without rendering the set
    # --- Dialogue ---------------------------------------------------------------
    save("text_blip_student", blip(hz(3)), 0)          # one per letter, play every 2-3 chars
    save("text_blip_prof", blip(hz(-9), wave="tri"), 0)
    save("text_blip_alien", warble(blip(hz(-2), 0.07), .0015, 40), 0)
    save("dialogue_next", mix((blip(hz(10), .03, "tri"), 0, .6), (blip(hz(15), .05, "tri"), .035, .5)), 0.1)

    # --- Accuse: the big "you are possessed!" moment ------------------------------
    Dm = [hz(-19), hz(-16), hz(-12), hz(-7)]  # D, F, A, D (low-mid)
    save("accuse_slam", mix((swoosh(.22, True, 600, 12000), 0, .35),
                           (brass_stab(Dm + [hz(-6)], 1.4), .2, 1.0),       # added Eb: a horror bite in the chord
                           (timpani(73, 2.2), .2, .9), (sub_boom(1.4), .2, .9),
                           (crash(2.2), .2, .35)), 0.35, HALL)

    # --- Realize: you spot the contradiction --------------------------------------
    save("realize_shing", mix((swoosh(.18, True, 2000, 14000), 0, .4),
                             (bell(hz(15), 1.6), .16, .5), (bell(hz(22), 1.6), .16, .35), (bell(hz(27), 1.2), .2, .25)), 0.4)

    # --- Present evidence / clue found --------------------------------------------
    save("evidence_present", mix((blip(hz(12), .06, "tri"), 0, .5), (bell(hz(19), 1.2), .06, .6), (bell(hz(26), 1.0), .06, .3),
                                (brass_stab([hz(-2), hz(2), hz(5)], .6, .6), .06, .35)), 0.3)

    # --- Wrong answer / take damage -----------------------------------------------
    save("damage_hit", mix((timpani(55, 1.2, 1.5), 0, 1), (sub_boom(.9, 120, 40), 0, 1),
                          (brass_stab([hz(-21), hz(-20), hz(-15)], .7, .8), 0, .7),   # minor 2nd cluster: hurts
                          (hp(rng.standard_normal(int(.25 * SR)), 1500) * np.exp(-T(.25) * 18), 0, .5)), 0.2)
    save("wrong_buzz", mix((warble(lp(saw(hz(-26), T(.6), (-.02, 0, .021)), 1800), .002, 9) * np.exp(-T(.6) * 2), 0, 1),
                          (sub_boom(.5, 70, 50), 0, .6)), 0.15)

    # --- Desk slam ------------------------------------------------------------------
    slam = lp(rng.standard_normal(int(.4 * SR)), 1200) * np.exp(-T(.4) * 25)
    save("desk_slam", mix((slam, 0, 1), (timpani(90, .6, 2), 0, .7), (sub_boom(.5, 110, 50), 0, .7), (slam * .4, .012, 1)), 0.3, HALL)

    # --- Tension: "dun dun DUN" with a sour last chord ----------------------------
    save("tension_sting", mix((brass_stab([hz(-19), hz(-7)], .5, .5), 0, .6), (timpani(73, .8), 0, .6),
                             (brass_stab([hz(-20), hz(-8)], .5, .5), .45, .7), (timpani(69, .8), .45, .7),
                             (brass_stab([hz(-19), hz(-16), hz(-13), hz(-7)], 2.2, .9), .9, 1.0),   # diminished: unresolved
                             (crash(1.0, swell=True), 0, .3), (crash(2.5), .9, .35), (sub_boom(2), .9, .9)), 0.35, HALL)

    # --- Alien reveal: the professor glows green ----------------------------------
    tt = T(2.5)
    rise = warble(sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 1.5 * (tt / 2.5) ** 2)) / SR) for f in (220, 233, 311)) / 3, .003, 7)
    save("alien_reveal", mix((rise * (tt / 2.5) ** 1.5, 0, .6), (crash(2.5, True), 0, .3),
                            (brass_stab([hz(-19), hz(-18), hz(-13)], 1.8), 2.5, 1), (timpani(62, 2), 2.5, .9),
                            (sub_boom(1.8, 90, 28), 2.5, 1), (warble(bell(hz(20), 2), .006, 5), 2.5, .4)), 0.4, HALL)

    # --- Breakdown: a possessed professor is freed / boss defeated ----------------
    gl = np.concatenate([bell(hz(31 - k), .25)[:int(.06 * SR)] for k in range(0, 24, 2)])  # falling glock run
    save("breakdown_freed", mix((gl, 0, .5), (swoosh(.6, False, 300, 10000), .1, .4),
                               (crash(3), .75, .6), (timpani(49, 2.5, 2), .75, 1), (sub_boom(2.0, 100, 25), .75, 1),
                               (brass_stab([hz(-24), hz(-12), hz(-5)], 2.5, 1.0), .75, .8),
                               (bell(hz(12), 3), 1.2, .3), (bell(hz(16), 3), 1.3, .25), (bell(hz(19), 3), 1.4, .25)), 0.45, HALL)

    # --- UI -------------------------------------------------------------------------
    save("menu_move", blip(hz(7), .03, "tri"), 0)
    save("menu_select", mix((blip(hz(12), .04), 0, .4), (bell(hz(19), .5), .02, .6)), 0.15)
    save("degree_get", mix((brass_stab([hz(-9), hz(-5), hz(-2)], .4, .7), 0, .5), (brass_stab([hz(-7), hz(-3), hz(0)], .4, .7), .15, .5),
                          (brass_stab([hz(-9), hz(-5), hz(-2), hz(3)], 1.5, 1), .3, .9), (bell(hz(15), 2), .3, .4),
                          (crash(2), .3, .3), (timpani(73, 1.5), .3, .6)), 0.35, HALL)
