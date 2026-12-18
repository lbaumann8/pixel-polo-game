#!/bin/bash
# Bring a sound effect to Pixel Polo's house format and loudness (matches game/assets/audio/*.wav):
# 22050 Hz, mono, 16-bit PCM, about -14 dB RMS, peak no higher than -3 dBFS, short edge fades.
#   tools/audio_match.sh in.wav out.wav [target_rms_db]
set -euo pipefail
IN="$1"; OUT="$2"; TARGET="${3:--14}"
TMP="$(mktemp -t sfx).wav"
sox "$IN" -r 22050 -c 1 -b 16 "$TMP" fade t 0.002 0 0.02
RMS=$(sox "$TMP" -n stats 2>&1 | awk '/RMS lev dB/ {print $4}')
PK=$(sox "$TMP" -n stats 2>&1 | awk '/Pk lev dB/ {print $4}')
GAIN=$(awk -v t="$TARGET" -v r="$RMS" -v p="$PK" 'BEGIN { g = t - r; if (p + g > -3) g = -3 - p; printf "%.2f", g }')
sox "$TMP" "$OUT" gain "$GAIN"
rm -f "$TMP"
sox "$OUT" -n stats 2>&1 | awk -v f="$OUT" '/Pk lev dB/ {pk=$4} /RMS lev dB/ {rms=$4} END {printf "%s: peak %s dB, RMS %s dB\n", f, pk, rms}'
