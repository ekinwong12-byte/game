#!/usr/bin/env python3
"""Cuts the reaction speech/thought bubbles out of the green-screen reaction sheet.

Usage:  python3 tools/cut_reactions.py art_src/reactions_green.png
Needs:  pip install numpy scipy opencv-python-headless pillow

The sheet (1774 x 887) has the bubbles on flat green. Green is keyed out with a soft edge
(alpha from how green each pixel is) and green spill on the edges is removed. Pieces close
bubbles are found as large pieces; small pieces (burst marks, thought-bubble dots) join the nearest
bubble. Bubbles are grouped into rows by height and the first four rows are named in reading order. Writes assets/ui/reactions/<name>.png, 160 px, centred.
"""
import os
import sys

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets/ui/reactions')
ROWS = [
    # speech bubbles
    ['heart_burst', 'hearts', 'hearts_love', 'star', 'stars', 'sparkles', 'music', 'alert', 'question',
     'dots', 'burger', 'cake', 'coffee', 'cutlery'],
    # faces and feelings
    ['happy', 'laugh', 'surprised', 'love_eyes', 'neutral', 'sad', 'crying', 'angry', 'dizzy', 'sleep',
     'idea', 'sparkle', 'thumbs_up'],
    # weather and states
    ['storm', 'storm_rain', 'snow', 'sun', 'moon', 'wind', 'tornado', 'fire', 'ice', 'skull', 'sick',
     'mask', 'heat', 'cold', 'hot'],
    # thought bubbles
    ['think_heart', 'think_hearts', 'think_star', 'think_stars', 'think_music', 'think_alert',
     'think_question', 'think_burger', 'think_cake', 'think_coffee', 'think_idea', 'think_dots',
     'think_angry', 'think_sleep', 'think_scribble'],
]


def key(rgb):
    r, g, b = [rgb[..., i].astype(np.float32) for i in range(3)]
    greenness = g - np.maximum(r, b)          # flat green: about 200; the art: below 40
    alpha = np.clip((150.0 - greenness) / 110.0, 0.0, 1.0)
    out = rgb.astype(np.float32).copy()
    out[..., 1] = np.minimum(g, np.maximum(r, b) + 12)   # remove green spill on soft edges
    return out, alpha


def main():
    rgb = np.asarray(Image.open(sys.argv[1]).convert('RGB'))
    color, alpha = key(rgb)
    solid = cv2.morphologyEx((alpha > 0.5).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    lab, n = ndi.label(solid)
    sizes = ndi.sum(solid, lab, range(1, n + 1))
    cms = ndi.center_of_mass(solid, lab, range(1, n + 1))
    big = [i + 1 for i in range(n) if sizes[i] >= 2500]
    small = [i + 1 for i in range(n) if 15 <= sizes[i] < 2500]
    # each small piece (burst marks, thought-bubble dots) joins the nearest bubble
    owner = {b: [b] for b in big}
    for sm in small:
        cy, cx = cms[sm - 1]
        if cy > 545:      # the effects and animation strips below the four bubble rows
            continue
        best, bd = None, 1e9
        for b in big:
            by, bx = cms[b - 1]
            d = ((cy - by) ** 2 + (cx - bx) ** 2) ** 0.5
            if d < bd:
                best, bd = b, d
        if best is not None and bd < 95:
            owner[best].append(sm)
    # rows: bubbles sorted by height on the sheet, split where the gap between centres is large
    order = sorted(big, key=lambda b: cms[b - 1][0])
    rows, cur = [], [order[0]]
    for b in order[1:]:
        if cms[b - 1][0] - cms[cur[-1] - 1][0] > 45:
            rows.append(cur)
            cur = [b]
        else:
            cur.append(b)
    rows.append(cur)
    os.makedirs(OUT, exist_ok=True)
    written = 0
    for r, names in enumerate(ROWS):
        row = sorted(rows[r], key=lambda b: cms[b - 1][1])
        if len(row) != len(names):
            print('row %d: found %d bubbles, expected %d' % (r, len(row), len(names)))
        for b, name in zip(row, names):
            m = np.isin(lab, owner[b])
            m = cv2.dilate(m.astype(np.uint8), np.ones((5, 5), np.uint8)).astype(bool)   # soft edge
            ys, xs = np.nonzero(m)
            y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
            a = alpha[y0:y1, x0:x1] * m[y0:y1, x0:x1]
            c = color[y0:y1, x0:x1]
            im = Image.fromarray(np.dstack([c, a * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
            side = max(im.size) + 4
            sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
            sq.alpha_composite(im, ((side - im.width) // 2, (side - im.height) // 2))
            sq.resize((160, 160), Image.LANCZOS).save(os.path.join(OUT, name + '.png'), optimize=True)
            written += 1
    print('wrote', written, 'reaction icons')


if __name__ == '__main__':
    main()
