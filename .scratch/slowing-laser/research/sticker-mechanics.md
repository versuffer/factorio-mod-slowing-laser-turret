# Research: How do stickers apply, stack and expire on units in 2.1?

Ticket: [issues/03-sticker-mechanics.md](../issues/03-sticker-mechanics.md) · Date: 2026-11-28 · Game: Factorio 2.1.25 (Steam, mac-arm64)

Status: **partly verified.** The API surface (what a script can call, read and write) is verified against the 2.1.25 API docs and the local game data. The engine *behaviour* behind that surface (stacking rule, effect of re-attaching, what `speed` writes override) is documented nowhere I could reach and must be measured by the prototype ticket [09](../issues/09-sticker-stacking-prototype.md). The "Not verified" section at the end lists every open point.

## Sources and how to read the citations

- **API docs** — `https://lua-api.factorio.com/latest/` (pages state "Version 2.1.25"). Cited as `Page.html#anchor`.
- **Game data** — `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data/`. Paths are relative to it, with line numbers: `base/prototypes/entity/entities.lua:8350`.
- **Changelog** — `data/changelog.txt`, line number plus the version heading it sits under.
- **Wiki** — secondary; used only to cross-check data values.
- **Forum** — `forums.factorio.com` answers HTTP 403 (Cloudflare) to every reader available on this machine, including the in-app browser. Only search-engine snippets of forum threads were seen; they are quoted as *unverified*.

## 1. Sticker runtime API

### 1.1 There is no `LuaSticker` class and no sticker methods on `LuaEntity` (verified)

- `classes/LuaSticker.html` does not exist (HTTP 404). `index-runtime.html` contains no "sticker" text at all; its class list goes `…LuaStyle, LuaSurface, LuaSurfacePropertyPrototype…`.
- A sticker is an ordinary `LuaEntity` of type `sticker`. `LuaEntity::stickers :: Read array[LuaEntity]?` — "The sticker entities attached to this entity, if any." (`classes/LuaEntity.html#stickers`).
- The complete member list of `classes/LuaEntity.html` has **no** `add_sticker`, `remove_sticker`, `get_sticker` or `refresh_sticker`. The only sticker-related members are listed in 1.2.

### 1.2 The sticker-related `LuaEntity` members (verified)

| Member | Access | Doc text | Anchor |
|---|---|---|---|
| `stickers` | R | "The sticker entities attached to this entity, if any." | `classes/LuaEntity.html#stickers` |
| `sticked_to` | R | "The entity this sticker is sticked to. Can only be used if this is Sticker" | `classes/LuaEntity.html#sticked_to` |
| `time_to_live` | R/W `uint64` | "The ticks left before a combat robot, highlight box, smoke, or sticker entity is destroyed. Can only be used if this is CombatRobot or HighlightBox or Smoke or Sticker" | `classes/LuaEntity.html#time_to_live` |
| `sticker_vehicle_modifiers` | R table | "The vehicle modifiers applied to this entity through the attached stickers." Fields: `speed_modifier`, `speed_max`, `friction_modifier` | `classes/LuaEntity.html#sticker_vehicle_modifiers` |
| `speed` | R/W `float` | "The current speed if this is a car, rolling stock, projectile or spidertron, or the maximum speed if this is a unit. The speed is in tiles per tick. nil if this is not a car, rolling stock, unit, projectile or spidertron. Only the speed of units, cars, and projectiles are writable." | `classes/LuaEntity.html#speed` |
| `effective_speed` | R `float` | "The current speed of this unit in tiles per tick, taking into account any walking speed modifier given by the tile the unit is standing on. nil if this is not a unit. Can only be used if this is Unit" | `classes/LuaEntity.html#effective_speed` |
| `destroy()` | method | "Destroys the entity. … Returns false if the entity was valid and destruction failed, true in all other cases." | `classes/LuaEntity.html#destroy` |
| `can_be_destroyed()` | method | "Whether the entity can be destroyed" | `classes/LuaEntity.html#can_be_destroyed` |

Notes:

