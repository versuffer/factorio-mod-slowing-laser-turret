#!/bin/bash
# Builds the mod portal zip for the slowing-laser-turret mod: dist/<name>_<version>.zip.
# The portal requires the zip to contain exactly ONE top-level folder named <name>_<version>
# (for example slowing-laser-turret_0.4.1/) holding only the mod's own files. Everything staged
# comes from the allow-list below:
#   MANDATORY: info.json settings.lua data.lua data-final-fixes.lua control.lua locale/ graphics/
#   OPTIONAL:  thumbnail.png (in-game mod list), changelog.txt (ships once it exists)
# Left out on purpose: tests/ scenarios/ (headless test setup), tools/ (dev scripts),
# docs/ .scratch/ AGENTS.md GLOSSARY.md (documentation), images/ (README images),
# install.sh uninstall.sh (local dev helpers), and any dotfiles/.DS_Store/__MACOSX noise.
# Usage: tools/package.sh (no arguments); prints the zip's path at the end.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
mkdir -p "$DIST"

INFO="$ROOT/info.json"
if [ ! -f "$INFO" ]; then
  echo "ERROR: $INFO not found." >&2
  exit 2
fi

# Read name and version from info.json (python3/json, pattern from install.sh) and validate them.
NAME="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["name"])' "$INFO")"
VERSION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$INFO")"

if ! [[ "$NAME" =~ ^[a-z0-9-]+$ ]]; then
  echo "ERROR: info.json name \"$NAME\" does not match [a-z0-9-]+." >&2
  exit 2
fi
if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "ERROR: info.json version \"$VERSION\" is not X.Y.Z (three numbers)." >&2
  exit 2
fi

MANDATORY=(info.json settings.lua data.lua data-final-fixes.lua control.lua locale graphics)
OPTIONAL=(thumbnail.png changelog.txt)

# Stage the allow-list into a fresh temp folder (cleaned up on exit), one folder named
# <name>_<version> as the zip's single top-level folder.
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
STAGE="$TMP/${NAME}_${VERSION}"
mkdir -p "$STAGE"

for entry in "${MANDATORY[@]}"; do
  if [ ! -e "$ROOT/$entry" ]; then
    echo "ERROR: mandatory mod file is missing: $entry" >&2
    exit 1
  fi
  cp -R "$ROOT/$entry" "$STAGE/$entry"
done
for entry in "${OPTIONAL[@]}"; do
  if [ -e "$ROOT/$entry" ]; then
    cp -R "$ROOT/$entry" "$STAGE/$entry"
  fi
done

# Drop macOS metadata noise before anything else looks at the tree.
find "$STAGE" -type f -name '.DS_Store' -delete

# The staged info.json must parse and agree with the folder's name and version.
STAGE_NAME="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["name"])' "$STAGE/info.json")"
STAGE_VERSION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$STAGE/info.json")"
if [ "$STAGE_NAME" != "$NAME" ] || [ "$STAGE_VERSION" != "$VERSION" ]; then
  echo "ERROR: staged info.json says name=$STAGE_NAME version=$STAGE_VERSION, expected $NAME/$VERSION." >&2
  exit 1
fi

# List every staged file and fail if any relative path is outside the allow-list: only the
# listed entries may sit at the top level, and no dotfiles/.git/__MACOSX may hide at any depth.
VIOLATIONS="$(
  cd "$STAGE" || exit 1
  {
    find . -mindepth 1 -maxdepth 1 | sed 's|^\./||' | \
      grep -Ev '^(info\.json|settings\.lua|data\.lua|data-final-fixes\.lua|control\.lua|locale|graphics|thumbnail\.png|changelog\.txt)$' || true
    find . -mindepth 1 \( -name '.*' -o -name '__MACOSX' \) || true
  } | sort -u
)"
if [ -n "$VIOLATIONS" ]; then
  echo "ERROR: files outside the allow-list are staged:" >&2
  echo "$VIOLATIONS" >&2
  exit 1
fi
echo "--- staged files:"
(cd "$STAGE" && find . -type f | sed 's|^\./||' | sort)

# Build the zip from the staging folder's parent so the archive has the single top-level folder
# and no absolute paths (-X drops extra file attributes); overwrite an older build. (Zipping `.`
# from inside the folder would drop the top-level prefix and break the portal rule.)
ZIP="$DIST/${NAME}_${VERSION}.zip"
rm -f "$ZIP"
(cd "$TMP" && zip -r -X -q "$ZIP" "${NAME}_${VERSION}")

# Show the archive, then verify the portal rules: exactly one top-level directory entry prefix
# named <name>_<version>, and no __MACOSX/.DS_Store/.git entries anywhere.
echo "--- unzip -l $ZIP"
unzip -l "$ZIP"

TOP_DIRS="$(unzip -l "$ZIP" | awk '$4 ~ /\/$/ {sub(/\/.*$/, "", $4); print $4}' | sort -u)"
if [ "$(printf '%s\n' "$TOP_DIRS" | grep -c .)" -ne 1 ] || [ "$TOP_DIRS" != "${NAME}_${VERSION}" ]; then
  echo "ERROR: the zip must contain exactly one top-level folder ${NAME}_${VERSION}/ (found: $(printf '%s\n' "$TOP_DIRS" | tr '\n' ' '))" >&2
  exit 1
fi
if unzip -l "$ZIP" | grep -Eq '__MACOSX|\.DS_Store|\.git'; then
  echo "ERROR: the zip contains __MACOSX/.DS_Store/.git entries." >&2
  exit 1
fi

SIZE="$(wc -c < "$ZIP" | tr -d ' ')"
SHA="$(shasum -a 256 "$ZIP" | awk '{print $1}')"
echo "--- top-level folder: ${NAME}_${VERSION}/"
echo "--- size: $SIZE bytes"
echo "--- sha256: $SHA"
echo "$ZIP"
