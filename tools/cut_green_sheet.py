#!/usr/bin/env python3
"""Cuts every item out of a green-screen art sheet as a transparent PNG.

Usage:
  python3 tools/cut_green_sheet.py <sheet.png> <out_dir> [names.txt] [--size=N] [--merge=PX] [--tight]

Green is keyed out with a soft edge and the green spill on edges is removed. Large pieces are
items; small pieces (sparkles, burst marks, steam, tassels) join the nearest item within
--merge pixels. Items are ordered in reading order (rows by height, then left to right).
Without names.txt each item is written as NN.png, plus _index.png (a numbered contact sheet)
so names can be assigned; with names.txt (one name per line, '-' to skip) items are written as
<name>.png. Each output is square, centred, and --size pixels (default 192); with --tight it is
trimmed to the item instead (longest side --size).
"""
import os
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi


def key(rgb):
    r, g, b = [rgb[..., i].astype(np.float32) for i in range(3)]
    greenness = g - np.maximum(r, b)
    alpha = np.clip((140.0 - greenness) / 100.0, 0.0, 1.0)
    out = rgb.astype(np.float32).copy()
    out[..., 1] = np.minimum(g, np.maximum(r, b) + 14)
    return out, alpha


def items(alpha, merge, min_area):
    solid = cv2.morphologyEx((alpha > 0.5).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    lab, n = ndi.label(solid)
    sizes = ndi.sum(solid, lab, range(1, n + 1))
    cms = ndi.center_of_mass(solid, lab, range(1, n + 1))
    big = [i + 1 for i in range(n) if sizes[i] >= min_area]
    groups = {b: [b] for b in big}
    big_masks = {b: lab == b for b in big}
    dist = {b: ndi.distance_transform_edt(~big_masks[b]) for b in big}
    for i in range(n):
        sid = i + 1
        if sid in groups or sizes[i] < 12:
            continue
        cy, cx = cms[i]
        best, bd = None, merge
        for b in big:
            d = dist[b][int(cy), int(cx)]
            if d < bd:
                best, bd = b, d
        if best:
            groups[best].append(sid)
    boxes = []
    for b, ids in groups.items():
        m = np.isin(lab, ids)
        ys, xs = np.nonzero(m)
        boxes.append({'mask': m, 'box': (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1),
                      'cy': (ys.min() + ys.max()) / 2.0, 'cx': (xs.min() + xs.max()) / 2.0, 'h': ys.max() - ys.min()})
    # reading order: a new row starts when an item's centre is below the current row's band
    boxes.sort(key=lambda t: t['cy'])
    rows = []
    for bx in boxes:
        if rows and bx['cy'] - rows[-1][0]['cy'] < 0.45 * max(rows[-1][0]['h'], 40):
            rows[-1].append(bx)
        else:
            rows.append([bx])
    ordered = []
    for r in rows:
        ordered.extend(sorted(r, key=lambda t: t['cx']))
    return ordered


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    opts = dict((a[2:] + '=1').split('=')[:2] for a in sys.argv[1:] if a.startswith('--'))
    size = int(opts.get('size', 192))
    merge = float(opts.get('merge', 40))
    min_area = int(opts.get('min', 2500))
    sheet, out = args[0], args[1]
    names = None
    if len(args) > 2:
        names = [l.strip() for l in open(args[2], encoding='utf-8') if l.strip()]
    rgb = np.asarray(Image.open(sheet).convert('RGB'))
    color, alpha = key(rgb)
    found = items(alpha, merge, min_area)
    os.makedirs(out, exist_ok=True)
    if names and len(names) != len(found):
        print('warning: %d names for %d items' % (len(names), len(found)))
    thumbs = []
    for i, it in enumerate(found):
        x0, y0, x1, y1 = it['box']
        m = cv2.dilate(it['mask'].astype(np.uint8), np.ones((5, 5), np.uint8))[y0:y1, x0:x1]
        a = alpha[y0:y1, x0:x1] * m
        im = Image.fromarray(np.dstack([color[y0:y1, x0:x1], a * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
        if 'tight' in opts:
            # trimmed to the item (base on the bottom edge), longest side = size
            k = size / max(im.size)
            sq = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
        else:
            side = max(im.size) + 4
            sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
            sq.alpha_composite(im, ((side - im.width) // 2, (side - im.height) // 2))
            sq = sq.resize((size, size), Image.LANCZOS)
        name = names[i] if names and i < len(names) else '%02d' % i
        if name != '-':
            sq.save(os.path.join(out, name + '.png'), optimize=True)
        thumbs.append((name, sq if not 'tight' in opts else sq.resize((size, size))))
    if not names:
        cols = 10
        idx = Image.new('RGBA', (cols * 110, ((len(thumbs) + cols - 1) // cols) * 124), (60, 50, 45, 255))
        d = ImageDraw.Draw(idx)
        for i, (name, sq) in enumerate(thumbs):
            x, y = (i % cols) * 110, (i // cols) * 124
            idx.alpha_composite(sq.resize((104, 104)), (x, y))
            d.text((x + 2, y + 106), name, fill='white')
        idx.save(os.path.join(out, '_index.png'))
    print('cut %d items' % len(found))


if __name__ == '__main__':
    main()
