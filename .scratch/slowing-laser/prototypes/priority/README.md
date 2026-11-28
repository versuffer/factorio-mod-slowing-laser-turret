# Prototype: target re-aiming (ticket 26)

Measures, headlessly, what the engine does when a script assigns a slowing laser turret's
`shooting_target`, and whether polling + re-aiming can emulate "prioritise enemies that are not
slowed yet" — the lever ticket 24 left open (the docs describe the write and nothing else).

- `priority-test` — one turret, idle big biters, phases: automatic acquisition (M1), an assigned
  target kept (M2), an out-of-range assignment (M3), recovery (M4), the target's death (M5), the
  candidate logic active (M6), a fresh unslowed unit (M7), idle wander (M8), survivors (M9).
- `priority-cost` — 50 turrets x 150 biters: `SLPP|MARK|` lines at ticks 0/1200/3600 timestamp the
  log so the wall time with the logic off (0–1200) and on (1200–3600) can be compared; the mod
  counts its assignments and area queries (`SLPP|STATS|`).

## Results (28.11.2026)

Measured on 2.1.25, identical with and without Space Age unless stated (one real slowing laser
turret, enemies held in place); logs `run-base-priority-test.log`, `run-sa-priority-test.log`,
`run-base-priority-cost.log`; runs: `./run.sh`, `./run.sh sa`, `./run.sh base priority-cost` (see
Run below). The first run's idle biters walked off (up to 65 tiles), so the scenarios now hold
every unit at its place with a repeated go-to-location command; the numbers are from the final
runs.

1. A target assigned with `turret.shooting_target = unit` is honoured at once: the first hit on it
   came 5 ticks (without Space Age) and 10 ticks (with it) after the assignment; the turret then
   kept it 399 of 400 ticks and reverted by itself never, while the unit stayed in range (8.0 and
   9.7 tiles away at the end).
2. An assigned target out of range (45 tiles, range 36) is dropped by the engine by itself — after
   4 ticks (without Space Age) and 9 ticks (with it) — and the turret went on shooting its own
   choice: 8 hits in the following 300 ticks. An out-of-range assignment therefore does not block
   a turret.
3. After the assigned target was destroyed, the turret chose a new target by itself 5 ticks
   (without Space Age) and 16 ticks (with it) later and hit it 50 and 38 ticks after that.
4. The candidate logic (every 10 ticks: if the turret's target is slowed — wears a
   `slowing-laser-turret-slow-` sticker — assign the nearest un-slowed enemy unit within 35 tiles)
   switched the turret on the very next tick after every poll; 24 assignments in the run without
   Space Age and 32 with it, 0 errors in both; 3 220 more in the cost run.
5. With several enemies the turret spreads its shots: without Space Age, with five units in range
   it alternated between the two nearest (7 and 6 hits in 800 ticks, the other three none); with
   Space Age it rotated through five units (4, 4, 4, 5 and 1 hits). The turret's own target was
   un-slowed at 10 of 60 and 13 of 60 samples — each unit is slowed only part of the time. Reason:
   a contribution lives 60 ticks after the last hit while the turret shoots every 40 ticks, so one
   turret can hold ONE enemy slowed continuously; with N enemies in range the rule makes the turret
   cycle through them. A fresh unit entering the range was picked up within 131 ticks (with Space
   Age; without it the two nearer units kept winning).
6. Cost (50 turrets in a 5×10 grid, 150 big biters held in place, 2400 ticks with the logic on):
   wall time per tick 0.568 ms before the logic woke and 0.819 ms with it — about 0.25 ms per tick,
   1.5% of a 60-tick frame; 3 220 area queries in 240 polls (13.4 per poll against a worst case of
   50), so the worst case is roughly 3–4 times that. One area query of 72×72 tiles per turret with
   a slowed target per poll; a real implementation can share one query.

Left to the user: whether to build the option, and with which rule — (A) as prototyped: always
move to an un-slowed enemy when the current one is slowed (the lead recommends A), or (B) sticky:
move only to an enemy that has not been slowed since it entered the range, otherwise keep the
current target.

## Run

    ./run.sh                      # priority-test, without Space Age
    ./run.sh sa                   # priority-test, with Space Age
    ./run.sh base priority-cost   # cost run, without Space Age
    ./run.sh sa priority-cost     # cost run, with Space Age

The game must be closed (the script refuses otherwise). Output: `SLPP|RESULT|` findings,
`SLPP|LOGIC|` per assignment, `SLPP|STATS|` counted work, `SLPP|MARK|` cost timestamps, plus
`SLPP|EVT|ASSIGN|PHASE|PWR|SETUP|` raw lines; the full log lands in `run-<variant>-<scenario>.log`.

## Design shortcuts

- The logic is inactive until tick 1200 (`LOGIC_FROM_TICK`), so the scenario's engine-behaviour
  phases run undisturbed; `priority-test` measures the engine alone up to that tick.
- Every poll looks at ALL turrets named `slowing-laser-turret` on every surface (the real feature
  would track only turrets whose switch is on).
- Poll every 10 ticks; for a turret whose target wears a slow sticker, one 72x72-tile area query
  around the turret, filtered to hostile units within 35 tiles (the range is 36) that are NOT
  slowed; the nearest one is written into `shooting_target` (pcall'd, errors counted).
- Throwaway: two scenarios, one control.lua of logic, no graphics, no settings, no locale.
