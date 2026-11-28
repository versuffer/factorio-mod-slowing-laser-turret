# Does a turret keep a target assigned by script, and can re-aiming emulate "prefer not slowed enemies"?

Type: prototype
Status: resolved
Blocked by: 24

## Question

The user's follow-up to the "prefer not slowed" research wants the emulation prototyped: poll the turrets, and when a turret's current target is already slowed, write `LuaEntity::shooting_target` to the nearest enemy unit in range that is not slowed. The research ([turret-target-priority.md](../research/turret-target-priority.md), "Not verified" 2 and 7) says the write exists and nothing else: whether the assignment sticks, whether the turret shoots the assigned unit, what an out-of-range assignment does, what happens when the target dies, and what the polling costs. Nothing about this is documented — it must be measured, headlessly, in phases on one turret:

- M1 automatic: does the turret acquire a target by itself by tick 200, which unit, how many hits.
- M2 assigned target kept: does `shooting_target` read back the assigned unit, for how many of the 400 ticks, does the turret revert by itself, hits on it vs on others, delay to the first hit.
- M3 out-of-range assignment (45 tiles): what does `shooting_target` read, do any hits happen — does an out-of-range assignment block the turret?
- M4 recovery: hits after re-assigning an in-range unit.
- M5 after the target dies: does the turret acquire and shoot another unit, which, first hit tick.
- M6 the candidate logic (ticks 1200–2000): which unit the turret targeted over time, hits on the pre-slowed E vs the unslowed F, the time from tick 1200 to the logic's first assignment, whether hits on E stopped afterwards.
- M7 a fresh unslowed unit at tick 2000: ticks to the first hit on it.
- M8 wandering: how far idle biters drift from their creation position (do the phase premises hold?).
- M9 survivors: HP of every unit at the end (no early deaths distorting the phases).
- The cost: 50 turrets x 150 biters, wall time of the logic-off window (ticks 0–1200) vs the logic-on window (1200–3600) from the log-line timestamps, plus counted assignments and area queries.

## Build

Built (2026-11-28), throwaway mod at `.scratch/slowing-laser/prototypes/priority/`:

