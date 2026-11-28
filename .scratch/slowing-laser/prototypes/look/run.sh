#!/bin/bash
# Throwaway headless test (ticket 11, look prototype load test).
# Usage: ./run.sh [base|sa|cost|noload]   (default: sa)
#   base   = without Space Age, functional tests
#   sa     = with Space Age, functional tests
#   cost   = with Space Age, 300 units under fire from 6 turrets for 1800 ticks; prints seconds
#   noload = the same 300 units without turrets; prints seconds
set -u

FACTORIO="/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/MacOS/factorio"
MOD_NAME="slowing-laser-proto-look"
SCENARIO="$MOD_NAME/load-test"

VARIANT="${1:-sa}"
EXTRA_ARG=""
TIMED=0
SA=true
VARIANTS_OK=1
case "$VARIANT" in
  base) SA=false ;;
  sa) ;;
  cost | noload) EXTRA_ARG="$VARIANT"; TIMED=1 ;;
  *) echo "usage: $0 [base|sa|cost|noload]" >&2; exit 2 ;;
esac

PROTO_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG_LOCAL="$PROTO_DIR/run-$VARIANT.log"

if pgrep -f "MacOS/factorio" >/dev/null 2>&1; then
  echo "ERROR: a Factorio process seems to be running already; close it first." >&2
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/mods"
ln -s "$PROTO_DIR" "$TMP/mods/$MOD_NAME"

{
  echo '{ "mods": ['
  echo '  { "name": "base", "enabled": true },'
  # Unlisted mods are auto-enabled by the game, so the four Space Age mods are listed explicitly.
  for m in space-age quality elevated-rails recycler; do
    echo "  { \"name\": \"$m\", \"enabled\": $SA },"
  done
  echo "  { \"name\": \"$MOD_NAME\", \"enabled\": true }"
  echo '] }'
} > "$TMP/mods/mod-list.json"

ARG_LIST=(--test-scenario "$SCENARIO" --mod-directory "$TMP/mods" --test-ticks 200000)
if [ -n "$EXTRA_ARG" ]; then
  ARG_LIST+=(--test-arg "$EXTRA_ARG")
fi

T0="$(perl -MTime::HiRes=time -e 'printf "%.2f", time')"
"$FACTORIO" "${ARG_LIST[@]}" --disable-audio --no-log-rotation > "$TMP/run.log" 2>&1
CODE=$?
T1="$(perl -MTime::HiRes=time -e 'printf "%.2f", time')"

cp "$TMP/run.log" "$LOG_LOCAL"

echo "--- LOOK lines (full output: $LOG_LOCAL)"
grep 'LOOK|' "$TMP/run.log" | sed 's/^.*LOOK|/LOOK|/' || echo "(no LOOK lines)"
if [ "$TIMED" -eq 1 ]; then
  perl -e 'printf "--- whole run wall time: %.2f s\n", '"$T1"' - '"$T0"
  awk '/E2E\|INIT/ {a=$1} /E2E\|DONE/ {b=$1} END {printf "--- simulation time (first INIT line to DONE line): %.2f s\n", b-a}' "$TMP/run.log"
fi
if [ "$CODE" -ne 0 ]; then
  echo "--- last 25 lines of the log:"
  tail -25 "$TMP/run.log"
fi
echo "--- exit code: $CODE"
exit "$CODE"
