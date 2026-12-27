"""Builds the "Duelo das Lendas" brand from the painted home screen.

Writes the emblem of the loading screen, the application icons and a home
painting without lettering on the buttons, because the game writes the labels.
Usage: make_brand.py HOME_WITH_LABELS.jpg   (run from the repository root)
"""
import sys
import cv2
import numpy as np

HOME = cv2.imread(sys.argv[1])
rng = np.random.default_rng(7)

# --- emblem: cut from the sky with a traced outline refined by the colours
OUTLINE = [(236, 276), (272, 252), (284, 227), (284, 197), (259, 152), (312, 175), (365, 172), (341, 111), (420, 150),
           (415, 126), (470, 101), (481, 122), (494, 106), (546, 129), (536, 160), (619, 112), (592, 175), (650, 175),
           (700, 151), (672, 200), (675, 230), (685, 250), (717, 276), (665, 305), (644, 378), (590, 360), (570, 342),
           (565, 362), (540, 386), (510, 400), (479, 435), (447, 397), (420, 386), (387, 345), (365, 360), (315, 380),
           (315, 330), (295, 302)]
inside = np.zeros(HOME.shape[:2], np.uint8)
cv2.fillPoly(inside, [np.array(OUTLINE, np.int32)], 1)
guess = np.zeros_like(inside)
guess[cv2.dilate(inside, np.ones((13, 13))) > 0] = cv2.GC_PR_BGD
guess[inside > 0] = cv2.GC_PR_FGD
guess[cv2.erode(inside, np.ones((17, 17))) > 0] = cv2.GC_FGD
cv2.grabCut(HOME, guess, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
solid = np.where((guess == cv2.GC_FGD) | (guess == cv2.GC_PR_FGD), 255, 0).astype(np.uint8)
box = (slice(90, 440), slice(230, 726))
colour = cv2.resize(HOME[box], None, fx=2, fy=2, interpolation=cv2.INTER_LANCZOS4)
alpha = cv2.GaussianBlur(cv2.resize(solid[box], None, fx=2, fy=2, interpolation=cv2.INTER_CUBIC), (0, 0), 2.0)
alpha = np.clip((alpha.astype(float) - 110) * 2.2, 0, 255).astype(np.uint8)
emblem = np.dstack([colour, alpha])
cv2.imwrite('web/pwa/logo.webp', emblem, [cv2.IMWRITE_WEBP_QUALITY, 90])

# --- icon: the golden dragon in a gold frame with the crystal of the emblem
SIZE = 1024
sheet = cv2.imread('godot/tavern_assets/creatures.png')[:, :, :3]
cell = sheet.shape[0] / 5
dragon = sheet[int(4 * cell) + 5:int(5 * cell) - 5, 5:int(cell) - 5]
dragon = cv2.resize(dragon, (SIZE, SIZE), interpolation=cv2.INTER_CUBIC)
dragon = cv2.addWeighted(dragon, 1.7, cv2.GaussianBlur(dragon, (0, 0), 7), -0.7, 0).astype(float)
yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE
dusk = np.array([58, 16, 28], float)


def rounded(inset, radius):
    """Anti-aliased coverage of a rounded square."""
    half = SIZE / 2 - inset - radius
    dx = np.maximum(np.abs(xx * SIZE - SIZE / 2) - half, 0)
    dy = np.maximum(np.abs(yy * SIZE - SIZE / 2) - half, 0)
    return np.clip(radius - np.hypot(dx, dy) + 0.5, 0, 1)[..., None]


# Only the crystal and the laurel, without the plate behind them.
CREST = np.zeros((204, 374), np.uint8)
cv2.fillPoly(CREST, [np.array([(0, 16), (60, 24), (118, 48), (138, 54), (188, 4), (238, 54), (258, 48), (310, 24), (374, 16),
                               (348, 78), (305, 112), (250, 124), (188, 204), (126, 124), (72, 112), (22, 78)], np.int32)], 255)
CREST = cv2.GaussianBlur(CREST, (0, 0), 1.2)


def paste(base, width, centre_x, bottom):
    crest = emblem[484:688, 312:686].copy()
    crest[..., 3] = np.minimum(crest[..., 3], CREST)
    scale = width / crest.shape[1]
    crest = cv2.resize(crest, None, fx=scale, fy=scale, interpolation=cv2.INTER_CUBIC).astype(float)
    x, y = int(centre_x - width / 2), int(bottom - crest.shape[0])
    area = base[y:y + crest.shape[0], x:x + crest.shape[1]]
    cover = crest[..., 3:] / 255
    halo = cv2.GaussianBlur(np.pad(crest[..., 3], 60), (0, 0), 22)[..., None] / 255 * 0.8
    big = base[y - 60:y + crest.shape[0] + 60, x - 60:x + crest.shape[1] + 60]
    big *= 1 - halo[:big.shape[0], :big.shape[1]]
    area[:] = area * (1 - cover) + crest[..., :3] * cover


def scene(shade_from):
    shade = np.clip((yy - shade_from) / (1 - shade_from), 0, 1)[..., None] ** 1.3 * 0.92
    edge = np.clip(np.hypot(xx - 0.5, yy - 0.45) - 0.42, 0, 1)[..., None] * 1.6
    return dragon * (1 - shade) * (1 - np.clip(edge, 0, 0.7)) + dusk * shade


framed = scene(0.55)
for inset, radius, light, dark in [(0, 190, (60, 105, 150), (18, 40, 70)), (12, 178, (150, 226, 255), (40, 120, 190)), (44, 146, (30, 70, 120), (12, 30, 60))]:
    ramp = (np.sin((xx + yy) * np.pi * 1.5) * 0.5 + 0.5)[..., None]
    band = rounded(inset, radius) - rounded(56, 134)
    band = np.clip(band, 0, 1)
    framed = framed * (1 - band) + (np.array(light, float) * ramp + np.array(dark, float) * (1 - ramp)) * band
paste(framed, 640, SIZE / 2, SIZE - 60)
icon = np.dstack([np.clip(framed, 0, 255), rounded(0, 190) * 255]).astype(np.uint8)
for side in (192, 512):
    cv2.imwrite(f'web/pwa/icon-{side}.png', cv2.resize(icon, (side, side), interpolation=cv2.INTER_AREA), [cv2.IMWRITE_PNG_COMPRESSION, 9])
# Systems cut these two into their own shape: no frame, and the crest in the safe area.
bleed = scene(0.5)
paste(bleed, 500, SIZE / 2, SIZE * 0.87)
bleed = np.clip(bleed, 0, 255).astype(np.uint8)
cv2.imwrite('web/pwa/icon-maskable.png', cv2.resize(bleed, (512, 512), interpolation=cv2.INTER_AREA), [cv2.IMWRITE_PNG_COMPRESSION, 9])
cv2.imwrite('web/pwa/apple-touch-icon.png', cv2.resize(bleed, (180, 180), interpolation=cv2.INTER_AREA), [cv2.IMWRITE_PNG_COMPRESSION, 9])

# --- home: every label strip is rebuilt from the clean wood beside it
clean = HOME.astype(float)
for x0, y0, x1, y1 in [(448, 500, 622, 598), (418, 638, 646, 717), (418, 745, 646, 805), (418, 838, 646, 899), (418, 929, 646, 991), (412, 1018, 646, 1082)]:
    left = cv2.GaussianBlur(clean[y0:y1, x0 - 12:x0 - 2].mean(1), (1, 5), 0)
    right = cv2.GaussianBlur(clean[y0:y1, x1 + 2:x1 + 12].mean(1), (1, 5), 0)
    t = np.linspace(0, 1, x1 - x0)[None, :, None]
    strip = left[:, None] * (1 - t) + right[:, None] * t
    grain = cv2.GaussianBlur(rng.normal(0, 1, strip.shape[:2]), (0, 0), 1.2)[..., None] * 5
    clean[y0:y1, x0:x1] = strip + grain
cv2.imwrite('godot/tavern_assets/menu/home.jpg', np.clip(clean, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 93])
