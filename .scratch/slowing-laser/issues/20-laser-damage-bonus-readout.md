# How does the control stage read a force's Laser Weapons Damage research?

Type: research
Status: resolved
Blocked by: —

## Question

The slow progression ties the slow power to the turret's force's laser damage bonus ([charting round 2](19-charting-round-2-decisions.md)). The mod's control stage needs that number when a hit lands, on 2.1.25, with and without Space Age:

- the exact call (`LuaForce::get_ammo_damage_modifier` is the candidate) — its parameters, its return value and whether it includes every researched effect for the `laser` ammo category, the infinite levels included;
- what it returns for each vanilla research state, against the per-level modifiers in the vanilla data;
- the alternative — counting the technology's levels through `LuaForce::technologies` — and what `LuaTechnology::level` means for the infinite `laser-weapons-damage-7`;
- whether the turret's own damage grows by the same number, so that the rule "+X% damage = +X% slow" is literally what the player sees.

## Answer

**API 2.1.25** (`doc-html/runtime-api.json`): `LuaForce::get_ammo_damage_modifier(ammo: string) -> double` — the parameter is an ammo category, there is no tier parameter. Also on `LuaTechnology`: `level` is read/write ("For level-based technology writing to this is the same as researching the technology to the previous level") and `researched` is read/write. The events `on_research_finished` and `on_forces_merged` exist, but the mod needs neither.

**Vanilla data 2.1.25** (`base/prototypes/technology.lua:972-1190`): the `laser` ammo-damage modifier per level is 0.2, 0.2, 0.3, 0.4, 0.5, 0.7, 0.7 for `laser-weapons-damage-1…7`; the 7th is `max_level = "infinite"` with `count_formula = "2^(L-7)*1000"`. Without Space Age the levels 5–7 also carry `beam` and `electric` effects, which Space Age removes (`space-age/base-data-updates.lua:475-501`) — for the `laser` category itself the two states are identical.

**Measured headlessly** by `scenarios/mechanics-test` (`tests/run-base-mechanics-test.log`, `tests/run-sa-mechanics-test.log`; identical with and without Space Age): `game.forces.player.get_ammo_damage_modifier("laser")` reads 0.2 after level 1 is set researched by script, 1.1 after levels 1–4, 2.3 after levels 1–6, and 5.1 after the six finite levels plus `laser-weapons-damage-7.level = 11` — vanilla's cumulative numbers, already on the same tick. The infinite technology reads `level` 7 and `researched` false before any research; writing `level = 10` credited three completions (bonus 4.4 = 2.3 + 3 × 0.7) and `level = 11` four (5.1): the property counts 7 + completions, and a written N gives N − 7 completions. The turret's own damage per hit follows the same number — 2.0, 2.4, 4.2, 6.6, 12.2 at the 10% damage share — so the rule "+X% damage = +X% slow" is literally what the player sees. The mod's slow followed its rule for every bonus measured, including the unintended 4.4 (a behemoth got 34%: 187.5 × 5.4 / 3000 = 33.75).

**Chosen**: `turret.force.get_ammo_damage_modifier("laser")` read at every hit — one call, no cache, no events; effects other mods add to the laser ammo-damage modifier are included automatically. Counting levels through `force.technologies` was rejected: it needs the infinite-level arithmetic above and sees nothing but vanilla's effects.

**Also measured**: `LuaEntityPrototype::turret_range` (uint32, on turret subclasses) and `attack_parameters` are readable at runtime — the load test reads 36 for `turret_range`, `attack_parameters.range` and the beam delivery's `max_length`.

Feeds [Revise the spec for round 2](21-revise-spec-round-2.md) and [Build 0.2.0: the rename, range 36 and slow progression](22-build-0-2-0.md).
