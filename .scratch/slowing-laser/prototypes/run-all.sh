#!/bin/bash
# Throwaway runner for every slowing-laser prototype test. The USER runs it; agents never launch the game.
#
# Usage: run-all.sh [prototype ...]
#   No arguments: every prototype folder in this directory that has a run.sh.
#   Each prototype runs twice: without Space Age ("base") and with it ("sa").
# Close Factorio before running. Everything is printed and appended to run-all.log next to this script.
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/run-all.log"

NAMES=("$@")
if [ ${#NAMES[@]} -eq 0 ]; then
  NAMES=()
  for d in "$HERE"/*/; do
    n="$(basename "$d")"
    [ -x "$d/run.sh" ] && NAMES+=("$n")
  done
fi

if pgrep -f "MacOS/factorio" >/dev/null 2>&1; then
  echo "ERROR: Factorio seems to be running. Close it first." >&2
  exit 1
fi

: > "$OUT"
for n in "${NAMES[@]}"; do
  if [ ! -x "$HERE/$n/run.sh" ]; then
    echo "SKIP $n (no run.sh yet)" | tee -a "$OUT"
    continue
  fi
  for v in base sa; do
    echo "===== $n / $v =====" | tee -a "$OUT"
    "$HERE/$n/run.sh" "$v" 2>&1 | tee -a "$OUT"
    echo "----- exit code: ${PIPESTATUS[0]} -----" | tee -a "$OUT"
  done
done
echo "Done. Full output: $OUT"
