"""Finds sounds that ring like a chord. Usage: check_chords.py FILE.ogg ... [--max N]

A chord is several steady notes sounding together that are not overtones of one
another. For each file it prints the largest number of such notes and how much
of the sound they carry. With --max it fails when a file rings above that share
with two notes or more.
"""
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from scipy import ndimage

SR, N, HOP = 44100, 4096, 512


def measure(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    x = np.pad(x, (N // 2, N))
    frames = np.lib.stride_tricks.sliding_window_view(x, N)[::HOP] * np.hanning(N)
    power = np.abs(np.fft.rfft(frames, axis=1)) ** 2
    freq = np.fft.rfftfreq(N, 1 / SR)
    keep = (freq > 120) & (freq < 5000)
    power, freq = power[:, keep], freq[keep]
    loud = power.sum(1)
    # A note is a narrow peak that holds its place for about 100 ms.
    steady = ndimage.minimum_filter1d(power, 9, axis=0)
    floor = ndimage.median_filter(power, (1, 41)) + 1e-12
    peak = (steady == ndimage.maximum_filter1d(steady, 7, axis=1)) & (steady > floor * 25)
    best = (0, 0.0)
    for i in np.nonzero(loud > loud.max() * 0.03)[0]:
        spots = np.nonzero(peak[i])[0]
        spots = spots[steady[i][spots] > loud[i] * 0.012]
        roots = []
        for s in spots:
            if not any(abs(freq[s] / r - round(freq[s] / r)) < 0.07 for r in roots):
                roots.append(freq[s])
        share = sum(steady[i][max(0, s - 2):s + 3].sum() for s in spots) / loud[i]
        if len(roots) >= 2 and share * min(len(roots), 4) > best[1] * min(best[0], 4):
            best = (len(roots), share)
    return best


if __name__ == '__main__':
    args = sys.argv[1:]
    limit = None
    if '--max' in args:
        at = args.index('--max')
        limit = float(args[at + 1])
        del args[at:at + 2]
    with ThreadPoolExecutor(4) as pool:
        rows = sorted(zip(pool.map(measure, args), args), key=lambda r: -r[0][0] * r[0][1])
    bad = 0
    for (notes, share), path in rows:
        over = limit is not None and notes >= 2 and share > limit
        bad += over
        print('%-28s %d notes %3d%%%s' % (path.split('/')[-1], notes, share * 100, '  CHORD' if over else ''))
    sys.exit(bad > 0)
