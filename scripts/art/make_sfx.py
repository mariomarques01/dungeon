"""Synthesizes the layered combat sounds. Usage: make_sfx.py OUT_DIR

Every impact is an elemental body plus a "boom" whose size follows the damage
tier. Original sounds, no samples.
"""
from sfxlib import *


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
    p = ping(0.45, rng.uniform(1900, 6400), rng.uniform(0.012, 0.035))
    ice[s:s + len(p)] += p * rng.uniform(0.2, 0.9)
save('hit_ice', mix(1.1, (0, 1.0, norm(ice)), (0, 0.9, norm(band(white(0.3), 2500, 14000) * env(0.3, 0.001, 0.04))), (0, 0.4, norm(crackle(0.8, 90, 2000, 12000, True)))), 1.4)
d = 1.5
zap = np.sign(sweep(0.22, 2400, 110, 20)) * env(0.22, 0.0005, 0.05) + white(0.22) * env(0.22, 0.0005, 0.03)
save('hit_lightning', reverb(mix(d, (0, 1.0, norm(band(zap, 180, 12000))), (0.03, 0.7, norm(crackle(0.5, 240, 1500, 12000, True))), (0.05, 0.8, norm(band(white(1.4), 40, 700) * env(1.4, 0.02, 0.33) * (1 + 0.6 * np.sin(2 * np.pi * 7 * T(1.4))))) ), 0.9, 0.3), 2.4)
d = 0.9
fm = glide(d, 980, 120, 8, 0.17, 5.0)
save('hit_arcane', reverb(mix(d, (0, 1, norm(fm)), (0, 0.6, norm(sweep(d, 1700, 240, 7) * env(d, 0.002, 0.14))), (0.04, 0.35, glints((1244, 1810, 2630), 0.7, 0.05))), 0.8, 0.35), 1.6)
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
save('hit_steel', mix(d, (0, 0.8, norm(band(white(0.16), 1800, 13000) * env(0.16, 0.001, 0.022))), (0.004, 1, clank(0.6, 1320, 0.055)), (0, 0.55, norm(sweep(0.3, 210, 80, 14) * env(0.3, 0.001, 0.06)))), 1.6)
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
save('cast_ice', mix(0.7, (0, 0.6, whoosh(0.5, 2200, 8500, 0.7)), (0.05, 0.7, glints([1500 * 1.23 ** i for i in range(6)], 0.6, 0.06, 0.010))), 1.2, 0.75)
save('cast_lightning', mix(0.55, (0, 0.9, norm(crackle(0.5, 260, 1200, 11000)) * np.linspace(0.2, 1, int(0.5 * SR))), (0, 0.6, norm(band(np.sign(np.sin(2 * np.pi * np.cumsum(90 + 500 * T(0.5) ** 2) / SR)), 200, 5000) * np.linspace(0, 1, int(0.5 * SR)) ** 2))), 1.4, 0.75)
save('cast_arcane', mix(0.7, (0, 0.5, whoosh(0.5, 500, 4200)), (0, 0.6, glide(0.6, 160, 1500, 4, 0.22, 2.0)), (0.1, 0.4, glints((620, 910, 1480), 0.5, 0.08))), 1.2, 0.75)
save('cast_shadow', mix(0.7, (0, 0.9, whoosh(0.6, 1700, 190, 0.45)), (0, 0.6, norm(band(signal.sawtooth(2 * np.pi * 54 * T(0.6)), 50, 700) * np.hanning(int(0.6 * SR))))), 1.6, 0.8)
save('cast_nature', mix(0.7, (0, 0.8, whoosh(0.55, 700, 3600, 0.5)), *[(0.05 + i * 0.075, 0.45, norm(band(white(0.12), 1100 + 420 * i, 5200) * env(0.12, 0.012, 0.022))) for i in range(5)]), 1.2, 0.75)
save('cast_earth', mix(0.6, (0, 0.8, norm(band(white(0.5), 40, 500) * np.linspace(0, 1, int(0.5 * SR)) ** 1.5)), (0.05, 0.7, norm(crackle(0.5, 40, 200, 1800)))), 1.8, 0.8)
save('cast_steel', mix(0.5, (0, 0.8, whoosh(0.3, 1500, 7000, 0.6)), (0.1, 0.6, clank(0.35, 2090, 0.04))), 1.2, 0.75)

