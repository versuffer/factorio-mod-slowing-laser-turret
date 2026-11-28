#!/bin/bash
# Headless test runner for the slowing-laser-turret mod (pattern carried over from the prototypes).
# Usage: ./run.sh [base|sa] [scenario]   (defaults: sa load-test)
#   base = without Space Age   sa = with Space Age
# Prints the scenario's SLTEST| lines; exit code 0 = the test passed.
set -u

FACTORIO="/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/MacOS/factorio"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MOD_NAME="slowing-laser-turret"

VARIANT="${1:-sa}"
SCENARIO="${2:-load-test}"

case "$VARIANT" in
  base) SA=false ;;
  sa) SA=true ;;
  *) echo "usage: $0 [base|sa] [scenario]" >&2; exit 2 ;;
esac

LOG_LOCAL="$ROOT/tests/run-$VARIANT-$SCENARIO.log"

if pgrep -f "MacOS/factorio" >/dev/null 2>&1; then
  echo "ERROR: a Factorio process seems to be running already; close it first." >&2
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/mods"
# The game checks the link's name, not the target's, so the repository root can be linked as is.
ln -s "$ROOT" "$TMP/mods/$MOD_NAME"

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

"$FACTORIO" --test-scenario "$MOD_NAME/$SCENARIO" --mod-directory "$TMP/mods" --test-ticks 30000 \
  --disable-audio --no-log-rotation > "$TMP/run.log" 2>&1
CODE=$?

cp "$TMP/run.log" "$LOG_LOCAL"

echo "--- SLTEST lines (full output: $LOG_LOCAL)"
grep 'SLTEST|' "$TMP/run.log" | sed 's/^.*SLTEST|/SLTEST|/' || echo "(no SLTEST lines)"
if [ "$CODE" -ne 0 ]; then
  echo "--- last 25 lines of the log:"
  tail -25 "$TMP/run.log"
fi
echo "--- exit code: $CODE"
exit "$CODE"
