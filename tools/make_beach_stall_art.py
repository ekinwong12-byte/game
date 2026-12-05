#!/usr/bin/env python3
"""Paints the textures for the Seaside Cafe's three beach stalls (assets/beachstalls/):
the Ice Cream Stall, the Surf Stall and the Beach Stall (scripts/beach_stalls.gd).

  sign_icecream.png, sign_surf.png, sign_beach.png    the shop signs (transparent around them)
  menu_icecream.png                                    the chalkboard menu
  arrow_rentals/surfgear/snacks/drinks.png             the Surf Stall's arrow signpost
  board_coconuts.png                                   "Coconuts - Fresh & Cold" crate sign
  thatch.png, fringe.png                               palm-thatch roof and its ragged edge
  awning.png                                           pink and white awning with a scalloped edge
  wave_panel.png, wave_blue.png                        painted counter fronts
  shell.png, starfish.png, wax.png                     small decals

Uses the painting helpers and the same SIL OFL display fonts as make_food_hall_art.py:
    python3 tools/make_beach_stall_art.py FONT_DIR
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_food_hall_art as fh  # noqa: E402

fh.OUT = os.path.join(fh.ROOT, "assets", "beachstalls")
if len(sys.argv) > 1:
    fh.FONTS = sys.argv[1]
hexc, mix, wood, vgrad, shape_mask, text_center, fit_font, bevel, rounded, save = (
    fh.hexc, fh.mix, fh.wood, fh.vgrad, fh.shape_mask, fh.text_center, fh.fit_font, fh.bevel, fh.rounded, fh.save)


def hibiscus(d, cx, cy, r, col=hexc("ff5a8a")):
    for k in range(5):
        a = k * math.tau / 5 - math.pi / 2
        px, py = cx + math.cos(a) * r * 0.55, cy + math.sin(a) * r * 0.55
        d.ellipse((px - r * 0.55, py - r * 0.55, px + r * 0.55, py + r * 0.55), fill=col)
    d.ellipse((cx - r * 0.25, cy - r * 0.25, cx + r * 0.25, cy + r * 0.25), fill=hexc("ffd23a"))


def leaf(d, cx, cy, ln, ang, col=hexc("3aa04a")):
    pts = []
    for t in range(0, 11):
        f = t / 10
        w = math.sin(f * math.pi) * ln * 0.22
        pts.append((f * ln, -w))
    for t in range(10, -1, -1):
        f = t / 10
        w = math.sin(f * math.pi) * ln * 0.22
        pts.append((f * ln, w))
    c, s = math.cos(ang), math.sin(ang)
    d.polygon([(cx + x * c - y * s, cy + x * s + y * c) for x, y in pts], fill=col)
    d.line([(cx, cy), (cx + ln * c, cy + ln * s)], fill=mix(col, (0, 0, 0, 255), 0.3), width=2)


def cone(d, cx, cy, s):
    d.polygon([(cx - 30 * s, cy), (cx + 30 * s, cy), (cx, cy + 80 * s)], fill=hexc("e0a050"))
    for k in range(-3, 4):
        d.line([(cx + k * 9 * s - 20 * s, cy), (cx + k * 9 * s + 15 * s, cy + 60 * s)], fill=hexc("b07028"), width=2)
    d.ellipse((cx - 36 * s, cy - 50 * s, cx + 36 * s, cy + 14 * s), fill=hexc("ffa6c8"))
    d.ellipse((cx - 26 * s, cy - 86 * s, cx + 26 * s, cy - 30 * s), fill=hexc("fff1d6"))
    d.ellipse((cx - 8 * s, cy - 104 * s, cx + 8 * s, cy - 86 * s), fill=hexc("e8253c"))


# ------------------------------------------------------------------ signs
def sign_icecream():
    w, h = 640, 300
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k, (x, y, a) in enumerate([(70, 70, 3.6), (90, 60, 4.2), (560, 70, -0.5), (590, 90, 0.2), (60, 230, 2.6), (580, 230, 0.6)]):
        leaf(d, x, y, 110, a, hexc("3aa04a") if k % 2 else hexc("2e8a3e"))
    m = shape_mask(w, h, lambda dd: dd.ellipse((40, 40, w - 40, h - 30), fill=255))
    img.paste(vgrad(w, h, hexc("ffb8d4"), hexc("f07aa8")), (0, 0), m)
    d = ImageDraw.Draw(img)
    d.ellipse((40, 40, w - 40, h - 30), outline=hexc("fff3e0"), width=10)
    d.ellipse((58, 58, w - 58, h - 48), outline=hexc("d0507e"), width=4)
    bevel(img, m)
    f = fit_font("Pacifico-Regular.ttf", "Ice Cream", w - 290, 104, 6)
    text_center(img, (w / 2 - 34, 128), "Ice Cream", f, hexc("fffaf2"), 6, hexc("b03060"), shadow=(3, 5, (90, 0, 40, 150)))
    g = fit_font("Pacifico-Regular.ttf", "Stall", 200, 70, 5)
    text_center(img, (w / 2 - 30, 205), "Stall", g, hexc("fffaf2"), 5, hexc("b03060"), shadow=(3, 5, (90, 0, 40, 150)))
    d = ImageDraw.Draw(img)
    cone(d, w - 108, 136, 0.8)
    hibiscus(d, 92, 168, 34)
    hibiscus(d, 134, 236, 24, hexc("ff8ab0"))
    save(img, "sign_icecream.png")


def wave_crest(d, x0, y0, w, h, col, foam):
    """A curling wave: a swoosh rising from the left and curling over to the right, with a foam lip."""
    pts = []
    for k in range(41):
        t = k / 40
        pts.append((x0 + t * w * 0.85, y0 + h - math.sin(t * math.pi * 0.62) * h * 0.95))
    pts += [(x0 + w * 0.98, y0 + h * 0.32), (x0 + w, y0 + h * 0.6), (x0 + w * 0.9, y0 + h * 0.55),
            (x0 + w * 0.82, y0 + h * 0.75), (x0 + w * 0.8, y0 + h + 10), (x0, y0 + h + 10)]
    d.polygon(pts, fill=col)
    d.line(pts[:41] + [(x0 + w * 0.98, y0 + h * 0.32), (x0 + w, y0 + h * 0.6)], fill=foam, width=9)
    d.ellipse((x0 + w * 0.6, y0 + h * 0.42, x0 + w * 0.8, y0 + h * 0.8), fill=foam)
    d.ellipse((x0 + w * 0.64, y0 + h * 0.5, x0 + w * 0.78, y0 + h * 0.76), fill=col)


def sign_surf():
    w, h = 640, 330
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # the wave over the top
    wave_crest(d, 210, 6, 300, 110, hexc("2a8ad0"), hexc("f4fbff"))
    for k in range(3):
        d.line([(240 + k * 40, 100 - k * 14), (300 + k * 40, 70 - k * 16)], fill=hexc("bfe8ff"), width=4)
    # a surfboard-shaped board
    m = shape_mask(w, h, lambda dd: dd.ellipse((20, 100, w - 20, h - 20), fill=255))
    img.paste(vgrad(w, h, hexc("fff4d8"), hexc("f2d9a0")), (0, 0), m)
    d = ImageDraw.Draw(img)
    d.ellipse((20, 100, w - 20, h - 20), outline=hexc("1e4e8a"), width=12)
    d.ellipse((38, 118, w - 38, h - 38), outline=hexc("ffb43a"), width=5)
    bevel(img, m)
    f = fit_font("Lobster-Regular.ttf", "Surf Stall", w - 140, 112, 8)
    text_center(img, (w / 2, 212), "Surf Stall", f, hexc("1e5aa0"), 8, hexc("fffaf0"), shadow=(3, 6, (0, 20, 60, 170)))
    d = ImageDraw.Draw(img)
    for x, y in ((80, 210), (560, 210)):
        d.polygon([(x, y - 14), (x + 5, y - 4), (x + 15, y - 3), (x + 7, y + 4), (x + 10, y + 15), (x, y + 8), (x - 10, y + 15),
                   (x - 7, y + 4), (x - 15, y - 3), (x - 5, y - 4)], fill=hexc("ffcf3a"))
    save(img, "sign_surf.png")


def sign_beach():
    w, h = 640, 300
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # a palm and a sun peeking over the board
    d.ellipse((410, 20, 500, 110), fill=hexc("ffc23a"))
    d.line([(318, 112), (322, 40)], fill=hexc("8a5a30"), width=12)
    for a in (3.4, 3.9, 4.5, 5.0, 5.6, 6.1):
        leaf(d, 322, 40, 80, a, hexc("2e9a44"))
    m = shape_mask(w, h, lambda dd: rounded(dd, (20, 80, w - 20, h - 20), 90, fill=255))
    img.paste(wood(w, h, hexc("b07a44"), hexc("7a4a22"), planks=3, seed=21), (0, 0), m)
    d = ImageDraw.Draw(img)
    rounded(d, (20, 80, w - 20, h - 20), 90, outline=hexc("5a3418"), width=8)
    rounded(d, (40, 98, w - 40, h - 38), 72, fill=hexc("fbeccc"), outline=hexc("c89a5a"), width=4)
    bevel(img, m)
    f = fit_font("Lobster-Regular.ttf", "Beach Stall", w - 130, 104, 4)
    text_center(img, (w / 2, 186), "Beach Stall", f, hexc("6a3a18"), 4, hexc("fff4dc"), shadow=(2, 4, (60, 30, 0, 130)))
    d = ImageDraw.Draw(img)
    cx, cy = 572, 250
    d.polygon([(cx + math.cos(k * math.tau / 10 - math.pi / 2) * (36 if k % 2 == 0 else 16),
                cy + math.sin(k * math.tau / 10 - math.pi / 2) * (36 if k % 2 == 0 else 16)) for k in range(10)], fill=hexc("ff7a4a"))
    hibiscus(d, 68, 110, 30, hexc("fff0e0"))
    save(img, "sign_beach.png")


# ------------------------------------------------------------------ boards
def menu_icecream():
    w, h = 256, 360
    img = wood(w, h, hexc("7a4a24"), hexc("3e2210"), seed=5)
    d = ImageDraw.Draw(img)
    d.rectangle((14, 14, w - 14, h - 14), fill=hexc("23302a"))
    chalk = hexc("f4f0e4")
    f = fh.font("Pacifico-Regular.ttf", 46)
    text_center(img, (w / 2, 48), "Menu", f, chalk)
    g = fh.font("Fredoka.ttf", 28)
    items = [("Cones", hexc("ffb8d4")), ("Sundaes", hexc("fff1c9")), ("Popsicles", hexc("b8e8ff")), ("Milkshakes", hexc("ffd0a0"))]
    for k, (t, c) in enumerate(items):
        y = 120 + k * 58
        d.ellipse((30, y - 12, 54, y + 12), fill=c)
        d.text((68, y - 18), t, font=g, fill=chalk)
    save(img.filter(ImageFilter.GaussianBlur(0.4)), "menu_icecream.png")


def arrow(name, text, col, flip=False):
    w, h = 300, 84
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pts = [(6, 10), (w - 46, 10), (w - 6, h / 2), (w - 46, h - 10), (6, h - 10)]
    if flip:
        pts = [(w - x, y) for x, y in pts]
    m = shape_mask(w, h, lambda dd: dd.polygon(pts, fill=255))
    img.paste(wood(w, h, col, mix(col, (0, 0, 0, 255), 0.35), seed=len(name)), (0, 0), m)
    d = ImageDraw.Draw(img)
    d.polygon(pts, outline=hexc("3a2210"), width=5)
    bevel(img, m, width=3)
    f = fit_font("Fredoka.ttf", text, w - 80, 46, 3)
    text_center(img, (w / 2 - (0 if flip else 14) + (14 if flip else 0), h / 2), text, f, hexc("fff6e0"), 3, hexc("3a2210"))
    save(img, "arrow_%s.png" % name)


def board_coconuts():
    w, h = 320, 180
    img = wood(w, h, hexc("c48a50"), hexc("8a5a2a"), planks=2, seed=33)
    d = ImageDraw.Draw(img)
    rounded(d, (10, 10, w - 10, h - 10), 16, outline=hexc("5a3418"), width=6)
    f = fh.font("Lobster-Regular.ttf", 64)
    text_center(img, (w / 2, 66), "Coconuts", f, hexc("3a1e0c"))
    g = fh.font("KaushanScript-Regular.ttf", 38)
    text_center(img, (w / 2, 130), "Fresh & Cold", g, hexc("3a1e0c"))
    save(img, "board_coconuts.png")


# ------------------------------------------------------------------ materials
def thatch():
    """Golden palm thatch in overlapping tiers: each tier is a band of straw strands with a shadow
    under its lower edge, so the roof reads as layered from a distance."""
    w, h = 256, 256
    rnd = random.Random(4)
    img = Image.new("RGBA", (w, h), hexc("d8b060"))
    d = ImageDraw.Draw(img)
    tier = 64
    for row in range(0, h + tier, tier):
        d.rectangle((0, row - tier, w, row), fill=hexc("e8c474"))
        for _ in range(260):
            x = rnd.randrange(-6, w + 6)
            ln = rnd.randrange(tier - 10, tier + 8)
            c = mix(hexc("fae4a0"), hexc("b88a3c"), rnd.random() * 0.6)
            d.line([(x, row - ln), (x + rnd.randrange(-3, 4), row)], fill=c, width=rnd.choice((2, 3, 3, 4)))
        for x in range(0, w, 3):   # the ragged lower edge of the tier, with its shadow
            y = row + rnd.randrange(-3, 5)
            d.line([(x, y), (x, y + 4)], fill=hexc("9a7030"), width=2)
    save(img.filter(ImageFilter.GaussianBlur(0.4)), "thatch.png")


def fringe():
    """A ragged straw edge hanging under the roofs (transparent at the tips)."""
    w, h = 512, 96
    rnd = random.Random(9)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, w, 18), fill=hexc("b08a40"))
    for _ in range(700):
        x = rnd.randrange(0, w)
        ln = rnd.randrange(40, h)
        c = mix(hexc("eccf80"), hexc("8a6224"), rnd.random() * 0.8)
        d.line([(x, 0), (x + rnd.randrange(-5, 6), ln)], fill=c, width=rnd.choice((2, 3, 4)))
    save(img, "fringe.png")


def awning():
    w, h = 512, 160
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    n = 8
    sw = w / n
    for k in range(n):
        c = hexc("ff8ab8") if k % 2 == 0 else hexc("fff6f0")
        d.rectangle((k * sw, 0, (k + 1) * sw, h - 40), fill=c)
        d.pieslice((k * sw, h - 80, (k + 1) * sw, h), 0, 180, fill=c)
    for k in range(n + 1):
        d.line([(k * sw, 0), (k * sw, h - 40)], fill=hexc("e870a0"), width=2)
    d.rectangle((0, 0, w, 10), fill=hexc("f0f0f0"))
    save(img.filter(ImageFilter.GaussianBlur(0.6)), "awning.png")


def waves(name, back, wave_cols, foam):
    w, h = 512, 192
    img = wood(w, h, back, mix(back, (0, 0, 0, 255), 0.12), vertical=True, planks=8, seed=len(name))
    d = ImageDraw.Draw(img)
    for k, c in enumerate(wave_cols):
        y0 = 60 + k * 46
        pts = [(0, h)]
        for x in range(0, w + 8, 8):
            pts.append((x, y0 + math.sin(x / w * math.tau * 2 + k) * 18))
        pts.append((w, h))
        d.polygon(pts, fill=c)
        d.line(pts[1:-1], fill=foam, width=6)
    save(img.filter(ImageFilter.GaussianBlur(0.5)), name + ".png")


def shell():
    w = 200
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.pieslice((10, 20, w - 10, w + 60), 180, 360, fill=hexc("ffb4b8"), outline=hexc("d0707a"), width=5)
    d.polygon([(w / 2 - 36, w - 42), (w / 2 + 36, w - 42), (w / 2 + 12, w - 14), (w / 2 - 12, w - 14)], fill=hexc("ff9aa4"),
              outline=hexc("d0707a"))
    for k in range(1, 8):
        a = math.pi + k * math.pi / 8
        d.line([(w / 2, w - 40), (w / 2 + math.cos(a) * 92, w - 40 + math.sin(a) * 90)], fill=hexc("d0707a"), width=4)
    save(img, "shell.png")


def starfish():
    w = 160
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = w / 2
    pts = [(cx + math.cos(k * math.tau / 10 - math.pi / 2) * (74 if k % 2 == 0 else 30),
            cy + math.sin(k * math.tau / 10 - math.pi / 2) * (74 if k % 2 == 0 else 30)) for k in range(10)]
    d.polygon(pts, fill=hexc("ff8a4a"), outline=hexc("c85a24"))
    for k in range(5):
        a = k * math.tau / 5 - math.pi / 2
        for r in (20, 36, 52):
            x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
            d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=hexc("ffd0a0"))
    save(img, "starfish.png")


def wax():
    w, h = 256, 96
    img = Image.new("RGBA", (w, h), hexc("2a7ad0"))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 18, w, h - 18), fill=hexc("fbf6ea"))
    f = fh.font("Bevan-Regular.ttf", 48)
    text_center(img, (w / 2, h / 2), "WAX", f, hexc("1e4e8a"))
    save(img, "wax.png")


def main():
    sign_icecream()
    sign_surf()
    sign_beach()
    menu_icecream()
    arrow("rentals", "RENTALS", hexc("c8904a"))
    arrow("surfgear", "SURF GEAR", hexc("3a9ad0"), flip=True)
    arrow("snacks", "SNACKS", hexc("e8a23c"))
    arrow("drinks", "DRINKS", hexc("b0703a"), flip=True)
    board_coconuts()
    thatch()
    fringe()
    awning()
    waves("wave_panel", hexc("f6f0e0"), [hexc("6fd0d0"), hexc("2aa0b0")], hexc("ffffff"))
    waves("wave_blue", hexc("c8904a"), [hexc("3a9ad0"), hexc("1e6ab0")], hexc("e8f8ff"))
    shell()
    starfish()
    wax()


if __name__ == "__main__":
    main()
