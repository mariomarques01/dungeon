"""One set of sounds per card, already aligned with the animation.

Usage: make_card_sfx.py OUT_DIR   (run from the repository root)

  in_<id>   creature landing: the hit is at 0 s
  atk_<id>  attack, started on the gesture: the contact is at STRIKE seconds
  def_<id>  the creature being hit: material and voice, at 0 s
  abl_<id>  its ability firing, at 0 s
  sp_<id>   whole spell, started on the gesture: the impact is at CAST seconds

Raw material: the recordings credited in godot/assets/v2/audio/CREDITS.txt,
reshaped, plus synthesis. Everything goes through the same loudness master.
"""
from sfxlib import *

STRIKE, CAST = 0.34, 0.42
SRC = 'godot/assets/v2/audio/'
_cache = {}


def rec(name, rate=1.0, start=0.0, dur=None):
    """A recording; rate below 1 is lower, longer and heavier."""
    if name not in _cache:
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', SRC + name + '.ogg', '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        x = np.frombuffer(raw, np.float32).astype(np.float64)
        on = np.nonzero(np.abs(x) > 0.03 * np.max(np.abs(x)))[0][0]
        _cache[name] = x[max(0, on - 60):]
    x = _cache[name][int(start * SR):]
    x = np.interp(np.arange(0, len(x) - 1, rate), np.arange(len(x)), x)
    if dur:
        x = x[:int(dur * SR)].copy()
        f = min(len(x), int(0.05 * SR))
        x[-f:] *= np.linspace(1, 0, f)
    return norm(x)


def master(name, x, target=-11.0):
    """Presence for phone speakers, then drive until the loudest 80 ms reach the target."""
    x = band(norm(x), 45, 19000)
    x = x + 0.55 * band(x, 1300, 4800) + 0.25 * band(x, 300, 900)
    x = norm(x)
    k = int(0.08 * SR)
    for drive in np.geomspace(1.0, 14, 28):
        y = np.tanh(x * drive) * 0.95 / np.tanh(drive)
        p = np.convolve(y * y, np.ones(k) / k, 'same')
        if 10 * np.log10(p.max() + 1e-9) >= target:
            break
    save(name, y, 0.01, 0.95)


# ------------------------------------------------------------- vocabulary
def tone_noise(d, freqs, rough, amount):
    t = T(d)
    ph = np.cumsum(np.interp(t, np.linspace(0, d, len(freqs)), freqs)) / SR
    wob = 1 + rough * np.sin(2 * np.pi * 27 * t + 3 * np.sin(2 * np.pi * 7 * t))
    saw = signal.sawtooth(2 * np.pi * ph) + 0.6 * signal.sawtooth(np.pi * ph)
    return (saw * wob + amount * white(d) * (0.5 + 0.5 * wob))[:len(t)]


def voice(d, freqs, formants=(500, 1100, 2500), rough=0.8, breath=0.7, a=0.02, r=0.35):
    x = np.tanh(tone_noise(d, freqs, rough, breath) * 1.5)
    y = sum(norm(band(x, f / 1.28, f * 1.28)) * g for f, g in zip(formants, (1, 0.8, 0.5)))
    t = T(d)
    e = np.minimum(t / a, 1) * np.minimum((d - t) / (d * r), 1)
    return norm(y[:len(t)] * np.clip(e, 0, 1))


def growl(d=0.5, f=85): return voice(d, (f, f * 1.25, f * 0.8), (330, 850, 2100), 1.0, 0.8)
def roar(d=1.0, f=62): return norm(voice(d, (f * 1.3, f * 1.7, f), (420, 980, 2300), 1.0, 1.0, 0.05, 0.5) + 0.8 * np.pad(rec('beast', 0.55, 0, d * 0.95), (0, int(d * SR)))[:int(d * SR)])
def shriek(d=0.5, f=1500): return voice(d, (f, f * 1.7, f * 1.2, f * 0.7), (1700, 2900, 4300), 0.55, 0.45, 0.01)
def yelp(d=0.22, f=620): return voice(d, (f, f * 1.5, f * 0.7), (900, 1900, 3200), 0.3, 0.3, 0.005, 0.6)


