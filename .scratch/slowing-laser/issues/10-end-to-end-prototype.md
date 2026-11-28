# Does an end-to-end slowing laser apply slow from real beam hits?

Type: prototype
Status: resolved
Blocked by: 09, 16

## Question

Wire the pieces into one throwaway turret: it fires a tinted beam, and every real hit on an enemy unit records the turret's contribution, updates the sticker and lets it expire. Show, by measurement, that it works:

- with the damage share at 0% and at 10%;
- with two turrets on one target;
- with a turret destroyed mid-slow;
- that a demolisher is shot at exactly as by the regular laser — no damage, no slow, no errors;

The slow numbers must follow the [slow curve decision](02-slow-curve-exponent.md): a big biter at 50% from one laser, a behemoth biter at 6.25%, the cap on small and medium biters.

Roughly gauge the cost with hundreds of slowed units.

The test is run by the user by hand (see the map's Notes); the agent builds the mod and the command.

Builds on [Does sticker-based stacking slow behave as specified?](09-sticker-stacking-prototype.md) and [What does a beam-delivered script effect report?](16-beam-script-effect.md).

Assets: `.scratch/slowing-laser/prototypes/end-to-end/`

## Answer

Built and measured headlessly on 2.1.25, with and without Space Age: prototype `prototypes/end-to-end/` (mod `slowing-laser-proto-e2e`, scenario `e2e-test`, `run.sh sa|base|cost|noload`, logs in its `run-*.log`). Its logic is the mod in miniature: the hook records `contributions[unit][turret] = tick`, the number of live contributions times the per-laser slow picks one sticker, `time_to_live` is refreshed, and a unit is re-examined only when its earliest contribution expires.

**It works as specified.** Speeds are tiles per tick.

| Case | Result |
| --- | --- |
| big biter, one turret, damage share 0% | 0.2266 → 0.1133: exactly 50%, no damage |
| big biter, one turret, damage share 10% | 0.2266 → 0.1133; 2 damage per hit (20 hook hits = 20 damage events of 2.000) |
| behemoth biter, one turret | 0.2969 → 0.2813, 6% worn |
| big biter of legendary quality | max HP 937.5, so 20% worn: 0.2266 → 0.1836 |
| behemoth, two turrets | 0.2969 → 0.2617, 12% worn: contributions add up |
| second turret destroyed while both fire | 12% for the second its contribution lives, then 6% from the surviving turret, then 0% |
| demolisher | 9 hook hits on its segments, all skipped: no sticker, no error |
| every run | no attach errors |

**Cost**: 300 units kept slowed for 3600 ticks through 27 300 hits cost 0.24 s of simulation on top of 0.87 s for the same units unslowed — about 0.07 ms per tick and 9 µs per hit. Negligible.

**Two findings:**

1. **At the 95% cap units stand still instead of crawling.** With a sticker kept alive, a medium biter crawls smoothly at the right speed up to 92% (`prototypes/sticker-stacking-2/`, jobs `30-…`: 0.0469 at 80%, 0.0352 at 85%, 0.0273 at 88%, 0.0234 at 90%, 0.0156 at 92%, against 0.2383 unslowed). At 94% and 95% it alternates between crawling and standing still for 450–600 ticks; under a real turret a medium biter at the cap stood at y = 34.6 for 3 300 ticks while being hit 90 times. The user lowered the cap: [Units at the 95% cap stand still — keep the cap or lower it?](17-cap-freezes-units.md).
2. Twice in six runs a unit standing at the cap became invalid without a death event. Both times it was under a script `go_to_location` command, which vanilla biters end with `destroy_when_commands_fail`; no naturally attacking unit was ever seen vanishing. Treated as a test artefact, not reproduced in the other four runs.

Not verified: how a capped unit looks to a player in game.
