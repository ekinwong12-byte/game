#!/usr/bin/env python3
"""Draws the expansion pictures (assets/ui/upgrades/<id>.png, 240 x 150): a small flat scene for
each new area, so you can tell at a glance what it is - a car and a P sign for the Car Park, stairs
down to a wine glass for the Wine Bar, tables on a roof at sunset for the Rooftop, and so on.
Outdoor places sit on a sky tile, indoor ones on a warm wall tile. No words in the pictures (they
would need translating), only "P", "VIP", "+4" and "2".
Usage: python3 tools/make_expansion_icons.py      (needs pillow)
"""
import math
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets/ui/upgrades')
W, H = 240, 150
K = 4                      # supersampling
FONT = os.path.join(ROOT, 'assets/fonts/NotoSansSC-subset.otf')

GOLD = (246, 186, 72, 255)
GOLD_D = (176, 106, 28, 255)
WALL = (232, 214, 190, 255)
WALL_D = (120, 84, 58, 255)
OUTLINE = (60, 40, 28, 255)
WHITE = (255, 255, 255, 255)
RED = (214, 64, 52, 255)
GREEN = (104, 170, 80, 255)
SKY = ((150, 205, 240), (214, 238, 252))
SUNSET = ((248, 150, 90), (255, 214, 150))
INDOOR = ((112, 72, 50), (150, 102, 70))
NIGHT = ((40, 34, 52), (70, 58, 80))


class Pic:
    def __init__(self, bg):
        self.im = Image.new('RGBA', (W * K, H * K), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        # rounded tile with a vertical gradient
        grad = Image.new('RGBA', (W * K, H * K))
        g = ImageDraw.Draw(grad)
        top, bot = bg
        for y in range(H * K):
            t = y / (H * K)
            g.line((0, y, W * K, y), fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (255,))
        mask = Image.new('L', (W * K, H * K), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, W * K - 1, H * K - 1), radius=18 * K, fill=255)
        self.im.paste(grad, (0, 0), mask)
        self.mask = mask

    # all coordinates in final pixels
    def rect(self, x0, y0, x1, y1, fill, outline=OUTLINE, w=2, r=3):
        self.d.rounded_rectangle((x0 * K, y0 * K, x1 * K, y1 * K), radius=r * K, fill=fill,
                                 outline=outline, width=int(w * K) if outline else 0)

    def ell(self, cx, cy, rx, ry, fill, outline=OUTLINE, w=2):
        self.d.ellipse(((cx - rx) * K, (cy - ry) * K, (cx + rx) * K, (cy + ry) * K), fill=fill,
                       outline=outline, width=int(w * K) if outline else 0)

    def poly(self, pts, fill, outline=OUTLINE, w=2):
        p = [(x * K, y * K) for x, y in pts]
        self.d.polygon(p, fill=fill)
        if outline:
            self.d.line(p + [p[0]], fill=outline, width=int(w * K), joint='curve')

    def line(self, pts, fill=OUTLINE, w=2):
        self.d.line([(x * K, y * K) for x, y in pts], fill=fill, width=int(w * K), joint='curve')

    def text(self, cx, cy, s, size, fill=WHITE, stroke=OUTLINE):
        f = ImageFont.truetype(FONT, size * K)
        self.d.text((cx * K, cy * K), s, font=f, fill=fill, anchor='mm', stroke_width=int(2.5 * K), stroke_fill=stroke)

    def ground(self, y, col):
        self.rect(-5, y, W + 5, H + 5, col, None, r=0)

    def badge(self, cx, cy, s, col=GOLD, size=22):
        self.ell(cx, cy, 20, 20, col, OUTLINE, 2.5)
        self.text(cx, cy - 1, s, size)

    def arrow(self, x0, x1, y, col=WHITE):
        d = 1 if x1 > x0 else -1
        self.line([(x0, y), (x1 - 8 * d, y)], OUTLINE, 11)
        self.poly([(x1, y), (x1 - 16 * d, y - 13), (x1 - 16 * d, y + 13)], col, OUTLINE, 2.5)
        self.line([(x0, y), (x1 - 10 * d, y)], col, 6)

    def save(self, name):
        # keep the tile shape (drawing never spills outside it)
        out = Image.new('RGBA', self.im.size, (0, 0, 0, 0))
        out.paste(self.im, (0, 0), self.mask)
        ImageDraw.Draw(out).rounded_rectangle((K, K, W * K - K, H * K - K), radius=18 * K,
                                              outline=(60, 40, 28, 160), width=2 * K)
        out.resize((W, H), Image.LANCZOS).save(os.path.join(OUT, name + '.png'))


