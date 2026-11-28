# Which beam hook reports turret and target on every hit, even with zero damage?

Type: research
Status: resolved
Blocked by: —

## Question

Each hit of a slowing laser must tell the script which turret hit which unit, so the turret's contribution can be recorded. The hook must fire when the damage share is set to 0% and against targets that resist laser damage completely (demolishers have 100% laser resistance). Which 2.1 mechanism does that reliably?

Candidates to compare, with exact 2.1 facts:

- `on_entity_damaged`: which event fields identify the turret and the target when the damage comes from a turret beam; and when the event does not fire at all (0 damage, full resistance, shields).
- A `script` trigger effect in the beam's action with `on_script_trigger_effect`: its fields (source, cause, target entity) for a beam delivery.
- A marker sticker attached by the beam's `create-sticker` effect, plus a script event or a tick scan.
- Anything else 2.1 offers.

Also: how many times one 40-tick shot of a beam triggers its action (`damage_interval`, `action_triggered_automatically`), since the contribution bookkeeping keys off it.

## Answer

Use a `script` trigger effect (`type = "script"`, `effect_id`) handled in `on_script_trigger_effect`. It is a separate effect in the shot, not a damage call, so it does not depend on damage, resistances or shields. `on_entity_damaged` cannot meet the requirement, and a marker sticker cannot name the turret.

**Facts**

- **`on_entity_damaged`** fields for a turret beam: `entity` is the target, `cause` "the character, turret, etc. that pulled the trigger", `source` "the entity that is directly dealing the damage … laser beam", plus `original_damage_amount` (before resistances), `final_damage_amount` (after resistances), `force`. No filter exists for cause, source or force — [events.html#on_entity_damaged](https://lua-api.factorio.com/latest/events.html#on_entity_damaged), [LuaEntityDamagedEventFilter](https://lua-api.factorio.com/latest/concepts/LuaEntityDamagedEventFilter.html).
- It does **not** fire on 0 damage: "Fixed that trying to do 0 damage would still trigger the entity-damaged event" (0.18.0, `data/changelog.txt:8603`, `:8688`). At damage share 0 % it is out.
- **`script` effect**: `effect_id` "will be provided in on_script_trigger_effect"; the event carries `target_entity`, `source_entity`, `cause_entity` "The entity that originally caused the sequence of triggers", `source_position`, `target_position` — [ScriptTriggerEffectItem](https://lua-api.factorio.com/latest/types/ScriptTriggerEffectItem.html#effect_id), [events.html#on_script_trigger_effect](https://lua-api.factorio.com/latest/events.html#on_script_trigger_effect). 2.1 adds `custom_event` on the effect, which raises a custom event instead.
- Two vanilla-proven placements, both once per shot: inside the beam's action, as the Tesla beams carry their stickers (`space-age/prototypes/entity/beams.lua:265-287`); or in the turret's instant action beside the beam delivery, as the Tesla turret (`space-age/prototypes/entity/turrets.lua:718-773`) and the discharge defense (`base/prototypes/equipment.lua:326-353`).
- **Marker sticker**: `create-sticker` with `trigger_created_entity = true` raises `on_trigger_created_entity`, whose fields are only `entity` and `source` — no cause, so no turret — and some targets cannot take stickers at all (`space-age/prototypes/entity/enemies.lua:1847`). A tick scan has the same gap.
- **Triggers per shot: exactly one.** `action_triggered_automatically` defaults to false, and then the beam's action "is instead triggered when its owner triggers shooting"; every vanilla beam sets it false ([BeamPrototype](https://lua-api.factorio.com/latest/prototypes/BeamPrototype.html#action_triggered_automatically), `base/prototypes/entity/beams.lua:12`, changelog 0.17.59 `changelog.txt:9293-9294`). The wiki's 20 laser per shot for the regular laser equals beam amount 10 × `damage_modifier` 2 (`turrets.lua:699`, `beams.lua:23`), which confirms one trigger. `damage_interval` does not affect the count unless the flag is true.

**Not verified** (needs an in-game check; the forum is closed to automated clients):

- Whether `on_entity_damaged` fires under 100 % resistance or when a shield absorbs all damage. Demolishers do have laser `percent = 100` (`space-age/prototypes/entity/enemies.lua:345-348`).
- The actual `source_entity` / `cause_entity` values for a beam delivery. Vanilla contains no `script` effect, so `cause_entity` = turret is an inference; the handler should also accept `source_entity.get_beam_source().entity`.
- The tick pattern when `action_triggered_automatically = true` (nominally 40 / 20 = 2 per shot).
- Beam hits on demolishers, which are segmented units in 2.1 (`on_segmented_unit_damaged` versus `on_entity_damaged`; what `target_entity` is for the script effect).
- Whether `create-sticker` re-raises when the unit already wears the sticker (overlaps ticket 03).

Findings: [research/beam-hit-hook.md](../research/beam-hit-hook.md)

*Verified in game*: see [What does a beam-delivered script effect report?](16-beam-script-effect.md). The recommendation holds; `cause_entity` is the turret for the script effect, `on_entity_damaged` does fire at 100% resistance (with `20 -> 0`) but not at zero damage, and one shot fires the beam's action exactly once.
