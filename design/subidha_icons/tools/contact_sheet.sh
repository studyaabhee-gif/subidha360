#!/bin/bash
# Renders icons in idle, mid-motion and active, on white and on #0F1011, into
# one contact sheet.
#
#   tools/contact_sheet.sh "ic_home ic_jobs" [size=96] [mid_frame=9] [out=preview/contact_sheet.png]
#
# The CLI's captures have no transparent background, so this works on
# throwaway copies of the project that add a background fill to each artboard.
# The project's own files are never changed.
set -e
export PATH="$HOME/.rive/bin:$PATH"
SRC="$(cd "$(dirname "$0")/.." && pwd)"
ICONS="$1"; SIZE="${2:-96}"; MID="${3:-9}"; OUT="${4:-$SRC/preview/contact_sheet.png}"
[ -n "$ICONS" ] || { echo "usage: $0 \"ic_a ic_b\" [size] [mid_frame] [out.png]" >&2; exit 2; }
CAP="$(mktemp -d)"
for bg in light dark; do
  mkdir -p "$CAP/$bg/out"
  cp -R "$SRC/data" "$SRC/icons" "$SRC/rive.yaml" "$CAP/$bg/"
  if [ $bg = light ]; then hex=FFFFFFFF; else hex=FF0F1011; fi
  for f in "$CAP/$bg"/icons/*.rml; do
    perl -0pi -e "s|(<LayoutComponentStyle name=\"Artboard Style\" id=\"[0-9:]+\"/>)|\$1\n        <Fill name=\"Preview Background\"><SolidColor colorValue=\"$hex\" name=\"Color\"/></Fill>|" "$f"
  done
  { for ic in $ICONS; do
      echo "artboard $ic"; echo "fit contain"; echo "viewport ${SIZE}x${SIZE}"
      if [ $bg = dark ]; then echo "data color=FFECEDEE"; echo "data accent=FF5CC4BC"; fi
      echo "advance 2"; echo "screenshot $CAP/$bg/out/${ic}_1idle.png"
      echo "data hover=true"; echo "advance $MID"; echo "screenshot $CAP/$bg/out/${ic}_2mid.png"
      echo "data hover=false"; echo "advance 60"
      echo "data active=true"; echo "advance 30"; echo "screenshot $CAP/$bg/out/${ic}_3active.png"
    done; echo quit; } | (cd "$CAP/$bg" && rive . --commands 2>"$CAP/$bg/err.log") | grep -v "^ok" || true
done
mkdir -p "$(dirname "$OUT")"
python3 - "$CAP" "$SIZE" "$OUT" $ICONS <<'PY'
import sys
from PIL import Image, ImageDraw
cap, size, out, icons = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4:]
pad, label, names = 16, 18, 130
cols = ['1idle', '2mid', '3active']
cellw = size + pad
half = pad + names + len(cols) * cellw
W = half + pad // 2 + len(cols) * cellw + pad
H = pad + label + len(icons) * (size + pad)
sheet = Image.new('RGB', (W, H), (255, 255, 255))
d = ImageDraw.Draw(sheet)
d.rectangle([half, 0, W, H], fill=(15, 16, 17))
for bi, bg in enumerate(['light', 'dark']):
    x0 = pad + names if bi == 0 else half + pad // 2
    for ci, c in enumerate(cols):
        d.text((x0 + ci * cellw, 4), c[1:], fill=(90, 94, 100) if bi == 0 else (164, 168, 174))
    for ri, ic in enumerate(icons):
        y = pad + label + ri * (size + pad)
        if bi == 0:
            d.text((pad, y + size // 2 - 6), ic, fill=(22, 24, 27))
        for ci, c in enumerate(cols):
            sheet.paste(Image.open(f'{cap}/{bg}/out/{ic}_{c}.png').convert('RGB'), (x0 + ci * cellw, y))
sheet.save(out)
print('wrote', out, sheet.size)
PY
