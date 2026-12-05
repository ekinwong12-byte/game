#!/usr/bin/env python3
"""Cuts the Seaside Cafe's (Restaurant 2's) UI icons out of the icon concept sheet.

Usage:  python3 tools/cut_r2_icons.py SHEET.png        (needs pillow, numpy, scipy)
Writes assets/ui/icons_r2/<name>.png: each icon on a transparent background, trimmed, centred
on a 128 px square with the same margin, so they all line up. The cream background of the
sheet is flood-filled away from the edges of each box (so white parts inside an icon stay),
loose specks are dropped and the edge is softened.

The names are the HUD's icon names (main.gd ui_icon()), plus a few spares for later use.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui", "icons_r2")
SIZE = 128
PAD = 8

# name -> box on the 1448x1086 sheet (x0, y0, x1, y1)
BOXES = {
    # currency & rewards
    "coins": (238, 152, 398, 280), "cash": (440, 160, 604, 268), "gem": (652, 165, 795, 272),
    "ads": (828, 160, 1032, 272), "heart": (1058, 165, 1192, 275), "energy": (1258, 152, 1372, 282),
    # staff & characters
    "chef": (222, 298, 380, 440), "waiter": (395, 292, 530, 445), "guest": (543, 292, 708, 445),
    "vip": (708, 292, 888, 445), "critic": (893, 292, 1032, 445), "photo": (1068, 312, 1218, 432),
    "guestbook": (1232, 300, 1415, 440),
    # events & activities
    "achievements": (222, 462, 395, 600), "sunny": (405, 462, 548, 600), "rain": (563, 465, 702, 590),
    "order": (726, 462, 868, 600), "serve": (882, 462, 1050, 590), "plates": (1062, 470, 1212, 585),
    "trolley": (1232, 462, 1408, 600),
    # cooking & menu
    "cook": (222, 612, 402, 762), "grill": (395, 618, 560, 762), "restock": (563, 618, 728, 762),
    "cake": (733, 625, 910, 762), "drink": (932, 612, 1068, 762), "menu": (1078, 618, 1228, 762),
    "upgrades": (1248, 618, 1400, 762),
    # management & operations
    "build": (232, 778, 392, 912), "box": (412, 778, 565, 912), "clean": (572, 772, 730, 912),
    "clock": (752, 778, 884, 912), "settings": (912, 782, 1012, 905), "sound": (1082, 788, 1220, 900),
    "music": (1252, 782, 1370, 900),
    # game controls
    "pause": (238, 935, 372, 1068), "play": (405, 935, 545, 1068), "check": (575, 935, 712, 1068),
    "warning": (740, 930, 880, 1068),
}
BG = np.array([253, 245, 236], dtype=float)
TOL = 26.0


def cut(sheet: Image.Image, box) -> Image.Image:
    crop = np.asarray(sheet.crop(box).convert("RGB"), dtype=float)
    h, w, _ = crop.shape
    dist = np.sqrt(((crop - BG) ** 2).sum(axis=2))
    near_bg = dist < TOL
    # background = the near-cream pixels connected to the box's edges
    lab, _ = ndimage.label(near_bg)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(edge))
    fg = ~bg
    # cut strips touching the edge rows that are only a few pixels thick (divider lines)
    fg = ndimage.binary_opening(fg, np.ones((5, 5))) | (fg & ndimage.binary_dilation(ndimage.binary_opening(fg, np.ones((5, 5))), iterations=3))
    # drop specks: keep components at least 1.5% of the biggest one
    flab, n = ndimage.label(fg)
    if n > 1:
        sizes = ndimage.sum(fg, flab, range(1, n + 1))
        objs = ndimage.find_objects(flab)
        keep = []
        for i, s in enumerate(sizes):
            sl = objs[i]
            hh, ww = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
            # the sheet's thin divider lines are long strips a few pixels tall
            if s >= sizes.max() * 0.015 and min(hh, ww) > 5 and s / (hh * ww) > 0.12:
                keep.append(i + 1)
        fg = np.isin(flab, keep)
    fg = ndimage.binary_fill_holes(fg) | (fg & ~near_bg)
    alpha = Image.fromarray((fg * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    rgba = Image.fromarray(crop.astype(np.uint8)).convert("RGBA")
    rgba.putalpha(alpha)
    bb = rgba.getbbox()
    rgba = rgba.crop(bb)
    side = max(rgba.size)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.paste(rgba, ((side - rgba.size[0]) // 2, (side - rgba.size[1]) // 2))
    inner = SIZE - PAD * 2
    sq = sq.resize((inner, inner), Image.LANCZOS)
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    out.paste(sq, (PAD, PAD))
    return out


def music_off(music: Image.Image) -> Image.Image:
    """The music note faded, with a red slash across it."""
    from PIL import ImageDraw
    im = music.copy()
    a = im.getchannel("A").point(lambda v: int(v * 0.55))
    im = Image.merge("RGBA", (*im.convert("RGB").convert("L").convert("RGB").split(), a))
    d = ImageDraw.Draw(im)
    d.line([(22, 22), (SIZE - 22, SIZE - 22)], fill=(60, 20, 20, 255), width=16)
    d.line([(22, 22), (SIZE - 22, SIZE - 22)], fill=(230, 60, 60, 255), width=10)
    return im


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    sheet = Image.open(sys.argv[1])
    os.makedirs(OUT, exist_ok=True)
    made = {}
    for name, box in BOXES.items():
        made[name] = cut(sheet, box)
        made[name].save(os.path.join(OUT, name + ".png"), optimize=True)
    music_off(made["music"]).save(os.path.join(OUT, "music_off.png"), optimize=True)
    print("wrote", len(made) + 1, "icons to", OUT)


if __name__ == "__main__":
    main()
