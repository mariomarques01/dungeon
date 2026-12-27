"""Splits the victory and defeat paintings into a background and loose plates.

The plates keep their proportions on any screen; only the background stretches.
The painted numbers and the chest name are removed, because the game writes them.
Usage: make_result_art.py VICTORY.png DEFEAT.png OUT_DIR
"""
import sys
import cv2
import numpy as np

rng = np.random.default_rng(3)
OUT = sys.argv[3]
SPECS = {
    'victory': dict(src=sys.argv[1], middle=(690, 1530),
                    erase=[(200, 706, 284, 764), (612, 706, 672, 764), (228, 1044, 348, 1102), (584, 1044, 710, 1102), (362, 1236, 648, 1296)],
                    plates=dict(trophies=(46, 684, 896, 802), rewards=(54, 802, 890, 1210), chest=(88, 1208, 852, 1384), home=(154, 1390, 786, 1528))),
    'defeat': dict(src=sys.argv[2], middle=(620, 1334),
                   erase=[(240, 654, 327, 712), (645, 654, 706, 712), (318, 1014, 400, 1062), (630, 1014, 712, 1062)],
                   plates=dict(trophies=(94, 624, 930, 754), rewards=(134, 754, 890, 1186), home=(150, 1186, 872, 1332))),
}


def erase(im, box):
    """Rebuild a strip from the clean columns beside it; horizontal lines survive."""
    x0, y0, x1, y1 = box
    a = im[y0:y1, x0 - 7:x0].mean(1, keepdims=True)
    b = im[y0:y1, x1:x1 + 7].mean(1, keepdims=True)
    t = np.linspace(0, 1, x1 - x0)[None, :, None]
    im[y0:y1, x0:x1] = a * (1 - t) + b * t + rng.normal(0, 1.4, (y1 - y0, x1 - x0, 1))


def feather(h, w, r=9):
    y = np.minimum(np.arange(h), np.arange(h)[::-1])[:, None]
    x = np.minimum(np.arange(w), np.arange(w)[::-1])[None]
    return np.clip(np.minimum(y, x) / r, 0, 1)


for name, spec in SPECS.items():
    im = cv2.imread(spec['src'])[..., :3].astype(np.float32)
    h, w = im.shape[:2]
    for box in spec['erase']:
        erase(im, box)
    if name == 'defeat':
        # Ribbon without its title, for the draw.
        x0, y0, x1, y1 = 205, 372, 822, 500
        v = np.linspace(0, 1, y1 - y0)[:, None, None]
        shade = 0.75 + 0.45 * np.sin(v * np.pi)
        folds = cv2.GaussianBlur(rng.normal(0, 1, (y1 - y0, x1 - x0)).astype(np.float32), (0, 0), 5)[..., None]
        ribbon = (np.array([14, 9, 112], np.float32) * shade * (1 + folds * 1.6)).clip(0, 255).astype(np.uint8)
        a = (feather(y1 - y0, x1 - x0, 26) * 255).astype(np.uint8)
        cv2.imwrite(f'{OUT}/ribbon.webp', np.dstack([ribbon, a]), [cv2.IMWRITE_WEBP_QUALITY, 90])
    height = sum(b[3] - b[1] for b in spec['plates'].values()) + 4 * len(spec['plates'])
    atlas = np.zeros((height, w, 4), np.uint8)
    y = 0
    for key, (x0, y0, x1, y1) in spec['plates'].items():
        a = feather(y1 - y0, x1 - x0) * 255
        atlas[y:y + y1 - y0, x0:x1] = np.dstack([im[y0:y1, x0:x1], a]).clip(0, 255)
        print(name, key, 'atlas_y', y, 'box', (x0, y0, x1, y1))
        y += y1 - y0 + 4
    cv2.imwrite(f'{OUT}/{name}_plates.webp', atlas, [cv2.IMWRITE_WEBP_QUALITY, 90])
    # Head with soft edges, for the wide layout.
    mask = np.zeros((h, w), np.uint8)
    for x0, y0, x1, y1 in spec['plates'].values():
        mask[y0:y1, x0 - 4:x1 + 4] = 255
    s = 8
    small = cv2.resize(im, (w // s, h // s), interpolation=cv2.INTER_AREA).clip(0, 255).astype(np.uint8)
    sm = cv2.dilate(cv2.resize(mask, (w // s, h // s), interpolation=cv2.INTER_NEAREST), np.ones((3, 3)))
    fill = cv2.inpaint(small, sm, 6, cv2.INPAINT_TELEA).astype(np.float32)
    fill = cv2.resize(cv2.GaussianBlur(fill, (0, 0), 5), (w, h), interpolation=cv2.INTER_CUBIC)
    # The glow of the plates leaks into the fill: pull it back to dark stone.
    fill = fill * 0.45 + np.array([24, 17, 22], np.float32) * 0.55 + rng.normal(0, 2.2, (h, w, 1))
    soft = cv2.GaussianBlur(mask.astype(np.float32) / 255, (0, 0), 5)[..., None]
    cv2.imwrite(f'{OUT}/{name}.jpg', (im * (1 - soft) + fill * soft).clip(0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90])
