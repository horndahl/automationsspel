"""Syntetiserar spelets ljud som WAV-filer med Pythons standardbibliotek (inga externa filer eller paket).
Kör: python tools/make_sounds.py   (tar ungefär en minut; musiken är den tunga delen)

Effekter har flera varianter (mine1..3 osv.) som spelet väljer slumpvis mellan.
Looparna (music, ambient, hum, beltloop) är sömlösa: allt som klingar ut efter slutet läggs in i början."""
import math
import os
import random
import struct
import sys
import wave

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sounds')
os.makedirs(OUT, exist_ok=True)
random.seed(7)
TAU = 2 * math.pi


def write(name, samples, rate=44100, peak_to=0.85):
    peak = max(1e-6, max(abs(x) for x in samples))
    k = peak_to / peak
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1.0, min(1.0, x * k)) * 32767)) for x in samples))


class Buf:
    """Ljudbuffert; med loop=True läggs det som hamnar efter slutet in i början."""

    def __init__(self, dur, rate=44100, loop=False):
        self.rate = rate
        self.n = int(dur * rate)
        self.d = [0.0] * self.n
        self.loop = loop

    def add(self, start, samples, gain=1.0):
        o = int(start * self.rate)
        for i, x in enumerate(samples):
            j = o + i
            if self.loop:
                j %= self.n
            elif j >= self.n:
                break
            self.d[j] += x * gain


def env_ad(t, a, d):
    if t < a:
        return t / a
    return math.exp(-(t - a) / d)


def noise(dur, rate=44100):
    return [random.random() * 2 - 1 for _ in range(int(dur * rate))]


def lowpass(x, k):
    y, out = 0.0, []
    for v in x:
        y += k * (v - y)
        out.append(y)
    return out


def highpass(x, k):
    return [a - b for a, b in zip(x, lowpass(x, k))]


def bandpass(x, lo, hi):
    return highpass(lowpass(x, hi), lo)


def shape(x, a, d, rate=44100):
    return [v * env_ad(i / rate, a, d) for i, v in enumerate(x)]


def partials(freqs, dur, a, d, rate=44100, amps=None):
    amps = amps or [1.0] * len(freqs)
    out = []
    for i in range(int(dur * rate)):
        t = i / rate
        e = env_ad(t, a, d)
        out.append(e * sum(am * math.sin(TAU * f * t) for f, am in zip(freqs, amps)))
    return out


def bell(f, dur, d, rate=44100):
    # klockklang: lätt inharmoniska deltoner som klingar av olika fort
    out = []
    ratios = [(1.0, 1.0, 1.0), (2.01, 0.45, 0.6), (3.02, 0.22, 0.4), (4.17, 0.12, 0.25)]
    for i in range(int(dur * rate)):
        t = i / rate
        v = 0.0
        for r, am, dk in ratios:
            v += am * math.sin(TAU * f * r * t) * math.exp(-t / (d * dk))
        out.append(v * min(1.0, t / 0.003))
    return out


def sweep(f0, f1, dur, a, d, rate=44100, harm=(1.0,)):
    out, ph = [], 0.0
    n = int(dur * rate)
    for i in range(n):
        t = i / rate
        f = f0 + (f1 - f0) * (i / n)
        ph += TAU * f / rate
        out.append(env_ad(t, a, d) * sum(h * math.sin(ph * (k + 1)) for k, h in enumerate(harm)))
    return out


def mix(*parts, dur=None, rate=44100):
    n = max(int(off * rate) + len(p) for p, off, _ in parts)
    out = [0.0] * n
    for p, off, g in parts:
        o = int(off * rate)
        for i, v in enumerate(p):
            out[o + i] += v * g
    return out


# Två korta svar i förseglingens D-dur. Slag på verkstadsbänken när
# linjen levererar, ett mjukare fråge- och svarsljud från lärlingen.
write('working', mix((partials([147, 294, 441], 0.26, 0.002, 0.052), 0, 0.7),
                     (bell(440, 0.56, 0.125), 0.04, 0.7),
                     (bell(587.33, 0.75, 0.145), 0.18, 0.78)), peak_to=0.65)
write('learned', mix((sweep(533, 587, 0.12, 0.01, 0.036, harm=(1, 0.12)), 0, 0.9),
                     (sweep(694, 740, 0.13, 0.01, 0.035), 0.13, 0.72),
                     (bell(880, 0.55, 0.09), 0.225, 0.6)), peak_to=0.54)

