"""Synthesizes the layered combat sounds. Usage: make_sfx.py OUT_DIR

Every impact is an elemental body plus a "boom" whose size follows the damage
tier, so 1 damage clicks and 8 damage shakes. Original sounds, no samples.
"""
import os, subprocess, sys
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(5)


def T(d): return np.arange(int(d * SR)) / SR
def white(d): return rng.standard_normal(int(d * SR))


def band(x, lo, hi, order=2):
    if lo <= 20:
        return signal.sosfilt(signal.butter(order, hi, 'low', fs=SR, output='sos'), x)
    if hi >= 18000:
        return signal.sosfilt(signal.butter(order, lo, 'high', fs=SR, output='sos'), x)
    return signal.sosfilt(signal.butter(order, [lo, hi], 'band', fs=SR, output='sos'), x)


def env(d, attack, decay, curve=1.0):
    t = T(d)
    return np.minimum(t / max(attack, 1e-4), 1) * np.exp(-np.maximum(t - attack, 0) / decay) ** curve


def sweep(d, f0, f1, k=6.0):
    t = T(d)
    f = f1 + (f0 - f1) * np.exp(-t * k)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def moving(x, f0, f1, q=1.2, steps=40):
    """Noise through a band that slides from f0 to f1."""
    n = len(x)
    out = np.zeros(n)
    hop = n // steps + 1
    win = signal.windows.hann(hop * 2, sym=False)
    pad = np.concatenate([x, np.zeros(hop * 2)])
    acc = np.zeros(n + hop * 2)
    for i in range(steps):
        f = f0 * (f1 / f0) ** (i / (steps - 1))
        seg = pad[i * hop:i * hop + hop * 2]
        lo, hi = f / (1 + 0.5 / q), min(f * (1 + 0.5 / q), 17000)
        acc[i * hop:i * hop + len(seg)] += band(seg, max(lo, 30), hi) * win[:len(seg)]
    out[:] = acc[:n]
    return out


def crackle(d, rate, lo=900, hi=7000, fall=None):
    n = int(d * SR)
    x = np.zeros(n)
    k = rng.poisson(rate * d)
    pos = rng.random(k) ** (1.8 if fall else 1.0) * (n - 400)
    for p in pos.astype(int):
        L = rng.integers(30, 260)
        x[p:p + L] += rng.standard_normal(L) * np.exp(-np.arange(L) / (L / 4)) * rng.uniform(0.2, 1)
    return band(x, lo, hi)


def ping(d, f, decay, partials=((1, 1), (2.76, 0.5), (5.4, 0.25), (8.93, 0.12))):
    t = T(d)
    return sum(a * np.sin(2 * np.pi * f * m * t + rng.random() * 6) * np.exp(-t / (decay / m ** 0.6)) for m, a in partials if f * m < 17000)


def mix(d, *parts):
    out = np.zeros(int(d * SR))
    for start, gain, x in parts:
        s = int(start * SR)
        e = min(len(out), s + len(x))
        out[s:e] += gain * x[:e - s]
    return out


def norm(x): return x / (np.max(np.abs(x)) + 1e-9)


def reverb(x, d, amount, tone=5000):
    ir = band(white(d) * np.exp(-T(d) / (d / 5)), 120, tone)
    wet = signal.fftconvolve(x, ir / np.sqrt(np.sum(ir ** 2)))
    out = np.zeros(len(wet))
    out[:len(x)] = x
    return out + wet * amount


