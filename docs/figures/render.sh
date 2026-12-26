#!/usr/bin/env bash
# Render the README figures (docs/figures/figures.py) into docs/img/*.png and
# trim the empty border around each one.
# The figures of the datasheet (docs/img/ds_*.svg) come from datasheet_figures.py.
# Needs Manim Community (pip install manim), Pillow, and the Inter /
# DejaVu Sans Mono fonts.
set -euo pipefail
cd "$(dirname "$0")"
OUT=../img
MEDIA=media            # Manim's working folder (git-ignored)
mkdir -p "$OUT"
for scene in PipelineDatapath:pipeline_datapath Hazards:hazards \
             TestFlow:test_flow; do
  cls=${scene%%:*}; name=${scene##*:}
  manim -s -r 2400,1350 --media_dir "$MEDIA" --disable_caching figures.py "$cls" > /dev/null
  png=$(ls -t "$MEDIA"/images/figures/"$cls"*.png | head -1)
  python3 - "$png" "$OUT/$name.png" <<'PY'
import sys
from PIL import Image, ImageChops
im = Image.open(sys.argv[1]).convert("RGB")
bg = Image.new("RGB", im.size, im.getpixel((0, 0)))
box = ImageChops.difference(im, bg).getbbox()
pad = 40
box = (max(box[0] - pad, 0), max(box[1] - pad, 0), min(box[2] + pad, im.width), min(box[3] + pad, im.height))
im.crop(box).save(sys.argv[2], optimize=True)
PY
  echo "docs/img/$name.png"
done
