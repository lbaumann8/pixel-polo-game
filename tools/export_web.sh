#!/bin/bash
# Pixel Polo: the browser build, as GitHub Pages serves it (also used by .github/workflows/deploy-pages.yml).
#   tools/export_web.sh [out-dir]          (default: build/web)
#   GODOT=/path/to/godot tools/export_web.sh
#
# 1. Godot imports the project (a fresh clone has no .godot/ cache) and exports the "Web" preset
#    (single-threaded, so it needs no cross-origin-isolation headers: GitHub Pages can't send them).
# 2. The viewport meta gets viewport-fit=cover at parse time (iOS home-screen launches read it then;
#    the preset's head_include script also rewrites it at runtime).
# 3. The web app manifest and its icons from web/ are copied in (the page links manifest.webmanifest).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
OUT="${1:-$ROOT/build/web}"

rm -rf "$OUT"
mkdir -p "$OUT"
"$GODOT" --headless --path "$ROOT/game" --import
"$GODOT" --headless --path "$ROOT/game" --export-release "Web" "$OUT/index.html"
test -s "$OUT/index.wasm" && test -s "$OUT/index.pck"

# (sed -i differs between macOS and Linux: write to a temp file instead)
sed 's|<meta name="viewport" content="[^"]*">|<meta name="viewport" content="width=device-width, initial-scale=1, minimum-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover">|' \
	"$OUT/index.html" > "$OUT/index.html.tmp"
mv "$OUT/index.html.tmp" "$OUT/index.html"
grep -q 'viewport-fit=cover' "$OUT/index.html"

cp "$ROOT/web/manifest.webmanifest" "$ROOT/web/icon-192.png" "$ROOT/web/icon-512.png" "$OUT/"
touch "$OUT/.nojekyll"
echo "Web build: $OUT"
