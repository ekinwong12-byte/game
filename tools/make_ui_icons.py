#!/usr/bin/env python3
"""Draws the HUD's line icons (white on transparent, tinted in the game).

Usage:  python3 tools/make_ui_icons.py      (needs pillow)
Writes assets/ui/icons/<name>.png at 96 px (drawn at 4x and scaled down for smooth edges).
"""
import math
import os

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets/ui/icons')
S = 384           # drawing size
W = 26            # stroke width at drawing size
WHITE = (255, 255, 255, 255)


def canvas():
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def line(d, pts, w=W):
    d.line(pts, fill=WHITE, width=w, joint='curve')
    for p in (pts[0], pts[-1]):
        d.ellipse((p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2), fill=WHITE)


def rrect(d, box, r=30, w=W, fill=None):
    d.rounded_rectangle(box, radius=r, outline=WHITE if fill is None else None, width=w, fill=fill)


def arc(d, box, a0, a1, w=W):
    d.arc(box, a0, a1, fill=WHITE, width=w)


def icon_pause(d):
    rrect(d, (110, 80, 165, 304), 16, fill=WHITE)
    rrect(d, (219, 80, 274, 304), 16, fill=WHITE)


def icon_music(d, off=False):
    line(d, [(150, 270), (150, 90), (290, 60), (290, 240)])
    d.ellipse((80, 230, 165, 300), fill=WHITE)
    d.ellipse((220, 200, 305, 270), fill=WHITE)
    if off:
        line(d, [(70, 70), (320, 320)], 30)


def icon_book(d):
    line(d, [(192, 100), (192, 310)])
    d.polygon([(192, 100), (90, 80), (70, 90), (70, 290), (90, 285), (192, 310)], outline=WHITE, width=W)
    d.polygon([(192, 100), (294, 80), (314, 90), (314, 290), (294, 285), (192, 310)], outline=WHITE, width=W)


def icon_trophy(d):
    d.chord((105, 40, 279, 250), 0, 180, fill=WHITE)
    rrect(d, (105, 60, 279, 150), 6, fill=WHITE)
    arc(d, (55, 80, 140, 180), 90, 270)
    arc(d, (244, 80, 329, 180), 270, 90)
    rrect(d, (172, 230, 212, 290), 6, fill=WHITE)
    rrect(d, (120, 285, 264, 325), 14, fill=WHITE)


def icon_camera(d):
    rrect(d, (50, 110, 334, 310), 36)
    d.polygon([(130, 112), (155, 70), (229, 70), (254, 112)], fill=WHITE)
    d.ellipse((132, 150, 252, 270), outline=WHITE, width=W)


def icon_gear(d):
    c = S / 2
    for i in range(8):
        a = i * math.pi / 4
        x, y = c + math.cos(a) * 128, c + math.sin(a) * 128
        d.ellipse((x - 30, y - 30, x + 30, y + 30), fill=WHITE)
    d.ellipse((c - 115, c - 115, c + 115, c + 115), fill=WHITE)
    d.ellipse((c - 48, c - 48, c + 48, c + 48), fill=(0, 0, 0, 0))


def icon_hammer(d):
    line(d, [(110, 300), (235, 160)], 34)
    d.polygon([(165, 95), (250, 50), (335, 135), (290, 180), (255, 145), (215, 185), (190, 160), (215, 125)], fill=WHITE)


def icon_chef(d):
    for cx, cy, r in [(130, 150, 62), (192, 112, 72), (254, 150, 62)]:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=WHITE)
    rrect(d, (110, 170, 274, 300), 18, fill=WHITE)
    line(d, [(120, 245), (264, 245)], 16)
    d.line([(118, 245), (266, 245)], fill=(0, 0, 0, 0), width=16)


def icon_cloche(d):
    d.chord((70, 110, 314, 354), 180, 360, fill=WHITE)
    d.ellipse((172, 80, 212, 120), fill=WHITE)
    rrect(d, (45, 235, 339, 270), 16, fill=WHITE)


