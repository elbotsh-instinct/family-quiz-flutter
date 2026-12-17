#!/usr/bin/env bash
# The gate.
#
# This name is what people reach for, and for a while it was a file that did not
# exist while analysis_options.yaml told readers it ran the analyzer. A missing
# file is at least loud; an empty one is not, and a guard nobody has seen fail is
# not a guard. So the name now does the real thing: one gate, tool/verify.sh,
# which runs the analyzer with the flags the options file promises, the whole
# suite in labelled chunks, and tool/suite_report.py over the results.
#
#   ./tool/gate.sh                  # the tree, or nothing
#   ./tool/gate.sh --only core      # one chunk; prints PARTIAL and exits 1
#   ./tool/gate.sh --list           # the chunk names
set -uo pipefail
exec "$(dirname "$0")/verify.sh" "$@"
