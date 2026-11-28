# What vanilla values must the spec copy or derive from?

Type: research
Status: resolved
Blocked by: —

## Question

The spec states several things "as for the regular laser" and computes slow from max HP. It needs the exact 2.1.25 values and the right way to derive them:

1. The laser turret in 2.1.25: entity (health, range, cooldown, energy per shot, beam, damage), item, recipe (ingredients, crafting category) and technology (prerequisites, cost). Which of these the mod should copy from `data.raw` at data stage instead of hard-coding.
2. Enemy units in 2.1.25 and their max HP: biters, spitters, pentapods and demolishers (the head entity). These serve as worked examples in the spec.
3. Quality: the max-HP multiplier per quality for enemy units, the speed multiplier per quality, and the runtime API for reading a unit's max HP with its quality (`LuaEntity` / `LuaEntityPrototype`).
4. Demolisher resistances to laser damage, confirming that a zero-damage case exists even without changing the damage share.

## Answer

Answered from the local 2.1.25 data and the 2.1.25 API docs, with one thing missing for almost every part. Research was stopped early on request. Full detail, line numbers and a "Not verified" list: [research/vanilla-reference-values.md](../research/vanilla-reference-values.md). Data paths below are relative to the game's `data` directory.

### 1. The regular laser

- **Entity** (`base/prototypes/entity/turrets.lua:590-735`): `electric-turret`, max health 1000 (597), cooldown 40 ticks (693), range 24 (694), `damage_modifier = 2` (699), `ammo_category = "laser"` (700), 800 kJ per shot (703), beam `laser-beam`, `duration = 40` (710-712), buffer 801 kJ, input 9600 kW, drain 24 kW (613-620). Space Age later adds `heating_energy = "50kW"` (`space-age/base-data-updates.lua:128`).
- **Beam** (`base/prototypes/entity/beams.lua:3-27`): 10 laser damage per `damage_interval = 20`. It is shared with an equipment (`base/prototypes/equipment.lua:266`) and a robot (`base/prototypes/entity/flying-robots.lua:783`), so the mod needs its own copy.
- **Item** (`base/prototypes/item.lua:4620-4632`): subgroup `turret`, stack size 50, weight 40 kg.
- **Recipe** (`base/prototypes/recipe.lua:663-675`): 20 steel plate, 20 electronic circuit, 12 battery, 20 s, disabled until research. It sets no category.
- **Technology** (`base/prototypes/technology.lua:3466-3491`): prerequisites `laser` and `military-science-pack`; 150 of each of automation, logistic, military and chemical packs at 30 s.
- **What to copy** (recommendation, not a cited rule): deep copy the entity, item and recipe from `data.raw`; clone the beam under a new name and put the damage share and tint there; define the technology new with prerequisite `laser-turret`. Do the copying in `data-updates.lua`, or the Space Age heating value is missed.

### 2. Enemy units and max HP (normal quality)

| Group | Unit: max HP | Source |
|---|---|---|
| Biters | small 15, medium 75, big 375, behemoth 3000 | `base/prototypes/entity/enemies.lua:77, 305, 365, 425` |
| Spitters | small 10, medium 50, big 200, behemoth 1500 | same file, `485, 536, 592, 649` |
| Wrigglers | small 100, medium 200, big 400 | `space-age/prototypes/entity/enemies.lua:6440, 6466, 6492` |
| Strafers | medium 1400, big 2400 | same file, `6452, 6477` |
| Stompers | medium 8000, big 15000 | same file, `6460, 6485` |
| Demolisher heads | small 30 000, medium 100 000, big 300 000 | same file, `6500-6502`; head is `type = "segmented-unit"` (474) |

The medium biter's 75 HP, which pins the slow power, is confirmed. No biter or spitter resists laser.

### 3. Quality

- **Max-HP multiplier**: `1 + 0.3 × level`, the documented default of `QualityPrototype.default_multiplier` ([docs](https://lua-api.factorio.com/latest/prototypes/QualityPrototype.html#default_multiplier)). Levels are 1, 2, 3, 5 for uncommon, rare, epic, legendary (`quality/prototypes/quality.lua:6, 23, 42, 60`), so ×1.3, ×1.6, ×1.9, ×2.5. FFF-375 agrees.
- **Speed multiplier for enemy units**: none found. `QualityPrototype` has speed multipliers only for rolling stock, inserters, crafting machines, labs and modules. It does have a range multiplier, `min(1 + 0.1 × level, 3)`, which applies to turrets.
- **Runtime API**: `LuaEntity.max_health` ("Max health of this entity."), `LuaEntity.quality`, and `LuaEntityPrototype.get_max_health(quality?)` ([LuaEntity](https://lua-api.factorio.com/latest/classes/LuaEntity.html#max_health), [LuaEntityPrototype](https://lua-api.factorio.com/latest/classes/LuaEntityPrototype.html#get_max_health)). The documented call for max HP with quality is `entity.prototype.get_max_health(entity.quality)`.
- The quality mod is optional even with Space Age (`space-age/info.json:8`), so the mod must work with only `normal` quality.

### 4. Demolisher laser resistance

100 % on the head (`space-age/prototypes/entity/enemies.lua:345-348`) and on the body (378-381). The engine's formula is public only through the wiki, which says 100 % means immune ([Damage](https://wiki.factorio.com/Damage#Percentage_resistance)). So a zero-damage case exists at any damage share, including 100 %, but the exact zero was not confirmed against the game.

### Side finding for tickets 03, 09 and 10

The docs say stickers attach only to `UnitPrototype`, `CharacterPrototype`, `CarPrototype` and `SpiderVehiclePrototype` ([StickerPrototype](https://lua-api.factorio.com/latest/prototypes/StickerPrototype.html)). The demolisher head is a `segmented-unit`, a sibling of `unit`. The wiki agrees, saying demolishers are immune to the slowdown capsule. A sticker-delivered slow therefore probably cannot slow demolishers, which touches the decision "Any enemy unit is slowed". Not tested in game.

### Not verified

1. Whether `LuaEntity.max_health` already includes quality. The docs are silent; one in-game comparison in ticket 09 or 10 settles it.
2. What `get_max_health()` returns without a quality argument.
3. The engine damage formula and the exact zero at 100 % resistance.
4. The meaning of `damage_modifier` and the damage per shot (20 per damage interval and 40 per shot are arithmetic on the data, not a cited rule).
5. That laser damage research applies through `ammo_category = "laser"`.
6. The default crafting category of a recipe that sets none.
7. Whether small strafers and stompers exist, the pentapods' internal names, their laser resistances, and premature wrigglers.
8. The data lifecycle ordering behind "copy in data-updates".
9. In game, that higher quality gives units no speed bonus.
10. In game, that a demolisher rejects a sticker.