def icon_flame(d):
    d.polygon([(192, 40), (250, 120), (290, 190), (285, 260), (240, 320), (192, 335), (144, 320), (99, 260),
               (95, 200), (125, 150), (150, 175), (160, 110)], fill=WHITE)
    d.polygon([(192, 190), (225, 245), (220, 290), (192, 305), (164, 290), (160, 250)], fill=(0, 0, 0, 0))


def icon_crate(d):
    rrect(d, (60, 120, 324, 320), 20)
    line(d, [(60, 190), (324, 190)])
    line(d, [(140, 190), (140, 320)])
    line(d, [(244, 190), (244, 320)])
    for cx, cy in [(130, 95), (192, 80), (254, 95)]:
        d.ellipse((cx - 42, cy - 42, cx + 42, cy + 42), fill=WHITE)


def icon_menu(d):
    rrect(d, (80, 50, 304, 334), 26)
    for y in (130, 192, 254):
        line(d, [(130, y), (254, y)], 22)


def icon_upgrade(d):
    d.polygon([(192, 50), (320, 190), (240, 190), (240, 330), (144, 330), (144, 190), (64, 190)], fill=WHITE)


def icon_megaphone(d):
    d.polygon([(70, 150), (170, 150), (300, 70), (300, 314), (170, 234), (70, 234)], fill=WHITE)
    rrect(d, (110, 220, 165, 320), 14, fill=WHITE)
    arc(d, (290, 140, 360, 244), 300, 60, 20)


def icon_chevron(d, up=False):
    pts = [(100, 150), (192, 240), (284, 150)]
    if up:
        pts = [(100, 234), (192, 144), (284, 234)]
    line(d, pts, 34)


def icon_close(d):
    line(d, [(100, 100), (284, 284)], 36)
    line(d, [(284, 100), (100, 284)], 36)


def icon_sound(d):
    d.polygon([(60, 150), (130, 150), (210, 80), (210, 304), (130, 234), (60, 234)], fill=WHITE)
    arc(d, (190, 120, 300, 264), 300, 60, 24)
    arc(d, (190, 70, 350, 314), 300, 60, 24)


def icon_globe(d):
    d.ellipse((60, 60, 324, 324), outline=WHITE, width=W)
    d.ellipse((130, 60, 254, 324), outline=WHITE, width=W)
    line(d, [(70, 192), (314, 192)], W)


def icon_display(d):
    rrect(d, (50, 70, 334, 260), 26)
    line(d, [(192, 260), (192, 315)])
    line(d, [(120, 318), (264, 318)])


def icon_save(d):
    rrect(d, (70, 60, 314, 324), 30)
    rrect(d, (130, 60, 254, 140), 10, fill=WHITE)
    d.ellipse((152, 190, 232, 270), outline=WHITE, width=W)


ICONS = {
    'pause': icon_pause, 'music': icon_music, 'music_off': lambda d: icon_music(d, True),
    'guestbook': icon_book, 'achievements': icon_trophy, 'photo': icon_camera, 'settings': icon_gear,
    'build': icon_hammer, 'chef': icon_chef, 'waiter': icon_cloche, 'cook': icon_flame,
    'restock': icon_crate, 'menu': icon_menu, 'upgrades': icon_upgrade, 'ads': icon_megaphone,
    'more': icon_chevron, 'less': lambda d: icon_chevron(d, True), 'close': icon_close,
    'sound': icon_sound, 'language': icon_globe, 'display': icon_display, 'save': icon_save,
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, fn in ICONS.items():
        im, d = canvas()
        fn(d)
        im.resize((96, 96), Image.LANCZOS).save(os.path.join(OUT, name + '.png'), optimize=True)
    print('wrote %d icons' % len(ICONS))


if __name__ == '__main__':
    main()