def howl(d=1.2, f=330):
    t = T(d)
    c = np.interp(t, (0, 0.18 * d, 0.7 * d, d), (f * 0.7, f * 1.5, f * 1.42, f * 0.9)) * (1 + 0.012 * np.sin(2 * np.pi * 5.5 * t))
    ph = 2 * np.pi * np.cumsum(c) / SR
    x = np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph) + 0.05 * white(d)
    return reverb(norm(x * np.minimum(t / 0.08, 1) * np.minimum((d - t) / (0.35 * d), 1)), 0.8, 0.4)


def hiss(d=0.5, lo=2600, hi=11000): return norm(band(white(d), lo, hi) * np.minimum(T(d) / 0.03, 1) * np.exp(-T(d) / (d / 2.4)) * (0.75 + 0.25 * np.sin(2 * np.pi * 34 * T(d))))
def thud(d=0.4, f=170): return norm(np.tanh(sweep(d, f, f * 0.3, 12) * 2.6) * env(d, 0.001, d / 4) + 0.5 * norm(band(white(d), 300, 3500) * env(d, 0.0005, 0.018)))
def stones(d=0.8, rate=0.8): return norm(mix(d, (0, 1, rec('stone_hit', rate)), (0.03, 0.7, rec('summon_stone', rate * 1.1)), (0, 0.8, thud(0.4, 150)), (0.05, 0.5, crackle(d - 0.05, 45, 250, 3200, True))))
def wood(d=0.6, n=5, rate=0.8): return norm(mix(d, *[(i * 0.055 * (1 + 0.3 * rng.random()), 1 - i * 0.12, rec('wood_hit', rate * rng.uniform(0.8, 1.3))) for i in range(n)], (0, 0.5, crackle(d, 40, 500, 4000, True))))
def metal(d=0.7, f=900): return norm(mix(d, (0, 1, rec('steel_heavy', f / 950)), (0.004, 0.9, norm(ping(d, f, 0.18))), (0, 0.6, norm(ping(d, f * 1.52, 0.12))), (0, 0.6, thud(0.25, 210))))
def blade(d=0.55): return norm(mix(d, (0, 1, rec('steel', 1.0)), (0, 0.7, whoosh(0.16, 2500, 9000, 0.3)), (0.012, 0.8, norm(ping(d, 2350, 0.2)))))
def swing(d=0.22, lo=500, hi=5000): return whoosh(d, lo, hi, 0.72)
def flame(d=0.8): return norm(mix(d, (0, 1, rec('fire', 1.15, 0, d)), (0, 0.8, norm(moving(white(d), 4200, 350, 0.6) * env(d, 0.02, d / 3.2))), (0, 0.5, crackle(d, 120, fall=True))))
def ice(d=0.8): return norm(mix(d, (0, 1, rec('ward_break', 1.25)), (0, 0.8, rec('ice', 1.3, 0, d)), *[(rng.random() * 0.22, 0.5, norm(ping(0.35, rng.uniform(2000, 6200), 0.07))) for _ in range(12)]))
def freeze(d=0.8): return norm(mix(d, (0, 1, rec('freeze', 1.5, 0, d)), (0, 0.6, norm(crackle(d, 150, 2500, 12000)) * np.linspace(1, 0.1, int(d * SR))), (0.1, 0.5, chord((2093, 2794, 3520), 0.6, 0.04, 0.16))))
def zap(d=0.7): return norm(mix(d, (0, 1, rec('lightning', 1.2, 0, d)), (0, 1, norm(band(np.sign(sweep(0.2, 2600, 90, 18)) * env(0.2, 0.0005, 0.05) + white(0.2) * env(0.2, 0.0004, 0.03), 250, 12000))), (0.03, 0.6, crackle(0.4, 220, 1500, 12000, True))))
def thunder(d=1.3): return norm(mix(d, (0, 1, zap(0.6)), (0.05, 0.9, norm(band(white(d), 45, 750) * env(d, 0.02, 0.3) * (1 + 0.6 * np.sin(2 * np.pi * 7 * T(d)))))))
def flap(d=0.22, f=700): return norm(moving(white(d), f, f * 0.35, 0.8) * np.hanning(int(d * SR)) + 0.4 * sweep(d, 120, 60) * np.hanning(int(d * SR)))
def bones(d=0.5, n=9): return norm(mix(d, *[(rng.random() * d * 0.6, rng.uniform(0.4, 1), norm(ping(0.09, rng.uniform(700, 1900), 0.016, ((1, 1), (2.3, 0.6), (3.9, 0.4))))) for _ in range(n)], (0, 0.6, rec('wood_hit', 1.7))))
def wet(d=0.5): return norm(mix(d, (0, 1, norm(moving(white(d), 2400, 260, 1.2) * env(d, 0.004, 0.09))), *[(rng.random() * 0.25, 0.5, norm(sweep(0.09, rng.uniform(300, 500), rng.uniform(700, 1300), 20) * env(0.09, 0.004, 0.02))) for _ in range(8)]))
def bubbles(d=0.8, n=14): return norm(mix(d, *[(rng.random() * (d - 0.12), rng.uniform(0.4, 1), norm(sweep(0.1, rng.uniform(180, 420), rng.uniform(500, 1200), 14) * env(0.1, 0.005, 0.028))) for _ in range(n)]))
def bite(d=0.35): return norm(mix(d, (0, 1, rec('bite_hit', 0.9, 0, d)), (0, 1, norm(band(white(0.05), 700, 6000) * env(0.05, 0.0004, 0.012))), (0.045, 0.7, norm(band(white(0.05), 500, 4500) * env(0.05, 0.0004, 0.012))), (0, 0.7, thud(0.2, 200))))
def claw(d=0.35, n=3): return norm(mix(d, *[(i * 0.028, 1 - 0.15 * i, norm(band(white(0.12), 900 + 300 * i, 7500) * env(0.12, 0.003, 0.035))) for i in range(n)], (0, 0.6, thud(0.2, 190))))
def choir(notes, d=1.2):
    t = T(d)
    x = sum(sum(np.sin(2 * np.pi * f * k * (1 + 0.003 * np.sin(2 * np.pi * 5 * t + k)) * t) / k ** 1.3 for k in (1, 2, 3, 4)) for f in notes)
    return norm(x * np.minimum(t / 0.06, 1) * np.minimum((d - t) / (0.6 * d), 1))


