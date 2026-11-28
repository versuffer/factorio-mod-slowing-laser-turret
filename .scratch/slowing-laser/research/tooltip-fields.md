# Tooltip fields: a changing line on the slowing laser turret's tooltip (Factorio 2.1.25)

Research for [ticket 23](../issues/23-tooltip-current-slow.md). Docs and shipped data only — the game was never launched; what the line looks like on screen is for the user's eyes.

"Docs" means the Lua API reference shipped with the game (Version 2.1.25) at `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/doc-html` — `runtime-api.json` (`stage: "runtime"`) and `prototype-api.json` (`stage: "prototype"`), inspected with short python3 scripts (the JSON paths below are given as `file → key → key`). "Changelog" is `factorio.app/Contents/data/changelog.txt` (19 995 lines; line numbers as in the file, version headings confirmed). "core.cfg" is `factorio.app/Contents/data/core/locale/en/core.cfg`.

## Answer in short

**Yes in principle.** 2.1 has two tooltip-field mechanisms: a prototype-level `custom_tooltip_fields` (set in the data stage, therefore static) and per-entity runtime fields through `LuaEntity::set_tooltip_field` (settable at any time, value updatable in place). A line that changes with the force's Laser Weapons Damage research is possible through the runtime route — which requires `base >= 2.1.7` (the methods were added in 2.1.7; the mod currently declares `base >= 2.1.0`). **Not verified:** which tooltip section the fields appear in (the "Effect" section or a description block), what the line looks like, whether runtime fields persist through a save/load, and their behaviour with verbose tooltips off — the documentation is silent on all four, and they need the user's eyes in game.

## 1. The two mechanisms

### 1.1 Prototype level — `custom_tooltip_fields` (static)

- `Prototype.custom_tooltip_fields`: "Allows to add extra description items to the tooltip and Factoriopedia." Type `array[CustomTooltipField]`, optional. (prototype-api.json → prototypes → `Prototype` → properties)
- `Prototype` is the abstract root of the prototype class tree (`parent: PrototypeBase`, `abstract: true`, no data.raw type name); its only other property is `factoriopedia_alternative`.
- `CustomTooltipField` (prototype-api.json → types → `CustomTooltipField`, description "Allows to add extra description items to the tooltip."):
  - `name` — LocalisedString, **required**
  - `value` — LocalisedString, **required**
  - `order` — uint8, optional, **default 100**: "Ordering within all description items (modded and un-modded). Items with smaller order values are shown above items with larger values."
  - `quality_header` — string, optional, default `"quality-tooltip.increases"` (that locale key renders as "Increases with higher qualities.", core.cfg:1955)
  - `quality_values` — dictionary `QualityID → LocalisedString`, optional: "Custom values per quality level. If a value is not provided for a specific quality, `value` will be used instead."
  - `show_in_factoriopedia` — boolean, optional, default true
  - `show_in_tooltip` — boolean, optional, default true

  So a mod must give only `name` and `value`; everything else has a default. (In the runtime-api.json concept of the same name the seven parameters appear without defaults — that shape is the read result; the prototype one above is the definition side.)

- Because this lives on prototypes, the value is fixed when the game loads the data: **it cannot follow the force's research**.
- History (changelog): added in 2.0.59 (line 1887, "Added Prototype::custom_tooltip_fields"); "Added custom_tooltip_fields reads to all LuaPrototypes that support it" in 2.0.67 (line 1674); "Fixed custom tooltip fields were not showing for modded recipes" in 2.0.69 (line 1541); "Fixed recipe tooltip showing incorrect value when custom tooltip fields were used" in 2.1.13 (line 472). These five are the changelog's only "tooltip field"/"custom_tooltip" lines — a full-file search found nothing else.
- Vanilla uses it nowhere: no match for `custom_tooltip_fields` in `base`, `core`, `quality`, `space-age`, `elevated-rails` or `recycler` under `factorio.app/Contents/data`. The mechanism exists for mods; there is no shipped example to copy.

### 1.2 Per-entity runtime fields — `LuaEntity::set_tooltip_field` (can change during play)

Five methods on `LuaEntity` (runtime-api.json → classes → `LuaEntity` → methods; descriptions quoted from the JSON, no examples or notes exist for any of them):

| Method | Docs say | Signature |
|---|---|---|
| `set_tooltip_field` | "Adds or changes runtime tooltip field. If `id` is not given a new one will be allocated in a way that makes it unique within this entity. If a value is given that is already used, existing line will be updated." | parameter `field: RuntimeTooltipField` → returns `uint32` "Identifier of the record that was given or allocated" |
| `get_tooltip_field` | "Gets selected runtime tooltip field." | `id: uint32` → `RuntimeTooltipField?` |
| `get_tooltip_fields` | "Gets all runtime tooltip fields attached to this entity." | → `array[RuntimeTooltipField]` |
| `clear_tooltip_field` | "Removes selected runtime tooltip field." | `id: uint32` |
| `clear_tooltip_fields` | "Removes all runtime tooltip fields attached to this entity." | — |

