"""The living table: the arena without portraits, and the map of its wounds.

Usage: living_table.py portraits arena.webp   (once, on the painting with portraits)
       living_table.py wounds table_wounds.png
       living_table.py plate life_plate.webp
The map holds, for each point of the table: R the cracks, G when it gives way
(0 first, 1 last), B grain for fire, ice and roots, A one random value per tile.
"""
import sys

import cv2
import numpy as np


def feather(h, w, x0, y0, x1, y1, soft):
    m = np.zeros((h, w), np.float32)
    m[y0:y1, x0:x1] = 1
    return cv2.GaussianBlur(m, (0, 0), soft)[..., None]


def runner(im, x0, x1, y0, y1, drop, width):
    """A stretch of wall seen left to right, levelled, mirrored around the middle."""
    part = np.stack([np.roll(im[:, x], int(round(drop * (1 - (x - x0) / (x1 - x0)))), 0) for x in range(x0, x1)], 1)[y0:y1]
    half = cv2.resize(part, (width // 2, y1 - y0), interpolation=cv2.INTER_CUBIC)
    return np.concatenate([half[:, ::-1], half], 1)


def portraits(path):
    im = cv2.imread(path).astype(np.float32)
    h, w = im.shape[:2]
    out = im.copy()
    # The rival's side: the wall and its rail run on where the dragon was.
    top = im.copy()
    top[40:262, 424:662] = runner(im, 346, 424, 40, 262, 15, 238)
    out = out * (1 - (m := feather(h, w, 430, 0, 656, 254, 2.5))) + top * m
    # The player's side: cloth first, then the thin bar, then the rail of the hand.
    grain = im[262:380, 372:718]
    grain = grain - cv2.GaussianBlur(grain, (0, 0), 9)
    tile = grain[:108, :272]
    cloth = np.tile(tile, (h // 108 + 2, w // 272 + 2, 1))[:h, :w] * 0.8
    low = cv2.GaussianBlur(im, (0, 0), 6)
    mid = im.copy()
    for y in range(884, 1040):
        a, b = low[min(y, 1008) if y < 1034 else 1036, 384], low[min(y, 1008) if y < 1034 else 1036, 702]
        t = np.linspace(0, 1, 318)[:, None]
        mid[y, 384:702] = a * (1 - t) + b * t + cloth[y, 384:702]
    bar = cv2.resize(im[1010:1034, 360:392], (318, 24), interpolation=cv2.INTER_LINEAR)
    mid[1010:1034, 384:702] = bar
    rail = runner(im, 300, 388, 1036, 1134, -8, 310)
    mid[1036:1134, 388:698] = rail
    out = out * (1 - (m := feather(h, w, 392, 888, 694, 1128, 2.0))) + mid * m
    cv2.imwrite(path, np.clip(out, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 92])


def wounds(path):
    rng = np.random.default_rng(12)
    w, h, river = 512, 680, 0.452
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    def noise(cells, seed):
        r = np.random.default_rng(seed)
        total = np.zeros((h, w), np.float32)
        for o in range(4):
            c = cells * 2 ** o
            total += cv2.resize(r.random((c * h // w + 2, c + 2)).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC) / 2 ** o
        return (total - total.min()) / (total.max() - total.min())

    wx = xx + (noise(9, 1) - 0.5) * 46
    wy = yy + (noise(9, 2) - 0.5) * 46

    def cells(count, seed):
        r = np.random.default_rng(seed)
        pts = r.random((count, 2)) * (w, h)
        d1 = np.full((h, w), 1e9, np.float32)
        d2, idx = d1.copy(), np.zeros((h, w), int)
        for i, (px, py) in enumerate(pts):
            d = np.hypot(wx - px, wy - py)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            idx = np.where(near, i, idx)
            d1 = np.minimum(d1, d)
        return d2 - d1, idx, r.random(count)

    gap, idx, value = cells(95, 3)
    fine, _, _ = cells(420, 4)
    width = 1.6 + 3.2 * noise(14, 5)
    line = np.clip(1.25 - gap / width, 0, 1)
    line = np.maximum(line, np.clip(1.1 - fine / 1.7, 0, 1) * 0.55 * (noise(6, 6) > 0.52))
    # Each half gives way from its outer edge towards the river.
    v = yy / h
    depth = np.where(v < river, v / river, (0.74 - v) / (0.74 - river))
    side = np.minimum(xx, w - xx) / (w / 2)
    order = np.clip(0.62 * depth + 0.22 * side + 0.42 * (noise(5, 7) - 0.35), 0, 1)
    rgba = np.dstack([noise(22, 8), order, line, 0.1 + 0.9 * value[idx]])  # cv2 writes B, G, R, A
    cv2.imwrite(path, (np.clip(rgba, 0, 1) * 255).astype(np.uint8))


WINDOW = [(70, 44), (570, 44), (608, 88), (570, 132), (70, 132), (32, 88)]


def plate(path):
    """The golden frame of the life: bevelled metal lit from above, with a cut gem at each end."""
    k, w, h = 3, 640, 176
    def area(points, grow=0):
        m = np.zeros((h * k, w * k), np.uint8)
        cv2.fillPoly(m, [np.int32(np.array(points) * k)], 255)
        if grow:
            m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * grow * k + 1,) * 2))
        return m
    hole = area(WINDOW)
    body = area(WINDOW, 17)
    for x in (32, 608):   # horns that hold the gems
        body |= area([(x - 30, 88), (x, 46), (x + 30, 88), (x, 130)])
    for y, d in ((27, -1), (149, 1)):   # crests above and below
        body |= area([(262, y), (296, y + 7 * d), (320, y + 23 * d), (344, y + 7 * d), (378, y), (320, y - 6 * d)])
    metal = cv2.subtract(body, hole)
    edge = cv2.distanceTransform(metal, cv2.DIST_L2, 5) / k
    height = np.minimum(edge, 5) + 0.35 * np.minimum(np.maximum(edge - 5, 0), 4)
    height = cv2.GaussianBlur(height, (0, 0), 1.3 * k)
    gy, gx = np.gradient(height * k)
    light = (-gx * -0.45 + -gy * -0.85 + 0.62) / np.sqrt(gx ** 2 + gy ** 2 + 1)
    rng = np.random.default_rng(4)
    brushed = cv2.GaussianBlur(rng.normal(0, 1, light.shape).astype(np.float32), (0, 0), sigmaX=14 * k, sigmaY=0.5 * k)
    light = np.clip(light + brushed / brushed.std() * 0.025, 0, 1.25)
    stops = [0, 0.25, 0.5, 0.72, 0.95, 1.25]
    ramp = [(38, 14, 18), (104, 48, 22), (186, 104, 34), (232, 164, 62), (255, 220, 128), (255, 250, 218)]
    color = np.dstack([np.interp(light, stops, [c[n] for c in ramp]) for n in range(3)])
    groove = np.exp(-((edge - 8.0) / 1.0) ** 2) * (edge > 0)
    color *= 1 - 0.28 * groove[..., None]
    for x in (32, 608):   # ruby: four facets
        cut = [(x, 66), (x + 16, 88), (x, 110), (x - 16, 88)]
        color[area([(a + (a - x) * 0.3, 88 + (b - 88) * 1.25) for a, b in cut]) > 0] = (58, 16, 20)
        for n, tone in enumerate([(255, 132, 120), (150, 14, 38), (96, 6, 30), (226, 52, 70)]):
            color[area([cut[n], cut[(n + 1) % 4], (x, 88)]) > 0] = tone
        body |= area(cut)
    keep = cv2.subtract(body, hole)
    for x in (32, 608):
        keep |= area([(x, 60), (x + 21, 88), (x, 116), (x - 21, 88)])
    shadow = cv2.GaussianBlur(np.roll(body, 4 * k, 0), (0, 0), 5 * k).astype(np.float32) * 0.6
    inner = cv2.GaussianBlur(cv2.subtract(body, hole), (0, 0), 5 * k).astype(np.float32) * 0.75
    under = np.where(hole > 0, inner, shadow) / 255
    top = keep.astype(np.float32) / 255
    alpha = top + under * (1 - top)
    rgb = color * top[..., None]
    out = np.dstack([rgb[..., ::-1], alpha * 255])
    out = cv2.resize(out, (w, h), interpolation=cv2.INTER_AREA)
    out[..., :3] /= np.maximum(out[..., 3:] / 255, 1e-3)
    cv2.imwrite(path, np.clip(out, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 95])


{'plate': plate, 'portraits': portraits, 'wounds': wounds}[sys.argv[1]](sys.argv[2])
