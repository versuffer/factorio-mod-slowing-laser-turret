#!/bin/bash
# Throwaway headless test (ticket 09, sticker tests 2). Usage: ./run.sh [base|sa]  (default: base)
set -u

FACTORIO="/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/MacOS/factorio"
MOD_NAME="slowing-laser-proto-stickers2"
SCENARIO="$MOD_NAME/sticker-test-2"

VARIANT="${1:-base}"
case "$VARIANT" in
  base | sa) ;;
  *) echo "usage: $0 [base|sa]" >&2; exit 2 ;;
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
  # Unlisted mods are auto-enabled by the game, so the four Space Age mods must be
  # listed explicitly: on for "sa", off for "base" (the real "without Space Age" run).
  if [ "$VARIANT" = "sa" ]; then SA=true; else SA=false; fi
  for m in space-age quality elevated-rails recycler; do
    echo "  { \"name\": \"$m\", \"enabled\": $SA },"
  done
  echo "  { \"name\": \"$MOD_NAME\", \"enabled\": true }"
  echo '] }'
} > "$TMP/mods/mod-list.json"

"$FACTORIO" \
  --test-scenario "$SCENARIO" \
  --mod-directory "$TMP/mods" \
  --test-ticks 30000 \
  --disable-audio \
  --no-log-rotation \
  > "$TMP/run.log" 2>&1
CODE=$?

cp "$TMP/run.log" "$LOG_LOCAL"

echo "--- S2 lines (full output: $LOG_LOCAL)"
grep 'S2|' "$TMP/run.log" | sed 's/^.*S2|/S2|/' || echo "(no S2 lines)"
if [ "$CODE" -ne 0 ]; then
  echo "--- last 25 lines of the log:"
  tail -25 "$TMP/run.log"
fi
echo "--- exit code: $CODE"
exit "$CODE"
