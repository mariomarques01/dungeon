"""Paintings for the creatures that shared one with another card.

Usage: make_creatures_extra.py godot/tavern_assets/creatures_extra.png

Cells of 256, side by side: living spark, spectral wolf, enchanted pebble.
Sources: the project's own sheets (assets/v2/cards.png and tavern_assets/creatures.png).
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageChops

N = 256
big = Image.open('godot/tavern_assets/creatures.png').convert('RGB')
old = Image.open('godot/assets/v2/cards.png').convert('RGB')
W = big.width / 5


def cell(i, box=(0, 0, 1, 1)):
    x, y = i % 5 * W, i // 5 * W
    return big.crop((int(x + box[0] * W), int(y + box[1] * W), int(x + box[2] * W), int(y + box[3] * W))).resize((N * 2, N * 2), Image.LANCZOS)


# Living spark: the old comet over a dusk sky, with a face in the core.
w, h = old.width / 5, old.height / 2
comet = old.crop((int(w * 1.03), int(h * .03), int(w * 1.97), int(h * .97))).resize((N * 2, N * 2), Image.LANCZOS)
yy, xx = np.mgrid[0:N * 2, 0:N * 2] / (N * 2)
sky = np.stack([70 - 40 * yy + 90 * np.exp(-((xx - .35) ** 2 + (yy - .65) ** 2) * 5), 26 + 18 * (1 - yy) + 22 * np.exp(-((xx - .35) ** 2 + (yy - .65) ** 2) * 5), 78 - 40 * yy], -1)
spark = ImageChops.screen(Image.fromarray(sky.clip(0, 255).astype(np.uint8)), comet)
face = Image.new('L', spark.size)
d = ImageDraw.Draw(face)
cx, cy = 180, 335
for s in (-1, 1):
    d.polygon([(cx + s * 14, cy - 2), (cx + s * 58, cy - 34), (cx + s * 50, cy + 14), (cx + s * 28, cy + 18)], fill=255)
d.polygon([(cx - 34, cy + 38), (cx - 12, cy + 46), (cx + 12, cy + 46), (cx + 34, cy + 38), (cx + 14, cy + 66), (cx - 14, cy + 66)], fill=255)
spark = Image.composite(Image.new('RGB', spark.size, (96, 20, 8)), spark, face.filter(ImageFilter.GaussianBlur(3)))
eyes = Image.new('L', spark.size)
d = ImageDraw.Draw(eyes)
for s in (-1, 1):
    d.ellipse([cx + s * 36 - 8, cy - 16, cx + s * 36 + 8, cy + 6], fill=255)
spark = Image.composite(Image.new('RGB', spark.size, (255, 250, 200)), spark, eyes.filter(ImageFilter.GaussianBlur(1.5)))

# Spectral wolf: turned to the other side, light comes from the body and the fur unravels upwards.
wolf = cell(2, (.05, 0, .95, .9)).transpose(Image.FLIP_LEFT_RIGHT)
g = np.asarray(wolf.convert('L').filter(ImageFilter.GaussianBlur(1)), float) / 255
lines = np.asarray(wolf.convert('L').filter(ImageFilter.FIND_EDGES).filter(ImageFilter.GaussianBlur(1.6)), float) / 255
body = np.exp(-(((xx - .47) / .36) ** 2 + ((yy - .58) / .46) ** 2) ** 2)
v = (g ** 1.5 * 1.0 + lines * 1.7) * (.10 + .90 * body)
trail = np.asarray(Image.fromarray((v.clip(0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9)), float) / 255
rise = sum(np.roll(trail, (-22 * k, int(9 * np.sin(k * 1.7))), (0, 1)) * .5 ** k for k in range(1, 6))
ghost = np.stack([16 + 120 * v + 40 * rise, 20 + 215 * v + 120 * rise, 58 + 235 * v + 190 * rise], -1)
ghost = Image.fromarray(ghost.clip(0, 255).astype(np.uint8))

# Pebble: only a head that rolled away, on a night of blue moss.
stone = cell(1, (.36, .10, .88, .62))
a = np.asarray(stone, float)
light = np.exp(-(((xx - .5) / .55) ** 2 + ((yy - .5) / .50) ** 2) ** 3)[..., None]
grey = a.mean(-1, keepdims=True)
warm = (grey * .55 + a * .45) * np.array([1.10, .98, .84])
pebble = Image.fromarray((warm * (.22 + .78 * light) + (1 - light) * np.array([30, 22, 46])).clip(0, 255).astype(np.uint8))
pebble = ImageEnhance.Contrast(pebble).enhance(1.12)

sheet = Image.new('RGB', (N * 3, N))
for i, p in enumerate((spark, ghost, pebble)):
    sheet.paste(p.resize((N, N), Image.LANCZOS), (i * N, 0))
sheet.save(sys.argv[1])
