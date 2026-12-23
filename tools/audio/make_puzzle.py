"""Puzzle sound effects and alternative dialogue text blips for Horror Funny. Reuses the stinger tools.
Run: python3 make_puzzle.py -> stingers/puzzle_*.wav, stingers/blip_*.wav, stingers/demo_blips_*.wav"""
import numpy as np
from scipy.io import wavfile
from make_stingers import (SR, T, lp, hp, bp, hz, mix, saw, brass_stab, timpani, crash, bell, swoosh,
                           sub_boom, blip, warble, save, HALL, OUT, rng)


def click(f=3000, dur=0.03, q=0.3):  # small mechanical tick
    tt = T(dur)
    return bp(rng.standard_normal(len(tt)), f * (1 - q), f * (1 + q)) * np.exp(-tt * 250)


def wood_knock(f=420, dur=0.25):  # marimba-like knock: hollow wood
    tt = T(dur)
    return (np.sin(2 * np.pi * f * tt) + .4 * np.sin(2 * np.pi * f * 3.9 * tt) * np.exp(-tt * 40)) * np.exp(-tt * 18)


def chime_run(semis, step=0.07, dur=1.2, gain=1.0):
    return mix(*[(bell(hz(s), dur), i * step, gain) for i, s in enumerate(semis)])


# ===== Puzzle actions ==========================================================
save("puzzle_pick_up", mix((click(2500), 0, .6), (wood_knock(520, .15), 0, .5), (swoosh(.12, True, 1500, 6000), 0, .2)), 0.1)
save("puzzle_place", mix((wood_knock(350), 0, 1), (click(1800), 0, .6), (sub_boom(.2, 150, 80), 0, .3)), 0.15)
save("puzzle_snap_correct", mix((click(3500), 0, .8), (wood_knock(392), 0, .7), (bell(hz(19), .8), .03, .45)), 0.2)
save("puzzle_wrong_place", mix((wood_knock(300), 0, .8),
                               (warble(lp(saw(hz(-22), T(.35), (-.02, .02)), 1500) * np.exp(-T(.35) * 6), .002, 12), .02, .6)), 0.1)
save("puzzle_rotate", mix((click(2200, .02), 0, .6), (click(2600, .02), .05, .5), (click(2400, .02), .1, .4),
                          (swoosh(.15, True, 800, 4000), 0, .15)), 0.08)
save("puzzle_slide_tile", mix((bp(rng.standard_normal(int(.22 * SR)), 300, 1800) * np.sin(np.pi * T(.22) / .22) ** .7, 0, .5),
                              (wood_knock(330, .2), .2, .7)), 0.1)
save("puzzle_hint", mix((bell(hz(22), 1.2), 0, .5), (bell(hz(26), 1.2), .12, .4), (warble(bell(hz(29), 1.4), .004, 4), .24, .3)), 0.4)
save("puzzle_lock_click", mix((click(1500, .04, .4), 0, 1), (click(4000, .02), .008, .6), (click(1200, .05, .3), .09, .9),
                              (sub_boom(.15, 200, 100), .09, .3)), 0.12)
save("puzzle_unlock", mix((click(1500, .04, .4), 0, .8), (click(1300, .05, .3), .1, .9),
                          (swoosh(.25, True, 600, 8000), .12, .25), (chime_run([12, 16, 19, 24], .06), .15, .5)), 0.3)
save("puzzle_lever", mix((swoosh(.2, False, 200, 1500), 0, .4), (timpani(110, .5, 2), .18, .8),
                         (click(900, .06, .5), .18, .8), (sub_boom(.4, 120, 60), .18, .6)), 0.25, HALL)

# Timer: a normal tick, then a warning tick with a heartbeat thump under it
save("puzzle_timer_tick", mix((click(4200, .02), 0, .8), (wood_knock(880, .05), 0, .3)), 0.05)
save("puzzle_timer_warning", mix((click(4200, .02), 0, .8), (bell(hz(13), .35), 0, .35),
                                 (sub_boom(.25, 70, 45), 0, .9), (sub_boom(.2, 60, 40), .2, .6)), 0.1)

# Chemistry-lab puzzle: pour, mix, and a reaction that goes wrong or right
pour = bp(rng.standard_normal(int(.9 * SR)), 900, 3500)
pour *= (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 7 * T(.9) + rng.random() * 6))) * np.sin(np.pi * T(.9) / .9) ** .5
glug = mix(*[(np.sin(2 * np.pi * np.cumsum(f * (1 + 2 * T(.06))) / SR) * np.exp(-T(.06) * 40), i * .11, .5)
             for i, f in enumerate(rng.uniform(350, 700, 7))])
