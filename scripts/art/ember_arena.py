"""Builds the ember arena from the picture that the user sent as the target of the game.

It takes from the picture the crystal heart, its light, the small heart, the two frames, the
river, the torches and the walls; cleans what the game draws by itself (numbers, cards, slots,
buttons) and composes the table for both orientations.
Usage: ember_arena.py picture.png   (repository root; the picture is 852 x 1846)"""
import sys
import cv2
import numpy as np

im = cv2.imread(sys.argv[1]).astype(np.float32)
H, W = im.shape[:2]
MID = 426
# The duel fills this part of the picture; above and below are the bars of the phone.
TOP, TALL = 100, 1500
OUT = 'godot/tavern_assets/royal/'
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
rng = np.random.default_rng(7)


def blur(a, s):
    return cv2.GaussianBlur(a, (0, 0), s)


def smooth(points, turns=3):
    p = np.array(points, np.float32)
    for _ in range(turns):
        q = np.empty((2 * len(p), 2), np.float32)
        q[0], q[-1] = p[0], p[-1]
        q[1:-1:2] = p[:-1] * 0.75 + p[1:] * 0.25
        q[2:-1:2] = p[:-1] * 0.25 + p[1:] * 0.75
        p = q
    return p


def mirrored(p):
    return np.array([(2 * MID - x, y) for x, y in p], np.float32)


def filled(lines, soft=0.8, size=(H, W), at=(0, 0), scale=(1, 1)):
    """Cover of a shape, 0 to 1, drawn four times bigger so its edge is clean."""
    m = np.zeros((size[0] * 4, size[1] * 4), np.uint8)
    p = np.vstack(lines) if isinstance(lines, list) else lines
    q = (p - np.array(at)) * np.array(scale) * 4
    cv2.fillPoly(m, [np.round(q).astype(np.int32)], 255)
    return blur(cv2.resize(m, (size[1], size[0]), interpolation=cv2.INTER_AREA).astype(np.float32) / 255, soft)


def save(path, bgr, alpha=None, quality=92):
    a = np.clip(bgr, 0, 255).astype(np.uint8)
    if alpha is not None:
        a = np.dstack([a, np.clip(alpha * 255, 0, 255).astype(np.uint8)])
    cv2.imwrite(path, a, [cv2.IMWRITE_WEBP_QUALITY, quality])


# ---------------------------------------------------------------- the great heart
LOBE = [(426, 274), (434, 250), (448, 228), (468, 209), (495, 194), (522, 185), (558, 182), (595, 188), (628, 203),
        (655, 223), (675, 245), (686, 265)]
SHOULDER = [(688, 265), (715, 269), (745, 283), (770, 302), (792, 330), (810, 362), (823, 395), (831, 425), (836, 452)]
BELOW = [(827, 454), (821, 432), (806, 406), (785, 383), (762, 364), (735, 349), (700, 343), (665, 345), (635, 352),
         (600, 364), (565, 377), (535, 388), (505, 402), (480, 416), (455, 434), (436, 452), (426, 472)]
right = np.vstack([smooth(LOBE), smooth(SHOULDER), smooth(BELOW)])
heart = filled([right, mirrored(right)[::-1]])

# The number: its cream and its dark outline are painted over with the stone around it.
clean = im.copy()
box = (slice(276, 378), slice(360, 494))
light = im.max(2)
digit = ((im[..., 0] > 110) & (im[..., 1] > 150)) | (light < 26)
hole = np.zeros((H, W), np.uint8)
hole[box] = digit[box] * 255
hole = cv2.morphologyEx(hole, cv2.MORPH_OPEN, np.ones((3, 3)))
hole = cv2.morphologyEx(cv2.dilate(hole, np.ones((9, 9))), cv2.MORPH_CLOSE, np.ones((21, 21)))
base = cv2.inpaint(np.clip(clean, 0, 255).astype(np.uint8), hole, 5, cv2.INPAINT_TELEA).astype(np.float32)
base = blur(base, 7)
# Facets of the free part of the lobes give it detail again.
piece = im[240:380, 494:640]
piece = piece - blur(piece, 9)
detail = np.zeros_like(im)
detail[256:396, 426:572] = piece
detail += detail[:, ::-1] * 0 + cv2.warpAffine(detail[:, ::-1], np.float32([[1, 0, 2 * MID - W + 1], [0, 1, 0]]), (W, H))
soft = blur(hole.astype(np.float32) / 255, 2.5)[..., None]
clean = clean * (1 - soft) + np.clip(base + detail * 0.8, 0, 255) * soft
save(OUT + 'crystal_heart.webp', clean[170:482, 10:842], heart[170:482, 10:842], 95)