def chord(notes, d=0.9, step=0.04, decay=0.26, bright=0.35):
    return norm(mix(d, *[(i * step, 0.7, norm(ping(max(0.1, d - i * step), f, decay, ((1, 1), (2, bright), (3, bright / 2), (4.2, 0.08))))) for i, f in enumerate(notes)]))


def magic(d=0.6, f=330): return norm(mix(d, (0, 1, norm(np.sin(2 * np.pi * f * T(d) + 6 * np.exp(-T(d) * 6) * np.sin(2 * np.pi * f * 1.5 * T(d))) * env(d, 0.003, 0.16))), (0, 0.8, norm(sweep(d, f * 5, f, 8) * env(d, 0.002, 0.1))), (0.02, 0.5, chord((f * 2, f * 3, f * 4), d - 0.02, 0.03, 0.14))))
def ghost(d=0.9): return norm(band(sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.05 * np.sin(2 * np.pi * (2 + i) * T(d)))) / SR) for i, f in enumerate((220, 233, 330, 349))) + 0.6 * moving(white(d), 500, 1700, 2.5)[:int(d * SR)], 150, 4000) * np.hanning(int(d * SR)) ** 0.6)
def deep(d=0.9): return norm(np.tanh(sweep(d, 190, 38, 8) * 3) * env(d, 0.001, d / 4.2) + 0.55 * norm(band(white(d), 200, 2600) * env(d, 0.001, 0.05)))
def quake(d=1.1): return norm(mix(d, (0, 1, deep(d)), (0, 0.9, stones(0.9, 0.55)), (0.08, 0.6, crackle(d - 0.1, 60, 200, 2200, True))))
def riser(d=CAST, lo=250, hi=5000): return norm(moving(white(d), lo, hi, 1.0) * np.linspace(0.12, 1, int(d * SR)) ** 1.6)


