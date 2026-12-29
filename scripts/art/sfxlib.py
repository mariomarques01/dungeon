"""Synthesis helpers shared by make_sfx.py and make_card_sfx.py.

Every impact is an elemental body plus a "boom" whose size follows the damage
tier, so 1 damage clicks and 8 damage shakes. Original sounds, no samples.
"""
import os, subprocess, sys
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else '.'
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
        s = min(int(start * SR), len(out))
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


def whoosh(d, f0, f1, peak=0.6, q=1.1):
    n = int(d * SR)
    p = int(n * peak)
    e = np.concatenate([np.linspace(0, 1, p) ** 1.7, np.linspace(1, 0, n - p) ** 1.4])
    x = moving(white(d), f0, f1, q)
    m = min(len(x), len(e))
    return norm(x[:m] * e[:m])


# ------------------------------------------------------------- matter without notes
# No sound of the game may ring like a chord (see check_chords.py). Magic, metal
# and light are told by grain, air and movement. The tones passed here only
# colour the noise, so each card keeps a timbre of its own.
def glints(tones, d, step=0.04, size=0.014):
    """Splinters of light: dry ticks, one for each tone, and their dust."""
    out = np.zeros(int(d * SR))
    for i, f in enumerate(tones):
        for j in range(3):
            s = int((i * step + j * step * 0.31 + rng.random() * 0.012) * SR)
            lo = min(f * rng.uniform(1.5, 2.6), 8500)
            p = norm(band(white(0.09), lo, lo * 1.7) * env(0.09, 0.0006, size)) * (1 - 0.28 * j)
            p = p[:max(0, len(out) - s)]
            out[s:s + len(p)] += p
    dust = crackle(d, 90, min(tones) * 2.2, 13000, True)
    return norm(norm(out) + 0.35 * norm(dust))


def breath(tones, d, rise=0.35):
    """A swell of air that opens from the lowest tone to the highest."""
    air = moving(white(d), tones[0] * 1.4, tones[-1] * 3.0, 0.8)
    low = band(white(d), tones[0] * 0.5, tones[0] * 1.5)
    shape = np.interp(np.linspace(0, 1, int(d * SR)), (0, rise, 1), (0, 1, 0)) ** 1.4
    return norm((norm(air) + 0.6 * norm(low)) * shape)


def clank(d, f, decay=0.045):
    """Struck metal: a crowd of unrelated partials that dies before any is heard as a note."""
    t = T(d)
    x = sum(rng.uniform(0.4, 1) * np.sin(2 * np.pi * f * r * t + rng.random() * 6) * np.exp(-t / (decay / r ** 0.4)) for r in rng.uniform(0.7, 6.5, 22) if f * r < 15000)
    return norm(x + 1.6 * band(white(d), f * 1.5, 12000) * env(d, 0.0006, decay * 0.5))


def glide(d, f0, f1, k, decay, warp=3.0):
    """Arcane matter: a warped voice that never rests on a pitch."""
    t = T(d)
    f = f1 + (f0 - f1) * np.exp(-t * k)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return norm(np.sin(ph + warp * np.exp(-t * 5) * np.sin(ph * 1.37)) * env(d, 0.003, decay))
