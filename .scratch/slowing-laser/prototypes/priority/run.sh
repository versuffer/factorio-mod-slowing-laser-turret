#!/bin/bash
# Headless runner for the target re-aiming prototype (ticket 26).
# Usage: ./run.sh [base|sa] [scenario]   (defaults: base priority-test)
#   base = without Space Age   sa = with Space Age
#   scenario = priority-test (engine behaviour, one turret) | priority-cost (50 turrets, 150 biters)
# Loads TWO mods through symlinks in a temporary mods folder: the repository root as
# slowing-laser-turret (the real mod the candidate logic experiments on) and this folder as
# slowing-laser-proto-priority (logic + scenarios). Prints the SLPP| lines; exit code 0 = the run
# completed (the scenario reached its finish_test).
set -u

FACTORIO="/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/MacOS/factorio"
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
PROTO_DIR="$(cd "$(dirname "$0")" && pwd)"
REAL_NAME="slowing-laser-turret"
MOD_NAME="slowing-laser-proto-priority"

VARIANT="${1:-base}"
SCENARIO="${2:-priority-test}"
case "$VARIANT" in
  base) SA=false ;;
  sa) SA=true ;;
  *) echo "usage: $0 [base|sa] [priority-test|priority-cost]" >&2; exit 2 ;;
esac
case "$SCENARIO" in
  priority-test | priority-cost) ;;
  *) echo "usage: $0 [base|sa] [priority-test|priority-cost]" >&2; exit 2 ;;
esac

LOG_LOCAL="$PROTO_DIR/run-$VARIANT-$SCENARIO.log"

if pgrep -f "MacOS/factorio" >/dev/null 2>&1; then
  echo "ERROR: a Factorio process seems to be running already; close it first." >&2
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/mods"
# The game checks the link's name, not the target's, so the repository root can be linked as is.
ln -s "$ROOT" "$TMP/mods/$REAL_NAME"
ln -s "$PROTO_DIR" "$TMP/mods/$MOD_NAME"

{
  echo '{ "mods": ['
  echo '  { "name": "base", "enabled": true },'
  # Unlisted mods are auto-enabled by the game, so the four Space Age mods are listed explicitly.
  for m in space-age quality elevated-rails recycler; do
    echo "  { \"name\": \"$m\", \"enabled\": $SA },"
  done
  echo "  { \"name\": \"$REAL_NAME\", \"enabled\": true },"
  echo "  { \"name\": \"$MOD_NAME\", \"enabled\": true }"
  echo '] }'
} > "$TMP/mods/mod-list.json"

"$FACTORIO" --test-scenario "$MOD_NAME/$SCENARIO" --mod-directory "$TMP/mods" --test-ticks 4000 \
  --disable-audio --no-log-rotation > "$TMP/run.log" 2>&1
CODE=$?

cp "$TMP/run.log" "$LOG_LOCAL"

echo "--- SLPP lines (full output: $LOG_LOCAL)"
grep 'SLPP|' "$TMP/run.log" | sed 's/^.*SLPP|/SLPP|/' || echo "(no SLPP lines)"
if [ "$CODE" -ne 0 ]; then
  echo "--- last 25 lines of the log:"
  tail -25 "$TMP/run.log"
fi
echo "--- exit code: $CODE"
exit "$CODE"