def strike(lead, hit, d=1.0, lead_at=0.0, lead_gain=0.75):
    """Wind-up from the gesture, contact exactly at STRIKE."""
    return mix(STRIKE + d, (lead_at, lead_gain, lead), (STRIKE, 1.25, hit))


def spell(lead, hit, d=1.2, gain=0.75): return mix(CAST + d, (0, gain, lead), (CAST, 1.25, hit))
def add(*xs): return norm(mix(max(len(x) for x in xs) / SR, *[(0, 1, x) for x in xs]))
def seq(d, *parts): return norm(mix(d, *parts))


# ------------------------------------------------------------- creatures
# id: (landing, attack, being hit, ability)
C = {
 'ember_spark': (seq(.5, (0, .8, thud(.2, 260)), (0, 1, flame(.5)), (.08, .6, yelp(.18, 900))),
                 strike(add(yelp(.2, 1000), swing(.3, 900, 6000)), add(flame(.5), thud(.25, 260)), .55),
                 add(flame(.35), yelp(.2, 1200)),
                 seq(1.0, (0, .8, crackle(.3, 260, 2500, 12000)), (.16, 1.2, add(deep(.6), flame(.7))))),
 'stoneguard': (add(stones(.8, .9), wood(.4, 3)), strike(stones(.3, 1.4), add(stones(.8, .75), deep(.5)), .8, .02, .5), stones(.5, 1.15),
                seq(.9, (0, 1, rec('ward_break', .75)), (0, .8, stones(.7, 1.2)), (.12, .8, metal(.6, 620)))),
 'wolf': (seq(1.5, (0, .8, thud(.25, 200)), (.02, 1, howl(1.2, 340))), strike(growl(.34, 105), add(bite(), claw(), growl(.3, 130)), .5), add(yelp(.24, 520), rec('bite_hit', 1.2)),
          seq(.8, (0, 1, growl(.6, 78)), (.05, .7, howl(.6, 420)))),
 'apprentice': (seq(.9, (0, .6, thud(.2, 240)), (0, 1, magic(.8, 392)), (.05, .5, rec('card_soft', .8))), strike(chord((523, 659, 784, 988), .34, .06, .1), magic(.8, 440), .8), add(magic(.35, 620), thud(.2, 240)),
                magic(.7, 523)),
 'drake': (seq(1.0, (0, .9, flap()), (.12, 1, flap()), (.18, 1, shriek(.45, 900))), strike(add(flap(.3), shriek(.3, 1000)), flame(.8), .8), add(shriek(.26, 1300), thud(.2, 230)),
           seq(.9, (0, .7, shriek(.2, 1100)), (.05, 1.1, flame(.8)))),
 'dryad': (seq(1.1, (0, .7, wood(.4, 4, 1.2)), (.04, 1, chord((587, 740, 880, 1175), 1.0, .07, .3))), strike(wood(.34, 6, 1.5), add(norm(band(white(.08), 1500, 12000) * env(.08, .0004, .012)), wood(.4, 4), rec('nature', 1.1)), .6), add(wood(.3, 3, 1.4), voice(.2, (420, 520, 380), rough=.1, breath=.3)),
           add(chord((587, 740, 880, 1175, 1480), 1.1, .07, .34), rec('heal', .9))),
 'panther': (seq(1.0, (0, .8, norm(moving(white(.4), 2600, 250) * env(.4, .05, .12))), (.12, 1, growl(.75, 66))), strike(norm(moving(white(.34), 300, 5500, 1.4) * np.linspace(.1, 1, int(.34 * SR)) ** 2), add(claw(.4, 4), roar(.5, 95), thud(.3, 150)), .6), add(growl(.3, 120), swing(.2)),
             seq(.6, (0, 1, ghost(.5)), (0, .8, swing(.3, 300, 7000)))),
 'beetle': (seq(.9, (0, 1, metal(.7, 520)), (.1, .7, crackle(.4, 90, 1800, 9000))), strike(add(norm(np.sign(np.sin(2 * np.pi * np.cumsum(90 + 260 * T(.34)) / SR)) * np.linspace(.2, 1, int(.34 * SR))), crackle(.34, 120, 1500, 8000)), add(metal(.8, 440), deep(.5)), .8, 0, .45), metal(.5, 760),
            seq(.9, (0, 1, rec('ward_break', .8)), (.05, 1, metal(.8, 380)), (.1, .8, growl(.5, 120)))),
 'firelord': (add(flame(1.1), deep(.9), roar(.9, 58)), strike(flame(.34), add(deep(.9), flame(1.0), stones(.6, .7)), 1.0), add(flame(.5), stones(.4, .9)),
              seq(1.3, (0, 1, flame(1.2)), (0, .9, norm(moving(white(1.2), 250, 2600, .7) * np.hanning(int(1.2 * SR)))), (.1, .7, deep(.8)))),
 'frostling': (add(ice(.9), chord((1047, 1397, 1760), .9, .05, .3)), strike(freeze(.34), ice(.9), .9), add(ice(.4), thud(.2, 220)), freeze(1.1)),
 'treant': (add(wood(.9, 9, .55), deep(.7)), strike(wood(.34, 5, .7), add(wood(.8, 8, .6), stones(.6, .7), deep(.6)), .9), wood(.5, 4, .7),
            add(chord((392, 494, 587, 784), 1.0, .08, .3), wood(.5, 5, 1.2))),
 'knight': (add(metal(.8, 560), choir((262, 330, 392), 1.0)), strike(add(swing(.34, 600, 7000), choir((330, 392), .34)), add(blade(.6), metal(.7, 680), deep(.4)), .8), metal(.5, 640),
            seq(1.2, (0, 1, choir((392, 494, 587, 784), 1.1)), (0, .9, metal(.7, 988)))),
 'necro': (seq(1.2, (0, .8, bones(.6, 14)), (0, 1, ghost(1.1)), (0, .8, deep(.7))), strike(ghost(.34), add(magic(.6, 165), ghost(.6), deep(.5)), .8), add(ghost(.35), thud(.2, 200)),
           seq(1.1, (0, 1, bones(.9, 26)), (.1, .8, ghost(.9)))),
 'gryphon': (seq(1.1, (0, 1, flap(.25)), (.14, 1, shriek(.7, 1450)), (.05, .7, thud(.3, 180))), strike(seq(.34, (0, .7, shriek(.3, 1700)), (.05, 1, swing(.29, 400, 8000))), add(claw(.4), zap(.7)), .8), add(shriek(.25, 1900), flap(.2)),
             thunder(1.2)),
 'golem': (quake(1.2), strike(add(stones(.34, .8), growl(.34, 45)), quake(1.1), 1.1, 0, .55), add(stones(.6, .7), thud(.3, 130)),
           seq(.9, (0, 1, deep(.6)), (.02, .9, chord((880, 932, 1245), .8, .02, .3)))),
 'familiar': (seq(.8, (0, .6, thud(.15, 300)), (0, 1, voice(.35, (700, 1150, 800), (1200, 2200, 3600), .15, .2)), (.1, .8, chord((988, 1319, 1661), .6, .05, .16))), strike(swing(.34, 900, 8000), seq(.5, (0, 1, claw(.25, 2)), (.0, .8, swing(.14, 2500, 9000)), (.1, .9, claw(.25, 2)), (.02, .6, magic(.4, 784))), .55), voice(.22, (900, 1400, 700), (1300, 2400, 3800), .2, .3),
              seq(.5, (0, 1, swing(.2, 900, 8000)), (.12, 1, swing(.2, 1200, 9500)))),
 'serpent': (add(hiss(.9), bubbles(.8)), strike(hiss(.36), add(bite(), wet(.5)), .6), add(hiss(.3), wet(.3)), add(bubbles(.9, 22), hiss(.7, 1600, 7000))),
 'dragon': (add(roar(1.6, 48), deep(1.2)), strike(roar(.36, 80), add(flame(1.3), roar(1.0, 55), deep(.9)), 1.4), add(roar(.5, 75), stones(.3, 1.1)),
            seq(1.9, (0, 1, roar(1.4, 46)), (.05, 1.1, flame(1.6)), (.05, .8, deep(1.2)))),
 'archmage': (add(choir((294, 440, 587, 740), 1.5), magic(1.0, 294)), strike(chord((587, 740, 880, 1175, 1480, 1760), .34, .045, .1), seq(1.0, (0, 1, magic(.8, 587)), (.07, .9, magic(.7, 740)), (.14, .9, magic(.7, 880)), (0, .6, deep(.5))), 1.0), add(magic(.4, 880), thud(.2, 220)),
              chord((1175, 1480, 1760, 2349), .8, .045, .24)),
 'demon': (add(roar(1.6, 38), quake(1.3), flame(1.2)), strike(add(roar(.36, 60), flame(.34)), add(blade(.5), quake(1.1), flame(1.1)), 1.3), add(roar(.5, 52), metal(.4, 420)),
           seq(1.8, (0, 1, quake(1.4)), (0, 1, flame(1.6)), (.1, .8, roar(1.2, 40)))),
 'phoenix': (add(choir((392, 494, 587, 784), 1.5), shriek(.9, 1250), flame(1.0)), strike(add(shriek(.36, 1500), swing(.34, 500, 8000)), add(flame(.9), choir((587, 784, 988), .9), thud(.4, 170)), 1.0), add(shriek(.3, 1700), flame(.3)),
             seq(1.7, (0, .9, flame(.8)), (.15, 1.1, choir((392, 523, 659, 784, 1047), 1.5)), (.3, .8, shriek(.8, 1350)))),
 'wyrm': (add(roar(1.6, 58), freeze(1.4), deep(1.1)), strike(roar(.36, 95), add(ice(1.1), norm(moving(white(1.0), 7000, 900, .6) * env(1.0, .02, .3)), roar(.8, 70)), 1.2), add(roar(.45, 90), ice(.4)),
          add(freeze(1.6), norm(moving(white(1.5), 500, 4200, 1.6) * np.hanning(int(1.5 * SR))))),
 'token_skeleton': (bones(.6, 14), strike(bones(.34, 8), add(blade(.4), bones(.4)), .5), bones(.35, 8), None),
 'token_wolf': (add(howl(1.0, 460), ghost(.9)), strike(ghost(.34), add(bite(), ghost(.5)), .6), add(yelp(.22, 700), ghost(.3)), None),
 'token_pebble': (stones(.5, 1.3), strike(stones(.2, 1.7), stones(.5, 1.1), .5, .1), stones(.35, 1.5), None),
}
# Later cards sit in their own table and are generated last, so the earlier files do not change.
def later():
    return {
     'saboteur': (seq(.9, (0, .8, thud(.2, 280)), (.02, 1, metal(.4, 1250)), (.14, .8, yelp(.2, 820)), (.2, .5, metal(.3, 1700))),
                  strike(add(yelp(.24, 900), norm(crackle(.34, 190, 2500, 11000))), add(zap(.5), deep(.5), metal(.4, 1400)), .7), add(yelp(.2, 1050), metal(.3, 1500)),
                  seq(1.0, (0, 1, zap(.5)), (.1, .9, norm(sweep(.6, 900, 70, 5) * env(.6, .002, .2))), (.05, .6, metal(.4, 1900)))),
     'sentinel': (add(metal(.8, 470), wet(.7), norm(moving(white(.9), 900, 3200, .8) * np.hanning(int(.9 * SR)))),
                  strike(add(norm(moving(white(.34), 500, 2600, .9) * np.linspace(.1, 1, int(.34 * SR))), metal(.2, 760)), add(metal(.7, 430), wet(.6), thud(.3, 150)), .8), add(metal(.45, 540), wet(.4)),
                  seq(1.2, (0, 1, metal(.6, 440)), (.09, .9, metal(.6, 494)), (.18, .9, metal(.7, 587)), (.1, .7, choir((147, 220, 294), 1.0)))),
     'warlord': (add(roar(.9, 74), thud(.5, 120), metal(.4, 380)), strike(add(growl(.34, 90), swing(.34, 300, 5200)), add(blade(.6), deep(.7), rec('bite_hit', .7)), .9), add(growl(.35, 105), thud(.25, 170)),
                 seq(1.4, (0, 1.1, roar(1.1, 82)), (.05, .8, howl(.9, 190)), (.0, .8, deep(.7)))),
    }


