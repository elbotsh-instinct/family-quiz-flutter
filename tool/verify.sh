#!/usr/bin/env bash
# The one command that proves this tree.
#
#   ./tool/verify.sh                  # every chunk, one verdict
#   ./tool/verify.sh --only visual    # one chunk; prints PARTIAL and exits 1
#   ./tool/verify.sh --list           # the chunk names
#
# What it does: `flutter analyze`, then the whole suite in labelled chunks, then
# tool/suite_report.py, which fails when a chunk ran nothing, when anything
# failed, when zero golden cases ran, or when a test is skipped for any reason
# other than the `live` tag.
#
# Why chunks. The suite is about 800 cases and the goldens are the slow part. On
# a single-core box the whole thing takes six minutes and several agent runners
# cap one command at 110 seconds, so one long invocation is a command people
# stop running. A chunk is a slice of the suite, not a filter over it: each one
# runs with no tag flags, so every case in it runs, goldens included. Nothing is
# excluded, and the coverage check below fails when any test file under `test/`
# is not claimed by exactly one chunk, so a new test cannot arrive unrun and a
# chunk list cannot quietly drop a file.
#
# A PARTIAL run is never a pass.
set -uo pipefail
cd "$(dirname "$0")/.."

CHUNKS=(core quiz millionaire-a millionaire-b minigames visual)
chunk_paths() {
  case "$1" in
    # test/performance is here because it has to be in a chunk: the coverage
    # check below fails when a test file belongs to none, and four performance
    # files were in no chunk, so this command refused to run at all on
    # phase2/final - a gate that never reached the suite. They are ordinary
    # tests (20 of them, no device, no tag) and they belong with the app's own
    # core.
    core)        echo "test/core test/app test/theme test/release test/performance" ;;
    quiz)        echo "test/features/quiz test/features/characters test/features/home test/features/update" ;;
    # Split in two because the golden pass on top of 26 files went past the
    # 110-second cap on a single-core box. Both halves are listed; the coverage
    # check below proves no file fell between them.
    millionaire-a) echo "test/features/millionaire/friend_beat_test.dart test/features/millionaire/host_on_stage_test.dart test/features/millionaire/millionaire_[a-g]*.dart" ;;
    millionaire-b) echo "test/features/millionaire/millionaire_[h-z]*.dart" ;;
    minigames)   echo "test/features/minigames test/minigames_rules_test.dart test/minigames_widgets_test.dart" ;;
    visual)      echo "test/visual" ;;
  esac
}

ONLY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --only) ONLY="${2:-}"; shift 2 ;;
    --list) printf '%s\n' "${CHUNKS[@]}"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

# --- coverage: every test file belongs to exactly one chunk -------------------
# `test/live` is the one directory that is deliberately out: it talks to the
# published site over the network.
CLAIMED=$(mktemp)
for CHUNK in "${CHUNKS[@]}"; do
  for P in $(chunk_paths "$CHUNK"); do
    if [ -d "$P" ]; then find "$P" -name '*_test.dart'; else for F in $P; do echo "$F"; done; fi
  done
done | sort > "$CLAIMED"
EXPECTED=$(mktemp)
find test -name '*_test.dart' -not -path 'test/live/*' | sort > "$EXPECTED"

echo '== coverage'
DUPES=$(uniq -d "$CLAIMED")
if [ -n "$DUPES" ]; then
  echo "FAIL a test file is claimed by two chunks:"; echo "$DUPES"; exit 1
fi
MISSING=$(comm -13 "$CLAIMED" "$EXPECTED")
if [ -n "$MISSING" ]; then
  echo "FAIL these test files are in no chunk, so this command would never run them:"
  echo "$MISSING"
  exit 1
fi
echo "   $(wc -l < "$EXPECTED") test files, each claimed by exactly one chunk (test/live excluded: network)"
rm -f "$CLAIMED" "$EXPECTED"

