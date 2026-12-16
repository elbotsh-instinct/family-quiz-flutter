#!/usr/bin/env bash
# The four Millionaire cues that had no sound, synthesised here so the app keeps
# shipping no third-party audio (pubspec: "every cue is synthesised by script").
#
#   ./tools/audio/make_millionaire_cues.sh
#
# Writes into assets/audio/ and prints the peak of each file. Every cue is
# normalised to a peak the rest of the app's cues sit at: -6 dB for the two
# that carry a moment, -8 for the room erupting, -14 for the murmur that must
# stay under the host.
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
  "$FF" -y -i "$f" -af "volume=${gain}dB" -ac 1 -ar 44100 -c:a pcm_s16le "$TMP/n.wav" 2>/dev/null
  mv "$TMP/n.wav" "$f"
}

# A phone ringing: the two tones every landline uses, twice, with the gap between.
"$FF" -y -f lavfi -i "sine=f=440:d=1.0" -f lavfi -i "sine=f=480:d=1.0" \
  -filter_complex "[0:a][1:a]amix=inputs=2:normalize=0,volume=0.30,afade=t=in:st=0:d=0.01,afade=t=out:st=0.97:d=0.03" \
  -ac 1 -ar 44100 -c:a pcm_s16le "$TMP/ring.wav" 2>/dev/null
"$FF" -y -f lavfi -i "anullsrc=r=44100:cl=mono:d=0.6" -c:a pcm_s16le "$TMP/sil.wav" 2>/dev/null
printf "file '%s'\nfile '%s'\nfile '%s'\n" "$TMP/ring.wav" "$TMP/sil.wav" "$TMP/ring.wav" > "$TMP/list.txt"
"$FF" -y -f concat -safe 0 -i "$TMP/list.txt" -c:a pcm_s16le "$OUT/phone_ring.wav" 2>/dev/null

# A wrong answer: two falling notes, the second held and dying away.
"$FF" -y -f lavfi -i "sine=f=330:d=0.45" -f lavfi -i "sine=f=247:d=0.75" \
  -filter_complex "[0:a]volume=0.5,afade=t=out:st=0.22:d=0.23[a];[1:a]volume=0.55,afade=t=out:st=0.15:d=0.6[b];[a][b]concat=n=2:v=0:a=1" \
  -ac 1 -ar 44100 -c:a pcm_s16le "$OUT/sting_wrong.wav" 2>/dev/null

# The room, before it reacts: brown noise, low, breathing slowly.
"$FF" -y -f lavfi -i "anoisesrc=color=brown:duration=6:amplitude=0.4:seed=7" \
  -af "highpass=f=110,lowpass=f=1100,tremolo=f=0.45:d=0.35,volume=1.2,afade=t=in:st=0:d=0.7,afade=t=out:st=5.3:d=0.7" \
  -ac 1 -ar 44100 -c:a pcm_s16le "$OUT/crowd_murmur.wav" 2>/dev/null

# The room erupting: claps are noise with a fast flutter, so that is what this is.
"$FF" -y -f lavfi -i "anoisesrc=color=white:duration=3:amplitude=0.45:seed=11" \
  -af "highpass=f=900,lowpass=f=5200,tremolo=f=9:d=0.85,volume=0.85,afade=t=in:st=0:d=0.07,afade=t=out:st=2.1:d=0.85" \
  -ac 1 -ar 44100 -c:a pcm_s16le "$OUT/applause.wav" 2>/dev/null

normalise "$OUT/phone_ring.wav" -6
normalise "$OUT/sting_wrong.wav" -6
normalise "$OUT/applause.wav" -8
normalise "$OUT/crowd_murmur.wav" -14

for f in phone_ring sting_wrong applause crowd_murmur; do
  printf '%-14s peak %s dB, %s bytes\n' "$f" "$(peak "$OUT/$f.wav")" "$(stat -c%s "$OUT/$f.wav")"
done
