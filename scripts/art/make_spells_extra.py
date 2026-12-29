"""Painting for the spell that came after the first sixteen: the undertow of the river.

Usage: make_spells_extra.py godot/tavern_assets/spells_extra.png   (repository root)
Source: the project's own sheet (assets/v2/cards.png), over a painted night at sea.
"""
import sys
import numpy as np
from PIL import Image, ImageEnhance, ImageFilter

N = 640
old = Image.open('godot/assets/v2/cards.png').convert('RGB')
w, h = old.width / 5, old.height / 2
wave = old.crop((int(w * 1.03), int(h * 1.03), int(w * 1.97), int(h * 1.95))).resize((N, N), Image.LANCZOS)
yy, xx = np.mgrid[0:N, 0:N] / N
rng = np.random.default_rng(7)
moon = np.exp(-(((xx - .76) ** 2 + (yy - .20) ** 2) / .0042) ** 3)
halo = np.exp(-((xx - .76) ** 2 + (yy - .20) ** 2) * 9)
cloud = np.asarray(Image.fromarray((rng.random((9, 14)) * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC), float) / 255
cloud = cloud * np.clip(1.1 - yy * 1.5, 0, 1)
sky = np.stack([14 + 34 * halo + 34 * cloud, 34 + 84 * halo + 46 * cloud + 26 * yy, 74 + 96 * halo + 62 * cloud + 20 * yy], -1)
sky += moon[..., None] * np.array([215, 225, 200])
# The sea below, with the path of the moon broken by the ripples.
sea = np.clip((yy - .70) * 14, 0, 1)
ripple = np.sin(yy * 210 + 3 * np.sin(xx * 17)) * .5 + .5
path = np.exp(-((xx - .74) / .13) ** 2) * ripple ** 3
water = np.stack([6 + 120 * path, 58 + 130 * path + 16 * ripple, 82 + 110 * path + 16 * ripple], -1)
back = sky * (1 - sea[..., None]) + water * sea[..., None]
light = np.asarray(wave, float)
cover = np.clip(np.asarray(wave.convert('L').filter(ImageFilter.GaussianBlur(5)), float) / 62, 0, 1)[..., None]
out = back * (1 - cover) + (light * 1.08 + 6) * cover
out = np.maximum(out, light)
image = Image.fromarray(out.clip(0, 255).astype(np.uint8))
image = ImageEnhance.Color(image).enhance(1.12).filter(ImageFilter.UnsharpMask(2, 60, 2))
image.resize((314, 314), Image.LANCZOS).save(sys.argv[1])
