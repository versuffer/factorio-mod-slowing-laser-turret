# Vanilla reference values (Factorio 2.1.25)

Research for [ticket 06](../issues/06-vanilla-reference-values.md). Status: **partial** — research was cut short on request; the "Not verified" section lists exactly what is missing.

Paths like `base/prototypes/...` are relative to the local game data: `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data`. "Docs" means the Lua API reference, Version 2.1.25, at `https://lua-api.factorio.com/latest/`. "Changelog" is the shipped `changelog.txt` in the data directory. The wiki and FFF are marked as secondary / first-party commentary.

## 1. The regular laser in 2.1.25

### Entity `laser-turret` — `base/prototypes/entity/turrets.lua:590-735`

| Property | Value | Line |
|---|---|---|
| type / name | `electric-turret` / `"laser-turret"` | 591-592 |
| flags | `{"placeable-player", "placeable-enemy", "player-creation"}` | 594 |
| minable | `{mining_time = 0.5, result = "laser-turret"}` | 595 |
| fast_replaceable_group | `"laser-turret"` | 596 |
| max_health | 1000 | 597 |
| circuit_connector / circuit_wire_max_distance | `circuit_connector_definitions["laser-turret"]` / `default_circuit_wire_max_distance` | 602-603 |
| corpse / dying_explosion | `"laser-turret-remnants"` / `"laser-turret-explosion"` | 610-611 |
| energy_source | `type = "electric"`, `buffer_capacity = "801kJ"`, `input_flow_limit = "9600kW"`, `drain = "24kW"`, `usage_priority = "primary-input"` | 613-620 |
| attack_parameters.type | `"beam"` | 692 |
| attack_parameters.cooldown | 40 (ticks; 60/40 = 1.5 shots per second) | 693 |
| attack_parameters.range | 24 | 694 |
| attack_parameters.range_mode | `"center-to-bounding-box"` | 696 |
| attack_parameters.damage_modifier | 2 | 699 |
| attack_parameters.ammo_category | `"laser"` | 700 |
| ammo_type.energy_consumption | `"800kJ"` (energy per shot) | 703 |
| delivery | `type = "beam"`, `beam = "laser-beam"`, `max_length = 24`, `duration = 40` | 709-712 |
| call_for_help_radius | 40 | 719 |

The circuit connector definition lives at `core/lualib/circuit-connector-generated-definitions.lua:920`.

Space Age changes this entity after the data stage: `space-age/base-data-updates.lua:128` sets `data.raw["electric-turret"]["laser-turret"].heating_energy = "50kW"`.

### Beam `laser-beam` — `base/prototypes/entity/beams.lua`

Defined by `make_laser_beam(sound)` (line 3): `type = "beam"` (6), `hidden = true` (8), `width = 0.5` (9), `damage_interval = 20` (10), `action_triggered_automatically = false` (12), and a damage target effect `{ amount = 10, type = "laser"}` (22-23). Named `"laser-beam"` when built with sound (181); vanilla extends `make_laser_beam(true)` (188-192).

`laser-beam` is shared: besides the turret it is used by an equipment (`base/prototypes/equipment.lua:266`) and a combat robot (`base/prototypes/entity/flying-robots.lua:783`). The mod must therefore clone the beam under its own name rather than edit `laser-beam` itself.

### Item — `base/prototypes/item.lua:4620-4632`

`type = "item"`, `name = "laser-turret"` (4621-4622), icon `__base__/graphics/icons/laser-turret.png` (4623), `subgroup = "turret"` (4624), `order = "b[turret]-b[laser-turret]"` (4625), `place_result = "laser-turret"` (4629), `stack_size = 50` (4630), `weight = 40*kg` (4631). The vanilla item is also an ingredient at `base/prototypes/recipe.lua:606` (5×) and `:619` (10×).

### Recipe — `base/prototypes/recipe.lua:663-675`

