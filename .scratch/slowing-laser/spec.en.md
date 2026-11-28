# Slowing Laser — specification (reference copy)

**Reference copy.** The authoritative specification is the Russian `spec.md` next to this file; the user read and approved that one on 2026-11-28. If the two ever differ, `spec.md` is right.

Written for [ticket 12](issues/12-write-spec-draft.md), approved in [ticket 13](issues/13-approve-spec.md). Written 2026-11-28 against Factorio 2.1.25.

**How to read the citations.** `[NN]` = `issues/NN-….md` (a resolved ticket; its `## Answer` is a decision or a measured fact). `research/….md` = findings with full API/data citations. `prototypes/<slug>/` = the throwaway prototype mods; every measured claim cites the folder and its `run-*.log`. Terms are used exactly as in `GLOSSARY.md` at the repo root.

## 1. Intent and why

The mod adds one new turret, the **slowing laser**: a sibling of the regular laser that trades damage for control — it deals a fraction of the regular laser's damage and slows the movement of every enemy unit it hits, more for weak enemies, less for strong ones, stacking up to a cap. It exists to hold enemies inside the defense line while the real damage is dealt by other turrets, and it reads as its own thing (sky-blue beam, frost indicator) without any new art: its look is recoloured copies of the game's own sprites `[01, 07, 11]`.

## 2. Goals, non-goals, anti-goals

**Goals** (all from charting round 1 `[01]` unless noted):

- One turret, the slowing laser, with its own item, recipe, technology and look; recognised by kind as "the laser turret's support sibling".
- Slows **any enemy unit** — biters, spitters, pentapods (wrigglers, strafers, stompers) and units added by other mods — by kind, not by a hand-written list.
- Movement-only slow, predictable from **max HP**, contributions of several lasers **stack**, bounded by the **slow cap** 90% `[01, 02, 17]`.
- Works with Space Age and **without Space Age in both of its states** `[15]`; never placeable on a space platform `[05]`.
- No new art: the look comes from the game's own sprites, recoloured `[01, 07]`.
- Everything else as for the regular laser `[01]`; the whole design proven by prototypes before building `[01]`.

**Non-goals** (out of scope for v1, `[01]` and the map): tiers and upgrades; slowing ammunition for the player; a GUI; special compatibility work for overhaul mods (the generic rules only); publishing to the mod portal; non-English locales; new art assets.

**Anti-goals** (deliberately rejected, do not reintroduce):

- Slowing attack speed — Factorio 2.1 has no native mechanism, and both workarounds were rejected `[01]`.
- Slowing demolishers `[14]`; slowing stationary enemies (worms), characters, vehicles, robots or asteroids (map, out of scope).
- Freezing a unit solid: a unit at the cap must still crawl `[17]`.
- Modifying vanilla prototypes: the mod ships its own named copies of everything `[06, 07]`.

## 3. Constraints

The conclusion first: the design is bounded by five hard facts, all verified on 2.1.25.

| Constraint | Fact | Source |
|---|---|---|
| Version | Factorio **2.1 only**; 2.0 not supported | `[01]` |
| Space Age | Must work with Space Age **and without it in both states**: (A) no expansion owned, none of `space-age`/`quality`/`elevated-rails`/`recycler` runs; (B) expansion owned with `space-age` off, the other three may stay on | `[15]` |
| Stickers | Stickers attach only to `unit`, `character`, `car` and `spider-vehicle` prototypes; a demolisher head is a `segmented-unit` and refuses them ("Can't create sticker, target does not accept stickers."). `spider-unit` enemies (strafers, stompers) do take them, though the doc rule does not list them | `[03]`, measured `[09]` |
| Tints | A `Color` tint only darkens per channel (multiply): it cannot turn the turret head's gold accents blue or keep a pale beam bright | `[07]` |
| Slow freeze | Units crawl smoothly only up to 92% slow; at 94–95% they stand still instead. Hence the cap 90%, where a unit still crawls at a tenth of its speed | measured `[10]`, decided `[17]` |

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
| Damage share | startup setting 0–100%, default 10%; still slows at 0% `[01]` |
| Slow curve | `slow = min(90%, 50% × 375 / max HP)` (slow power 187.5) `[02, 17]` |
| Contribution lifetime | 1 s after the laser's last hit `[01]` |
| Stacking | contributions add, bounded by the cap `[01]` |
| Slow cap | 90% `[17]` |
| Slowed targets | any enemy unit; demolishers and worms shot but never slowed `[01, 14]` |
| Technology | after `laser-turret`; 500 of each of 4 packs; 30 s `[01]` |
| Recipe, energy, range, rate, hull, circuits | same as the regular laser `[01]` |
| Space platforms | not placeable `[01, 05]` |
| Turret quality | does not change the slow `[01]` |
| Locale | English only `[01]` |

### 5.1 The turret and its numbers

The slowing laser is a copy of the regular laser turret — same hull, energy, range, rate and circuits — with four differences: its own beam (damage share + hook + look), its own technology, the platform ban, and the slow delivered on every hit `[01, 06]`.

