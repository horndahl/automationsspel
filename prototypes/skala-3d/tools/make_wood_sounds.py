"""Syntetiserar ljuden för trädfällning: yxhugg (chop1..3) och ett träd som faller (treefall).
Fristående från make_sounds.py, så att de andra ljuden inte skrivs om. Kör: python tools/make_wood_sounds.py
Efteråt måste Godot läsa in de nya filerna en gång: godot --headless --path . --import"""
import math
import os
import random
import struct
import wave

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sounds')
RATE = 44100
TAU = 2 * math.pi
random.seed(11)


def write(name, samples, peak_to=0.85):
    peak = max(1e-6, max(abs(x) for x in samples))
    k = peak_to / peak
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1.0, min(1.0, x * k)) * 32767)) for x in samples))


def noise(dur):
    return [random.random() * 2 - 1 for _ in range(int(dur * RATE))]


def lowpass(x, k):
    y, out = 0.0, []
    for v in x:
        y += k * (v - y)
        out.append(y)
    return out


def env(x, a, d):
    out = []
    for i, v in enumerate(x):
        t = i / RATE
        out.append(v * (t / a if t < a else math.exp(-(t - a) / d)))
    return out


def tone(f0, f1, dur, a, d):
    out, ph = [], 0.0
    n = int(dur * RATE)
    for i in range(n):
        f = f0 + (f1 - f0) * i / n
        ph += TAU * f / RATE
        out.append(math.sin(ph))
    return env(out, a, d)


def mix(dur, *parts):
    buf = [0.0] * int(dur * RATE)
    for samples, start, gain in parts:
        o = int(start * RATE)
        for i, v in enumerate(samples):
            if o + i >= len(buf):
                break
            buf[o + i] += v * gain
    return buf


# yxhugg: ett torrt slag i trä, med en kort klang i stammen och lite flis
for k in (1, 2, 3):
    f = random.uniform(150, 210)
    hit = env(lowpass(noise(0.06), 0.55), 0.0006, 0.012)
    body = tone(f * 1.6, f, 0.22, 0.001, 0.045)
    knock = tone(f * 4.3, f * 3.9, 0.08, 0.0005, 0.014)
    chips = [(env(lowpass(noise(0.02), 0.8), 0.0005, 0.004), random.uniform(0.03, 0.14), random.uniform(0.08, 0.2)) for _ in range(4)]
    write('chop%d' % k, mix(0.3, (hit, 0, 1.0), (body, 0, 0.9), (knock, 0, 0.35), *chips), 0.8)

# trädet faller: det knakar, susar genom luften och slår i marken
cracks = [(env(lowpass(noise(0.03), 0.7), 0.0004, random.uniform(0.006, 0.014)), t, g)
          for t, g in ((0.0, 1.0), (0.07, 0.6), (0.16, 0.8), (0.22, 0.4), (0.33, 0.7), (0.41, 0.5), (0.52, 0.6))]
creak = tone(240, 110, 0.6, 0.15, 0.25)
swish_n = lowpass(noise(0.75), 0.25)
swish = [v * math.sin(math.pi * i / len(swish_n)) ** 2 for i, v in enumerate(swish_n)]
thud = tone(95, 42, 0.5, 0.002, 0.11)
crash = env(lowpass(noise(0.5), 0.3), 0.003, 0.09)
leaves = env(lowpass(noise(0.7), 0.6), 0.02, 0.2)
write('treefall', mix(1.9, *cracks, (creak, 0.05, 0.25), (swish, 0.25, 0.5), (thud, 0.95, 1.0), (crash, 0.95, 0.9), (leaves, 1.0, 0.3)), 0.85)
print('ok')