- `LuaEntityPrototype` exposes a sticker's modifier values read-only: `sticker_movement_modifiers` (`target_movement_modifier_from`, `target_movement_modifier_to`, `target_movement_max_from`, `target_movement_max_to`) and `sticker_vehicle_modifiers`, both "Can only be used if this is Sticker" (`classes/LuaEntityPrototype.html#sticker_movement_modifiers`, `#sticker_vehicle_modifiers`). There is no per-entity write, so **a sticker's strength is fixed by its prototype**; a script cannot change one sticker's modifier at runtime.
- No aggregated "current movement modifier" is readable for units. `sticker_vehicle_modifiers` covers vehicles only; `character_running_speed` covers characters ("including effects from exoskeletons, tiles, stickers and shooting").
- The changelog dates these: `LuaEntity::stickers` added in 0.15.0 (`changelog.txt:14289`), `time_to_live` read/write for stickers in 1.1.4 (`changelog.txt:7072`), `sticker_vehicle_modifiers` in 1.1.93 (`changelog.txt:5298`).

### 1.3 How a script attaches a sticker (partly verified)

The only runtime entry point the docs offer is `LuaSurface::create_entity` (`classes/LuaSurface.html#create_entity`):

- `name` — "The entity prototype name to create."
- `target` — "Entity with health for the new entity to target."
- `source` — "Source entity. Used for beams, projectiles, and highlight-boxes."
- `cause` — "… Used for beams, projectiles, **stickers**, etc. so that the damage receiver can know which entity or force to retaliate against. Defaults to the value of source." (argument added in 2.0.7, `changelog.txt:4797`)
- `quality` — "Quality of the entity to be created. Defaults to normal."
- Returns "The created entity or nil if the creation failed."

What is **not** documented: the page's per-type list ("Other attributes may be specified depending on the type of entity") has no `sticker` entry, no vanilla Lua script creates a sticker, and the docs never say in words that a sticker can be created this way. The mention in the `cause` text is the only doc evidence. An unverified search snippet of the forum thread "Giving a sticker to a character" (`forums.factorio.com/viewtopic.php?p=442192`) shows the call shape:

```lua
/c game.player.surface.create_entity{name = "slowdown-sticker", position = game.player.position, force = "enemy", target = game.player.character}
```

There is **no** `create_trigger_effect` method: `classes/LuaSurface.html` has no such member (its create methods are `create_entity`, `create_segmented_unit`, `create_territory`, `create_trivial_smoke`, `create_particle`, `create_unit_group`, `create_decoratives`, `create_entities_from_blueprint_string`, `create_global_electric_network`). A script therefore cannot fire a `create-sticker` trigger effect by name; it can only create the entity, or let a trigger (beam action, projectile) do it.

### 1.4 How a trigger attaches one (verified, data)

`create-sticker` (`types/CreateStickerTriggerEffectItem.html#sticker`, `#trigger_created_entity`): fields `sticker :: EntityID` — "Name of a StickerPrototype that should be created." — and `trigger_created_entity` (optional, default `false`): "If true, on_trigger_created_entity will be triggered when the sticker is created." With that flag set, the script receives `on_trigger_created_entity` with `entity :: LuaEntity` and `source :: LuaEntity?` (`events.html#on_trigger_created_entity`). `entity.sticked_to` then names the slowed unit.

The Tesla turret, the model for this mod, re-creates its stickers on every damage tick of the beam:

- `space-age/prototypes/entity/beams.lua:255` `damage_interval = 20`, `:258` `action_triggered_automatically = false`, `:275-282` two `create-sticker` effects (`tesla-turret-stun`, `tesla-turret-slow`) in the same `target_effects` list; the chain beam repeats this at `:308-336`.
- The slow sticker lasts 120 ticks (`space-age/prototypes/entity/turrets.lua:791`), so under sustained fire the engine is handed the same sticker type every 20 ticks while up to five earlier copies are still inside their nominal lifetime. Whatever the engine does in that situation, vanilla already relies on it. (`make_tesla_beam` starts at `beams.lua:247`.)

