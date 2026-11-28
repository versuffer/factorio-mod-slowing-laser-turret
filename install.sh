#!/bin/bash
# Installs the slowing-laser-turret mod into the game's mods folder: a symlink named after the mod
# plus an enabled entry in mod-list.json (backed up first). Pattern from the look prototype.
# Run it ONCE with the game CLOSED:  ./install.sh
set -euo pipefail

MOD_NAME="slowing-laser-turret"
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
MODS_DIR="$HOME/Library/Application Support/factorio/mods"
LINK="$MODS_DIR/$MOD_NAME"
MOD_LIST="$MODS_DIR/mod-list.json"

mkdir -p "$MODS_DIR"

# Symlink the repository root into the mods folder (the game checks the link's name).
if [ -L "$LINK" ]; then
  rm "$LINK"
elif [ -e "$LINK" ]; then
  echo "ERROR: $LINK already exists and is not a symlink. Remove it first." >&2
  exit 1
fi
ln -s "$SRC_DIR" "$LINK"

# Enable the mod in mod-list.json: back the file up, then parse and rewrite it
# with python3 (never sed).
if [ -f "$MOD_LIST" ]; then
  cp "$MOD_LIST" "$MOD_LIST.slowing-laser-turret.bak"
fi
MOD_NAME="$MOD_NAME" MOD_LIST="$MOD_LIST" python3 - <<'PY'
import json
import os

path = os.environ["MOD_LIST"]
name = os.environ["MOD_NAME"]
try:
    with open(path) as f:
        data = json.load(f)
except FileNotFoundError:
    data = {"mods": []}
mods = data.setdefault("mods", [])
for mod in mods:
    if mod.get("name") == name:
        mod["enabled"] = True
        break
else:
    mods.append({"name": name, "enabled": True})
with open(path, "w") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
PY

echo "Installed."
echo "  Symlink:  $LINK -> $SRC_DIR"
echo "  Mod list: $MOD_LIST (backup: $MOD_LIST.slowing-laser-turret.bak, if the file existed)"