# Gameplay moments.
save('bless', reverb(mix(1.1, (0, 1, breath((520, 900, 1600), 1.0, 0.3)), (0.08, 0.6, glints((1500, 1900, 2400, 3000), 0.9, 0.09, 0.009)), (0, 0.4, norm(sweep(0.4, 130, 70, 9) * env(0.4, 0.03, 0.1)))), 1.0, 0.25), 1.1, 0.8)
save('armor_up', mix(0.6, (0, 1, clank(0.5, 620, 0.06)), (0, 0.9, norm(sweep(0.3, 240, 95, 12) * env(0.3, 0.001, 0.08))), (0.075, 0.7, clank(0.4, 910, 0.04))), 1.5, 0.8)
save('slam_light', mix(0.4, (0, 1, norm(np.tanh(sweep(0.35, 210, 74, 14) * 2) * env(0.35, 0.001, 0.07))), (0, 0.8, norm(band(white(0.2), 400, 5200) * env(0.2, 0.001, 0.02)))), 1.8, 0.85)
save('slam_heavy', reverb(mix(1.0, (0, 1, norm(np.tanh(sweep(0.9, 175, 42, 9) * 2.6) * env(0.9, 0.001, 0.2))), (0, 0.9, norm(band(white(0.4), 250, 4200) * env(0.4, 0.001, 0.05))), (0.05, 0.5, norm(crackle(0.8, 50, 250, 2600, True)))), 0.8, 0.35, 3000), 2.4)
# A legend arrives: two steps that shake the hall, rubble and the air giving way.
d = 1.9
save('legendary', reverb(mix(d, (0, 0.7, whoosh(0.55, 160, 3800, 0.9)), (0.06, 0.6, boom(0.6, 130, 46, 0.14, 1800, 0.1)), (0.52, 1, boom(1.3, 150, 36, 0.36, 4000, 0.2)), (0.54, 0.5, clank(0.6, 240, 0.09)), (0.62, 0.55, norm(crackle(1.1, 55, 220, 2600, True)))), 1.2, 0.4, 3500), 2.0)
save('resonance', reverb(mix(1.3, (0, 0.7, whoosh(0.26, 300, 6500, 0.9)), (0.2, 1, boom(0.8, 210, 58, 0.16, 5000, 0.2)), (0.24, 0.7, norm(moving(white(0.9), 7500, 900, 0.8) * env(0.9, 0.01, 0.2))), (0.22, 0.5, glints((900, 1300, 2100, 3100), 0.8, 0.045))), 0.9, 0.3), 1.6, 0.85)
save('energy_full', mix(0.5, (0, 0.8, whoosh(0.28, 700, 7500, 0.85)), (0, 0.5, norm(sweep(0.26, 180, 900, 5) * np.linspace(0, 1, int(0.26 * SR)) ** 2)), (0.24, 0.8, glints((1700, 2600, 3900), 0.24, 0.02, 0.008))), 1.1, 0.6)


# The end of the duel: drums and a hall full of people, or dust falling in silence.
def crowd(d, rise):
    talk = sum(norm(band(white(d), f / 1.35, f * 1.35)) * g * (1 + 0.5 * np.sin(2 * np.pi * r * T(d) + f)) for f, g, r in ((520, 1, 5.3), (1050, 0.9, 7.1), (1750, 0.7, 6.1), (2900, 0.4, 8.7)))
    return norm(talk * np.interp(np.linspace(0, 1, int(d * SR)), (0, rise, 0.6, 1), (0, 1, 0.7, 0)))


save('victory', reverb(mix(2.8, *[(s, g, boom(0.5, 210, 70, 0.1, 3200, 0.0)) for s, g in ((0, 0.7), (0.17, 0.6), (0.34, 0.8))], (0.51, 1, boom(1.2, 170, 44, 0.3, 4500, 0.15)), (0.51, 0.55, clank(0.9, 520, 0.12)), (0.45, 0.6, crowd(2.2, 0.16)), (0.60, 0.35, glints((1400, 2100, 2900, 3700, 4600), 1.4, 0.16))), 1.2, 0.35), 1.5, 0.85)
save('defeat', reverb(mix(2.4, *[(s, g, boom(0.8, 120 - 14 * i, 38, 0.2, 1100, 0.0)) for i, (s, g) in enumerate(((0, 1), (0.52, 0.8), (1.16, 0.6)))], (0.1, 0.5, norm(moving(white(2.1), 1500, 170, 1.0) * np.hanning(int(2.1 * SR)))), (0.3, 0.35, norm(crackle(1.8, 22, 250, 2400, True)))), 1.3, 0.4, 2500), 1.5, 0.8)