# Its light: what shines around the crystal, without the texts and buttons of the corners.
twin = cv2.warpAffine(im[:, ::-1], np.float32([[1, 0, 2 * MID - W + 1], [0, 1, 0]]), (W, H))
labels = np.zeros((H, W), np.float32)
labels[108:180, :178] = labels[196:246, :176] = labels[108:246, 708:] = 1
other = cv2.warpAffine(labels[:, ::-1], np.float32([[1, 0, 2 * MID - W + 1], [0, 1, 0]]), (W, H))
mine, theirs = [1 - np.clip(blur(cv2.dilate(m, np.ones((41, 41))), 16) * 1.02, 0, 1)[..., None] for m in (labels, other)]
halo = (im * mine + twin * theirs) / np.maximum(mine + theirs, 1)
floor_ = np.dstack([np.full((H, W), v, np.float32) for v in (9, 9, 22)])
halo = np.clip(halo - floor_, 0, 255)
near = blur(heart, 40) * 3 + np.clip(1.6 - 1.6 * np.hypot((xx - MID) / 380, (yy - 270) / 175), 0, 1)
halo *= np.clip(near, 0, 1)[..., None]
halo *= (np.clip((yy - 98) / 34, 0, 1) * np.clip(1 - (yy - 340) / 90, 0, 1))[..., None]
halo *= np.clip((np.minimum(xx, W - xx) - 20) / 90 + np.clip((yy - 250) / 60, 0, 1), 0, 1)[..., None]
halo *= (1 - filled([right, mirrored(right)[::-1]], 1.2))[..., None] ** 2
inner = cv2.inpaint(np.clip(halo, 0, 255).astype(np.uint8), ((heart > 0.02) & (blur(1 - heart, 6) > 0.02)).astype(np.uint8) * 255, 4,
                    cv2.INPAINT_TELEA).astype(np.float32)
save(OUT + 'crystal_halo.webp', cv2.resize(np.maximum(halo, inner * (heart[..., None] > 0.02))[96:480], (0, 0), fx=0.5, fy=0.5,
                                           interpolation=cv2.INTER_AREA), None, 90)


# ---------------------------------------------------------------- small pieces of the lower half
def cutout(x0, y0, x1, y1, body, inside=None, flip=False, dark=(34, 26, 84)):
    """The piece whole, and its light around it as a veil of its own colour."""
    part = im[y0:y1, x0:x1].copy()
    if flip is not False:
        part = flip(part)
    glow = np.clip(part - np.array(dark, np.float32), 0, 255)
    a = np.clip(glow.max(2) / 170, 0, 1)
    edge = np.minimum.reduce([xx[:y1 - y0, :x1 - x0], x1 - x0 - 1 - xx[:y1 - y0, :x1 - x0], yy[:y1 - y0, :x1 - x0], y1 - y0 - 1 - yy[:y1 - y0, :x1 - x0]])
    a *= np.clip(edge / 16, 0, 1)
    a = np.maximum(a, body)
    rgb = np.where((body > 0.5)[..., None], part, np.clip(glow / np.maximum(a, 0.02)[..., None], 0, 255))
    if inside is not None:
        a = a * (1 - inside)
    return rgb, a


HEART = [(426, 1076), (440, 1068), (457, 1066), (474, 1074), (484, 1092), (481, 1112), (466, 1136), (445, 1160), (426, 1186)]
GEM = [(426, 1026), (436, 1042), (443, 1052), (436, 1064), (426, 1078)]
x0, y0, x1, y1 = 351, 1018, 501, 1196
body = filled([smooth(HEART), mirrored(smooth(HEART))[::-1]], 0.7, (y1 - y0, x1 - x0), (x0, y0))
body = np.maximum(body, filled([np.array(GEM, np.float32), mirrored(GEM)[::-1]], 0.7, (y1 - y0, x1 - x0), (x0, y0)))
rgb, a = cutout(x0, y0, x1, y1, body)
a *= np.clip(blur(body, 9) * 2.4 - 0.12, 0, 1)
# The number again: the red glass of the little heart.
hole = np.zeros(a.shape, np.uint8)
hole[1094 - y0:1136 - y0, 398 - x0:457 - x0] = 255
glass = cv2.inpaint(np.clip(rgb, 0, 255).astype(np.uint8), hole, 4, cv2.INPAINT_TELEA).astype(np.float32)
glass = blur(glass, 3)
m = blur(hole.astype(np.float32) / 255, 1.5)[..., None]
save(OUT + 'crystal_small.webp', rgb * (1 - m) + glass * m, a, 95)