### 1.5 Replace, refresh, remove (API verified; behaviour not)

- **Refresh**: write `sticker.time_to_live = N` (`classes/LuaEntity.html#time_to_live`, R/W for stickers). Find the sticker through `unit.stickers` and match on the sticker's prototype name.
- **Remove**: `sticker.destroy()` (`classes/LuaEntity.html#destroy`).
- **Replace**: no dedicated call. Either destroy + create, or create and let the engine decide (see Not verified §A2).

### 1.6 Same sticker type attached twice (NOT verified)

No doc, changelog line or datum states whether the second copy replaces the first, stacks with it, or is dropped. Related facts:

- 0.13.0 changelog: "Multiple stickers (i.e. slowdown capsule + fire) can be applied to a unit entity." (`changelog.txt:15834`) — different sticker types coexist.
- `StickerPrototype::stickers_per_square_meter :: float, optional, Default: 15` (`prototypes/StickerPrototype.html#stickers_per_square_meter`) has no description in the docs. Its name suggests a per-area limit on stickers of one prototype on one target, which would only make sense if same-type stickers can coexist. This is an inference from the property name, not a documented rule.
- 0.17.29: "Fixed that sticker duration could be 0." (`changelog.txt:10098`).

## 2. Several sticker types at once; how modifiers combine

- **Several types at once: yes.** `changelog.txt:15834` (0.13.0, quoted above); `unit.stickers` is an array (`classes/LuaEntity.html#stickers`). The Tesla beam applies two different stickers in one hit (`space-age/prototypes/entity/beams.lua:275-282`).
- **How several `target_movement_modifier` values combine: NOT verified.** Multiplied, added or strongest-wins — no source says. `changelog.txt:15825` (0.13.0) is the only changelog remark on the modifier's meaning and is ambiguous: "Changed StickerPrototype::magnitude to StickerPrototype::target_movement_modifier. Speed of a Unit is not multiplied by value of target_movement_modifier."
- What one modifier does to one unit is clear from data + wiki: `target_movement_modifier` — "Less than 1 to reduce movement speed, more than 1 to increase it." (`prototypes/StickerPrototype.html#target_movement_modifier`); `slowdown-sticker` has `0.25` (`base/prototypes/entity/entities.lua:8365`) and the wiki says the slowdown capsule "reduces movement speed by 75% for 30 seconds" (`https://wiki.factorio.com/Slowdown_capsule`), matching `duration_in_ticks = 30 * 60` (`entities.lua:8364`). So a single sticker is a multiplier on the unit's speed.

## 3. Composition with the unit's own speed; quality; writing `LuaEntity::speed`

### 3.1 Composition (not verified)

The docs give no formula. The unit's base is `UnitPrototype::movement_speed` — "Movement speed of this unit in the world, in tiles per tick." (`prototypes/UnitPrototype.html#movement_speed`) — with `affected_by_tiles` "Whether this unit is affected by tile walking speed modifiers." (`prototypes/UnitPrototype.html#affected_by_tiles`). `LuaEntity::speed` on a unit is "the maximum speed"; `effective_speed` is "taking into account any walking speed modifier given by the tile the unit is standing on" — it names tiles only, not stickers (`classes/LuaEntity.html#effective_speed`). Whether `effective_speed` reflects a sticker must be measured.

### 3.2 Quality speed bonus of enemy units (not found in any source)

- No quality-aware speed getter exists for units: `LuaEntityPrototype::speed` — "The default speed of this flying robot, or unit." — takes no argument (`classes/LuaEntityPrototype.html#speed`), while `get_max_health(quality?)` does (`#get_max_health`) and `get_max_speed(quality?)` is "only … RollingStock" (`#get_max_speed`).
- `quality/prototypes/quality.lua:1-73` defines no unit-speed multiplier; its multipliers are beacon power usage, mining drill drain, science pack drain, cargo wagon inventory, locomotive power and rolling-stock max speed.
- The wiki's list of quality effects has "+30% health" and no unit speed; it lists unit speeds as one value per size (`https://wiki.factorio.com/Quality`, `https://wiki.factorio.com/Biter`).
- The only documented quality effect on a sticker is duration: `LuaEntityPrototype::get_duration(quality?) → uint32?` — "Can only be used if this is Sticker" (`classes/LuaEntityPrototype.html#get_duration`; added in 2.1.7, `changelog.txt:1074`). The multiplier and the quality a trigger-created sticker gets are not documented. `create_entity` defaults the new entity to `normal` quality.

