"""The chase alarm: a harsh two-tone alarm that loops (2.0 s), made by code. Plays only while Cris chases you.
Run: python3 prototype/tools/make_alarm.py assets/sounds/sfx
"""
import sys
import wave
import numpy as np

SR = 44100
out = sys.argv[1] if len(sys.argv) > 1 else "assets/sounds/sfx"
t = np.arange(int(SR * 2.0)) / SR
f = np.where((t // 0.25) % 2 == 0, 930.0, 690.0)                  # two tones, 4 per second
phase = 2 * np.pi * np.cumsum(f) / SR
x = np.sign(np.sin(phase)) * 0.55 + np.sin(phase * 2.01) * 0.25    # square-ish, a little detuned
x += np.sin(2 * np.pi * 57 * t) * 0.12 * (np.sin(phase) > 0)        # a dirty mains buzz under it
x = np.tanh(x * 2.2) * 0.42
edge = np.minimum(1.0, np.minimum(t, 2.0 - t) / 0.004)              # 4 ms edges: a seamless loop
x *= edge
pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
with wave.open(f"{out}/alarm_chase.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
print("alarm_chase.wav", len(pcm) / SR, "s")
