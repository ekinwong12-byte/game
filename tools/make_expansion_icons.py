#!/usr/bin/env python3
"""Draws the expansion pictures (assets/ui/upgrades/<id>.png, 192 px wide): a floor plan of the
restaurant seen from above, the part you already have in muted tones and the part the expansion
adds highlighted in gold (the terrace in garden green), with its tables drawn in.
Plan coordinates follow the game: the restaurant runs from x = min_x to 12, the kitchen along the
back (z -10 .. -4.5), the dining room in front (to z 10); each wing adds 8 m to the west and the
terrace sits west of the Grand Hall.
Usage: python3 tools/make_expansion_icons.py      (needs pillow)
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets/ui/upgrades')
X1, Z0, Z1 = 12.0, -10.0, 10.0
X0 = -38.0   # set per picture: the plan shows the building up to and including the new part
K = 8                      # supersampling
S = 128 * K


def to_px(x, z):
    w = S * 0.92
    k = w / (X1 - X0)
    h = (Z1 - Z0) * k
    ox = (S - w) / 2
    oy = (S - h) / 2
    return ox + (x - X0) * k, oy + (z - Z0) * k


def rect(d, x0, z0, x1, z1, fill, outline=None, width=0):
    a = to_px(x0, z0)
    b = to_px(x1, z1)
    d.rounded_rectangle((a[0], a[1], b[0], b[1]), radius=K * 2, fill=fill, outline=outline, width=width)


def tables(d, x0, x1, colour):
    x = x0 + 2.5
    while x < x1 - 1.5:
        for z in (0.5, 6.0):
            c = to_px(x, z)
            r = K * 4.2
            d.ellipse((c[0] - r, c[1] - r, c[0] + r, c[1] + r), fill=colour)
        x += 4.0


def plan(new, have_x, terrace=False, hall=False):
    global X0, X1
    X0 = -38.0 if terrace else new[0]
    X1 = X0 + 18.0     # the new part plus a slice of the building you have, so the new part is big
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    wall = (74, 46, 30, 255)
    # what you already have, muted
    rect(d, have_x, Z0, 12, Z1, (150, 120, 92, 255), wall, K * 2)
    rect(d, have_x, Z0, 12, -4.5, (120, 120, 126, 255))
    tables(d, have_x, 12, (110, 84, 62, 255))
    # the new part
    if terrace:
        rect(d, -38, -9, -28, Z1, (110, 176, 82, 255), (60, 110, 48, 255), K * 2)
        for z in (-4.0, 3.5):
            c = to_px(-33, z)
            r = K * 9
            d.pieslice((c[0] - r, c[1] - r, c[0] + r, c[1] + r), 0, 360, fill=(222, 70, 60, 255))
            d.ellipse((c[0] - r * 0.25, c[1] - r * 0.25, c[0] + r * 0.25, c[1] + r * 0.25), fill=(250, 240, 220, 255))
        a = to_px(-28.4, 2.0)
        d.rectangle((a[0] - K * 2, a[1] - K * 6, a[0] + K * 2, a[1] + K * 6), fill=(240, 200, 90, 255))   # side door
    else:
        x0, x1 = new
        rect(d, x0, Z0, x1, Z1, (246, 186, 72, 255), (176, 106, 28, 255), K * 2)
        rect(d, x0, Z0, x1, -4.5, (214, 214, 220, 255))
        tables(d, x0, x1, (200, 120, 50, 255))
        c = to_px((x0 + x1) / 2, 2.5)
        if hall:
            # the Grand Hall: a chandelier in the middle
            import math
            R = K * 13
            for k in range(8):
                a = k * math.pi / 4
                e = (c[0] + math.cos(a) * R, c[1] + math.sin(a) * R)
                d.line((c[0], c[1], e[0], e[1]), fill=(255, 255, 255, 235), width=K * 3)
                d.ellipse((e[0] - K * 4, e[1] - K * 4, e[0] + K * 4, e[1] + K * 4), fill=(255, 250, 220, 255))
            d.ellipse((c[0] - K * 6, c[1] - K * 6, c[0] + K * 6, c[1] + K * 6), fill=(255, 255, 255, 255))
        else:
            # the West Wing: a big plus in the middle of the new area
            L, T = K * 13, K * 4
            for box in ((c[0] - L, c[1] - T, c[0] + L, c[1] + T), (c[0] - T, c[1] - L, c[0] + T, c[1] + L)):
                d.rounded_rectangle(box, radius=K * 2, fill=(255, 255, 255, 235))
    # the existing building carries on to the right: fade its cut edge out
    px = im.load()
    w = im.width
    for x in range(int(w * 0.8), w):
        f = 1.0 - (x - w * 0.8) / (w * 0.2)
        for y in range(im.height):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, int(a * f))
    im = im.crop(im.getbbox())                 # trimmed: wide plans use the row's width
    return im.resize((192, round(192 * im.height / im.width)), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    plan((-20, -12), -12).save(os.path.join(OUT, 'west_wing.png'))
    plan((-28, -20), -20, hall=True).save(os.path.join(OUT, 'grand_hall.png'))
    plan(None, -28, terrace=True).save(os.path.join(OUT, 'terrace.png'))
    print('wrote west_wing.png, grand_hall.png, terrace.png')


if __name__ == '__main__':
    main()