def make_creatures(table):
    for cid, parts in table.items():
        for kind, x in zip(('in', 'atk', 'def', 'abl'), parts):
            if x is not None:
                master(kind + '_' + cid, x, {'in': -10.5, 'atk': -9.5, 'def': -13.0, 'abl': -10.5}[kind])


make_creatures(C)

# ------------------------------------------------------------- spells
SP = {
 'fireball': spell(add(flame(.42), riser()), add(deep(1.0), flame(1.2), quake(.8)), 1.2),
 'bolt': spell(norm(crackle(.42, 240, 1200, 11000) * np.linspace(.1, 1, int(.42 * SR))), thunder(1.2), 1.2),
 'healing': spell(seq(.42, (0, 1, wood(.35, 4, 1.5)), (0, .8, chord((440, 587, 740), .42, .1, .2))), add(chord((587, 740, 880, 1175, 1480), 1.3, .07, .4), rec('heal', .8)), 1.3),
 'frost': spell(freeze(.42), seq(1.1, (0, 1, ice(.9)), (0, .9, freeze(1.0)), (.0, .8, thud(.3, 170))), 1.1),
 'meteor': spell(norm(moving(white(.42), 5500, 700, 1.2) * np.linspace(.1, 1, int(.42 * SR))), seq(1.9, (0, 1.1, quake(1.2)), (.09, 1, add(deep(1.0), flame(1.0))), (.19, 1, add(deep(1.1), flame(1.2)))), 1.9),
 'barrier': spell(riser(.42, 500, 3000), seq(1.2, (0, 1, metal(.9, 392)), (.05, .9, metal(.8, 588)), (.1, .9, metal(.9, 784)), (0, .8, choir((196, 294, 392), 1.1))), 1.2),
 'missiles': spell(chord((784, 988, 1175), .42, .11, .12), seq(1.0, *[(i * .085, 1, add(swing(.1, 1500, 8000), magic(.5, 520 + 110 * i))) for i in range(3)]), 1.0),
 'wisdom': spell(seq(.42, *[(i * .06, 1, rec('card_soft', .8 + .1 * i)) for i in range(6)]), add(choir((294, 370, 440, 587), 1.2), chord((1175, 1480, 1760), 1.0, .09, .3)), 1.2),
 'roots': spell(wood(.42, 7, 1.2), seq(1.0, (0, 1, wood(.9, 11, .8)), (0, .9, stones(.6, .8)), (.25, .8, wood(.5, 5, .5))), 1.0),
 'blessing': spell(choir((262, 330), .42), add(choir((392, 494, 587, 784), 1.5), chord((784, 988, 1175, 1568), 1.4, .06, .4), flap(.4, 900)), 1.5),
 'vortex': spell(norm(moving(white(.42), 4000, 220, 1.4) * np.linspace(.15, 1, int(.42 * SR))), seq(1.3, (0, 1.2, deep(1.0)), (0, 1, ghost(1.1)), (0, .8, norm(moving(white(.9), 2400, 160, 1.2) * env(.9, .005, .2)))), 1.3),
 'pack': spell(ghost(.42), seq(1.6, (0, 1, howl(1.2, 420)), (.16, .9, howl(1.2, 520)), (0, .6, thud(.3, 180))), 1.6),
 'thunderstorm': spell(norm(band(white(.42), 60, 600) * np.linspace(.1, 1, int(.42 * SR))), seq(1.8, (0, 1, thunder(1.2)), (.1, .9, thunder(1.2)), (.22, 1, thunder(1.4))), 1.8),
 'blizzard': spell(norm(moving(white(.42), 500, 3500, 1.8) * np.linspace(.2, 1, int(.42 * SR))), seq(1.7, (0, 1, norm(moving(white(1.6), 3200, 700, 1.8) * np.hanning(int(1.6 * SR)))), (0, 1, ice(.9)), (.12, .9, freeze(1.2))), 1.7),
 'rune_blade': spell(norm(ping(.42, 1500, .3)) * np.linspace(.1, 1, int(.42 * SR)), seq(1.1, (0, 1, blade(.8)), (0, .9, metal(.8, 1175)), (.12, .7, chord((1175, 1568, 2349), .8, .05, .3))), 1.1),
 'crystal': spell(chord((1319, 1568, 1976), .42, .1, .14), add(rec('ward_break', 1.5), chord((1976, 2637, 3136), .9, .05, .3)), .9),
 'solar': spell(add(choir((196, 294, 392), .42), riser(.42)), seq(2.4, (0, 1.2, quake(1.5)), (0, 1, flame(1.6)), (.1, .8, choir((392, 494, 587, 784), 1.8)), (.12, 1, deep(1.4))), 2.4),
 'power': spell(flame(.4), add(flame(.5), thud(.3, 220)), .6),
}
for cid, x in SP.items():
    master('sp_' + cid, x, -9.5)


# Handling: one unpitched sound per gesture. Paper for cards, felt for creatures.
def paper(d, lo, hi, peak): return norm(band(white(d), lo, hi) * np.interp(np.linspace(0, 1, int(d * SR)), (0, peak, 1), (0, 1, 0)) ** 1.6 * (0.8 + 0.2 * np.interp(np.arange(int(d * SR)), np.arange(0, int(d * SR), 900), rng.random(len(np.arange(0, int(d * SR), 900))))))
def soft(name, x, peak): save(name, x, 0.6, peak)


soft('lift', seq(.20, (0, 1, rec('card_soft', .85)), (0, .55, paper(.16, 700, 5200, .3))), .55)
soft('grab', seq(.18, (0, 1, norm(sweep(.16, 150, 85, 14) * env(.16, .004, .03))), (0, .45, paper(.13, 300, 1900, .25))), .60)
soft('ready', paper(.16, 1500, 6500, .45), .22)
soft('shimmer', norm(moving(white(.45), 3200, 8800, 1.6) * np.hanning(int(.45 * SR))), .40)
master('play', seq(.3, (0, 1, rec('card_soft', .7)), (0, .9, swing(.26, 400, 4200))), -12)
make_creatures(later())
