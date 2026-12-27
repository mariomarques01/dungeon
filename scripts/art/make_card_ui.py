"""Renders the card frame atlas: metal, enamel, gems and ability icons.

Everything is drawn from shapes in this file (no external artwork).
Usage: python3 scripts/art/make_card_ui.py godot/tavern_assets/premium
Needs numpy, scipy, opencv-python and cairocffi.
"""
import math, sys, os
import numpy as np, cv2, cairocffi as cairo
from scipy import ndimage as ndi

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
S = 2  # supersampling
rng = np.random.default_rng(7)

ELEMENTS = ['fire', 'water', 'earth', 'wind', 'nature']
ENAMEL = {'fire': (0.62, 0.10, 0.04), 'water': (0.03, 0.29, 0.62), 'earth': (0.42, 0.25, 0.09),
          'wind': (0.27, 0.20, 0.66), 'nature': (0.08, 0.40, 0.14)}
BRIGHT = {'fire': (1.0, 0.56, 0.20), 'water': (0.42, 0.86, 1.0), 'earth': (1.0, 0.80, 0.42),
          'wind': (0.74, 0.70, 1.0), 'nature': (0.66, 1.0, 0.42)}
GOLD = [(0.10, 0.05, 0.02), (0.38, 0.21, 0.06), (0.78, 0.52, 0.17), (1.0, 0.83, 0.42), (1.0, 0.98, 0.82)]
SILVER = [(0.06, 0.07, 0.11), (0.24, 0.27, 0.36), (0.53, 0.58, 0.70), (0.83, 0.88, 0.96), (1, 1, 1)]


def mask(w, h, draw):
    surf = cairo.ImageSurface(cairo.FORMAT_A8, w * S, h * S)
    ctx = cairo.Context(surf)
    ctx.scale(S, S)
    ctx.set_source_rgba(1, 1, 1, 1)
    draw(ctx)
    surf.flush()
    a = np.frombuffer(surf.get_data(), np.uint8).reshape(h * S, surf.get_stride())[:, :w * S]
    return a.astype(np.float32) / 255


def noise(h, w, scale):
    n = rng.random((max(2, int(h / scale)), max(2, int(w / scale))), dtype=np.float32)
    return cv2.resize(n, (w, h), interpolation=cv2.INTER_CUBIC)


def ramp(v, stops):
    v = np.clip(v, 0, 1) * (len(stops) - 1)
    i = np.minimum(v.astype(int), len(stops) - 2)
    f = (v - i)[..., None]
    p = np.array(stops, np.float32)
    return p[i] * (1 - f) + p[i + 1] * f


def over(dst, rgb, a):
    a = np.clip(a, 0, 1)[..., None]
    out_a = a + dst[..., 3:] * (1 - a)
    col = rgb * a + dst[..., :3] * dst[..., 3:] * (1 - a)
    dst[..., :3] = np.where(out_a > 1e-5, col / np.maximum(out_a, 1e-5), 0)
    dst[..., 3:] = out_a


