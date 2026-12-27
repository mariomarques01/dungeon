"""Removes the painted slots and the two upper sockets from the arena.

Slots are drawn by the game so creatures can be larger. Usage: clean_arena.py arena.webp
Run once on the original painting."""
import sys
import cv2
import numpy as np

path = sys.argv[1]
im = cv2.imread(path).astype(np.float32)
H, W = im.shape[:2]
mask = np.zeros((H, W), np.uint8)
for x in (195, 343, 487, 631, 779):
    mask[384:562, x - 11:x + 125] = 255
    mask[722:892, x - 11:x + 125] = 255
for x in (190, 728):
    mask[196:386, x:x + 170] = 255
grain_src = im[262:380, 372:718]
grain = grain_src - cv2.GaussianBlur(grain_src, (0, 0), 9)
tile = grain[:108, :272]
detail = np.tile(tile, (H // 108 + 2, W // 272 + 2, 1))[:H, :W]
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
u, v = xx / W - 0.5, yy / H - 0.5
basis = np.dstack([np.ones_like(u), u, v, u * u, v * v, u * v, u * u * v, v * v * v])
out = im.copy()
glow = cv2.dilate(mask, np.ones((35, 35)))
alpha = cv2.GaussianBlur(mask.astype(np.float32) / 255, (0, 0), 5)[..., None]
for y0, y1 in ((215, 575), (712, 885)):
    zone = np.zeros((H, W), bool)
    zone[y0:y1, 95:990] = True
    zone[:255, 440:650] = False
    clean = zone & (glow == 0)
    if y0 > 600:
        zone[y0:y1 + 10] = True
    fit, *_ = np.linalg.lstsq(basis[clean], cv2.GaussianBlur(im, (0, 0), 5)[clean], rcond=None)
    flat = (basis @ fit) + detail
    sel = np.zeros((H, W, 1), np.float32)
    sel[y0 - 25:y1 + 25] = 1
    out = out * (1 - alpha * sel) + flat * alpha * sel
cv2.imwrite(path, np.clip(out, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 92])
