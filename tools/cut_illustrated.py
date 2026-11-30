#!/usr/bin/env python3
"""Cuts the "Bistro 3D Illustrated Assets" sheets into game art.

Usage:  python3 tools/cut_illustrated.py <unzipped asset folder>
Needs:  pip install numpy scipy opencv-python-headless pillow

Writes:
  assets/ui/umbrellas/<name>.png   guest umbrellas (international sheet: labels painted out first;
                                   Sarawak sheet: 12 more Sarawak designs)
  assets/ui/parasols/<name>.png    standing parasols for the outdoor dining tables
  assets/thumbnails/<id>.png       illustrated build-shop cards (tables, floors, shoji wall, pizza
                                   oven) that replace the rendered ones
  assets/ui/dishes/<id>.png        illustrated menu pictures for the dishes on the menu board
Green is keyed out by tools/cut_green_sheet.py; the menu food sits on the brown board, so it is
cut with a soft oval mask.
"""
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
CUT = os.path.join(ROOT, 'tools', 'cut_green_sheet.py')

INTL_UMBRELLAS = ['sarawak_iban', 'sarawak_rattan', 'sarawak_flag', 'sarawak_bidayuh', 'sarawak_hibiscus',
                  'italian', 'japanese', 'french', 'vintage', 'british', 'black', 'clear', 'rainbow', 'blue', 'cute']
SARAWAK_UMBRELLAS = ['sarawak_motif', 'sarawak_flag2', 'sarawak_rattan2', 'sarawak_attap', 'sarawak_pua',
                     'sarawak_hibiscus2', 'sarawak_hornbill', 'sarawak_lace', 'sarawak_flag3', 'sarawak_orchid',
                     'sarawak_pua_fringe', 'sarawak_gold']
# international_3D.png pieces, in cut_green_sheet reading order (- = not used)
I3D = ['-', '-', '-', 'parasol_french', 'parasol_standard', '-', 'parasol_british', 'parasol_vintage', '-', '-',
       'thumb_italian_trattoria_table', 'thumb_japanese_low_table', 'thumb_french_cafe_table', 'thumb_bistro_round_table',
       '-', 'thumb_italian_pizza_oven', '-', '-', '-', '-',
       '-', 'thumb_surface_walls_japanese', '-', '-', '-', '-', '-', '-', '-', '-',
       '-', '-', 'thumb_surface_floors_italian', 'thumb_surface_floors_bistro', 'thumb_surface_floors_french',
       'thumb_surface_floors_oldstyle']
# parasol pairs that touch on the sheet: (name, box)
PARASOL_BOXES = [('parasol_italian', (1340, 4, 1508, 172)), ('parasol_japanese', (1505, 4, 1672, 172)),
                 ('parasol_blue', (1330, 495, 1505, 660)), ('parasol_rainbow', (1500, 495, 1672, 660))]
# menu board food: (dish id, centre x, centre y) in international_3D.png
MENU_FOOD = [('pizza', 92, 698), ('pasta', 180, 698), ('ramen', 530, 698), ('sushi', 450, 698),
             ('croissant', 948, 698), ('stew', 793, 698), ('burger', 1132, 698)]


def cut(sheet, out, names, extra=()):
    with tempfile.NamedTemporaryFile('w', suffix='.txt', delete=False) as f:
        f.write('\n'.join(names) + '\n')
    subprocess.check_call([sys.executable, CUT, sheet, out, f.name] + list(extra))
    os.unlink(f.name)


def main():
    src = sys.argv[1]
    tmp = tempfile.mkdtemp()
    # umbrellas: paint the name labels green so they are not attached to the handles
    im = Image.open(os.path.join(src, 'umbrellas/international_umbrellas.png')).convert('RGB')
    d = ImageDraw.Draw(im)
    for y0, y1 in [(281, 350), (628, 700), (945, 1024)]:
        d.rectangle((0, y0, im.width, y1), fill=(0, 255, 0))
    im.save(os.path.join(tmp, 'iu.png'))
    umb = os.path.join(ROOT, 'assets/ui/umbrellas')
    cut(os.path.join(tmp, 'iu.png'), umb, INTL_UMBRELLAS, ['--size=192', '--tight'])
    cut(os.path.join(src, 'umbrellas/Sarawak_umbrellas.png'), umb, SARAWAK_UMBRELLAS, ['--size=192', '--tight'])
    # international reference sheet: parasols and build-card pictures
    pieces = os.path.join(tmp, 'i3d')
    cut(os.path.join(src, 'references/international_3D.png'), pieces, I3D, ['--size=160', '--min=1500', '--merge=4'])
    sheet = Image.open(os.path.join(src, 'references/international_3D.png')).convert('RGB')
    for name, box in PARASOL_BOXES:
        p = os.path.join(tmp, name + '_src.png')
        sheet.crop(box).save(p)
        cut(p, pieces, [name], ['--size=160', '--min=1500'])
    par = os.path.join(ROOT, 'assets/ui/parasols')
    os.makedirs(par, exist_ok=True)
    thumbs = os.path.join(ROOT, 'assets/thumbnails')
    for f in os.listdir(pieces):
        if f.startswith('parasol_'):
            shutil.copy(os.path.join(pieces, f), os.path.join(par, f[len('parasol_'):]))
        elif f.startswith('thumb_'):
            shutil.copy(os.path.join(pieces, f), os.path.join(thumbs, f[len('thumb_'):]))
    # menu food: oval soft mask on the brown board
    dishes = os.path.join(ROOT, 'assets/ui/dishes')
    os.makedirs(dishes, exist_ok=True)
    for dish, cx, cy in MENU_FOOD:
        w, h = 78, 64
        crop = sheet.crop((cx - w // 2, cy - h // 2, cx + w // 2, cy + h // 2)).convert('RGBA')
        m = Image.new('L', crop.size, 0)
        ImageDraw.Draw(m).ellipse((3, 3, w - 3, h - 3), fill=255)
        crop.putalpha(m.filter(ImageFilter.GaussianBlur(2)))
        sq = Image.new('RGBA', (w, w), (0, 0, 0, 0))
        sq.alpha_composite(crop, (0, (w - h) // 2))
        sq.resize((128, 128), Image.LANCZOS).save(os.path.join(dishes, dish + '.png'), optimize=True)
    shutil.rmtree(tmp)
    print('done')


if __name__ == '__main__':
    main()
