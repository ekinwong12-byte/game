#!/usr/bin/env python3
"""Paints the textures for Restaurant 2's Food Hall stalls (assets/foodhall/).

Hand-painted look: soft gradients, wood grain, chalk drawings, tile patterns. Writes:
  sign_<stall>.png   the six shop signs (transparent outside the board)
  chalk_<stall>.png  a chalkboard menu for each stall
  noren.png, majolica.png, terracotta.png, scallop.png, fleur.png, grill_panel.png,
  stone.png, slats.png, jp_roof.png, brick.png, carved.png    materials

The sign lettering uses free (SIL OFL) display fonts: Lobster, Pacifico, Great Vibes, Bevan and
Fredoka from Google Fonts. Pass the folder they are in:  python3 make_food_hall_art.py FONT_DIR
(without them it falls back to DejaVu). The Japanese sign uses the system's IPAGothic font.
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "foodhall")
FONTS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "tools", "fonts")
FALLBACK = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
JP_FONT = "/usr/share/fonts/truetype/fonts-japanese-gothic.ttf"
random.seed(7)


def font(name, size):
    for path in (os.path.join(FONTS, name), name, FALLBACK):
        if os.path.exists(path):
            f = ImageFont.truetype(path, size)
            if name.startswith("Fredoka"):
                try:
                    f.set_variation_by_name("Bold")
                except Exception:
                    pass
            return f
    return ImageFont.load_default()


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name), optimize=True)
    print("wrote", name, img.size)


# ------------------------------------------------------------------ painting helpers
def wood(w, h, base, dark, vertical=False, planks=0, seed=1):
    """Wood grain: streaky noise along the grain, optional plank seams."""
    rnd = random.Random(seed)
    img = Image.new("RGBA", (w, h), base)
    d = ImageDraw.Draw(img)
    n = h if not vertical else w
    for i in range(n):
        t = 0.5 + 0.5 * math.sin(i * 0.37 + rnd.random() * 0.6) * math.sin(i * 0.071)
        c = mix(base, dark, 0.25 * t + 0.08 * rnd.random())
        if vertical:
            d.line([(i, 0), (i, h)], fill=c)
        else:
            d.line([(0, i), (w, i)], fill=c)
    for _ in range((w * h) // 900):   # little knots and streaks
        x, y = rnd.randrange(w), rnd.randrange(h)
        ln = rnd.randrange(10, 50)
        c = mix(base, dark, 0.45 + 0.3 * rnd.random())
        if vertical:
            d.line([(x, y), (x, y + ln)], fill=c, width=1)
        else:
            d.line([(x, y), (x + ln, y)], fill=c, width=1)
    if planks:
        step = (w if vertical else h) / planks
        for k in range(1, planks):
            p = int(k * step)
            if vertical:
                d.line([(p, 0), (p, h)], fill=mix(dark, (0, 0, 0, 255), 0.3), width=2)
                d.line([(p + 2, 0), (p + 2, h)], fill=mix(base, (255, 255, 255, 255), 0.15), width=1)
            else:
                d.line([(0, p), (w, p)], fill=mix(dark, (0, 0, 0, 255), 0.3), width=2)
                d.line([(0, p + 2), (w, p + 2)], fill=mix(base, (255, 255, 255, 255), 0.15), width=1)
    return img.filter(ImageFilter.GaussianBlur(0.6))


def vgrad(w, h, top, bottom):
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=mix(top, bottom, y / max(h - 1, 1)))
    return img


def shape_mask(w, h, draw_fn):
    m = Image.new("L", (w, h), 0)
    draw_fn(ImageDraw.Draw(m))
    return m


def paste_masked(dst, src, mask, at=(0, 0)):
    dst.paste(src, at, mask)


def text_center(img, xy, text, fnt, fill, stroke=0, stroke_fill=None, shadow=None):
    d = ImageDraw.Draw(img)
    bb = d.textbbox((0, 0), text, font=fnt, stroke_width=stroke)
    x = xy[0] - (bb[0] + bb[2]) / 2
    y = xy[1] - (bb[1] + bb[3]) / 2
    if shadow:
        sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).text((x + shadow[0], y + shadow[1]), text, font=fnt, fill=shadow[2], stroke_width=stroke, stroke_fill=shadow[2])
        img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(2)))
    d.text((x, y), text, font=fnt, fill=fill, stroke_width=stroke, stroke_fill=stroke_fill)


def fit_font(name, text, max_w, size, stroke=0):
    while size > 10:
        f = font(name, size)
        bb = ImageDraw.Draw(Image.new("L", (1, 1))).textbbox((0, 0), text, font=f, stroke_width=stroke)
        if bb[2] - bb[0] <= max_w:
            return f
        size -= 2
    return font(name, size)


def bevel(img, mask, light=0.22, dark=0.28, width=4):
    """A soft painted edge highlight (top-left) and shade (bottom-right) inside a shape."""
    w, h = img.size
    m = mask.filter(ImageFilter.GaussianBlur(width))
    hi = Image.new("RGBA", (w, h), (255, 245, 220, 0))
    sh = Image.new("RGBA", (w, h), (20, 8, 0, 0))
    edge = Image.eval(m, lambda v: 255 - v)
    edge = Image.composite(edge, Image.new("L", (w, h), 0), mask)
    top = Image.new("L", (w, h), 0)
    bot = Image.new("L", (w, h), 0)
    for y in range(h):
        top.paste(int(255 * light * max(0.0, 1 - y / (h * 0.5))), (0, y, w, y + 1))
        bot.paste(int(255 * dark * max(0.0, (y - h * 0.5) / (h * 0.5))), (0, y, w, y + 1))
    from PIL import ImageChops
    hi.putalpha(ImageChops.multiply(edge, top))
    sh.putalpha(ImageChops.multiply(edge, bot))
    img.alpha_composite(hi)
    img.alpha_composite(sh)


def rounded(d, box, r, **kw):
    d.rounded_rectangle(box, r, **kw)


# ------------------------------------------------------------------ signs
def sign_sarawak():
    w, h = 640, 200
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # a carved dark-wood board with scrolled ends
    m = shape_mask(w, h, lambda d: (rounded(d, (40, 18, w - 40, h - 18), 40, fill=255),
                                    d.ellipse((6, 50, 86, 150), fill=255), d.ellipse((w - 86, 50, w - 6, 150), fill=255)))
    board = wood(w, h, hexc("6a3c1c"), hexc("3a1e0c"), planks=0, seed=3)
    img.paste(board, (0, 0), m)
    inner = shape_mask(w, h, lambda d: rounded(d, (64, 36, w - 64, h - 36), 28, fill=255))
    lite = wood(w, h, hexc("8c5428"), hexc("5a3014"), seed=4)
    img.paste(lite, (0, 0), inner)
    d = ImageDraw.Draw(img)
    rounded(d, (64, 36, w - 64, h - 36), 28, outline=hexc("e8b84a"), width=5)
    for cx in (46, w - 46):   # gold scroll spirals on the ends
        for k in range(5):
            r = 30 - k * 6
            d.arc((cx - r, 100 - r, cx + r, 100 + r), 40 + k * 40, 330 + k * 40, fill=hexc("e8b84a"), width=4)
    bevel(img, m)
    f = fit_font("Fredoka.ttf", "Sarawak", w - 170, 108, 6)
    text_center(img, (w / 2, h / 2 + 2), "Sarawak", f, hexc("fff0cf"), 6, hexc("3a1c08"), shadow=(3, 5, (0, 0, 0, 160)))
    save(img, "sign_sarawak.png")


def sign_japanese():
    w, h = 640, 200
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    frame = shape_mask(w, h, lambda d: d.rectangle((6, 8, w - 6, h - 8), fill=255))
    img.paste(wood(w, h, hexc("5a3620"), hexc("2e1a0c"), seed=5), (0, 0), frame)
    inner = shape_mask(w, h, lambda d: d.rectangle((26, 26, w - 26, h - 26), fill=255))
    img.paste(vgrad(w, h, hexc("fbf3df"), hexc("efe0bd")), (0, 0), inner)
    d = ImageDraw.Draw(img)
    d.rectangle((26, 26, w - 26, h - 26), outline=hexc("8a6040"), width=3)
    # the rising sun over a little mountain
    d.ellipse((60, 52, 150, 142), fill=hexc("d42a1e"))
    d.polygon([(46, 156), (105, 96), (164, 156)], fill=hexc("2a3a6a"))
    d.polygon([(90, 111), (105, 96), (120, 111), (112, 116), (105, 110), (98, 116)], fill=hexc("ffffff"))
    jp = font(JP_FONT, 92)
    text_center(img, (390, 86), "日本料理", jp, hexc("1c1410"), 1, hexc("1c1410"))
    en = font("Bevan-Regular.ttf", 26)
    text_center(img, (390, 152), "J A P A N E S E", en, hexc("2a2018"))
    bevel(img, frame, 0.25, 0.3, 3)
    save(img, "sign_japanese.png")


def sign_italian():
    w, h = 560, 220
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    m = shape_mask(w, h, lambda d: (d.rectangle((20, 60, w - 20, h - 14), fill=255), d.ellipse((20, 8, w - 20, 120), fill=255)))
    img.paste(vgrad(w, h, hexc("fdf6e4"), hexc("eadbb6")), (0, 0), m)
    d = ImageDraw.Draw(img)
    d.arc((20, 8, w - 20, 120), 180, 360, fill=hexc("8a6a48"), width=6)
    d.line([(23, 64), (23, h - 14)], fill=hexc("8a6a48"), width=6)
    d.line([(w - 23, 64), (w - 23, h - 14)], fill=hexc("8a6a48"), width=6)
    d.line([(20, h - 17), (w - 20, h - 17)], fill=hexc("8a6a48"), width=6)
    f = fit_font("Lobster-Regular.ttf", "Italiano", w - 110, 118)
    text_center(img, (w / 2, 112), "Italiano", f, hexc("2a1c12"), shadow=(2, 4, (90, 60, 30, 120)))
    for i, c in enumerate(("2f8a3a", "f7f3ea", "c8302a")):   # the tricolore under the name
        d.rectangle((w / 2 - 54 + i * 36, 172, w / 2 - 18 + i * 36, 186), fill=hexc(c), outline=hexc("8a6a48"))
    bevel(img, m)
    save(img, "sign_italian.png")


def eiffel(d, cx, top, hgt, col):
    base = top + hgt
    d.polygon([(cx - 2, top), (cx + 2, top), (cx + 10, top + hgt * 0.55), (cx + 26, base), (cx + 14, base),
               (cx + 6, top + hgt * 0.75), (cx - 6, top + hgt * 0.75), (cx - 14, base), (cx - 26, base), (cx - 10, top + hgt * 0.55)], fill=col)
    d.rectangle((cx - 13, top + hgt * 0.53, cx + 13, top + hgt * 0.58), fill=col)
    d.rectangle((cx - 19, top + hgt * 0.75, cx + 19, top + hgt * 0.8), fill=col)
    d.chord((cx - 10, base - 18, cx + 10, base + 6), 180, 360, fill=(0, 0, 0, 0))


def sign_french():
    w, h = 640, 240
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    m = shape_mask(w, h, lambda d: (d.rectangle((14, 90, w - 14, h - 10), fill=255), d.ellipse((60, 18, w - 60, 170), fill=255),
                                    d.rectangle((60, 90, w - 60, 170), fill=255)))
    img.paste(vgrad(w, h, hexc("fdf8ea"), hexc("efe2c2")), (0, 0), m)
    d = ImageDraw.Draw(img)
    gold = hexc("c79a3a")
    d.arc((66, 24, w - 66, 164), 180, 360, fill=gold, width=7)
    d.line([(20, 96), (68, 96)], fill=gold, width=7)
    d.line([(w - 68, 96), (w - 20, 96)], fill=gold, width=7)
    d.rectangle((17, 93, w - 17, h - 13), outline=gold, width=7)
    d.rectangle((30, 106, w - 30, h - 26), outline=hexc("e3c88a"), width=2)
    for x in (18, w - 18):   # little gold finials
        d.ellipse((x - 12, 70, x + 12, 94), fill=gold)
    eiffel(d, w / 2, 30, 74, hexc("2a1c14"))
    f = fit_font("GreatVibes-Regular.ttf", "Bistro Français", w - 90, 110)
    text_center(img, (w / 2, 160), "Bistro Français", f, hexc("1e140e"), shadow=(2, 4, (90, 60, 30, 110)))
    bevel(img, m)
    save(img, "sign_french.png")


def cup(d, cx, cy, s, col, steam=True):
    d.chord((cx - 22 * s, cy - 24 * s, cx + 22 * s, cy + 16 * s), 0, 180, fill=col)
    d.rectangle((cx - 22 * s, cy - 6 * s, cx + 22 * s, cy - 4 * s), fill=col)
    d.arc((cx + 14 * s, cy - 6 * s, cx + 34 * s, cy + 10 * s), 270, 90, fill=col, width=int(4 * s))
    d.ellipse((cx - 30 * s, cy + 12 * s, cx + 30 * s, cy + 20 * s), fill=col)
    if steam:
        for k in (-1, 0, 1):
            x = cx + k * 10 * s
            d.arc((x - 6 * s, cy - 34 * s, x + 6 * s, cy - 22 * s), 90, 270, fill=col, width=int(3 * s))
            d.arc((x - 6 * s, cy - 46 * s, x + 6 * s, cy - 34 * s), 270, 90, fill=col, width=int(3 * s))


def sign_dessert():
    w, h = 640, 240
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    m = shape_mask(w, h, lambda d: (rounded(d, (14, 66, w - 14, h - 14), 60, fill=255), d.ellipse((w / 2 - 70, 6, w / 2 + 70, 120), fill=255)))
    img.paste(vgrad(w, h, hexc("c4566e"), hexc("9a3450")), (0, 0), m)
    d = ImageDraw.Draw(img)
    gold = hexc("f0c060")
    rounded(d, (24, 76, w - 24, h - 24), 52, outline=gold, width=6)
    d.arc((w / 2 - 62, 14, w / 2 + 62, 112), 196, 344, fill=gold, width=6)
    d.ellipse((w / 2 - 44, 22, w / 2 + 44, 104), fill=hexc("fbe9ea"))
    cup(d, w / 2, 70, 0.95, hexc("9a3450"))
    f = fit_font("Pacifico-Regular.ttf", "Dessert & Drinks", w - 90, 76, 5)
    text_center(img, (w / 2, 150), "Dessert & Drinks", f, hexc("fff6f0"), 5, hexc("5a1a2c"), shadow=(2, 4, (40, 0, 10, 140)))
    bevel(img, m)
    save(img, "sign_dessert.png")


def flame(d, cx, base, s):
    d.polygon([(cx, base - 70 * s), (cx + 26 * s, base - 30 * s), (cx + 22 * s, base), (cx - 22 * s, base), (cx - 26 * s, base - 30 * s),
               (cx - 10 * s, base - 50 * s)], fill=hexc("f0601a"))
    d.polygon([(cx + 2 * s, base - 44 * s), (cx + 15 * s, base - 18 * s), (cx + 10 * s, base), (cx - 10 * s, base), (cx - 14 * s, base - 16 * s)],
              fill=hexc("ffc02a"))
    d.ellipse((cx - 7 * s, base - 18 * s, cx + 7 * s, base - 2 * s), fill=hexc("fff2a0"))


def sign_grill():
    w, h = 640, 260
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    m = shape_mask(w, h, lambda d: (rounded(d, (14, 60, w - 14, h - 10), 26, fill=255), d.ellipse((w / 2 - 54, 6, w / 2 + 54, 100), fill=255)))
    img.paste(wood(w, h, hexc("5a3218"), hexc("2a1408"), planks=3, seed=9), (0, 0), m)
    d = ImageDraw.Draw(img)
    iron = hexc("2a2a2e")
    rounded(d, (14, 60, w - 14, h - 10), 26, outline=iron, width=9)
    for x in range(40, w - 20, 70):   # rivets on the iron band
        for y in (66, h - 16):
            d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=hexc("8a8a90"))
    d.ellipse((w / 2 - 54, 6, w / 2 + 54, 100), fill=hexc("3a2010"), outline=iron, width=6)
    flame(d, w / 2, 88, 0.95)
    f = fit_font("Lobster-Regular.ttf", "House Specials", w - 110, 86, 4)
    text_center(img, (w / 2, 132), "House Specials", f, hexc("fff0cf"), 4, hexc("1c0c04"), shadow=(2, 4, (0, 0, 0, 160)))
    rounded(d, (w / 2 - 110, 180, w / 2 + 110, 232), 10, fill=hexc("d8a040"), outline=hexc("6a4010"), width=3)
    g = font("Bevan-Regular.ttf", 38)
    text_center(img, (w / 2, 206), "G R I L L", g, hexc("2a1408"))
    bevel(img, m)
    save(img, "sign_grill.png")


# ------------------------------------------------------------------ chalkboard menus
def chalk_board(draw_icon, name, lines=4):
    w, h = 256, 320
    img = wood(w, h, hexc("7a4a24"), hexc("3e2210"), seed=len(name))
    d = ImageDraw.Draw(img)
    d.rectangle((16, 16, w - 16, h - 16), fill=hexc("1e2a24"))
    noise = Image.effect_noise((w - 32, h - 32), 18).convert("L")
    tint = Image.new("RGBA", (w - 32, h - 32), (255, 255, 255, 0))
    tint.putalpha(Image.eval(noise, lambda v: max(0, v - 120) // 3))
    img.alpha_composite(tint, (16, 16))
    chalk = (238, 236, 224, 255)
    draw_icon(d, w / 2, 92, chalk)
    rnd = random.Random(name)
    for k in range(lines):
        y = 170 + k * 32
        d.ellipse((34, y - 4, 42, y + 4), fill=chalk)
        x = 54
        while x < w - 46:
            ln = rnd.randrange(14, 40)
            d.line([(x, y), (min(x + ln, w - 46), y + rnd.choice((-1, 0, 1)))], fill=chalk, width=3)
            x += ln + 9
    img = img.filter(ImageFilter.GaussianBlur(0.5))
    save(img, "chalk_%s.png" % name)


def ic_bowl(d, cx, cy, c):
    d.chord((cx - 54, cy - 30, cx + 54, cy + 46), 0, 180, outline=c, width=4)
    d.line([(cx - 56, cy + 8), (cx + 56, cy + 8)], fill=c, width=4)
    d.line([(cx - 20, cy + 44), (cx + 20, cy + 44)], fill=c, width=4)
    for k in (-1, 0, 1):
        x = cx + k * 20
        d.arc((x - 8, cy - 36, x + 8, cy - 14), 90, 270, fill=c, width=3)
        d.arc((x - 8, cy - 56, x + 8, cy - 34), 270, 90, fill=c, width=3)


def ic_ramen(d, cx, cy, c):
    ic_bowl(d, cx, cy, c)
    d.line([(cx + 10, cy - 50), (cx + 64, cy - 4)], fill=c, width=4)
    d.line([(cx + 22, cy - 54), (cx + 70, cy - 12)], fill=c, width=4)


def ic_pizza(d, cx, cy, c):
    d.polygon([(cx, cy + 50), (cx - 56, cy - 40), (cx + 56, cy - 40)], outline=c, width=4)
    d.arc((cx - 60, cy - 58, cx + 60, cy - 24), 180, 360, fill=c, width=5)
    for x, y in ((-18, -24), (14, -18), (-2, 8), (-26, -2)):
        d.ellipse((cx + x - 7, cy + y - 7, cx + x + 7, cy + y + 7), outline=c, width=3)


def ic_croissant(d, cx, cy, c):
    for k in range(5):
        t = (k - 2) * 0.42
        x = cx + math.sin(t) * 46
        y = cy + 14 - math.cos(t) * 26
        r = 24 - abs(k - 2) * 6
        d.ellipse((x - r, y - r * 0.8, x + r, y + r * 0.8), outline=c, width=4)


def ic_cup(d, cx, cy, c):
    d.rectangle((cx - 36, cy - 26, cx + 30, cy + 34), outline=c, width=4)
    d.arc((cx + 18, cy - 14, cx + 52, cy + 20), 270, 90, fill=c, width=4)
    d.line([(cx - 50, cy + 44), (cx + 50, cy + 44)], fill=c, width=4)
    for k in (-1, 0, 1):
        x = cx - 4 + k * 18
        d.arc((x - 7, cy - 46, x + 7, cy - 28), 90, 270, fill=c, width=3)


def ic_steak(d, cx, cy, c):
    d.ellipse((cx - 62, cy - 32, cx + 56, cy + 40), outline=c, width=4)
    d.ellipse((cx - 20, cy - 10, cx + 4, cy + 12), outline=c, width=3)
    for k in range(4):
        x = cx - 40 + k * 24
        d.line([(x, cy - 18), (x + 26, cy + 26)], fill=c, width=3)


# ------------------------------------------------------------------ tiling materials
def noren():
    w, h = 256, 256
    img = Image.new("RGBA", (w, h), hexc("1e2c5a"))
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=mix(hexc("26366c"), hexc("16204a"), y / h))
    # seigaiha waves (white arcs) across the lower half
    for row in range(4):
        cy = 150 + row * 30
        off = 0 if row % 2 == 0 else 32
        for k in range(-1, 6):
            cx = k * 64 + off
            for r in (30, 22, 14):
                d.arc((cx - r, cy - r, cx + r, cy + r), 180, 360, fill=hexc("f4f2ea"), width=3)
    d.rectangle((0, 0, w, 14), fill=hexc("121a3a"))
    save(img.filter(ImageFilter.GaussianBlur(0.5)), "noren.png")


def majolica():
    w = 256
    img = Image.new("RGBA", (w, w), hexc("f6efdc"))
    d = ImageDraw.Draw(img)
    t = 64
    for i in range(4):
        for j in range(4):
            x, y = i * t, j * t
            d.rectangle((x, y, x + t - 1, y + t - 1), outline=hexc("c8bfa6"), width=2)
            cx, cy = x + t / 2, y + t / 2
            d.polygon([(cx, y + 6), (x + t - 6, cy), (cx, y + t - 6), (x + 6, cy)], outline=hexc("2a5aa0"), width=3)
            d.ellipse((cx - 11, cy - 11, cx + 11, cy + 11), fill=hexc("e8a82a"))
            d.ellipse((cx - 5, cy - 5, cx + 5, cy + 5), fill=hexc("2a5aa0"))
            for qx, qy in ((x, y), (x + t, y), (x, y + t), (x + t, y + t)):
                d.pieslice((qx - 14, qy - 14, qx + 14, qy + 14), 0, 360, fill=hexc("2a5aa0"))
                d.pieslice((qx - 7, qy - 7, qx + 7, qy + 7), 0, 360, fill=hexc("3f9a6a"))
    save(img.filter(ImageFilter.GaussianBlur(0.6)), "majolica.png")


def terracotta():
    w = 256
    img = Image.new("RGBA", (w, w), hexc("8a3a1c"))
    d = ImageDraw.Draw(img)
    rows, cols = 6, 6
    th, tw = w / rows, w / cols
    rnd = random.Random(3)
    for r in range(rows):
        for c in range(cols):
            x = c * tw + (tw / 2 if r % 2 else 0)
            y = r * th
            base = mix(hexc("d0683a"), hexc("b8502a"), rnd.random())
            for xx in (x, x - w):
                for k in range(int(tw)):
                    t = k / tw
                    shade = 0.75 + 0.35 * math.sin(t * math.pi)
                    col = tuple(min(255, int(base[i] * shade)) for i in range(3)) + (255,)
                    d.line([(xx + k, y), (xx + k, y + th - 3)], fill=col)
            d.line([(x, y + th - 3), (x + tw, y + th - 3)], fill=hexc("5a2210"), width=3)
    save(img.filter(ImageFilter.GaussianBlur(0.7)), "terracotta.png")


def scallop():
    w = 256
    img = Image.new("RGBA", (w, w), hexc("f4c8cc"))
    d = ImageDraw.Draw(img)
    r = 32
    for row in range(-1, 9):
        y = row * r
        off = 0 if row % 2 == 0 else r
        for k in range(-1, 5):
            cx = k * 2 * r + off
            d.ellipse((cx - r, y - r, cx + r, y + r), fill=hexc("f7d6d8"), outline=hexc("e0a8ae"), width=3)
            d.arc((cx - r + 8, y - r + 8, cx + r - 8, y + r - 8), 200, 340, fill=hexc("fff0f0"), width=3)
    save(img.filter(ImageFilter.GaussianBlur(0.6)), "scallop.png")


def fleur():
    w, h = 256, 160
    img = vgrad(w, h, hexc("fbf4e2"), hexc("ece0c2"))
    d = ImageDraw.Draw(img)
    gold = hexc("c79a3a")
    d.rectangle((14, 14, w - 14, h - 14), outline=gold, width=5)
    d.rectangle((24, 24, w - 24, h - 24), outline=hexc("e0c486"), width=2)
    cx, cy = w / 2, h / 2
    d.ellipse((cx - 9, cy - 46, cx + 9, cy - 4), fill=gold)
    d.polygon([(cx, cy - 56), (cx + 9, cy - 30), (cx - 9, cy - 30)], fill=gold)
    for s in (-1, 1):
        d.arc((cx + s * 6 - 26, cy - 40, cx + s * 6 + 26, cy + 10), 180 if s > 0 else 270, 270 if s > 0 else 360, fill=gold, width=7)
        d.ellipse((cx + s * 30 - 7, cy - 8, cx + s * 30 + 7, cy + 6), fill=gold)
    d.rectangle((cx - 26, cy + 2, cx + 26, cy + 10), fill=gold)
    d.polygon([(cx - 8, cy + 10), (cx + 8, cy + 10), (cx, cy + 40)], fill=gold)
    save(img.filter(ImageFilter.GaussianBlur(0.5)), "fleur.png")


def grill_panel():
    w, h = 256, 160
    img = wood(w, h, hexc("8a5428"), hexc("4a2810"), vertical=True, planks=5, seed=11)
    d = ImageDraw.Draw(img)
    iron = hexc("2c2a2a")
    d.rectangle((0, 0, w - 1, h - 1), outline=iron, width=12)
    d.line([(10, 10), (w - 10, h - 10)], fill=iron, width=14)
    d.line([(10, h - 10), (w - 10, 10)], fill=iron, width=14)
    for x, y in ((6, 6), (w - 6, 6), (6, h - 6), (w - 6, h - 6), (w / 2, 6), (w / 2, h - 6), (w / 2, h / 2)):
        d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=hexc("9a9aa0"))
    save(img.filter(ImageFilter.GaussianBlur(0.5)), "grill_panel.png")


def stone():
    w = 256
    img = Image.new("RGBA", (w, w), hexc("b8a888"))
    d = ImageDraw.Draw(img)
    rnd = random.Random(5)
    bh = 32
    for r in range(w // bh):
        y = r * bh
        x = -rnd.randrange(0, 40)
        while x < w:
            bw = rnd.randrange(44, 80)
            col = mix(hexc("eadcbc"), hexc("cdb995"), rnd.random())
            d.rounded_rectangle((x + 2, y + 2, x + bw - 2, y + bh - 2), 5, fill=col)
            d.line([(x + 4, y + 4), (x + bw - 6, y + 4)], fill=mix(col, (255, 255, 255, 255), 0.35), width=2)
            x += bw
    save(img.filter(ImageFilter.GaussianBlur(0.8)), "stone.png")


def slats():
    w, h = 256, 128
    img = Image.new("RGBA", (w, h), hexc("3a2210"))
    d = ImageDraw.Draw(img)
    n = 12
    sw = w / n
    for k in range(n):
        x = k * sw
        for y in range(h):
            t = y / h
            d.line([(x + 3, y), (x + sw - 3, y)], fill=mix(hexc("e0a868"), hexc("b87a40"), t))
        d.line([(x + 4, 0), (x + 4, h)], fill=hexc("f4c888"), width=1)
    glow = vgrad(w, h, (255, 190, 90, 0), (255, 190, 90, 120))
    img.alpha_composite(glow)
    save(img.filter(ImageFilter.GaussianBlur(0.5)), "slats.png")


def jp_roof():
    w = 256
    img = Image.new("RGBA", (w, w), hexc("2a3242"))
    d = ImageDraw.Draw(img)
    cols = 8
    cw = w / cols
    for k in range(cols):
        x = k * cw
        for i in range(int(cw)):
            t = i / cw
            shade = 0.7 + 0.45 * math.sin(t * math.pi)
            col = tuple(min(255, int(c * shade)) for c in hexc("4a5670")[:3]) + (255,)
            d.line([(x + i, 0), (x + i, w)], fill=col)
    for y in range(0, w, 32):
        d.line([(0, y), (w, y)], fill=hexc("1c2230"), width=3)
    save(img.filter(ImageFilter.GaussianBlur(0.6)), "jp_roof.png")


def brick():
    w = 256
    img = Image.new("RGBA", (w, w), hexc("cfc0a8"))
    d = ImageDraw.Draw(img)
    rnd = random.Random(8)
    bh, bw = 24, 56
    for r in range(w // bh + 1):
        off = 0 if r % 2 == 0 else bw // 2
        for c in range(-1, w // bw + 1):
            x, y = c * bw + off, r * bh
            col = mix(hexc("c0603a"), hexc("9a4428"), rnd.random())
            d.rectangle((x + 2, y + 2, x + bw - 2, y + bh - 2), fill=col)
    save(img.filter(ImageFilter.GaussianBlur(0.7)), "brick.png")


def carved():
    """Sarawak: a gold Orang Ulu scroll motif carved into dark wood (counter front)."""
    w, h = 256, 96
    img = wood(w, h, hexc("5a3218"), hexc("2e1808"), seed=12)
    d = ImageDraw.Draw(img)
    gold = hexc("e2b04a")
    d.rectangle((3, 3, w - 3, h - 3), outline=gold, width=4)
    for k in range(4):
        cx = 32 + k * 64
        for s in (-1, 1):
            for r in (24, 16, 8):
                d.arc((cx - r + s * 14, h / 2 - r, cx + r + s * 14, h / 2 + r), 90 if s < 0 else 270, 270 if s < 0 else 450, fill=gold, width=4)
        d.line([(cx - 30, h / 2), (cx + 30, h / 2)], fill=gold, width=3)
    save(img.filter(ImageFilter.GaussianBlur(0.5)), "carved.png")


def main():
    sign_sarawak()
    sign_japanese()
    sign_italian()
    sign_french()
    sign_dessert()
    sign_grill()
    chalk_board(ic_bowl, "sarawak")
    chalk_board(ic_ramen, "japanese")
    chalk_board(ic_pizza, "italian")
    chalk_board(ic_croissant, "french")
    chalk_board(ic_cup, "dessert")
    chalk_board(ic_steak, "grill")
    noren()
    majolica()
    terracotta()
    scallop()
    fleur()
    grill_panel()
    stone()
    slats()
    jp_roof()
    brick()
    carved()


if __name__ == "__main__":
    main()