if '--workshop' in sys.argv:
    sys.exit(0)

# ---------- effekter ----------

for k in range(1, 4):
    f1 = random.uniform(1150, 1700)
    hit = shape(bandpass(noise(0.2), 0.08, 0.6), 0.0005, 0.025)
    ring = partials([f1, f1 * 1.52, f1 * 2.3], 0.35, 0.0008, 0.06, amps=[1, 0.5, 0.25])
    thud = partials([random.uniform(90, 130)], 0.15, 0.001, 0.03)
    chips = []
    for _ in range(4):
        chips.append((shape(bandpass(noise(0.03), 0.3, 0.9), 0.0003, 0.006), random.uniform(0.03, 0.12), 0.35))
    write('mine%d' % k, mix((hit, 0, 1.0), (ring, 0, 0.45), (thud, 0, 0.8), *chips))

for k in range(1, 3):
    write('step_grass%d' % k, shape(lowpass(noise(0.09), random.uniform(0.08, 0.14)), 0.006, 0.025), peak_to=0.5)
    write('step_concrete%d' % k, mix((shape(bandpass(noise(0.05), 0.2, 0.7), 0.0005, 0.008), 0, 1.0),
                                     (partials([random.uniform(140, 180)], 0.06, 0.001, 0.015), 0, 0.6)), peak_to=0.5)

for k in range(1, 3):
    base = random.uniform(80, 100)
    write('build%d' % k, mix((partials([base, base * 2.02], 0.3, 0.001, 0.07), 0, 1.0),
                             (partials([620 * k, 1430, 2210], 0.5, 0.0008, 0.12, amps=[1, 0.6, 0.3]), 0.005, 0.35),
                             (shape(bandpass(noise(0.12), 0.1, 0.5), 0.0005, 0.02), 0, 0.6)))

ratchet = []
for i in range(5):
    ratchet.append((shape(bandpass(noise(0.03), 0.3, 0.95), 0.0003, 0.005), i * 0.045, 1.0 - i * 0.12))
write('remove', mix(*ratchet, (sweep(700, 300, 0.25, 0.003, 0.1, harm=(1, 0.3)), 0.02, 0.4)))

pebbles = [(shape(bandpass(noise(0.04), 0.25, 0.8), 0.0003, 0.01), random.uniform(0, 0.25), random.uniform(0.4, 1.0)) for _ in range(12)]
write('load', mix(*pebbles))

write('click', mix((partials([2400], 0.04, 0.0003, 0.008), 0, 1.0), (partials([1200], 0.04, 0.0003, 0.012), 0, 0.5)), peak_to=0.5)
write('error', mix((sweep(220, 180, 0.12, 0.003, 0.05, harm=(1, 0.5, 0.3)), 0, 1.0), (sweep(180, 140, 0.16, 0.003, 0.07, harm=(1, 0.5, 0.3)), 0.13, 1.0)), peak_to=0.6)
write('enter', mix((shape(bandpass(noise(0.45), 0.02, 0.25), 0.15, 0.12), 0, 0.7), (bell(880, 0.8, 0.25), 0.18, 0.35), (bell(1320, 0.8, 0.2), 0.26, 0.25)))

hiss = shape(highpass(noise(1.0), 0.4), 0.02, 0.25)
chord = [(bell(f, 2.2, 0.9), 0.25 + i * 0.08, 0.5) for i, f in enumerate((293.7, 370.0, 440.0, 587.3, 740.0))]
write('seal', mix((hiss, 0, 0.6), (partials([60, 120], 0.5, 0.002, 0.12), 0.2, 1.0), *chord))

fan = [(bell(f, 2.0, 0.7), i * 0.11, 0.7) for i, f in enumerate((587.3, 740.0, 880.0, 1174.7, 1480.0))]
write('order', mix(*fan, (bell(1174.7, 2.5, 1.2), 0.62, 0.5)))

write('upgrade', mix((shape(bandpass(noise(0.6), 0.05, 0.4), 0.2, 0.15), 0, 0.5),
                     (sweep(400, 1600, 0.5, 0.05, 0.25, harm=(1, 0.4)), 0, 0.4), (bell(1760, 1.0, 0.35), 0.4, 0.5)))

