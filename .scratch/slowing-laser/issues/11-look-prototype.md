# Do the sky-blue beam and winter body look right?

Type: prototype
Status: resolved
Blocked by: 07

## Question

Tint the vanilla art — beam sky blue, body winter grey-blue, icon and indicator sticker to match — in a throwaway mod, and capture screenshots of the turret idle, firing, in the crafting menu and in the technology tree, next to the regular laser. The user reacts and picks the tints.

Depends on the facts from [Which fields recolour the beam, the turret body and the icon?](07-recolor-fields.md).

## Build

Built the prototype mod at `.scratch/slowing-laser/prototypes/look/` (this folder is the mod folder):

- `info.json` — `slowing-laser-proto-look`, factorio 2.1, `base >= 2.1.0` + optional `? space-age`.
- `data-final-fixes.lua` — three turret variants, each a `util.table.deepcopy` of the vanilla
  `electric-turret` **laser-turret as of data-final-fixes** (i.e. after Space Age's data-updates edits,
  so its `heating_energy` is inherited); body tints A `{0.75, 0.82, 1.0}`, B `{0.88, 0.92, 1.0}`,
  C `{0.6, 0.72, 1.0}` applied to every body layer (extension ×3 incl. backward, shooting, base sprite,
  energy glow), shadows (`draw_as_shadow`) and masks (`{"mask"}` / `apply_runtime_tint`) skipped.
  Each variant gets its own `util.table.deepcopy` of the vanilla `laser-beam` (never the vanilla beam):
  red `laser-body`/`laser-end` layers tinted `{0.15, 0.25, 1.0}` (C: `{0.3, 0.5, 1.0}`), white light
  layers and the ground glow (vanilla red `{0.5, 0.05, 0.05}` replaced) tinted `{0.55, 0.8, 1.0}`.
  Each variant gets an item (tinted `icons = {{icon, icon_size = 64, tint}}`) and a deepcopy of the
  vanilla recipe (same ingredients and category, `enabled = true`, own result). No technology.
  Plus the indicator sticker `slowing-laser-proto-look-sticker`: vanilla `slowdown-sticker` animation,
  tint `{0.55, 0.8, 1.0, 0.694}`, `duration_in_ticks = 120`, `target_movement_modifier = 0.5`.
- `control.lua` — on a new game: clears trees/decoratives near spawn, builds a row (vanilla, A, B, C,
  5 tiles apart) each powered by a `electric-energy-interface` (500 GW) + substation, all
  indestructible and unminable; four immortal big biters boxed in by indestructible walls ~15 tiles
  south so the beams stay on; the sticker re-attached (lifetime topped up) to the first biter every
  120 ticks; one of each item inserted into the inventory; one chat line naming the turrets left
  to right on the first tick.
- `install.sh` / `uninstall.sh` (chmod +x, not run by the builder): symlink this folder into
  `~/Library/Application Support/factorio/mods/slowing-laser-proto-look` and add/enable the entry in
  `mod-list.json` (backup `mod-list.json.proto-look.bak`; JSON parsed/written with python3, not sed).
  Sanity-checked: `mod-list.json` there has the expected `{mods: [{name, enabled}]}` shape and no
  existing entry for this mod.
- `README.md` — the five user steps.

Static checks: `luac -p` clean on both Lua files, `info.json` parses, `bash -n` clean on both scripts.
The game was not launched and the installer was not run.

**User steps**: (1) close the game; (2) run `./install.sh` from the prototype folder; (3) start
Factorio, begin a new default game; (4) look at the turret row next to spawn (chat names them left
to right), open inventory + crafting menu for the icons; (5) send screenshots (idle, firing, icons)
and pick body tint A/B/C and beam (A/B sky-blue vs C paler). Then `./uninstall.sh`.

**Expected**: variant bodies read as grey-blue of increasing cold/depth; A and B fire sky-blue beams,
C a paler beam; a sky-blue slow sticker sits on the leftmost biter; three tinted icons next to the
regular laser icon in inventory and crafting.