Conclusion: the ticket's "quality speed bonus of enemy units" is not supported by any source I could reach; quality's documented effect on enemy units is max health. Measure `LuaEntity::speed` for two qualities of one unit in the prototype.

### 3.3 Is writing `LuaEntity::speed` a viable alternative? (API verified; effect not)

- Writable for units ("Only the speed of units, cars, and projectiles are writable.", `classes/LuaEntity.html#speed`); the doc says it is "the maximum speed if this is a unit".
- Not documented: whether the write changes movement; what base value it overwrites and whether that base includes quality; whether a sticker multiplies the written value; what restores the original (no "default speed" is readable per entity — only `LuaEntityPrototype::speed`, the prototype default).
- For demolishers the write exists but is documented as temporary: see 4.3.

## 4. Which enemy kinds can take a sticker

`prototypes/StickerPrototype.html` (page lead): "Entity that sticks to another entity, and damages/slows it. **Stickers can only be attached to UnitPrototype, CharacterPrototype, CarPrototype and SpiderVehiclePrototype.**"

| Enemy | Entity type | Source | Can take a sticker? |
|---|---|---|---|
| biters, spitters | `unit` | `base/prototypes/entity/enemies.lua` (each has a `sticker_box`, e.g. `:326`) | yes, by the doc rule |
| wrigglers | `unit` | `space-age/prototypes/entity/enemies.lua:5521-5522` (`name = prefix .. "wriggler-pentapod-premature"`), `sticker_box` at `:5528` | yes, by the doc rule |
| stompers | **`spider-unit`** | `space-age/prototypes/entity/enemies.lua:3470-3471`, `sticker_box` at `:3474` | **not verified** — `SpiderUnitPrototype` "Inherits from EntityWithOwnerPrototype « EntityWithHealthPrototype « EntityPrototype", not from `UnitPrototype` (`prototypes/SpiderUnitPrototype.html`); the doc list omits it, yet vanilla gives it a `sticker_box` |
| strafers | **`spider-unit`** | `space-age/prototypes/entity/enemies.lua:4977`, `sticker_box` at `:4981` | same as stompers |
| demolishers | **`segmented-unit`** (head) + `segment` (body) | `space-age/prototypes/entity/enemies.lua:474` (`make_demolisher_head`, `type = "segmented-unit"`), `:1372` and `:1754` (`type = "segment"`) | **no**, by the doc rule |

- The hierarchy confirms the split: `core/lualib/prototype-hierarchy.lua:197-199` `segment` → `segmented-unit`, `:208` `spider-unit`, `:233` `unit` — three sibling branches.
- The wiki agrees for demolishers: slowdown capsule "Vehicles, demolishers, players and friendly forces are not affected." (`https://wiki.factorio.com/Slowdown_capsule`)
- Vanilla itself works around a non-stickable target: the demolisher ash cloud applies `demolisher-ash-sticker` in an area with `target_enemies = true` (`space-age/prototypes/entity/enemies.lua:1829-1842`) and adds a separate damage-only area for robots with the comment "-- combat robots can't take stickers" (`:1847-1852`).
- `SegmentedUnitPrototype` carries no single speed; it has `patrolling_speed`, `investigating_speed`, `attacking_speed`, `enraged_speed` (`prototypes/SegmentedUnitPrototype.html#patrolling_speed` … `#enraged_speed`; vanilla values at `enemies.lua:493-496`).

### 4.3 Demolishers at runtime (verified API)