rumble = shape(lowpass(noise(6.0), 0.02), 1.2, 2.2)
write('launch', mix((rumble, 0, 1.0), (shape(bandpass(noise(6.0), 0.05, 0.3), 1.0, 1.6), 0, 0.4)))

eng = []
for i in range(int(2.2 * 44100)):
    t = i / 44100
    f = 45 + 25 * min(1.0, t / 1.2)
    eng.append(env_ad(t, 0.2, 1.4) * (math.sin(TAU * f * t) + 0.5 * math.sin(TAU * 2 * f * t) + 0.25 * math.sin(TAU * 3 * f * t)))
write('truck', mix((eng, 0, 1.0), (shape(lowpass(noise(2.2), 0.05), 0.2, 1.2), 0, 0.5)))

# ---------- loopar ----------

R = 22050

# maskinbrum: tre sekunder, heltal perioder för alla deltoner -> sömlöst
hum = []
for i in range(3 * R):
    t = i / R
    am = 1.0 + 0.15 * math.sin(TAU * t * 2 / 3)
    hum.append(am * (math.sin(TAU * 55 * t) + 0.5 * math.sin(TAU * 110 * t) + 0.25 * math.sin(TAU * 165 * t) + 0.08 * math.sin(TAU * 440 * t)))
nb = Buf(3.0, R, loop=True)
nb.add(0, hum)
nb.add(0, lowpass(noise(3.0, R), 0.03), 0.35)
write('hum', nb.d, R, 0.6)

# bandskrammel: en sekund med åtta små slag
bb = Buf(1.0, R, loop=True)
for k in range(8):
    bb.add(k / 8 + random.uniform(-0.01, 0.01), shape(bandpass(noise(0.04, R), 0.2, 0.7), 0.0005, 0.008, R), random.uniform(0.5, 1.0))
bb.add(0, [math.sin(TAU * 50 * i / R) * 0.25 for i in range(R)])
write('beltloop', bb.d, R, 0.5)

# miljö: vind och fåglar, 24 s
amb = Buf(24.0, R, loop=True)
wind = lowpass(noise(24.0, R), 0.015)
for i in range(len(wind)):
    t = i / R
    wind[i] *= 0.6 + 0.4 * math.sin(TAU * t / 24 * 2 + 0.7) * math.sin(TAU * t / 24 * 3)
amb.add(0, wind, 1.0)
for _ in range(14):
    st = random.uniform(0, 24)
    f0 = random.uniform(2600, 4200)
    for c in range(random.randint(2, 4)):
        amb.add(st + c * 0.13, sweep(f0, f0 * random.uniform(1.15, 1.4), 0.09, 0.005, 0.04, R), 0.12)
write('ambient', amb.d, R, 0.55)

# musik: lugna ackordmattor i D-dur, 8 ackord × 6 s = 48 s, med klockarpeggio och bas
mus = Buf(48.0, R, loop=True)
chords = [(62, 66, 69, 73), (59, 62, 66, 69), (55, 59, 62, 66), (57, 61, 64, 69),
          (62, 66, 69, 74), (54, 57, 62, 66), (55, 59, 62, 67), (57, 61, 64, 68)]


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def pad(freqs, dur):
    out = []
    for i in range(int(dur * R)):
        t = i / R
        e = min(1.0, t / 1.8) * min(1.0, max(0.0, (dur - t) / 2.5))
        v = 0.0
        for f in freqs:
            for det in (-0.6, 0.6):
                ff = f + det
                v += math.sin(TAU * ff * t) + 0.3 * math.sin(TAU * ff * 2 * t) + 0.12 * math.sin(TAU * ff * 3 * t)
        out.append(v * e)
    return out


for ci, ch in enumerate(chords):
    st = ci * 6.0
    mus.add(st, lowpass(pad([midi(n) for n in ch], 8.0), 0.25), 0.05)
    mus.add(st, [math.sin(TAU * midi(ch[0] - 12) * i / R) * min(1.0, i / R / 0.5) * math.exp(-i / R / 4.0) for i in range(int(6.5 * R))], 0.25)
    for k in range(8):
        n = random.choice(ch) + random.choice((12, 12, 24))
        mus.add(st + k * 0.75 + random.uniform(0, 0.05), bell(midi(n), 2.0, 0.6, R), 0.05 if k % 2 else 0.08)
write('music', mus.d, R, 0.7)

print('ljud klara:', len([f for f in os.listdir(OUT) if f.endswith('.wav')]), 'filer')
