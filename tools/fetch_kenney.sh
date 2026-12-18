#!/bin/bash
# Download Kenney (CC0) packs into art/third_party/kenney/<slug>/ through kenney.nl's own free
# "continue without donating" link (the page asks /download-link/<hex id> for a signed zip URL).
# Packs are git-ignored and re-fetchable; art/third_party/kenney/MANIFEST.md lists what we use.
#   tools/fetch_kenney.sh pixel-ui-pack particle-pack ...
# Consider donating at https://kenney.nl/donate if these end up in the shipped game.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/art/third_party/kenney"
UA="Mozilla/5.0 (asset-fetch script)"
for slug in "$@"; do
  out="$DEST/$slug"
  if [ -d "$out" ] && [ -n "$(ls -A "$out")" ]; then echo "$slug: already present"; continue; fi
  jar="$(mktemp)"
  page="$(curl -fsSL -A "$UA" -c "$jar" "https://kenney.nl/assets/$slug")"
  grep -q "CC0" <<<"$page" || { echo "$slug: page does not say CC0, skipped"; rm -f "$jar"; continue; }
  id="$(printf 'assets/%s' "$slug" | xxd -p | tr -d '\n')"
  url="$(curl -fsSL -A "$UA" -b "$jar" -H "Referer: https://kenney.nl/assets/$slug" "https://kenney.nl/download-link/$id" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("url",""))')"
  [ -n "$url" ] || { echo "$slug: no download link"; rm -f "$jar"; continue; }
  tmpzip="$(mktemp).zip"
  curl -fsSL -A "$UA" -b "$jar" -o "$tmpzip" "$url"
  mkdir -p "$out"
  unzip -q -o "$tmpzip" -d "$out"
  rm -f "$tmpzip" "$jar"
  echo "$slug: $(find "$out" -type f | wc -l | tr -d ' ') files, $(du -sh "$out" | cut -f1)"
done
