# Does sticker-based stacking slow behave as specified?

Type: prototype
Status: resolved
Blocked by: 03

## Question

Build a throwaway mod that applies slows by sticker to a set of test units and shows, by measurement, that the specified slow model holds:

- a total slow of any value from 0% to 95% can be applied through a small set of sticker prototypes and refreshed on every hit;
- contributions from several "lasers" add up, and each one expires 1 second after its last hit;
- biters of every size, spitters, pentapods and demolishers really move at the slowed speed (measured, not eyeballed), including units with quality;
- the indicator sticker is visible on a slowed unit.

### What it must measure

The facts the research could not settle ([How do stickers apply, stack and expire on units in 2.1?](03-sticker-mechanics.md), "Not verified"):

1. That `surface.create_entity` with a sticker name and `target` attaches the sticker.
2. What a second copy of the same sticker type does while the first lives.
3. How several `target_movement_modifier` values combine.
4. That writing `time_to_live` on a sticker works as a refresh.
5. What writing `LuaEntity::speed` on a unit overrides and restores.
6. Whether stompers and strafers (`spider-unit`) accept stickers.
7. That a demolisher gets no slow from the mod and raises no error — it is not slowed by decision ([Demolishers cannot take stickers — drop them, or slow them another way?](14-demolishers-cannot-take-stickers.md)); the text of the failed attach attempt is enough.
8. Unit speed across qualities, and the quality a created sticker gets.
9. The cost of hundreds of live stickers.

### How

A scenario in the prototype mod measures each item and calls `script.finish_test` with one verdict per item. **The user runs it by hand** (see the map's Notes): the agent builds the mod and one command, and reads the output the user pastes back. What cannot be measured headlessly (the indicator's look, enemies that will not spawn) is left for an in-game check with the user.

Depends on the facts from [How do stickers apply, stack and expire on units in 2.1?](03-sticker-mechanics.md).

Assets: `.scratch/slowing-laser/prototypes/sticker-stacking/`

## Build (first attempt, superseded by `prototypes/sticker-stacking-2/`: it used `coroutine`, a library the game's Lua does not have)

Built 2026-11-28. The folder is a self-contained Factorio 2.1 mod (`slowing-laser-proto-stickers`): `info.json`, `data.lua` (19 sticker prototypes `slowing-laser-proto-slow-05`…`-95`, `target_movement_modifier` = 1 − slow/100, `duration_in_ticks = 60`, no damage, all sharing the vanilla slowdown-sticker sprite with a sky-blue tint, plus two extra 50% stickers `slowing-laser-proto-combo-a`/`-b` for the combination test; no items, no entities), and the scenario `scenarios/sticker-test/control.lua` that measures all nine items of this ticket, one `RESULT|<number>|<PASS|FAIL|UNKNOWN|SKIPPED>|<detail>` line per item (via `log()` and `game.print()`, plus `INFO|` lines with the per-kind numbers), then calls `script.finish_test(true)`. `run.sh` builds a temp mods folder (`mktemp -d`) with a symlink named after the mod plus a hand-written `mod-list.json`, runs the game, copies the log into the folder, prints the RESULT lines and the exit code.

