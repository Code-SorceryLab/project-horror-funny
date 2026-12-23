"""Main menu theme for Horror Funny: classic survival-horror mood (slow lonely piano, cold strings, low hits).
Original melody and chords. Run: python3 make_menu.py -> horror_raw/menu_theme.wav (64 s, 16 bars at 60 BPM, D minor)."""
import os
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter, fftconvolve, resample_poly

SR, BPM, BARS = 44100, 60, 16
BEAT = 60 / BPM
N = int(SR * BEAT * 4 * BARS)
HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(21)


def hz(note):  # "D4" / "Bb2" / "F#3" -> Hz
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    s = names[note[0]] + (1 if "#" in note else -1 if "b" in note else 0)
    return 440 * 2 ** ((s + 12 * (int(note[-1]) + 1) - 69) / 12)


def lp(x, f): return lfilter(*butter(2, f / (SR / 2)), x)


def piano(f, dur, vel=1.0):
    """Felt-ish piano: slightly sharp partials (string stiffness), highs die first, soft hammer."""
    n = int(dur * SR); tt = np.arange(n) / SR
    out = np.zeros(n)
    for k in range(1, 9):
        fk = f * k * np.sqrt(1 + 0.0004 * k * k)
        if fk > SR / 2.2: break
        out += np.sin(2 * np.pi * fk * tt) * np.exp(-tt * (0.9 + 0.7 * k)) / k ** 1.3
    out += np.sin(2 * np.pi * f * 1.002 * tt) * np.exp(-tt * 0.7) * 0.4  # detuned second string: slow beating
    att = np.minimum(1, tt / 0.004)
    return lp(out * att, 2500 + 2500 * vel) * vel


def strings(f, dur):
    """Cold string pad: 5 detuned saws, slow swell, dark filter."""
    n = int(dur * SR); tt = np.arange(n) / SR
    out = sum(2 * ((f * (1 + d) * tt + rng.random()) % 1) - 1 for d in (-.006, -.003, 0, .003, .006))
    env = np.minimum(1, tt / (dur * 0.4)) * np.minimum(1, (dur - tt) / (dur * 0.3))
    return lp(out / 5, 900) * env


def hit(dur=3.0):  # distant low drum: falling sine and a noise thud
    n = int(dur * SR); tt = np.arange(n) / SR
    body = np.sin(2 * np.pi * np.cumsum(38 + 60 * np.exp(-tt * 18)) / SR) * np.exp(-tt * 2.2)
    return body + lp(rng.standard_normal(n), 300) * np.exp(-tt * 12) * 0.4


def add(buf, snd, at, g=1.0):
    idx = (int(at * SR) + np.arange(len(snd))) % N  # notes past the end ring into the start: clean loop
    np.add.at(buf, idx, snd * g)


# Harmony: one chord per bar. i - VI - iv - V, then i - bII (Phrygian dread) - iv - V.
CHORDS = [["D3", "F3", "A3"], ["Bb2", "D3", "F3"], ["G2", "Bb2", "D3"], ["A2", "C#3", "E3"],
          ["D3", "F3", "A3"], ["Eb3", "G3", "Bb3"], ["G2", "Bb2", "D3"], ["A2", "C#3", "E3"]]
# Melody (beat offset, note, length in beats) over 8 bars; played twice, second pass an octave up in places.
MEL = [(0, "A4", 2), (2, "F4", 1), (3, "E4", 1), (4, "D4", 3), (7, "E4", 1),
       (8, "F4", 2), (10, "G4", 1), (11, "F4", 1), (12, "E4", 3), (15, "C#4", 1),
       (16, "D4", 2), (18, "A4", 2), (20, "Bb4", 3), (23, "A4", 1),
       (24, "G4", 1.5), (25.5, "F4", 0.5), (26, "E4", 2), (28, "A3", 4)]

piano_L, piano_R = np.zeros(N), np.zeros(N)
pad, low = np.zeros(N), np.zeros(N)

for bar in range(BARS):
    t0 = bar * 4 * BEAT
    ch = CHORDS[bar % 8]
    pad_notes = ch if bar < 4 else ch + [ch[0][:-1] + str(int(ch[0][-1]) + 1)]  # pad thickens after the intro
    for nm in pad_notes:
        add(pad, strings(hz(nm), 4 * BEAT + 1.5), t0, 0.18)
    add(low, piano(hz(ch[0][:-1] + str(int(ch[0][-1]) - 1)), 5, 0.7), t0, 0.5)  # left-hand bass
    for i, nm in enumerate(ch):  # soft broken chord on beats 2-4
        add(piano_L, piano(hz(nm), 3, 0.35), t0 + BEAT * (1 + i), 0.25)
    if bar % 4 == 0 and bar:
        add(low, hit(), t0, 0.7)

for rep in range(2):
    if rep == 0: continue  # first 8 bars: chords only, the melody enters at bar 9
    for beat, nm, ln in MEL:
        at = (rep * 32 + beat) * BEAT + rng.uniform(0, 0.02)  # human timing
        v = 0.6 + 0.3 * rng.random()
        add(piano_R, piano(hz(nm), ln * BEAT + 2.5, v), at, 0.5)
        add(piano_R, piano(hz(nm) * 2, ln * BEAT + 1.5, v * .5), at, 0.08)  # faint octave shimmer

# Music box ghost: the melody's first phrase, far away, high and detuned, bars 5-8 (before the piano states it).
for beat, nm, ln in MEL[:5]:
    add(piano_L, piano(hz(nm) * 4 * 1.01, 1.5, 0.3), (16 + beat) * BEAT, 0.05)

tick = np.zeros(N)  # clock under it all, very quiet
for b in range(int(N / SR / BEAT)):
    n = int(0.01 * SR)
    add(tick, lp(rng.standard_normal(n), 4000) * np.exp(-np.arange(n) / SR * 600), b * BEAT, 0.03 if b % 2 else 0.02)

# Room: the hall IR from the stems, long and dark.
sr, ir = wavfile.read(os.path.join(HERE, "stems", "hall_ir.wav"))
ir = ir.astype(float); ir = ir.mean(1) if ir.ndim > 1 else ir
ir = resample_poly(ir, SR, sr) if sr != SR else ir
ir /= np.max(np.abs(ir))


def room(x, wet):
    w = fftconvolve(x, ir)
    tail = w[N:]; w = w[:N]
    w[:len(tail)] += tail[:N]  # wrap the reverb tail into the start so the loop point has no gap
    return x + w / (np.max(np.abs(w)) + 1e-9) * np.max(np.abs(x)) * wet


L = room(piano_L + pad + low + tick, 0.9) + room(piano_R, 0.7) * 0.6
R = room(piano_R + pad + low + tick, 0.9) + room(piano_L, 0.7) * 0.6
st = np.stack([L, R], 1)
st -= st.mean(0)
st *= 0.7 / np.max(np.abs(st))
os.makedirs(os.path.join(HERE, "horror_raw"), exist_ok=True)
wavfile.write(os.path.join(HERE, "horror_raw", "menu_theme.wav"), SR, (st * 32767).astype(np.int16))
print("menu_theme", N / SR, "s")
