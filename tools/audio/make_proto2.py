"""Composes the prototype's new horror sounds from the sfxwright recipe takes (takes/) and from
procedural synthesis here. All original; no model, no samples. Writes final/<name>.wav plus a sidecar."""
import os, json, wave
import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(11)


def read(name):
    with wave.open(os.path.join(HERE, 'takes', name)) as w:
        sr, ch, n = w.getframerate(), w.getnchannels(), w.getnframes()
        raw, sw = w.readframes(n), w.getsampwidth()
    if sw == 3:                                       # 24-bit PCM from the recipes
        b = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3).astype(np.int32)
        x = ((b[:, 0] | (b[:, 1] << 8) | (b[:, 2] << 16)) << 8 >> 8).astype(float) / 8388608.0
    else:
        x = np.frombuffer(raw, dtype='<i2').astype(float) / 32768.0
    x = x.reshape(-1, ch).mean(1)
    if sr != SR:
        x = np.interp(np.arange(int(len(x) * SR / sr)) * sr / SR, np.arange(len(x)), x)
    return x


def write(name, x, brief, peak=0.89, loop=False):
    x = np.asarray(x, float)
    if not loop:
        # one-shots: trim trailing silence (keep 0.1 s), fade in 5 ms and out 80 ms so the edges do not click
        a = np.abs(x if x.ndim == 1 else x.max(1)); thr = a.max() * 10 ** (-60 / 20)
        last = np.nonzero(a > thr)[0]
        x = x[:min(len(x), (last[-1] if len(last) else len(x)) + int(0.1 * SR))]
        fi, fo = int(0.005 * SR), min(int(0.08 * SR), len(x) // 4)
        x = x.copy(); x[:fi] *= np.linspace(0, 1, fi); x[-fo:] *= np.linspace(1, 0, fo)
    if x.ndim == 1:
        x = np.stack([x, x], 1)
    x = x - x.mean(0)
    x = x / max(1e-9, np.abs(x).max()) * peak
    p = os.path.join(HERE, 'final', name + '.wav')
    with wave.open(p, 'wb') as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())
    json.dump({'source': 'procedural', 'script': 'make_proto2.py', 'model': None, 'licence': 'original (Code & Sorcery Lab)',
               'brief': brief, 'seconds': round(len(x) / SR, 3)}, open(p + '.sfx.json', 'w'), indent=1)
    print(name, round(len(x) / SR, 2), 's')


def t(s):
    return np.arange(int(s * SR)) / SR


def lp(x, cut):
    a = np.broadcast_to(np.exp(-2 * np.pi * np.asarray(cut, float) / SR), x.shape)   # cut may move over time
    y = np.empty_like(x); acc = 0.0
    for i in range(len(x)):
        acc = (1 - a[i]) * x[i] + a[i] * acc; y[i] = acc
    return y


def bp(x, lo, hi):
    return lp(x, hi) - lp(x, lo)


def env(n, a, r):
    e = np.ones(n); na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    e[:na] = np.linspace(0, 1, na); e[-nr:] *= np.linspace(1, 0, nr)
    return e


def room(x, decay=0.35, mix=0.25):
    ir_t = t(decay * 3)
    ir = rng.normal(0, 1, len(ir_t)) * np.exp(-ir_t / decay * 3)
    ir = lp(ir, 3500)
    wet = np.convolve(x, ir)[:len(x) + len(ir_t)] * 0.05
    out = np.zeros(len(wet)); out[:len(x)] += x
    return out + wet * mix / max(1e-9, np.abs(wet).max()) * np.abs(x).max()


def saw(f, tt):
    ph = np.cumsum(np.broadcast_to(f, tt.shape)) / SR
    return 2 * (ph - np.floor(ph + 0.5))


def place(dst, src, at, gain=1.0):
    i = int(at * SR); n = min(len(src), len(dst) - i)
    if n > 0: dst[i:i + n] += src[:n] * gain


# knocks: 3 hits per variation with uneven gaps, hollow door body, a short room
hits = [read('knockhit_%d.wav' % k) for k in (1, 2, 3)]
for v in range(3):
    out = np.zeros(int(1.6 * SR))
    gaps = [0.0, 0.26 + 0.04 * v, 0.55 + 0.05 * v + rng.uniform(-0.02, 0.03)]
    for k, g in enumerate(gaps):
        h = hits[(k + v) % 3]
        body = lp(h, 400) * 2.2                                   # the hollow boom of the door panel
        place(out, h + body, g, 1.0 - 0.1 * k + rng.uniform(-0.05, 0.05))
    write('knock_%02d' % (v + 1), room(out, 0.4, 0.35)[:int(1.6 * SR)], 'three hard knocks on a hollow wood door')

# handle rattle: metal scrape chopped into jerks, plus the shaker
sc, sh = read('rattle_scrape.wav'), read('rattle_shake.wav')
n = max(len(sc), len(sh)); r = np.zeros(n); r[:len(sc)] += sc; r[:len(sh)] += sh * 0.8
gate = np.zeros(n)
for k in range(9):
    a = int((0.05 + k * 0.14 + rng.uniform(-0.02, 0.02)) * SR); gate[a:a + int(0.07 * SR)] = np.hanning(int(0.07 * SR))
write('door_rattle', room(r * gate, 0.3, 0.3), 'a locked door handle rattled hard')

# night vision on/off: plastic click + capacitor whine
click = read('nv_click.wav')
tt = t(0.9); f = 3000 + 9000 * (tt / 0.9) ** 0.6
whine = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(tt), 0.05, 0.3) * 0.25
on = np.zeros(len(tt)); place(on, click, 0.0, 1.0); on += whine
write('nv_on', on, 'camcorder night vision on')
tt = t(0.45); f = 11000 - 8000 * (tt / 0.45)
off = np.zeros(len(tt)); place(off, click, 0.0, 1.0); off += np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(tt), 0.005, 0.3) * 0.2
write('nv_off', off, 'camcorder night vision off')

