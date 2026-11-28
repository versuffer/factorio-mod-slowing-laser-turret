#!/bin/bash
# Headless test runner for the slowing-laser-turret mod (pattern carried over from the prototypes).
# Usage: ./run.sh [base|sa] [scenario] [slow-coefficient]
#   (defaults: sa load-test; without a third argument no helper mod is written and the mod's
#    default slow coefficient 1 applies)
#   base = without Space Age   sa = with Space Age
# Prints the scenario's SLTEST| lines; exit code 0 = the test passed.
set -u

FACTORIO="/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/MacOS/factorio"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MOD_NAME="slowing-laser-turret"

VARIANT="${1:-sa}"
SCENARIO="${2:-load-test}"
COEFFICIENT="${3:-}"

case "$VARIANT" in
  base) SA=false ;;
  sa) SA=true ;;
  *) echo "usage: $0 [base|sa] [scenario] [slow-coefficient]" >&2; exit 2 ;;
esac

# The optional third argument pins the mod's startup slow coefficient for this run through a
# throwaway helper mod whose settings.lua changes the setting's default (test scenarios ignore
# mod-settings.json); it must be a plain number, and the run's log gets a -c<COEFFICIENT> suffix
# so the default logs stay intact.
COEFF_SUFFIX=""
HELPER_COMMA=""
case "$COEFFICIENT" in
  '') ;;
  *[!0-9.]*) echo "usage: $0 [base|sa] [scenario] [slow-coefficient] (the coefficient must be a number)" >&2; exit 2 ;;
  *) COEFF_SUFFIX="-c$COEFFICIENT"; HELPER_COMMA="," ;;
esac

LOG_LOCAL="$ROOT/tests/run-$VARIANT-$SCENARIO$COEFF_SUFFIX.log"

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
  echo "  { \"name\": \"$MOD_NAME\", \"enabled\": true }$HELPER_COMMA"
  # The throwaway coefficient helper (written below), when this run pins a coefficient.
  [ -n "$COEFF_SUFFIX" ] && echo '  { "name": "sltest-coefficient", "enabled": true }'
  echo '] }'
} > "$TMP/mods/mod-list.json"

# A given coefficient is pinned through a throwaway helper mod whose settings.lua changes the
# setting's default: --test-scenario ignores mod-settings.json and setting values are fixed before
# the data stage, so the default is changed at the settings stage, right after the mod's own
# settings.lua (the optional dependency orders the helper after it). The folder name must equal
# the mod name.
if [ -n "$COEFF_SUFFIX" ]; then
  HELPER_NAME="sltest-coefficient"
  mkdir -p "$TMP/mods/$HELPER_NAME"
  cat > "$TMP/mods/$HELPER_NAME/info.json" <<EOF
{
  "name": "$HELPER_NAME",
  "version": "0.0.1",
  "title": "SLTEST coefficient helper",
  "author": "sltest",
  "description": "Throwaway test helper: sets the slowing laser turret's slow coefficient default for one headless run. Written by tests/run.sh into a temporary mods folder; never installed.",
  "factorio_version": "2.1",
  "dependencies": ["base >= 2.1.0", "? slowing-laser-turret"]
}
EOF
  cat > "$TMP/mods/$HELPER_NAME/settings.lua" <<EOF
-- Throwaway helper written by tests/run.sh. Test scenarios ignore mod-settings.json and setting
-- values are fixed before the data stage, so the startup slow coefficient is set for this run by
-- changing the setting's default at the settings stage, right after the mod's own settings.lua.
local setting = data.raw["double-setting"] and data.raw["double-setting"]["slowing-laser-turret-slow-coefficient"]
if setting then
  setting.default_value = $COEFFICIENT
end
EOF
fi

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
