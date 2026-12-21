#!/bin/bash
# Drives icons with real pointer events and reports, for each one:
#   - how many frames the motion lasts after the pointer enters
#   - the smallest distance (in icon px) the drawing keeps from each edge of
#     the 24 px box during the motion; 0.0 means something touched or left it
#   - whether it settles back to idle, returns to idle after the pointer
#     leaves, and moves again on pointer down
#
#   tools/pointer_test.sh "ic_home ic_jobs"
set -e
export PATH="$HOME/.rive/bin:$PATH"
SRC="$(cd "$(dirname "$0")/.." && pwd)"
ICONS="$1"
[ -n "$ICONS" ] || { echo "usage: $0 \"ic_a ic_b\"" >&2; exit 2; }
CAP="$(mktemp -d)"; F="$CAP/frames"; mkdir -p "$F"
cp -R "$SRC/data" "$SRC/icons" "$SRC/rive.yaml" "$CAP/"
for f in "$CAP"/icons/*.rml; do
  perl -0pi -e 's|(<LayoutComponentStyle name="Artboard Style" id="[0-9:]+"/>)|$1\n        <Fill name="Preview Background"><SolidColor colorValue="FFFFFFFF" name="Color"/></Fill>|' "$f"
done
{ for ic in $ICONS; do
    echo "artboard $ic"; echo "fit contain"; echo "viewport 240x240"; echo "advance 2"
    echo "screenshot $F/${ic}_idle.png"; echo "pointer move@12,12"
    for n in $(seq -w 0 30); do echo "advance 1"; echo "screenshot $F/${ic}_$n.png"; done
    echo "pointer exit@30,30"; echo "advance 20"; echo "screenshot $F/${ic}_exit.png"
    echo "pointer down@12,12"; echo "advance 8"; echo "screenshot $F/${ic}_tap.png"
  done; echo quit; } | (cd "$CAP" && rive . --commands 2>"$CAP/err.log") | grep -v "^ok" || true
python3 - "$F" $ICONS <<'PY'
import glob, sys
from PIL import Image, ImageChops
cap, icons = sys.argv[1] + '/', sys.argv[2:]
# Captures of the same pose can differ by one colour level, so allow that.
def same(a, b):
    return max(max(px) for px in ImageChops.difference(a, b).getdata()) <= 2
white = Image.new('RGB', (240, 240), (255, 255, 255))
bad = 0
for ic in icons:
    idle = Image.open(cap + ic + '_idle.png').convert('RGB')
    mins, moving = [240] * 4, 0
    files = sorted(glob.glob(cap + ic + '_[0-9]*.png'))
    for f in files:
        im = Image.open(f).convert('RGB')
        l, t, r, b = ImageChops.difference(im, white).getbbox()
        mins = [min(a, c) for a, c in zip(mins, [l, t, 240 - r, 240 - b])]
        moving += not same(im, idle)
    last = Image.open(files[-1]).convert('RGB')
    ex = Image.open(cap + ic + '_exit.png').convert('RGB')
    tap = Image.open(cap + ic + '_tap.png').convert('RGB')
    ok = same(last, idle) and same(ex, idle) and not same(tap, idle) and min(mins) > 0 and 15 <= moving <= 28
    bad += not ok
    print(f"{'ok  ' if ok else 'FAIL'} {ic:22s} motion {moving:2d} frames | margin L{mins[0]/10:.1f} T{mins[1]/10:.1f} R{mins[2]/10:.1f} B{mins[3]/10:.1f} | "
          f"settles:{same(last, idle)} exit:{same(ex, idle)} tap:{not same(tap, idle)}")
sys.exit(1 if bad else 0)
PY
