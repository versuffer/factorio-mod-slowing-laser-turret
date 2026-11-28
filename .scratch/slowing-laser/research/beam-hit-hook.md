# Which beam hook reports turret and target on every hit, even with zero damage?

Research findings for ticket [04-beam-hit-hook](../issues/04-beam-hit-hook.md). Factorio 2.1.25 only.

Paths below are relative to the game's data directory
`/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data`
(`changelog.txt` sits directly in it, mods in subfolders). API citations are to the 2.1.25 docs at
https://lua-api.factorio.com/latest/ ; the identical pages ship with the game in
`factorio.app/Contents/doc-html/` (same file names and anchors, verified for `events.html`).

## Verdict

Use a `script` trigger effect (`type = "script"` + `effect_id`) and handle `on_script_trigger_effect`.
It is a separate effect in the shot, not a damage call, so nothing in the docs ties it to damage,
resistances or shields. `target_entity` is the unit; the turret is `cause_entity` (expected, see
"Not verified"). `on_entity_damaged` cannot meet the requirement: at damage share 0 % no damage is
dealt and a zero-damage call is documented not to raise the event.

One vanilla-style shot triggers the beam's action **exactly once**, not once per `damage_interval`.

## Facts with sources

### 1. How often a beam triggers its action

- `BeamPrototype::action_triggered_automatically` — boolean, **default false**: "Whether this beams
  should trigger its action every damage_interval. If false, the action is instead triggered when its
  owner triggers shooting." — https://lua-api.factorio.com/latest/prototypes/BeamPrototype.html#action_triggered_automatically
- `BeamPrototype::damage_interval` — uint32: "Damage interval can't be 0. A value of 1 will cause the
  attack to be applied each tick." — …/prototypes/BeamPrototype.html#damage_interval
- Origin of the rule, changelog 0.17.59, Modding: "Changed how beams apply damage. By default, they no
  longer trigger their action every damage_interval, instead the action is triggered when its owner
  triggers shooting. The old behavior can be turned on by setting
  BeamPrototype::action_triggered_automatically to true." — `changelog.txt:9244` (version header),
  `:9293-9294`.
- Every vanilla beam sets it to `false`: `laser-beam` (`base/prototypes/entity/beams.lua:10` damage
  interval 20, `:12` auto false), `electric-beam` (`beams.lua:380`, `:383`), the four Tesla beams
  (`space-age/prototypes/entity/beams.lua:255`/`:258` and `:308`/`:311`).
- The regular laser's shot: turret `cooldown = 40`, `damage_modifier = 2`
  (`base/prototypes/entity/turrets.lua:693`, `:699`); beam delivery `duration = 40`
  (`turrets.lua:712`); beam damage `amount = 10` (`beams.lua:23`).
- Cross-check that this is one trigger per shot: the wiki lists the laser turret at 20 laser damage per
  shot and 1.5 shots/s, and 10 × 2 = 20; the Tesla turret at 120 electric per shot with 0.5 shots/s,
  and its beam carries `120` (`space-age/prototypes/entity/beams.lua:357`, turret `cooldown = 120` at
  `space-age/prototypes/entity/turrets.lua:721`). Source (secondary): Infobox:Laser_turret and
  Infobox:Tesla_turret on wiki.factorio.com, raw wikitext. With two triggers per shot both numbers
  would be double.

Conclusion: with `action_triggered_automatically = false` (vanilla default) one 40-tick shot fires the
action once; `damage_interval` plays no part in the count. The contribution bookkeeping keys off one
event per shot per turret–unit pair, i.e. every 40 ticks (0.67 s) while the turret keeps firing.

With `action_triggered_automatically = true` the documented rule is "every damage_interval", which for
40/20 gives 2 per shot by arithmetic — the exact ticks are not documented (see Not verified).

### 2. `on_entity_damaged`

- Description: "Called when an entity is damaged. This is not called when an entities health is set
  directly by another mod." "Can be filtered using LuaEntityDamagedEventFilter." —
  https://lua-api.factorio.com/latest/events.html#on_entity_damaged
- Fields (same page): `entity` (LuaEntity); `damage_type`; `original_damage_amount` "The damage amount
  before resistances."; `final_damage_amount` "The damage amount after resistances."; `final_health`;
  `cause` (LuaEntity ?) "The entity that originally triggered the events that led to this damage, if
  available (e.g. the character, turret, etc. that pulled the trigger)."; `source` (LuaEntity ?) "The
  entity that is directly dealing the damage, if available (e.g. the projectile, flame, sticker,
  grenade, laser beam, etc.)."; `force` (LuaForce ?) "The force that did the attacking if any."; `name`;
  `tick`.