def bevel(m, width, stops=GOLD, rounded=True, shine=1.0):
    """Lit metal from a mask: the height rises with the distance to the edge."""
    d = ndi.distance_transform_edt(m > 0.5).astype(np.float32) / S
    x = np.clip(d / width, 0, 1)
    height = (np.sqrt(np.clip(1 - (1 - x) ** 2, 0, 1)) if rounded else x) * width
    height = cv2.GaussianBlur(height, (0, 0), 0.9 * S)
    height += (noise(*m.shape, 5 * S) - 0.5) * 0.22 + (noise(*m.shape, 1.6 * S) - 0.5) * 0.10
    gy, gx = np.gradient(height * S)
    n = np.dstack([-gx, -gy, np.full_like(gx, 1.1)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    light = np.array([-0.45, -0.72, 0.53])
    light /= np.linalg.norm(light)
    diff = np.clip(n @ light, 0, 1)
    half = light + np.array([0, 0, 1])
    half /= np.linalg.norm(half)
    spec = np.clip(n @ half, 0, 1) ** 26
    yy = np.linspace(0, 1, m.shape[0])[:, None]
    sky = 0.10 * np.sin(yy * 9 + n[..., 0] * 3)
    return ramp(0.10 + 0.72 * diff + sky + shine * 0.40 * spec, stops)


def shadow(dst, m, blur, alpha, dy=0):
    s = cv2.GaussianBlur(m, (0, 0), blur * S)
    if dy:
        s = np.roll(s, int(dy * S), 0)
    over(dst, np.zeros(3, np.float32), s * alpha)


def rounded(c, x, y, w, h, r):
    c.new_sub_path()
    for cx, cy, a in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
        c.arc(cx, cy, r, math.radians(a), math.radians(a + 90))
    c.close_path()


def chamfer(c, x, y, w, h, k):
    pts = [(x + k, y), (x + w - k, y), (x + w, y + k), (x + w, y + h - k), (x + w - k, y + h), (x + k, y + h), (x, y + h - k), (x, y + k)]
    poly(c, pts)


def poly(c, pts):
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.close_path()


def finish(img):
    h, w = img.shape[0] // S, img.shape[1] // S
    p = img.copy()
    p[..., :3] *= p[..., 3:]
    p = cv2.resize(p, (w, h), interpolation=cv2.INTER_AREA)
    p[..., :3] = np.where(p[..., 3:] > 1e-4, p[..., :3] / np.maximum(p[..., 3:], 1e-4), 0)
    return np.clip(p * 255 + 0.5, 0, 255).astype(np.uint8)


def gem(dst, m, base, bright, facets):
    """Faceted stone with a rim light and a small highlight."""
    h, w = m.shape
    ys, xs = np.nonzero(m > 0.5)
    cx, cy, r = xs.mean(), ys.mean(), max(np.ptp(xs), np.ptp(ys)) / 2
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    a = np.arctan2(yy - cy, xx - cx)
    q = np.hypot(xx - cx, yy - cy) / r
    k = np.floor((a / (2 * math.pi) + 0.5) * facets)
    fa = (k + 0.5) / facets * 2 * math.pi - math.pi
    face = 0.5 + 0.5 * np.cos(fa + math.radians(125))
    inner = q < 0.52
    v = np.where(inner, 0.66 - (yy - cy) / r * 0.35, 0.18 + 0.62 * face)
    col = ramp(v, [tuple(x * 0.18 for x in base), base, tuple((x + y) / 2 for x, y in zip(base, bright)), bright, (1, 1, 1)])
    over(dst, col, m)
    hl = np.exp(-(((xx - cx + r * 0.32) / (r * 0.24)) ** 2 + ((yy - cy + r * 0.48) / (r * 0.12)) ** 2))
    over(dst, np.ones(3, np.float32), hl * m * 0.75)


# ---------------------------------------------------------------- card frame
W, H = 400, 597


def make_frame(element, spell):
    img = np.zeros((H * S, W * S, 4), np.float32)
    stops = SILVER if spell else GOLD

    def outline(c, inset):
        if spell:
            chamfer(c, 5 + inset, 5 + inset, W - 10 - 2 * inset, H - 10 - 2 * inset, 40 - inset * 0.5)
        else:
            rounded(c, 5 + inset, 5 + inset, W - 10 - 2 * inset, H - 10 - 2 * inset, 38 - inset * 0.7)

    def window(c, grow=0):
        x, y, w, h = 27 - grow, 27 - grow, W - 54 + 2 * grow, 300 + 2 * grow
        if spell:
            chamfer(c, x, y, w, h, 26)
        else:
            rounded(c, x, y, w, h, 24)

    body = mask(W, H, lambda c: (outline(c, 0), c.fill()))
    hole = mask(W, H, lambda c: (window(c), c.fill()))
    # Dark enamel body with a diagonal weave.
    base = np.array(ENAMEL[element], np.float32)
    yy, xx = np.mgrid[0:H * S, 0:W * S].astype(np.float32) / S
    weave = 0.5 + 0.5 * np.sin((xx + yy) * 0.30) * np.sin((xx - yy) * 0.30)
    depth = 0.55 + 0.35 * (1 - yy / H) + 0.16 * weave + 0.22 * (noise(H * S, W * S, 40 * S) - 0.5)
    over(img, base * depth[..., None], body)
    # Rules panel: smoked glass.
    panel = mask(W, H, lambda c: (rounded(c, 26, 352, W - 52, 158, 16), c.fill()))
    glow = np.clip(1 - np.abs(yy - 360) / 170, 0, 1)
    over(img, np.array([0.045, 0.040, 0.065], np.float32) + base * 0.24 * glow[..., None], panel * 0.96)
    edge = mask(W, H, lambda c: (rounded(c, 26, 352, W - 52, 158, 16), c.set_line_width(2), c.stroke()))
    over(img, np.array(BRIGHT[element], np.float32), edge * 0.45)
    # Metal rails around the card and around the picture.
    rail = mask(W, H, lambda c: (outline(c, 0), outline(c, 13), c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD), c.fill()))
    ring = mask(W, H, lambda c: (window(c, 8), window(c, -1), c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD), c.fill()))

    def ornaments(c):
        for sx in (0, 1):
            c.save()
            if sx:
                c.translate(W, 0)
                c.scale(-1, 1)
            # Side clasps and lower scrolls.
            poly(c, [(3, 292), (20, 300), (24, 336), (20, 372), (3, 380), (12, 336)])
            c.fill()
            c.set_line_width(5)
            c.move_to(20, 498)
            c.curve_to(34, 520, 70, 512, 92, 540)
            c.stroke()
            c.move_to(108, 578)
            c.curve_to(120, 552, 150, 556, 160, 572)
            c.stroke()
            c.restore()
        poly(c, [(200, 562), (222, 578), (200, 595), (178, 578)])
        c.fill()

    orn = mask(W, H, ornaments)
    for m, width in ((rail, 6.5), (ring, 4.5), (orn, 4)):
        shadow(img, m, 3.5, 0.55, 2)
        over(img, bevel(m, width, stops), m)
    # Punch the picture and shade its border.
    vign = cv2.GaussianBlur(1 - hole, (0, 0), 9 * S)
    img[..., 3] *= 1 - hole
    over_hole = np.zeros_like(img)
    over(over_hole, np.zeros(3, np.float32), hole * np.clip(vign * 1.25, 0, 0.8))
    img = np.where((hole > 0.999)[..., None], over_hole, img)
    part = (hole > 0) & (hole <= 0.999)
    img[part, 3] = np.maximum(img[part, 3], over_hole[part, 3])

    # Name plate across the bottom of the picture.
    def plate(c, g=0):
        c.move_to(14 - g, 322)
        c.curve_to(60, 306 - g, 130, 303 - g, 200, 303 - g)
        c.curve_to(270, 303 - g, 340, 306 - g, W - 14 + g, 322)
        c.line_to(W - 24 + g, 344)
        c.line_to(W - 14 + g, 366)
        c.curve_to(340, 354 + g, 270, 351 + g, 200, 351 + g)
        c.curve_to(130, 351 + g, 60, 354 + g, 14 - g, 366)
        c.line_to(24 - g, 344)
        c.close_path()

    outer = mask(W, H, lambda c: (plate(c, 5), c.fill()))
    inner = mask(W, H, lambda c: (plate(c, -1), c.fill()))
    shadow(img, outer, 5, 0.75, 3)
    over(img, bevel(outer, 5, stops), outer)
    tone = np.clip((yy - 303) / 48, 0, 1)[..., None]
    enamel = base * (1.35 - tone) + 0.03
    over(img, enamel * (0.92 + 0.16 * noise(H * S, W * S, 7 * S))[..., None], inner)
    over(img, np.ones(3, np.float32), inner * np.clip(1 - np.abs(yy - 311) / 5, 0, 1) * 0.20)
    return finish(img)


