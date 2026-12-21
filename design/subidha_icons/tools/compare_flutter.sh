#!/bin/bash
# Compares the Flutter drawing of each icon with this project's own render.
#
#   tools/compare_flutter.sh ["ic_home ic_bell"] [out=preview/flutter_compare.png]
#
# First run, in mobile/:  PREVIEW=1 flutter test test/previews/line_icons_preview_test.dart
# which writes mobile/test/previews/out/icons/<icon>_{1idle,2mid,3active}.png.
# This renders the same three moments here, prints how far apart they are
# (mean difference per pixel, 0 to 255) and writes a sheet of the worst ones:
# design render, Flutter render, and the difference.
set -e
export PATH="$HOME/.rive/bin:$PATH"
SRC="$(cd "$(dirname "$0")/.." && pwd)"
FL="$SRC/../../mobile/test/previews/out/icons"
ICONS="${1:-$(grep -oE '^\| [0-9]+ \| `ic_[a-z_]+`' "$SRC/ICONS.md" | grep -oE 'ic_[a-z_]+' | tr '\n' ' ')}"
OUT="${2:-$SRC/preview/flutter_compare.png}"
CAP="$(mktemp -d)"; mkdir -p "$CAP/out"
cp -R "$SRC/data" "$SRC/icons" "$SRC/rive.yaml" "$CAP/"
for f in "$CAP"/icons/*.rml; do
  perl -0pi -e 's|(<LayoutComponentStyle name="Artboard Style" id="[0-9:]+"/>)|$1\n        <Fill name="Preview Background"><SolidColor colorValue="FFFFFFFF" name="Color"/></Fill>|' "$f"
done
{ for ic in $ICONS; do
    echo "artboard $ic"; echo "fit contain"; echo "viewport 96x96"
    echo "advance 2"; echo "screenshot $CAP/out/${ic}_1idle.png"
    echo "data hover=true"; echo "advance ${MID:-9}"; echo "screenshot $CAP/out/${ic}_2mid.png"
    echo "data hover=false"; echo "advance 60"
    echo "data active=true"; echo "advance 30"; echo "screenshot $CAP/out/${ic}_3active.png"
  done; echo quit; } | (cd "$CAP" && rive . --commands 2>"$CAP/err.log") | grep -v "^ok" || true
python3 - "$CAP/out" "$FL" "$OUT" $ICONS <<'PY'
import sys
from PIL import Image, ImageChops, ImageDraw, ImageStat
rive, flutter, out, icons = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
rows = []
for ic in icons:
    for moment in ('1idle', '2mid', '3active'):
        a = Image.open(f'{rive}/{ic}_{moment}.png').convert('RGB')
        b = Image.open(f'{flutter}/{ic}_{moment}.png').convert('RGB')
        d = ImageChops.difference(a, b)
        rows.append((sum(ImageStat.Stat(d).mean) / 3, ic, moment, a, b, d))
for moment in ('1idle', '2mid', '3active'):
    v = sorted(r[0] for r in rows if r[2] == moment)
    print(f'{moment[1:]:7} mean {sum(v)/len(v):.2f}  median {v[len(v)//2]:.2f}  worst {v[-1]:.2f}')
rows.sort(key=lambda r: -r[0])
worst = rows[:int(sys.argv[0] == '' or 12)]
for r in worst:
    print(f'  {r[0]:5.2f}  {r[1]} {r[2][1:]}')
sheet = Image.new('RGB', (150 + 3 * 104, 20 + len(worst) * 104), (255, 255, 255))
draw = ImageDraw.Draw(sheet)
for i, t in enumerate(('design', 'flutter', 'difference')):
    draw.text((150 + i * 104, 4), t, fill=(90, 94, 100))
for i, (score, ic, moment, a, b, d) in enumerate(worst):
    y = 20 + i * 104
    draw.text((6, y + 36), f'{ic}\n{moment[1:]}  {score:.2f}', fill=(22, 24, 27))
    for j, im in enumerate((a, b, d.point(lambda p: min(255, p * 3)))):
        sheet.paste(im, (150 + j * 104, y))
sheet.save(out); print('wrote', out)
PY