- **Damage share** (see 5.4) is the only damage difference.
- **Copy after Space Age's data-updates**: the copy is made in the mod's own `data-updates.lua` (Space Age, a dependency, has run its own by then) or in `data-final-fixes.lua`, which always runs last — or the copy misses Space Age's `heating_energy = "50kW"` on the vanilla turret `[06]`. The prototypes used `data-final-fixes.lua` `[11]`.

### 5.2 The slow model

- Slow is computed from the unit's **max HP, quality included** — read with `entity.prototype.get_max_health(entity.quality)`; measured: a legendary medium biter reads 187.5 against 75 `[06, 09]`.
- **Slow curve** (the user's numbers, exact): `slow = min(90%, 50% × 375 / max HP)` — equivalently **slow power = 187.5**. Calibration: one laser slows a **big biter** (375 max HP) by 50%; anything up to 197 max HP reached the old 95% cap with one laser, up to ≈ 208 max HP reaches the 90% cap (arithmetic: 187.5 ÷ 0.9) `[02, 17]`.
- **Contribution**: each laser's contribution lives **1 second** (60 ticks) after that laser's last hit on the unit; a laser fires every 40 ticks, so a firing laser keeps its contribution alive `[01, 09]`.
- **Stacking**: contributions of all slowing lasers on a unit **add up**, bounded by the slow cap; measured: two turrets on a behemoth biter give 6% + 6% → 12% `[01, 10]`.
- **Slow cap 90%** (was 95% when decided, lowered after the freeze finding): a medium biter at the cap crawls smoothly at a tenth of speed (0.2383 → 0.0234 tiles per tick) `[17, 10]`.
- The engine combines stickers of **different** types by multiplication and does not stack a same-type sticker, so the mod keeps one sticker prototype per slow percent-step and refreshes it by writing `time_to_live` `[03, 09]`.
- **Quality of the turret does not change its slow** `[01]`.

### 5.3 Targets

- The turret shoots at exactly what the regular laser shoots at (glossary: **target**). Every **enemy unit** is slowed: biters, spitters, wrigglers, strafers and stompers (spider-units take stickers — measured), and units from other mods, recognised by kind, not by a list `[01, 09]`.
- **Demolishers are shot but not slowed**: treated exactly as the regular laser treats them — the shot lands on a segment entity and deals no damage (100% laser resistance), the hook fires, the mod skips such targets silently: no sticker, no error `[14, 16, 10]`.
- **Worms**: shot and damaged, never slowed — stationary, no movement to slow `[01]`.

### 5.4 The damage share setting

A **startup mod setting, 0–100%, default 10%**. At 10% the laser deals 2 damage per shot (beam amount 1 × turret `damage_modifier` 2) against the regular laser's 20. At **0% the damage effect is dropped from the beam but the laser still slows** — applying slow never depends on damage dealt; measured both ways `[01, 10, prototypes/end-to-end/data.lua]`.

### 5.5 Technology

Own technology, **after the laser turret** (prerequisite `laser-turret`), costing **500 of each of** automation, logistic, military and chemical science packs, **30 s** per unit `[01]`; the prerequisite form is the research recommendation `[06]`.

### 5.6 Recipe, energy, range, rate, hull, circuits

Same as the regular laser `[01]`: recipe 20 steel plate + 20 electronic circuits + 12 batteries, 20 s, disabled until research `[06]`; 800 kJ per shot, buffer 801 kJ, input 9600 kW, drain 24 kW; range 24; cooldown 40 ticks; hull 1000; same circuit connection. The full pinned values are in section 8.

### 5.7 Platforms and quality

- **Not placeable on a space platform** — `surface_conditions = {{property = "gravity", min = 1}}` on the entity, set only behind the `space_travel` feature flag; the item, recipe and technology need nothing `[05]`.
- The quality mod is optional even with Space Age, so the mod must work with only `normal` quality in existence `[06, 15]`.

### 5.8 What one laser does to each enemy

Max HP from `[06]`, curve from `[02]` with the 90% cap `[17]` (computed; the big-biter, behemoth and stomper rows match ticket 02's table):

| Target | Max HP | Slow from one laser |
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
| Entity | `electric-turret`; max health 1000; cooldown 40 ticks; range 24; `damage_modifier = 2`; `ammo_category = "laser"`; 800 kJ per shot; buffer 801 kJ; input 9600 kW; drain 24 kW |
| Beam | `laser-beam`, 10 laser damage per `damage_interval = 20`; duration 40; shared with an equipment and a flying robot → **the mod needs its own beam copy** |
| Item | subgroup `turret`; stack size 50; weight 40 kg |
| Recipe | 20 steel plate, 20 electronic circuit, 12 battery; 20 s; disabled until research; no category set |
| Technology | prerequisites `laser` + `military-science-pack`; 150 of each of automation, logistic, military, chemical packs; 30 s |
| Space Age | adds `heating_energy = "50kW"` in `space-age/base-data-updates.lua:128` |

**Enemy max HP** (normal quality) `[06]`: biters small/medium/big/behemoth 15/75/375/3000; spitters 10/50/200/1500; wrigglers 100/200/400; strafers 1400/2400; stompers 8000/15000; demolisher heads 30 000/100 000/300 000 (type `segmented-unit`). No biter or spitter resists laser; demolishers have 100% laser resistance on head and body.

**Quality**: max-HP multiplier `1 + 0.3 × level`; levels 1/2/3/5 (uncommon/rare/epic/legendary) → ×1.3/×1.6/×1.9/×2.5; runtime read: `entity.prototype.get_max_health(entity.quality)` `[06]`.

**Two warnings** `[06]`: (1) the mod needs **its own beam copy** — the vanilla beam is shared; (2) **copy the turret after Space Age's data-updates** (in `data-updates.lua`), or `heating_energy` is missed.

## 9. Packaging, Space Age, platforms

- **`info.json`**: `"name": "slowing-laser"`, `"title": "Slowing Laser"`, `"factorio_version": "2.1"`; `"dependencies": ["base >= 2.1.0", "? space-age"]` — once `dependencies` is given, `base` must be listed; **no `*_required` flag** may be set (each would require owning the expansion); do **not** declare `space_travel_required` `[08]`.
- **Folder**: `{mod-name}` or `{mod-name}_{version}` in the game's `mods/` folder, or a symlink to the project folder — proven to load; `"enabled": true` in `mod-list.json`. Suggested mod name `slowing-laser` (research/packaging-rules.md, recommendation).
- **Prototype names**: unique per type; clashes fail silently, so prefix every prototype and setting with the mod name `[08]`.
- **Locale**: English only `[01]`; `locale/en/<any name>.cfg`, UTF-8 without BOM, sections `[entity-name]`, `[entity-description]`, `[item-name]`, `[recipe-name]`, `[technology-name]`, `[technology-description]`, `[mod-name]`, `[mod-description]`, `[mod-setting-name]`, `[mod-setting-description]` `[08]`.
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
- `prototypes/run-all.sh` runs every prototype's `run.sh` twice (base, `sa`), refuses to start when Factorio is running, and appends everything to `run-all.log`. **The user launches the game, or the parent agent runs `run-all.sh`; builders never launch the game themselves** `[map Notes]`. What needs eyes (the look) the user checks in game and sends screenshots.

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

**What each test must show**:

- `prototypes/beam-hook-2/` (`run-base.log`, `run-sa.log`): one trigger per shot; turret as source and cause, unit as target; fires at zero damage and 100% resistance; segment entity for a demolisher; same with and without Space Age `[16]`.
- `prototypes/sticker-stacking-2/` (`run-sa.log`): the ratio table; different types multiply, same type does not stack; `time_to_live` refresh; spider-units accept stickers; demolisher refusal text; legendary units: more HP, same speed `[09]`.
- `prototypes/end-to-end/` (`run-base.log`, `run-sa.log`, `run-cost.log`, `run-noload.log`): 50% on a big biter at 0% and 10% share; stacking and the 1 s lifetime through a turret's destruction; quality-scaled HP; demolisher skip; no attach errors; cost `[10]`.
- `prototypes/look/` (`run-base.log`, `run-sa.log`): three turrets and three biters built; indicator stickers 2, 1, 1, 2 at seconds 7, 11, 14 and 19 — the indicator disappears one second after the third turret stops firing `[11, 18]`.
- A builder's own tests should additionally show: the mod loads in **both** without-Space-Age states; the platform ban refuses placement through the placement paths `[05]` lists as unverified; the indicator appears and disappears with the slow.

## 11. What is left to the builder

Each item is small enough for a sensible builder to decide without changing what gets built:

1. **Internal prototype names** — prefix with the mod name (clashes fail silently `[08]`); suggestions in research/packaging-rules.md.
2. **The sticker step and rounding** — the prototypes used 1% steps (`e2e-slow-01`…`-95`, `prototypes/end-to-end/data.lua`); the curve produces values like 6.25% and 2.3%, so the step and the rounding rule are the builder's.
3. **The technology icon** — a recoloured copy of the vanilla technology icon, like the turret icon `[11]`.
4. **Locale strings** — English only; layout per section 9.
5. **The recipe copy method** — deep-copying entity, item and recipe from `data.raw` is the research recommendation, not a cited rule `[06]`.
6. **How the recoloured sprites are generated** — the script exists: `prototypes/look/tools/recolor.py` reproduces the PNGs of `prototypes/look/graphics/` pixel for pixel. The builder moves it into the mod's tooling and uses it, with the item-icon rule, for the technology icon.
7. **What happens to a save when the mod is removed** — unspecified.
8. **The order of effects in the beam's action** — the prototypes put the `script` effect first, damage second (vanilla puts the chain effect first "in case the beam kills the target" `[16]`); keep or revisit.
9. **Agent's calls the user may still veto**: the slow cap bounds **slows from slowing lasers only** — other sources (Tesla turrets, other mods) combine by the engine's rules `[01]`; and `gravity min = 1` as the platform-ban condition `[05]`.
10. **The minimum `base` version** — raise `"base >= 2.1.0"` to the real minimum, justified by a `changelog.txt` line `[08]`.

## 12. Open points

None. Every decision the map holds is settled; the last one was the head's shade and the recolouring of its yellow part `[11]`.