def make_unit(element):
    w, h = 200, 300
    img = np.zeros((h * S, w * S, 4), np.float32)
    inner = mask(w, h, lambda c: (rounded(c, 14, 14, w - 28, h - 28, 17), c.fill()))
    yy = (np.mgrid[0:h * S, 0:w * S][0] / S).astype(np.float32)
    vign = cv2.GaussianBlur(1 - inner, (0, 0), 7 * S)
    over(img, np.zeros(3, np.float32), inner * np.clip(vign * 1.1 + np.clip((yy - 205) / 80, 0, 0.75), 0, 0.85))
    ring = mask(w, h, lambda c: (rounded(c, 2, 2, w - 4, h - 4, 26), rounded(c, 15, 15, w - 30, h - 30, 16), c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD), c.fill()))
    over(img, bevel(ring, 6.5), ring)
    line = mask(w, h, lambda c: (rounded(c, 8.5, 8.5, w - 17, h - 17, 21), c.set_line_width(4.2), c.stroke()))
    over(img, np.array(BRIGHT[element], np.float32) * 0.92, line * 0.95)
    return finish(img)


def make_crest():
    """Legendary crown that overlaps the top of a frame."""
    w, h = 400, 150
    img = np.zeros((h * S, w * S, 4), np.float32)

    def wings(c):
        for sx in (0, 1):
            c.save()
            if sx:
                c.translate(w, 0)
                c.scale(-1, 1)
            for i in range(5):
                y = 92 - i * 13
                c.move_to(178, 96 - i * 3)
                c.curve_to(140, y - 4, 112 - i * 4, y + 8, 78 + i * 15, y - 20 + i * 1)
                c.curve_to(112, y + 2 - 2 * i, 140, y - 18, 182, 74 - i * 4)
                c.close_path()
                c.fill()
            c.restore()
        poly(c, [(200, 4), (218, 44), (242, 72), (218, 104), (200, 122), (182, 104), (158, 72), (182, 44)])
        c.fill()

    m = mask(w, h, wings)
    shadow(img, m, 5, 0.7, 3)
    over(img, bevel(m, 5), m)
    return finish(img)


