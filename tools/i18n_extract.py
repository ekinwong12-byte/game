#!/usr/bin/env python3
"""Collects every translatable string in the game and checks the translation tables.

    python3 tools/i18n_extract.py            # lists keys missing from assets/i18n/zh_CN.json
    python3 tools/i18n_extract.py --dump     # writes assets/i18n/keys.txt (all keys)

Keys are the English text. Sources: tr("...") / TranslationServer.translate("...") calls in
scripts/, plus data the UI shows (catalog, goals, hints, weather, characters).
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def unescape(s):
    return s.encode('utf-8').decode('unicode_escape').encode('latin-1').decode('utf-8')


def keys():
    out = []
    seen = set()

    def add(k):
        if k and k not in seen and re.search(r'[A-Za-z]', k):
            seen.add(k)
            out.append(k)

    for f in sorted((ROOT / 'scripts').glob('*.gd')):
        s = f.read_text(encoding='utf-8')
        for m in re.finditer(r'(?:\btr|TranslationServer\.translate)\("((?:[^"\\]|\\.)*)"\)', s):
            add(unescape(m.group(1)))
    cat = (ROOT / 'scripts/catalog.gd').read_text(encoding='utf-8')
    for field in ('name', 'desc', 'cat'):
        for m in re.finditer(r'"%s": "((?:[^"\\]|\\.)*)"' % field, cat):
            add(unescape(m.group(1)))
    for m in re.finditer(r'\["\w+", "([^"]+)"\]', cat):          # TABS labels
        add(m.group(1))
    main = (ROOT / 'scripts/main.gd').read_text(encoding='utf-8')
    for m in re.finditer(r'"name": "([^"]+)", "model"', main):    # classic dishes
        add(m.group(1))
    for m in re.finditer(r'\["([A-Z][A-Za-z ]+)", func\(\)', main):   # top-corner buttons
        add(m.group(1))
    for k in ('Food', 'Service', 'Ambience', 'Style', 'Lunch rush', 'Dinner rush'):
        add(k)
    for m in re.finditer(r'"text": "((?:[^"\\]|\\.)*)"', (ROOT / 'scripts/goals.gd').read_text(encoding='utf-8')):
        add(unescape(m.group(1)))
    ui = (ROOT / 'scripts/ui_panels.gd').read_text(encoding='utf-8')
    for m in re.finditer(r'"(?:text|touch)": (?:tr\()?"((?:[^"\\]|\\.)*)"', ui):
        add(unescape(m.group(1)))
    for m in re.finditer(r'\["\w+", "([^"]+)"\]', ui):           # guestbook tabs
        add(m.group(1))
    w = (ROOT / 'scripts/weather.gd').read_text(encoding='utf-8')
    for k in ('Spring', 'Summer', 'Autumn', 'Winter', 'Sunny', 'Cloudy', 'Rain', 'Storm', 'Fog', 'Snow'):
        add(k)
    for m in re.finditer(r'"text": "([^"]+)"', w):
        add(m.group(1))
    gp = (ROOT / 'scripts/game_panels.gd').read_text(encoding='utf-8')
    for m in re.finditer(r'"\w+": "([A-Z][^"]+)"', gp.split('STYLE_NAMES := ')[1].split('\n')[0]):
        add(m.group(1))
    pt = (ROOT / 'scripts/perf_tuner.gd').read_text(encoding='utf-8')
    for const in ('MODE_NAMES', 'TIER_NAMES'):
        line = pt.split('const %s := ' % const)[1].split('\n')[0]
        for m in re.finditer(r'"([^"]+)"', line):
            add(m.group(1))
    kt = (ROOT / 'scripts/kitchen.gd').read_text(encoding='utf-8')
    for const in ('KINDS', 'GROUPS'):
        for m in re.finditer(r'"\w+": "([A-Z][^"]+)"', kt.split('const %s := {' % const)[1].split('}')[0]):
            add(m.group(1))
    ev = (ROOT / 'scripts/events.gd').read_text(encoding='utf-8')
    for m in re.finditer(r'"([^"]+)"', ev.split('const FESTIVALS := ')[1].split('\n')[0]):
        add(m.group(1))
    st = (ROOT / 'scripts/staff.gd').read_text(encoding='utf-8')
    for const in ('SPEC_NAMES', 'PERKS'):
        for m in re.finditer(r'"\w+": "([A-Z][^"]+)"', st.split('const %s := {' % const)[1].split('}')[0]):
            add(m.group(1))
    for k in ('Critic', 'A celebrity', 'Guest', 'food'):
        add(k)
    chars = json.loads((ROOT / 'assets/characters/models_catalog.json').read_text(encoding='utf-8'))['models']
    for c in chars:
        add(c['name'])
    for c in chars:
        add(c['subcategory'].replace('_', ' ').title())
    return out


if __name__ == '__main__':
    ks = keys()
    if '--dump' in sys.argv:
        (ROOT / 'assets/i18n/keys.txt').write_text('\n'.join(k.replace('\n', '\\n') for k in ks) + '\n', encoding='utf-8')
        print('%d keys written to assets/i18n/keys.txt' % len(ks))
    tf = ROOT / 'assets/i18n/zh_CN.json'
    have = json.loads(tf.read_text(encoding='utf-8')) if tf.exists() else {}
    missing = [k for k in ks if k not in have]
    extra = [k for k in have if k not in ks]
    print('%d keys, %d translated, %d missing, %d unused' % (len(ks), len(ks) - len(missing), len(missing), len(extra)))
    for k in missing[:400]:
        print('MISSING:', json.dumps(k, ensure_ascii=False))
    sys.exit(1 if missing else 0)
