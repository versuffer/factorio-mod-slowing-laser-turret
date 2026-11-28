# How does the control stage read a force's Laser Weapons Damage research?

Type: research
Status: claimed
Blocked by: —

## Question

The slow progression ties the slow power to the turret's force's laser damage bonus ([charting round 2](19-charting-round-2-decisions.md)). The mod's control stage needs that number when a hit lands, on 2.1.25, with and without Space Age:

- the exact call (`LuaForce::get_ammo_damage_modifier` is the candidate) — its parameters, its return value and whether it includes every researched effect for the `laser` ammo category, the infinite levels included;
- what it returns for each vanilla research state, against the per-level modifiers in the vanilla data;
- the alternative — counting the technology's levels through `LuaForce::technologies` — and what `LuaTechnology::level` means for the infinite `laser-weapons-damage-7`;
- whether the turret's own damage grows by the same number, so that the rule "+X% damage = +X% slow" is literally what the player sees.

Feeds [Revise the spec for round 2](21-revise-spec-round-2.md) and [Build 0.2.0: the rename, range 36 and slow progression](22-build-0-2-0.md).