- `info.json` — `slowing-laser-proto-priority`, `factorio_version` 2.1, hard dependency on `slowing-laser-turret` (the logic experiments on the real turret: entity `slowing-laser-turret`, stickers `slowing-laser-turret-slow-NN`, hook effect `slowing-laser-turret-hit`).
- `control.lua` (78 lines) — the candidate logic, deliberately minimal: sleeping until `LOGIC_FROM_TICK = 1200` so the scenario's engine-behaviour phases run undisturbed; then every `POLL = 10` ticks, for every entity named `slowing-laser-turret` on every surface (prototype shortcut: all turrets), read `shooting_target`; if it is a valid unit/spider-unit wearing a `slowing-laser-turret-slow-` sticker, one `find_entities_filtered` of the 72x72 area around the turret (filtered to hostile forces, 35 tiles — the range is 36, `unit`/`spider-unit` types only, not slowed), pick the nearest, write it into `shooting_target` in pcall. Work counted in `storage.stats` (`assignments`, `queries`, `errors`); each assignment logged as `SLPP|LOGIC|tick=|turret=|from=|to=|err=`; the stats logged by the mod itself as `SLPP|STATS|` at ticks 2600 and 3600 (the scenario's level storage is separate, so the level cannot read the mod's table). `on_init`/`on_load` wire the stats; missing turret entities are handled silently.
- `scenarios/priority-test/control.lua` — one turret at (0,0) (destructible false) with pole + `electric-energy-interface`, idle big biters A(8,0) B(0,8) C(-8,0) D(45,0 — out of range) E(6,0) F(0,9) G(0,-9), references in `storage`; every tick samples `shooting_target` (an `SLPP|EVT|` line only when it changes), hook hits (tick, source, target) and per-unit distance from creation; a small step machine runs the phases of the table above with pcall around every risky call; at tick 1200 E is pre-slowed by attaching the mod's `slowing-laser-turret-slow-50` sticker directly (re-attached every 30 ticks until the turret's own first phase-5 hit on E); at 2600 nine `SLPP|RESULT|` lines (M1–M9; the verdict grades the measurement, not the engine) and `script.finish_test(true)`.
- `scenarios/priority-cost/control.lua` — the same setup scaled: 50 turrets in a 5x10 grid (15 tiles apart), each with its own pole + interface, 150 big biters (three per turret at ~7.6–8 tiles, offsets chosen so neighbours' biters cannot overlap), healed to their creation health every 30 ticks; `SLPP|MARK|tick=0|1200|3600` timestamp the log for the wall-time comparison, one `SLPP|PWR|` line checks every turret has energy, and at 3600 it counts how many turrets hold a slowed target before `finish_test(true)`.
- `run.sh` — temp mods folder via `mktemp -d` with TWO symlinks: the repository root as `slowing-laser-turret` (the game checks the link's name) and the prototype folder as `slowing-laser-proto-priority`; hand-written `mod-list.json` (base + the four Space Age mods enabled per variant + both mods); refuses to run while the game is up; `--test-scenario slowing-laser-proto-priority/<scenario> --mod-directory ... --test-ticks 4000 --disable-audio --no-log-rotation`; copies the log to `run-<variant>-<scenario>.log`, prints the `SLPP|` lines and the exit code.
- `README.md` — what it measures, how to run, the design shortcuts.

Unverified assumptions (the runs will confirm or break them):

- The docs say only that `shooting_target` is writable and not to nil; everything the phases measure (persistence, out-of-range, re-acquisition) is the measurement, not an assumption.
- The scenario cannot clear a target (nil is not assignable) and cannot capture the mod's `log()` lines: M6/M7 report the observed target-change ticks, correlated with the `SLPP|LOGIC|` lines in the same log; `SLPP|STATS|` comes from the mod's own on_tick.
- Phase 5 rides on the target the turret carries at tick 1200 (the phase-3 re-assignment or its own pick); the pre-slow sticker guarantees E counts as "already slowed" on every code path.
- "First hit lands on E" is read as the first hit on E at tick >= 1200 (phase 5); hits on E in earlier phases do not stop the re-attaching.
- H spawns at (0,-9) where the idle G may still stand: three close offsets are tried before falling back to G itself (which may be slowed by then — the result line says which).
- Idle biters get no command (their wander is measured by M8); if D wanders into the 36 range before tick 600 the M3 premise breaks and the result line will show it.
- The cost run's "kept alive" is a heal to the health recorded at creation (avoids quality-API differences), every 30 ticks as briefed.
- `SLPP|STATS|` carries its tick before the counters (the two scenarios end at different ticks).

Run it (the lead launches the game; the user's game must be closed):

```
.scratch/slowing-laser/prototypes/priority/run.sh                      # priority-test, base
.scratch/slowing-laser/prototypes/priority/run.sh sa                   # priority-test, Space Age
.scratch/slowing-laser/prototypes/priority/run.sh base priority-cost   # cost, base
.scratch/slowing-laser/prototypes/priority/run.sh sa priority-cost     # cost, Space Age
```

Expected output per run: one `SLPP|RESULT|` line per M1–M9 (priority-test) or `SLPP|MARK|`/`SLPP|PWR|`/`SLPP|SLOWED|` lines (priority-cost), `SLPP|LOGIC|` lines for every assignment from tick 1200, one `SLPP|STATS|` line at the end, exit code 0. All Lua syntax-checked with `luac -p`, the shell script with `bash -n`; the game was not launched.

Run 1 showed idle biters walking off (up to 65 tiles); the scenarios now hold units in place, and the numbers in the Answer are from the third run.

## Answer

Measured headlessly on 2.1.25, identical with and without Space Age unless stated (one real slowing laser turret, enemies held in place): logs `run-base-priority-test.log`, `run-sa-priority-test.log`, `run-base-priority-cost.log`.

1. A target assigned with `turret.shooting_target = unit` is honoured at once: the first hit on it came 5 ticks (without Space Age) and 10 ticks (with it) after the assignment; the turret then kept it 399 of 400 ticks and reverted by itself never, while the unit stayed in range (8.0 and 9.7 tiles away at the end).
2. An assigned target out of range (45 tiles, range 36) is dropped by the engine by itself — after 4 ticks (without Space Age) and 9 ticks (with it) — and the turret went on shooting its own choice: 8 hits in the following 300 ticks. An out-of-range assignment therefore does not block a turret.
3. After the assigned target was destroyed, the turret chose a new target by itself 5 ticks (without Space Age) and 16 ticks (with it) later and hit it 50 and 38 ticks after that.
4. The candidate logic (every 10 ticks: if the turret's target is slowed — wears a `slowing-laser-turret-slow-` sticker — assign the nearest un-slowed enemy unit within 35 tiles) switched the turret on the very next tick after every poll; 24 assignments in the run without Space Age and 32 with it, 0 errors in both; 3 220 more in the cost run.
5. What that rule does with several enemies: the turret spreads its shots. Without Space Age, with five units in range it alternated between the two nearest (7 and 6 hits in 800 ticks, the other three none); with Space Age it rotated through five units (4, 4, 4, 5 and 1 hits). The turret's own target was un-slowed at 10 of 60 and 13 of 60 samples — each unit is slowed only part of the time. Reason: a contribution lives 60 ticks after the last hit while the turret shoots every 40 ticks, so one turret can hold ONE enemy slowed continuously; with N enemies in range the rule makes the turret cycle through them. A fresh unit entering the range was picked up within 131 ticks (with Space Age; without it the two nearer units kept winning).
6. Cost (50 turrets in a 5×10 grid, 150 big biters held in place, 2400 ticks with the logic on): wall time per tick 0.568 ms before the logic woke and 0.819 ms with it — about 0.25 ms per tick, 1.5% of a 60-tick frame; 3 220 area queries in 240 polls (13.4 per poll against a worst case of 50), so the worst case is roughly 3–4 times that. One area query of 72×72 tiles per turret with a slowed target per poll; a real implementation can share one query.

**What is left to the user**: whether to build the option, and with which rule — (A) as prototyped: always move to an un-slowed enemy when the current one is slowed (spreads the slow, nobody stays slowed if there are several enemies), or (B) sticky: move only to an enemy that has not been slowed since it entered the range, otherwise keep the current target (each newcomer is hit once, then the turret behaves like a normal one). The lead recommends A. The planned shape if built: a per-turret switch in the turret's own window, saved in blueprints.

The user's decision: neither A nor B as such — the turret must prefer enemies without an active slow and LOCK onto one; built in 0.4.0 ([the build ticket](27-build-priority-switch.md)).
