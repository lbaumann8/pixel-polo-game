#!/bin/bash
# Record frame-perfect footage with Godot's Movie Maker, then encode it with FFmpeg.
#   tools/record.sh [scene] [seconds] [name]      e.g. tools/record.sh res://src/main.tscn 8 title
# Scene defaults to the main scene. Writes marketing/captures/<name>.mp4 (H.264, 1440x810, 30 fps,
# nearest-neighbour upscale so pixels stay square) and <name>.gif (480x270 palette-optimised preview).
# Movie Maker runs at a fixed frame rate regardless of machine speed, so captures are smooth and repeatable.
# Extra Godot args after `--` (e.g. `-- --crt`) are passed to the game.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
SCENE="${1:-}"; SECS="${2:-6}"; NAME="${3:-capture_$(date +%Y%m%d_%H%M%S)}"
shift $(( $# < 3 ? $# : 3 )); [ "${1:-}" = "--" ] && shift
FPS=30
OUT="$ROOT/marketing/captures"; mkdir -p "$OUT"
TMP="$(mktemp -d)"
# PNG-sequence mode is lossless (the .avi mode is MJPEG and blurs pixel art); audio goes to frame.wav
"$GODOT" --path "$ROOT/game" ${SCENE:+"$SCENE"} --write-movie "$TMP/frame.png" --fixed-fps $FPS \
  --quit-after $((SECS * FPS)) --resolution 480x270 -- "$@" >/dev/null 2>&1 || true
ls "$TMP"/frame*.png >/dev/null 2>&1 || { echo "no frames recorded"; exit 1; }
IN=(-framerate $FPS -i "$TMP/frame%08d.png")
[ -s "$TMP/frame.wav" ] && IN+=(-i "$TMP/frame.wav")
ffmpeg -loglevel error -y "${IN[@]}" -vf "scale=1440:810:flags=neighbor,format=yuv420p" \
  -c:v libx264 -crf 12 -preset slow -tune animation -c:a aac -b:a 160k -shortest "$OUT/$NAME.mp4"
ffmpeg -loglevel error -y -framerate $FPS -i "$TMP/frame%08d.png" -vf "fps=15,split[a][b];[a]palettegen=max_colors=64[p];[b][p]paletteuse=dither=none" \
  "$OUT/$NAME.gif"
rm -rf "$TMP"
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate:format=duration -of compact=p=0:nk=1 "$OUT/$NAME.mp4" | tr '\n' ' '
echo; ls -la "$OUT/$NAME.mp4" "$OUT/$NAME.gif" | awk '{print $5, $9}'