# Frame of the next card: the clean corner on the right repairs the one under the cost.
x0, y0, x1, y1 = 146, 1028, 274, 1182


def heal_next(p):
    q = p[:, ::-1]
    m = np.zeros(p.shape[:2], np.float32)
    m[:52, :60] = 1
    m = blur(m, 2)[..., None]
    return p * (1 - m) + q * m


body = filled(np.array([(157, 1037), (255, 1037), (257, 1052), (264, 1060), (258, 1066), (258, 1146), (265, 1156), (256, 1174), (157, 1174),
                        (149, 1156), (156, 1146), (156, 1066), (150, 1060), (156, 1052)], np.float32), 0.7, (y1 - y0, x1 - x0), (x0, y0))
hollow = filled(np.array([(164, 1046), (249, 1046), (249, 1166), (164, 1166)], np.float32), 0.7, (y1 - y0, x1 - x0), (x0, y0))
rgb, a = cutout(x0, y0, x1, y1, body, hollow, heal_next)
save(OUT + 'frame_next.webp', rgb, a, 95)

# Seal of the power, with its flame: its left side, seen in a mirror, repairs the corner under the cost.
x0, y0, x1, y1 = 574, 1044, 706, 1184


def heal_power(p):
    q = cv2.warpAffine(p[:, ::-1], np.float32([[1, 0, 2 * (640 - x0) - p.shape[1] + 1], [0, 1, 0]]), (p.shape[1], p.shape[0]), borderMode=cv2.BORDER_REPLICATE)
    m = np.zeros(p.shape[:2], np.float32)
    m[:1100 - y0, 662 - x0:] = 1
    m = blur(m, 2)
    return p * (1 - m[..., None]) + q * m[..., None]


t = np.linspace(0, 2 * np.pi, 90)
ring = lambda r: np.stack([640 + r * np.cos(t), 1110 + r * np.sin(t)], 1).astype(np.float32)
size = (y1 - y0, x1 - x0)
GEM = np.array([(628, 1158), (640, 1154), (652, 1158), (640, 1177)], np.float32)
body = np.maximum(filled(ring(52), 0.7, size, (x0, y0)), filled(GEM, 0.7, size, (x0, y0)))
rgb, a = cutout(x0, y0, x1, y1, body, None, heal_power)
# The border of the arena is drawn by the game, and so is the caption of the button.
a *= np.clip(blur(body, 5) * 2.6 - 0.2, 0, 1)
save(OUT + 'frame_power.webp', rgb, a, 95)

# ---------------------------------------------------------------- the cloth of the table
valid = np.zeros((H, W), bool)
for x in (198, 346, 494, 642):
    valid[492:685, x + 1:x + 10] = True
    valid[822:1016, x + 1:x + 10] = True
for x in (30, 797):
    valid[470:690, x:x + 26] = True
    valid[850:980, x:x + 26] = True
valid[692:738, 64:340] = valid[692:738, 512:788] = True
valid[806:817, 190:345] = valid[806:817, 507:660] = True
for x in range(60, 792):
    top = np.interp(abs(x - MID), [0, 40, 100, 200, 274, 340, 366], [486, 448, 414, 374, 360, 376, 400])
    valid[int(top) + 14:484, x] = True