# ---------------------------------------------------------------- reusable bits
def shop(p, x0, x1, y_top, y_bot, wall=WALL, awning=RED, door=True, muted=False):
    """A shop front: wall, striped awning, window and door."""
    p.rect(x0, y_top, x1, y_bot, wall)
    n = max(3, int((x1 - x0) / 14))
    sw = (x1 - x0 + 8) / n
    for i in range(n):
        a = x0 - 4 + i * sw
        p.poly([(a, y_top + 4), (a + sw, y_top + 4), (a + sw, y_top + 18), (a, y_top + 18)],
               awning if i % 2 == 0 else WHITE, None)
    p.rect(x0 - 4, y_top + 4, x1 + 4, y_top + 18, None, OUTLINE, 2, 2)
    p.rect(x0 + 6, y_top + 26, x0 + (x1 - x0) * 0.55, y_bot - 10, (170, 214, 236, 255))
    if door:
        p.rect(x1 - 26, y_top + 26, x1 - 8, y_bot, (150, 96, 60, 255) if not muted else (150, 130, 110, 255))


def table(p, cx, y, chairs=True, top=WHITE, r=13):
    if chairs:
        for dx in (-r - 6, r + 6):
            p.rect(cx + dx - 3, y - 8, cx + dx + 3, y + 14, (120, 76, 48, 255), OUTLINE, 1.5, 1)
    p.rect(cx - 2, y, cx + 2, y + 16, (90, 60, 40, 255), None)
    p.ell(cx, y, r, 4.5, top, OUTLINE, 2)


def parasol(p, cx, y_top, y_floor, col=RED):
    p.line([(cx, y_top), (cx, y_floor)], OUTLINE, 3)
    p.poly([(cx - 30, y_top + 12), (cx, y_top - 6), (cx + 30, y_top + 12)], col, OUTLINE, 2)
    p.ell(cx, y_top - 6, 3, 3, WHITE, OUTLINE, 1)


def car(p, cx, cy, col):
    p.poly([(cx - 30, cy + 2), (cx - 22, cy - 12), (cx + 14, cy - 12), (cx + 26, cy + 2)], col)
    p.rect(cx - 36, cy, cx + 36, cy + 16, col, OUTLINE, 2, 5)
    p.poly([(cx - 18, cy - 1), (cx - 14, cy - 9), (cx - 2, cy - 9), (cx - 2, cy - 1)], (190, 226, 244, 255), None)
    p.poly([(cx + 2, cy - 1), (cx + 2, cy - 9), (cx + 12, cy - 9), (cx + 18, cy - 1)], (190, 226, 244, 255), None)
    for dx in (-20, 20):
        p.ell(cx + dx, cy + 17, 7, 7, (50, 50, 56, 255), OUTLINE, 2)
        p.ell(cx + dx, cy + 17, 2.5, 2.5, (200, 200, 200, 255), None)


def bulbs(p, x0, x1, y, sag=10):
    pts = [(x0 + (x1 - x0) * t / 20, y + sag * math.sin(math.pi * t / 20)) for t in range(21)]
    p.line(pts, OUTLINE, 1.5)
    for t in range(1, 20, 2):
        x, yy = pts[t]
        p.ell(x, yy + 4, 3.2, 3.2, (255, 226, 120, 255), None)


def wine_glass(p, cx, cy, s=1.0):
    p.poly([(cx - 11 * s, cy - 20 * s), (cx + 11 * s, cy - 20 * s), (cx + 9 * s, cy - 4 * s), (cx, cy + 2 * s), (cx - 9 * s, cy - 4 * s)],
           (230, 240, 248, 230), OUTLINE, 2)
    p.poly([(cx - 10 * s, cy - 12 * s), (cx + 10 * s, cy - 12 * s), (cx + 8 * s, cy - 4 * s), (cx, cy + 1 * s), (cx - 8 * s, cy - 4 * s)],
           (150, 30, 50, 255), None)
    p.line([(cx, cy + 2 * s), (cx, cy + 16 * s)], OUTLINE, 2.5)
    p.ell(cx, cy + 17 * s, 9 * s, 2.5 * s, (230, 240, 248, 255), OUTLINE, 2)