# ---------------------------------------------------------------- icons
N = 128


def glyph(name, c):
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.translate(64, 64)
    if name == 'fire':
        c.move_to(2, -40)
        c.curve_to(6, -20, 30, -8, 27, 16)
        c.curve_to(25, 34, 10, 38, 0, 38)
        c.curve_to(-14, 38, -28, 28, -27, 10)
        c.curve_to(-26, -4, -14, -8, -14, -22)
        c.curve_to(-4, -16, -4, -8, -4, -2)
        c.curve_to(6, -10, 6, -26, 2, -40)
        c.fill()
    elif name == 'water':
        c.move_to(0, -40)
        c.curve_to(10, -20, 27, -6, 27, 13)
        c.curve_to(27, 30, 14, 38, 0, 38)
        c.curve_to(-14, 38, -27, 30, -27, 13)
        c.curve_to(-27, -6, -10, -20, 0, -40)
        c.fill()
    elif name == 'earth':
        poly(c, [(-38, 30), (-14, -20), (-4, -6), (8, -34), (38, 30)])
        c.fill()
    elif name == 'wind':
        c.set_line_width(8)
        for y, x, r in ((-12, 14, 11), (4, 24, 11), (20, 6, 9)):
            s = -1 if y < 10 else 1
            c.move_to(-34, y)
            c.line_to(x, y)
            if s < 0:
                c.arc_negative(x, y - r, r, math.radians(90), math.radians(-150))
            else:
                c.arc(x, y + r, r, math.radians(-90), math.radians(150))
            c.stroke()
    elif name == 'nature':
        c.move_to(-28, 32)
        c.curve_to(-38, -14, -2, -36, 34, -34)
        c.curve_to(38, 6, 14, 34, -20, 24)
        c.close_path()
        c.fill()
        c.set_operator(cairo.OPERATOR_CLEAR)
        c.set_line_width(4)
        c.move_to(-30, 34)
        c.curve_to(-14, 8, 2, -6, 20, -20)
        c.stroke()
        c.set_operator(cairo.OPERATOR_OVER)
    elif name == 'sword':
        c.rotate(math.radians(45))
        poly(c, [(0, -48), (8, -36), (7, 14), (-7, 14), (-8, -36)])
        c.fill()
        rounded(c, -20, 14, 40, 8, 4)
        c.fill()
        rounded(c, -4, 20, 8, 18, 3)
        c.fill()
        c.arc(0, 41, 6, 0, 7)
        c.fill()
    elif name == 'shield':
        c.move_to(0, -38)
        c.curve_to(12, -30, 24, -28, 32, -28)
        c.curve_to(34, 8, 20, 28, 0, 40)
        c.curve_to(-20, 28, -34, 8, -32, -28)
        c.curve_to(-24, -28, -12, -30, 0, -38)
        c.fill()
    elif name == 'entry':  # battlecry: horn / arrow down onto the field
        poly(c, [(-11, -38), (11, -38), (11, -4), (26, -4), (0, 24), (-26, -4), (-11, -4)])
        c.fill()
        rounded(c, -32, 28, 64, 8, 4)
        c.fill()
    elif name == 'skull':
        c.arc(0, -8, 28, 0, 7)
        c.fill()
        rounded(c, -15, 8, 30, 28, 5)
        c.fill()
        c.set_operator(cairo.OPERATOR_CLEAR)
        for x in (-11, 11):
            c.arc(x, -5, 8, 0, 7)
            c.fill()
        c.set_line_width(3)
        for x in (-6, 0, 6):
            c.move_to(x, 24)
            c.line_to(x, 36)
            c.stroke()
        poly(c, [(0, 4), (4, 12), (-4, 12)])
        c.fill()
        c.set_operator(cairo.OPERATOR_OVER)
    elif name == 'claws':
        for x in (-20, 0, 20):
            c.move_to(x + 14, -38)
            c.curve_to(x + 8, -8, x - 2, 16, x - 14, 38)
            c.curve_to(x - 8, 12, x - 2, -14, x + 14, -38)
            c.close_path()
            c.set_line_width(5)
            c.fill_preserve()
            c.stroke()
    elif name == 'rune':
        c.set_line_width(7)
        c.arc(0, 0, 34, 0, 7)
        c.stroke()
        for i in range(4):
            a = i * math.pi / 2
            poly(c, [(26 * math.cos(a), 26 * math.sin(a)), (9 * math.cos(a + 0.785), 9 * math.sin(a + 0.785)), (0, 0), (9 * math.cos(a - 0.785), 9 * math.sin(a - 0.785))])
            c.fill()
    elif name == 'poison':
        c.arc(-8, 10, 23, 0, 7)
        c.fill()
        c.arc(18, -16, 13, 0, 7)
        c.fill()
        c.arc(-10, -28, 8, 0, 7)
        c.fill()
    elif name == 'heart':
        c.move_to(0, 36)
        c.curve_to(-50, 2, -36, -34, -16, -32)
        c.curve_to(-6, -31, 0, -22, 0, -16)
        c.curve_to(0, -22, 6, -31, 16, -32)
        c.curve_to(36, -34, 50, 2, 0, 36)
        c.fill()
    elif name == 'swift':
        for y in (-34, -6):
            poly(c, [(-28, y + 28), (0, y), (28, y + 28), (28, y + 42), (0, y + 15), (-28, y + 42)])
            c.fill()
    elif name == 'frost':
        c.set_line_width(7)
        for i in range(3):
            c.save()
            c.rotate(i * math.pi / 3)
            c.move_to(0, -38)
            c.line_to(0, 38)
            for s in (-1, 1):
                c.move_to(-11, s * 34)
                c.line_to(0, s * 22)
                c.line_to(11, s * 34)
            c.stroke()
            c.restore()
    elif name == 'burst':
        pts = []
        for i in range(16):
            r = 40 if i % 2 == 0 else 17
            pts.append((r * math.sin(i * math.pi / 8), -r * math.cos(i * math.pi / 8)))
        poly(c, pts)
        c.fill()
    elif name == 'eye':
        c.move_to(-40, 0)
        c.curve_to(-18, -30, 18, -30, 40, 0)
        c.curve_to(18, 30, -18, 30, -40, 0)
        c.fill()
        c.set_operator(cairo.OPERATOR_CLEAR)
        c.arc(0, 0, 14, 0, 7)
        c.fill()
        c.set_operator(cairo.OPERATOR_OVER)
        c.arc(0, 0, 6, 0, 7)
        c.fill()
    elif name == 'crystal':
        poly(c, [(0, -42), (22, -12), (14, 38), (-14, 38), (-22, -12)])
        c.fill()
    elif name == 'plus':
        rounded(c, -10, -34, 20, 68, 5)
        c.fill()
        rounded(c, -34, -10, 68, 20, 5)
        c.fill()


