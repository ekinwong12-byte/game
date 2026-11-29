#!/usr/bin/env python3
"""Draws the textures for the Sarawak surroundings (scripts/sarawak.gd).

Usage:  python3 tools/make_sarawak_textures.py      (needs numpy and pillow)

  assets/sarawak/motif.png   Orang Ulu style panel: mirrored curling "aso" hooks and spirals in
                             white and yellow on black, with red accents and a border; tiles
                             vertically (banners, carved poles, longhouse fascia)
  assets/sarawak/motif_h.png the same panel turned sideways, for horizontal bands (eaves)
  assets/sarawak/planks.png  weathered belian (ironwood) wall boards, tiles both ways
  assets/styles/textures/tex_wall_sarawak.png / tex_floor_sarawak.png   the Sarawak wall and floor
                             finishes (planks with a motif band; woven rattan from the decor sheet)
  assets/sarawak/attap.png   palm-thatch (attap) roofing, overlapping rows, tiles both ways
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets/sarawak')

BLACK = (24, 18, 16)
WHITE = (246, 238, 220)
YELLOW = (244, 186, 48)
RED = (196, 40, 32)


def spiral(d, cx, cy, r0, turns, sign, width, colour):
    pts = []
    n = int(turns * 60)
    for i in range(n + 1):
        t = i / n
        a = sign * t * turns * math.tau
        r = r0 * (1.0 - 0.85 * t)
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    d.line(pts, fill=colour, width=width, joint='curve')


def hook(d, x0, y0, x1, y1, sign, width, colour):
    """A long sweeping stroke that ends in a curl (the motif's 'aso' hook)."""
    pts = []
    for i in range(41):
        t = i / 40
        pts.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + math.sin(t * math.pi) * 40 * sign))
    d.line(pts, fill=colour, width=width, joint='curve')
    spiral(d, x1, y1 - 18 * sign, 22, 1.4, sign, width, colour)


def motif():
    S = 512
    im = Image.new('RGB', (S, S * 2), BLACK)
    d = ImageDraw.Draw(im)
    half = S // 2
    # left half drawn, then mirrored: the motifs are symmetric
    for row in range(4):
        y = 64 + row * 256
        sign = 1 if row % 2 == 0 else -1
        hook(d, 30, y, 200, y + 70 * sign, sign, 16, WHITE)
        hook(d, 30, y, 200, y + 70 * sign, sign, 6, YELLOW)
        spiral(d, 120, y + 128 * sign * 0.0 + 120, 46, 1.6, -sign, 12, WHITE)
        spiral(d, 120, y + 120, 46, 1.6, -sign, 4, YELLOW)
        d.ellipse((216, y + 110, 244, y + 138), fill=RED)
        d.polygon([(256, y + 40), (232, y + 64), (256, y + 88)], fill=RED)
    left = im.crop((0, 0, half, S * 2))
    im.paste(left.transpose(Image.FLIP_LEFT_RIGHT), (half, 0))
    # border stripes
    for x0 in (0, S - 22):
        d.rectangle((x0, 0, x0 + 21, S * 2), fill=RED)
        d.rectangle((x0 + 7, 0, x0 + 14, S * 2), fill=YELLOW)
    return im.filter(ImageFilter.SMOOTH)


def planks():
    S = 256
    rng = np.random.default_rng(7)
    a = np.zeros((S, S, 3), np.float32)
    base = np.array((118, 78, 48), np.float32)
    board = 32
    for b in range(S // board):
        tone = rng.uniform(0.82, 1.12)
        y0 = b * board
        grain = rng.normal(0, 1, (board, S)).cumsum(axis=1) * 0.8
        grain = (grain - grain.mean()) / (grain.std() + 1e-6)
        for c in range(3):
            a[y0:y0 + board, :, c] = base[c] * tone * (1 + 0.06 * grain)
        a[y0:y0 + 2, :, :] *= 0.45          # gap between boards
    nails = rng.integers(0, S, 12)
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for i, x in enumerate(nails):
        y = (i % (S // board)) * board + board // 2
        d.ellipse((x - 2, y - 2, x + 2, y + 2), fill=(60, 44, 30))
    return im


def attap():
    S = 256
    rng = np.random.default_rng(3)
    im = Image.new('RGB', (S, S), (120, 92, 52))
    d = ImageDraw.Draw(im)
    row = 24
    for r in range(S // row + 1):
        y = r * row
        for x in range(-4, S + 4, 3):
            tone = rng.uniform(0.75, 1.15)
            col = tuple(int(c * tone) for c in (168, 128, 70))
            length = rng.integers(row, row + 10)
            d.line((x, y, x + rng.integers(-2, 3), y + length), fill=col, width=3)
        d.line((0, y + row - 1, S, y + row - 1), fill=(86, 62, 34), width=3)   # shadow under each row
    return im


def wall_finish():
    """Belian planks with a pua kumbu motif band along the top (512 x 512, tiles sideways)."""
    w = planks().resize((512, 512), Image.LANCZOS)
    band = motif().transpose(Image.ROTATE_90).resize((512, 128), Image.LANCZOS)
    w.paste(band, (0, 0))
    return w


def floor_finish():
    """Woven rattan mat, from the middle of the decor sheet's rattan mat, mirrored so it tiles."""
    src = os.path.join(ROOT, 'assets/sarawak/decor/rattan_mat.png')
    if not os.path.exists(src):
        return None
    im = Image.open(src).convert('RGB')
    w, h = im.size
    tile = im.crop((int(w * 0.22), int(h * 0.22), int(w * 0.78), int(h * 0.78))).resize((256, 256), Image.LANCZOS)
    # calmer than the icon: soften and pull towards a warm honey tone so it reads as a floor
    tile = tile.filter(ImageFilter.GaussianBlur(1.2))
    tile = Image.blend(tile, Image.new('RGB', tile.size, (176, 128, 70)), 0.45)
    out = Image.new('RGB', (512, 512))
    out.paste(tile, (0, 0))
    out.paste(tile.transpose(Image.FLIP_LEFT_RIGHT), (256, 0))
    out.paste(tile.transpose(Image.FLIP_TOP_BOTTOM), (0, 256))
    out.paste(tile.transpose(Image.ROTATE_180), (256, 256))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    m = motif()
    m.save(os.path.join(OUT, 'motif.png'), optimize=True)
    m.transpose(Image.ROTATE_90).save(os.path.join(OUT, 'motif_h.png'), optimize=True)
    planks().save(os.path.join(OUT, 'planks.png'), optimize=True)
    attap().save(os.path.join(OUT, 'attap.png'), optimize=True)
    tex = os.path.join(ROOT, 'assets/styles/textures')
    wall_finish().save(os.path.join(tex, 'tex_wall_sarawak.png'), optimize=True)
    f = floor_finish()
    if f:
        f.save(os.path.join(tex, 'tex_floor_sarawak.png'), optimize=True)
    print('wrote assets/sarawak/motif.png, planks.png, attap.png')


if __name__ == '__main__':
    main()
