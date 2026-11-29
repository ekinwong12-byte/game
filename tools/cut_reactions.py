#!/usr/bin/env python3
"""Cuts the reaction speech bubbles out of the reaction reference sheet.

Usage:  python3 tools/cut_reactions.py art_src/reactions_sheet.png
Needs:  pip install numpy opencv-python-headless pillow

The sheet's top row holds ten bubbles (seven are used) on a blurred background. Each is separated with GrabCut
(seeded with "everything outside this box is background, the middle is the bubble"), holes are
filled, the edge is softened, and a thin chocolate outline is redrawn so every icon has a clean
rim. Writes assets/ui/reactions/<name>.png at 192 x 192.
"""
import os
import sys

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets/ui/reactions')
# top row, left to right: (name, x0, x1) in the 1536 x 1024 sheet; rows span y 8..170
# (the double-heart, double-star and angry bubbles have parts sticking past the rim and don't cut
#  cleanly, so they are left out)
CELLS = [('heart', 24, 186), ('star', 360, 520), ('music', 690, 846), ('alert', 846, 996),
         ('question', 996, 1146), ('storm', 1146, 1272), ('dizzy', 1400, 1536)]
Y0, Y1 = 4, 172


def cut(img, x0, x1):
    """The bubble has a dark brown rim all round: find the rim, fill it, keep the biggest piece.
    (GrabCut alone loses the white bubble, which is close to the hazy background.)"""
    crop = img[Y0:Y1, x0:x1].copy()
    a = crop[..., ::-1].astype(np.int16)
    lum = a.mean(axis=2)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    rim = (lum < 135) & (r >= b)
    rim = cv2.dilate(rim.astype(np.uint8), np.ones((3, 3), np.uint8))
    filled = ndi.binary_fill_holes(rim)
    lab, n = ndi.label(filled)
    if n:
        sizes = ndi.sum(filled, lab, range(1, n + 1))
        big = np.argmax(sizes) + 1
        m = lab == big
        if m.sum() > 0.25 * m.size:
            m = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)).astype(bool)
            return crop, m
    return cut_grabcut(crop)


def cut_grabcut(crop):
    h, w = crop.shape[:2]
    mask = np.full((h, w), cv2.GC_PR_BGD, np.uint8)
    mask[:3, :] = mask[-3:, :] = cv2.GC_BGD
    mask[:, :3] = mask[:, -3:] = cv2.GC_BGD
    # the bubble's white middle is certainly foreground
    cy, cx = h // 2 - 6, w // 2
    mask[cy - 18:cy + 18, cx - 18:cx + 18] = cv2.GC_FGD
    bg = np.zeros((1, 65), np.float64)
    fg = np.zeros((1, 65), np.float64)
    cv2.grabCut(crop, mask, (4, 4, w - 8, h - 8), bg, fg, 8, cv2.GC_INIT_WITH_MASK)
    m = (mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD)
    # keep the main piece (plus decorations touching it), fill holes
    lab, n = ndi.label(m)
    if n:
        sizes = ndi.sum(m, lab, range(1, n + 1))
        m = np.isin(lab, [i + 1 for i in range(n) if sizes[i] >= 0.12 * sizes.max()])
    m = ndi.binary_fill_holes(cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)))
    m = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)).astype(bool)
    return crop, m


def finish(crop, m, size=192, rim=3):
    ys, xs = np.nonzero(m)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    pad = rim + 3
    m = np.pad(m[y0:y1, x0:x1], pad)
    rgb = np.pad(crop[y0:y1, x0:x1, ::-1], ((pad, pad), (pad, pad), (0, 0)), mode='edge').astype(np.float32)
    inner = cv2.GaussianBlur(cv2.erode(m.astype(np.uint8) * 255, np.ones((3, 3), np.uint8)).astype(np.float32), (0, 0), 0.7) / 255
    ring = cv2.dilate(m.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (rim * 2 + 1,) * 2)).astype(np.float32)
    ring = cv2.GaussianBlur(ring * 255, (0, 0), 0.8) / 255
    out = np.zeros(m.shape + (4,), np.float32)
    out[..., :3] = rgb * inner[..., None] + np.array((90, 52, 38), np.float32) * (1 - inner[..., None])
    out[..., 3] = np.maximum(ring, inner) * 255
    im = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
    side = max(im.size)
    sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    sq.alpha_composite(im, ((side - im.width) // 2, (side - im.height) // 2))
    return sq.resize((size, size), Image.LANCZOS)


def main():
    img = cv2.imread(sys.argv[1], cv2.IMREAD_COLOR)
    os.makedirs(OUT, exist_ok=True)
    for name, x0, x1 in CELLS:
        crop, m = cut(img, x0, x1)
        finish(crop, m).save(os.path.join(OUT, name + '.png'), optimize=True)
    print('wrote', len(CELLS), 'reaction icons')


if __name__ == '__main__':
    main()