`classes/LuaSegmentedUnit.html` — "A surface-level object composed of one SegmentedUnitPrototype followed by up to 63 SegmentPrototypes. This object is not an entity…". Members:

- `speed` :: R/W — "The current instantaneous speed in tiles per map tick. … When setting this value, note that unless the unit's AI is similarly overridden by a script, the unit's speed will continuously accelerate or decelerate to match LuaSegmentedUnit::target_speed." (`#speed`)
- `target_speed` :: R — "The speed in tiles per tick that the unit is currently attempting to reach, as determined by its AI." (`#target_speed`)
- `acceleration` :: R (`#acceleration`); `move_forward(distance)` (`#move_forward`); `set_ai_state(state)` / `get_ai_state()` (`#set_ai_state`); `health` R/W, `max_health` R (`#health`, `#max_health`); `unit_number` — "allocated from the same pool as LuaEntity::unit_number" (`#unit_number`).

So a demolisher cannot be slowed by a sticker, and a `speed` write is pulled back toward the read-only `target_speed` by the AI. Whether rewriting `speed` every tick yields an acceptable slow is untested. This contradicts the map decision "Any enemy unit is slowed: … demolishers" unless a non-sticker path is proven.

## 5. Limits that bound the design

### 5.1 Animation (verified: not required)

`animation :: Animation optional` (`prototypes/StickerPrototype.html#animation`). Vanilla ships stickers without one: `stun-sticker` (`base/prototypes/entity/entities.lua:8367-8374`), `electric-mini-stun` (`:8384-8391`), `tesla-turret-stun`, `tesla-turret-slow` (`space-age/prototypes/entity/turrets.lua:777-794`). A prototype with only `type`, `name` and `duration_in_ticks` is therefore valid in practice. Rendering knobs if an indicator is wanted: `render_layer` (default `"object"`), `single_particle` (default `false`), `force_visibility` (default `"all"`), `selection_box_type` (default `"entity"`) — same page, same anchors. Stickers are always hidden: `hidden` and `hidden_in_factoriopedia` are "hardcoded to true" (`StickerPrototype.html#hidden`, `#hidden_in_factoriopedia`).

### 5.2 `duration_in_ticks` and `time_to_live` on refresh (partly verified)

- `duration_in_ticks :: uint32` — "Must be > 0." (`prototypes/StickerPrototype.html#duration_in_ticks`) is the prototype's nominal lifetime; `time_to_live` is the live countdown of one sticker entity (`classes/LuaEntity.html#time_to_live`).
- Vanilla values: 1800 (`entities.lua:8364`), 180 (`:8372`), 100 (`:8380`), 40 (`:8389`), 30 and 120 (`turrets.lua:782`, `:791`).
- Not documented: whether `time_to_live` may exceed `duration_in_ticks`, what writing `0` does, and whether a refresh restarts the `_from`/`_to` interpolation. `target_movement_modifier_from` is "The modifier value when the sticker is attached. It linearly changes over time to reach target_movement_modifier_to." (`StickerPrototype.html#target_movement_modifier_from`) — with `_from = _to` (the default) there is nothing to restart, which keeps a constant slow independent of how refresh works.
- Duration depends on quality: `get_duration(quality?)` (`classes/LuaEntityPrototype.html#get_duration`).

### 5.3 A few dozen sticker prototypes (no documented limit; not measured)

