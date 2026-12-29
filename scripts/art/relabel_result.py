"""Writes VOLTAR AO MENU on the home plates of the result. Usage: relabel_result.py  (repository root)

Run after make_result_art.py: the old words are painted in the source image."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

BASE = 'godot/tavern_assets/result/'
for name, (x0, y0, x1, y1) in {'victory': (306, 738, 744, 820), 'defeat': (346, 602, 784, 680)}.items():
    im = Image.open(BASE + name + '_plates.webp').convert('RGBA')
    px = np.asarray(im).astype(np.float32).copy()
    left, right = px[y0:y1, x0 - 8:x0, :3].mean(1), px[y0:y1, x1:x1 + 8, :3].mean(1)
    t = np.linspace(0, 1, x1 - x0)[None, :, None]
    px[y0:y1, x0:x1, :3] = left[:, None] * (1 - t) + right[:, None] * t + np.random.default_rng(3).normal(0, 2, (y1 - y0, x1 - x0, 1))
    im = Image.fromarray(px.clip(0, 255).astype(np.uint8), 'RGBA')
    size = 60
    while True:
        font = ImageFont.truetype('godot/assets/title.ttf', size)
        if font.getlength('VOLTAR AO MENU') <= x1 - x0 - 24:
            break
        size -= 1
    at = ((x0 + x1) // 2, (y0 + y1) // 2)
    light = Image.new('RGBA', im.size)
    ImageDraw.Draw(light).text((at[0], at[1] + 2), 'VOLTAR AO MENU', font=font, fill=(255, 226, 150, 170), anchor='mm', stroke_width=1)
    im.alpha_composite(light.filter(ImageFilter.GaussianBlur(1.2)))
    ImageDraw.Draw(im).text(at, 'VOLTAR AO MENU', font=font, fill=(62, 24, 12, 255), anchor='mm', stroke_width=1, stroke_fill=(62, 24, 12, 255))
    im.save(BASE + name + '_plates.webp', quality=92)
