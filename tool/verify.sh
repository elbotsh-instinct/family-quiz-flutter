#!/usr/bin/env bash
# The one command that proves this tree.
#
# `flutter test` on its own is not it: the golden tag used to be skipped in
# dart_test.yaml, so a plain run reported green over screens it never drew.
# This runs analyze, then the whole suite including the goldens, then refuses a
# result where nothing failed only because nothing ran.
#
#   ./tool/verify.sh
#
# Exit status 0 means: analyze clean, every test passed, every golden drawn.
set -euo pipefail
cd "$(dirname "$0")/.."

echo '== analyze'
flutter analyze

echo '== suite, goldens included'
REPORT=$(mktemp)
trap 'rm -f "$REPORT"' EXIT
set +e
flutter test --reporter json > "$REPORT" 2> >(tee /tmp/verify-stderr.log >&2)
STATUS=$?
set -e

python3 tool/suite_report.py "$REPORT" | tee /tmp/verify-summary.txt
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  python3 tool/suite_report.py "$REPORT" >> "$GITHUB_STEP_SUMMARY" || true
fi

if [ "$STATUS" -ne 0 ]; then
  echo "flutter test exited $STATUS; the failing tests are named above"
  exit "$STATUS"
fi
grep -q '^OK: ' /tmp/verify-summary.txt || exit 1
