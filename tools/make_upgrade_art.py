#!/usr/bin/env python3
"""Draws the illustrated icons for the Upgrades & Expansions panel.

Usage:  python3 tools/make_upgrade_art.py [id ...]     (needs pillow)
Writes assets/ui/upgrades/<id>.png at 256 px: a rounded badge in the category's colour with a
bold cartoon picture (dark outlines, highlights, a soft shadow). Drawn at 4x on a 100-unit grid
and scaled down for smooth edges. With ids, only those icons are drawn.
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT_DIR = os.environ.get('ICON_OUT') or os.path.join(ROOT, 'assets/ui/upgrades')
S = 1024
K = S / 100.0
OUT = (52, 30, 20, 255)          # outline colour
OW = 2.3                         # outline width (units)

CATS = {   # badge colours: top, bottom
    'ext': ((126, 214, 178), (34, 128, 108)),
    'dining': ((255, 160, 150), (186, 58, 70)),
    'income': ((255, 222, 120), (214, 140, 30)),
    'kitchen': ((255, 186, 110), (210, 90, 36)),
    'staff': ((140, 196, 255), (48, 98, 186)),
    'prestige': ((206, 160, 255), (104, 56, 170)),
    'area': ((150, 220, 255), (40, 136, 196)),
    'beach': ((140, 230, 240), (30, 150, 200)),
}


def c(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def u(v):
    return v * K


class Pic:
    def __init__(self, cat):
        self.im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        self.cat = cat
        self._badge()
        self.d = ImageDraw.Draw(self.im)

    def _badge(self):
        top, bot = CATS[self.cat]
        grad = Image.new('RGBA', (S, S))
        gd = ImageDraw.Draw(grad)
        for y in range(S):
            t = y / S
            gd.line([(0, y), (S, y)], fill=tuple(int(top[i] * (1 - t) + bot[i] * t) for i in range(3)) + (255,))
        # a soft light spot behind the picture
        glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(glow).ellipse((u(14), u(8), u(86), u(80)), fill=(255, 255, 255, 90))
        glow = glow.filter(ImageFilter.GaussianBlur(u(9)))
        grad.alpha_composite(glow)
        mask = Image.new('L', (S, S), 0)
        ImageDraw.Draw(mask).rounded_rectangle((u(3), u(3), u(97), u(97)), radius=u(20), fill=255)
        self.im.paste(grad, (0, 0), mask)
        d = ImageDraw.Draw(self.im)
        d.rounded_rectangle((u(3), u(3), u(97), u(97)), radius=u(20), outline=(255, 255, 255, 120), width=int(u(1.6)))
        d.rounded_rectangle((u(1.5), u(1.5), u(98.5), u(98.5)), radius=u(21.5), outline=(40, 22, 14, 200), width=int(u(1.6)))

    # ---------------------------------------------------------------- primitives
    def shadow(self, x0, x1, y=86, h=5):
        sh = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse((u(x0), u(y - h / 2), u(x1), u(y + h / 2)), fill=(20, 10, 5, 90))
        self.im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(u(1.2))))
        self.d = ImageDraw.Draw(self.im)

    def E(self, x0, y0, x1, y1, fill, ow=OW):
        self.d.ellipse((u(x0), u(y0), u(x1), u(y1)), fill=fill, outline=OUT if ow else None, width=int(u(ow)) if ow else 0)

    def R(self, x0, y0, x1, y1, fill, r=2, ow=OW):
        self.d.rounded_rectangle((u(x0), u(y0), u(x1), u(y1)), radius=u(r), fill=fill, outline=OUT if ow else None, width=int(u(ow)) if ow else 0)

    def P(self, pts, fill, ow=OW):
        pp = [(u(x), u(y)) for x, y in pts]
        self.d.polygon(pp, fill=fill)
        if ow:
            self.d.line(pp + [pp[0]], fill=OUT, width=int(u(ow)), joint='curve')

    def L(self, pts, col=OUT, w=OW):
        pp = [(u(x), u(y)) for x, y in pts]
        self.d.line(pp, fill=col, width=int(u(w)), joint='curve')
        for p in (pp[0], pp[-1]):
            r = u(w) / 2
            self.d.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=col)

    def A(self, x0, y0, x1, y1, a0, a1, col=OUT, w=OW):
        self.d.arc((u(x0), u(y0), u(x1), u(y1)), a0, a1, fill=col, width=int(u(w)))

    def shine(self, x0, y0, x1, y1, a=150):
        self.d.ellipse((u(x0), u(y0), u(x1), u(y1)), fill=(255, 255, 255, a))

    def save(self, name):
        self.im.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT_DIR, name + '.png'))

    # ---------------------------------------------------------------- parts
    def star(self, x, y, r, fill=c('ffd23f'), ow=OW):
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            rr = r if i % 2 == 0 else r * 0.45
            pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
        self.P(pts, fill, ow)

    def coin(self, x, y, r=8, label='$'):
        self.E(x - r, y - r, x + r, y + r, c('ffcf3a'))
        self.E(x - r * 0.7, y - r * 0.7, x + r * 0.7, y + r * 0.7, c('ffdf6a'), ow=OW * 0.6)
        self.L([(x, y - r * 0.45), (x, y + r * 0.45)], c('b8860b'), r * 0.22)
        self.A(x - r * 0.35, y - r * 0.4, x + r * 0.35, y, 140, 340, c('b8860b'), r * 0.2)
        self.A(x - r * 0.35, y, x + r * 0.35, y + r * 0.4, -40, 160, c('b8860b'), r * 0.2)

    def flower(self, x, y, r, col):
        for i in range(5):
            a = i * 2 * math.pi / 5 - math.pi / 2
            px, py = x + math.cos(a) * r * 0.62, y + math.sin(a) * r * 0.62
            self.E(px - r * 0.48, py - r * 0.48, px + r * 0.48, py + r * 0.48, col, ow=OW * 0.6)
        self.E(x - r * 0.35, y - r * 0.35, x + r * 0.35, y + r * 0.35, c('ffd23f'), ow=OW * 0.6)

    def leaf(self, x, y, l, ang, col=c('4caf50')):
        a = math.radians(ang)
        tip = (x + math.cos(a) * l, y + math.sin(a) * l)
        n = (-math.sin(a) * l * 0.28, math.cos(a) * l * 0.28)
        mid = (x + math.cos(a) * l * 0.5, y + math.sin(a) * l * 0.5)
        self.P([(x, y), (mid[0] + n[0], mid[1] + n[1]), tip, (mid[0] - n[0], mid[1] - n[1])], col, ow=OW * 0.7)

    def person(self, x, y, s=1.0, shirt=c('4a90d9'), skin=c('ffd2a8'), hair=c('5a3420'), hat=None):
        # y = feet; about 40*s tall
        self.R(x - 9 * s, y - 20 * s, x + 9 * s, y, shirt, r=7 * s)
        self.E(x - 8 * s, y - 37 * s, x + 8 * s, y - 21 * s, skin)
        self.P([(x - 8 * s, y - 30 * s), (x - 7 * s, y - 36 * s), (x, y - 39 * s), (x + 7 * s, y - 36 * s), (x + 8 * s, y - 30 * s),
                (x + 5 * s, y - 34 * s), (x - 5 * s, y - 34 * s)], hair, ow=OW * 0.8)
        self.E(x - 4 * s, y - 30 * s, x - 1.6 * s, y - 27.5 * s, OUT, ow=0)
        self.E(x + 1.6 * s, y - 30 * s, x + 4 * s, y - 27.5 * s, OUT, ow=0)
        self.A(x - 3 * s, y - 28 * s, x + 3 * s, y - 24 * s, 20, 160, OUT, OW * 0.6)
        if hat == 'chef':
            self.chef_hat(x, y - 36 * s, s * 0.75)
        elif hat == 'cap':
            self.R(x - 8 * s, y - 39 * s, x + 8 * s, y - 34 * s, c('d9433a'), r=3 * s)

    def chef_hat(self, x, y, s=1.0):
        self.R(x - 9 * s, y - 6 * s, x + 9 * s, y + 2 * s, c('ffffff'), r=1.5 * s)
        for dx, dy, r in ((-7, -11, 7), (0, -15, 8), (7, -11, 7)):
            self.E(x + (dx - r) * s, y + (dy - r) * s, x + (dx + r) * s, y + (dy + r) * s, c('ffffff'))
        self.d.rectangle((u(x - 7.5 * s), u(y - 10 * s), u(x + 7.5 * s), u(y - 4.5 * s)), fill=c('ffffff'))

    def table(self, x, y, w=30, cloth=c('fff6e6')):
        self.R(x - 2, y, x + 2, y + 16, c('8a5a35'))
        self.E(x - w / 2, y - 6, x + w / 2, y + 6, cloth)
        self.shine(x - w / 3, y - 4, x, y - 1, 120)

    def plate(self, x, y, w=24):
        self.E(x - w / 2, y - w / 5, x + w / 2, y + w / 5, c('ffffff'))
        self.E(x - w / 3, y - w / 8, x + w / 3, y + w / 8, c('f0ece4'), ow=OW * 0.5)

    def bowl(self, x, y, w, soup):
        self.P([(x - w / 2, y), (x + w / 2, y), (x + w / 3, y + w / 2.6), (x - w / 3, y + w / 2.6)], c('ffffff'))
        self.E(x - w / 2, y - w / 7, x + w / 2, y + w / 7, soup)

    def flame(self, x, y, s=1.0):
        self.P([(x, y - 22 * s), (x + 9 * s, y - 8 * s), (x + 8 * s, y), (x - 8 * s, y), (x - 9 * s, y - 8 * s), (x - 3 * s, y - 14 * s)], c('ff7a1a'))
        self.P([(x, y - 12 * s), (x + 4.5 * s, y - 4 * s), (x + 3.5 * s, y), (x - 3.5 * s, y), (x - 4.5 * s, y - 4 * s)], c('ffd23f'), ow=0)

    def steam(self, x, y, n=3, h=12):
        for i in range(n):
            sx = x + (i - (n - 1) / 2) * 6
            self.L([(sx, y), (sx - 2, y - h * 0.35), (sx + 2, y - h * 0.7), (sx, y - h)], (255, 255, 255, 220), 1.8)

    def building(self, x0, y0, x1, y1, wall=c('f4e2c4'), roof=c('d9433a'), door=True, windows=2):
        self.R(x0, y0, x1, y1, wall, r=1)
        self.P([(x0 - 3, y0 + 1), ((x0 + x1) / 2, y0 - (x1 - x0) * 0.3), (x1 + 3, y0 + 1)], roof)
        if door:
            dx = (x0 + x1) / 2
            self.R(dx - 4, y1 - 12, dx + 4, y1, c('8a5a35'), r=1)
        for i in range(windows):
            wx = x0 + (x1 - x0) * (i + 0.5) / windows
            if door and abs(wx - (x0 + x1) / 2) < 6:
                continue
            self.R(wx - 4, y0 + 5, wx + 4, y0 + 12, c('9fd8ff'), r=1, ow=OW * 0.7)

    def plus(self, x, y, r=7):
        self.E(x - r, y - r, x + r, y + r, c('6fd36a'))
        self.L([(x - r * 0.5, y), (x + r * 0.5, y)], c('ffffff'), r * 0.32)
        self.L([(x, y - r * 0.5), (x, y + r * 0.5)], c('ffffff'), r * 0.32)

    def pot(self, x, y, w=30, col=c('b8bcc2')):
        self.R(x - w / 2, y - w * 0.55, x + w / 2, y, col, r=4)
        self.R(x - w / 2 - 3, y - w * 0.6, x + w / 2 + 3, y - w * 0.48, col, r=2)
        self.shine(x - w / 2 + 3, y - w * 0.45, x - w / 2 + 7, y - 4, 110)

    def clock(self, x, y, r=9):
        self.E(x - r, y - r, x + r, y + r, c('ffffff'))
        self.L([(x, y), (x, y - r * 0.6)], OUT, 1.6)
        self.L([(x, y), (x + r * 0.45, y + r * 0.2)], OUT, 1.6)

    def car(self, x, y, col=c('e8453c'), s=1.0):
        self.R(x - 18 * s, y - 10 * s, x + 18 * s, y, col, r=3 * s)
        self.P([(x - 10 * s, y - 10 * s), (x - 6 * s, y - 18 * s), (x + 8 * s, y - 18 * s), (x + 12 * s, y - 10 * s)], col)
        self.P([(x - 7.5 * s, y - 10.5 * s), (x - 4.5 * s, y - 16 * s), (x + 1 * s, y - 16 * s), (x + 1 * s, y - 10.5 * s)], c('9fd8ff'), ow=OW * 0.6)
        self.P([(x + 3 * s, y - 10.5 * s), (x + 3 * s, y - 16 * s), (x + 7.5 * s, y - 16 * s), (x + 10 * s, y - 10.5 * s)], c('9fd8ff'), ow=OW * 0.6)
        for wx in (-10, 10):
            self.E(x + (wx - 5) * s, y - 5 * s, x + (wx + 5) * s, y + 5 * s, c('2a2a2e'))
            self.E(x + (wx - 2) * s, y - 2 * s, x + (wx + 2) * s, y + 2 * s, c('c8ccd2'), ow=0)

    def grill_marks(self, x0, y0, x1, y1):
        for i in range(3):
            t = (i + 1) / 4
            self.L([(x0 + (x1 - x0) * t - 3, y1), (x0 + (x1 - x0) * t + 3, y0)], c('6a3a1a'), 1.4)


# ==================================================================== icons
ICONS = {}


def icon(name, cat):
    def wrap(fn):
        ICONS[name] = (cat, fn)
        return fn
    return wrap


# ---------------------------------------------------------- exterior & service
@icon('vases', 'ext')
def _(p):
    p.shadow(30, 70)
    for x, y, col in ((40, 36, c('ff6fa8')), (58, 32, c('ffd23f')), (50, 24, c('ff4f5a'))):
        p.L([(50, 62), (x, y)], c('3f8a3a'), 2)
        p.flower(x, y, 8, col)
    p.leaf(48, 52, 12, 200)
    p.leaf(52, 50, 12, -20)
    p.P([(38, 58), (62, 58), (58, 86), (42, 86)], c('5aa9e6'))
    p.R(36, 55, 64, 61, c('4a8cc8'), r=2)
    p.shine(41, 64, 45, 80, 120)


@icon('planters', 'ext')
def _(p):
    p.shadow(16, 84)
    for i, col in enumerate((c('ff6fa8'), c('ffd23f'), c('ff4f5a'), c('b76bff'), c('ff8a3a'))):
        x = 24 + i * 13
        p.L([(x, 62), (x, 44 - (i % 2) * 6)], c('3f8a3a'), 1.8)
        p.leaf(x, 56, 9, 210 if i % 2 else -30)
        p.flower(x, 42 - (i % 2) * 6, 7, col)
    p.R(16, 60, 84, 84, c('a0582e'), r=3)
    p.R(14, 57, 86, 64, c('7a4022'), r=2)
    for i in range(4):
        p.L([(26 + i * 16, 68), (26 + i * 16, 80)], c('7a4022'), 1.4)


@icon('awning', 'ext')
def _(p):
    p.shadow(18, 82)
    p.R(20, 40, 80, 86, c('f4e2c4'), r=1)
    p.R(26, 58, 46, 86, c('9fd8ff'), r=1)
    p.R(54, 58, 74, 86, c('8a5a35'), r=1)
    for i in range(6):
        p.P([(16 + i * 11.3, 40), (27.3 + i * 11.3, 40), (27.3 + i * 11.3, 52), (16 + i * 11.3, 52)], c('e8453c') if i % 2 == 0 else c('ffffff'), ow=OW * 0.8)
    for i in range(6):
        p.E(16 + i * 11.3, 47, 27.3 + i * 11.3, 57, c('e8453c') if i % 2 == 0 else c('ffffff'), ow=OW * 0.8)
    p.R(26, 16, 74, 34, c('2c3e66'), r=4)
    p.star(36, 25, 5)
    p.R(44, 22, 68, 24, c('ffd23f'), r=1, ow=0)
    p.R(44, 27, 62, 29, c('ffffff'), r=1, ow=0)


@icon('lounge', 'ext')
def _(p):
    p.shadow(14, 86)
    p.R(16, 38, 84, 60, c('e8a33c'), r=8)
    p.R(12, 52, 88, 74, c('f2b84a'), r=6)
    p.R(8, 48, 22, 78, c('d98c2a'), r=6)
    p.R(78, 48, 92, 78, c('d98c2a'), r=6)
    p.R(26, 44, 48, 58, c('ffd27a'), r=5)
    p.R(52, 44, 74, 58, c('ffd27a'), r=5)
    p.R(14, 74, 18, 84, c('6a4024'), r=1)
    p.R(82, 74, 86, 84, c('6a4024'), r=1)
    p.shine(20, 55, 40, 60, 110)


@icon('host', 'ext')
def _(p):
    p.shadow(20, 80)
    p.person(64, 84, 1.05, shirt=c('2c2c34'))
    p.P([(60, 63), (64, 67), (68, 63), (64, 70)], c('d9433a'), ow=OW * 0.6)  # bow tie
    p.P([(18, 52), (44, 52), (42, 84), (20, 84)], c('8a5a35'))
    p.R(16, 46, 46, 54, c('6a4024'), r=2)
    p.R(22, 30, 40, 46, c('fff6e6'), r=1)
    for i in range(3):
        p.L([(25, 34 + i * 4), (37, 34 + i * 4)], c('a08a70'), 1)


@icon('fairy_lights', 'ext')
def _(p):
    for row, y in enumerate((30, 56)):
        pts = [(10 + i * 4, y + math.sin((i / 20) * math.pi) * 14) for i in range(21)]
        p.L(pts, c('3a2a20'), 1.4)
        for i in range(2, 21, 3):
            x, yy = pts[i]
            col = (c('ffd23f'), c('ff6fa8'), c('7be0ff'), c('9dff7a'))[(i + row) % 4]
            glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
            ImageDraw.Draw(glow).ellipse((u(x - 7), u(yy - 3), u(x + 7), u(yy + 11)), fill=col[:3] + (150,))
            p.im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(u(2))))
            p.d = ImageDraw.Draw(p.im)
            p.R(x - 1.5, yy, x + 1.5, yy + 3, c('3a2a20'), r=0.5, ow=0)
            p.E(x - 3.2, yy + 2, x + 3.2, yy + 10, col, ow=OW * 0.6)
            p.shine(x - 1.8, yy + 3.5, x, yy + 6, 200)
    p.star(80, 80, 6, c('fff3b0'), ow=OW * 0.6)
    p.star(20, 82, 4, c('fff3b0'), ow=OW * 0.6)


@icon('music', 'ext')
def _(p):
    p.shadow(24, 76)
    p.R(26, 30, 74, 86, c('c8322c'), r=4)
    p.E(26, 12, 74, 50, c('d9433a'))
    p.E(32, 18, 68, 46, c('7be0ff'))
    p.E(40, 24, 60, 40, c('ffd23f'), ow=OW * 0.7)
    p.R(32, 52, 68, 70, c('3a2a20'), r=2)
    for i in range(4):
        p.L([(36 + i * 9, 55), (36 + i * 9, 67)], c('ffb040'), 1.6)
    p.R(30, 74, 70, 82, c('ffd23f'), r=2)
    p.L([(80, 30), (80, 14), (90, 12)], OUT, 1.8)
    p.E(74, 26, 81, 32, OUT, ow=0)


@icon('queue_benches', 'ext')
def _(p):
    p.shadow(10, 90)
    for bx in (10, 52):
        p.R(bx, 54, bx + 38, 60, c('a0582e'), r=1.5)
        p.R(bx, 42, bx + 38, 48, c('a0582e'), r=1.5)
        p.R(bx + 3, 60, bx + 7, 80, c('3a3a3e'), r=1)
        p.R(bx + 31, 60, bx + 35, 80, c('3a3a3e'), r=1)
        p.R(bx + 3, 46, bx + 7, 56, c('3a3a3e'), r=1, ow=OW * 0.7)
        p.R(bx + 31, 46, bx + 35, 56, c('3a3a3e'), r=1, ow=OW * 0.7)
    for i in range(5):
        x = 16 + i * 17
        p.E(x - 5, 18, x + 5, 28, c('ffd2a8'), ow=OW * 0.8)
        p.R(x - 6, 28, x + 6, 40, (c('4a90d9'), c('d9433a'), c('6fd36a'), c('ffb040'), c('b76bff'))[i], r=4, ow=OW * 0.8)


@icon('loyalty_cards', 'ext')
def _(p):
    p.shadow(16, 84)
    p.R(14, 34, 74, 74, c('ffffff'), r=5)
    p.R(26, 24, 86, 64, c('ff8fb2'), r=5)
    p.R(26, 32, 86, 38, c('d9437a'), r=0, ow=0)
    for i in range(5):
        x = 34 + i * 11
        p.E(x - 4, 44, x + 4, 52, c('ffffff'), ow=OW * 0.7)
        if i < 3:
            p.star(x, 48, 3.2, c('ffd23f'), ow=OW * 0.4)
    p.R(32, 56, 60, 59, c('ffffff'), r=1, ow=0)
    # a heart
    p.E(64, 62, 74, 72, c('ff4f5a'))
    p.E(72, 62, 82, 72, c('ff4f5a'))
    p.P([(64.5, 69), (81.5, 69), (73, 82)], c('ff4f5a'))
    p.d.rectangle((u(66), u(65), u(80), u(71)), fill=c('ff4f5a'))


@icon('valet', 'ext')
def _(p):
    p.shadow(12, 90)
    p.car(56, 80, c('2c6fd9'))
    p.person(20, 84, 0.9, shirt=c('c8322c'), hat='cap')
    p.R(24, 46, 34, 52, c('ffd23f'), r=1, ow=OW * 0.6)  # key tag
    p.E(26, 38, 33, 46, c('d0d4da'), ow=OW * 0.6)


@icon('food_truck', 'ext')
def _(p):
    p.shadow(8, 92)
    p.R(8, 50, 92, 76, c('d9433a'), r=4)
    p.R(8, 26, 74, 52, c('fff1dc'), r=6)
    p.P([(74, 52), (74, 32), (84, 34), (92, 50)], c('fff1dc'))
    p.P([(77, 49), (77, 36), (83, 37), (88, 49)], c('9fd8ff'), ow=OW * 0.6)
    p.R(16, 32, 56, 48, c('3a2a22'), r=1)
    for i in range(7):
        p.P([(14 + i * 6.3, 28), (20.3 + i * 6.3, 28), (20.3 + i * 6.3, 36), (14 + i * 6.3, 36)], c('e8453c') if i % 2 == 0 else c('ffffff'), ow=OW * 0.6)
    p.R(14, 48, 58, 52, c('8a5a35'), r=1, ow=OW * 0.7)
    p.E(24, 42, 32, 48, c('e0a040'), ow=OW * 0.6)
    p.R(40, 40, 45, 48, c('ffb020'), r=1, ow=OW * 0.6)
    for wx in (26, 74):
        p.E(wx - 8, 68, wx + 8, 84, c('2a2a2e'))
        p.E(wx - 3.5, 72.5, wx + 3.5, 79.5, c('c8ccd2'), ow=0)
    p.R(26, 12, 60, 24, c('5a2418'), r=3)
    p.R(30, 16, 56, 20, c('ffc860'), r=1, ow=0)


@icon('gift_shop', 'ext')
def _(p):
    p.shadow(18, 82)
    p.R(22, 44, 78, 84, c('5a9ee6'), r=3)
    p.R(18, 34, 82, 46, c('7ab8ff'), r=3)
    p.R(45, 34, 55, 84, c('ffd23f'), r=0, ow=OW * 0.8)
    p.E(34, 18, 52, 36, c('ffd23f'))
    p.E(48, 18, 66, 36, c('ffd23f'))
    p.E(45, 28, 55, 38, c('ffb020'))
    p.shine(26, 50, 32, 70, 100)


# --------------------------------------------------------------- dining room
@icon('restaurant_rank', 'dining')
def _(p):
    p.shadow(24, 76)
    p.R(30, 52, 70, 86, c('ffd23f'), r=4)
    p.P([(18, 22), (34, 40), (50, 16), (66, 40), (82, 22), (76, 58), (24, 58)], c('ffcf3a'))
    for x, y in ((18, 22), (50, 16), (82, 22)):
        p.E(x - 4, y - 4, x + 4, y + 4, c('ff4f5a'), ow=OW * 0.7)
    p.E(45, 42, 55, 52, c('5ad0ff'), ow=OW * 0.7)
    p.star(50, 72, 8, c('fff3b0'))
    p.shine(30, 30, 38, 48, 90)


@icon('comfy_seating', 'dining')
def _(p):
    p.shadow(18, 82)
    p.R(22, 20, 78, 62, c('c8322c'), r=10)
    for i in range(3):
        p.E(28 + i * 16, 26 + (i % 2) * 6, 34 + i * 16, 32 + (i % 2) * 6, c('a0222a'), ow=OW * 0.5)
    p.R(14, 50, 86, 76, c('d9433a'), r=8)
    p.R(10, 40, 24, 78, c('a0222a'), r=6)
    p.R(76, 40, 90, 78, c('a0222a'), r=6)
    p.R(20, 76, 26, 86, c('6a4024'), r=1)
    p.R(74, 76, 80, 86, c('6a4024'), r=1)
    p.shine(28, 54, 58, 60, 100)


@icon('climate', 'dining')
def _(p):
    p.shadow(14, 86)
    # snowflake left, sun right, split down the middle
    p.E(10, 22, 50, 62, c('bfe8ff'))
    for a in range(0, 180, 60):
        r = math.radians(a)
        p.L([(30 - math.cos(r) * 14, 42 - math.sin(r) * 14), (30 + math.cos(r) * 14, 42 + math.sin(r) * 14)], c('3a88d0'), 2.4)
    for i in range(8):
        a = math.radians(i * 45)
        p.L([(70 + math.cos(a) * 14, 42 + math.sin(a) * 14), (70 + math.cos(a) * 21, 42 + math.sin(a) * 21)], c('ff9a1a'), 2.6)
    p.E(56, 28, 84, 56, c('ffcf3a'))
    p.shine(60, 32, 68, 40, 160)
    p.R(30, 70, 70, 86, c('ffffff'), r=3)
    for i in range(4):
        p.L([(36 + i * 9, 75), (36 + i * 9, 81)], c('9aa0a6'), 1.4)


@icon('restrooms', 'dining')
def _(p):
    p.shadow(14, 86)
    p.R(14, 16, 86, 84, c('ffffff'), r=8)
    p.L([(50, 22), (50, 78)], c('c8ccd2'), 2)
    p.E(25, 22, 37, 34, c('3a88d0'), ow=0)
    p.R(23, 36, 39, 60, c('3a88d0'), r=4, ow=0)
    p.R(24, 56, 30, 76, c('3a88d0'), r=2, ow=0)
    p.R(32, 56, 38, 76, c('3a88d0'), r=2, ow=0)
    p.E(63, 22, 75, 34, c('e84a7a'), ow=0)
    p.P([(69, 35), (80, 62), (58, 62)], c('e84a7a'), ow=0)
    p.R(62, 60, 67, 76, c('e84a7a'), r=2, ow=0)
    p.R(71, 60, 76, 76, c('e84a7a'), r=2, ow=0)


@icon('kids_corner', 'dining')
def _(p):
    p.shadow(14, 86)
    for i, (col, lab) in enumerate(((c('ff5a5a'), 'A'), (c('ffd23f'), 'B'), (c('5ab0ff'), 'C'))):
        x = 16 + i * 22
        y = 60 - (i == 1) * 0
        p.R(x, y, x + 20, y + 22, col, r=3)
    p.R(27, 38, 47, 60, c('6fd36a'), r=3)
    # a ball and a teddy
    p.E(64, 56, 86, 78, c('ff8a3a'))
    p.A(64, 56, 86, 78, 250, 340, c('ffffff'), 2.4)
    p.E(58, 20, 72, 34, c('c8884a'))
    p.E(76, 20, 90, 34, c('c8884a'))
    p.E(60, 22, 88, 50, c('d99a5a'))
    p.E(68, 34, 80, 44, c('f4d2a8'), ow=OW * 0.6)
    p.E(66, 30, 70, 34, OUT, ow=0)
    p.E(78, 30, 82, 34, OUT, ow=0)


@icon('seasonal_decor', 'dining')
def _(p):
    p.shadow(18, 82)
    p.P([(50, 12), (74, 46), (62, 46), (80, 72), (20, 72), (38, 46), (26, 46)], c('2f9a4a'))
    p.R(45, 72, 55, 84, c('8a5a35'), r=1)
    p.star(50, 14, 7)
    for x, y, col in ((42, 38, c('ff4f5a')), (58, 54, c('5ab0ff')), (40, 62, c('ffd23f')), (62, 66, c('ff6fa8')), (52, 44, c('ffd23f'))):
        p.E(x - 3.5, y - 3.5, x + 3.5, y + 3.5, col, ow=OW * 0.6)
    p.leaf(14, 84, 14, -60, c('ff8a3a'))
    p.leaf(86, 84, 14, 240, c('e84a3a'))


@icon('dessert_case', 'dining')
def _(p):
    p.shadow(14, 86)
    p.R(14, 22, 86, 84, c('ffe0ec'), r=4)
    p.R(18, 26, 82, 70, c('dff6ff'), r=2, ow=OW * 0.8)
    p.L([(18, 48), (82, 48)], OUT, 1.6)
    p.R(24, 34, 42, 46, c('ff8fb2'), r=2, ow=OW * 0.7)
    p.R(24, 32, 42, 36, c('ffffff'), r=1, ow=OW * 0.5)
    p.E(32, 27, 35, 31, c('ff4f5a'), ow=0)
    for i in range(3):
        x = 52 + i * 10
        p.E(x - 4, 36, x + 4, 46, (c('a0e07a'), c('ffd23f'), c('ff8fb2'))[i], ow=OW * 0.6)
    p.P([(26, 66), (42, 66), (34, 54)], c('ffd27a'), ow=OW * 0.7)
    p.R(52, 56, 76, 66, c('8a4a2a'), r=2, ow=OW * 0.7)
    p.R(52, 55, 76, 58, c('ffffff'), r=1, ow=OW * 0.5)
    p.shine(20, 28, 26, 66, 90)


@icon('stage', 'dining')
def _(p):
    p.shadow(10, 90)
    p.R(8, 16, 20, 80, c('c8322c'), r=2)
    p.R(80, 16, 92, 80, c('c8322c'), r=2)
    p.R(8, 12, 92, 22, c('a0222a'), r=2)
    p.R(10, 70, 90, 84, c('8a5a35'), r=2)
    # grand piano
    p.P([(28, 52), (72, 52), (74, 42), (60, 34), (40, 34), (28, 44)], c('2a2a2e'))
    p.R(30, 50, 70, 56, c('ffffff'), r=1)
    for i in range(8):
        p.L([(32 + i * 5, 51), (32 + i * 5, 54)], OUT, 0.8)
    p.R(32, 56, 35, 70, c('2a2a2e'), r=1)
    p.R(66, 56, 69, 70, c('2a2a2e'), r=1)
    p.L([(60, 34), (68, 22)], OUT, 1.6)
    p.L([(46, 28), (46, 18), (52, 16)], c('ffd23f'), 1.6)
    p.E(41, 25, 47, 30, c('ffd23f'), ow=0)


# ------------------------------------------------------------------ beach (Seaside Cafe)
def _ground(p, y, col):
    """Fills the badge below y, following its rounded bottom corners."""
    p.R(3, y, 97, 97, col, r=20, ow=0)
    p.R(3, y, 97, y + 22, col, r=0, ow=0)


def _sand(p):
    _ground(p, 70, c('f1dca8'))


@icon('ice_cream_cart', 'beach')
def _(p):
    _sand(p)
    p.shadow(14, 84)
    p.L([(64, 22), (64, 52)], c('f4f4f4'), 2.0)
    p.P([(42, 26), (64, 12), (86, 26)], c('ff8ac0'))
    p.P([(53, 19), (64, 12), (64, 26), (53, 26)], c('ffffff'), ow=0)
    p.R(16, 48, 76, 74, c('ffc4d8'), r=4)
    p.R(16, 46, 76, 52, c('fbf6ea'), r=2)
    p.R(20, 60, 72, 64, c('7fd0e8'), r=1, ow=0)
    for x in (28, 64):
        p.E(x - 8, 70, x + 8, 86, c('3a3a44'))
        p.E(x - 3, 75, x + 3, 81, c('c8c8c8'), ow=0)
    for x, col in ((28, c('fff1c9')), (40, c('ff9ec0')), (52, c('8a5a35'))):
        p.P([(x - 5, 40), (x + 5, 40), (x, 52)], c('d9a25a'))
        p.E(x - 6, 30, x + 6, 42, col)


@icon('beach_bar', 'beach')
def _(p):
    _sand(p)
    p.shadow(8, 92)
    p.P([(6, 34), (50, 10), (94, 34)], c('d9b25a'))
    for x in range(12, 92, 9):
        p.L([(x, 34), (x + 2, 41)], c('c29a48'), 2.0)
    for x in (16, 84):
        p.L([(x, 34), (x, 70)], c('a8703f'), 3.0)
    p.R(12, 52, 88, 74, c('a8703f'), r=2)
    p.R(10, 48, 90, 54, c('e0bc78'), r=2)
    for x in range(18, 86, 8):
        p.L([(x, 56), (x, 72)], c('c8a060'), 1.6)
    for x, col in ((32, c('2fa07a')), (44, c('e8453c')), (56, c('ffcf3a')), (68, c('3a88d0'))):
        p.R(x - 3, 36, x + 3, 48, col, r=1, ow=OW * 0.6)
    p.P([(70, 40), (82, 40), (79, 48), (73, 48)], c('ffcf3a'), ow=OW * 0.6)
    p.L([(78, 40), (84, 30)], c('ff6a9a'), 1.4)


@icon('surf_rental', 'beach')
def _(p):
    _ground(p, 60, c('5fc4e8'))
    p.A(14, 46, 50, 74, 180, 360, c('ffffff'), 2.6)
    p.A(52, 50, 92, 78, 180, 360, c('ffffff'), 2.6)
    for i, col in enumerate((c('ffcf3a'), c('e8453c'), c('2fa07a'))):
        x = 26 + i * 22
        p.E(x - 8, 10, x + 8, 66, col)
        p.L([(x, 14), (x, 62)], c('ffffff'), 1.4)


@icon('sunset_happy_hour', 'beach')
def _(p):
    p.E(24, 22, 76, 74, c('ffb040'), ow=0)
    _ground(p, 52, c('3a88d0'))
    for y, w in ((58, 30), (66, 22), (74, 14)):
        p.L([(50 - w, y), (50 + w, y)], c('ffd27a'), 2.0)
    p.L([(3, 52), (97, 52)], OUT, 1.6)
    # a cocktail glass
    p.P([(64, 22), (88, 22), (76, 38)], c('ff8ac0'))
    p.L([(76, 38), (76, 52)], OUT, 2.0)
    p.L([(68, 52), (84, 52)], OUT, 2.0)
    p.E(83, 14, 91, 22, c('ffcf3a'), ow=OW * 0.6)


# ------------------------------------------------------------ service & income
@icon('serving_trays', 'income')
def _(p):
    p.shadow(12, 88)
    p.E(14, 58, 86, 74, c('c8a060'))
    p.E(18, 58, 82, 70, c('e0bc78'), ow=OW * 0.6)
    for x, y, food in ((34, 58, c('d9433a')), (66, 58, c('6fd36a')), (50, 46, c('ffd27a'))):
        p.plate(x, y, 26)
        p.E(x - 7, y - 6, x + 7, y + 1, food, ow=OW * 0.5)
    p.steam(50, 36, 3, 14)


@icon('serving_trolley', 'income')
def _(p):
    p.shadow(10, 90)
    # a two-shelf trolley with a push handle and wheels, loaded with plates
    p.L([(80, 30), (80, 72)], c('9aa0a6'), 2.4)
    p.L([(20, 50), (20, 72)], c('9aa0a6'), 2.4)
    p.L([(72, 30), (90, 30)], c('9aa0a6'), 3.0)
    p.R(12, 48, 84, 54, c('a8703f'), r=2)
    p.R(12, 68, 84, 73, c('a8703f'), r=2)
    for x in (22, 74):
        p.E(x - 6, 76, x + 6, 88, c('3a3a3a'), ow=OW * 0.6)
    for x, food in ((28, c('d9433a')), (48, c('6fd36a')), (68, c('ffd27a'))):
        p.plate(x, 46, 18)
        p.E(x - 5, 40, x + 5, 46, food, ow=OW * 0.5)
    p.plate(48, 66, 18)
    p.E(43, 60, 53, 66, c('e09a3a'), ow=OW * 0.5)


@icon('card_machine', 'income')
def _(p):
    p.shadow(20, 80)
    p.R(30, 22, 70, 86, c('3a3a44'), r=6)
    p.R(35, 28, 65, 44, c('8af0a0'), r=2)
    p.L([(40, 36), (46, 41), (58, 31)], c('1e7a3a'), 2.6)
    for r in range(3):
        for k in range(3):
            p.R(37 + k * 9, 50 + r * 9, 45 + k * 9, 56 + r * 9, c('d0d4da'), r=1.5, ow=OW * 0.5)
    p.R(16, 54, 50, 76, c('5a9ee6'), r=3)
    p.R(16, 59, 50, 64, c('2a2a2e'), r=0, ow=0)
    p.R(20, 67, 30, 72, c('ffd23f'), r=1, ow=OW * 0.5)


@icon('qr_menus', 'income')
def _(p):
    p.shadow(24, 76)
    p.R(28, 12, 72, 88, c('2a2a2e'), r=8)
    p.R(32, 18, 68, 80, c('ffffff'), r=2, ow=OW * 0.5)
    import random
    rnd = random.Random(4)
    for r in range(7):
        for k in range(7):
            if (r < 2 and k < 2) or (r < 2 and k > 4) or (r > 4 and k < 2):
                continue
            if rnd.random() < 0.5:
                p.d.rectangle((u(36 + k * 4), u(32 + r * 4), u(39.6 + k * 4), u(35.6 + r * 4)), fill=OUT)
    for x0, y0 in ((36, 32), (56, 32), (36, 52)):
        p.d.rectangle((u(x0), u(y0), u(x0 + 7.6), u(y0 + 7.6)), outline=OUT, width=int(u(1.4)))
        p.d.rectangle((u(x0 + 2.4), u(y0 + 2.4), u(x0 + 5.2), u(y0 + 5.2)), fill=OUT)
    p.R(40, 66, 60, 72, c('ff8a3a'), r=2, ow=OW * 0.5)


@icon('bar_counter', 'income')
def _(p):
    p.shadow(10, 90)
    p.R(10, 58, 90, 86, c('8a5a35'), r=2)
    p.R(6, 52, 94, 60, c('5a3420'), r=2)
    for i, col in enumerate((c('6fd36a'), c('c8322c'), c('ffd23f'))):
        x = 26 + i * 12
        p.R(x - 4, 26, x + 4, 52, col, r=2, ow=OW * 0.8)
        p.R(x - 1.6, 16, x + 1.6, 28, col, r=1, ow=OW * 0.8)
    # cocktail glass
    p.P([(62, 26), (86, 26), (74, 40)], c('ff8fb2'))
    p.L([(74, 40), (74, 50)], OUT, 1.6)
    p.L([(68, 51), (80, 51)], OUT, 1.6)
    p.E(80, 20, 88, 28, c('ffd23f'), ow=OW * 0.6)


@icon('takeaway', 'income')
def _(p):
    p.shadow(20, 80)
    p.P([(24, 40), (76, 40), (70, 86), (30, 86)], c('d9b48a'))
    p.A(36, 18, 64, 46, 180, 360, OUT, 3)
    p.R(30, 52, 70, 70, c('fff6e6'), r=2, ow=OW * 0.7)
    p.E(40, 54, 60, 68, c('ff8a3a'), ow=OW * 0.6)
    p.shine(28, 44, 32, 80, 90)


@icon('delivery', 'income')
def _(p):
    p.shadow(8, 92)
    p.E(10, 62, 30, 82, c('2a2a2e'))
    p.E(70, 62, 90, 82, c('2a2a2e'))
    p.E(15, 67, 25, 77, c('c8ccd2'), ow=0)
    p.E(75, 67, 85, 77, c('c8ccd2'), ow=0)
    p.P([(20, 72), (36, 56), (62, 56), (80, 72), (64, 72), (56, 64), (36, 64), (28, 72)], c('e8453c'))
    p.L([(62, 56), (68, 36), (76, 36)], OUT, 2.4)
    p.R(16, 30, 40, 52, c('ffd23f'), r=3)
    p.R(16, 36, 40, 40, c('e0a020'), r=0, ow=0)
    p.person(52, 56, 0.75, shirt=c('3a88d0'), hat='cap')
    for i in range(3):
        p.L([(4, 40 + i * 7), (12, 40 + i * 7)], (255, 255, 255, 200), 1.6)


@icon('catering', 'income')
def _(p):
    p.shadow(8, 92)
    p.R(8, 62, 92, 70, c('fff6e6'), r=2)
    p.R(12, 70, 88, 84, c('fff6e6'), r=0, ow=OW * 0.8)
    for x in (30, 70):
        p.A(x - 18, 22, x + 18, 58, 180, 360, OUT, 2.6)
        p.P([(x - 18, 40), (x + 18, 40), (x + 18, 62), (x - 18, 62)], c('d0d4da'), ow=0)
        p.E(x - 18, 22, x + 18, 58, c('d0d4da'), ow=0)
        p.d.rectangle((u(x - 18), u(40), u(x + 18), u(62)), fill=c('d0d4da'))
        p.A(x - 18, 22, x + 18, 58, 180, 360, OUT, 2.2)
        p.L([(x - 20, 62), (x + 20, 62)], OUT, 2.2)
        p.E(x - 3, 17, x + 3, 23, c('d0d4da'), ow=OW * 0.7)
        p.shine(x - 13, 30, x - 7, 40, 160)


@icon('reservations', 'income')
def _(p):
    p.shadow(16, 84)
    p.R(16, 14, 84, 86, c('c8322c'), r=4)
    p.R(22, 18, 84, 82, c('fffaf0'), r=2, ow=OW * 0.8)
    p.L([(26, 30), (40, 30)], c('c8322c'), 3)
    for i in range(4):
        p.L([(28, 42 + i * 10), (76, 42 + i * 10)], c('d0c8b8'), 1.2)
    p.L([(30, 48), (34, 52), (42, 44)], c('2f9a4a'), 2)
    p.L([(30, 58), (34, 62), (42, 54)], c('2f9a4a'), 2)
    p.clock(68, 28, 9)
    p.R(56, 64, 76, 72, c('ffd23f'), r=2, ow=OW * 0.6)


# --------------------------------------------------------------------- kitchen
@icon('dishwasher', 'kitchen')
def _(p):
    p.shadow(18, 82)
    p.R(20, 16, 80, 86, c('d0d4da'), r=4)
    p.R(20, 16, 80, 28, c('9aa0a6'), r=4)
    p.E(26, 19, 31, 24, c('6fd36a'), ow=OW * 0.5)
    p.R(40, 20, 72, 24, c('2a2a2e'), r=1, ow=0)
    p.R(26, 34, 74, 80, c('bfe8ff'), r=3)
    for i in range(4):
        p.E(30 + i * 11, 44, 40 + i * 11, 70, c('ffffff'), ow=OW * 0.7)
    for x, y, r in ((36, 40, 4), (60, 38, 3), (52, 74, 3.5), (70, 60, 2.5)):
        p.E(x - r, y - r, x + r, y + r, (255, 255, 255, 220), ow=OW * 0.4)


@icon('espresso', 'kitchen')
def _(p):
    p.shadow(14, 86)
    p.R(18, 20, 82, 40, c('c8322c'), r=4)
    p.R(22, 40, 78, 84, c('d0d4da'), r=3)
    p.R(40, 40, 60, 48, c('5a5a64'), r=1)
    p.R(44, 48, 56, 52, c('3a3a44'), r=1, ow=OW * 0.6)
    p.R(38, 62, 60, 80, c('ffffff'), r=3)
    p.A(56, 64, 68, 76, 270, 90, OUT, 2.2)
    p.E(40, 59, 58, 66, c('6a3a1a'), ow=OW * 0.7)
    p.steam(49, 56, 2, 8)
    p.E(26, 26, 32, 32, c('ffd23f'), ow=OW * 0.5)
    p.E(68, 26, 74, 32, c('6fd36a'), ow=OW * 0.5)


@icon('busser', 'kitchen')
def _(p):
    p.shadow(14, 86)
    p.person(40, 86, 1.1, shirt=c('3a88d0'))
    p.R(52, 52, 88, 58, c('c8a060'), r=1.5)
    for i in range(3):
        p.E(56 + i * 0, 44 - i * 4, 84, 52 - i * 4, c('ffffff'), ow=OW * 0.7)


@icon('busser2', 'kitchen')
def _(p):
    p.shadow(10, 90)
    p.person(30, 84, 0.9, shirt=c('3a88d0'))
    p.person(66, 84, 0.9, shirt=c('2fa07a'))
    p.R(40, 50, 58, 54, c('c8a060'), r=1, ow=OW * 0.6)
    p.E(41, 44, 57, 50, c('ffffff'), ow=OW * 0.6)
    p.plus(82, 22, 9)


@icon('wok', 'kitchen')
def _(p):
    p.shadow(14, 86)
    p.flame(50, 86, 1.0)
    p.flame(36, 86, 0.7)
    p.flame(64, 86, 0.7)
    p.P([(14, 46), (86, 46), (74, 66), (26, 66)], c('3a3a44'))
    p.E(14, 40, 86, 52, c('5a5a64'))
    for x, col in ((32, c('ffd27a')), (44, c('6fd36a')), (56, c('ff8a6a')), (66, c('ffd27a'))):
        p.E(x - 5, 40, x + 5, 47, col, ow=OW * 0.6)
    p.L([(84, 46), (96, 38)], c('8a5a35'), 3.2)
    p.steam(50, 36, 3, 14)


@icon('steamer', 'kitchen')
def _(p):
    p.shadow(14, 86)
    p.pot(32, 84, 34, c('b8bcc2'))
    p.R(56, 58, 88, 70, c('d9b070'), r=3)
    p.R(56, 46, 88, 58, c('e0bc7a'), r=3)
    p.P([(56, 46), (88, 46), (80, 36), (64, 36)], c('d9a860'))
    p.R(70, 30, 74, 36, c('8a5a35'), r=1, ow=OW * 0.6)
    p.steam(32, 52, 3, 16)
    p.steam(72, 28, 2, 10)


@icon('charcoal_grill', 'kitchen')
def _(p):
    p.shadow(14, 86)
    p.R(14, 50, 86, 70, c('2a2a2e'), r=4)
    p.R(18, 52, 82, 58, c('ff7a2a'), r=1, ow=0)
    for i in range(6):
        p.L([(18 + i * 13, 48), (18 + i * 13, 50)], OUT, 1.2)
    for x0 in (20, 52):
        p.R(x0, 36, x0 + 26, 48, c('a04a1e'), r=5)
        p.grill_marks(x0, 37, x0 + 26, 47)
    p.R(22, 70, 26, 86, c('3a3a3e'), r=1)
    p.R(74, 70, 78, 86, c('3a3a3e'), r=1)
    p.steam(50, 32, 3, 14)


@icon('cold_prep', 'kitchen')
def _(p):
    p.shadow(14, 86)
    p.R(14, 58, 86, 86, c('d0d4da'), r=3)
    p.R(14, 52, 86, 60, c('bfe8ff'), r=2)
    for i, col in enumerate((c('ff8a6a'), c('ffffff'), c('6fd36a'))):
        x = 26 + i * 24
        p.E(x - 9, 38, x + 9, 52, c('ffffff'), ow=OW * 0.8) if i != 1 else None
        if i == 0:
            p.R(x - 8, 38, x + 8, 46, c('ff8a6a'), r=3, ow=OW * 0.7)
            p.R(x - 8, 44, x + 8, 50, c('ffffff'), r=2, ow=OW * 0.7)
        elif i == 1:
            p.E(x - 9, 36, x + 9, 52, c('2a2a2e'))
            p.E(x - 6, 39, x + 6, 49, c('ffffff'), ow=OW * 0.5)
            p.E(x - 3, 42, x + 3, 46, c('ff8a6a'), ow=0)
        else:
            p.leaf(x - 6, 46, 12, -60, c('6fd36a'))
            p.leaf(x, 48, 12, -100, c('4caf50'))
            p.E(x + 2, 40, x + 8, 46, c('ff4f5a'), ow=OW * 0.5)
    for x, y in ((20, 24), (50, 18), (80, 26)):
        p.L([(x - 5, y), (x + 5, y)], c('ffffff'), 1.8)
        p.L([(x, y - 5), (x, y + 5)], c('ffffff'), 1.8)


@icon('stone_oven', 'kitchen')
def _(p):
    p.shadow(10, 90)
    p.P([(12, 86), (12, 52), (30, 26), (70, 26), (88, 52), (88, 86)], c('c89a70'))
    for y in (40, 54, 68):
        p.L([(14, y), (86, y)], c('a07a54'), 1.2)
    p.R(40, 10, 54, 28, c('a07a54'), r=1)
    p.P([(30, 86), (30, 62), (50, 48), (70, 62), (70, 86)], c('2a1a12'))
    p.E(32, 46, 68, 78, c('2a1a12'), ow=0)
    p.flame(50, 84, 0.8)
    p.E(36, 70, 64, 80, c('ffcf6a'), ow=OW * 0.6)
    p.E(42, 72, 46, 76, c('d9433a'), ow=0)
    p.E(54, 73, 58, 77, c('d9433a'), ow=0)


@icon('prep', 'kitchen')
def _(p):
    p.shadow(10, 90)
    p.R(10, 56, 90, 70, c('d9a860'), r=3)
    for i in range(3):
        p.E(18 + i * 9, 44, 28 + i * 9, 56, (c('ff8a3a'), c('ff4f5a'), c('6fd36a'))[i], ow=OW * 0.7)
    p.P([(52, 52), (84, 36), (88, 40), (58, 56)], c('d0d4da'))
    p.R(80, 28, 92, 36, c('2a2a2e'), r=2)
    p.shine(58, 48, 74, 51, 160)
    p.R(20, 70, 26, 86, c('8a5a35'), r=1)
    p.R(74, 70, 80, 86, c('8a5a35'), r=1)


@icon('generator', 'kitchen')
def _(p):
    p.shadow(12, 88)
    p.R(14, 34, 86, 82, c('ffcf3a'), r=6)
    p.R(22, 42, 60, 74, c('3a3a44'), r=3)
    for i in range(5):
        p.L([(26, 47 + i * 6), (56, 47 + i * 6)], c('6a6a74'), 1.4)
    p.P([(74, 40), (66, 58), (72, 58), (68, 74), (80, 52), (74, 52), (78, 40)], c('fff3b0'))
    p.R(20, 82, 28, 88, c('2a2a2e'), r=1)
    p.R(72, 82, 80, 88, c('2a2a2e'), r=1)
    p.R(36, 26, 64, 34, c('3a3a44'), r=2)


@icon('herb_garden', 'kitchen')
def _(p):
    p.shadow(12, 88)
    for i, (x, col) in enumerate(((28, c('4caf50')), (50, c('6fd36a')), (72, c('3f8a3a')))):
        for a in (-110, -70, -150, -30, -90):
            p.leaf(x, 60, 18 if a == -90 else 14, a, col)
    for x in (28, 50, 72):
        p.P([(x - 10, 58), (x + 10, 58), (x + 7, 84), (x - 7, 84)], c('c86a3a'))
        p.R(x - 12, 56, x + 12, 62, c('a0582e'), r=1.5)
    p.E(64, 38, 70, 44, c('ff4f5a'), ow=OW * 0.5)


@icon('pass_shelf', 'kitchen')
def _(p):
    p.shadow(10, 90)
    # the pass counter with a steel shelf above it, plates on both levels
    p.R(8, 70, 92, 80, c('b8bcc2'), r=2)
    for x in (14, 50, 86):
        p.L([(x, 40), (x, 70)], c('8a9096'), 2.0)
    p.R(8, 36, 92, 42, c('d0d4da'), r=2)
    for x, food in ((26, c('d9433a')), (50, c('6fd36a')), (74, c('ffd27a'))):
        p.plate(x, 34, 18)
        p.E(x - 5, 28, x + 5, 34, food, ow=OW * 0.5)
    for x, food in ((32, c('e09a3a')), (68, c('b0623a'))):
        p.plate(x, 68, 18)
        p.E(x - 5, 62, x + 5, 68, food, ow=OW * 0.5)
    p.plus(86, 16, 8)


@icon('heat_lamps', 'kitchen')
def _(p):
    p.shadow(10, 90)
    for x in (30, 70):
        p.L([(x, 6), (x, 22)], OUT, 1.6)
        p.P([(x - 14, 34), (x - 8, 22), (x + 8, 22), (x + 14, 34)], c('d0d4da'))
        glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(glow).polygon([(u(x - 13), u(34)), (u(x + 13), u(34)), (u(x + 20), u(64)), (u(x - 20), u(64))], fill=(255, 140, 40, 120))
        p.im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(u(2))))
        p.d = ImageDraw.Draw(p.im)
        p.R(x - 10, 33, x + 10, 37, c('ff7a2a'), r=1, ow=OW * 0.6)
    p.R(8, 74, 92, 82, c('b8bcc2'), r=2)
    for x in (24, 50, 76):
        p.plate(x, 70, 20)
        p.E(x - 5, 66, x + 5, 72, c('e09a3a'), ow=OW * 0.5)
    p.steam(50, 62, 3, 10)


@icon('sprinkler', 'kitchen')
def _(p):
    p.shadow(14, 86)
    p.R(14, 8, 86, 14, c('b8bcc2'), r=1)
    p.R(46, 14, 54, 24, c('d0d4da'), r=1)
    p.E(40, 22, 60, 32, c('ff4f5a'))
    for i in range(9):
        a = math.radians(30 + i * 15)
        x0, y0 = 50 + math.cos(a) * 12, 30 + math.sin(a) * 12
        x1, y1 = 50 + math.cos(a) * 36, 30 + math.sin(a) * 36
        p.L([(x0, y0), (x1, y1)], c('5ab0ff'), 1.6)
        p.E(x1 - 2, y1 - 1, x1 + 2, y1 + 4, c('7ac8ff'), ow=OW * 0.4)
    p.flame(50, 88, 0.7)


@icon('extractor_hood', 'kitchen')
def _(p):
    p.shadow(10, 90)
    p.R(42, 6, 58, 24, c('b8bcc2'), r=1)
    p.P([(14, 50), (30, 24), (70, 24), (86, 50)], c('d0d4da'))
    p.R(10, 48, 90, 56, c('9aa0a6'), r=2)
    for i in range(5):
        p.L([(26 + i * 12, 52), (26 + i * 12, 52)], OUT, 1)
    p.shine(32, 28, 46, 34, 140)
    for x in (32, 50, 68):
        p.A(x - 6, 60, x + 6, 72, 200, 340, (255, 255, 255, 220), 1.8)
        p.L([(x, 72), (x, 82)], (255, 255, 255, 200), 1.4)
        p.L([(x - 3, 66), (x, 60), (x + 3, 66)], (255, 255, 255, 220), 1.8)


@icon('walk_in_fridge', 'kitchen')
def _(p):
    p.shadow(14, 86)
    p.R(16, 10, 84, 88, c('e8f4ff'), r=4)
    p.L([(50, 12), (50, 86)], c('9aa0a6'), 2)
    p.R(42, 36, 46, 58, c('9aa0a6'), r=1, ow=OW * 0.6)
    p.R(54, 36, 58, 58, c('9aa0a6'), r=1, ow=OW * 0.6)
    p.R(22, 14, 46, 28, c('bfe8ff'), r=2, ow=OW * 0.6)
    for x, y in ((34, 21), (66, 21)):
        for a in (0, 60, 120):
            r = math.radians(a)
            p.L([(x - math.cos(r) * 6, y - math.sin(r) * 6), (x + math.cos(r) * 6, y + math.sin(r) * 6)], c('3a88d0'), 1.6)
    p.R(20, 64, 46, 84, c('d9a860'), r=2, ow=OW * 0.7)
    p.E(24, 58, 34, 68, c('ff4f5a'), ow=OW * 0.6)
    p.E(34, 60, 42, 68, c('6fd36a'), ow=OW * 0.6)


@icon('kitchen_ext', 'kitchen')
def _(p):
    p.shadow(10, 90)
    p.person(30, 84, 0.95, shirt=c('ffffff'), hat='chef')
    p.person(68, 84, 0.95, shirt=c('ffffff'), hat='chef')
    p.R(10, 74, 90, 84, c('b8bcc2'), r=2)
    p.plus(50, 24, 10)


# --------------------------------------------------------------- kitchen staff
@icon('kitchen_porter', 'staff')
def _(p):
    p.shadow(14, 86)
    p.person(36, 86, 1.05, shirt=c('7ac8ff'))
    p.R(56, 58, 90, 84, c('d0d4da'), r=3)
    p.R(56, 54, 90, 60, c('9aa0a6'), r=1)
    for x, y, r in ((62, 48, 4), (72, 44, 5), (82, 50, 3.5), (68, 36, 3)):
        p.E(x - r, y - r, x + r, y + r, (255, 255, 255, 230), ow=OW * 0.5)
    p.E(60, 62, 84, 76, c('ffffff'), ow=OW * 0.6)


@icon('prep_cook', 'staff')
def _(p):
    p.shadow(10, 90)
    p.person(32, 80, 1.0, shirt=c('ffffff'), hat='chef')
    p.R(48, 64, 92, 74, c('d9a860'), r=2)
    for i in range(4):
        p.E(52 + i * 9, 56, 60 + i * 9, 64, c('ff8a3a'), ow=OW * 0.6)
    p.P([(60, 52), (84, 40), (86, 44), (64, 56)], c('d0d4da'), ow=OW * 0.8)


@icon('sous_chef', 'staff')
def _(p):
    p.shadow(14, 86)
    p.person(50, 86, 1.25, shirt=c('ffffff'), hat='chef')
    for i in range(2):
        p.R(42, 64 + i * 6, 46, 67 + i * 6, c('3a3a44'), r=1, ow=0)
        p.R(54, 64 + i * 6, 58, 67 + i * 6, c('3a3a44'), r=1, ow=0)
    p.star(78, 30, 8)
    p.star(22, 36, 5)


@icon('break_room', 'staff')
def _(p):
    p.shadow(10, 90)
    p.R(10, 54, 90, 76, c('5a9ee6'), r=6)
    p.R(16, 36, 84, 58, c('4a88d0'), r=8)
    p.R(6, 50, 18, 80, c('3a78c0'), r=5)
    p.R(82, 50, 94, 80, c('3a78c0'), r=5)
    p.R(22, 44, 40, 56, c('fff6e6'), r=4, ow=OW * 0.7)
    p.R(58, 18, 76, 34, c('ffffff'), r=3)
    p.A(72, 20, 82, 30, 270, 90, OUT, 1.8)
    p.steam(67, 16, 2, 8)
    for i, (x, y) in enumerate(((30, 24), (38, 18), (46, 12))):
        p.L([(x, y), (x + 5, y), (x, y + 5), (x + 5, y + 5)], c('ffffff'), 1.4)


@icon('head_waiter', 'staff')
def _(p):
    p.shadow(14, 86)
    p.person(50, 86, 1.25, shirt=c('2a2a34'))
    p.P([(45, 61), (50, 65), (55, 61), (50, 68)], c('d9433a'), ow=OW * 0.6)
    p.R(14, 48, 32, 52, c('d0d4da'), r=1)
    p.E(13, 36, 33, 50, c('d0d4da'))
    p.shine(17, 40, 23, 45, 160)
    p.star(82, 24, 7)


@icon('food_runner', 'staff')
def _(p):
    p.shadow(12, 88)
    p.L([(10, 58), (22, 58)], c('ffffff'), 2.2)
    p.L([(6, 68), (20, 68)], c('ffffff'), 2.2)
    p.person(46, 86, 1.15, shirt=c('e07a2a'), hat='cap')
    for i, (x, y) in enumerate(((66, 52), (82, 44), (72, 36))):
        p.plate(x, y, 20)
        p.E(x - 5, y - 4, x + 5, y + 1, (c('d9433a'), c('6fd36a'), c('ffd27a'))[i], ow=OW * 0.5)


@icon('food_runner2', 'staff')
def _(p):
    p.shadow(8, 92)
    p.person(32, 84, 0.95, shirt=c('e07a2a'), hat='cap')
    p.person(66, 84, 0.95, shirt=c('d9a62a'), hat='cap')
    p.plate(48, 50, 16)
    p.plate(84, 50, 16)
    p.plus(84, 22, 9)


# ------------------------------------------------------------------- prestige
@icon('copper_cookware', 'prestige')
def _(p):
    p.shadow(10, 90)
    p.pot(34, 82, 36, c('d9844a'))
    p.R(58, 60, 88, 74, c('c8743a'), r=3)
    p.L([(88, 66), (98, 62)], c('8a5a35'), 3)
    p.shine(38, 52, 46, 56, 180)
    p.star(72, 34, 9)
    p.star(86, 46, 5)


@icon('wine_cellar', 'prestige')
def _(p):
    p.shadow(8, 92)
    p.P([(8, 86), (8, 40), (50, 14), (92, 40), (92, 86)], c('6a4024'))
    for r in range(3):
        for k in range(4):
            x, y = 20 + k * 20, 44 + r * 14
            p.E(x - 6, y - 6, x + 6, y + 6, c('3a2018'), ow=OW * 0.6)
            p.E(x - 3.5, y - 3.5, x + 3.5, y + 3.5, (c('7a1a2a'), c('c8a040'), c('2a6a3a'))[(r + k) % 3], ow=0)
    p.E(70, 6, 94, 30, c('ffffff'), ow=OW * 0.8)
    p.E(74, 14, 90, 28, c('a0222a'), ow=0)


@icon('chefs_table', 'prestige')
def _(p):
    p.shadow(10, 90)
    p.chef_hat(50, 30, 1.2)
    p.E(10, 52, 90, 70, c('fff6e6'))
    p.R(46, 64, 54, 86, c('6a4024'), r=1)
    p.plate(30, 58, 18)
    p.plate(70, 58, 18)
    p.E(26, 55, 34, 60, c('d9433a'), ow=OW * 0.4)
    p.E(66, 55, 74, 60, c('6fd36a'), ow=OW * 0.4)
    p.star(18, 22, 6)
    p.star(82, 22, 6)


@icon('golden_service', 'prestige')
def _(p):
    p.shadow(14, 86)
    p.R(16, 70, 84, 76, c('ffcf3a'), r=2)
    p.A(16, 22, 84, 100, 180, 360, OUT, 2.6)
    p.d.chord((u(16), u(22), u(84), u(118)), 180, 360, fill=c('ffcf3a'), outline=OUT, width=int(u(OW)))
    p.E(44, 14, 56, 24, c('ffcf3a'))
    p.shine(26, 38, 36, 54, 160)
    p.coin(80, 30, 8)
    p.coin(20, 30, 6)


@icon('staff_academy', 'prestige')
def _(p):
    p.shadow(14, 86)
    p.R(26, 50, 74, 76, c('3a3a44'), r=4)
    p.P([(8, 40), (50, 22), (92, 40), (50, 58)], c('2a2a34'))
    p.L([(80, 44), (82, 66)], c('ffd23f'), 1.8)
    p.E(78, 64, 86, 72, c('ffd23f'), ow=OW * 0.6)
    p.R(40, 70, 60, 86, c('ffffff'), r=2, ow=OW * 0.7)
    p.star(50, 78, 4)


@icon('michelin_challenge', 'prestige')
def _(p):
    p.shadow(14, 86)
    p.E(20, 16, 80, 76, c('d9433a'))
    p.E(28, 24, 72, 68, c('ff5a4a'), ow=OW * 0.6)
    for i, x in enumerate((36, 50, 64)):
        p.star(x, 46 - (i == 1) * 6, 8, c('ffd23f'))
    p.P([(32, 70), (40, 92), (46, 80), (50, 74)], c('d9433a'))
    p.P([(68, 70), (60, 92), (54, 80), (50, 74)], c('d9433a'))


# ------------------------------------------------------------------ expansions
def floor_plan(p, extra):
    p.shadow(8, 92, 88)
    p.P([(8, 60), (50, 40), (92, 60), (50, 80)], c('e8d2a8'))
    extra(p)


@icon('west_wing', 'area')
def _(p):
    p.shadow(8, 92)
    p.building(46, 40, 86, 84, roof=c('d9433a'))
    p.building(10, 50, 44, 84, wall=c('fff1d6'), roof=c('ff8a3a'), door=False)
    p.plus(20, 24, 9)


@icon('grand_hall', 'area')
def _(p):
    p.shadow(6, 94)
    p.R(12, 40, 88, 84, c('fff1d6'), r=1)
    p.P([(8, 42), (50, 16), (92, 42)], c('c8322c'))
    for x in (20, 34, 66, 80):
        p.R(x - 3, 44, x + 3, 84, c('ffffff'), r=1, ow=OW * 0.7)
    p.R(42, 58, 58, 84, c('8a5a35'), r=6)
    p.E(44, 26, 56, 38, c('ffd23f'), ow=OW * 0.7)
    p.plus(84, 20, 8)


@icon('terrace', 'area')
def _(p):
    p.shadow(6, 94)
    p.R(6, 72, 94, 82, c('8a5a35'), r=1)
    for x in (24, 68):
        p.L([(x, 72), (x, 32)], OUT, 1.8)
        p.P([(x - 20, 34), (x, 18), (x + 20, 34)], c('ff6a5a'))
        p.P([(x - 7, 34), (x, 18), (x + 7, 34)], c('ffffff'), ow=OW * 0.6)
        p.E(x - 12, 56, x + 12, 64, c('fff6e6'))
    for i in range(5):
        p.flower(12 + i * 19, 86, 4, (c('ff6fa8'), c('ffd23f'))[i % 2])


@icon('sidewalk_cafe', 'area')
def _(p):
    p.shadow(6, 94)
    p.R(6, 64, 94, 84, c('b07a46'), r=1)
    for i in range(6):
        p.L([(10 + i * 16, 64), (10 + i * 16, 84)], c('8a5a35'), 1)
    for x in (10, 50, 90):
        p.R(x - 2, 54, x + 2, 66, c('6a4024'), r=1, ow=OW * 0.6)
        p.R(x - 3, 50, x + 3, 55, c('ffd890'), r=1, ow=OW * 0.6)
    p.R(30, 50, 70, 74, c('ffffff'), r=2)
    for r in range(3):
        for k in range(5):
            if (r + k) % 2 == 0:
                p.d.rectangle((u(31 + k * 7.8), u(51 + r * 7.6), u(38.8 + k * 7.8), u(58.6 + r * 7.6)), fill=c('e8453c'))
    p.L([(50, 50), (50, 30)], OUT, 1.6)
    p.P([(28, 32), (50, 14), (72, 32)], c('fff1dc'))
    p.L([(36, 26), (50, 14), (64, 26)], c('e8453c'), 1.6)
    p.R(64, 36, 78, 50, c('ffffff'), r=2, ow=OW * 0.8)
    p.A(74, 38, 82, 46, 270, 90, OUT, 1.6)
    p.steam(71, 34, 2, 7)


@icon('car_park', 'area')
def _(p):
    p.shadow(6, 94)
    p.R(6, 54, 94, 86, c('5a5a64'), r=2)
    for x in (30, 70):
        p.L([(x, 56), (x, 84)], c('ffffff'), 1.4)
    p.car(50, 80, c('2c6fd9'), 0.9)
    p.R(12, 14, 34, 36, c('3a78d0'), r=4)
    p.L([(23, 36), (23, 54)], OUT, 2)
    p.L([(19, 30), (19, 20), (25, 20)], c('ffffff'), 2.4)
    p.A(19, 20, 29, 28, 270, 90, c('ffffff'), 2.4)


@icon('bakery', 'area')
def _(p):
    p.shadow(10, 90)
    p.P([(12, 66), (20, 44), (40, 34), (60, 34), (80, 44), (88, 66), (50, 76)], c('e0a050'))
    for x in (32, 50, 68):
        p.A(x - 8, 38, x + 8, 66, 220, 320, c('a0602a'), 2)
    p.shine(26, 44, 40, 50, 120)
    p.E(16, 70, 40, 86, c('ffd27a'))
    p.E(62, 70, 86, 86, c('c8884a'))
    p.A(66, 72, 82, 84, 200, 340, c('8a5a2a'), 1.4)
    p.chef_hat(76, 24, 0.7)


@icon('kitchen_wing', 'area')
def _(p):
    p.shadow(6, 94)
    p.R(8, 40, 92, 86, c('ffffff'), r=2)
    for r in range(3):
        for k in range(6):
            if (r + k) % 2:
                p.d.rectangle((u(9 + k * 13.8), u(64 + r * 7.2), u(22.8 + k * 13.8), u(71.2 + r * 7.2)), fill=c('2a2a2e'))
    for x in (24, 50, 76):
        p.R(x - 10, 46, x + 10, 64, c('b8bcc2'), r=2)
        p.E(x - 7, 46, x - 1, 50, c('ff7a2a'), ow=OW * 0.5)
        p.E(x + 1, 46, x + 7, 50, c('ff7a2a'), ow=OW * 0.5)
    p.flame(50, 40, 0.6)
    p.plus(84, 20, 9)


@icon('east_wing', 'area')
def _(p):
    p.shadow(8, 92)
    p.building(14, 40, 54, 84, roof=c('d9433a'))
    p.building(56, 50, 90, 84, wall=c('fff1d6'), roof=c('3a88d0'), door=False)
    p.plus(80, 24, 9)


@icon('hawker', 'area')
def _(p):
    p.shadow(6, 94)
    for i, (x, col) in enumerate(((22, c('d9433a')), (50, c('2f8a4a')), (78, c('e09a1c')))):
        p.P([(x - 14, 40), (x, 20), (x + 14, 40)], c('9a6a3a'))
        p.R(x - 12, 40, x + 12, 48, col, r=1, ow=OW * 0.8)
        p.R(x - 11, 56, x + 11, 82, c('8a5a35'), r=1)
        p.R(x - 10, 60, x + 10, 72, c('3a2018'), r=0, ow=OW * 0.5)
        for k in range(2):
            p.E(x - 8 + k * 9, 52, x + 0 + k * 9, 58, c('ffffff'), ow=OW * 0.5)
        p.L([(x - 11, 48), (x - 11, 56)], OUT, 1.4)
        p.L([(x + 11, 48), (x + 11, 56)], OUT, 1.4)
    p.E(45, 10, 55, 20, c('1b1716'), ow=OW * 0.6)
    p.P([(54, 14), (62, 16), (54, 18)], c('f2c12e'), ow=OW * 0.5)


@icon('private_rooms', 'area')
def _(p):
    p.shadow(8, 92)
    p.R(12, 30, 88, 84, c('8a2a3a'), r=2)
    p.R(16, 34, 84, 80, c('a83a4a'), r=1, ow=0)
    p.E(30, 54, 70, 66, c('fff6e6'))
    p.R(48, 62, 52, 78, c('6a4024'), r=1)
    p.L([(50, 6), (50, 16)], OUT, 1.4)
    p.P([(40, 22), (60, 22), (54, 16), (46, 16)], c('ffd23f'))
    for x in (40, 50, 60):
        p.E(x - 2.5, 22, x + 2.5, 28, c('fff3b0'), ow=OW * 0.5)
    p.R(64, 38, 84, 48, c('ffd23f'), r=2)
    p.L([(68, 43), (80, 43)], OUT, 1.2)


@icon('basement', 'area')
def _(p):
    p.shadow(8, 92)
    p.R(8, 50, 92, 90, c('7a5034'), r=2)
    for y in (60, 72, 84):
        p.L([(10, y), (90, y)], c('5a3420'), 1)
    p.R(26, 40, 74, 76, c('3a2018'), r=2)
    for x in (34, 50, 66):
        p.R(x - 4, 50, x + 4, 72, c('7a1a2a'), r=2, ow=OW * 0.6)
        p.R(x - 1.5, 44, x + 1.5, 52, c('7a1a2a'), r=1, ow=OW * 0.6)
    p.R(8, 40, 92, 50, c('6fbf5a'), r=1)
    p.P([(14, 34), (24, 14), (34, 34)], c('3f8a3a'))
    p.L([(70, 40), (70, 18)], OUT, 1.6)
    p.E(64, 10, 76, 22, c('ffe6a8'))


@icon('rooftop', 'area')
def _(p):
    for x, y in ((14, 28), (30, 20), (72, 30)):
        p.E(x - 10, y - 5, x + 10, y + 5, c('ffffff'), ow=OW * 0.6)
    p.R(10, 58, 30, 92, c('6a7a9a'), r=1)
    p.R(70, 50, 92, 92, c('7a8aaa'), r=1)
    for x0 in (13, 73):
        for r in range(4):
            p.R(x0 + 2, 62 + r * 7, x0 + 6, 66 + r * 7, c('ffe6a8'), r=0.5, ow=0)
            p.R(x0 + 10, 62 + r * 7, x0 + 14, 66 + r * 7, c('ffe6a8'), r=0.5, ow=0)
    p.R(26, 56, 74, 92, c('d0c8bc'), r=1)
    p.R(24, 50, 76, 58, c('ece2d2'), r=1)
    p.L([(40, 50), (40, 30)], OUT, 1.6)
    p.P([(26, 32), (40, 20), (54, 32)], c('ff6a5a'))
    p.E(28, 44, 52, 50, c('fff6e6'), ow=OW * 0.7)
    p.E(58, 8, 74, 24, c('ffcf3a'))


@icon('franchise', 'area')
def _(p):
    p.shadow(6, 94)
    p.building(8, 46, 46, 86, roof=c('d9433a'))
    p.building(54, 46, 92, 86, roof=c('3a88d0'))
    p.R(56, 20, 90, 34, c('ffd23f'), r=3)
    p.L([(64, 27), (82, 27)], OUT, 1.4)
    p.L([(40, 18), (52, 18)], c('ffffff'), 2.2)
    p.L([(48, 14), (52, 18), (48, 22)], c('ffffff'), 2.2)
    p.E(22, 12, 34, 24, c('ffd23f'), ow=OW * 0.7)


# ------------------------------------------------- the Seaside Cafe's own beach icons
def _sea(p, y):
    _ground(p, y, c('5fc4e8'))
    p.A(10, y + 4, 40, y + 18, 180, 360, c('ffffff'), 2.0)
    p.A(56, y + 6, 88, y + 20, 180, 360, c('ffffff'), 2.0)


def _umbrella(p, x, y, r, col):
    p.L([(x, y), (x, y + r * 1.9)], c('f4f4f4'), 2.0)
    for k in range(6):
        a0, a1 = 180 + k * 30, 180 + (k + 1) * 30
        p.d.pieslice((u(x - r), u(y - r * 0.6), u(x + r), u(y + r * 0.6)), a0, a1, fill=col if k % 2 == 0 else c('fbf6ea'))
    p.A(x - r, y - r * 0.6, x + r, y + r * 0.6, 180, 360, OUT, OW)
    p.L([(x - r, y), (x + r, y)], OUT, OW)


def _palm(p, x, y, h=30):
    p.L([(x, y), (x + 4, y - h)], c('8a5a35'), 3.2)
    for a in (200, 240, 290, 330, 20):
        p.leaf(x + 4, y - h, 14, a, c('3f9a3a'))


@icon('shade_umbrellas', 'beach')
def _(p):
    _sand(p)
    p.shadow(14, 86)
    _umbrella(p, 50, 34, 34, c('e8453c'))
    p.E(30, 62, 70, 70, c('fbf6ea'))
    p.L([(50, 70), (50, 84)], OUT, 2.4)
    p.L([(40, 84), (60, 84)], OUT, 2.4)


@icon('lifeguard', 'beach')
def _(p):
    _sand(p)
    p.shadow(16, 84)
    for x0, x1 in ((28, 22), (72, 78)):
        p.L([(x0, 46), (x1, 84)], c('fbf6ea'), 3.0)
    p.R(22, 26, 78, 48, c('e8453c'), r=2)
    p.R(30, 30, 70, 40, c('2a3a4a'), r=1, ow=OW * 0.7)
    p.P([(18, 28), (50, 12), (82, 28)], c('fbf6ea'))
    p.L([(80, 26), (80, 6)], c('f4f4f4'), 1.6)
    p.P([(80, 6), (94, 10), (80, 14)], c('ffcf3a'), ow=OW * 0.6)
    p.E(36, 56, 64, 84, c('ff6a3a'))
    p.E(43, 63, 57, 77, c('f1dca8'), ow=OW * 0.7)


@icon('sandcastle_contest', 'beach')
def _(p):
    _sand(p)
    p.shadow(14, 86)
    sand = c('e6c98e')
    p.R(20, 52, 80, 82, sand, r=2)
    for x in (20, 44, 68):
        p.R(x, 38, x + 12, 56, sand, r=1)
        for k in range(3):
            p.R(x + k * 4.5, 34, x + k * 4.5 + 3, 38, sand, r=0.5, ow=OW * 0.6)
    p.R(42, 62, 58, 82, c('b8955a'), r=6)
    p.L([(50, 34), (50, 16)], OUT, 1.6)
    p.P([(50, 16), (64, 20), (50, 25)], c('e8453c'), ow=OW * 0.7)
    p.star(82, 22, 9)


@icon('vip_cabanas', 'beach')
def _(p):
    _sand(p)
    p.shadow(10, 90)
    for x in (18, 82):
        p.L([(x, 34), (x, 84)], c('fbf6ea'), 3.0)
    p.P([(10, 36), (50, 12), (90, 36)], c('fbf6ea'))
    p.R(10, 34, 90, 40, c('2fa0a0'), r=1)
    p.P([(20, 40), (34, 40), (26, 82), (20, 82)], c('ffffff', 200), ow=OW * 0.6)
    p.P([(80, 40), (66, 40), (74, 82), (80, 82)], c('ffffff', 200), ow=OW * 0.6)
    p.R(30, 64, 70, 76, c('2fa0a0'), r=3)
    p.R(30, 58, 70, 66, c('fbf6ea'), r=3)
    p.star(50, 26, 7)


@icon('sea_west_wing', 'area')
def _(p):
    _sea(p, 72)
    p.shadow(10, 90, y=72)
    p.R(12, 30, 88, 72, c('f4e2c4'), r=1)
    p.R(12, 24, 88, 32, c('2fa0c8'), r=1)
    for x in (18, 46, 74):
        p.R(x, 38, x + 10, 64, c('9fd8ff'), r=1, ow=OW * 0.7)
    p.plus(80, 18, 9)


@icon('sea_grand_hall', 'area')
def _(p):
    p.E(30, 14, 70, 54, c('ffb040'), ow=0)
    _sea(p, 72)
    p.R(8, 40, 92, 72, c('f4e2c4'), r=1)
    p.P([(4, 42), (50, 24), (96, 42)], c('e8803a'))
    for x in (16, 34, 60, 78):
        p.R(x, 48, x + 8, 66, c('ffe6a8'), r=1, ow=OW * 0.7)


@icon('sea_terrace', 'area')
def _(p):
    _ground(p, 66, c('f1dca8'))
    p.E(6, 58, 44, 76, c('e6c98e'), ow=0)
    p.E(52, 60, 94, 78, c('e6c98e'), ow=0)
    p.L([(3, 66), (97, 66)], OUT, 1.2)
    _palm(p, 16, 70, 34)
    _umbrella(p, 60, 30, 24, c('3a88d0'))
    p.table(60, 76, 28)


@icon('sea_sidewalk_cafe', 'area')
def _(p):
    _ground(p, 60, c('d8c4a0'))
    for k in range(5):
        p.L([(3, 64 + k * 7), (97, 64 + k * 7)], c('b89a70'), 1.2)
    _umbrella(p, 40, 28, 26, c('e8453c'))
    p.table(40, 72, 26)
    p.E(70, 14, 88, 86, c('2fa0c8'))
    p.L([(79, 18), (79, 82)], c('ffffff'), 1.6)


@icon('sea_car_park', 'area')
def _(p):
    _ground(p, 64, c('8a8f99'))
    _palm(p, 78, 66, 40)
    p.car(40, 62, c('ffcf3a'), 1.1)
    p.E(28, 20, 50, 30, c('2fa0c8'), ow=OW * 0.7)


@icon('sea_bakery', 'area')
def _(p):
    p.shadow(34, 66)
    p.P([(36, 50), (64, 50), (50, 88)], c('d9a25a'))
    for k in range(3):
        p.L([(40 + k * 7, 52), (52 + k * 3, 80)], c('b8803a'), 1.2)
    p.E(32, 34, 68, 56, c('ff9ec0'))
    p.E(36, 18, 64, 42, c('fff1c9'))
    p.E(40, 8, 60, 26, c('8a5a35'))
    p.E(47, 4, 55, 12, c('e8453c'), ow=OW * 0.6)


@icon('sea_kitchen_wing', 'area')
def _(p):
    p.shadow(12, 88)
    p.E(10, 52, 90, 80, c('fbf6ea'))
    p.P([(22, 64), (40, 52), (66, 58), (78, 50), (78, 76), (66, 68), (40, 76)], c('7fb8d8'))
    p.E(30, 60, 36, 66, OUT, ow=0)
    for x in (48, 56, 64):
        p.A(x - 4, 56, x + 4, 72, 270, 90, c('5a8aa8'), 1.4)
    p.steam(50, 34, 3, 14)


@icon('sea_east_wing', 'area')
def _(p):
    _sea(p, 74)
    p.shadow(10, 90, y=74)
    p.building(16, 40, 76, 74, wall=c('c8a070'), roof=c('2f6a9a'), windows=2)
    for k in range(3):
        p.L([(80 + k * 4, 24), (84 + k * 4, 70)], c('8a5a35'), 2.0)
    p.E(20, 18, 38, 36, c('ff6a3a'))
    p.E(25, 23, 33, 31, c('c8e8f0'), ow=OW * 0.6)


@icon('sea_hawker', 'area')
def _(p):
    _ground(p, 70, c('c8a070'))
    for k in range(4):
        p.L([(3, 74 + k * 6), (97, 74 + k * 6)], c('a8845a'), 1.0)
    cols = (c('8a4a2a'), c('2a3a6a'), c('c8503a'), c('f06a8a'))
    for k, col in enumerate(cols):
        x = 6 + k * 22.5
        p.R(x, 40, x + 20, 70, c('f4e2c4'), r=1)
        p.P([(x - 2, 42), (x + 10, 28), (x + 22, 42)], col)
        p.R(x + 3, 54, x + 17, 62, c('9fd8ff'), r=1, ow=OW * 0.6)


@icon('sea_private_rooms', 'area')
def _(p):
    p.R(14, 14, 86, 60, c('9fd8ff'), r=2)
    _ground(p, 60, c('c8a070'))
    p.R(14, 38, 86, 60, c('3a88d0'), r=0, ow=0)
    p.A(20, 40, 44, 50, 180, 360, c('ffffff'), 1.6)
    p.E(58, 20, 74, 36, c('ffcf3a'), ow=0)
    p.L([(14, 14), (86, 14), (86, 60), (14, 60), (14, 14)], OUT, 2.4)
    p.L([(50, 14), (50, 60)], OUT, 2.0)
    p.table(50, 80, 40, cloth=c('fff6e6'))


@icon('sea_basement', 'area')
def _(p):
    p.R(3, 3, 97, 97, c('5a6a78'), r=20, ow=0)
    p.E(14, 20, 86, 110, c('1e2a34'))
    _ground(p, 78, c('2a6a8a'))
    p.R(42, 50, 50, 70, c('fbf6ea'), r=1)
    p.E(43, 42, 49, 50, c('ffcf3a'), ow=OW * 0.5)
    p.P([(58, 52), (74, 52), (66, 62)], c('ff8ac0'), ow=OW * 0.7)
    p.L([(66, 62), (66, 72)], OUT, 1.6)
    p.L([(60, 72), (72, 72)], OUT, 1.6)


@icon('sea_rooftop', 'area')
def _(p):
    p.E(48, 22, 92, 66, c('ffb040'), ow=0)
    _sea(p, 66)
    p.R(6, 52, 70, 92, c('f4e2c4'), r=1)
    p.R(4, 46, 72, 54, c('2fa0a0'), r=1)
    _palm(p, 22, 46, 26)
    p.table(48, 44, 22)


@icon('pier', 'area')
def _(p):
    _sea(p, 50)
    p.shadow(8, 92, y=76)
    p.P([(34, 92), (44, 58), (56, 58), (66, 92)], c('c8a070'))
    p.R(12, 44, 88, 60, c('c8a070'), r=1)
    for x in (16, 30, 70, 84):
        p.L([(x, 60), (x, 70)], c('6b4428'), 2.4)
    p.R(70, 14, 82, 44, c('fbf6ea'), r=1)
    p.R(70, 22, 82, 28, c('e8453c'), r=0, ow=OW * 0.6)
    p.R(70, 34, 82, 40, c('e8453c'), r=0, ow=OW * 0.6)
    p.P([(68, 14), (76, 6), (84, 14)], c('e8453c'))
    p.table(36, 44, 22)


def main():
    want = sys.argv[1:]
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, (cat, fn) in ICONS.items():
        if want and name not in want:
            continue
        p = Pic(cat)
        fn(p)
        p.save(name)
    print('drew', len(ICONS) if not want else len(want), 'icons')


if __name__ == '__main__':
    main()
