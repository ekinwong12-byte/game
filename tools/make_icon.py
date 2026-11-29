#!/usr/bin/env python3
"""Builds the game icon from art_src/icon_art.png (rendered by tools/make_icon.gd).

Usage:  python3 tools/make_icon.py        (needs pillow)

The chef is placed knees-up on a rounded tile in the game's colours: a warm orange glow in the
middle fading to chocolate brown, a thin gold border, and a soft shadow under the chef so he stands
out at small sizes. Writes:
  icon.png   1024 x 1024, the project icon (also used for the web favicon and phone home screens)
  icon.ico   16-256 px, for the Windows .exe
"""
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
S = 1024
RADIUS = 210
BORDER = 26


def rounded_mask(size, radius, inset=0):
    m = Image.new('L', (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle((inset, inset, size - 1 - inset, size - 1 - inset), radius - inset, fill=255)
    return m


def radial(size, inner, outer, center=(0.5, 0.42), power=1.4):
    """A radial gradient from `inner` (middle) to `outer` (corners)."""
    small = 256
    img = Image.new('RGB', (small, small))
    px = img.load()
    cx, cy = center[0] * small, center[1] * small
    maxd = (small * 0.75)
    for y in range(small):
        for x in range(small):
            d = min(1.0, (((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 / maxd)) ** power
            px[x, y] = tuple(int(inner[i] + (outer[i] - inner[i]) * d) for i in range(3))
    return img.resize((size, size), Image.BICUBIC)


def main():
    art = Image.open(os.path.join(ROOT, 'art_src/icon_art.png')).convert('RGBA')
    box = art.getbbox()
    chef = art.crop(box)
    # knees up: the face and the burger are what you see at small sizes
    chef = chef.crop((0, 0, chef.width, int(chef.height * 0.84)))
    scale = (S * 0.86) / chef.height
    chef = chef.resize((int(chef.width * scale), int(chef.height * scale)), Image.LANCZOS)

    # tile: gold rim, then the glowing chocolate-orange face
    tile = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    gold = radial(S, (255, 226, 140), (196, 132, 44), (0.35, 0.25), 1.0)
    tile.paste(gold, (0, 0), rounded_mask(S, RADIUS))
    face = radial(S, (255, 168, 72), (92, 46, 30), (0.5, 0.4), 1.25)
    tile.paste(face, (0, 0), rounded_mask(S, RADIUS, BORDER))
    # sunburst rays behind the chef
    rays = Image.new('L', (S, S), 0)
    d = ImageDraw.Draw(rays)
    c = (S * 0.5, S * 0.44)
    import math
    for i in range(16):
        a0 = i * math.tau / 16
        a1 = a0 + math.tau / 32
        d.polygon([c, (c[0] + math.cos(a0) * S, c[1] + math.sin(a0) * S), (c[0] + math.cos(a1) * S, c[1] + math.sin(a1) * S)], fill=34)
    rays = rays.filter(ImageFilter.GaussianBlur(6))
    rays = ImageChops.multiply(rays, rounded_mask(S, RADIUS, BORDER))
    tile.paste((255, 236, 190), (0, 0), rays)

    # soft shadow behind the chef, then the chef, bottom-anchored inside the border
    x = (S - chef.width) // 2 - 10
    y = S - BORDER - chef.height + 6
    shadow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    a = chef.split()[3].point(lambda v: int(v * 0.45))
    sh = Image.new('RGBA', chef.size, (40, 16, 8, 255))
    sh.putalpha(a)
    shadow.alpha_composite(sh, (x + 14, y + 16))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    inner = rounded_mask(S, RADIUS, BORDER)
    layer = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    layer.alpha_composite(shadow)
    layer.alpha_composite(chef, (x, y))
    # keep the chef inside the tile (the bottom edge cuts him off at the knees)
    clipped = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    clipped.paste(layer, (0, 0), ImageChops.multiply(layer.split()[3], inner))
    tile.alpha_composite(clipped)

    # a little gloss on the top half of the tile
    gloss = Image.new('L', (S, S), 0)
    ImageDraw.Draw(gloss).ellipse((-S * 0.3, -S * 0.75, S * 1.3, S * 0.38), fill=28)
    gloss = ImageChops.multiply(gloss.filter(ImageFilter.GaussianBlur(20)), inner)
    tile.paste((255, 255, 255), (0, 0), ImageChops.multiply(gloss, Image.new('L', (S, S), 255)))
    tile.putalpha(ImageChops.multiply(tile.split()[3], rounded_mask(S, RADIUS)))

    tile.save(os.path.join(ROOT, 'icon.png'), optimize=True)
    tile.save(os.path.join(ROOT, 'icon.ico'), sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print('wrote icon.png and icon.ico')


if __name__ == '__main__':
    main()
