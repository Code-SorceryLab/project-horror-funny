"""Original synth sounds for the prototype: the Code & Sorcery Lab logo sting, a heartbeat loop,
tape static, a camcorder REC beep and a low hum. Run: python3 make_proto_sounds.py <out sfx dir>"""
import sys, os, wave
import numpy as np

SR = 44100
OUT = sys.argv[1]
rng = np.random.default_rng(3)


def write(name, x):
    x = np.asarray(x, float)
    x = x / max(1e-9, np.abs(x).max()) * 0.89
    if x.ndim == 1:
        x = np.stack([x, x], 1)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def t(sec):
    return np.arange(int(sec * SR)) / SR


def env(n, a, r, sus=1.0):
    e = np.ones(n) * sus
    na, nr = int(a * SR), int(r * SR)
    e[:na] = np.linspace(0, 1, na)
    if nr:
        e[-nr:] *= np.linspace(1, 0, nr)
    return e


def saw(f, tt, detune=0.0):
    ph = (f * (1 + detune)) * tt
    return 2 * (ph - np.floor(ph + 0.5))


def lowpass(x, cut):
    a = np.exp(-2 * np.pi * cut / SR)
    y = np.zeros_like(x); acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc; y[i] = acc
    return y


def echo(x, delay=0.28, fb=0.38, n=4):
    out = np.copy(x); d = int(delay * SR)
    for k in range(1, n + 1):
        out[d * k:] += x[:len(x) - d * k] * fb ** k
    return out


def logo_sting():
    """About 7 s: a held pad swells (the emblem draws in), 4 notes x 3 (the wordmark changes colour on
    each note; the last pass ends higher), 3 low hits, then a detuned drone that sours at the end."""
    total = 7.5
    out = np.zeros(int(total * SR))
    tt = t(2.2)
    pad = (saw(110, tt) + saw(110, tt, 0.006) + saw(165, tt, -0.004)) * env(len(tt), 1.4, 0.6)
    pad += np.sin(2 * np.pi * 5.5 * tt) * 0.15 * saw(220, tt)            # warble
    out[:len(tt)] += lowpass(pad, 900) * 0.5
    notes = [[440, 554, 659, 554], [440, 554, 659, 554], [440, 554, 740, 880]]
    start = 1.9; step = 0.24
    for p, seq in enumerate(notes):
        for k, f in enumerate(seq):
            n0 = int((start + (p * 4 + k) * step) * SR)
            nt = t(0.32)
            s = (saw(f, nt) * 0.6 + np.sin(2 * np.pi * f * 2 * nt) * 0.3) * env(len(nt), 0.005, 0.25, 1.0) * np.exp(-nt * 5)
            out[n0:n0 + len(nt)] += lowpass(s, 2600) * 0.45
    for k in range(3):                                                    # 3 low hits
        n0 = int((start + 12 * step + k * 0.26) * SR)
        nt = t(0.5)
        kick = np.sin(2 * np.pi * (55 + 90 * np.exp(-nt * 25)) * nt) * np.exp(-nt * 7)
        out[n0:n0 + len(nt)] += kick * 0.9
    n0 = int((start + 12 * step + 0.6) * SR)
    nt = t(total - start - 12 * step - 0.6)
    drone = (saw(55, nt) + saw(58.3, nt) + saw(82.4, nt, 0.01)) * env(len(nt), 0.2, 1.4)
    out[n0:n0 + len(nt)] += lowpass(drone, 500) * 0.5
    out += rng.normal(0, 0.01, len(out))                                  # tape hiss
    return echo(out, 0.21, 0.3, 3)


def heartbeat():
    out = np.zeros(int(0.9 * SR))
    for off, amp in [(0.0, 1.0), (0.24, 0.7)]:
        nt = t(0.18)
        b = np.sin(2 * np.pi * (48 + 30 * np.exp(-nt * 30)) * nt) * np.exp(-nt * 22) * amp
        n0 = int(off * SR); out[n0:n0 + len(nt)] += b
    return out


def static():
    x = rng.normal(0, 1, int(2.0 * SR))
    x = x - lowpass(x, 300)                       # thin, hissy tape snow
    x *= 0.6 + 0.4 * (rng.random(len(x) // 2205 + 1).repeat(2205)[:len(x)] > 0.15)
    return x


def rec_beep():
    nt = t(0.12)
    return np.sin(2 * np.pi * 2200 * nt) * env(len(nt), 0.002, 0.02)


def hum():
    nt = t(4.0)
    return (np.sin(2 * np.pi * 60 * nt) + 0.4 * np.sin(2 * np.pi * 120 * nt) + 0.2 * np.sin(2 * np.pi * 180 * nt)) * 0.5


os.makedirs(OUT, exist_ok=True)
write('logo_sting', logo_sting())
write('heartbeat', heartbeat())
write('tape_static', static())
write('rec_beep', rec_beep())
write('fluoro_hum', hum())
print('ok')