# growl loop: a low voiced rasp (saw through moving formants) with wet noise; seamless 4 s loop
L = 4.0; tt = t(L)
f0 = 62 + 8 * np.sin(2 * np.pi * tt / L) + 5 * np.sin(2 * np.pi * 3 * tt / L)
voice = saw(f0, tt) + 0.5 * saw(f0 * 1.007, tt)
rasp = rng.normal(0, 1, len(tt)) * (0.5 + 0.5 * np.sin(2 * np.pi * f0 * tt))
src = voice * 0.6 + rasp * 0.35
form = np.zeros(len(tt))
for lo, hi, g in [(180, 420, 1.0), (500, 900, 0.7), (1800, 2600, 0.25)]:
    form += bp(src, lo, hi) * g
amp = 0.55 + 0.45 * np.sin(2 * np.pi * 2 * tt / L) ** 2
growl = form * amp
fade = int(0.25 * SR)                                              # crossfade the ends so the loop is seamless
growl[:fade] = growl[:fade] * np.linspace(0, 1, fade) + growl[-fade:] * np.linspace(1, 0, fade)
write('enemy_growl', growl[:len(tt) - fade], 'low possessed growl loop', loop=True)

# alien scream: pitch rising then falling, formant sweep, distortion, short room
tt = t(2.2)
f0 = 380 + 520 * np.sin(np.pi * np.clip(tt / 1.8, 0, 1)) ** 0.6 + 40 * np.sin(2 * np.pi * 7 * tt)
s = saw(f0, tt) + saw(f0 * 1.5, tt) * 0.5 + rng.normal(0, 0.4, len(tt))
s = bp(s, 900 + 1200 * tt / 2.2, 4200) + bp(s, 2600, 5200) * 0.6
s = np.tanh(s * 3.0) * env(len(tt), 0.03, 0.5)
write('alien_scream', room(s, 0.5, 0.4), 'inhuman alien scream')

# heavy breathing loop: inhale (rising noise band), exhale (falling, breathier), 2 cycles in 3.2 s
L = 3.2; br = np.zeros(int(L * SR))
for c in range(2):
    base = c * 1.6
    tin, tex = t(0.55), t(0.75)
    inh = bp(rng.normal(0, 1, len(tin)), 700, 2400) * np.sin(np.pi * tin / 0.55) ** 1.5 * 0.7
    exh = bp(rng.normal(0, 1, len(tex)), 300, 1600) * np.sin(np.pi * tex / 0.75) ** 1.2
    exh += np.sin(2 * np.pi * 110 * tex) * np.sin(np.pi * tex / 0.75) ** 2 * 0.08      # a little voice in the exhale
    place(br, inh, base + 0.05); place(br, exh, base + 0.68)
write('player_breath', br, 'heavy scared breathing loop', loop=True)

# chase loop: 140 bpm, 16 beats = 6.857 s; pulsing bass on 8ths, off-beat ticks, a stab every bar
bpm = 140; beat = 60 / bpm; L = 16 * beat; ch = np.zeros(int(L * SR))
for k in range(32):
    nt = t(beat / 2)
    f = [41.2, 41.2, 43.65, 41.2][(k // 8) % 4]
    p = (saw(f, nt) + saw(f * 2.01, nt) * 0.4) * np.exp(-nt * 9)
    place(ch, lp(p, 600) * 0.9, k * beat / 2)
    tick = bp(rng.normal(0, 1, int(0.03 * SR)), 6000, 12000) * np.exp(-t(0.03) * 120)
    place(ch, tick * (0.5 if k % 2 else 0.2), k * beat / 2 + beat / 4)
for bar in range(4):
    nt = t(beat * 1.5)
    stab = (saw(164.8, nt) + saw(174.6, nt) + saw(246.9, nt)) * np.exp(-nt * 4) * 0.25
    place(ch, lp(stab, 2500), bar * 4 * beat)
write('chase_loop', ch, 'fast chase bed 140 bpm loop', loop=True)

# braam: detuned low brass with an opening filter and a sub, long tail
tt = t(5.0)
b = sum(saw(f, tt) for f in [43.65, 43.9, 87.3, 87.8, 65.4, 130.8 * 1.003])
cut = 180 + 1400 * np.exp(-tt * 1.2) * (1 - np.exp(-tt * 30))
y = np.zeros(len(tt)); a = 0.0; out = np.empty(len(tt))
for i in range(len(tt)):                                        # a filter whose cutoff moves
    k = np.exp(-2 * np.pi * cut[i] / SR); a = (1 - k) * b[i] + k * a; out[i] = a
out = np.tanh(out * 1.8) * env(len(tt), 0.01, 2.5)
out += np.sin(2 * np.pi * 43.65 * tt) * np.exp(-tt * 0.8) * 0.8
write('trailer_braam', room(out, 0.9, 0.35), 'deep brassy trailer hit')

# riser and sub boom from the recipes, tidied; the swell is the whoosh reversed with a hard stop
write('trailer_riser', read('riser.wav'), '8 s tension riser')
sub = read('subdrop.wav'); tt = t(len(sub) / SR)
write('trailer_sub', sub + np.sin(2 * np.pi * 32 * tt) * np.exp(-tt * 1.3) * 0.6, 'sub boom')
w = read('whoosh.wav')[::-1]
w *= np.linspace(0.2, 1, len(w)) ** 2
write('trailer_swell', w, 'reverse swell into a cut')
