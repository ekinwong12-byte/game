"""Draws the Seaside Cafe dish pictures (assets/seaside/food/*.png, 160 px, transparent).

Run with Pillow:  python tools/make_seaside_food.py
Drawn at 4x on a 100-unit grid, then scaled down for smooth edges. Each picture shows its own
plate, bowl or glass, like the Sarawak dish pictures.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'seaside', 'food')
S = 640
K = S / 100.0
OL = (60, 40, 30, 255)


def c(h, a=255):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


def u(v):
    return v * K


class Pic:
    def __init__(self):
        self.im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def E(self, x0, y0, x1, y1, fill, ow=1.2):
        self.d.ellipse((u(x0), u(y0), u(x1), u(y1)), fill=fill, outline=OL if ow else None, width=int(u(ow)) if ow else 0)

    def R(self, x0, y0, x1, y1, fill, r=2, ow=1.2):
        self.d.rounded_rectangle((u(x0), u(y0), u(x1), u(y1)), radius=u(r), fill=fill, outline=OL if ow else None, width=int(u(ow)) if ow else 0)

    def P(self, pts, fill, ow=1.2):
        pp = [(u(x), u(y)) for x, y in pts]
        self.d.polygon(pp, fill=fill)
        if ow:
            self.d.line(pp + [pp[0]], fill=OL, width=int(u(ow)), joint='curve')

    def L(self, pts, col=OL, w=1.2):
        self.d.line([(u(x), u(y)) for x, y in pts], fill=col, width=int(u(w)), joint='curve')

    def shine(self, x0, y0, x1, y1, a=140):
        self.d.ellipse((u(x0), u(y0), u(x1), u(y1)), fill=(255, 255, 255, a))

    def shadow(self, cx, cy, w, h):
        sh = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse((u(cx - w / 2), u(cy - h / 2), u(cx + w / 2), u(cy + h / 2)), fill=(0, 0, 0, 70))
        self.im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(u(1.6))))

    def plate(self, cx=50, cy=66, w=84, h=34, rim=c('ffffff'), well=c('eef3f6'), band=c('3a88d0')):
        self.shadow(cx, cy + 4, w, h)
        self.E(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2, rim)
        self.d.ellipse((u(cx - w / 2 + 2.5), u(cy - h / 2 + 1.5), u(cx + w / 2 - 2.5), u(cy + h / 2 - 1.5)), outline=band, width=int(u(1.2)))
        self.E(cx - w / 3, cy - h / 3.2, cx + w / 3, cy + h / 3.2, well, ow=0.6)

    def bowl(self, cx=50, top=52, w=74, depth=30, body=c('ffffff'), soup=c('f1e4c4')):
        self.shadow(cx, top + depth + 1, w * 0.8, 9)
        self.P([(cx - w / 2, top), (cx + w / 2, top), (cx + w / 2.6, top + depth * 0.7), (cx + w / 4, top + depth),
                (cx - w / 4, top + depth), (cx - w / 2.6, top + depth * 0.7)], body)
        self.L([(cx - w / 2.4, top + depth * 0.45), (cx + w / 2.4, top + depth * 0.45)], c('3a88d0'), 1.4)
        self.E(cx - w / 2, top - w / 7, cx + w / 2, top + w / 7, body)
        self.E(cx - w / 2 + 3, top - w / 7 + 2, cx + w / 2 - 3, top + w / 7 - 2, soup, ow=0.6)

    def lemon(self, x, y, r=6):
        self.E(x - r, y - r * 0.7, x + r, y + r * 0.7, c('ffe14a'))
        self.E(x - r * 0.7, y - r * 0.45, x + r * 0.7, y + r * 0.45, c('fff3a0'), ow=0)
        for a in range(0, 180, 45):
            ra = math.radians(a)
            self.L([(x, y), (x + math.cos(ra) * r * 0.65, y + math.sin(ra) * r * 0.4)], c('f0d040'), 0.6)

    def parsley(self, x, y, n=5, s=1.0):
        for i in range(n):
            a = i * 2.4
            self.E(x + math.cos(a) * 2.5 * s - 2 * s, y + math.sin(a) * 1.5 * s - 1.6 * s, x + math.cos(a) * 2.5 * s + 2 * s,
                   y + math.sin(a) * 1.5 * s + 1.6 * s, c('4caf50'), ow=0.5)

    def save(self, name):
        im = self.im.resize((160, 160), Image.LANCZOS)
        im.save(os.path.join(OUT, name + '.png'))


DISHES = {}


def dish(name):
    def wrap(fn):
        DISHES[name] = fn
        return fn
    return wrap


@dish('fish_chips')
def _(p):
    p.plate(band=c('d9433a'))
    # paper cone liner
    p.P([(22, 60), (60, 44), (80, 70), (40, 80)], c('f7f2e4'), 0.8)
    for i in range(4):
        p.L([(30 + i * 10, 74 - i * 3), (44 + i * 9, 48 + i * 4)], c('d9d0bc'), 0.5)
    # chips
    random.seed(3)
    for i in range(13):
        x = 52 + random.uniform(-6, 22)
        y = 62 + random.uniform(-10, 8)
        a = random.uniform(-0.9, 0.9)
        dx, dy = math.cos(a) * 9, math.sin(a) * 9
        p.P([(x - dx - 1.6, y - dy), (x + dx - 1.6, y + dy), (x + dx + 1.6, y + dy), (x - dx + 1.6, y - dy)], c('f6c24a'), 0.7)
    # battered fish
    p.P([(18, 60), (26, 50), (44, 46), (58, 52), (62, 58), (70, 52), (70, 66), (60, 62), (46, 70), (28, 70)], c('d9922e'))
    for x, y in ((28, 56), (36, 60), (44, 54), (50, 62), (34, 66)):
        p.E(x - 2.5, y - 1.6, x + 2.5, y + 1.6, c('eab04a'), ow=0)
    p.shine(28, 51, 40, 55, 120)
    p.lemon(76, 72, 6)
    # tartare dip
    p.E(14, 66, 28, 76, c('ffffff'), 0.8)
    p.E(16, 67.5, 26, 74, c('f3efd8'), 0)


@dish('prawn_skewers')
def _(p):
    p.plate(band=c('2fa07a'))
    for k, y in enumerate((56, 70)):
        p.L([(12, y + 6), (88, y - 6)], c('c8a060'), 1.6)
        for i in range(4):
            x = 24 + i * 15
            yy = y + 6 - (x - 12) * 12 / 76
            p.d.pieslice((u(x - 7), u(yy - 7), u(x + 7), u(yy + 7)), 200, 520, fill=c('ff7a4a'), outline=OL, width=int(u(1.0)))
            p.E(x - 3.5, yy - 3.5, x + 3.5, yy + 3.5, c('ffd0b0'), 0.5)
            for j in range(3):
                p.L([(x - 5 + j * 3, yy - 6.4 + j * 0.5), (x - 4 + j * 3, yy - 2)], c('d9533a'), 0.5)
            p.P([(x + 5, yy - 4), (x + 9, yy - 8), (x + 8, yy - 2)], c('ff9a6a'), 0.6)
    for x in (30, 52, 70):
        p.L([(x, 64), (x + 3, 60)], c('d9433a'), 0.6)
    p.parsley(18, 72, 4, 0.9)
    p.lemon(82, 70, 5)


@dish('clam_chowder')
def _(p):
    p.bowl(soup=c('f4ead2'))
    random.seed(5)
    for i in range(7):
        x, y = 50 + random.uniform(-22, 22), 52 + random.uniform(-5, 5)
        p.E(x - 3, y - 1.6, x + 3, y + 1.6, c('f0c890'), 0.5)
    for i in range(6):
        x, y = 50 + random.uniform(-24, 24), 52 + random.uniform(-5, 5)
        p.R(x - 1.5, y - 1.5, x + 1.5, y + 1.5, c('ff9a4a'), 0.4, 0.4)
    p.parsley(50, 50, 6, 0.9)
    # a clam shell on the rim and a cracker
    p.d.pieslice((u(70), u(36), u(86), u(52)), 180, 360, fill=c('e8dcc8'), outline=OL, width=int(u(1)))
    for i in range(4):
        p.L([(78, 44), (71 + i * 4.5, 38)], c('b8a890'), 0.5)
    p.R(14, 38, 28, 48, c('f0d090'), 2, 1)
    for x, y in ((18, 42), (23, 44)):
        p.E(x - 0.8, y - 0.8, x + 0.8, y + 0.8, c('c89a50'), 0)


@dish('lobster_roll')
def _(p):
    p.plate(band=c('3a88d0'))
    # bun
    p.R(20, 54, 80, 78, c('e8a85a'), 9)
    p.R(22, 50, 78, 62, c('f6d08a'), 6, 0.8)
    # lobster meat
    random.seed(7)
    for i in range(9):
        x = 26 + i * 6 + random.uniform(-1, 1)
        y = 50 + random.uniform(-3, 2)
        p.E(x - 5, y - 4, x + 5, y + 4, c('ff7a5a') if i % 2 else c('ffb08a'), 0.8)
        p.L([(x - 3, y - 1), (x + 3, y - 2)], c('ffffff', 160), 0.6)
    p.L([(24, 54), (32, 50), (40, 55), (48, 50), (56, 55), (64, 50), (72, 55), (76, 52)], c('7bc96f'), 1.4)
    p.shine(28, 66, 46, 70, 90)
    p.lemon(84, 70, 5)
    for x in (34, 50, 66):
        p.L([(x, 46), (x + 1, 44)], c('2fa04a'), 0.8)


@dish('grilled_squid')
def _(p):
    p.plate(band=c('2a2a34'), well=c('f4f0ea'))
    for k, (cx, cy, rot) in enumerate(((40, 60, -0.3), (62, 64, 0.25))):
        ca, sa = math.cos(rot), math.sin(rot)

        def T(x, y):
            return (cx + x * ca - y * sa, cy + x * sa + y * ca)
        body = [T(-16, -6), T(6, -7), T(12, -3), T(12, 3), T(6, 7), T(-16, 6), T(-19, 0)]
        p.P(body, c('f4d0b0'))
        for i in range(4):
            a, b = T(-12 + i * 6, -6), T(-15 + i * 6, 6)
            p.L([a, b], c('8a4a2a'), 1.2)
        for j in range(5):
            x0, y0 = T(12, -3 + j * 1.5)
            x1, y1 = T(22 + (j % 2) * 3, -5 + j * 2.5)
            p.L([(x0, y0), ((x0 + x1) / 2, (y0 + y1) / 2 + 1.5), (x1, y1)], c('e8b090'), 1.4)
    p.d.ellipse((u(74), u(48), u(88), u(56)), fill=c('d9433a', 220))
    p.parsley(26, 74, 4, 0.9)
    p.lemon(80, 72, 5)


@dish('coconut_smoothie')
def _(p):
    p.shadow(50, 88, 46, 8)
    # coconut shell cup
    p.E(26, 40, 74, 90, c('8a5a35'))
    for i in range(8):
        p.L([(32 + i * 5, 50), (30 + i * 5.5, 84)], c('6a4225'), 0.5)
    p.E(26, 36, 74, 50, c('fdfaf0'))
    p.E(30, 38, 70, 48, c('fff6e0'), 0.6)
    p.shine(34, 58, 42, 72, 60)
    # straw, umbrella, hibiscus
    p.L([(56, 42), (68, 10)], c('ff5a8a'), 2.2)
    p.L([(56, 42), (68, 10)], c('ffffff'), 0.6)
    p.d.pieslice((u(20), u(10), u(52), u(36)), 180, 360, fill=c('3ac0d0'), outline=OL, width=int(u(1)))
    for a in (210, 250, 290, 330):
        ra = math.radians(a)
        p.L([(36, 23), (36 + math.cos(ra) * 16, 23 + math.sin(ra) * 13)], c('ffffff'), 0.6)
    p.L([(36, 23), (44, 42)], c('c8a060'), 0.9)
    for i in range(5):
        a = math.radians(i * 72)
        p.E(70 + math.cos(a) * 4 - 3.5, 40 + math.sin(a) * 4 - 3.5, 70 + math.cos(a) * 4 + 3.5, 40 + math.sin(a) * 4 + 3.5, c('ff4a5a'), 0.6)
    p.E(68.5, 38.5, 71.5, 41.5, c('ffd23f'), 0)


@dish('mango_sorbet')
def _(p):
    p.shadow(50, 90, 40, 7)
    # glass coupe
    p.P([(40, 90), (60, 90), (54, 86), (52, 66), (48, 66), (46, 86)], c('d8eef6', 230), 0.9)
    p.P([(22, 52), (78, 52), (66, 68), (34, 68)], c('d8eef6', 230), 1)
    p.E(22, 48, 78, 56, c('e8f6fa', 240), 1)
    # scoops
    for x, y, col in ((38, 44, c('ffb52e')), (60, 44, c('ffc94a')), (49, 32, c('ff9e2a'))):
        p.E(x - 12, y - 11, x + 12, y + 11, col)
        p.L([(x - 10, y + 6), (x - 5, y + 9), (x, y + 6), (x + 5, y + 9), (x + 10, y + 6)], c('e88a1a'), 0.7)
        p.shine(x - 7, y - 7, x - 1, y - 3, 150)
    # mint and mango cubes
    p.P([(52, 22), (60, 14), (62, 22)], c('4caf50'), 0.8)
    p.P([(52, 22), (46, 14), (44, 22)], c('5cc060'), 0.8)
    for x, y in ((26, 60), (72, 60)):
        p.R(x - 3, y - 3, x + 3, y + 3, c('ffb52e'), 0.8, 0.6)


@dish('seafood_platter')
def _(p):
    p.shadow(50, 74, 92, 30)
    # ice tray
    p.E(4, 50, 96, 90, c('c8ccd2'))
    p.E(8, 52, 92, 86, c('eaf6fb'), 0.6)
    random.seed(11)
    for i in range(30):
        x, y = random.uniform(14, 86), random.uniform(56, 82)
        p.d.rectangle((u(x), u(y), u(x + 2), u(y + 2)), fill=(255, 255, 255, 200))
    # crab
    p.E(36, 52, 64, 70, c('e8452e'))
    p.shine(42, 54, 52, 58, 110)
    for s in (-1, 1):
        p.L([(50 + s * 12, 64), (50 + s * 20, 70), (50 + s * 22, 76)], c('d9332a'), 1.6)
        p.E(50 + s * 15 - 5, 46, 50 + s * 15 + 5, 54, c('e8452e'), 0.9)
    p.E(45, 54, 48, 57, c('2a2a34'), 0)
    p.E(52, 54, 55, 57, c('2a2a34'), 0)
    # oysters
    for x, y in ((18, 70), (30, 80), (72, 78), (84, 68)):
        p.E(x - 8, y - 5, x + 8, y + 5, c('b8b0a0'), 0.9)
        p.E(x - 5, y - 3, x + 5, y + 3, c('e8e0d0'), 0.5)
        p.E(x - 2, y - 1.5, x + 2, y + 1.5, c('d8c8b0'), 0)
    # prawns
    for x, y in ((50, 80), (62, 72)):
        p.d.pieslice((u(x - 6), u(y - 6), u(x + 6), u(y + 6)), 200, 520, fill=c('ff7a4a'), outline=OL, width=int(u(0.9)))
    p.lemon(22, 58, 5)
    p.lemon(80, 58, 5)
    p.parsley(40, 82, 4, 0.8)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, fn in DISHES.items():
        p = Pic()
        fn(p)
        p.save(name)
    print('drew', len(DISHES), 'dishes')


if __name__ == '__main__':
    main()
