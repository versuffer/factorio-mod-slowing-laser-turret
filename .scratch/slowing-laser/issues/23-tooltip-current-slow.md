# Can the turret's tooltip show the current slow?

Type: research
Status: resolved
Blocked by: —

## Question

The user asked (translated): "Check whether the turret's tooltip can show the current slow in its Effect section when the mouse hovers over the turret."

The current slow is not a fixed number: the slow power rises with the force's Laser Weapons Damage research ([slow progression](19-charting-round-2-decisions.md), read via `get_ammo_damage_modifier("laser")`, [ticket 20](20-laser-damage-bonus-readout.md)), so the tooltip line must be able to change during a game.

## Answer

**Yes in principle.** Factorio 2.1 has two tooltip-field mechanisms: prototype-level `custom_tooltip_fields` (set in the data stage, therefore static — cannot follow research) and per-entity runtime fields via `LuaEntity::set_tooltip_field` (value updatable in place, added in 2.1.7 — a changing line is possible through this route, which means raising the mod's minimum to `base >= 2.1.7`). Every detail, with sources: [tooltip-fields.md](../research/tooltip-fields.md).

Left to the user:

1. **Whether they want the feature at all** — the research only establishes that it is possible.
2. **Where the line shows up in game** — the documentation does not say which tooltip section the fields land in (the "Effect" section is not confirmed) or what the line looks like; that needs a look at a test turret in game. Also unverified in game: whether runtime fields survive a save/load.

## Later

Built in 0.3.0 ([the build ticket](25-build-0-3-0.md)). In game the line shows in the tooltip's status block, right under the status line "Working" — not in the "Effect" section the question asked about (the user's screenshot, 28.11.2026). The user chose the coefficient form (`Slow <slow power> / max HP`) over the proposed per-target percentage for a big biter.

## Comments