- `RuntimeTooltipField` (runtime-api.json → concepts → `RuntimeTooltipField`) = `{ id?: uint32, name: LocalisedString, value: LocalisedString, order?: uint8 }`. `id` and `order` are optional and carry no description.
- The "existing line will be updated" clause of `set_tooltip_field` is the documented update path: write the same `id` with a new `value` — no remove/re-add. That is what a line tracking the Laser Weapons Damage research would use (per [ticket 20](../issues/20-laser-damage-bonus-readout.md)'s pattern: `turret.force.get_ammo_damage_modifier("laser")` at each hit, or on research-finished).
- The fields are per-entity ("unique within this entity"): every placed turret carries its own.
- History (changelog): "Added LuaEntity::clear_tooltip_fields(), get_tooltip_fields(), clear_tooltip_field(), get_tooltip_field(), set_tooltip_field()." — 2.1.7, line 1058 (version heading `Version: 2.1.7` at line 726). Nothing else about runtime tooltip fields appears in the changelog.

## 2. Where the property exists

- The prototype property is inherited by **236 of the 260 concrete prototype classes** in prototype-api.json — all entity prototypes (`EntityPrototype` and every descendant, `TurretPrototype`/`ElectricTurretPrototype` included), items, recipes, technologies, stickers, beams, virtual signals, shortcuts, and the rest.
- The 24 concrete classes **without** it are infrastructure, not game objects: AmbientSound, AnimationPrototype, DeliverCategory, DeliverImpactCombination, EditorControllerPrototype, FontPrototype, GodControllerPrototype, GuiStyle, ImpactCategory, MapGenPresets, MapSettings, MouseCursor, RemoteControllerPrototype, SoundPrototype, SpectatorControllerPrototype, SpritePrototype, TileEffectDefinition, TipsAndTricksItem, TipsAndTricksItemCategory, TriggerTargetType, TutorialDefinition, UtilityConstants, UtilitySounds, UtilitySprites. (Also without it, and not concrete: AmmoCategoryPrototype, DamagePrototype.) The turret's entity prototype has it.
- The runtime read is `LuaPrototypeBase.custom_tooltip_fields` ("Extra description items in the tooltip and Factoriopedia.", read-only) — and `LuaPrototypeBase` is the base of all 41 runtime prototype classes, among them `LuaEntityPrototype`, `LuaItemPrototype`, `LuaRecipePrototype`, `LuaTechnologyPrototype`.

## 3. What the docs do and do not say about behaviour

- **Which tooltip section** (Effect vs a description block): **not stated anywhere.** The only wording is "extra description items to the tooltip and Factoriopedia" (prototype) / "Extra description items in the tooltip and Factoriopedia" (runtime read). No doc ties the fields to any named section.
- **Section titles** live in core.cfg `[tooltip-category]` (core.cfg:1567–1594): `turret=Turret` (1583), `effect=Effect` (1586), `consumes` (1571), `stores` (1572), `generates` (1573), `electricity` (1574) and others. Note: `status=Status` is **not** in this section — it is in `[description]` (core.cfg:1848).
- **Verbose tooltips**: the word "verbose" appears once in prototype-api.json and zero times in runtime-api.json — in an unrelated sprite-layout example. The docs say nothing about tooltip verbosity in connection with these fields.
- **Persistence in saves**: nothing. The five method descriptions are the complete documentation (the members carry only name/order/description/parameters/format/return_values — no notes, no examples).
- **`order` semantics**: documented only on the prototype side ("Items with smaller order values are shown above items with larger values", default 100). `RuntimeTooltipField.order` has no description, so whether runtime fields follow the same rule is not stated.
- **Limits**: no documented limit on the number of fields.
- **Quality lines**: `quality_values` overrides `value` per quality and `quality_header` defaults to a locale key whose text is "Increases with higher qualities." (core.cfg:1955) — what that renders as on a turret tooltip is not stated.

## 4. What the docs say about the vanilla turret tooltip's numbers

- `LuaEntityPrototype.turret_range` — "The range of this turret." `uint32`, listed under `subclasses: ["Turret"]`. (runtime-api.json → classes → `LuaEntityPrototype` → attributes)
- `LuaEntityPrototype.attack_parameters` — "The attack parameters for this entity, if any." read as `AttackParameters`, optional.
- The changelog shows the engine already puts research-derived numbers into turret tooltips by itself, with no documented mod hook to append to those built-in lines: "Damage bonus in turret tooltip will now show both basic turret damage multiplier and turret damage bonus from research" (0.13.2, line 15478); "Fixed that turret tooltips could show damage modifiers from the wrong force" (0.17.51, line 9499); "Range modifier and shooting speed modifier are now shown in ammo tooltip and ammo turret tooltip" (0.17.64, line 9124); "Fixed gun turret tooltips showing the ammo in the middle of the other stats" (1.1.43, line 6241) and "Fixed artillery wagon and artillery turret tooltips not showing the damage of the loaded ammo" (1.1.43, line 6242).

## 5. Consequence for the mod

- `info.json` declares `"dependencies": ["base >= 2.1.0", "? space-age"]`. The runtime route needs 2.1.7, so **using `set_tooltip_field` means raising the minimum to `base >= 2.1.7`** (the user runs 2.1.25). The prototype-level route (2.0.59) is already covered by the current dependency, but it is static and cannot track research.
- A changing line is per-entity: each placed turret would get its own field and its own updates; there is no documented way to attach a runtime field to a prototype.

## Not verified

1. **Which tooltip section** the fields appear in (the Effect section or a description block), and what the line looks like — the docs never say; needs the user's eyes in game (one test turret, one `set_tooltip_field` call, hover).
2. Whether **runtime tooltip fields persist through a save/load** — the docs are silent; needs an in-game save/reload test.
3. Behaviour with **verbose tooltips off** — the docs never mention verbose tooltips in this connection.
4. Whether `RuntimeTooltipField.order` follows the prototype field's documented "smaller shown above" rule — not stated.
5. Any **limit** on the number of fields per entity — not stated.
6. What `quality_header`/`quality_values` render as for an entity that has quality — only the default header's locale text is known (core.cfg:1955).
7. Which tooltip **surfaces** show the fields (placed entity on hover, item in hand, ghost, blueprint, Factoriopedia) — the docs say only "the tooltip and Factoriopedia".