def medal(name, base, bright, scale=0.72, metal=GOLD):
    img = np.zeros((N * S, N * S, 4), np.float32)
    disc = mask(N, N, lambda c: (c.arc(64, 64, 58, 0, 7), c.fill()))
    well = mask(N, N, lambda c: (c.arc(64, 64, 47, 0, 7), c.fill()))
    ring = np.clip(disc - well, 0, 1)
    shadow(img, disc, 2.5, 0.6, 1)
    yy, xx = np.mgrid[0:N * S, 0:N * S].astype(np.float32) / S
    q = np.hypot(xx - 64, yy - 52) / 58
    over(img, ramp(1 - q, [tuple(v * 0.16 for v in base), base, tuple(min(1, v * 1.5 + 0.05) for v in base)]), well)
    over(img, bevel(ring, 5.5, metal), ring)

    def draw(c):
        c.translate(64, 64)
        c.scale(scale, scale)
        c.translate(-64, -64)
        glyph(name, c)

    g = mask(N, N, draw)
    shadow(img, g, 2.5, 0.85, 2)
    over(img, ramp(0.92 - (yy - 34) / 90, [tuple(v * 0.45 for v in bright), bright, (1, 1, 1)]), g)
    return finish(img)


def cost_gem():
    img = np.zeros((N * S, N * S, 4), np.float32)

    def hexa(c, r):
        poly(c, [(64 + r * math.sin(i * math.pi / 3), 64 - r * math.cos(i * math.pi / 3)) for i in range(6)])
        c.fill()

    a, b = mask(N, N, lambda c: hexa(c, 61)), mask(N, N, lambda c: hexa(c, 49))
    shadow(img, a, 2.5, 0.6, 1)
    over(img, bevel(a, 6), a)
    gem(img, b, (0.03, 0.22, 0.72), (0.38, 0.80, 1.0), 6)
    return finish(img)


