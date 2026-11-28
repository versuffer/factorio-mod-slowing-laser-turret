# Can the turret be made to prefer enemies that are not slowed yet?

Type: research
Status: resolved
Blocked by: —

## Question

The user asked (translated): "Check whether the slowing laser turret's GUI can get an option 'prioritise not slowed enemies'."

Context: the mod slows enemy units by attaching the indicator sticker to every unit it hits; a unit is slowed while at least one turret's contribution lives (one second after that turret's last hit), and contributions add up to the slow cap of 90%.

## Answer

**No as a real targeting rule.** The 2.1 per-turret priority feature (2.0.7) is a list of enemy *types* — entity prototypes set per turret in the GUI, by circuit or by `LuaEntity::set_priority_target` — and the engine has no event or callback for target selection, so no script can tell a turret "prefer units in this state". A switch could be drawn in the turret's GUI (relative GUI anchoring exists for entity windows), but a switch alone changes nothing about which unit the turret shoots. Every detail, with sources: [turret-target-priority.md](../research/turret-target-priority.md).

What exists instead:

1. **The vanilla type-priority list**, which the turret copy most likely inherits: all turrets except artillery got it in 2.0.7, the mod's turret is a deep copy of the regular laser (`data-final-fixes.lua:101`), and no prototype property is documented to switch the GUI off. Prefer spitters over biters, or restrict fire to listed types with `ignore_unprioritised_targets` — but always by type, never by "slowed or not".
2. **One script lever, short of a rule:** `LuaEntity::shooting_target` is writable in 2.1.25 (this corrects an earlier assumption that it is read-only — only `nil` cannot be assigned), so "prefer not slowed" could be *emulated* by polling every turret every tick and overriding its target. No acquisition event exists to hang it on, and the docs say nothing about the override's constraints — it would need a throwaway prototype before anyone promises it works.

Left to the user:

1. **Look at the turret's GUI in game** — whether the placed slowing laser turret shows the vanilla priority list (the research only says it most likely does). And if the feature is ever wanted despite the "no" above, say so: the polling route would start as a prototype ticket.

## Comments
