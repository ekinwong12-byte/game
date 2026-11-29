#!/bin/sh
# Rebuilds the Chinese fallback fonts with exactly the characters the translations use.
# Needs: pip install fonttools; and the full Noto Sans SC/TC Regular OTFs, e.g. from
#   https://cdn.jsdelivr.net/gh/notofonts/noto-cjk@main/Sans/SubsetOTF/SC/NotoSansSC-Regular.otf
#   https://cdn.jsdelivr.net/gh/notofonts/noto-cjk@main/Sans/SubsetOTF/TC/NotoSansTC-Regular.otf
# Usage: sh tools/make_cjk_fonts.sh <dir with the two OTFs>
# Fonts: Noto Sans CJK, SIL Open Font License 1.1.
set -e
cd "$(dirname "$0")/.."
SRC="$1"
python3 - <<'PY'
import json
chars = set()
for f in ('zh_CN', 'zh_TW'):
    for v in json.load(open('assets/i18n/%s.json' % f, encoding='utf-8')).values():
        chars.update(v)
chars.update('，。！？：；、（）「」『』《》“”‘’…—·～％＋－＝０１２３４５６７８９★☆')
open('/tmp/cjk_chars.txt', 'w', encoding='utf-8').write(''.join(sorted(c for c in chars if ord(c) > 127)))
PY
for r in SC TC; do
	pyftsubset "$SRC/NotoSans$r-Regular.otf" --text-file=/tmp/cjk_chars.txt --unicodes="U+0020-007E" \
		--layout-features='*' --output-file="assets/fonts/NotoSans$r-subset.otf"
done
ls -la assets/fonts
