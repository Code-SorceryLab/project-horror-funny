"""The prototype's score: original 1980s analog-synth horror cues (in the general style of low-budget VHS horror,
no melody or sound taken from any film or game), plus harsh jump-scare stingers.
All synthesis is here: band-limited saws (polyBLEP), FM bells, noise, filters, a generated room, tape wow and hiss.
Run: python3 make_score.py <out dir>    Writes mus_title, mus_explore, mus_dark, mus_chase (loops) and sting_* (one-shots)."""
import os, sys, wave
import numpy as np
from scipy import signal

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else '.'
rng = np.random.default_rng(1987)


# ---------------- building blocks ----------------

def t_(sec):
    return np.arange(int(sec * SR)) / SR


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def saw(freq, n, phase0=0.0):
    """Band-limited sawtooth (polyBLEP). freq: scalar or per-sample array."""
    f = np.broadcast_to(np.asarray(freq, float), (n,))
    dt = f / SR
    ph = (phase0 + np.cumsum(dt)) % 1.0
    y = 2 * ph - 1
    m = ph < dt                                     # just after the wrap
    tt = ph[m] / dt[m]; y[m] -= tt + tt - tt * tt - 1
    m = ph > 1 - dt                                 # just before the wrap
    tt = (ph[m] - 1) / dt[m]; y[m] -= tt * tt + tt + tt + 1
    return y


def sqr(freq, n, width=0.5):
    f = np.broadcast_to(np.asarray(freq, float), (n,))
    return saw(f, n) - saw(f, n, width)


def fm_bell(freq, sec, ratio=3.5, index=4.0, decay=2.2):
    tt = t_(sec)
    env = np.exp(-tt * decay)
    mod = np.sin(2 * np.pi * freq * ratio * tt) * index * np.exp(-tt * decay * 1.5)
    return np.sin(2 * np.pi * freq * tt + mod) * env


def lp(x, cut, q=0.707):
    b, a = signal.butter(2, min(cut, SR * 0.45) / (SR / 2), 'low')
    return signal.lfilter(b, a, x)


def hp(x, cut):
    b, a = signal.butter(2, cut / (SR / 2), 'high')
    return signal.lfilter(b, a, x)


def bp(x, lo, hi):
    b, a = signal.butter(2, [lo / (SR / 2), min(hi, SR * 0.45) / (SR / 2)], 'band')
    return signal.lfilter(b, a, x)


def sweep_lp(x, cuts, block=1024):
    """A low-pass whose cutoff follows `cuts` (one value per sample), filtered block by block with carried state."""
    y = np.zeros_like(x); zi = np.zeros(2)
    for s in range(0, len(x), block):
        c = float(np.mean(cuts[s:s + block]))
        b, a = signal.butter(2, min(max(c, 30.0), SR * 0.45) / (SR / 2), 'low')
        if s == 0: zi = signal.lfilter_zi(b, a) * x[0]
        y[s:s + block], zi = signal.lfilter(b, a, x[s:s + block], zi=zi)
    return y


def env_adsr(n, a, d, s, r):
    e = np.full(n, s, float)
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = max(na, 1); e[:na] = np.linspace(0, 1, na)
    if nd: e[na:na + nd] = np.linspace(1, s, len(e[na:na + nd]))
    if nr: e[-nr:] *= np.linspace(1, 0, nr)
    return e


def room(seconds=2.8, bright=5000.0):
    tt = t_(seconds)
    ir = np.stack([rng.normal(0, 1, len(tt)), rng.normal(0, 1, len(tt))], 1) * np.exp(-tt * 6.9 / seconds)[:, None]
    ir[:, 0] = lp(ir[:, 0], bright); ir[:, 1] = lp(ir[:, 1], bright)
    return ir / np.abs(ir).sum(0) * 6


def reverb(x, wet=0.3, seconds=2.8):
    ir = room(seconds)
    st = x if x.ndim == 2 else np.stack([x, x], 1)
    out = np.zeros_like(st)
    for c in range(2):
        out[:, c] = signal.fftconvolve(st[:, c], ir[:, c])[:len(st)]
    return st * (1 - wet) + out * wet