save("puzzle_pour", mix((pour, 0, .5), (glug, .05, .6)), 0.15)
save("puzzle_reaction_good", mix((glug, 0, .5), (swoosh(.4, True, 1000, 12000), .3, .35), (chime_run([7, 12, 16, 19, 24], .05), .55, .55)), 0.35)
fizz = hp(rng.standard_normal(int(1.2 * SR)), 4000) * (rng.random(int(1.2 * SR)) > .97) * np.exp(-T(1.2) * 2)
save("puzzle_reaction_bad", mix((glug, 0, .5), (fizz, .3, .8), (timpani(55, 1.2, 2), .45, .9), (sub_boom(1, 110, 35), .45, 1),
                                (brass_stab([hz(-22), hz(-21)], .8, .7), .45, .6)), 0.3, HALL)

# Whole puzzle: failed / solved
save("puzzle_fail", mix((brass_stab([hz(-12), hz(-9), hz(-5)], .4, .6), 0, .6),
                        (brass_stab([hz(-13), hz(-10), hz(-6)], .4, .6), .3, .6),
                        (brass_stab([hz(-14), hz(-11), hz(-7), hz(-8)], 1.6, .8), .6, .9),   # sliding down, ends sour
                        (timpani(49, 1.8, 1.5), .6, .9), (sub_boom(1.5, 90, 28), .6, .9)), 0.35, HALL)
save("puzzle_solved", mix((chime_run([12, 16, 19, 24, 28, 31], .06), 0, .5),
                          (brass_stab([hz(-9), hz(-5), hz(-2), hz(3)], 1.6, 1), .35, .9), (timpani(73, 1.5), .35, .8),
                          (crash(2.2), .35, .35), (warble(bell(hz(15), 2.5), .005, 5), .5, .3)), 0.4, HALL)  # warble: still uneasy


# ===== Alternative text blips ===================================================
def formant_blip(f0, vowel, dur=0.06):
    """Tiny voice-like syllable: buzz through 2 vowel formants (Animal-Crossing-like babble, but one fixed vowel)."""
    F = {"a": (800, 1200), "o": (500, 900), "e": (450, 2000), "u": (350, 700), "i": (300, 2300)}[vowel]
    tt = T(dur)
    src = saw(f0, tt, (0,))
    x = bp(src, F[0] * .8, F[0] * 1.2) + .6 * bp(src, F[1] * .85, F[1] * 1.15)
    return x * np.minimum(1, tt / .004) * np.minimum(1, (dur - tt) / .015)


def typewriter():
    return mix((click(2800, .015, .5), 0, 1), (click(900, .03, .4), .004, .5))


def sine_beep(f, dur=0.04):
    tt = T(dur)
    return np.sin(2 * np.pi * f * tt) * np.minimum(1, tt / .002) * np.minimum(1, (dur - tt) / .01)


def pulse25(f, dur=0.045):  # chip-style 25 % pulse
    tt = T(dur)
    return lp(((f * tt) % 1 < .25).astype(float) - .25, 5000) * np.minimum(1, (dur - tt) / .008)


STYLES = {  # name -> (sound maker per letter, pitch jitter in semitones)
    "beep_sine": (lambda j: sine_beep(hz(5 + j)), 0),
    "chip_pulse": (lambda j: pulse25(hz(8 + j)), 2),
    "typewriter": (lambda j: typewriter(), 0),
    "marimba": (lambda j: wood_knock(hz(-2 + j), .09), 3),
    "voice_student": (lambda j: formant_blip(hz(-9 + j), "a"), 2),
    "voice_prof": (lambda j: formant_blip(hz(-21 + j), "o"), 1),
    "voice_dean": (lambda j: warble(formant_blip(hz(-30 + j), "u", .08), .002, 25), 1),
    "voice_alien": (lambda j: warble(formant_blip(hz(-4 + j), "i", .07), .003, 45), 5),
    "ghost_whisper": (lambda j: bp(rng.standard_normal(int(.06 * SR)), 2500, 6000) * np.hanning(int(.06 * SR)), 0),
    "glitch": (lambda j: (pulse25(hz(20 + j), .02) if rng.random() < .6 else hp(rng.standard_normal(int(.02 * SR)), 5000)), 12),
}

for name, (make, jit) in STYLES.items():
    save(f"blip_{name}", make(0), 0)  # the single sound for the engine; the engine can jitter pitch itself
    sr = SR; buf = np.zeros(int(2.0 * SR))
    for i in range(26):  # demo: one line of dialogue, gaps between words
        if i % 6 == 5: continue
        s = make(rng.integers(-jit, jit + 1) if jit else 0)
        j = int(i * .065 * SR); buf[j:j + len(s)] += s[:len(buf) - j]
    buf *= 0.8 / np.max(np.abs(buf))
    wavfile.write(f"{OUT}/demo_blips_{name}.wav", SR, (np.stack([buf, buf], 1) * 32767).astype(np.int16))
print("done")