`name = "laser-turret"` (665), `enabled = false` (666), `energy_required = 20` (667), ingredients `steel-plate` 20, `electronic-circuit` 20, `battery` 12 (670-672), result `laser-turret` ×1 (674). The definition sets **no** `category` and **no** `allow_quality`. Docs: `allow_quality` defaults to `true` and `energy_required` to 0.5 ([RecipePrototype](https://lua-api.factorio.com/latest/prototypes/RecipePrototype.html)). The default value of `category` was not confirmed (see Not verified).

### Technology — `base/prototypes/technology.lua:3466-3491`

`name = "laser-turret"` (3468); effect: unlock recipe `laser-turret` (3471-3477); `prerequisites = {"laser", "military-science-pack"}` (3478); unit: `count = 150` (3481), ingredients 1× automation, logistic, military, chemical science pack (3484-3487), `time = 30` (3489). So the vanilla cost is 150 of each of four packs, 30 s each.

Its prerequisite `laser` (3321-3338): `prerequisites = {"battery", "chemical-science-pack"}` (3326), count 100 (3329), time 30 (3336). Two later technologies list `laser-turret` as a prerequisite (4414, 4439).

### What to copy from `data.raw` instead of hard-coding (recommendation)

This is analysis built on the facts above, not a cited rule.

- **Copy by deep copy, then rename and re-point:** the entity (`data.raw["electric-turret"]["laser-turret"]`), the item (`data.raw.item["laser-turret"]`) and the recipe (`data.raw.recipe["laser-turret"]`). Everything the decision calls "same as the regular laser" (energy source, drain, range, cooldown, hull, circuits, ingredients, craft time) then follows vanilla automatically, including any change another mod or Space Age makes.
- **Own beam prototype:** deep copy `data.raw.beam["laser-beam"]`, rename, apply the tint (ticket 07) and the damage share there, because the vanilla beam is shared with two other users. The share is a startup setting, which is readable at the data stage.
- **Technology:** define it new, with `prerequisites = {"laser-turret"}` (the decided "own technology after the laser turret") and the decided 500-of-each cost; the vanilla tech is the model for icon, effect and unit shape.
- **Watch the stage:** Space Age adds `heating_energy` in its *data-updates*. A copy made in the mod's `data.lua` would not contain it. Either do the copying in `data-updates.lua` or re-read `heating_energy` there. The exact ordering rules of the data lifecycle were not re-read from the docs in this session (see Not verified).

## 2. Enemy units and their max HP (normal quality)

### Biters and spitters — `base/prototypes/entity/enemies.lua`

| Unit | max_health | Line | movement_speed | Line |
|---|---|---|---|---|
| small-biter | 15 | 77 | 0.2 | 101 |
| medium-biter | 75 | 305 | 0.24 | 344 |
| big-biter | 375 | 365 | 0.23 | 404 |
| behemoth-biter | 3000 | 425 | 0.3 | 465 |
| small-spitter | 10 | 485 | 0.185 | 516 |
| medium-spitter | 50 | 536 | 0.165 | 572 |
| big-spitter | 200 | 592 | 0.15 | 629 |
| behemoth-spitter | 1500 | 649 | 0.15 | 686 |

All eight are `type = "unit"`. None has a laser resistance: their `resistances` tables (81, 309-320, 369-380, 428-440, 490, 541-547, 597-603, 654-660) list only physical and explosion. The 75 HP of the medium biter that pins the slow power is confirmed (line 305).

### Pentapods — `space-age/prototypes/entity/enemies.lua`

Health is the third argument of each constructor and is assigned as `max_health = health`: `make_stomper` (signature 2997, assignment 3479), `make_strafer` (4591, 4985), `make_wriggler` (5462, 5547).

| Call | Health | Line |
|---|---|---|
| `make_wriggler("small-", 0.6, 100, ...)` | 100 | 6440 |
| `make_strafer("medium-", 1.2, 1400, ...)` | 1400 | 6452 |
| `make_stomper("medium-", 1.2, 8000, ...)` | 8000 | 6460 |
| `make_wriggler("medium-", 0.8, 200, ...)` | 200 | 6466 |
| `make_strafer("big-", 1.6, 2400, ...)` | 2400 | 6477 |
| `make_stomper("big-", 1.6, 15000, ...)` | 15000 | 6485 |
| `make_wriggler("big-", 1.0, 400, ...)` | 400 | 6492 |

These match the wiki's tables (100 / 200 / 400; 1400 / 2400; 8000 / 15000), [Enemies](https://wiki.factorio.com/Enemies) (secondary). The lines above 6440 were not read, so whether small strafers and stompers exist is unconfirmed (the wiki mentions "small strafer or stomper"). The internal entity names were not read from the data. Each pentapod family has a laser resistance entry (3029, 4618, 5555) whose values were not read.

### Demolishers (head entity) — `space-age/prototypes/entity/enemies.lua`

The head is made by `make_demolisher_head` (468): `name = base_name` (473), **`type = "segmented-unit"`** (474), `max_health = health` (477), `resistances = demolisher_resistances` (482), `healing_per_tick = regen` (484). Calls (6500-6502):

| Head | max_health | regen (per tick) | Line |
|---|---|---|---|
| small-demolisher | 30 000 | 40 | 6500 |
| medium-demolisher | 100 000 | 130 | 6501 |
| big-demolisher | 300 000 | 400 | 6502 |

Spawners are not enemy units, and their health is different in kind: it grows with evolution up to 10× (changelog line 4426; `spawner_evolution_factor_health_modifier = 10` at `core/prototypes/utility-constants.lua:348`).

## 3. Quality

### Max-HP multiplier per level

- The data stage defines only the **levels**: uncommon 1 (`quality/prototypes/quality.lua:6`), rare 2 (23), epic 3 (42), legendary 5 (60). The file (73 lines, read in full) sets no `default_multiplier`. No per-level health constant exists anywhere in the Lua data.
- The multiplier is documented on the prototype: `default_multiplier`, **Default: `1 + 0.3 * level`** ([QualityPrototype](https://lua-api.factorio.com/latest/prototypes/QualityPrototype.html#default_multiplier)). Derived: uncommon ×1.3, rare ×1.6, epic ×1.9, legendary ×2.5.
- Corroboration: FFF-375 lists Uncommon +30 %, Rare +60 %, Epic +90 %, Legendary +150 % and states "All higher quality entities have more health" ([FFF-375](https://factorio.com/blog/post/fff-375), first-party). The shipped tip text says "Each entity has higher health with higher quality" (`quality/locale/en/quality.cfg:39`). The wiki's laser turret health 1000 / 1300 / 1600 / 1900 / … by quality ([Laser turret](https://wiki.factorio.com/Laser_turret), secondary) equals the prototype's 1000 (turrets.lua:597) times that multiplier.
- Units are built to carry quality: both `UnitPrototype` and `SegmentedUnitPrototype` define `quality_indicator_scale` and `quality_indicator_shift` ([UnitPrototype](https://lua-api.factorio.com/latest/prototypes/UnitPrototype.html)).

### Speed multiplier per level for enemy units

**None found.** The documented `QualityPrototype` properties contain speed multipliers only for rolling stock (`1 + 0.01 * level`), inserters, crafting machines, labs and modules; there is no unit movement multiplier. The list of speed-related defaults read from the docs: `rolling_stock_max_speed_multiplier`, `inserter_speed_multiplier`, `crafting_machine_speed_multiplier`, `lab_research_speed_multiplier`, `module_speed_multiplier`. FFF-375's list of type bonuses names none for units. `UnitPrototype.movement_speed` is documented as "in tiles per tick" with no quality note.

One related effect does apply to the turret: `range_multiplier`, default `min(1 + 0.1 * level, 3)`, "Affects the range of attack parameters, e.g. those used by combat robots, units, guns and turrets" ([QualityPrototype](https://lua-api.factorio.com/latest/prototypes/QualityPrototype.html#range_multiplier)). A cloned turret inherits the regular laser's +10 % range per level. That touches range only, not slow.

### Runtime API for a unit's max HP with its quality

| Member | Docs say | Source |
|---|---|---|
| `LuaEntity.max_health` (read) | "Max health of this entity." | [LuaEntity](https://lua-api.factorio.com/latest/classes/LuaEntity.html#max_health) |
| `LuaEntity.quality` (read) | "The quality of this entity. Not all entities support quality and will give the "normal" quality back if they don't." | [LuaEntity](https://lua-api.factorio.com/latest/classes/LuaEntity.html#quality) |
| `LuaEntityPrototype.get_max_health(quality?)` | "Max health of this entity. Will be 0 if this is not an entity with health." Parameter `quality :: QualityID?` | [LuaEntityPrototype](https://lua-api.factorio.com/latest/classes/LuaEntityPrototype.html#get_max_health) |
| `LuaQualityPrototype.level` | "Level basically specifies the stat-increasing value of this quality level." | [LuaQualityPrototype](https://lua-api.factorio.com/latest/classes/LuaQualityPrototype.html#level) |
| `LuaEntityPrototype.resistances` | "dictionary[string → Resistance] … indexed by damage type names … Can only be used if this is EntityWithHealth" | [LuaEntityPrototype](https://lua-api.factorio.com/latest/classes/LuaEntityPrototype.html#resistances) |

History (changelog): `LuaEntityPrototype::max_health` was removed and `get_max_health(quality?)` plus `LuaEntity::max_health` added in 2.0.7 (line 4989); `LuaEntity::max_health` was fixed in 2.0.15 "for entities with health affected by evolution factor" (line 3860) — i.e. it returns a runtime value, not the raw prototype number. Whether it already includes quality is **not stated** in the docs (see Not verified).

The safe, documented call is `entity.prototype.get_max_health(entity.quality)`, with `entity.max_health` as the cheaper candidate once it is checked against it in game.

### Where enemy quality comes from, and when quality exists at all

- The quality mod is optional even with Space Age: `"dependencies": ["base >= 2.1.0", "elevated-rails >= 2.1.0", "+ quality >= 2.1.0", "recycler >= 2.1.0"]` (`space-age/info.json:8`); changelog 2.1.7 made it a recommendation. The mod must run with only the `normal` quality in existence.
- In vanilla, quality enemies come from quality eggs and from reverted captive spawners: "Quality biters are spawned by quality eggs" ([Biter egg](https://wiki.factorio.com/Biter_egg)), and a reverted spawner "will spawn biters of the same quality" ([Captive biter spawner](https://wiki.factorio.com/Captive_biter_spawner)) — both wiki (secondary). Changelog 2.0.19: the captive biter spawner "inherit[s] quality from the wild spawner" (line 3616).
- `QualityPrototype.level`: "Requires Space Age to use level greater than 0" ([QualityPrototype](https://lua-api.factorio.com/latest/prototypes/QualityPrototype.html#level)).

## 4. Demolisher resistance to laser damage

`demolisher_resistances` (head), `space-age/prototypes/entity/enemies.lua:331-362`, and `demolisher_body_resistances`, 363-395:

| Damage type | Head | Body |
|---|---|---|
| **laser** | **100 %** (345-348) | **100 %** (378-381) |
| fire | 100 % | 100 % |
| impact | 100 % | 100 % |
| explosion | 60 % | 99 % |
| physical | 50 % | 5 / 50 % |
| poison | 10 % | 50 % |
| electric | 20 / 20 % | 20 / 20 % |

The same table is on the wiki ([Enemies § Demolishers](https://wiki.factorio.com/Enemies#Demolishers)), and the wiki's laser turret page says demolishers "have 100% laser resistance".

That 100 % means zero damage rests on the engine's damage formula, which is closed-source and is documented only on the wiki: `F = M × (1 − P)`, "If the value is 100%, the entity is immune to the damage. This is the only way to have an entity immune to a type of damage" ([Damage § Percentage resistance](https://wiki.factorio.com/Damage#Percentage_resistance), secondary). So the zero-damage case exists **at any damage share**, including 100 %, but the exact zero was not confirmed against the game. No enemy unit in the data has a `decrease` against laser, and the wiki states flat reduction alone cannot reach zero.

## Side findings for other tickets

- **Stickers cannot attach to demolishers, by the docs.** `StickerPrototype`: "Entity that sticks to another entity, and damages/slows it. Stickers can only be attached to UnitPrototype, CharacterPrototype, CarPrototype and SpiderVehiclePrototype." ([StickerPrototype](https://lua-api.factorio.com/latest/prototypes/StickerPrototype.html)). The demolisher head is a `segmented-unit` (enemies.lua:474), which "Inherits from SegmentPrototype « EntityWithOwnerPrototype…" — a sibling of `unit`, not a descendant ([SegmentedUnitPrototype](https://lua-api.factorio.com/latest/prototypes/SegmentedUnitPrototype.html)). The wiki agrees: demolishers are "completely immune to the slowdown capsule's effect" ([Enemies § Demolishers](https://wiki.factorio.com/Enemies#Demolishers)). This bears on the decision "Any enemy unit is slowed" and on tickets 03, 09 and 10; not tested in game.
- Vanilla stickers for reference: `slowdown-sticker`, `duration_in_ticks = 30 * 60`, `target_movement_modifier = 0.25` (`base/prototypes/entity/entities.lua:8348-8366`); `tesla-turret-slow`, 120 ticks, 0.5, and `tesla-turret-stun`, 30 ticks, 0.05 (`space-age/prototypes/entity/turrets.lua:777-794`).
- The forum bug report behind changelog line 3860 (`forums.factorio.com/118626`) could not be opened (403), so the "evolution factor" case is known only from the changelog wording.

## Not verified

1. Whether `LuaEntity.max_health` already includes the quality multiplier (docs are silent). Needs an in-game comparison with `prototype.get_max_health(quality)` — ticket 09 or 10 can do it in one console line.
2. What `get_max_health()` returns when `quality` is omitted, and whether a `LuaQualityPrototype` is accepted where the docs say `QualityID` (passing `entity.quality.name` avoids the question).
3. The engine damage formula and the exact zero against a 100 % laser resistance (wiki only); also whether hit events fire at zero damage (ticket 04's subject).
4. The semantics of `attack_parameters.damage_modifier` (2) and how `damage_interval` / `duration` / `cooldown` combine into damage per shot; the derived figures (20 per damage interval, 40 per shot, 1.5 shots/s) are arithmetic on the data, not a cited rule.
5. That laser damage research applies through `ammo_category = "laser"` (the technology effects were not read).
6. The default crafting category of a recipe that sets none.
7. Whether small strafers and stompers exist, the internal names of the pentapod entities, their laser resistance values, and premature wrigglers (`max_health = health/10`, line 3848, context not read).
8. The data lifecycle ordering (data → data-updates → data-final-fixes, and mod order within a stage) behind the "copy in data-updates" recommendation.
9. In game, that no movement speed bonus applies to units of higher quality (all primary sources are silent, which is evidence of absence, not a test).
10. That a demolisher really rejects a `create-sticker` effect (docs and wiki only).