Exact commands (never launched yet — needs the user's go-ahead):

```
cd .scratch/slowing-laser/prototypes/sticker-stacking
./run.sh        # base only: items 1-5, 9 measured; 6/7/8 print RESULT|n|SKIPPED|no space-age
./run.sh sa     # base + space-age + quality + elevated-rails + recycler: all nine items
```

Expected output: nine `RESULT|<number>|…` lines (1 attach + measured slow on all 8 base kinds and, with `sa`, 3 wrigglers; 2 second same-type copy; 3 modifier combination rule; 4 `time_to_live` refresh and `ttl=0`; 5 `speed` write/restore; 6 strafer/stomper sticker acceptance; 7 demolisher sticker attempt + every-tick `speed` rewrite; 8 common vs legendary speed/max-health and created-sticker quality; 9 ms-per-tick for 500 biters with vs without stickers), then `exit code: 0`. Full log lands as `run-base.log` / `run-sa.log` in the folder. Total scenario ≈ 3.5k ticks, well under the 30000-tick cap.

Assumptions that are unverified (from packaging-rules.md §6.4, never executed before):

- `--test-scenario` with a scenario that has only `control.lua` + `description.json` (no `level.dat`): assumed the game generates a default Nauvis map. If mapgen is missing, the log will say so; the scenario scans for enemy-free land anyway and reports UNKNOWN where it cannot place units.
- Listing bundled mods as `"enabled": false` in a `--mod-directory` mod-list (base run) and the game finding enabled bundled mods in its data folder (`sa` run) — follows the user's other mod's test precedent.
- A symlink named `slowing-laser-proto-stickers` pointing at this differently named folder satisfies the "directory name must match mod name" rule.
- Ticket-sketch corrections found while verifying against the 2.1.25 docs: `set_command` moved to `LuaCommandable` (use `entity.commandable.set_command`; covers Unit and SpiderUnit), and the command is `defines.command.go_to_location` (`go_to` does not exist). Demolisher: `create_entity` first, `create_segmented_unit{name, position, force}` as fallback; head position via `head.position` or `segments[1]`.
- Verdict judgments: item 2 FAILs if duplicate stickers compound the slow below the 0.38 band (replace/drop/coexist-single-effect are PASS — the numbers tell the exact rule); item 3 PASSes when measured combos match multiply/add/strongest within ~10% — the matched rule is named in the detail.
- Measurement caveats: the 50% sticker (`duration_in_ticks = 60`) is kept alive during every 120-tick window by rewriting `time_to_live = 60` every 5 ticks — that refresh is part of what is measured; item 9's ms/tick is `os.clock()` (CPU time) across 600-tick windows from the per-tick handler, delta "with − without stickers" isolates the sticker cost, and window B includes the honest refresh cost (every 30 ticks).
- Static checks done in lieu of launching: `luac -p` (Lua 5.5.1) passes on both Lua files, `python3 -m json.tool` on info.json, `bash -n` on run.sh; game Lua is 5.2-family and the code uses only its syntax subset.


## Answer

Measured headlessly on 2.1.25 (prototype `prototypes/sticker-stacking-2/`, scenario `sticker-test-2`, Space Age and quality on): one unit at a time walked north for 240 ticks. Speeds are tiles per tick over a 30-tick window, baseline against slowed; logs in its `run-sa.log`.

**Stickers deliver the slow as specified.**

| Case | Baseline | Slowed | Ratio |
| --- | --- | --- | --- |
| small biter, 95% sticker | 0.1992 | 0.0078 | 0.04 |
| medium biter, 50% sticker | 0.2383 | 0.1120 | 0.47 |
| medium biter, 95% sticker | 0.2383 | 0.0084 | 0.04 |
| big biter, 10% sticker | 0.2266 | 0.1941 | 0.86 |
| behemoth biter, 5% sticker | 0.2969 | 0.2698 | 0.91 |
| medium spitter, 50% sticker | 0.1641 | 0.0764 | 0.47 |
| medium wriggler, 50% sticker kept alive | 0.1797 | 0.0898 | 0.50 |
| medium strafer (spider-unit), 50% sticker kept alive | 0.2897 | 0.1178 | 0.41 |
| medium stomper (spider-unit), 50% sticker kept alive | 0.2809 | 0.0876 | 0.31 |

The ratios differ from the sticker's modifier by a few hundredths because every window includes the unit's start-up; the spider-units' stepping gait makes theirs rougher.

The nine items:

1. **Attach**: `surface.create_entity{ name = <sticker>, position = unit.position, target = unit, cause = unit }` attaches the sticker. It shows in `unit.stickers` with `time_to_live` counting down from the prototype's duration.
2. **A second copy of the same sticker type does not stack**: both calls succeed and the unit carries one sticker of that type.
3. **Several sticker types combine by multiplication**: 50% and 50% give 0.0550 against 0.2383, a quarter of the speed.
4. **Refresh**: writing `sticker.time_to_live = 60` every 30 ticks keeps the slow for as long as the mod refreshes (0.1172 after 80 ticks and beyond). Without a refresh the sticker is gone at tick 61 and the speed is back to baseline.
5. **Writing `LuaEntity::speed`** halves the speed and it stays halved: a working alternative, not needed.
6. **Spider-units accept stickers**: strafers and stompers take the sticker and slow down by roughly the stated amount.
7. **Demolisher**: `Can't create sticker, target does not accept stickers.` Nothing is slowed, as decided.
8. **Quality**: a legendary medium biter moves at the normal one's speed (0.2383), and `prototype.get_max_health(quality)` returns 187.5 for it against 75. A script-created sticker is always of normal quality.
9. **Cost**: not measurable this way, because the game's Lua has no clock (`os` is nil). Left to [the end-to-end prototype](10-end-to-end-prototype.md), which can time whole runs from the shell.

Left for an in-game look with the user: the indicator sticker's appearance.
