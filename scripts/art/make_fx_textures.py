"""Noise and particle textures for tavern_vfx.gd. Usage: make_fx_textures.py OUT_DIR"""
import sys, os, math
import numpy as np, cv2, cairocffi as cairo

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(11)
N = 256


def tile_noise(cells):
    g = rng.random((cells, cells), dtype=np.float32)
    g = np.pad(g, 4, mode='wrap')
    k = N // cells
    big = cv2.resize(g, None, fx=k, fy=k, interpolation=cv2.INTER_CUBIC)
    return big[4 * k:4 * k + N, 4 * k:4 * k + N]


def fbm(start, octaves):
    total = sum(tile_noise(start * 2 ** i) * 0.55 ** i for i in range(octaves))
    # Equalized histogram: thresholds in the shader then map to covered area.
    order = np.argsort(np.argsort(total.ravel())).reshape(N, N)
    return order.astype(np.float32) / (N * N)


pts = rng.random((26, 2)) * N
pts = np.concatenate([pts + np.array([dx, dy]) * N for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
yy, xx = np.mgrid[0:N, 0:N]
d = np.sort(np.stack([np.hypot(xx - x, yy - y) for x, y in pts]), axis=0)
cracks = np.clip((d[1] - d[0]) / 26, 0, 1)
noise = np.dstack([cracks, fbm(8, 5), fbm(4, 6)])  # BGR on disk: B cracks, G fine, R soft
cv2.imwrite(os.path.join(OUT, 'noise.png'), (noise * 255).astype(np.uint8))

C = 64
sheet = cairo.ImageSurface(cairo.FORMAT_ARGB32, C * 8, C)
c = cairo.Context(sheet)


def cell(i, draw):
    c.save()
    c.rectangle(i * C, 0, C, C)
    c.clip()
    c.translate(i * C + C / 2, C / 2)
    draw()
    c.restore()


def soft(r, stops):
    g = cairo.RadialGradient(0, 0, 0, 0, 0, r)
    for o, a in stops:
        g.add_color_stop_rgba(o, 1, 1, 1, a)
    c.set_source(g)
    c.paint()


def poly(points, shade=1.0, a=1.0):
    c.set_source_rgba(shade, shade, shade, a)
    c.move_to(*points[0])
    for p in points[1:]:
        c.line_to(*p)
    c.close_path()
    c.fill()


def streak():
    c.scale(1, 0.13)
    soft(31, [(0, 1), (0.35, 0.8), (1, 0)])


def shard():
    poly([(-28, 0), (4, -9), (29, 0), (4, 9)], 0.72)
    poly([(-28, 0), (4, -9), (29, 0)], 1.0)


def leaf():
    c.set_source_rgba(0.95, 0.95, 0.95, 1)
    c.move_to(-28, 6)
    c.curve_to(-10, -22, 16, -16, 29, -6)
    c.curve_to(14, 16, -8, 20, -28, 6)
    c.fill()
    c.set_source_rgba(0.55, 0.55, 0.55, 1)
    c.set_line_width(2)
    c.move_to(-28, 6)
    c.curve_to(-8, 2, 10, -4, 27, -6)
    c.stroke()


def rock():
    poly([(-22, 8), (-16, -14), (4, -22), (22, -6), (18, 14), (-4, 22)], 0.62)
    poly([(-16, -14), (4, -22), (22, -6), (2, -2)], 1.0)
    poly([(-22, 8), (-16, -14), (2, -2), (-4, 22)], 0.8)


def star():
    soft(30, [(0, 0.9), (0.2, 0.35), (1, 0)])
    pts = []
    for i in range(8):
        r = 30 if i % 2 == 0 else 4
        pts.append((r * math.cos(i * math.pi / 4), r * math.sin(i * math.pi / 4)))
    poly(pts)


def smoke():
    for i in range(9):
        c.save()
        a = i * 2.4
        c.translate(11 * math.cos(a), 11 * math.sin(a))
        soft(19, [(0, 0.34), (0.5, 0.2), (1, 0)])
        c.restore()


def cross():
    soft(30, [(0, 0.45), (1, 0)])
    c.set_source_rgba(1, 1, 1, 1)
    c.rectangle(-5, -18, 10, 36)
    c.rectangle(-18, -5, 36, 10)
    c.fill()


for i, draw in enumerate((streak, lambda: soft(31, [(0, 1), (0.18, 0.85), (0.45, 0.25), (1, 0)]), shard, leaf, rock, star, smoke, cross)):
    cell(i, draw)
sheet.write_to_png(os.path.join(OUT, 'particles.png'))
