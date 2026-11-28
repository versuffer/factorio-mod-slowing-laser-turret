# What did charting round 1 settle?

Type: grilling
Status: resolved

## Question

Which decisions about the Slowing Laser were settled with the user while the map was being charted? Recorded in one place so the map can point at them.

## Answer

Every decision below is the user's (charting round 1), unless marked *agent's call*.

### Destination

The effort ends at an approved, implementation-ready spec at `.scratch/slowing-laser/spec.md`, with the risky mechanics proven by throwaway prototypes. Building the mod is a separate effort.

### Slow is movement-only

The slowing laser slows movement speed only, delivered the way the Tesla turret delivers its slow: a sticker.

Slowing attack speed is dropped. Factorio 2.1 has no native mechanism for it (`StickerPrototype` carries only movement modifiers; `LuaEntity` has no attack-speed field), and both workarounds were rejected: emulating it by reducing the slowed unit's damage, and swapping units for slowed prototype clones.

### Any enemy unit is slowed

Targets are any enemy units: biters, spitters, pentapods, demolishers ("черви с вулкана") and units added by other mods, recognised by their kind rather than by a hand-written list.

*Agent's reading of "любые вражеские юниты"*: stationary enemies (worms) are not enemy units — they have no movement to slow.

*Later decision*: demolishers are not enemy units for this mod — they cannot take stickers. See [Demolishers cannot take stickers — drop them, or slow them another way?](14-demolishers-cannot-take-stickers.md).

### Slow model

- Slow is computed from the unit's max HP (quality included), never from its current HP.
- A laser's contribution lives for 1 second after its last hit on that unit (a laser fires every 0.67 s).
- Contributions of all slowing lasers on a unit add up, bounded by the slow cap: two lasers on a big biter give 50% + 50% → the cap. *Later decision*: the cap is 90% — see [Units at the 95% cap stand still — keep the cap or lower it?](17-cap-freezes-units.md).
- *Agent's call, open to veto*: the cap bounds slows from slowing lasers only. Slows from other sources (Tesla turrets, other mods) combine with ours by the engine's rules.
- How much one laser slows a given unit is a separate decision: [Slow curve: how fast does slow fall with max HP?](02-slow-curve-exponent.md).

### Factorio 2.1 only

2.1 is the only supported version.

### Graphics without new art

Sky-blue beam from tinted vanilla grey beam sprites; winter grey-blue body from the tinted vanilla laser turret; tinted vanilla icon; a tinted vanilla sticker sprite on slowed units as the indicator. The look is approved through a prototype before the spec is final.

### Everything else as for the regular laser, except

- **Damage**: 10% of the regular laser's damage by default, set by a startup mod setting from 0% to 100%. At 0% the laser still slows, so applying slow must not depend on damage dealt.
- **Same as the regular laser**: energy use, recipe, range, firing rate, hull HP, circuit connection.
- **Not placeable on a space platform.**
- **Own technology after the laser turret**: 500 of each of automation, logistic, military and chemical science packs; 30 s per unit (unchanged).
- **Quality** of the turret does not change its slow.
- **Locale**: English only.

### Not in v1

Tiers and upgrades, slowing ammunition for the player, a GUI, special compatibility with overhaul mods (the generic rules above only), publishing to the mod portal.
