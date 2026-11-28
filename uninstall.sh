#!/bin/bash
# Removes the slowing-laser-turret mod from the game's mods folder: the symlink and the mod-list.json
# entry. Touches nothing else (the mod folder, other mods, saves). Run with the game CLOSED:
#   ./uninstall.sh
set -euo pipefail

MOD_NAME="slowing-laser-turret"
MODS_DIR="$HOME/Library/Application Support/factorio/mods"
LINK="$MODS_DIR/$MOD_NAME"
MOD_LIST="$MODS_DIR/mod-list.json"

if [ -L "$LINK" ]; then
  rm "$LINK"
  echo "Removed symlink $LINK"
elif [ -e "$LINK" ]; then
  echo "WARNING: $LINK exists but is not our symlink; left untouched." >&2
fi

MOD_NAME="$MOD_NAME" MOD_LIST="$MOD_LIST" python3 - <<'PY'
import json
import os

path = os.environ["MOD_LIST"]
name = os.environ["MOD_NAME"]
if not os.path.isfile(path):
    print("No mod-list.json — nothing to remove there.")
    raise SystemExit(0)
with open(path) as f:
    data = json.load(f)
mods = data.get("mods", [])
kept = [mod for mod in mods if mod.get("name") != name]
if len(kept) == len(mods):
    print(f"{name} was not in mod-list.json.")
else:
    data["mods"] = kept
    with open(path, "w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    print(f"Removed {name} from mod-list.json.")
PY

echo "Uninstalled. Start the game as usual."