# --- analyze -----------------------------------------------------------------
echo '== analyze'
# The flags analysis_options.yaml promises, so the file that says "the gate runs
# it with --fatal-infos --fatal-warnings" is telling the truth.
flutter analyze --fatal-infos --fatal-warnings || { echo 'VERDICT      FAILED: analyze'; exit 1; }

REPORTS=$(mktemp -d)
trap 'rm -rf "$REPORTS"' EXIT
START=$(date +%s)

LIST=("${CHUNKS[@]}")
[ -n "$ONLY" ] && LIST=("$ONLY")

ARGS=()
STATUS=0
for CHUNK in "${LIST[@]}"; do
  PATHS=$(chunk_paths "$CHUNK")
  [ -z "$PATHS" ] && { echo "unknown chunk: $CHUNK" >&2; exit 2; }
  T0=$(date +%s)
  # No tag filter: every case in the chunk runs, goldens included. A chunk is a
  # slice of the suite, never a filter over it.
  # shellcheck disable=SC2086
  flutter test $PATHS --reporter json > "$REPORTS/$CHUNK.json" 2> "$REPORTS/$CHUNK.err"
  RC=$?
  T1=$(date +%s)
  echo "== $CHUNK  ($((T1 - T0))s, flutter test exit $RC)"
  CHUNK_OUT=$(python3 tool/suite_report.py "$CHUNK=$REPORTS/$CHUNK.json")
  printf '%s\n' "$CHUNK_OUT" | sed 's/^/   /'
  [ "$RC" -ne 0 ] && STATUS=1
  # A chunk that ran nothing is a hole in the proof, whatever the reason.
  printf '%s\n' "$CHUNK_OUT" | grep -q '^TOTAL .* of    0$' && { echo "   FAIL $CHUNK ran no tests at all"; STATUS=1; }
  ARGS+=("$CHUNK=$REPORTS/$CHUNK.json")
done

WALL=$(( $(date +%s) - START ))
echo "== verdict"
# A run whose chunks contain no golden test file at all cannot draw a golden,
# so the zero-golden rule would fail it for a reason that is not a failure -
# `--only millionaire-b` did exactly that with 48 tests passing. Decided by
# whether such a file exists in the paths being run, never by a chunk's name.
GOLDEN_FILES=0
for CHUNK in "${LIST[@]}"; do
  for P in $(chunk_paths "$CHUNK"); do
    for F in $(find $P -name '*golden*_test.dart' 2>/dev/null); do GOLDEN_FILES=$((GOLDEN_FILES+1)); done
  done
done
GOLDEN_FLAGS=--require-goldens
[ "$GOLDEN_FILES" -eq 0 ] && GOLDEN_FLAGS="--require-goldens --goldens-exempt"
python3 tool/suite_report.py $GOLDEN_FLAGS "${ARGS[@]}" | sed 's/^/   /'
SUITE_STATUS=${PIPESTATUS[0]}
echo "   wall time: ${WALL}s across ${#LIST[@]} chunk(s)"

if [ -n "$ONLY" ]; then
  echo 'VERDICT      PARTIAL: one chunk only, this is not proof of the tree'
  exit 1
fi
if [ "$STATUS" -ne 0 ] || [ "$SUITE_STATUS" -ne 0 ]; then
  echo 'VERDICT      FAILED'
  exit 1
fi
# A notice, so the number is readable from the check run and not only from a log
# page that needs a session.
if [ -n "${GITHUB_ACTIONS:-}" ]; then
  echo "::notice title=Suite::$(python3 tool/suite_report.py "${ARGS[@]}" | grep '^VERDICT' | sed 's/^VERDICT *//')"
fi
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo '### Suite'
    echo '```'
    python3 tool/suite_report.py "${ARGS[@]}"
    echo "wall time: ${WALL}s across ${#LIST[@]} chunks"
    echo '```'
  } >> "$GITHUB_STEP_SUMMARY"
fi
echo 'VERDICT      OK'
