# Slowing Laser Turret — specification (reference copy)

**Reference copy.** The authoritative specification is the Russian `spec.md` next to this file; the user read and approved that one on 2026-11-28. If the two ever differ, `spec.md` is right. Second edition — 28.11.2026, the same evening, on three remarks the user made after the build: range 1.5 times the regular laser's, the name "slowing laser turret" everywhere, slow progression with the Laser Weapons Damage research; the decisions are in [ticket 19](issues/19-charting-round-2-decisions.md), the facts in [ticket 20](issues/20-laser-damage-bonus-readout.md); the edition matches mod version 0.2.0. An addition to the second edition — 28.11.2026, later the same evening, on the user's questions: the tooltip line, the "Slow coefficient" setting, the damage setting's new visible name; mod 0.3.0, the minimum `base` raised to 2.1.7 ([ticket 23](issues/23-tooltip-current-slow.md), [ticket 25](issues/25-build-0-3-0.md)); "prefer not-yet-slowed enemies" was researched ([ticket 24](issues/24-prioritise-not-slowed-enemies.md)): impossible as an engine rule — the 2.1 per-turret priority list holds enemy types and there is no target-selection event; but `LuaEntity::shooting_target` is writable for turrets, so the option can be emulated by re-aiming turrets from script; the behaviour under an assigned target is undocumented, and a throwaway prototype was proposed to the user. Addition — 0.4.0 (28.11.2026, late evening): by the user's decision the target priority with locking and a switch in the turret's window were added ([ticket 26](issues/26-priority-re-aiming-prototype.md), [ticket 27](issues/27-build-priority-switch.md)); no decision is open any more — the interface (the switch, blueprints, copy-paste) was left for the user to look at in game. Correction 0.4.1 (29.11.2026): measured in game, the priority switch is cancelled — a widget cannot be placed inside the vanilla turret window; the target priority with locking is the turret's permanent behaviour `[27]`. Release 1.0.0 (29.11.2026): the mod version is 1.0.0; a README, changelog.txt, a new description and the `homepage` field; the portal zip is built by `tools/package.sh` (one folder `slowing-laser-turret_1.0.0/`, only the mod's own files); player-facing texts do not mention tests — the user's decision.

Written for [ticket 12](issues/12-write-spec-draft.md), approved in [ticket 13](issues/13-approve-spec.md). Written 2026-11-28 against Factorio 2.1.25.

**How to read the citations.** `[NN]` = `issues/NN-….md` (a resolved ticket; its `## Answer` is a decision or a measured fact). `research/….md` = findings with full API/data citations. `prototypes/<slug>/` = the throwaway prototype mods; every measured claim cites the folder and its `run-*.log`. Terms are used exactly as in `GLOSSARY.md` at the repo root.

## 1. Intent and why

The mod adds one new turret, the **slowing laser turret**: a sibling of the regular laser that trades damage for control — it shoots 1.5 times as far as the regular laser `[19]`, deals a fraction of its damage and slows the movement of every enemy unit it hits, more for weak enemies, less for strong ones, stacking up to a cap; the slow grows with the "Laser Weapons Damage" research `[19]`. It exists to hold enemies inside the defense line while the real damage is dealt by other turrets, and it reads as its own thing (sky-blue beam, frost indicator) without any new art: its look is recoloured copies of the game's own sprites `[01, 07, 11]`.

## 2. Goals, non-goals, anti-goals

**Goals** (all from charting round 1 `[01]` unless noted):

- One turret, the slowing laser turret, with its own item, recipe, technology and look; recognised by kind as "the laser turret's support sibling".
- Slows **any enemy unit** — biters, spitters, pentapods (wrigglers, strafers, stompers) and units added by other mods — by kind, not by a hand-written list.
- Movement-only slow, predictable from **max HP**, contributions of several turrets **stack**, bounded by the **slow cap** 90% `[01, 02, 17]`, and grows with the Laser Weapons Damage research `[19]`.
- The turret prioritises enemies without an active slow and locks onto one target `[27]`.
- Works with Space Age and **without Space Age in both of its states** `[15]`; never placeable on a space platform `[05]`.
- No new art: the look comes from the game's own sprites, recoloured `[01, 07]`.
- Everything else as for the regular laser, except the range: 1.5 times as far `[01, 19]`; the whole design proven by prototypes before building `[01]`.

**Non-goals** (out of scope for v1, `[01]` and the map): tiers and separate upgrades of the turret (the slow progression through the vanilla Laser Weapons Damage research is in scope, `[19]`); slowing ammunition for the player; a screen, menu or element of the mod's own in the turret's window (a widget anchored to the turret window is shown only outside the frame — measured `[27]`); special compatibility work for overhaul mods (the generic rules only); publishing to the mod portal; non-English locales; new art assets.

**Anti-goals** (deliberately rejected, do not reintroduce):

- Slowing attack speed — Factorio 2.1 has no native mechanism, and both workarounds were rejected `[01]`.
- Slowing demolishers `[14]`; slowing stationary enemies (worms), characters, vehicles, robots or asteroids (map, out of scope).
- Freezing a unit solid: a unit at the cap must still crawl `[17]`.
- Modifying vanilla prototypes: the mod ships its own named copies of everything `[06, 07]`.

## 3. Constraints

The conclusion first: the design is bounded by nine hard facts, all verified on 2.1.25.

| Constraint | Fact | Source |
|---|---|---|
| Version | Factorio **2.1 only**; 2.0 not supported | `[01]` |
| Space Age | Must work with Space Age **and without it in both states**: (A) no expansion owned, none of `space-age`/`quality`/`elevated-rails`/`recycler` runs; (B) expansion owned with `space-age` off, the other three may stay on | `[15]` |
| Stickers | Stickers attach only to `unit`, `character`, `car` and `spider-vehicle` prototypes; a demolisher head is a `segmented-unit` and refuses them ("Can't create sticker, target does not accept stickers."). `spider-unit` enemies (strafers, stompers) do take them, though the doc rule does not list them | `[03]`, measured `[09]` |
| Tints | A `Color` tint only darkens per channel (multiply): it cannot turn the turret head's gold accents blue or keep a pale beam bright | `[07]` |
| Slow freeze | Units crawl smoothly only up to 92% slow; at 94–95% they stand still instead. Hence the cap 90%, where a unit still crawls at a tenth of its speed | measured `[10]`, decided `[17]` |
| Progression | the laser damage bonus is read at runtime through `LuaForce::get_ammo_damage_modifier("laser")`; the vanilla research's increments are uneven — +20/+20/+30/+40/+50/+70/+70% for levels 1–7 and +70% per infinite level | `[19, 20]` |
| Tooltip | lines in an entity's tooltip are added through a prototype's `custom_tooltip_fields` (since 2.0.59) or `LuaEntity::set_tooltip_field` (since 2.1.7); vanilla itself uses neither, and the documentation does not say in which tooltip section they show | `[23]` |
| Turret target | a turret's `LuaEntity::shooting_target` is readable and writable (only `nil` cannot be assigned); an assigned target is honoured at once and kept while valid and in range; out of range the engine drops it within 4–9 ticks; there is no target-selection event | `[26]` |
| Turret window | a relative-GUI widget anchored to `turret_gui` is shown when the window opens, but all four positions (`top`, `bottom`, `left`, `right`) land outside the frame | measured by the user in game `[27]` |

Also binding for testing: there is no `--headless` switch in 2.1.25, and the game's Lua has no `coroutine` and no `os` `[08, map Notes]`.

## 4. Approaches considered

### 4.1 Slowing attack speed — dropped

`StickerPrototype` carries only movement modifiers and `LuaEntity` has no attack-speed field; emulating it by reducing the slowed unit's damage, or by swapping units for slowed prototype clones, were both rejected by the user. Slow is movement-only `[01]`.

### 4.2 The hit hook — a `script` trigger effect in the beam's own action

Four candidates were compared `[04]`:

- **`on_entity_damaged`** — rejected: it does not fire on 0 damage (changelog 0.18.0), so the damage share at 0% would break the slow `[04]`; measured: it fires at 100% resistance (`20 -> 0`) but not at zero damage `[16]`.
- **Marker sticker** (`create-sticker` + `on_trigger_created_entity`) — rejected: the event names no cause, so the turret cannot be identified, and targets that take no stickers report nothing `[04]`; measured as a working fallback that reports nothing for demolishers `[16]`.
- **The turret's own action** (instant delivery with nested beam, the Tesla turret's structure) — rejected: it fires only when the turret acquires a target, not on every shot `[16]`.
- **Chosen: a `script` trigger effect in the beam's action** (`beam.action.action_delivery.target_effects`), handled in `on_script_trigger_effect`. It is independent of damage, resistances and shields, and fires exactly once per shot `[04]`; measured: 13 events in 500 ticks 40 ticks apart, `source_entity` = `cause_entity` = the turret, `target_entity` = the hit unit, identical without Space Age `[16]`.

