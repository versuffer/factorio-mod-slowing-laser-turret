# Slow curve: how fast does slow fall with max HP?

Type: grilling
Status: resolved
Blocked by: —

## Question

The slow one slowing laser applies falls as the target's max HP grows, and the slow power pins one point of the curve: 75 max HP (a medium biter) → 50%.

Targets in the game span 10 HP (small spitter) to 300 000 HP (big demolisher), and other mods can add anything, so the curve must be defined and sensible for any max HP. Which curve is it?

Asked in charting round 2, with a recommendation: a power law with a single exponent, `slow = min(95%, 50% × (75 / max HP)^α)`, at α = 0.25 — it keeps the laser meaningful against every enemy in the game (small demolisher 11%, big demolisher 6%). α = 0.5 and α = 1 are the steeper alternatives on the table.

## Answer

The user's choice (charting, round 3): a plain inverse proportion (α = 1), calibrated higher than first proposed — one slowing laser slows a **big biter** (375 max HP) by 50%:

    slow = min(95%, 50% × 375 / max HP)      — equivalently, slow power = 187.5

The slow power therefore moved from the medium biter to the big biter, and the original "50% on a medium biter" is superseded: anything up to 197 max HP reaches the 95% cap with a single laser.

What that gives (2.1.25 max HP):

| Target        | Max HP  | Slow from one laser | Lasers to reach the cap |
| ------------- | ------- | ------------------- | ----------------------- |
| small biter   | 15      | 95% (cap)           | 1                       |
| medium biter  | 75      | 95% (cap)           | 1                       |
| big biter     | 375     | 50%                 | 2                       |
| behemoth biter | 3 000  | 6.25%               | 16                      |
| medium stomper | 8 000  | 2.3%                | 41                      |
| small demolisher | 30 000 | 0.625%            | 152                     |
| big demolisher | 300 000 | 0.0625%           | 1 520                   |

The curve is defined for every max HP above zero, so enemies added by other mods need no special cases. Demolishers are barely slowed (0.6% and 0.06%); that consequence was played back to the user when the ticket was resolved and stands unless they send it back.

*Later decision*: the cap was lowered to 90% ([Units at the 95% cap stand still — keep the cap or lower it?](17-cap-freezes-units.md)). The cap columns above were computed for 95%.