- No doc or changelog line limits the number of prototypes of a type. Vanilla already defines **14** sticker prototypes: 4 in `base/prototypes/entity/entities.lua` (`:8349`, `:8368`, `:8376`, `:8385`), 2 in `space-age/prototypes/entity/turrets.lua` (`:778`, `:787`), 2 in `space-age/prototypes/entity/enemies.lua` (`:2785`, `:5812`), 6 in `space-age/prototypes/item-effects.lua` (`:21`, `:40`, `:60`, `:80`, `:110`, `:143`) — plus the acid stickers built by a helper function, which I did not open.
- All can share one sprite file: `strafer-sticker` reuses `__base__/graphics/entity/slowdown-sticker/slowdown-sticker.png` (`space-age/prototypes/entity/enemies.lua:5817`).
- A sticker can do more than slow, so prototypes must be kept minimal on purpose: `damage_per_tick` "Applied every damage_interval ticks" (`StickerPrototype.html#damage_per_tick`, `#damage_interval`), `target_movement_max` — "The maximum movement speed for the target. Negative values are ignored." (`#target_movement_max`; vanilla uses it in `demolisher-ash-sticker`, `enemies.lua:2802`), `ground_target` (`#ground_target`), `update_effects` "Effects (with cooldowns) to trigger every tick." (`#update_effects`), and vehicle fields `vehicle_speed_modifier`, `vehicle_speed_max`, `vehicle_friction_modifier` (`#vehicle_speed_modifier` …).
- Memory/start-up cost per prototype: not documented, not measured.

## Summary table

| Ticket question | Status |
|---|---|
| 1. Sticker methods, `LuaSticker`, writable fields | Verified: no class, no methods; fields in §1.2 |
| 1. How a script attaches | Partly: `create_entity` is the only route, implied by docs only (§1.3) |
| 1. Same type twice | **Not verified** (§1.6) |
| 2. Several types at once | Verified yes (§2) |
| 2. How modifiers combine | **Not verified** (§2) |
| 3. Composition with own speed | **Not verified** (§3.1) |
| 3. Quality speed bonus | Not in any source; only HP and sticker duration scale (§3.2) |
| 3. Writing `LuaEntity::speed` | API verified; effect **not verified** (§3.3) |
| 4. biters, spitters, wrigglers | Verified: `unit`, stickable (§4) |
| 4. stompers, strafers | `spider-unit`; **not verified** whether stickable (§4) |
| 4. demolishers | Verified: `segmented-unit` + `segment`; not stickable per docs (§4, §4.3) |
| 5. Own animation | Verified: not needed (§5.1) |
| 5. Duration / TTL on refresh | Values verified; refresh semantics **not verified** (§5.2) |
| 5. Dozens of prototypes | No limit documented; vanilla has 14; cost not measured (§5.3) |

## Not verified — for the prototype (ticket 09)

A. Behaviour of the engine:
1. That `surface.create_entity{name = <sticker>, target = unit, position = …}` returns the sticker and `unit.stickers` then contains it.
2. What a second copy of the same prototype does while the first lives: replace, stack, or dropped; and whether `stickers_per_square_meter` caps it.
3. How two different `target_movement_modifier` values combine: product, sum, or strongest.
4. `time_to_live` as refresh: allowed range, effect of `0`, whether interpolation restarts.
5. `speed` write on a unit: does movement change, what base is overwritten, does a sticker apply on top, and what restores the original.
6. Whether `effective_speed` includes sticker modifiers.
7. Whether stompers and strafers (`spider-unit`) accept stickers, and whether the sticker draws in their `sticker_box`.
8. Whether a demolisher can be slowed acceptably by rewriting `LuaSegmentedUnit::speed` each tick, and what it looks like.
9. Whether unit speed differs between qualities of one unit kind.
10. What quality a trigger-created sticker gets and the `get_duration(quality)` multiplier.

B. Cost:
11. Memory and load-time cost of a few dozen sticker prototypes and of many live sticker entities under load.

C. Sources I could not open:
12. The forum threads named in §1.3 and §1.6 (Cloudflare 403), including one that asks a developer "do stickers of the same type stack?" (`forums.factorio.com/viewtopic.php?t=35206`, snippet only) — reading it may settle point 2 without a prototype.

## Design consequences the verified facts already force

- One sticker = one fixed slow value (§1.2). A variable total slow needs either a palette of prototypes (nearest level) or a proven stacking rule; the palette is the only option that does not depend on an unverified behaviour.
- Refreshing through `time_to_live` on the existing sticker avoids creating duplicates and so avoids the unknown in §1.6 entirely — provided point A1 holds.
- Demolishers need a separate, unproven path (§4.3); the decision "any enemy unit is slowed" is at risk for them.