def barrel(p, cx, cy, s=1.0):
    p.ell(cx, cy, 16 * s, 19 * s, (150, 90, 50, 255), OUTLINE, 2)
    for dy in (-9, 9):
        p.line([(cx - 15 * s, cy + dy * s), (cx + 15 * s, cy + dy * s)], (90, 60, 40, 255), 2.5)
    p.ell(cx, cy, 5 * s, 5 * s, (120, 70, 40, 255), OUTLINE, 1.5)


# ---------------------------------------------------------------- the pictures
def west_wing():
    p = Pic(SKY)
    p.ground(122, (170, 170, 160, 255))
    p.rect(128, 40, 232, 124, (205, 190, 172, 255), (110, 90, 74, 255))       # what you have (muted)
    for x in (148, 176, 204):
        p.rect(x - 8, 62, x + 8, 84, (180, 200, 210, 255), (110, 90, 74, 255), 1.5)
    p.rect(14, 40, 128, 124, GOLD, GOLD_D, 2.5)                                # the new wing
    for x in (40, 72, 100):
        table(p, x, 98, top=WHITE, r=10)
    p.arrow(110, 22, 62)
    p.save('west_wing')


def grand_hall():
    p = Pic(INDOOR)
    p.rect(8, 112, 232, 146, (196, 150, 96, 255), None, r=0)               # floor
    for x in (30, 210):
        p.rect(x - 9, 30, x + 9, 114, (240, 228, 206, 255))                 # columns
        p.rect(x - 13, 26, x + 13, 34, (240, 228, 206, 255))
    for x in (70, 120, 170):
        table(p, x, 116, top=WHITE, r=13)
    cx, cy = 120, 46                                                          # chandelier
    p.line([(cx, 6), (cx, cy - 6)], OUTLINE, 2)
    p.ell(cx, cy, 34, 9, GOLD, OUTLINE, 2)
    for k in range(7):
        x = cx - 30 + k * 10
        p.line([(x, cy + 3), (x, cy + 14)], GOLD_D, 2)
        p.ell(x, cy + 17, 3, 4, (255, 240, 170, 255), None)
    p.save('grand_hall')


def terrace():
    p = Pic(SKY)
    p.ground(96, GREEN)
    p.rect(-5, 110, W + 5, H + 5, (186, 148, 104, 255), None, r=0)          # decking
    for x in range(14, 236, 18):                                              # fence
        p.rect(x - 3, 78, x + 3, 102, WHITE, OUTLINE, 1.5, 1)
    p.line([(8, 86), (232, 86)], OUTLINE, 2)
    for cx in (70, 170):
        parasol(p, cx, 40, 118)
        table(p, cx, 118, r=14)
    for cx, cy in ((24, 58), (216, 54)):                                      # trees
        p.ell(cx, cy, 16, 18, (70, 140, 70, 255))
    p.save('terrace')


def sidewalk_cafe():
    p = Pic(SKY)
    p.ground(104, (196, 196, 190, 255))                                       # pavement
    for x in range(-5, W, 30):
        p.line([(x, 104), (x + 10, 150)], (170, 170, 166, 255), 1.5)
    shop(p, 18, 222, 22, 104, awning=(40, 120, 90, 255))
    for cx in (66, 160):
        table(p, cx, 120, r=14)
    p.rect(156, 108, 166, 116, WHITE, OUTLINE, 1.5, 2)                       # coffee cup
    p.save('sidewalk_cafe')


def car_park():
    p = Pic(SKY)
    p.ground(70, (92, 94, 100, 255))
    for x in (20, 96, 172):
        p.line([(x, 80), (x - 10, 146)], WHITE, 3)
    car(p, 58, 104, RED)
    car(p, 134, 104, (70, 130, 210, 255))
    p.line([(208, 40), (208, 112)], OUTLINE, 4)                               # P sign
    p.rect(188, 18, 228, 58, (40, 100, 200, 255), WHITE, 3, 6)
    p.text(208, 37, 'P', 28)
    p.save('car_park')