valid[1026:1052, 280:350] = valid[1026:1052, 500:580] = True
valid[1116:1165, 494:575] = valid[1070:1088, 510:560] = True
valid[1180:1196, 380:560] = True
values = cv2.medianBlur(np.clip(im, 0, 255).astype(np.uint8), 5).astype(np.float32)
small = (W // 4, H // 4)
weight = cv2.resize(valid.astype(np.float32), small, interpolation=cv2.INTER_AREA)
total = cv2.resize(values * valid[..., None], small, interpolation=cv2.INTER_AREA)
field = np.zeros_like(total)
for s in (60, 26, 11):
    w = blur(weight, s)
    fit = blur(total, s) / np.maximum(w, 1e-6)[..., None]
    k = np.clip(w / 0.05, 0, 1)[..., None] if s != 60 else 1
    field = field * (1 - k) + fit * k
field = cv2.resize(field, (W, H), interpolation=cv2.INTER_CUBIC)
# The quilted pattern is the one that the first arena had.
quilt = cv2.imread('scripts/art/quilt.png').astype(np.float32)
quilt = quilt - blur(quilt, 5)
quilt = quilt.mean(2)
quilt = np.vstack([quilt, quilt[::-1]])


def cloth(w, h, scale):
    c = cv2.resize(field[TOP:TOP + TALL], (w, h), interpolation=cv2.INTER_CUBIC)
    q = cv2.resize(quilt, (0, 0), fx=scale * 1.15, fy=scale * 1.15, interpolation=cv2.INTER_LINEAR)
    q = np.hstack([q, q[:, ::-1]])
    q = np.tile(q, (h // q.shape[0] + 1, w // q.shape[1] + 1))[:h, :w]
    return np.clip(c * (1 + np.clip(q, -30, 30)[..., None] / 62), 0, 255)


# ---------------------------------------------------------------- lines of the arena, in the picture
RIVAL = [(830, 452), (832, 480), (832, 560), (832, 640), (831, 690), (825, 722), (810, 743), (782, 754), (750, 757), (712, 757)]
MINE = [(712, 794), (750, 794), (782, 798), (810, 812), (825, 838), (832, 872), (832, 930), (825, 968), (808, 1006), (780, 1040), (742, 1072), (702, 1096)]


def frac(p):
    return (np.array(p, np.float32) - np.array([0, TOP])) / np.array([W, TALL])


def table(w, h, scale, path):
    """scale: size of the pieces that keep their shape."""
    fy = lambda y: (y - TOP) / TALL * h
    out = cloth(w, h, scale)
    gy, gx = np.mgrid[0:h, 0:w].astype(np.float32)
    px, py = gx / w * W, gy / h * TALL + TOP
    # Wood under the hand, in long boards.
    board = im[1598:1672, 20:832]
    board = board / np.maximum(blur(board, 60), 8)
    board = cv2.resize(board, (w, int(74 * scale)), interpolation=cv2.INTER_AREA)
    rows = []
    while sum(r.shape[0] for r in rows) < h:
        r = np.roll(board[::-1] if len(rows) % 2 else board, int(rng.integers(w)), 1)
        rows.append(r)
    wood = np.vstack(rows)[:h]
    glow = np.exp(-((px - MID) / 300) ** 2)
    shade = np.array([10, 24, 62], np.float32) * (0.55 + 0.95 * glow[..., None])
    wood = np.clip(wood, 0.4, 1.9) * shade * np.clip(0.75 + (py[..., None] - 1240) / 900, 0.6, 1.15)
    arch = np.interp(abs(px - MID), [0, 60, 130, 200, 260, 320, 426], [1207, 1208, 1213, 1222, 1233, 1240, 1240])
    low = np.clip((py - arch) / 2 + 0.5, 0, 1)[..., None]
    fall = np.clip(1 - (py - arch) / 60, 0, 1)[..., None] * 0.55
    out = out * (1 - low) + wood * (1 - fall) * low
    # The arch: gold in fire, brighter in the middle.
    d = (py - arch) * (h / TALL) / scale
    gold = np.interp(d, [-9, -7, -4, 0, 4, 7, 9], [0, 0.35, 1.0, 0.75, 0.55, 0.22, 0])
    tone = np.dstack([np.interp(gold, [0, 0.3, 0.7, 1], c) for c in ([4, 6, 24, 70], [10, 40, 120, 190], [30, 130, 225, 250])])
    a = np.clip((9 - abs(d)) / 2, 0, 1) * np.clip((330 - abs(px - MID)) / 40, 0, 1)
    dim = (0.62 + 0.38 * np.exp(-((px - MID) / 170) ** 2))[..., None]
    out = out * (1 - a[..., None]) + tone * dim * a[..., None]
    out += (np.exp(-(d / 24) ** 2) * np.clip((330 - abs(px - MID)) / 60, 0, 1))[..., None] * np.array([2, 14, 42], np.float32) * dim
    # Cover: the cloth inside the lines, the floor below them; the walls show outside.
    half = lambda line: np.vstack([line, np.array([(2 * MID - x, y) for x, y in line[::-1]], np.float32)])
    upper = half(np.vstack([[(MID, 300)], [(690, 300)], smooth(SHOULDER)[8:], smooth(RIVAL)]))
    lower = half(np.vstack([smooth(MINE), [(702, 1100)]]))
    sc = (w / W, h / TALL)
    cover = np.maximum(filled(upper, 1.0, (h, w), (0, TOP), sc), filled(lower, 1.0, (h, w), (0, TOP), sc))
    foot = np.clip((np.minimum(px, W - px) - 96) / 34, 0, 1) * np.clip((py - 1000) / 40, 0, 1)
    cover = np.maximum(cover, foot * (py < 1300))
    cover = np.maximum(cover, np.clip((py - arch + 2) / 12, 0, 1))
    # Shadow along the inside of the lines.
    out *= (1 - 0.38 * np.clip(1 - blur(cover, 16 * scale), 0, 0.5) * 2 * (py < 1100))[..., None]

    def put(part, a, cx, cy, sx, sy=None):
        nonlocal out, cover
        sy = sy or sx
        p = cv2.resize(part, (0, 0), fx=sx, fy=sy, interpolation=cv2.INTER_AREA if sx < 1 else cv2.INTER_CUBIC)
        a = cv2.resize(a, (p.shape[1], p.shape[0]), interpolation=cv2.INTER_AREA)
        x, y = int(round(cx - p.shape[1] / 2)), int(round(cy - p.shape[0] / 2))
        l, t = max(0, -x), max(0, -y)
        r, b = min(p.shape[1], w - x), min(p.shape[0], h - y)
        zone = (slice(y + t, y + b), slice(x + l, x + r))
        q = a[t:b, l:r]
        out[zone] = out[zone] * (1 - q[..., None]) + p[t:b, l:r] * q[..., None]
        cover[zone] = np.maximum(cover[zone], q)
    # Glass web that ties both borders to the outer line, away from the lines themselves.
    web = im[690:874, 780:852]
    wy, wx = np.mgrid[690:874, 780:852].astype(np.float32)
    lines = np.zeros((184, 72), np.uint8)
    for line in (RIVAL, MINE):
        cv2.polylines(lines, [np.round(smooth(line) - [780, 690]).astype(np.int32)], False, 255, 9)
    gap = np.zeros((184, 72), np.uint8)
    edge = np.vstack([smooth(RIVAL)[smooth(RIVAL)[:, 1] > 690], smooth(MINE)[smooth(MINE)[:, 1] < 873]])
    cv2.fillPoly(gap, [np.round(np.vstack([edge, [(840, 873), (840, 690)]]) - [780, 690]).astype(np.int32)], 255)
    a = blur(np.where(lines > 0, 0, gap).astype(np.float32) / 255, 1.2) * np.clip((wx - 790) / 14, 0, 1)
    for way in (1, -1):
        put(web[:, ::way], a[:, ::way], w / 2 + way * (816 - MID) / W * w, fy(782), w / W, h / TALL)
    # The river: water and rails stretched, bridges and sun in their own shape.
    y0, y1 = 748, 804
    strip = im[y0:y1].copy()
    for a, b, c in ((128, 190, 192), (660, 722, 598), (376, 478, 252)):
        strip[:, a:b] = im[y0:y1, c:c + b - a]
    lane = np.interp(np.arange(y1 - y0), [2, 6, 49, 53], [0, 1, 1, 0]).astype(np.float32)[:, None] * np.interp(np.arange(W), [24, 60, 792, 828], [0, 1, 1, 0]).astype(np.float32)[None]
    put(strip, lane, w / 2, fy(776), w / W, scale)
    sun = im[688:844, MID - 78:MID + 79].copy()
    # The slot of the player hid the foot of the ring: the top one is its mirror.
    c = 764 - 688
    sun[818 - 688:] = sun[2 * c - np.arange(818 - 688, 156)]
    ry, rx = np.mgrid[0:156, 0:157].astype(np.float32)
    far = np.hypot(rx - 78, ry - c)
    a = np.clip((74 - far) / 5, 0, 1) * np.where(abs(ry - (776 - 688)) < 27, np.clip((50 - abs(rx - 78)) / 6, 0, 1), 1)
    put(sun, a, w / 2, fy(764), scale)
    for x in (159, 693):
        bridge = im[734:812, x - 34:x + 35]
        a = np.ones(bridge.shape[:2], np.float32)
        a = a * np.clip(np.minimum.reduce([np.arange(69), 68 - np.arange(69)]) / 5, 0, 1)[None] * np.clip(np.minimum(np.arange(78), 77 - np.arange(78)) / 4, 0, 1)[:, None]
        put(bridge, a.astype(np.float32), x / W * w, fy(773), scale)
    for x in (87, W - 87):
        torch = im[1040:1240, x - 70:x + 70]
        ty, tx = np.mgrid[0:200, 0:140].astype(np.float32)
        a = np.clip(1 - np.maximum(abs(tx - 70) - 34, 0) / 26, 0, 1) * np.clip(ty / 40, 0, 1) * np.clip((186 - ty) / 22, 0, 1)
        # The line of the border that crosses the corner of the piece stays out.
        line = smooth(MINE)
        beyond = np.interp(ty + 1040, line[:, 1], line[:, 0])
        out_ = (tx - 70 + x) - beyond if x > MID else (2 * MID - beyond) - (tx - 70 + x)
        a *= np.clip((out_ - 9) / 6 + np.clip((ty - 58) / 5, 0, 1), 0, 1)
        put(torch, a, x / W * w, fy(1140), scale)
    save(path, out, 0.5 + cover * 0.5, 90)
    return out, cover


pt, pc = table(852, 1500, 1.0, OUT + 'ember_table_portrait.webp')
wt, wc = table(1440, 810, 0.72, OUT + 'ember_table_wide.webp')

# ---------------------------------------------------------------- the dark hall behind
room = im.copy()
calm = np.array([6, 6, 17], np.float32) * (0.75 + 0.5 * np.clip((yy - 100) / 500, 0, 1))[..., None]
side = np.minimum(xx, W - xx)
edge = np.interp(yy, [230, 262, 350, 430, 500, 960, 1010, 1060, 1110, 1176, 1194], [0, 36, 34, 15, 10, 10, 20, 40, 60, 60, 0])
keep = np.clip((edge - side) / 5, 0, 1) * np.clip((yy - 232) / 24, 0, 1)
keep = blur(keep, 1.2)[..., None]
# Bricks go on behind the table, almost black, warmer near the torches.
wall = np.zeros((H, W), np.float32)
for row in range(H // 34 + 1):
    x = -int(rng.integers(20, 80))
    while x < W:
        wide = int(rng.integers(62, 96))
        y = row * 34
        zone = (slice(y + 2, y + 32), slice(max(0, x + 2), max(0, x + wide - 2)))
        wall[zone] = rng.uniform(0.55, 1.0)
        wall[(slice(y + 2, y + 5), zone[1])] *= 1.5
        wall[(slice(y + 28, y + 32), zone[1])] *= 0.6
        x += wide
grain = blur(rng.normal(size=(H, W)).astype(np.float32), 2.2)
wall = blur(wall, 0.9) * (1 + grain * 1.6)
warm = np.exp(-np.hypot((side - 87) / 130, (yy - 1130) / 170) ** 2)
wall = np.clip(wall, 0, 2)[..., None] * (np.array([7, 9, 24], np.float32) + warm[..., None] * np.array([10, 24, 74], np.float32))
wall *= np.clip((yy - 130) / 260, 0.25, 1)[..., None]
room = np.maximum(calm, wall) * (1 - keep) + room * keep
# The game draws the hall a little larger than the screen, to have room to slide.
room = room[TOP:TOP + TALL]
near = cv2.resize(room, (0, 0), fx=1 / 1.075, fy=1 / 1.075, interpolation=cv2.INTER_AREA)
x, y = W - near.shape[1], TALL - near.shape[0]
hall = cv2.copyMakeBorder(near, y // 2, y - y // 2, x // 2, x - x // 2, cv2.BORDER_REFLECT)
save('godot/tavern_assets/environments/ember_portrait.webp', hall, None, 88)
save('godot/tavern_assets/environments/ember_wide.webp', cv2.resize(hall, (1280, 720), interpolation=cv2.INTER_AREA), None, 88)
if len(sys.argv) > 2:
    for name, t, c in (('p', pt, pc), ('w', wt, wc)):
        r = cv2.resize(room, (t.shape[1], t.shape[0]))
        cv2.imwrite(sys.argv[2] + '/plate_%s.png' % name, np.clip(r * (1 - c[..., None]) + t * c[..., None], 0, 255))