**Assumptions / unverified**:
- Ticket said icons with `icon_size = 256`; the item icon art is measured 120×64 (ticket 07 §3.3,
  re-measured with `sips`), so the mod uses `icon_size = 64` — 256 would not match the art.
- Variant C's "double the body tint" was read as doubling only the red beam layers' tint
  (`{0.3, 0.5, 1.0}`); light/ground layers keep `{0.55, 0.8, 1.0}` (doubling those would need
  channels > 1, which `Color` does not support).
- Script-created turrets auto-connect to the nearby substation (standard placement behaviour);
  `connect_to_electric_network` does not exist in 2.1.25.
- Turrets keep firing at non-destructible biters — assumed, not verified.
- The user's mods folder has many other mods enabled; the deepcopy happens in data-final-fixes, so
  any art another enabled mod leaves on the laser turret/beam is what gets tinted.
- Biters are walled in, not pinned by pathing; a cliff that cannot be cleared would just shift
  placements (`find_non_colliding_position`), never fail the build.

Assets: `.scratch/slowing-laser/prototypes/look/`

## Answer

**The look is settled: the beam is the vanilla beam recoloured sky blue, the head is "winter", the frost indicator stays.**

- The first round tinted the vanilla sprites; the user saw that the head kept its gold and that the beam went thin and pale. A tint only darkens, so the second round used **recoloured copies of the game's own sprites** (`prototypes/look/graphics/`, made by a script: hue shifted, shading untouched). The user saw it in game: the beam as bright and voluminous as the original, the head blue.
- **Head shade — the user's choice: the middle turret's, "A winter"** (gold accents grey-blue). The user also asked for the yellow part of the head to be recoloured fully, as on the icon; the third pass recolours every warm pixel of the head sheets (gold accents, their pale beige highlights, the metal's warm cast, the muzzle glow). A script check finds no warm pixel left; the sheets were compared with the vanilla ones by eye. Not yet seen in game: the game was running when the third pass was made.
- **Beam**: recoloured copies of `laser-body.png` and `laser-end.png` (hue 205°, brightness and volume untouched), white light layers as in vanilla, ground glow `{0.1, 0.35, 0.7}`.
- **Indicator**: the vanilla slowdown-sticker sprite tinted `{0.55, 0.8, 1.0, 0.694}`; kept, and it disappears the moment the slow ends ([Slow indicator: keep the frost effect, change it or remove it?](18-indicator-sticker.md)). In the prototype the third turret pauses 10 s on / 5 s off, and the frost follows the fire.
- **Icon**: a recoloured copy of the vanilla item icon. The technology icon will be made the same way (left to the builder).

Assets: `prototypes/look/` (mod `slowing-laser-proto-look`, load test `scenarios/load-test/`, `run.sh`, `README.md`). The mod was installed into the user's game by `install.sh` and is to be removed with `uninstall.sh`.

*Third pass.* Seen in game, the "winter" head was blue only while the beam's glow was on; with the glow off (paused or folded) it looked vanilla, because its accents had been turned a muted grey-blue. The user asked for the head to be blue even when the laser is off. Now every pixel of the head takes a blue role: gold accents → clear steel blue (hue 210°, saturation at least 0.42), the white shell → icy white-blue, dark metal → cool cast, muzzle glow → blue. Checked on the sprite sheets at in-game size in three states (folded, rising, raised with glow off); `data-final-fixes.lua` also logs the picture files the turret points at (`LOOKFILE|` lines in `run-sa.log`): only its own recoloured head sheets, the vanilla base, shadows, masks and circuit-connector sprites.
*Confirmed in game.* The mask-free version is the final look: the user wrote "Теперь цвет тот, что нужен". The prototype stays installed until the user runs `uninstall.sh`.

*Assets kept for the build.* The recolouring rules of the final round are saved as `prototypes/look/tools/recolor.py`; it reproduces the PNGs of `prototypes/look/graphics/` pixel for pixel (checked with an image diff on 2026-11-28), so the build reuses the graphics and the script instead of redoing them.