def pan(x, p):
    p = (p + 1) / 2
    return np.stack([x * np.cos(p * np.pi / 2), x * np.sin(p * np.pi / 2)], 1)


def tape(st, wow=0.0025, flutter=0.0004, hiss=0.004, drive=1.4):
    """VHS: slow pitch wow and fast flutter (a moving read head), hiss, soft saturation."""
    n = len(st); tt = np.arange(n) / SR
    d = wow * SR * (0.5 + 0.5 * np.sin(2 * np.pi * 0.31 * tt + 1.3)) + flutter * SR * np.sin(2 * np.pi * 6.1 * tt)
    idx = np.clip(np.arange(n) - d, 0, n - 1)
    out = np.stack([np.interp(idx, np.arange(n), st[:, c]) for c in range(2)], 1)
    h = hp(rng.normal(0, 1, n), 3000) * hiss
    out += np.stack([h, np.roll(h, 37)], 1)
    return np.tanh(out * drive) / np.tanh(drive)


def place(dst, src, at):
    i = int(at * SR); n = min(len(src), len(dst) - i)
    if n > 0: dst[i:i + n] += src[:n]


def loop_seam(st, fade=1.5):
    """Make a seamless loop: crossfade the tail into the head."""
    n = int(fade * SR)
    head, tail = st[:n].copy(), st[-n:].copy()
    w = np.linspace(0, 1, n)[:, None]
    st[:n] = head * w + tail * (1 - w)
    return st[:-n]


def write(name, st, peak_db=-1.0, loop=False):
    st = np.asarray(st, float)
    if st.ndim == 1: st = np.stack([st, st], 1)
    st = st - st.mean(0)
    st = st / max(1e-9, np.abs(st).max()) * 10 ** (peak_db / 20)
    if not loop:
        fo = min(int(0.05 * SR), len(st) // 4)
        st[-fo:] *= np.linspace(1, 0, fo)[:, None]
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(st, -1, 1) * 32767).astype('<i2').tobytes())
    print(name, round(len(st) / SR, 2), 's')


# ---------------- voices ----------------

def pad(notes, sec, cut=900, detune=0.007, attack=1.5, release=2.0):
    n = int(sec * SR); out = np.zeros(n)
    for k, m in enumerate(notes):
        f = midi(m)
        v = saw(f * (1 - detune), n) + saw(f * (1 + detune), n, 0.31) + 0.5 * saw(f * 0.5, n, 0.6)
        out += v
    lfo = cut * (0.75 + 0.25 * np.sin(2 * np.pi * 0.08 * np.arange(n) / SR))
    return sweep_lp(out / len(notes), lfo) * env_adsr(n, attack, 0.5, 0.9, release)


def bass_note(m, sec, cut=420, glide_from=None):
    n = int(sec * SR); f = np.full(n, midi(m))
    if glide_from is not None:
        g = min(n, int(0.04 * SR)); f[:g] = np.linspace(midi(glide_from), midi(m), g)
    v = saw(f, n) * 0.7 + sqr(f * 0.5, n) * 0.5
    e = env_adsr(n, 0.004, 0.12, 0.55, 0.05)
    fl = cut + 1800 * np.exp(-np.arange(n) / SR * 14)
    return sweep_lp(v, fl, 256) * e


def kick(sec=0.4):
    tt = t_(sec)
    return np.sin(2 * np.pi * (45 + 110 * np.exp(-tt * 28)) * tt) * np.exp(-tt * 9) + np.tanh(rng.normal(0, 1, len(tt)) * np.exp(-tt * 90) * 0.4)


def snare(sec=0.3):
    tt = t_(sec)
    n = bp(rng.normal(0, 1, len(tt)), 1500, 7000) * np.exp(-tt * 18)
    body = np.sin(2 * np.pi * 190 * tt) * np.exp(-tt * 30) * 0.6
    return reverb(n + body, 0.35, 1.2)[:, 0]


