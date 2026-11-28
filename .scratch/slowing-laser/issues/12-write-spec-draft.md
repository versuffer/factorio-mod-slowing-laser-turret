# Write the spec draft

Type: task
Status: resolved
Blocked by: 11

## Question

Write `.scratch/slowing-laser/spec.md` from the resolved tickets, so that the user can review it in [Approve the spec](13-approve-spec.md). It must let a builder plan the mod without going back to the user:

- intent and the why, goals, non-goals and anti-goals;
- constraints;
- the approaches considered and the ones chosen, with their trade-offs;
- the decisions as they were made, in the glossary's words;
- the proven mechanics, with their prototypes as evidence;
- what is left to the builder.

Written by the agent without further questions; anything still undecided goes back to the map as a new ticket instead of being settled silently.

## Answer

Draft written: [.scratch/slowing-laser/spec.md](../spec.md) (261 lines, 2026-11-28). It follows the agreed section order — intent, goals/non-goals/anti-goals, constraints, approaches considered, the decisions as made, the proven mechanics with their prototype logs as evidence, the look, vanilla reference values, packaging, how to test it, what is left to the builder, open points — and keeps the user's numbers exactly as recorded (cap 90%, 50% at 375 max HP, 1 s contribution, 500 packs, 10% damage share).

Written per this ticket despite its `Blocked by: 11` line, on the parent's instruction: ticket 11's `## Build` section and the look prototype describe the look as built, and its open point is carried into the spec instead of blocking the draft.

**Open points (one):** the head tint — the user's choice between A "winter" (grey-blue accents, recommended) and B "vivid" (saturated sky-blue accents); stated PENDING in the spec's section 7, not decided. Ticket 11 stays open until the user picks.