def heart_gem():
    img = np.zeros((N * S, N * S, 4), np.float32)

    def heart(c, s):
        c.translate(64, 65)
        c.scale(s, s)
        c.translate(-64, -64)
        glyph('heart', c)

    a, b = mask(N, N, lambda c: heart(c, 1.58)), mask(N, N, lambda c: heart(c, 1.28))
    shadow(img, a, 2.5, 0.6, 1)
    over(img, bevel(a, 5.5), a)
    gem(img, b, (0.66, 0.03, 0.08), (1.0, 0.42, 0.42), 9)
    return finish(img)


def stat(kind):
    """Round attack stone / shield plate, with room for the number."""
    img = np.zeros((N * S, N * S, 4), np.float32)
    if kind == 'attack':
        blades = mask(N, N, lambda c: (c.translate(64, 64), c.scale(1.46, 1.46), c.translate(-64, -64), glyph('sword', c)))
        shadow(img, blades, 2, 0.6, 1)
        over(img, bevel(blades, 5, SILVER), blades)
        a = mask(N, N, lambda c: (c.arc(64, 64, 46, 0, 7), c.fill()))
        b = mask(N, N, lambda c: (c.arc(64, 64, 37, 0, 7), c.fill()))
        shadow(img, a, 2.5, 0.6, 1)
        over(img, bevel(a, 6), a)
        gem(img, b, (0.72, 0.38, 0.02), (1.0, 0.80, 0.28), 8)
    else:
        def sh(c, s):
            c.translate(64, 64)
            c.scale(s, s)
            c.translate(-64, -64)
            glyph('shield', c)
        a, b = mask(N, N, lambda c: sh(c, 1.46)), mask(N, N, lambda c: sh(c, 1.16))
        shadow(img, a, 2.5, 0.6, 1)
        over(img, bevel(a, 5, SILVER), a)
        gem(img, b, (0.06, 0.26, 0.52), (0.50, 0.82, 1.0), 6)
    return finish(img)