- So for a turret beam: `cause` = the turret, `source` = the beam entity, `entity` = the target.
- The beam entity is inspectable: `LuaEntity::get_beam_source()` / `get_beam_target()` → `BeamTarget`
  ("Get the source of this beam." "Can only be used if this is Beam") —
  https://lua-api.factorio.com/latest/classes/LuaEntity.html#get_beam_source ; `BeamTarget` = table
  with `entity :: LuaEntity ?` and `position :: MapPosition ?` — …/concepts/BeamTarget.html.
- Since 2.0.15 the `source` field follows the spec ("Fixed on_entity_damaged.source not behaving
  according to the 2.0 specification." — `changelog.txt:3821` header, `:3891`); `cause` semantics and
  `source` were introduced in 2.0.7 (`changelog.txt:4248` header, `:4800`, `:4801`).
- No filter by cause, source or force exists: `LuaEntityDamagedEventFilter` offers `type`, `name`,
  `ghost_type`, `ghost_name`, `original-damage-amount`, `final-damage-amount`, `damage-type`,
  `final-health` and entity-kind filters only —
  https://lua-api.factorio.com/latest/concepts/LuaEntityDamagedEventFilter.html
- `LuaEntity::damage(damage, force, type?, source?, cause?) → float` "the total damage actually applied
  after resistances", raises `on_entity_damaged` "instantly" —
  https://lua-api.factorio.com/latest/classes/LuaEntity.html#damage

When it does not fire:

- **0 damage: does not fire.** Changelog 0.18.0: "Fixed that trying to do 0 damage would still trigger
  the entity-damaged event. (https://forums.factorio.com/79579)" — `changelog.txt:8603` header,
  `:8688`. And if the 0 % setting is implemented by leaving the damage effect out, there is no damage
  call at all.
- **Full resistance: not stated anywhere in the docs or changelog.** Demolishers do resist completely:
  `demolisher_resistances` laser `percent = 100` (`space-age/prototypes/entity/enemies.lua:345-348`),
  body segments likewise (`:378-381`).
- **Shields: not stated.** The only trace is that the event exists for shielded or resistant entities:
  0.17.44 "Fixed that the entity damaged event original_damage value wouldn't be accurate if the entity
  had shields or resistances." — `changelog.txt:9675` header, `:9685`.
- **Demolishers in 2.1 are segmented units**: the head is `type = "segmented-unit"`
  (`space-age/prototypes/entity/enemies.lua:474`), body parts `type = "segment"` (`:1372`). 2.1 has a
  separate event `on_segmented_unit_damaged` ("Called when a segmented unit is damaged…", fields
  `segmented_unit`, `damage_type`, `original_damage_amount`, `final_damage_amount`, `final_health`,
  `cause`, `source`, `force`) — https://lua-api.factorio.com/latest/events.html#on_segmented_unit_damaged.
  Which of the two events a beam hit on a demolisher raises is not documented.

### 3. `script` trigger effect + `on_script_trigger_effect`

- Effect: `type = "script"`, `effect_id :: string` "The effect ID that will be provided in
  on_script_trigger_effect." —
  https://lua-api.factorio.com/latest/types/ScriptTriggerEffectItem.html#effect_id
- New in 2.1: `custom_event` (CustomEventID, optional) "Event to be raised. When set, that event will be
  raised instead of on_script_trigger_effect." — same page, `#custom_event`; event prototypes are
  `type = "custom-event"` (CustomEventPrototype).
- Inherited from `TriggerEffectItem`: `repeat_count`, `probability`, `affects_target`,
  `show_in_tooltip` (default true), `damage_type_filters` —
  https://lua-api.factorio.com/latest/types/TriggerEffectItem.html
- Event fields: `effect_id`, `surface_index`, `source_position` (MapPosition ?), `source_entity`
  (LuaEntity ?), `target_position` (MapPosition ?), `target_entity` (LuaEntity ?), `cause_entity`
  (LuaEntity ?) "The entity that originally caused the sequence of triggers", `quality` (string ?) —
  https://lua-api.factorio.com/latest/events.html#on_script_trigger_effect
- The docs do not enumerate the values per delivery. For a beam they are expected to be
  `source_entity` = the beam entity and `cause_entity` = the turret, by analogy with the documented
  damage event (`source` "laser beam", `cause` "turret") and with `LuaSurface::create_entity.cause`:
  "The entity or force that triggered the chain of events that led to this entity being created. Used
  for beams, projectiles, stickers, etc. … Defaults to the value of source." —
  https://lua-api.factorio.com/latest/classes/LuaSurface.html#create_entity. Unverified (below).
- Vanilla uses no script effects at all: `type = "script"`, `effect_id`, `trigger_created_entity`,
  `on_script_trigger_effect`, `on_trigger_created_entity` and `custom-event` prototypes occur nowhere in
  `base/`, `space-age/`, `quality/`, `elevated-rails/`, `core/` (grep over all `.lua`). So vanilla offers
  no example of the event's values.

Two vanilla-proven places to put the effect, both once per shot:

1. **In the beam's action**, next to the damage — the Tesla beams do this for their stickers: damage,
   push-back, `create-sticker` "tesla-turret-stun", `create-sticker` "tesla-turret-slow"
   (`space-age/prototypes/entity/beams.lua:265-287`).
2. **In the turret's own instant action, next to the beam delivery** — the Tesla turret: `type = "beam"`
   attack whose ammo action is `direct` + `instant` with two `nested-result`s, the chain and the beam
   (`space-age/prototypes/entity/turrets.lua:718-773`); the discharge defense does the same with
   `create-sticker` in the `instant` delivery and a `beam` delivery beside it
   (`base/prototypes/equipment.lua:326-353`). Here the trigger originates at the turret with no
   intermediate entity.

Ordering note from vanilla: "Chain effect must go first in case the beam kills the target"
(`space-age/prototypes/entity/turrets.lua:739`) — put the script effect before the damage effect.

### 4. Marker sticker + script event or tick scan

- `create-sticker`: `sticker :: EntityID` "Name of a StickerPrototype that should be created.";
  `trigger_created_entity` boolean, default false, "If true, on_trigger_created_entity will be triggered
  when the sticker is created."; `show_in_tooltip` overridden to default false —
  https://lua-api.factorio.com/latest/types/CreateStickerTriggerEffectItem.html#trigger_created_entity
- `on_trigger_created_entity`: "Called when an entity with a trigger prototype (such as capsules) create
  an entity AND that trigger prototype defined trigger_created_entity=true." Fields: `entity`
  (LuaEntity), `source` (LuaEntity ?). **No `cause` field** —
  https://lua-api.factorio.com/latest/events.html#on_trigger_created_entity
- The target is reachable from the sticker: `LuaEntity::sticked_to` "The entity this sticker is sticked
  to." (…/classes/LuaEntity.html#sticked_to); `LuaEntity::stickers` lists a unit's stickers;
  `time_to_live` is writable for stickers.
- Not every target takes stickers — vanilla comment "combat robots can't take stickers"
  (`space-age/prototypes/entity/enemies.lua:1847`).

Verdict: a sticker carries no turret identity, the creation event has no cause, and some targets cannot
take one. It cannot report "which turret" on its own.

### 5. Other things 2.1 offers

- `LuaEntity::shooting_target :: Read|Write LuaEntity ?` "The shooting target for this turret, if any.
  Can't be set to nil via script. Can only be used if this is Turret" (added 0.15.0,
  `changelog.txt:14057` header, `:14288`) —
  https://lua-api.factorio.com/latest/classes/LuaEntity.html#shooting_target. A poll, not a hit event:
  it tells what a turret aims at, damage-independent.
- Beams are entities: script can create one with `LuaSurface::create_entity{name = <beam>, source =,
  target =, cause =, duration =, max_length =}` ("If set, beam will be destroyed after this value of
  ticks." — …/classes/LuaSurface.html#create_entity).
- 2.1 active triggers (`chain-active-trigger`, `delayed-active-trigger`: "Delays the delivery of
  triggered effect by some number of ticks", with `repeat_count`, `repeat_delay`) are delivery
  mechanisms, not hit hooks — …/prototypes/ActiveTriggerPrototype.html,
  …/prototypes/DelayedActiveTriggerPrototype.html; used at `space-age/prototypes/active-triggers.lua`.

## Not verified

Could not be determined from the sources; each needs an in-game check (prototype):

1. Whether `on_entity_damaged` fires when a resistance removes all damage (100 %). Not in the docs or
   changelog; the forum thread behind the 0.18.0 fix (forums.factorio.com/79579) could not be opened —
   the forum answers automated clients with HTTP 403 / a bot check.
2. Whether `on_entity_damaged` fires when a shield absorbs everything.
3. The exact scope of the 0.18.0 fix — an amount of 0 passed in, or also an amount that becomes 0.
4. The actual `source_entity` / `cause_entity` values of `on_script_trigger_effect` for a beam
   delivery (inference only; vanilla has no script effect to copy). Handler code should accept either
   route to the turret: `cause_entity`, or `source_entity.get_beam_source().entity`.
5. The tick pattern with `action_triggered_automatically = true` (first trigger at creation or one
   interval later; whether a trigger lands on the beam's last tick).
6. Beam hits on demolishers: which damage event fires, and what `target_entity` a script effect
   receives (expected: the segment entity hit; `LuaEntity::segmented_unit` maps it to the unit).
7. `on_trigger_created_entity.source` for a sticker made by a beam, and whether `create-sticker` makes
   a new sticker (and re-raises) when the unit already wears one — overlaps ticket 03.
8. Whether `find_entities_filtered` returns beam entities (a beam scan was considered and dropped).
9. Whether `shooting_target` is readable on an `electric-turret`.

Sources not consulted: mod code from the portal (not primary); the game was not run.
