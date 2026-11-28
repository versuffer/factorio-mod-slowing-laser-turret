# How do stickers apply, stack and expire on units in 2.1?

Type: research
Status: resolved
Blocked by: —

## Question

Slow is delivered as the Tesla turret delivers it: with a sticker. To design the bookkeeping for per-laser contributions and a variable total slow, the spec needs exact 2.1 facts:

1. Sticker runtime API: how a script attaches, replaces, refreshes and removes a sticker on a unit (`LuaEntity` sticker methods, the `LuaSticker` object and its writable fields), and what happens when the same sticker type is attached twice.
2. Whether a unit can carry several sticker types at once, and how several `target_movement_modifier` values combine: multiplied, added, or strongest wins.
3. How `target_movement_modifier` composes with the unit's own speed, including the quality speed bonus of enemy units; and whether writing `LuaEntity::speed` is a viable alternative to stickers — what it overwrites and what would restore it.
4. Whether every enemy unit kind can take a sticker: biters, spitters, pentapods (wrigglers, strafers, stompers) and demolishers (what entity type the demolisher head is).
5. Limits that bound the design: whether each sticker prototype needs its own animation, what `duration_in_ticks` and `tick_to_live` do when a sticker is refreshed, and whether anything discourages a few dozen sticker prototypes.

## Answer

Findings with full citations: [research/sticker-mechanics.md](../research/sticker-mechanics.md). API facts are verified against the 2.1.25 docs and local data; the engine's behaviour behind them is documented nowhere reachable and is left to the prototype ([09](09-sticker-stacking-prototype.md)).

### Verified

1. **No sticker API beyond plain entities.** There is no `LuaSticker` class and `LuaEntity` has no add/remove/get/refresh sticker methods. A sticker is a `LuaEntity`; the target exposes `stickers` (read, array of sticker entities), a sticker exposes `sticked_to` (read) and `time_to_live` (read/write, ticks left). Refresh = write `time_to_live` on the sticker found via `unit.stickers`; remove = `sticker.destroy()`. A script attaches one only through `LuaSurface::create_entity{name, position, target, cause, quality}`; there is no `create_trigger_effect`. Sources: `lua-api.factorio.com/latest/classes/LuaEntity.html#stickers`, `#sticked_to`, `#time_to_live`, `#destroy`; `classes/LuaSurface.html#create_entity` (its `cause` text names stickers); `index-runtime.html` (no sticker class).
2. **A sticker's strength is fixed by its prototype.** `target_movement_modifier` is a multiplier ("Less than 1 to reduce movement speed, more than 1 to increase it"); `slowdown-sticker` = 0.25 for 1800 ticks. No per-entity write exists; `LuaEntityPrototype::sticker_movement_modifiers` is read-only. Sources: `prototypes/StickerPrototype.html#target_movement_modifier`; `base/prototypes/entity/entities.lua:8348-8366`.
3. **Several different sticker types can sit on one unit.** The Tesla beam applies `tesla-turret-stun` and `tesla-turret-slow` in one hit and repeats both every 20 ticks. Sources: `data/changelog.txt:15834` (0.13.0); `space-age/prototypes/entity/beams.lua:255`, `:275-282`; `space-age/prototypes/entity/turrets.lua:777-794`.
4. **Stickers attach only to `Unit`, `Character`, `Car` and `SpiderVehicle` prototypes.** Source: `prototypes/StickerPrototype.html` (page lead).
   - biters, spitters, wrigglers are `unit` → stickable (`space-age/prototypes/entity/enemies.lua:5521`).
   - stompers and strafers are **`spider-unit`**, a sibling of `unit` in the hierarchy, not listed in the doc rule but given a `sticker_box` by vanilla (`enemies.lua:3470-3474`, `:4977-4981`; `core/lualib/prototype-hierarchy.lua:208`, `:233`).
   - the demolisher head is **`segmented-unit`**, its body `segment` (`enemies.lua:468-474`, `:1372`, `:1754`) → **cannot take a sticker**; the wiki agrees. Its only speed control is `LuaSegmentedUnit::speed` (read/write), which the AI pulls back toward the read-only `target_speed` (`classes/LuaSegmentedUnit.html#speed`, `#target_speed`). This puts the decision "demolishers are slowed" at risk.
5. **No animation needed.** `animation` is optional; vanilla has sticker prototypes without one (`entities.lua:8367-8374`, `:8384-8391`). `duration_in_ticks` must be > 0; `time_to_live` is the per-entity countdown; duration also depends on quality (`LuaEntityPrototype::get_duration(quality)`). Sources: `prototypes/StickerPrototype.html#animation`, `#duration_in_ticks`; `classes/LuaEntityPrototype.html#get_duration`.
6. **No documented limit on prototype count.** Vanilla defines 14 sticker prototypes (4 base entities, 2 Tesla, 2 pentapod, 6 food), several sharing one sprite file. Sources: `entities.lua:8349`, `:8368`, `:8376`, `:8385`; `turrets.lua:778`, `:787`; `enemies.lua:2785`, `:5812`, `:5817`; `space-age/prototypes/item-effects.lua:21`, `:40`, `:60`, `:80`, `:110`, `:143`.
7. **No quality speed bonus for enemy units is documented anywhere.** Quality's documented effects on units and stickers are max health and sticker duration; `LuaEntityPrototype::speed` takes no quality argument. Sources: `classes/LuaEntityPrototype.html#speed`, `#get_max_health`, `#get_max_speed` (rolling stock only); `quality/prototypes/quality.lua:1-73`.

### Not verified (must be measured in ticket 09)

- That `create_entity` with a sticker name and `target` really attaches it (the docs only imply it; the forum thread showing the call could not be opened — Cloudflare 403).
- What a second copy of the same sticker type does while the first lives: replace, stack, or dropped.
- How several `target_movement_modifier` values combine: multiplied, added, or strongest wins.
- Whether writing `time_to_live` works as a refresh (allowed range, effect of 0, restart of the `_from`/`_to` interpolation).
- What writing `LuaEntity::speed` on a unit overrides and restores, and whether `effective_speed` includes sticker modifiers.
- Whether stompers and strafers (`spider-unit`) accept stickers.
- Whether a demolisher can be slowed acceptably by rewriting `LuaSegmentedUnit::speed` every tick.
- Whether unit speed differs between qualities; what quality a trigger-created sticker gets.
- Cost of a few dozen prototypes and of many live stickers under load.

*Measured in game*: see [Does sticker-based stacking slow behave as specified?](09-sticker-stacking-prototype.md). Attach through `create_entity` works; a same-type sticker does not stack; different types multiply; `time_to_live` refreshes; spider-units take stickers; a script-created sticker is of normal quality; enemy speed does not change with quality.