def save(name, x, drive=1.0, level=0.9):
    x = np.tanh(norm(x) * drive)
    x = band(x, 32, 20000)
    fade = min(len(x) // 4, int(0.06 * SR))
    x[-fade:] *= np.linspace(1, 0, fade) ** 2
    x[:32] *= np.linspace(0, 1, 32)
    x = norm(x) * level
    tail = np.nonzero(np.abs(x) > 0.004)[0][-1]
    wav = os.path.join(OUT, name + '.wav')
    wavfile.write(wav, SR, (x[:tail + 200] * 32767).astype(np.int16))
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', wav, '-ac', '1', '-c:a', 'libvorbis', '-q:a', '3', os.path.join(OUT, name + '.ogg')], check=True)
    os.remove(wav)


# Explosion bodies: four sizes. The harmonics keep them audible on a phone.
def boom(d, f0, f1, decay, noise_hi, grit):
    sub = np.tanh(sweep(d, f0, f1, 9) * 2.4) * env(d, 0.002, decay)
    crack = band(white(d), 500, 9000) * env(d, 0.0005, 0.028)
    body = moving(white(d), noise_hi, 130, 0.7) * env(d, 0.004, decay * 0.9)
    rumble = band(white(d), 20, 260) * env(d, 0.03, decay * 1.4)
    return mix(d, (0, 0.8, norm(sub)), (0, 0.55, norm(crack)), (0, 0.9, norm(body)), (0.01, 0.65, norm(rumble)), (0.05, grit, norm(crackle(d - 0.05, 70, fall=True))))


save('boom_1', boom(0.35, 230, 80, 0.07, 3200, 0.0), 1.5)
save('boom_2', boom(0.75, 190, 58, 0.15, 3800, 0.12), 2.0)
save('boom_3', reverb(boom(1.2, 165, 46, 0.28, 4600, 0.22), 0.8, 0.35), 2.8)
big = mix(2.1, (0, 0.55, boom(0.4, 260, 90, 0.08, 6000, 0)), (0.07, 1.0, boom(2.0, 150, 36, 0.52, 5200, 0.35)))
save('boom_4', reverb(big, 1.5, 0.5, 3500), 3.6)

d = 1.1
save('hit_fire', mix(d, (0, 1.0, norm(moving(white(d), 5200, 260, 0.6) * env(d, 0.012, 0.22))), (0.02, 0.5, norm(crackle(1.0, 130, fall=True))), (0, 0.5, norm(band(white(d), 60, 420) * env(d, 0.01, 0.2)))), 1.8)
ice = np.zeros(int(1.1 * SR))
for i in range(26):
    s = int(rng.random() ** 2 * 0.42 * SR)
    p = ping(0.45, rng.uniform(1900, 6400), rng.uniform(0.03, 0.13))
    ice[s:s + len(p)] += p * rng.uniform(0.2, 0.9)
save('hit_ice', mix(1.1, (0, 1.0, norm(ice)), (0, 0.9, norm(band(white(0.3), 2500, 14000) * env(0.3, 0.001, 0.04))), (0, 0.4, norm(crackle(0.8, 90, 2000, 12000, True)))), 1.4)
d = 1.5
zap = np.sign(sweep(0.22, 2400, 110, 20)) * env(0.22, 0.0005, 0.05) + white(0.22) * env(0.22, 0.0005, 0.03)
save('hit_lightning', reverb(mix(d, (0, 1.0, norm(band(zap, 180, 12000))), (0.03, 0.7, norm(crackle(0.5, 240, 1500, 12000, True))), (0.05, 0.8, norm(band(white(1.4), 40, 700) * env(1.4, 0.02, 0.33) * (1 + 0.6 * np.sin(2 * np.pi * 7 * T(1.4))))) ), 0.9, 0.3), 2.4)
d = 0.9
t = T(d)
fm = np.sin(2 * np.pi * 330 * t + 7 * np.exp(-t * 5) * np.sin(2 * np.pi * 497 * t)) * env(d, 0.003, 0.2)
save('hit_arcane', reverb(mix(d, (0, 1, norm(fm)), (0, 0.6, norm(sweep(d, 1700, 240, 7) * env(d, 0.002, 0.14))), (0.04, 0.35, norm(ping(0.8, 1244, 0.24)))), 0.8, 0.35), 1.6)
d = 1.3
growl = np.tanh(signal.sawtooth(2 * np.pi * np.cumsum(58 + 9 * np.sin(2 * np.pi * 5 * T(d))) / SR) * 2) * env(d, 0.05, 0.38)
swell = np.concatenate([norm(moving(white(0.34), 300, 3000, 1.0)) * np.linspace(0, 1, int(0.34 * SR)) ** 2, np.zeros(int(0.96 * SR))])
save('hit_shadow', reverb(mix(d, (0, 0.7, swell[:int(d * SR)]), (0.1, 0.9, norm(band(growl, 50, 1700))), (0.32, 0.9, norm(sweep(0.8, 200, 40, 6) * env(0.8, 0.003, 0.22)))), 1.1, 0.5, 2500), 2.0)
d = 0.8
snaps = np.zeros(int(d * SR))
for i in range(7):
    s = int((0.02 + i * 0.045 + rng.random() * 0.03) * SR)
    p = band(white(0.09), 500 + i * 160, 4200) * env(0.09, 0.0008, 0.014)
    snaps[s:s + len(p)] += norm(p) * (1 - i * 0.09)
save('hit_nature', mix(d, (0, 1, snaps), (0, 0.5, norm(moving(white(d), 900, 3800, 0.9) * env(d, 0.09, 0.17))), (0, 0.5, norm(sweep(d, 180, 72, 12) * env(d, 0.002, 0.1)))), 1.6)
d = 1.0
save('hit_earth', mix(d, (0, 1, norm(np.tanh(sweep(d, 150, 48, 11) * 2) * env(d, 0.002, 0.16))), (0, 0.9, norm(band(white(d), 200, 1900) * env(d, 0.001, 0.055))), (0.06, 0.8, norm(crackle(0.9, 46, 250, 2600, True)))), 2.2)
d = 0.8
save('hit_steel', mix(d, (0, 0.8, norm(band(white(0.16), 1800, 13000) * env(0.16, 0.001, 0.022))), (0.012, 1, norm(ping(0.75, 1320, 0.2) + 0.7 * ping(0.75, 1871, 0.15))), (0, 0.55, norm(sweep(0.3, 210, 80, 14) * env(0.3, 0.001, 0.06)))), 1.6)
d = 0.55
rip = band(white(d), 700, 6000) * (0.3 + 0.7 * (np.sin(2 * np.pi * 15 * T(d)) > 0)) * env(d, 0.004, 0.09)
snarl = np.tanh(signal.sawtooth(2 * np.pi * np.cumsum(125 - 90 * T(d)) / SR) * 3) * (1 + 0.8 * np.sin(2 * np.pi * 31 * T(d))) * env(d, 0.02, 0.13)
save('hit_bite', mix(d, (0, 0.9, norm(rip)), (0, 0.8, norm(band(snarl, 130, 2100))), (0, 0.7, norm(sweep(d, 190, 62, 15) * env(d, 0.001, 0.06)))), 1.9)

# Casts: what leaves the hand. Short, quieter than the impacts.
def whoosh(d, f0, f1, peak=0.6, q=1.1):
    n = int(d * SR)
    p = int(n * peak)
    e = np.concatenate([np.linspace(0, 1, p) ** 1.7, np.linspace(1, 0, n - p) ** 1.4])
    return norm(moving(white(d), f0, f1, q)[:n] * e)


save('cast_fire', mix(0.6, (0, 1, whoosh(0.55, 320, 2600)), (0.05, 0.4, norm(crackle(0.5, 90)))), 1.4, 0.8)
save('cast_ice', mix(0.7, (0, 0.6, whoosh(0.5, 2200, 8500, 0.7)), *[(0.05 + i * 0.06, 0.5, norm(ping(0.35, 1800 * 1.19 ** i, 0.09))) for i in range(6)]), 1.2, 0.75)
save('cast_lightning', mix(0.55, (0, 0.9, norm(crackle(0.5, 260, 1200, 11000)) * np.linspace(0.2, 1, int(0.5 * SR))), (0, 0.6, norm(band(np.sign(np.sin(2 * np.pi * np.cumsum(90 + 500 * T(0.5) ** 2) / SR)), 200, 5000) * np.linspace(0, 1, int(0.5 * SR)) ** 2))), 1.4, 0.75)
save('cast_arcane', mix(0.7, (0, 0.5, whoosh(0.5, 500, 4200)), *[(i * 0.055, 0.45, norm(ping(0.4, 523 * 2 ** (n / 12), 0.12, ((1, 1), (2, 0.4), (3, 0.2))))) for i, n in enumerate((0, 4, 7, 11, 14, 19))]), 1.2, 0.75)
save('cast_shadow', mix(0.7, (0, 0.9, whoosh(0.6, 1700, 190, 0.45)), (0, 0.6, norm(band(signal.sawtooth(2 * np.pi * 54 * T(0.6)), 50, 700) * np.hanning(int(0.6 * SR))))), 1.6, 0.8)
save('cast_nature', mix(0.7, (0, 0.8, whoosh(0.55, 700, 3600, 0.5)), *[(0.06 + i * 0.07, 0.35, norm(ping(0.35, f, 0.1, ((1, 1), (2, 0.3))))) for i, f in enumerate((587, 740, 880, 1175))]), 1.2, 0.75)
save('cast_earth', mix(0.6, (0, 0.8, norm(band(white(0.5), 40, 500) * np.linspace(0, 1, int(0.5 * SR)) ** 1.5)), (0.05, 0.7, norm(crackle(0.5, 40, 200, 1800)))), 1.8, 0.8)
save('cast_steel', mix(0.5, (0, 0.8, whoosh(0.3, 1500, 7000, 0.6)), (0.1, 0.6, norm(ping(0.4, 2090, 0.14)))), 1.2, 0.75)

# Gameplay moments.
def chord(notes, d, step, decay, bright=0.35):
    return mix(d, *[(i * step, 0.6, norm(ping(d - i * step, f, decay, ((1, 1), (2, bright), (3, bright * 0.5), (4.2, 0.08))))) for i, f in enumerate(notes)])


save('bless', reverb(mix(1.1, (0, 1, chord((523, 659, 784, 1047, 1319), 1.1, 0.05, 0.32)), (0, 0.25, whoosh(0.7, 2500, 9000, 0.4))), 1.0, 0.35), 1.1, 0.8)
save('armor_up', mix(0.8, (0, 1, norm(ping(0.75, 740, 0.22) + ping(0.75, 1109, 0.16))), (0, 0.8, norm(sweep(0.3, 240, 95, 12) * env(0.3, 0.001, 0.08))), (0.09, 0.6, norm(ping(0.6, 988, 0.2)))), 1.5, 0.8)
save('slam_light', mix(0.4, (0, 1, norm(np.tanh(sweep(0.35, 210, 74, 14) * 2) * env(0.35, 0.001, 0.07))), (0, 0.8, norm(band(white(0.2), 400, 5200) * env(0.2, 0.001, 0.02)))), 1.8, 0.85)
save('slam_heavy', reverb(mix(1.0, (0, 1, norm(np.tanh(sweep(0.9, 175, 42, 9) * 2.6) * env(0.9, 0.001, 0.2))), (0, 0.9, norm(band(white(0.4), 250, 4200) * env(0.4, 0.001, 0.05))), (0.05, 0.5, norm(crackle(0.8, 50, 250, 2600, True)))), 0.8, 0.35, 3000), 2.4)
d = 1.9
horn = sum(np.tanh(signal.sawtooth(2 * np.pi * f * (1 + 0.004 * np.sin(2 * np.pi * 5 * T(d))) * T(d)) * 1.4) for f in (98, 147, 196, 246.9, 293.7))
horn = band(horn, 70, 1900) * np.minimum(T(d) / 0.09, 1) * np.exp(-np.maximum(T(d) - 0.75, 0) / 0.32)
save('legendary', reverb(mix(d, (0, 1, norm(horn)), (0, 0.55, whoosh(0.6, 200, 5000, 0.85)), (0.55, 0.6, boom(1.2, 150, 40, 0.3, 4000, 0.1))), 1.4, 0.45), 1.8)
save('resonance', reverb(mix(1.2, (0, 0.5, whoosh(0.35, 400, 6000, 0.8)), (0.2, 1, chord((392, 587, 784, 1175, 1568), 1.0, 0.028, 0.34)), (0.2, 0.6, boom(0.5, 200, 70, 0.1, 3000, 0))), 1.1, 0.4), 1.4, 0.85)
save('energy_full', chord((659, 988, 1319), 0.8, 0.07, 0.22), 1.1, 0.6)
save('victory', reverb(mix(2.8, *[(i * 0.16, 0.7, norm(band(sum(signal.sawtooth(2 * np.pi * f * m * T(0.5 if i < 3 else 1.7)) for m in (1, 1.004, 0.5)), 90, 3600) * env(0.5 if i < 3 else 1.7, 0.02, 0.16 if i < 3 else 0.6))) for i, f in enumerate((392, 523, 659, 784))], (0.48, 0.8, chord((523, 659, 784, 1047), 1.6, 0.01, 0.6)), (0.48, 0.6, boom(1.0, 160, 50, 0.22, 3500, 0.1))), 1.4, 0.4), 1.3, 0.85)
save('defeat', reverb(mix(2.4, *[(i * 0.3, 0.8, norm(band(sum(signal.sawtooth(2 * np.pi * f * m * T(1.2)) for m in (1, 1.006, 0.5)), 60, 1300) * env(1.2, 0.04, 0.35))) for i, f in enumerate((294, 277, 220, 147))]), 1.4, 0.5, 2500), 1.3, 0.8)