### 4.3 The look — recoloured copies of the vanilla sprites, not tints

The first plan was tint-only ("graphics without new art" `[01]`), and research confirmed `tint` is valid on every beam, turret-body, sticker and icon layer, with recommended values computed from sampled vanilla art `[07]`. The look prototype's first round applied them and failed where it matters: a tint only darkens, so the head's gold accents went olive and the beam went thin and pale. The second round instead ships **recoloured copies of the game's own sprites** (hue-shifted by a script, shading untouched): the beam kept its brightness and volume, the head's accents turned properly blue. The indicator stays a tint — the vanilla slowdown-sticker sprite is near-white, so the tint alone gives it its colour. Vanilla prototypes are never modified; the mod points its own copies at the recoloured files `[11, prototypes/look/]`.

## 5. What the mod does

The decisions at a glance (each is detailed below and cited where it was made):

| Decision | Value |
|---|---|
| Damage share | startup setting 0–100%, default 10%; still slows at 0% `[01]`; shown as "Regular laser damage (%)" `[25]` |
| Slow curve | `slow = min(90%, slow power / max HP)`; without slow progression the slow power is 187.5 `[02, 17, 19]` |
| Slow progression | slow power = 187.5 × (1 + the laser damage bonus of the turret's force) × slow coefficient `[19, 20, 25]` |
| Slow coefficient | a startup setting that multiplies the slow power: 1 by default, 0.1 to 10; the damage is untouched `[25]` |
| Turret tooltip | one line, `Slow  187.5 / max HP` — the slow power; refreshed with the research `[23, 25]` |
| Target priority | the nearest enemy without an active slow within 35 tiles that no other turret has locked; locked until it dies or passes 35 tiles; otherwise as a regular laser turret `[26, 27]` |
| Off switch | none: the target priority is always on — no element can be placed in the turret window `[27]` |
| Cost of the priority | a check every 10 ticks, at most 6 searches per poll; a quiet fight and constant retargeting are indistinguishable from the mod without the priority (+0.03 ms per tick for 50 turrets), forced searching +0.12–0.14 ms `[27]` |
| Contribution lifetime | 1 s after the turret's last hit `[01]` |
| Stacking | contributions add, bounded by the cap `[01]` |
| Slow cap | 90% `[17]` |
| Slowed targets | any enemy unit; demolishers and worms shot but never slowed `[01, 14]` |
| Technology | after `laser-turret`; 500 of each of 4 packs; 30 s `[01]` |
| Range | 1.5 times the regular laser's: 36 against 24; derived from the regular laser `[19]` |
| Recipe, energy, rate of fire, hull, circuits | same as the regular laser `[01]` |
| Space platforms | not placeable `[01, 05]` |
| Turret quality | does not change the slow `[01]` |
| Locale | English only `[01]` |

### 5.1 The turret and its numbers

The slowing laser turret is a copy of the regular laser turret — same hull, energy, rate of fire and circuits — with five differences: its own beam (damage share + hook + look), its own research, the platform ban, 1.5 times the range and the slow on every hit `[01, 06, 19]`.

- **Damage share** (see 5.4) is the only damage difference.
- **Copy after Space Age's data-updates**: the copy is made in the mod's own `data-updates.lua` (Space Age, a dependency, has run its own by then) or in `data-final-fixes.lua`, which always runs last — or the copy misses Space Age's `heating_energy = "50kW"` on the vanilla turret `[06]`. The prototypes used `data-final-fixes.lua` `[11]`.
- **Range** — 1.5 times the regular laser's: at the data stage the copy multiplies its range (24 → 36) and the beam's max length (the beam delivery's `max_length`, 24 in vanilla too) by 1.5. The number is not hard-coded: if another mod changes the regular laser, the ratio holds `[19]`. For scale in 2.1.25: tesla 30, rocket turret 36, railgun turret 40.

### 5.2 The slow model

- Slow is computed from the unit's **max HP, quality included** — read with `entity.prototype.get_max_health(entity.quality)`; measured: a legendary medium biter reads 187.5 against 75 `[06, 09]`.
- **Slow curve** (the user's numbers, exact, without slow progression): `slow = min(90%, 50% × 375 / max HP)` — equivalently **base slow power = 187.5** `[02, 17, 19]`. Calibration: one turret slows a **big biter** (375 max HP) by 50%; anything up to 197 max HP reached the old 95% cap with one turret, up to ≈ 208 max HP reaches the 90% cap (arithmetic: 187.5 ÷ 0.9) `[02, 17]`.
- **Slow progression** `[19, 20, 25]`: **slow power = 187.5 × (1 + laser damage bonus) × slow coefficient**, so slow of one turret on a unit = min(90%, slow power / max HP). The slow coefficient is a startup setting, 1 by default; the cap is unchanged. The bonus is the turret's force's laser damage bonus — `force.get_ammo_damage_modifier("laser")`, the same number the Laser Weapons Damage research raises the turret's own damage by; the player-facing rule is "+X% laser damage = +X% slow power". Vanilla per level (identical with and without Space Age): levels 1–7 cumulatively +20, +40, +70, +110, +160, +230, +300%, then +70% per infinite level. The bonus is read when the hit lands, and a contribution keeps the slow computed at its hit — research that finishes mid-fight applies with the next shot. The cap, stacking and the contribution lifetime do not change. "Level" in the table is the number of completed levels of the series: levels 1–6 are the finite technologies, from the 7th on it is how many times `laser-weapons-damage-7` has been completed; with a slow coefficient of k every slow power in the table is multiplied by k. One turret's slow by research state:

  | Laser Weapons Damage | Laser damage bonus | Slow power | Big biter (375 max HP) | Behemoth (3 000 max HP) |
  |---|---|---|---|---|
  | not researched | 0% | 187.5 | 50% | 6.25% |
  | level 1 | +20% | 225 | 60% | 7.5% |
  | level 2 | +40% | 262.5 | 70% | 8.75% |
  | level 3 | +70% | 318.75 | 85% | 10.6% |
  | level 4 | +110% | 393.75 | 90% (the cap) | 13.1% |
  | level 5 | +160% | 487.5 | 90% | 16.25% |
  | level 6 | +230% | 618.75 | 90% | 20.6% |
  | level 7 | +300% | 750 | 90% | 25% |
  | level 10 | +510% | 1 143.75 | 90% | 38.1% |
  | level 22 | +1 350% | 2 718.75 | 90% | 90% (the cap) |

  A big biter is capped by one turret from level 4, a behemoth only from level 22, so the progression keeps the turret useful against large enemies without turning it into a freeze.
- **Contribution**: each turret's contribution lives **1 second** (60 ticks) after that turret's last hit on the unit; a turret fires every 40 ticks, so a firing turret keeps its contribution alive, and a contribution keeps the slow computed at its hit `[01, 09]`.
- **Stacking**: contributions of all slowing laser turrets on a unit **add up**, bounded by the slow cap; measured: two turrets on a behemoth biter give 6% + 6% → 12% `[01, 10]`.
- **Slow cap 90%** (was 95% when decided, lowered after the freeze finding): a medium biter at the cap crawls smoothly at a tenth of speed (0.2383 → 0.0234 tiles per tick) `[17, 10]`.
- The engine combines stickers of **different** types by multiplication and does not stack a same-type sticker, so the mod keeps one sticker prototype per slow percent-step and refreshes it by writing `time_to_live` `[03, 09]`.
- **Quality of the turret does not change its slow** `[01]`.

### 5.3 Targets

- The turret shoots at exactly what the regular laser shoots at (glossary: **target**). Every **enemy unit** is slowed: biters, spitters, wrigglers, strafers and stompers (spider-units take stickers — measured), and units from other mods, recognised by kind, not by a list `[01, 09]`.
- **Demolishers are shot but not slowed**: treated exactly as the regular laser treats them — the shot lands on a segment entity and deals no damage (100% laser resistance), the hook fires, the mod skips such targets silently: no sticker, no error `[14, 16, 10]`.
- **Worms**: shot and damaged, never slowed — stationary, no movement to slow `[01]`.

### 5.4 Settings

- **Damage share**: a **startup mod setting, 0–100%, default 10%**, shown as "Regular laser damage (%)" `[25]`. At 10% the turret deals 2 damage per shot (beam amount 1 × turret `damage_modifier` 2) against the regular laser's 20 (without research; with it the turret's damage and the regular laser's grow by the same bonus, so the share holds `[19]`). At **0% the damage effect is dropped from the beam but the turret still slows** — applying slow never depends on damage dealt; measured both ways `[01, 10, prototypes/end-to-end/data.lua]`.
- **Slow coefficient** `[25]`: a startup setting, default 1, range 0.1–10. It multiplies the slow power (the formula in 5.2); the damage is untouched. It is read at each hit — a startup setting cannot change during a game — and changing it restarts the game; the tooltip line (5.9) shows the power with it.

### 5.5 Technology

Own technology, **after the laser turret** (prerequisite `laser-turret`), costing **500 of each of** automation, logistic, military and chemical science packs, **30 s** per unit `[01]`; the prerequisite form is the research recommendation `[06]`.

### 5.6 Recipe, energy, range, rate, hull, circuits

Everything as the regular laser's, except the range `[01]`: recipe 20 steel plate + 20 electronic circuits + 12 batteries, 20 s, disabled until research `[06]`; 800 kJ per shot, buffer 801 kJ, input 9600 kW, drain 24 kW; **range 36 — 1.5 times the regular laser's (24)**, derived from it; the beam's max length is ×1.5 too `[19]`; cooldown 40 ticks; hull 1000; same circuit connection. The full pinned values are in section 8.

### 5.7 Platforms and quality

- **Not placeable on a space platform** — `surface_conditions = {{property = "gravity", min = 1}}` on the entity, set only behind the `space_travel` feature flag; the item, recipe and technology need nothing `[05]`.
- The quality mod is optional even with Space Age, so the mod must work with only `normal` quality in existence `[06, 15]`.

### 5.8 What one turret does to each enemy

Max HP from `[06]`, curve from `[02]` with the 90% cap `[17]` (computed; the big-biter, behemoth and stomper rows match ticket 02's table). The values are without slow progression (base slow power 187.5); with research each is multiplied by (1 + laser damage bonus) and capped — see the table in 5.2:

| Target | Max HP | Slow from one turret |
|---|---|---|
| small biter | 15 | 90% (cap) |
| medium biter | 75 | 90% (cap) |
| big biter | 375 | 50% |
| behemoth biter | 3 000 | 6.25% |
| small / medium / big / behemoth spitter | 10 / 50 / 200 / 1 500 | 90% (cap) / 90% (cap) / 90% (cap) / 12.5% |
| small / medium / big wriggler | 100 / 200 / 400 | 90% (cap) / 90% (cap) / 46.9% |
| medium / big strafer | 1 400 / 2 400 | 13.4% / 7.8% |
| medium / big stomper | 8 000 / 15 000 | 2.3% / 1.25% |
| demolishers (small / medium / big head) | 30 000 / 100 000 / 300 000 | shot, never slowed `[14]` |

Quality multiplies the unit's max HP by `1 + 0.3 × level` (×1.3/1.6/1.9/2.5), and the slow falls accordingly — measured: a legendary big biter (937.5 HP) gets 20% `[06, 10]`. The curve is defined for every max HP above zero, so modded enemies need no special cases `[02]`.

### 5.9 The turret's tooltip

Every slowing laser turret's tooltip (the box shown when the mouse hovers over the turret) carries one line: `Slow  187.5 / max HP` — the turret's slow power, the coefficient the slow is computed from (slow of one turret in percent = min(90%, slow power / max HP)), shown with the force's current laser damage bonus and the slow coefficient. Format: up to two decimals, no trailing zeros — 225 after Laser Weapons Damage level 1, 393.75 after levels 1–4, 618.75 after levels 1–6, 1143.75 after ten completed levels, 1275 after eleven. The 90% cap applies to the resulting percentage, not to the power, so the line is never capped. (The user first asked for "the current slow"; a percentage for one target was proposed and the user chose the coefficient tied to max HP instead `[23]`.)

- **Locale**: section `[tooltip]`, key `slowing-laser-turret-slow=Slow`; the line's value is plain text built by the mod.
- **Set**: when a turret is built by a player or a robot, or cloned (the events `on_built_entity`, `on_robot_built_entity`, `on_entity_cloned`); on the first tick after every load, for every turret (script-created turrets raise no build event); and lazily on a turret's first hit (safety net).
- **Refreshed**: by `on_research_finished`, but only when the force's laser damage bonus actually changed (compared with the remembered value), so the scan over the surfaces runs only for the few Laser Weapons Damage completions; any other research triggers nothing.
- **How**: `LuaEntity::set_tooltip_field{name, value, id}` (exists since 2.1.7). The field's id is kept per turret in `storage.tooltip[unit_number]`, so a refresh updates the existing line instead of adding one. Consequence: the mod now requires `"base >= 2.1.7"` (was 2.1.0).
- **Confirmed in game** (the user's screenshot, 28.11.2026): the line stands in the tooltip's status block, right under the status line ("Working"), above the "Turret" section — not in the "Effect" section. The section is the game's choice; the user decided to leave the line there.

### 5.10 Target priority

The turret always prioritises targets that have no active slow effect and locks onto one (the user's rule, confirmed `[26, 27]`). There is no off switch: 0.4.0 had a checkbox in the turret's window, but measured in game a relative-GUI widget anchored to the turret window is shown only outside the frame — all four positions (`top`, `bottom`, `left`, `right`) land outside it — so the user cancelled the switch: the target priority with locking is the turret's permanent behaviour `[27]`. "Slowed" = the unit wears one of the mod's stickers (`slowing-laser-turret-slow-…`). Every 10 ticks every tracked turret is checked: if it holds a valid locked target within 35 tiles, nothing happens (if the engine dropped it, it is asked for again, at most 3 polls); otherwise the turret adopts the engine's own target when that is an un-slowed, unclaimed enemy unit in range, or searches — one area query of 72×72 tiles, taking the nearest enemy unit (`unit` or `spider-unit` of a force hostile to the turret's) within 35 tiles that is not slowed and not the locked target of another turret, and writes it to `turret.shooting_target`. The target lock ends when the target dies or goes beyond 35 tiles. If nothing qualifies, the turret behaves exactly like a regular laser turret. At most 6 area searches per poll (`QUERY_BUDGET`); turrets that wait are served oldest first. 35 tiles is one tile inside the turret's range of 36.

Measured behaviour (`scenarios/priority-test`, `tests/run-base-priority-test.log`, `tests/run-sa-priority-test.log`; identical with and without Space Age; 18 checks green, enemies held in place):

  | Situation | Measured |
  |---|---|
  | taking and keeping | the turret takes the nearest un-slowed unit and keeps it (9 hits in 370 ticks, none on the two other units) |
  | a nearer newcomer | does not break the lock (0 hits on it in 200 ticks) |
  | the locked unit dies | an un-slowed unit is taken over a nearer pre-slowed one — the first hit lands 5–6 ticks later; the slowed one is never targeted and never hit |
  | the locked unit walks away | released when it passes 35 tiles; the next un-slowed unit is taken at the next poll (9 ticks after the crossing) |
  | built from a ghost | the turret gets the priority too — revived from a tags-less ghost, with its nearest unit V1 pre-slowed and V2 un-slowed next to it, it is tracked by the mod from its first hit (≈ tick 1441), is assigned V2 at the next poll, the engine reports V2 from tick 1481 (it had to turn), then 0 contradicting samples to 1699; 5 hits on V2, 1 on V1 |
  | two turrets, two units in both ranges | they take two different units (7 and 6 hits) |

Measured cost (`scenarios/priority-cost`, `tests/run-base-priority-cost.log`; 50 turrets, 150 big biters held in place, wall time from the log timestamps; 0.4.1):

  | Phase | ms per tick |
  |---|---|
  | settling (ticks 0–400) | 0.650 |
  | steady, all locked (400–2400) | 0.693 |
  | constant loss of targets, re-targeting (2400–4800) | 0.666 |
  | forced searching, the budget throttling (4800–7200) | 0.810 |

  A quiet fight and constant retargeting are indistinguishable from the mod without the priority — the "switches off" reference stays the 0.4.0 measurement, 0.598 against 0.630 on and steady: +0.03 ms per tick, 0.2% of a 16.7 ms frame; the logic itself did not change. A search costs about 0.2 ms on a nearly empty map, the worst-case spike about 1.2 ms per poll tick. For comparison, the prototype's rule without locking cost 0.25 ms per tick at 13 searches per poll.

Nothing is left to confirm for the interface — it is cancelled; what was measured in game stands: the turret copy opens the vanilla turret window (status "Working", the preview, "Target priorities", "Ignore unlisted targets"; two screenshots), and a widget anchored to it lands outside the frame. Only how the behaviour feels in game remains for the user to judge.

## 6. The proven mechanics

Every claim below was measured headlessly on 2.1.25 and has a log.

- **Hook** (`prototypes/beam-hook-2/`, `run-base.log`, `run-sa.log` `[16]`): the `script` effect in the beam's action raises `on_script_trigger_effect` exactly **once per shot** — 13 events in 500 ticks, 40 ticks apart (ticks 20, 59, 99, …); `source_entity` and `cause_entity` are **the turret**, `target_entity` is **the hit unit**; it fires with the damage at 0 and against 100% laser resistance (damage events read `20 -> 0`); identical without Space Age. Against a demolisher the turret hits a **segment** entity (type `segment`) and the hook names it.
- **Stickers** (`prototypes/sticker-stacking-2/`, `run-sa.log` `[09]`): `surface.create_entity{name, position, target, cause}` attaches; the sticker shows in `unit.stickers` with `time_to_live` counting down. Measured speeds (tiles per tick, baseline → slowed, ratio):

  | Unit | Sticker | Baseline | Slowed | Ratio |
  |---|---|---|---|---|
  | small biter | 95% | 0.1992 | 0.0078 | 0.04 |
  | medium biter | 50% | 0.2383 | 0.1120 | 0.47 |
  | medium biter | 95% | 0.2383 | 0.0084 | 0.04 |
  | big biter | 10% | 0.2266 | 0.1941 | 0.86 |
  | behemoth biter | 5% | 0.2969 | 0.2698 | 0.91 |
  | medium spitter | 50% | 0.1641 | 0.0764 | 0.47 |
  | medium wriggler | 50%, kept alive | 0.1797 | 0.0898 | 0.50 |
  | medium strafer (`spider-unit`) | 50%, kept alive | 0.2897 | 0.1178 | 0.41 |
  | medium stomper (`spider-unit`) | 50%, kept alive | 0.2809 | 0.0876 | 0.31 |

  The ratios differ from the sticker's modifier by a few hundredths because each window includes the unit's start-up; the spider-units' stepping gait makes theirs rougher. Spider-units accept stickers; a script-created sticker is always of normal quality.
- **Stacking** (`prototypes/end-to-end/`, `run-sa.log` `[10]`): different sticker types **multiply** in the engine (50% + 50% → quarter speed, 0.0550 against 0.2383 `[09]`); two turrets on one behemoth: 6% then 12% — contributions add `[10]`.
- **Expiry** (`[09, 10]`): without a refresh the sticker is gone at tick 61 and speed is back to baseline; writing `time_to_live` every 30 ticks keeps the slow as long as the mod refreshes. End to end: a second turret destroyed mid-slow leaves 12% while its contribution lives, then 6% from the survivor, then 0% — the 1 s lifetime after a turret's destruction holds.
- **Indicator** (`[18, 10]`): the frost sticker is kept as the sign of a slowed unit and **disappears the moment the slow ends** — the mechanism refreshes it on every hit and destroys it when the last contribution expires; a sticker also expires by itself if refreshing stops.
- **Damage share** (`[10]`): at 0% — exactly 50% slow on a big biter, no damage; at 10% — same slow plus 2 damage per hit (20 hook hits = 20 damage events of 2.000).
- **Demolisher skip** (`[16, 10]`): 9 hook hits on its segments, all skipped — no sticker, no error; the demolisher is otherwise treated exactly as by the regular laser `[14]`.
- **Cost** (`prototypes/end-to-end/`, `run-cost.log` `[10]`): 300 units kept slowed for 3600 ticks through 27 300 hits cost 0.24 s of simulation on top of 0.87 s unslowed — ≈ 0.07 ms per tick, 9 µs per hit. Negligible.
- **Cap behaviour** (`[10, 17]`): crawl is smooth up to 92% (0.0469 at 80%, 0.0234 at 90%, 0.0156 at 92% vs 0.2383 unslowed); at 94–95% a unit alternates crawling and standing, and a capped medium biter stood still for 3300 ticks under real fire — the reason for the 90% cap.
- **Range and progression** (`scenarios/mechanics-test`, `tests/run-base-mechanics-test.log`, `tests/run-sa-mechanics-test.log`; identical with and without Space Age `[20, 22]`): a worm 30 tiles from the turret is shot (8 shots in 300 ticks), one at 40 tiles gets no shot in 300 ticks; the laser damage bonus reads as vanilla's, on the same tick as the research: +20% after level 1, +110% after levels 1–4, +230% after levels 1–6, +510% after ten completed levels; damage per hit 2 / 2.4 / 4.2 / 6.6 / 12.2; a big biter 60% at level 1 and the 90% cap from level 4; a behemoth 21% at level 6 and 38% at level 10. The infinite technology reads `level` 7 before any research, and writing `level = N` credits N − 7 completions: `level = 10` gave bonus 4.4, for which the mod, by its rule, gave the behemoth 34%, so the test sets ten completed levels with `level = 11`. The load test reads the range of 36 and the beam's `max_length` of 36.
- **Tooltip and slow coefficient** (`scenarios/tooltip-test`, `tests/run.sh base tooltip-test` and `sa`; with a coefficient: `tests/run.sh base tooltip-test 2` and `0.5`, also `sa`; `tests/run-base-tooltip-test.log`, `tests/run-sa-tooltip-test.log`, `tests/run-{base,sa}-tooltip-test-c2.log`, `tests/run-{base,sa}-tooltip-test-c0.5.log`; identical with and without Space Age `[23, 25]`): the line reads `187.5 / max HP` with no research, 225 after level 1, 393.75 after levels 1–4, 618.75 after levels 1–6, 1143.75 after ten completed levels, 1275 after `laser-weapons-damage-7.level = 12`; exactly one field on every turret at every step; a script-made turret gets the line on the first tick, a turret made later on its first hit, a clone at once; an unrelated research changes nothing; after `clear_tooltip_fields()` the next bonus change restores exactly one line; the game returns the field's `name` as the LocalisedString table it was given (`{"tooltip.slowing-laser-turret-slow"}`), the first field's id is 1. Coefficient 2: the line `375 / max HP`, a big biter slowed to the 90% cap (100% computed), damage per hit 2.0; after level 1 the line 450, after levels 1–4 787.5, after levels 1–6 1237.5, after `.level = 12` 2550. Coefficient 0.5: the line `93.75 / max HP`, a big biter 25%, damage per hit 2.0; 112.5, 196.88 (196.875 rounded to two decimals), 309.38, 637.5. The load test additionally checks the slow coefficient's default 1; the mechanics, platform and whole-mod-set (about 240 mods) runs stay green with the new code. Confirmed in game (the user's screenshot): with research giving +370% laser damage, the turret's line read `Slow: 881.25 / max HP` (187.5 × 4.7) while the "Effect" section of the same tooltip read "Damage: 2 + 7.4" (2 + 7.4 = 2 × 4.7): the line and the damage agree; the item's tooltip has no such line — only a placed turret does.
- **Target priority** (`scenarios/priority-test`, `tests/run.sh base priority-test` and `sa`, `tests/run-base-priority-test.log`, `tests/run-sa-priority-test.log`; identical with and without Space Age `[26, 27]`): engine facts — a target written to `turret.shooting_target` is honoured at once (first hit 5–10 ticks later) and kept while valid and in range (399 of 400 ticks); an out-of-range assignment is dropped within 4–9 ticks without blocking the turret; after the target dies the turret re-targets by itself within 5–16 ticks; the 2.1 per-turret priority list holds enemy types (`priority_targets`, `set_priority_target`, `ignore_unprioritised_targets`), and there is no target-selection event. The built rule (5.10) measures green over 18 checks (enemies held in place): the nearest un-slowed unit is taken and kept (9 hits in 370 ticks, none on the two other units); a nearer newcomer does not break the lock (0 hits in 200 ticks); when the locked unit dies, an un-slowed unit is taken over a nearer pre-slowed one (first hit 5–6 ticks later; the slowed one never targeted, never hit); a locked unit passing 35 tiles is released and the next un-slowed unit is taken at the next poll (9 ticks after the crossing); a turret revived from a tags-less ghost gets the priority too — tracked from its first hit (≈ tick 1441), assigned the un-slowed unit at the next poll, the engine reporting it from tick 1481 (it had to turn), then 5 hits on it and 1 on the pre-slowed one; two turrets with both units in both ranges take two different units (7 and 6 hits) — the full table in 5.10.
- **Cost of the priority** (`scenarios/priority-cost`, `tests/run.sh base priority-cost`, `tests/run-base-priority-cost.log` `[27]`; 50 turrets, 150 big biters held in place, wall time from the log timestamps; 0.4.1): settling (0–400 ticks) 0.650 ms per tick; steady, all locked (400–2400) 0.693; constant loss of targets with re-targeting (2400–4800) 0.666; forced searching with the budget throttling (4800–7200) 0.810 — a quiet fight and constant retargeting are indistinguishable from the mod without the priority (the 0.4.0 reference: switches off 0.598 against 0.630 on and steady, +0.03 ms per tick, 0.2% of a 16.7 ms frame; the logic did not change); a search costs about 0.2 ms on a nearly empty map, a worst-case spike of about 1.2 ms per poll tick. For comparison, the prototype's rule without locking cost 0.25 ms per tick at 13 searches per poll. The cost table in 5.10.

## 7. The look

As built in the look prototype, second round (`prototypes/look/`, its `README.md`, `data-final-fixes.lua`; ticket 11 `[11]`):

- **Beam**: the mod's own beam copy points its red `laser-body`/`laser-end` layers at recoloured copies of the vanilla sheets (`graphics/beam/slowing-beam-body.png`, `slowing-beam-end.png`) — sky blue, same brightness and volume as vanilla, white-hot core. The ground glow tint `{0.1, 0.35, 0.7}` replaces the vanilla red `{0.5, 0.05, 0.05}`; the light layers are white sprites.
- **Head — "winter" (the user's choice)**: recoloured copies of the vanilla laser-turret head sheets (`graphics/turret/head-winter-raising.png`, `-shooting.png`, `-shooting-light.png`). The head must read as blue at in-game size in every state — folded, rising, firing — and with its glow off, so every pixel of the head is recoloured: the gold accents become a clear steel blue (hue 210°, saturation at least 0.42), the white shell an icy white-blue, the dark metal gets a cool cast, the muzzle glow turns blue. **The mask layers are removed** from the turret's animations: a layer with `flags = {"mask"}` and `apply_runtime_tint = true` is painted in the **force's colour** (the player force's is yellowish), and it lay over the recoloured shell, which made the head look vanilla whenever the beam's glow was off (the user's own diagnosis). The base frame and the shadows (`draw_as_shadow`) stay untouched `[07, 11]`.
- **Icon**: a recoloured copy of the vanilla item icon (`graphics/icons/icon-winter.png`), used with `icon_size = 64` (the art is 120×64; 256 would not match it) `[11]`.
- **Indicator**: the vanilla `slowdown-sticker` animation **tinted sky blue** `{0.55, 0.8, 1.0, 0.694}` — the sprite is near-white, so the tint alone colours it `[07, 11]`; kept as frost, shown exactly while slowed `[18]`.
- All sprites are hue-shifted copies of the game's own files, shading untouched; the tint-only route was abandoned for the reasons in 4.3 `[11]`. The user saw it in game over four rounds and each time named what was still wrong: the beam too thin, the head keeping its gold, the head looking vanilla with the glow off — the force-coloured mask, the user's own diagnosis. Of the final version the user wrote: "Теперь цвет тот, что нужен" — the colour is the one wanted `[11]`.
- **The recolouring script is kept**: `prototypes/look/tools/recolor.py` reads the game's files and reproduces every PNG above pixel for pixel (verified). It moves into the mod's tooling; with the item-icon rule it also makes the technology icon.

## 8. Vanilla reference values

Pinned for 2.1.25 from the local data `[06]`; the mod derives its numbers from these.

**The regular laser turret** (`base/prototypes/entity/turrets.lua:590-735` unless noted):

| Part | Values |
|---|---|
| Entity | `electric-turret`; max health 1000; cooldown 40 ticks; range 24; beam delivery `max_length = 24`; `damage_modifier = 2`; `ammo_category = "laser"`; 800 kJ per shot; buffer 801 kJ; input 9600 kW; drain 24 kW |
| Beam | `laser-beam`, 10 laser damage per `damage_interval = 20`; duration 40; shared with an equipment and a flying robot → **the mod needs its own beam copy** |
| Item | subgroup `turret`; stack size 50; weight 40 kg |
| Recipe | 20 steel plate, 20 electronic circuit, 12 battery; 20 s; disabled until research; no category set |
| Technology | prerequisites `laser` + `military-science-pack`; 150 of each of automation, logistic, military, chemical packs; 30 s |
| Space Age | adds `heating_energy = "50kW"` in `space-age/base-data-updates.lua:128` |

**Laser Weapons Damage** (`base/prototypes/technology.lua:972-1190`): `laser-weapons-damage-1…6` are finite, `-7` has `max_level = "infinite"` and `count_formula = "2^(L-7)*1000"`; the effect is `ammo-damage` for the category `laser` with modifier 0.2, 0.2, 0.3, 0.4, 0.5, 0.7, 0.7. Cumulative bonus after levels 1–7: 0.2, 0.4, 0.7, 1.1, 1.6, 2.3, 3.0, then +0.7 per level. Without Space Age levels 5–7 also carry `beam` (0.4/0.6/0.3) and `electric` (0.7/0.7) effects, which Space Age removes (`space-age/base-data-updates.lua:475-501`); they do not touch the `laser` category. Read at runtime with `force.get_ammo_damage_modifier("laser")` `[20]`. Measured: the infinite technology reads `level` 7 before any research, and writing `level = N` credits N − 7 completions `[20]`.

**Enemy max HP** (normal quality) `[06]`: biters small/medium/big/behemoth 15/75/375/3000; spitters 10/50/200/1500; wrigglers 100/200/400; strafers 1400/2400; stompers 8000/15000; demolisher heads 30 000/100 000/300 000 (type `segmented-unit`). No biter or spitter resists laser; demolishers have 100% laser resistance on head and body.

**Quality**: max-HP multiplier `1 + 0.3 × level`; levels 1/2/3/5 (uncommon/rare/epic/legendary) → ×1.3/×1.6/×1.9/×2.5; runtime read: `entity.prototype.get_max_health(entity.quality)` `[06]`.

**Tooltip fields** (`research/tooltip-fields.md` `[23]`): `Prototype::custom_tooltip_fields` (since 2.0.59; `CustomTooltipField`: `name` and `value` required, `order` defaults to 100); `LuaEntity::set_tooltip_field`, `get_tooltip_field(s)`, `clear_tooltip_field(s)` (since 2.1.7; `RuntimeTooltipField = {id?, name, value, order?}`). The game returns `name` as the same LocalisedString table it was given. Unused by vanilla — no shipped example to copy.

**Turret target** (`research/turret-target-priority.md`, `research/turret-gui-switch.md` `[26, 27]`): `LuaEntity::shooting_target` — readable and writable, only `nil` cannot be assigned. Measured: a written target is honoured at once (first hit 5–10 ticks later) and kept while valid and in range (399 of 400 ticks); an out-of-range assignment is dropped within 4–9 ticks without blocking the turret; after the target dies the turret re-targets by itself within 5–16 ticks. The 2.1 per-turret priority list holds enemy types (`priority_targets`, `set_priority_target`, `ignore_unprioritised_targets`); there is no target-selection event. The relative GUI: `player.gui.relative`, the anchor `GuiAnchor{gui = defines.relative_gui_type.turret_gui, position = defines.relative_gui_position.top, name = …}` `[27]`. Measured in game (the user's screenshots): the copy has the vanilla turret window — status "Working", the preview, "Target priorities", "Ignore unlisted targets"; the mod's widget did appear when the window opened, but `top` put it above the window frame, and `bottom`, `left` and `right` also land outside it — all four positions are outside. Lesson from a 0.4.0 crash: `event.mapping` and the like are lazy userdata dictionaries — never iterate them (`pairs` raises "table expected, got userdata"), index them by key (`mapping[entity_number]`); a handler that cannot run in a headless test is wrapped in `pcall` and logs `[27]`.

**Three warnings** `[06]`: (1) the mod needs **its own beam copy** — the vanilla beam is shared; (2) **copy the turret after Space Age's data-updates** (in `data-updates.lua`), or `heating_energy` is missed; (3) scale the beam delivery's `max_length` together with the range — or the beam ends at the old range `[19]`.

## 9. Packaging, Space Age, platforms

- **`info.json`**: `"name": "slowing-laser-turret"`, `"title": "Slowing Laser Turret"`, `"version": "1.0.0"`, `"factorio_version": "2.1"`; `"dependencies": ["base >= 2.1.7", "? space-age"]` — 2.1.7 because the tooltip line needs `LuaEntity::set_tooltip_field` `[23, 25]`; once `dependencies` is given, `base` must be listed; **no `*_required` flag** may be set (each would require owning the expansion); do **not** declare `space_travel_required` `[08]`. Since release 1.0.0 the file also carries `"description"` ("A support laser turret that slows the enemies it hits: 1.5x range, more slow with Laser Weapons Damage research, and it always goes for enemies that are not slowed yet." — the locale's `[mod-description]` section carries the same text) and `"homepage": "https://github.com/versuffer/factorio-mod-slowing-laser-turret"`.
- **The portal zip**: `tools/package.sh` builds `dist/<name>_<version>.zip` (for the release, `dist/slowing-laser-turret_1.0.0.zip`); the name and version are read from `info.json`. It stages into **one top-level folder**, `slowing-laser-turret_1.0.0/`, an allow-list only: mandatory `info.json`, `settings.lua`, `data.lua`, `data-final-fixes.lua`, `control.lua`, `locale/`, `graphics/`; optional `thumbnail.png`, `changelog.txt`. It then validates the staged `info.json` (its name and version must match the folder name) and the allow-list (nothing outside it), zips **from the parent folder** — zipping from inside would drop the top-level prefix — then checks the archive: exactly one top-level folder and no `__MACOSX`/`.DS_Store`/`.git` entries, and prints size and SHA-256. Left out on purpose: `scenarios/` (the portal rejects test scenarios), `tests/`, `tools/`, `docs/`, `.scratch/`, `images/`, `GLOSSARY.md`, `AGENTS.md`, and the install/uninstall scripts. `/dist/` is git-ignored — the zip is not stored in git; it is rebuilt from the sources.
- **Folder**: `{mod-name}` or `{mod-name}_{version}` in the game's `mods/` folder, or a symlink to the project folder — proven to load; `"enabled": true` in `mod-list.json`. Suggested mod name `slowing-laser-turret` (research/packaging-rules.md, recommendation).
- **Prototype names**: unique per type; clashes fail silently, so prefix every prototype and setting with the mod name `[08]`. Since the second edition the prefix is `slowing-laser-turret-`: the entity, item, recipe and technology `slowing-laser-turret`; the beam `slowing-laser-turret-beam`; the stickers `slowing-laser-turret-slow-01…90`; the beam's script effect `slowing-laser-turret-hit`; the settings `slowing-laser-turret-damage-share` and `slowing-laser-turret-slow-coefficient` `[19, 25]`.

**Renaming (second edition)**: until 0.1.0 everything was named `slowing-laser`; the second edition renames it everywhere by the user's decision `[19]`. To a save made with 0.1.0 the renamed mod is another mod — the save reports `slowing-laser` missing and its placed turrets stay as markers of a missing mod; no migration is written. The effort folder `.scratch/slowing-laser/` and tickets 01–18 keep the old name as history.

- **Locale**: English only `[01]`; `locale/en/<any name>.cfg`, UTF-8 without BOM, sections `[entity-name]`, `[entity-description]`, `[item-name]`, `[recipe-name]`, `[technology-name]`, `[technology-description]`, `[mod-name]`, `[mod-description]`, `[mod-setting-name]`, `[mod-setting-description]` `[08]`. Tooltip keys may live in any section; the mod uses `[tooltip]` `[25]`.
- **Platform ban**: on the entity only — `surface_conditions = {{property = "gravity", min = 1}}`, written only when `feature_flags["space_travel"]` is set; without it the entity stays unrestricted (no platforms exist without Space Age). There is no collision-mask route; item, recipe and technology need nothing; the player sees "`__1__` can't be built on this surface." `gravity min = 1` is the agent's call (vanilla's condition for vehicles and rails) and may be vetoed `[05]`.
- **Without Space Age, both states** `[15]`: (A) no expansion owned — none of the four mods runs; (B) expansion owned, `space-age` off, `quality`/`elevated-rails`/`recycler` on. Whatever needs `space-age` or `quality` sits behind feature flags; the load-test covers both states.
- Placement paths in game (ghost, blueprint paste, upgrade planner, fast-replace, hub auto-build) were not exercised by any prototype; the upgrade-planner bypass was fixed in 2.1.18 — worth covering in the builder's tests `[05]`.

## 10. How to test it

**The recipe that works on this machine** (2.1.25) `[08, map Notes]`: close the game first; run

```
factorio --test-scenario <mod>/<scenario> --mod-directory <temp mods folder> --test-ticks 30000
```

- The scenario runs **headless, without a window and at full speed** (thousands of ticks in seconds) until a script calls `script.finish_test(passed)`; `--test-ticks N` is the time limit; exit code 0/1. There is **no `--headless` switch**.
- The temp mods folder holds a symlink named after the mod plus a hand-written `mod-list.json`; **the four Space Age mods (`space-age`, `quality`, `elevated-rails`, `recycler`) must be listed explicitly with `enabled: false`** for a run without Space Age — a mod missing from the list is switched on automatically.
- The release zip is checked differently from the test scenarios: by unpacking it into a temporary mods folder and creating a map with only it and `base` — the lead's step after the build (see section 13); for 1.0.0 it passed on 29.11.2026 in both Space Age states (exit code 0, no errors).
- `prototypes/run-all.sh` runs every prototype's `run.sh` twice (base, `sa`), refuses to start when Factorio is running, and appends everything to `run-all.log`. **The user launches the game, or the parent agent runs `run-all.sh`; builders never launch the game themselves** `[map Notes]`. What needs eyes (the look) the user checks in game and sends screenshots.
- The mod's own tests run through `tests/run.sh [base|sa] [scenario] [slow-coefficient]` `[25]` — for the priority scenarios: `tests/run.sh base priority-test` (and `sa`), `tests/run.sh base priority-cost` `[27]`.

**The 2.1 gotchas** (map Notes):

| Gotcha | Fact |
|---|---|
| Tick registration | `script.on_tick` does not exist — use `script.on_event(defines.events.on_tick, …)` |
| Game Lua | no `coroutine`, no `os`; time whole runs from the shell |
| `hidden` | an entity property, not a flag |
| Commands | `unit.commandable.set_command{type = defines.command.go_to_location, …}`; `commandable` is nil for segmented units |
| Stickers | `unit.stickers` is nil when the unit has none |
| Minability | `LuaEntity::minable` is read-only |
| Stopping a turret | write `disabled_by_script` (`active` is read-only; a turret keeps firing at a target that turned indestructible after acquisition) |
| Beams | edits go in `beam.action.action_delivery.target_effects` |
| Masks | a layer with `flags = {"mask"}` and `apply_runtime_tint = true` is painted in the force's colour — remove such layers from a recoloured copy, or the force colour covers the recolouring |
| Land for tests | `surface.request_to_generate_chunks(position, radius)` + `force_generate_chunk_requests()`; radius 50 suffices, 100 costs ≈ 100 s |
| `--test-scenario` and startup settings | `mod-settings.json` in the mod directory is ignored and deleted; changing `default_value` at the data stage has no effect; what works is a helper mod whose `settings.lua` changes the default at the settings stage `[25]` |
| `game.players`, `game.forces`, `game.surfaces` | userdata: `pairs` works, `next` and `#` do not `[27]` |
| A player in a test scenario | there is none (`game.player` is nil outside console commands, no API creates one) — the interface and events needing `by_player` are checked by the user in game `[27]` |
| `on_entity_settings_pasted` | cannot be raised by script `[27]` |
| `script_raised_revive` | the event name has no `on_` prefix `[27]` |
| Lazy dictionaries in events (`event.mapping` and the like) | userdata: cannot be iterated, only indexed by key `[27]` |
| Handlers that cannot run in a headless test | wrap in `pcall` with a log line: a failure of an optional feature must never stop the game `[27]` |

**What each test must show**:

- `prototypes/beam-hook-2/` (`run-base.log`, `run-sa.log`): one trigger per shot; turret as source and cause, unit as target; fires at zero damage and 100% resistance; segment entity for a demolisher; same with and without Space Age `[16]`.
- `prototypes/sticker-stacking-2/` (`run-sa.log`): the ratio table; different types multiply, same type does not stack; `time_to_live` refresh; spider-units accept stickers; demolisher refusal text; legendary units: more HP, same speed `[09]`.
- `prototypes/end-to-end/` (`run-base.log`, `run-sa.log`, `run-cost.log`, `run-noload.log`): 50% on a big biter at 0% and 10% share; stacking and the 1 s lifetime through a turret's destruction; quality-scaled HP; demolisher skip; no attach errors; cost `[10]`.
- `prototypes/look/` (`run-base.log`, `run-sa.log`): three turrets and three biters built; indicator stickers 2, 1, 1, 2 at seconds 7, 11, 14 and 19 — the indicator disappears one second after the third turret stops firing `[11, 18]`.
- `scenarios/tooltip-test` (`tests/run.sh base tooltip-test` and `sa`; with a coefficient: `tests/run.sh base tooltip-test 2` and `0.5`, also `sa`) (`tests/run-base-tooltip-test.log`, `tests/run-sa-tooltip-test.log`, `tests/run-{base,sa}-tooltip-test-c2.log`, `tests/run-{base,sa}-tooltip-test-c0.5.log`): the line reads 187.5 / max HP with no research, 225 after level 1, 393.75 after levels 1–4, 618.75 after levels 1–6, 1143.75 after ten completed levels, 1275 after `laser-weapons-damage-7.level = 12`; exactly one field on every turret at every step; set on the first tick for a script-made turret, on the first hit for a turret made later, at once for a clone; an unrelated research changes nothing; after `clear_tooltip_fields()` the next bonus change restores exactly one line; `name` comes back as the given LocalisedString table, the first field's id is 1. Coefficient 2: 375 / max HP, a big biter at the 90% cap (100% computed), damage per hit 2.0, then 450 / 787.5 / 1237.5 / 2550; coefficient 0.5: 93.75 / max HP, a big biter 25%, damage per hit 2.0, then 112.5 / 196.88 (196.875 rounded to two decimals) / 309.38 / 637.5 `[25]`.
- `scenarios/priority-test` (`tests/run.sh base priority-test` and `sa`) (`tests/run-base-priority-test.log`, `tests/run-sa-priority-test.log`): 18 checks green, enemies held in place — the nearest un-slowed unit is taken and kept; a nearer newcomer does not break the lock; when the locked unit dies, an un-slowed unit is preferred over a nearer pre-slowed one; a locked unit is released past 35 tiles and the next un-slowed unit is taken at the next poll; a turret built from a tags-less ghost gets the priority too (assigned the un-slowed unit at the next poll, 5 hits on it, 1 on the pre-slowed one); two turrets take two different units (the table in 5.10) `[26, 27]`.
- `scenarios/priority-cost` (`tests/run.sh base priority-cost`) (`tests/run-base-priority-cost.log`): the cost table in 5.10 — settling (0–400 ticks) 0.650, steady all locked (400–2400) 0.693, constant retargeting (2400–4800) 0.666, forced searching (4800–7200) 0.810 ms per tick; about 0.2 ms per area search `[27]`.
- A builder's own tests should additionally show: the mod loads in **both** without-Space-Age states; the platform ban refuses placement through the placement paths `[05]` lists as unverified; the indicator appears and disappears with the slow; the load test checks the prototype and setting names under the new prefix, the range of 36 and the slow coefficient's default 1; the mechanics test additionally shows: a target at 30 tiles is shot, one at 40 is not; the laser damage bonus reads as vanilla's at levels 1, 4, 6 and 10; the slow and the damage per hit grow with the research (the table in 5.2) `[22]`.

## 11. What is left to the builder

Each item is small enough for a sensible builder to decide without changing what gets built:

1. **Internal prototype names** — prefix with the mod name (clashes fail silently `[08]`); since the second edition the prefix is `slowing-laser-turret-` (renamed everywhere, `[19]`); suggestions in research/packaging-rules.md.
2. **The sticker step and rounding** — the prototypes used 1% steps (`e2e-slow-01`…`-95`, `prototypes/end-to-end/data.lua`); the curve produces values like 6.25% and 2.3%, so the step and the rounding rule are the builder's.
3. **The technology icon** — a recoloured copy of the vanilla technology icon, like the turret icon `[11]`.
4. **Locale strings** — English only; layout per section 9.
5. **The recipe copy method** — deep-copying entity, item and recipe from `data.raw` is the research recommendation, not a cited rule `[06]`.
6. **How the recoloured sprites are generated** — the script exists: `prototypes/look/tools/recolor.py` reproduces the PNGs of `prototypes/look/graphics/` pixel for pixel. The builder moves it into the mod's tooling and uses it, with the item-icon rule, for the technology icon.
7. **What happens to a save when the mod is removed** — unspecified.
8. **The order of effects in the beam's action** — the prototypes put the `script` effect first, damage second (vanilla puts the chain effect first "in case the beam kills the target" `[16]`); keep or revisit.
9. **Agent's calls the user may still veto**: the slow cap bounds **slows from slowing laser turrets only** — other sources (Tesla turrets, other mods) combine by the engine's rules `[01]`; and `gravity min = 1` as the platform-ban condition `[05]`.
10. **The minimum `base` version** — resolved: raised to `"base >= 2.1.7"` (was 2.1.0), justified by the 2.1.7 changelog line "Added LuaEntity::set_tooltip_field…" `[25]`.
11. **When the progression bonus is read** — at every hit; a contribution keeps the slow computed then (the builder's decision, `[19, 22]`).
12. **Where in the tooltip the line appears** — resolved: in the tooltip's status block, right under the status line ("Working"), above the "Turret" section; the section is the game's choice, and the user decided to leave the line there (confirmed in game, the user's screenshot `[23, 25]`).
13. **The turret's window** — resolved: measured — the copy has the vanilla turret window; a relative-GUI element is placed only outside it — the switch is cancelled `[27]`.

## 12. Open points

None. Every decision the map holds is settled; the last one was the head's shade and the recolouring of its yellow part `[11]`. The second edition last settled the progression rule, how far the renaming goes, and how the range is derived `[19]`. The later addition settled the tooltip line with the slow coefficient and the coefficient setting itself `[23, 25]`. The target priority is decided and built in 0.4.0 `[26, 27]`. The interface part is cancelled; no mandatory in-game checks remain `[27]`.

## 13. Publishing

Release 1.0.0 (29.11.2026, commit `087c5d6`): the mod version was raised to 1.0.0, and the player-facing texts were written — `README.md` (the thumbnail, the pitch, Features, how the slow works, Settings, Target priority, Compatibility 2.1.7+, Installation, the repository link), `changelog.txt` in Factorio's format (eight feature lines) and the new description — the `description` in `info.json`, carried word for word by the locale's `[mod-description]` section; the `homepage` field was added. **The player-facing texts — the README, the description, the changelog — never mention tests; the user's decision.** No license has been chosen yet: the README has no license section, and the user will pick one on the portal at upload time. Uploading the zip and choosing the license are the user's steps; the zip is built by `tools/package.sh` (section 9) and checked by unpacking and map creation (section 10) — the check and the 1.0.0 load test passed on 29.11.2026 in both Space Age states.