def bakery():
    p = Pic(INDOOR)
    p.rect(8, 104, 232, 146, (196, 150, 96, 255), None, r=0)
    p.rect(22, 30, 112, 108, (190, 96, 70, 255))                             # brick oven
    p.d.pieslice((40 * K, 52 * K, 94 * K, 112 * K), 180, 360, fill=(40, 24, 18, 255), outline=OUTLINE, width=2 * K)
    p.rect(40, 81, 94, 96, (40, 24, 18, 255), None, r=0)
    p.ell(67, 82, 16, 6, (255, 150, 60, 255), None)                           # fire glow
    p.rect(124, 60, 228, 68, (150, 100, 60, 255))                             # shelf + bread
    for x in (142, 176, 210):
        p.ell(x, 52, 15, 8, (222, 160, 80, 255))
        for dx in (-6, 0, 6):
            p.line([(x + dx - 2, 47), (x + dx + 2, 56)], (170, 110, 50, 255), 1.5)
    p.rect(146, 96, 206, 116, (255, 214, 232, 255))                          # cake
    p.rect(152, 80, 200, 98, (255, 236, 244, 255))
    p.ell(176, 74, 5, 5, RED, OUTLINE, 1.5)
    p.save('bakery')


def kitchen_wing():
    p = Pic(((206, 210, 216), (236, 238, 240)))
    p.rect(8, 104, 232, 146, (180, 184, 190, 255), None, r=0)
    p.rect(16, 70, 224, 112, (196, 200, 208, 255))                            # range
    for k in range(4):
        x = 44 + k * 50
        p.ell(x, 76, 18, 5, (60, 60, 66, 255), OUTLINE, 1.5)
        p.ell(x, 76, 10, 3, (240, 90, 60, 255), None)
        if k % 2 == 0:
            p.rect(x - 15, 46, x + 15, 74, (170, 176, 186, 255))               # pot
            for dx in (-6, 2, 8):
                p.line([(x + dx, 40), (x + dx + 3, 30), (x + dx, 20)], (255, 255, 255, 200), 2)
        else:
            p.ell(x, 70, 15, 4, (60, 60, 66, 255))                            # pan
            p.line([(x + 14, 70), (x + 30, 64)], OUTLINE, 3)
    for k in range(4):
        p.ell(44 + k * 50, 96, 4, 4, (90, 90, 96, 255), None)
    p.badge(212, 28, '+4')
    p.save('kitchen_wing')


def east_wing():
    p = Pic(SKY)
    p.ground(122, (170, 170, 160, 255))
    p.rect(8, 40, 112, 124, (205, 190, 172, 255), (110, 90, 74, 255))        # what you have
    for x in (28, 56, 84):
        p.rect(x - 8, 62, x + 8, 84, (180, 200, 210, 255), (110, 90, 74, 255), 1.5)
    p.rect(112, 40, 226, 124, GOLD, GOLD_D, 2.5)                               # the annex
    p.poly([(106, 42), (169, 14), (232, 42)], (196, 80, 60, 255))
    for x in (140, 172, 204):
        table(p, x, 98, r=10)
    p.arrow(130, 218, 62)
    p.save('east_wing')


def hawker():
    p = Pic(NIGHT)
    p.ground(110, (120, 110, 100, 255))
    cols = [(220, 70, 60, 255), (70, 170, 110, 255), (240, 190, 60, 255)]
    for k in range(3):
        x0 = 12 + k * 74
        p.rect(x0 + 4, 52, x0 + 66, 110, (230, 220, 200, 255))
        p.rect(x0, 40, x0 + 70, 56, cols[k])
        p.rect(x0 + 10, 64, x0 + 60, 74, (255, 244, 210, 255), OUTLINE, 1.5, 2)
        p.ell(x0 + 22, 92, 8, 5, WHITE, OUTLINE, 1.5)                         # bowls
        p.ell(x0 + 46, 92, 8, 5, WHITE, OUTLINE, 1.5)
    bulbs(p, 6, 234, 16, 12)
    for cx in (46, 120, 194):
        p.rect(cx - 22, 124, cx + 22, 130, (200, 150, 90, 255))
        for dx in (-26, 26):
            p.ell(cx + dx, 136, 6, 3, (220, 70, 60, 255), OUTLINE, 1.5)
    p.save('hawker')


