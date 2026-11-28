# Slowing Laser

A Factorio 2.1 mod that adds the slowing laser turret: a support turret that trades damage for slowing enemy units. This glossary fixes the words used in the spec, the tickets and the code.

## Language

**Slowing laser turret**:
The support turret this mod adds: a laser turret that shoots 1.5 times as far as the regular laser, deals a fraction of its damage and slows the enemy units it hits.
_Avoid_: slow laser, frost laser, ice laser, slowing laser (its name until 0.1.0)
_Also said_: замедляющая лазерная турель

**Regular laser**:
The vanilla laser turret, the baseline the slowing laser turret is scaled against for damage, range, energy use and recipe.
_Avoid_: normal laser, vanilla laser, simple laser
_Also said_: обычный лазер

**Damage share**:
The slowing laser turret's damage as a percentage of the regular laser's damage; a mod setting, 10% by default. The setting is shown to the player as "Regular laser damage (%)".
_Avoid_: damage multiplier, damage percent
_Also said_: настройка урона

**Slow**:
The reduction of an enemy unit's movement speed, as a percentage of its normal speed. It never covers attack speed.
_Avoid_: debuff, snare, stun, attack slow
_Also said_: замедление

**Slow cap**:
The largest slow a unit can have from slowing laser turrets: 90%.
_Also said_: потолок замедления

**Slow power**:
The strength of a single slowing laser turret, independent of the target. Without slow progression, a unit with 375 max HP (a big biter) is slowed 50% by one turret. The slow power one turret has is the base slow power times (1 + the laser damage bonus) times the slow coefficient.
_Avoid_: slow amount, slow strength
_Also said_: мощность замедления

**Laser damage bonus**:
The percentage by which a force's Laser Weapons Damage research raises its laser damage; the slowing laser turret's damage and its slow power both rise by it.
_Avoid_: damage modifier, research level
_Also said_: бонус к урону лазером

**Slow progression**:
The growth of the slow power with the Laser Weapons Damage research of the turret's force: the slow power rises by the laser damage bonus.
_Avoid_: upgrade, tier, tech scaling
_Also said_: прогрессия замедления

**Slow coefficient**:
A mod setting that scales the slow power: 1 by default; 2 doubles the slow of every turret, 0.5 halves it.
_Avoid_: slow multiplier, freeze coefficient
_Also said_: коэффициент замедления

**Slow curve**:
The rule that turns an enemy unit's max HP into the slow one slowing laser turret applies: the slow power divided by max HP, never above the slow cap.
_Avoid_: formula, scaling, HP table
_Also said_: кривая «HP → замедление»

**Contribution**:
The share of slow that one slowing laser turret adds to a unit; it lives for one second after that turret's last hit on it, and keeps the slow it was given by that hit.
_Also said_: вклад турели

**Stacking**:
The adding up of contributions from several slowing laser turrets on one unit, bounded by the slow cap.
_Avoid_: compounding, multiplying
_Also said_: сложение эффектов

**Indicator**:
The frost effect shown on an enemy unit exactly while it is slowed; it is gone the moment the slow is gone.
_Avoid_: frost, sticker, debuff icon
_Also said_: индикатор замедления, изморозь

**Priority switch**:
The per-turret on-or-off setting of the target priority; on by default.
_Avoid_: priority checkbox, targeting option
_Also said_: переключатель приоритета

**Target lock**:
A turret's decision to keep firing at one chosen target until it dies or leaves the turret's range.
_Avoid_: stickiness, focus fire
_Also said_: фиксация на цели

**Target priority**:
The rule by which a turret with its priority switch on takes a new target: the nearest enemy unit in range that is not slowed and is not another turret's locked target.
_Avoid_: smart targeting, targeting AI, slow priority
_Also said_: приоритет целей

**Enemy unit**:
Any hostile creature that moves and can carry a sticker: biters, spitters, pentapods, and units added by other mods. Worms (stationary) and demolishers are not enemy units.
_Avoid_: enemy, mob, target (a target is anything the turret shoots at)
_Also said_: вражеский юнит; "черви с вулкана" (demolishers) are not enemy units

**Target**:
Anything the slowing laser turret shoots at — exactly what the regular laser shoots at. Every enemy unit is a target; so are enemies that take no slow, such as worms and demolishers.
_Also said_: цель

**Without Space Age**:
Either of the two states the mod must work in when the `space-age` mod is off: no expansion owned at all, or the expansion owned with only that mod switched off.
_Also said_: без Space Age

**Max HP**:
An enemy unit's maximum health with quality included; the only property of a target that slow depends on.
_Avoid_: health, current HP
_Also said_: макс. HP
