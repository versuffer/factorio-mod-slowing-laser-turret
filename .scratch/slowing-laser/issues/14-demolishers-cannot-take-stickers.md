# Demolishers cannot take stickers — drop them, or slow them another way?

Type: grilling
Status: resolved
Blocked by: —

## Question

"Any enemy unit is slowed" included demolishers. The sticker research settled that stickers attach only to `unit`, `character`, `car` and `spider-vehicle` prototypes, and that a demolisher's head is a `segmented-unit` — the route the user chose cannot reach them.

- (a) Drop demolishers from the slowed enemies. By the chosen slow curve one laser would give them 0.6% (small) to 0.06% (big) anyway.
- (b) Slow them by rewriting `LuaSegmentedUnit::speed` every tick — unverified, and the AI pulls the speed back toward a read-only target.

## Answer

The user's choice (charting): (a) — demolishers are not slowed. The sticker route cannot reach them, and by the chosen slow curve one laser would have given them 0.6% (small) to 0.06% (big). No other mechanism is pursued.

*Clarified by the user:* the slowing laser treats a demolisher exactly as the regular laser does. It targets it and fires, the shot deals no damage (demolishers have 100% laser resistance), and nothing is slowed.
