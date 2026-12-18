#!/bin/bash
# Before/after comparison for screenshots and sprites (ImageMagick 7).
#   tools/visual/compare.sh before.png after.png [out_prefix]
# Writes <out>_side_by_side.png (before | after | changed pixels in red) and prints the share of
# pixels that changed. Pixel art is compared exactly (fuzz 0); scale is never smoothed (-filter point).
set -euo pipefail
A="$1"; B="$2"; OUT="${3:-${B%.*}_vs}"
read -r W H < <(magick identify -format "%w %h\n" "$B")
magick "$A" -filter point -resize "${W}x${H}!" /tmp/_cmp_a_$$.png
# exact count of pixels where any channel differs (IM 7.1.2's AE metric averages channels: don't use it)
DIFF=$(magick /tmp/_cmp_a_$$.png "$B" -compose difference -composite -separate -evaluate-sequence max \
  -threshold 0 -format "%[fx:round(mean*w*h)]" info:)
magick compare -fuzz 0 /tmp/_cmp_a_$$.png "$B" -highlight-color "#ff3030" -lowlight-color "#00000000" /tmp/_cmp_d_$$.png 2>/dev/null || true
magick /tmp/_cmp_a_$$.png "$B" \( "$B" -fill white -colorize 60% /tmp/_cmp_d_$$.png -composite \) +append "${OUT}_side_by_side.png"
rm -f /tmp/_cmp_a_$$.png /tmp/_cmp_d_$$.png
TOTAL=$((W * H))
awk -v d="$DIFF" -v t="$TOTAL" -v o="${OUT}_side_by_side.png" 'BEGIN { printf "changed: %d of %d px (%.2f%%)  ->  %s\n", d, t, 100 * d / t, o }'