def private_rooms():
    p = Pic(((90, 30, 40), (130, 44, 56)))
    p.rect(8, 116, 232, 146, (120, 30, 40, 255), None, r=0)                  # carpet
    p.rect(80, 22, 160, 118, (110, 70, 44, 255))                              # door
    p.rect(88, 30, 152, 118, (150, 96, 60, 255))
    p.ell(144, 76, 3.5, 3.5, GOLD, OUTLINE, 1.5)
    p.rect(96, 36, 144, 52, GOLD, GOLD_D, 2)                                 # VIP plaque
    p.text(120, 44, 'VIP', 13, fill=(110, 40, 30, 255), stroke=GOLD)
    for x in (40, 200):                                                       # rope barrier posts
        p.rect(x - 5, 84, x + 5, 126, GOLD, GOLD_D, 2, 2)
        p.ell(x, 82, 7, 7, GOLD, GOLD_D, 2)
    for a, b in ((40, 80), (160, 200)):
        p.line([(a + 5, 90), ((a + b) / 2, 104), (b - 5, 90)], (200, 30, 50, 255), 5)
    p.save('private_rooms')


def basement():
    p = Pic(SKY)
    p.ground(40, GREEN)
    p.rect(-5, 50, W + 5, H + 5, (70, 50, 46, 255), None, r=0)               # underground
    p.rect(-5, 40, W + 5, 50, (110, 80, 60, 255), None, r=0)
    for k in range(6):                                                         # stairs down
        x, y = 14 + k * 16, 50 + k * 15
        p.rect(x, y, x + 34, y + 15, (196, 160, 120, 255), OUTLINE, 1.5, 1)
    # arrow down the stairs
    a, b = (40, 18), (104, 76)
    p.line([a, b], OUTLINE, 11)
    dx, dy = b[0] - a[0], b[1] - a[1]
    l = math.hypot(dx, dy)
    ux, uy = dx / l, dy / l
    tip = (b[0] + ux * 12, b[1] + uy * 12)
    p.poly([tip, (b[0] - uy * 13, b[1] + ux * 13), (b[0] + uy * 13, b[1] - ux * 13)], WHITE, OUTLINE, 2.5)
    p.line([a, b], WHITE, 6)
    for x in (156, 212):                                                       # warm lamps
        p.ell(x, 64, 6, 6, (255, 220, 130, 255), None)
    barrel(p, 152, 124, 0.9)
    barrel(p, 200, 124, 0.9)
    wine_glass(p, 176, 90, 1.1)
    p.save('basement')


def rooftop():
    p = Pic(SUNSET)
    p.ell(196, 44, 22, 22, (255, 236, 150, 255), None)                         # sun
    for x0, h in ((0, 58), (200, 70)):                                         # skyline behind
        p.rect(x0, H - h, x0 + 44, H + 5, (150, 110, 120, 255), None, r=0)
    p.rect(40, 92, 200, H + 5, (214, 196, 174, 255))                          # the building
    for x in (62, 98, 134, 170):
        for y in (108, 132):
            p.rect(x - 8, y - 7, x + 8, y + 7, (255, 220, 150, 255), OUTLINE, 1.5, 1)
    p.rect(34, 86, 206, 94, (150, 110, 80, 255))                              # roof edge
    for x in range(42, 204, 12):                                               # railing
        p.line([(x, 70), (x, 86)], OUTLINE, 1.5)
    p.line([(36, 70), (204, 70)], OUTLINE, 2)
    parasol(p, 88, 34, 86, RED)
    table(p, 88, 76, r=12)
    parasol(p, 152, 38, 86, (40, 120, 160, 255))
    table(p, 152, 76, r=12)
    p.save('rooftop')


def franchise():
    p = Pic(SKY)
    p.ground(118, (196, 196, 190, 255))
    shop(p, 12, 108, 46, 118, wall=(205, 190, 172, 255), awning=(170, 120, 110, 255), muted=True)
    shop(p, 128, 228, 30, 118, awning=RED)
    p.badge(204, 30, '2')
    p.save('franchise')


def main():
    os.makedirs(OUT, exist_ok=True)
    fns = [west_wing, grand_hall, terrace, sidewalk_cafe, car_park, bakery, kitchen_wing, east_wing,
           hawker, private_rooms, basement, rooftop, franchise]
    for f in fns:
        f()
    print('wrote %d expansion pictures' % len(fns))


if __name__ == '__main__':
    main()