def screech(sec, f0=1800, f1=2600, cluster=(0, 0.6, 1.1, 1.9)):
    """A violin-section screech made from detuned, vibrating saws (the classic horror string stab)."""
    n = int(sec * SR); tt = np.arange(n) / SR
    out = np.zeros(n)
    for k, c in enumerate(cluster):
        f = (f0 + (f1 - f0) * (tt / sec)) * 2 ** (c / 12) * (1 + 0.012 * np.sin(2 * np.pi * (6.5 + k) * tt + k))
        out += saw(f, n)
    out = hp(out, 900)
    return np.tanh(out * 1.6)


# ---------------- cues ----------------

def mus_title():
    """Title: 72 bpm, D phrygian-ish. A drone, a slow detuned pad, a pulsing bass and a music-box line that goes wrong."""
    bpm = 72; beat = 60 / bpm; bars = 16; L = bars * 4 * beat
    n = int(L * SR); st = np.zeros((n, 2))
    drone = lp(saw(midi(26), n) + saw(midi(26) * 1.004, n, 0.4) + saw(midi(33), n, 0.2) * 0.6, 220)
    st += pan(drone * 0.35, 0)
    chords = [[50, 53, 57], [48, 51, 55, 58], [50, 53, 56], [49, 52, 56, 58]]      # Dm, Cm7 over D, Ddim(b5), C#dim7 (a slide down)
    for b in range(0, bars, 4):
        c = chords[(b // 4) % 4]
        p = pad(c, 4 * 4 * beat + 2.0, cut=700 + 200 * ((b // 4) % 2))
        place(st, pan(p * 0.32, -0.3), b * 4 * beat)
        place(st, pan(p * 0.22, 0.4), b * 4 * beat + 0.03)
    seq = [38, 38, 41, 38, 37, 38, 44, 38]                                            # bass: D D F D C# D G# D (the tritone)
    for k in range(bars * 4):
        m = seq[k % len(seq)]
        place(st, pan(bass_note(m, beat * 0.9, 300) * 0.5, 0), k * beat)
    mel = [(0, 81), (2, 82), (3, 81), (4, 77), (6, 76), (8, 81), (10, 82), (11, 84), (12, 85), (14, 81),
           (16, 81), (18, 82), (19, 81), (20, 77), (22, 76), (24, 74), (26, 73), (27, 74), (28, 70), (30, 69)]
    for bar in (4, 12):
        for pos, m in mel:
            at = (bar * 4 + pos) * beat
            if at < L:
                detune = 1.0 + (0.015 if bar == 12 else 0.0) * rng.uniform(-1, 1)        # the second time it is out of tune
                place(st, pan(fm_bell(midi(m) * detune, 2.5, 3.5, 3.0, 1.6) * 0.18, 0.3 * np.sin(pos)), at)
    for bar in (7, 15):                                                              # reversed swells into the sections
        sw = reverb(hp(rng.normal(0, 1, int(2 * beat * 4 * SR)), 400) * np.linspace(0, 1, int(2 * beat * 4 * SR)) ** 3 * 0.12, 0.5)
        place(st, sw, (bar - 1) * 4 * beat)
    st = reverb(st, 0.28, 3.2)
    return tape(loop_seam(st, 2.0), wow=0.004)


def mus_explore():
    """Exploring: a near-constant mains hum, a breathing low pad, far-off metal, and a thin whine that comes and goes."""
    L = 96.0; n = int(L * SR); tt = np.arange(n) / SR
    st = np.zeros((n, 2))
    hum = np.sin(2 * np.pi * 60 * tt) + 0.5 * np.sin(2 * np.pi * 120 * tt) + 0.3 * np.sin(2 * np.pi * 180 * tt) + 0.15 * np.sign(np.sin(2 * np.pi * 60 * tt))
    st += pan(lp(hum, 600) * 0.10 * (0.8 + 0.2 * np.sin(2 * np.pi * 0.05 * tt)), -0.2)
    chords = [[38, 45, 53], [34, 45, 52], [38, 43, 50, 56], [33, 40, 49, 52]]
    seg = L / len(chords)
    for k, c in enumerate(chords):
        p = pad(c, seg + 4.0, cut=380, attack=4.0, release=4.0)
        place(st, pan(p * 0.45, 0.2 * (-1) ** k), k * seg)
    for k in range(9):                                                               # distant metal: struck pipes and girders
        at = rng.uniform(2, L - 6); f = rng.uniform(90, 300)
        hit = (fm_bell(f, 5.0, 1.41, 6.0, 0.9) + fm_bell(f * 2.76, 5.0, 1.0, 2.0, 1.3) * 0.4) * 0.12
        place(st, reverb(pan(hit, rng.uniform(-0.8, 0.8)), 0.7, 4.0), at)
    for at in (20.0, 61.0):                                                          # a high whine rises and fades
        sec = 12.0; w = np.sin(2 * np.pi * np.cumsum(3100 + 400 * np.sin(np.linspace(0, 6, int(sec * SR)))) / SR)
        w *= np.sin(np.linspace(0, np.pi, len(w))) ** 2 * 0.025
        place(st, pan(w, 0.6), at)
    for k in range(6):                                                               # thumps from another floor
        at = rng.uniform(5, L - 2)
        place(st, pan(lp(kick(0.6), 120) * 0.25, rng.uniform(-0.5, 0.5)), at)
    st = reverb(st, 0.35, 4.0)
    return tape(loop_seam(st, 3.0), wow=0.003, hiss=0.006)


def mus_dark():
    """The dark lecture hall: a sub drone, a slow heartbeat, breath-like noise and a choir-like cluster far away."""
    L = 64.0; n = int(L * SR); tt = np.arange(n) / SR
    st = np.zeros((n, 2))
    sub = np.sin(2 * np.pi * 36.7 * tt) * 0.5 + np.sin(2 * np.pi * 36.9 * tt) * 0.5
    st += pan(sub * 0.3, 0)
    for k in range(int(L / 1.25)):                                                   # heartbeat, 48 bpm
        hb = lp(kick(0.35), 90) * 0.55
        place(st, pan(hb, 0), k * 1.25); place(st, pan(hb * 0.6, 0), k * 1.25 + 0.28)
    breath = bp(rng.normal(0, 1, n), 300, 1500) * (0.5 + 0.5 * np.sin(2 * np.pi * tt / 4.2)) ** 3 * 0.06
    st += pan(breath, -0.4)
    choir = np.zeros(n)
    for c in (62, 63, 66, 67):                                                       # a close cluster: it never settles
        f = midi(c) * (1 + 0.004 * np.sin(2 * np.pi * 0.13 * tt + c))
        v = bp(saw(f, n), 400, 1800)
        choir += v
    choir *= (0.5 + 0.5 * np.sin(2 * np.pi * tt / 16.0 - 1.6)) ** 2 * 0.06
    st += pan(choir, 0.5)
    st = reverb(st, 0.45, 5.0)
    return tape(loop_seam(st, 3.0), wow=0.005, hiss=0.007)


def mus_chase():
    """The chase: 150 bpm, a sixteenth-note bass, kick and snare, brass stabs on clusters, a screeching string that climbs."""
    bpm = 150; beat = 60 / bpm; bars = 16; L = bars * 4 * beat
    n = int(L * SR); st = np.zeros((n, 2))
    roots = [38, 38, 39, 38, 38, 38, 44, 43]
    for k in range(bars * 16):
        bar = k // 16
        r = roots[bar % len(roots)]
        m = r + (12 if k % 4 == 2 else 0) + (1 if k % 16 in (13, 14) else 0)
        place(st, pan(bass_note(m, beat / 4 * 0.85, 500) * 0.55, 0), k * beat / 4)
    for k in range(bars * 4):
        place(st, pan(kick() * 0.8, 0), k * beat)
        if k % 2 == 1: place(st, pan(snare() * 0.5, 0.1), k * beat)
        hat = hp(rng.normal(0, 1, int(0.05 * SR)), 7000) * np.exp(-t_(0.05) * 80) * 0.18
        place(st, pan(hat, 0.4), k * beat + beat / 2)
    for bar in range(0, bars, 2):                                                    # stabs: two clusters a tone apart
        for c, off in (([50, 51, 56, 57], 0.0), ([52, 53, 58], 2.5)):
            nn = int(beat * 1.2 * SR); v = sum(saw(midi(m), nn) for m in c) / len(c)
            v = lp(v, 2600) * np.exp(-t_(beat * 1.2) * 4)
            place(st, pan(np.tanh(v * 2) * 0.35, -0.3), (bar * 4 + off) * beat)
    scr = screech(L, 1400, 2900) * np.linspace(0.04, 0.16, n)
    st += pan(scr, 0.35)
    st = reverb(st, 0.18, 1.6)
    return tape(loop_seam(st, 0.5), wow=0.0015, drive=1.8)


# ---------------- stingers ----------------

def sting_scare(seed, sec=2.2):
    """A jump-scare hit: silence-cutting screech cluster + distorted noise slam + sub drop + metal scrape. Loud on purpose."""
    r = np.random.default_rng(seed)
    n = int(sec * SR); tt = np.arange(n) / SR; st = np.zeros((n, 2))
    sc = screech(sec, r.uniform(1500, 2400), r.uniform(700, 1100), cluster=(0, 0.5, 1.0, 1.6, 6.1)) * np.exp(-tt * 1.6)
    st += pan(sc * 0.9, -0.2) + pan(np.roll(sc, 80) * 0.9, 0.2)
    slam = np.tanh(hp(r.normal(0, 1, n), 200) * 4) * np.exp(-tt * 9)
    st += pan(slam * 0.7, 0)
    sub = np.sin(2 * np.pi * (38 + 70 * np.exp(-tt * 6)) * tt) * np.exp(-tt * 2.2)
    st += pan(np.tanh(sub * 2.5) * 0.9, 0)
    scrape = bp(r.normal(0, 1, n) * (1 + np.sin(2 * np.pi * r.uniform(40, 70) * tt)), 2500, 6000) * np.exp(-tt * 3) * 0.5
    st += pan(scrape, 0.5)
    st = reverb(st, 0.25, 2.0)
    return np.tanh(st * 2.2)


def sting_tape_tear(sec=1.2):
    """The tape tears: a pitch-dropping blast of noise and hum, then a dead stop."""
    n = int(sec * SR); tt = np.arange(n) / SR
    f = 400 * np.exp(-tt * 3)
    v = saw(f, n) + saw(f * 1.5, n) + rng.normal(0, 1, n) * 0.8
    v = np.tanh(v * 3) * np.exp(-tt * 1.2)
    v[int(sec * 0.85 * SR):] *= 0.0
    return pan(v, 0)


def sting_whoosh_hit(sec=1.6):
    """A reversed swell that slams into a hit (for a cut to a face)."""
    pre = int(0.7 * SR)
    sw = hp(rng.normal(0, 1, pre), 600) * np.linspace(0, 1, pre) ** 4
    hit = sting_scare(7, sec - 0.7)[:, 0]
    return np.concatenate([sw * 0.6, hit])


def main():
    os.makedirs(OUT, exist_ok=True)
    write('mus_title', mus_title(), -1.5, loop=True)   # the game ships these 4 as .mp3 (ffmpeg -c:a libmp3lame -b:a 192k)
    write('mus_explore', mus_explore(), -3.0, loop=True)
    write('mus_dark', mus_dark(), -3.0, loop=True)
    write('mus_chase', mus_chase(), -1.0, loop=True)
    for k in range(3):
        write('sting_scare_%02d' % (k + 1), sting_scare(11 + k), -0.3)
    write('sting_tape_tear', sting_tape_tear(), -0.5)
    write('sting_whoosh_hit', sting_whoosh_hit(), -0.3)


main()
