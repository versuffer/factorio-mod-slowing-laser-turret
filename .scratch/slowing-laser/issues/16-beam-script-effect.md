# What does a beam-delivered script effect report?

Type: prototype
Status: resolved
Blocked by: —

## Question

The hook research chose a `script` trigger effect in the shot, handled in `on_script_trigger_effect`, but vanilla contains no such effect, so its behaviour for a turret beam is inferred. Build a throwaway turret that fires a beam whose action carries a `script` effect and measure, headlessly:

- how many times one 40-tick shot fires the effect, and on which ticks;
- what `source_entity`, `cause_entity` and `target_entity` are for a beam delivery — is the turret named directly, or only through the beam;
- what `target_entity` is when the target is a segmented unit (a demolisher);
- that the effect still fires when the shot deals no damage: damage set to 0, and a target with 100% laser resistance;
- the same for the alternative placement — the effect in the turret's own action beside the beam delivery, as the Tesla turret does it — so the two can be compared.

Settles the "Not verified" list of [Which beam hook reports turret and target on every hit, even with zero damage?](04-beam-hit-hook.md). Feeds [Does an end-to-end slowing laser apply slow from real beam hits?](10-end-to-end-prototype.md).

Assets: `.scratch/slowing-laser/prototypes/beam-hook/`

## Build (first attempt, superseded by `prototypes/beam-hook-2/`: its beam edits sat in the wrong table, so it measured nothing)

Built (2026-11-28), throwaway mod at `.scratch/slowing-laser/prototypes/beam-hook/`:

- `info.json` — `slowing-laser-proto-beamhook`, `factorio_version` 2.1, `["base >= 2.1.0", "? space-age"]`.
- `data.lua` — three hidden turrets, each a `util.table.deepcopy` of the vanilla laser turret with its own deepcopy of the `laser-beam` prototype: **A** = beam action carries `{type="script", effect_id="slpl-proto-hit-a"}` before the damage; **B** = same with damage `amount = 0`; **C** = the script effect in the turret's own `direct`/`instant` ammo action beside a nested `beam` delivery (Tesla turret's structure, space-age turrets.lua:718-773). Script effect goes **before** damage in all placements (vanilla puts the chain effect first "in case the beam kills the target"). Also: `slpl-proto-power` (copy of the vanilla `electric-energy-interface`, 500 GW — the electric-turret's `energy_source` must be `ElectricEnergySource`, so free power has to come from a network) and `slpl-proto-resist-unit` (copy of the small biter, laser `percent = 100`, `movement_speed = 0`). Turrets are `hidden`, not minable, no item/recipe/technology, unique names.
- `scenarios/beam-hook-test/control.lua` — flattens a 90×90 grass area around (0,0) at `on_init` (set_tiles + destroy entities + expansion off + kill_all_units), builds the three turrets (indestructible) with pole + power each, and runs 600 ticks per target: medium biter, then the resistant target — a `small-demolisher` when Space Age is active, else the resist unit (demolisher spawn has a built-in fallback to the resist unit). Logs every `on_script_trigger_effect`, `on_entity_damaged` and `on_segmented_unit_damaged` line (`EVT|…`), then prints `RESULT|<letter>|<PASS|FAIL|UNKNOWN>|<finding>` per measured item and `SKIPPED|no space-age` without Space Age. Every case and handler is wrapped in pcall; ends with `script.finish_test(true)`.
- `run.sh` — temp mods folder via `mktemp -d` with a symlink named `slowing-laser-proto-beamhook` (the mods-folder name must equal the mod name, not the project folder name), hand-written `mod-list.json` (default: base only; arg `sa`: + space-age, quality, elevated-rails, recycler), runs the game with `--test-scenario slowing-laser-proto-beamhook/beam-hook-test --mod-directory … --test-ticks 30000`, copies the log to `run-<variant>.log` in the prototype folder and prints RESULT lines + exit code. Refuses to run when a Factorio process is already up.

Run it (the user launches the game):

```
.scratch/slowing-laser/prototypes/beam-hook/run.sh        # without Space Age
.scratch/slowing-laser/prototypes/beam-hook/run.sh sa     # with Space Age
```

Expected output per variant: ~10 `RESULT|A|B|C|…` lines (triggers per shot + relative tick pattern, source/cause identity, zero-damage, 100% resistance, segmented-unit `target_entity`, C-vs-A comparison), one `SKIPPED|no space-age` in the base variant, exit code 0. All Lua syntax-checked with `luac -p`; the game was not launched.

Unverified assumptions: the whole headless recipe (packaging-rules §6.4) has never been executed — `--test-scenario` + `--mod-directory` + `mod-list.json` variants + symlinked folder are derived, not tested; whether `log()`/`game.print` reach the captured stdout under `--test-scenario` (precedent is `--start-server`); `movement_speed = 0` on a unit has no vanilla precedent (if the resist unit still wanders, counts just shrink); whether `create_entity` works on `small-demolisher` headlessly (fallback covers failure); the actual `source_entity`/`cause_entity`/`target_entity` values themselves are the measurement, not an assumption.

## Answer

Measured headlessly on 2.1.25 with and without Space Age: prototype `prototypes/beam-hook-2/`, scenario `hook2-test`, 500 ticks, one turret per variant, logs in its `run-base.log` and `run-sa.log`.

**The hook: a `script` trigger effect in the beam's own action**, at `beam.action.action_delivery.target_effects = { { type = "script", effect_id = … }, { type = "damage", … } }`.

- It raises `on_script_trigger_effect` **exactly once per shot**: 13 events in 500 ticks, 40 ticks apart (ticks 20, 59, 99, …).
- `source_entity` and `cause_entity` are **the turret**; `target_entity` is the unit that was hit.
- It fires when the shot deals no damage: against a target with 100% laser resistance it still fired 13 times while the damage events read `20 -> 0`. It does not depend on the beam's damage.
- It behaves identically without Space Age.
- Against a demolisher the turret shoots one of its **segment entities** (type `segment`); the hook fires with that segment as `target_entity`. The mod must skip such targets silently.

Also measured:

- `on_entity_damaged` for a turret beam: `source` is the beam entity, `cause` is the turret. It fires at 100% resistance (`20 -> 0`) but not when the damage is zero.
- A `create-sticker` effect with `trigger_created_entity = true` in the beam's action is a working alternative: `on_trigger_created_entity` once per shot, `source` = the turret, `entity.sticked_to` = the target, also with a zero-damage beam. It reports nothing for targets that take no sticker (demolishers).
- The script effect in the turret's own action (instant delivery with a nested beam, the Tesla turret's structure) fires only when the turret acquires a target, not on every shot. Changing the turret's attack type to `"projectile"` makes it fire once per shot as well.
- `turret.shooting_target` names the current target from the first tick on: usable for polling, not needed.

Not verified here: the cost of the event under load, left to [the end-to-end prototype](10-end-to-end-prototype.md).