atlas = np.zeros((1792, 2048, 4), np.uint8)


def put(sprite, x, y):
    atlas[y:y + sprite.shape[0], x:x + sprite.shape[1]] = sprite


for i, e in enumerate(ELEMENTS):
    put(make_frame(e, False), i * 404, 0)
    put(make_frame(e, True), i * 404, 600)
    put(make_unit(e), i * 204, 1200)
put(make_crest(), 1024, 1200)
cells = [cost_gem(), heart_gem(), stat('attack'), stat('shield')]
cells += [medal(e, ENAMEL[e], BRIGHT[e]) for e in ELEMENTS]
TONES = [('entry', (0.45, 0.27, 0.05), (1.0, 0.86, 0.45)), ('skull', (0.25, 0.10, 0.36), (0.88, 0.74, 1.0)),
         ('claws', (0.48, 0.06, 0.05), (1.0, 0.66, 0.50)), ('rune', (0.12, 0.13, 0.50), (0.66, 0.78, 1.0)),
         ('poison', (0.12, 0.33, 0.04), (0.72, 1.0, 0.35)), ('heart', (0.48, 0.03, 0.17), (1.0, 0.56, 0.68)),
         ('swift', (0.03, 0.34, 0.42), (0.55, 1.0, 0.96)), ('frost', (0.04, 0.27, 0.52), (0.74, 0.95, 1.0)),
         ('burst', (0.55, 0.13, 0.02), (1.0, 0.76, 0.30)), ('shield', (0.40, 0.28, 0.04), (1.0, 0.92, 0.60)),
         ('eye', (0.28, 0.10, 0.46), (0.90, 0.74, 1.0)), ('crystal', (0.02, 0.26, 0.56), (0.56, 0.90, 1.0)),
         ('plus', (0.04, 0.38, 0.17), (0.62, 1.0, 0.66)), ('sword', (0.38, 0.22, 0.06), (1.0, 0.92, 0.72))]
cells += [medal(*t) for t in TONES]
for i, cell in enumerate(cells):
    put(cell, (i % 15) * 132, 1520 + (i // 15) * 132)
cv2.imwrite(os.path.join(OUT, 'card_ui.webp'), cv2.cvtColor(atlas, cv2.COLOR_RGBA2BGRA), [cv2.IMWRITE_WEBP_QUALITY, 92])
