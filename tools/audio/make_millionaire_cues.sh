#!/usr/bin/env bash
# The two Millionaire cues that are meant to be synthetic: a phone ringing and
# the sting under a wrong answer. The other two - the room erupting and the room
# breathing - are real CC0 recordings and are not made here; see the LICENCE
# files beside them.
#
#   ./tools/audio/make_millionaire_cues.sh
#
# Writes into assets/audio/. Mono, 24 kHz, 16-bit PCM, peaks inside the band the
# audio README sets for every cue in this folder (-7 to -12 dBFS).
set -euo pipefail
FF=${FF:-ffmpeg}
OUT=${1:-assets/audio}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

peak() { "$FF" -i "$1" -af volumedetect -f null - 2>&1 | awk '/max_volume/ {print $(NF-1)}'; }

normalise() { # file target_db
  local f=$1 target=$2
  local have gain
  have=$(peak "$f")
  gain=$(awk -v t="$target" -v h="$have" 'BEGIN { printf "%.2f", t - h }')
  "$FF" -y -i "$f" -af "volume=${gain}dB" -ac 1 -ar 24000 -c:a pcm_s16le "$TMP/n.wav" 2>/dev/null
  mv "$TMP/n.wav" "$f"
}

# A phone ringing: the two tones every landline uses, twice, with the gap between.
"$FF" -y -f lavfi -i "sine=f=440:d=1.0" -f lavfi -i "sine=f=480:d=1.0" \
  -filter_complex "[0:a][1:a]amix=inputs=2:normalize=0,volume=0.30,afade=t=in:st=0:d=0.01,afade=t=out:st=0.97:d=0.03" \
  -ac 1 -ar 24000 -c:a pcm_s16le "$TMP/ring.wav" 2>/dev/null
"$FF" -y -f lavfi -i "anullsrc=r=24000:cl=mono:d=0.6" -c:a pcm_s16le "$TMP/sil.wav" 2>/dev/null
printf "file '%s'\nfile '%s'\nfile '%s'\n" "$TMP/ring.wav" "$TMP/sil.wav" "$TMP/ring.wav" > "$TMP/list.txt"
"$FF" -y -f concat -safe 0 -i "$TMP/list.txt" -ac 1 -ar 24000 -c:a pcm_s16le "$OUT/phone_ring.wav" 2>/dev/null

# A wrong answer: two falling notes, the second held and dying away.
"$FF" -y -f lavfi -i "sine=f=330:d=0.45" -f lavfi -i "sine=f=247:d=0.75" \
  -filter_complex "[0:a]volume=0.5,afade=t=out:st=0.22:d=0.23[a];[1:a]volume=0.55,afade=t=out:st=0.15:d=0.6[b];[a][b]concat=n=2:v=0:a=1" \
  -ac 1 -ar 24000 -c:a pcm_s16le "$OUT/sting_wrong.wav" 2>/dev/null

normalise "$OUT/phone_ring.wav" -8
normalise "$OUT/sting_wrong.wav" -8

for f in phone_ring sting_wrong; do
  printf '%-14s peak %s dB, %s bytes\n' "$f" "$(peak "$OUT/$f.wav")" "$(stat -c%s "$OUT/$f.wav")"
done
