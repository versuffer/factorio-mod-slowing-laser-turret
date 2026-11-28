# Turret GUI switch: a per-turret checkbox in the turret's own window, saved in blueprints (Factorio 2.1.25)

Research for [ticket 27](../issues/27-build-priority-switch.md). Docs and shipped data only — the game was never launched. Uses the measured `shooting_target` behaviour from [ticket 26](../issues/26-priority-re-aiming-prototype.md).

Sources are the same as in [turret-target-priority.md](turret-target-priority.md): the Lua API reference shipped with the game (Version 2.1.25) at `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/doc-html` — `runtime-api.json` (stage `"runtime"`, 157 classes, 229 events; 496 concepts and 62 defines groups per the earlier probe of the same file) — and `data/changelog.txt` (19 995 lines; version headings are lines starting with `Version:`, line numbers as in the file). `prototype-api.json` turned out to be irrelevant here: nothing in the checkbox/tag machinery is prototype-level. JSON paths below are `file → key → key`. "The mod's turret" is `slowing-laser-turret`.

## Answer in short — the recipe

1. **State.** There are **no tags on real entities** in 2.1.25 (`LuaEntity` has no `get_tag`/`set_tag`/`remove_tag`/`clear_tags`, section 4) — the flag lives in the mod's own `storage`: `storage.prefer_unslowed[turret.unit_number] = boolean`, default `true` (seed it on the build events and on first sight).
2. **Checkbox.** On `on_gui_opened` with `ev.gui_type == defines.gui_type.entity` and `ev.entity.name == "slowing-laser-turret"`, create (or refresh) `player.gui.relative.add{type="flow", name="slowing-laser-prefer-unslowed", anchor={gui = defines.relative_gui_type.turret_gui, position = defines.relative_gui_position.top, name = "slowing-laser-turret"}, ...}` containing a `checkbox`; bind the turret via `element.tags = {unit = ev.entity.unit_number}`; set `checkbox.state` from `storage`. Destroy the element on the matching `on_gui_closed`.
3. **Click.** `on_gui_checked_state_changed` carries only `element`, `player_index`, `tick`, `name` — the new state is **not** in the event; read `ev.element.state`, resolve the turret from `ev.element.tags`, write `storage`. Docs do not say whether a script-set `state` raises the event — don't write `.state` while handling it, or guard.
4. **Targeting (the 0.4.0 substance).** Every ~10 ticks, for each turret whose flag is on and which holds **no valid locked target** (`shooting_target` nil/invalid/out of range): pick the nearest hostile `unit`/`spider-unit` within 35 tiles that has no `slowing-laser-turret-slow-` sticker and is not locked by another switched-on turret, and write it to `shooting_target`. Ticket 26 measured: an assigned target is honoured at once and kept while valid and in range; an out-of-range assignment is dropped by the engine within 4–9 ticks; after the target dies the turret re-targets by itself. So the mod only ever picks when it has nothing valid locked; otherwise the turret behaves vanilla.
5. **Blueprints.** Write the flag into the blueprint in `on_player_setup_blueprint` — for each `ev.mapping` index whose source entity is a mod turret, `ev.stack.set_blueprint_entity_tag(index, "slowing-laser-prefer-unslowed", flag)`. When the blueprint is built, the same tag comes back in `ev.tags` of `on_built_entity` (player build) / `on_robot_built_entity` (robot build); write it into `storage`. Changelog 0.17.67 documents the carrier chain (tags on blueprint entities and ghosts, tags on the build events).
6. **Copy-paste.** In `on_entity_settings_pasted` (fields `source`, `destination`, `player_index`), copy `storage` flag from source to destination. The engine copies only its own settings (`copy_settings` docs enumerate nothing); the mod's flag must be copied by this handler. `LuaEntity::copy_settings(entity, by_player?)` triggers the same event, which is what a headless test can call.

## Measured in game (28–29.11.2026)

The user measured the built 0.4.0 in game (this research itself stayed doc-only — the measurement is the user's). The findings revise the recipe above:

1. **The turret copy opens `turret_gui`** — verified: the vanilla turret window shows (status "Working", preview, "Target priorities", "Ignore unlisted targets"). The former Not verified 1 is answered.
2. **The widget lands outside the frame.** The mod's checkbox anchored to `defines.relative_gui_type.turret_gui` with the name filter appeared when the window opened, but `top` placed it above the window frame (top-left of the screen with the window docked there); test labels showed `bottom`, `left` and `right` land outside the frame too. A mod can anchor a widget to the turret window and it is shown when the window opens — but only outside the frame: through the relative GUI (2.1.25) a mod cannot put a widget inside the vanilla turret window.

**Consequence:** the switch was cancelled by the user, and the recipe's steps 2 (the checkbox), 3 (the click) and 5 (the blueprint tag) are superseded — mod 0.4.1 has no per-turret switch; the targeting rule of step 4 is the turret's permanent behaviour, checked on every tracked turret ([ticket 27, Later](../issues/27-build-priority-switch.md)).

## 1. Relative GUI

There is no `LuaGuiRelative` class: `LuaGui.relative` (runtime-api.json → classes → `LuaGui` → attributes → `relative`) is read as **`LuaGuiElement`** — "For showing a GUI somewhere relative to one of the game GUIs. It is an empty-widget element." Children are added with `LuaGuiElement.add`, whose parameters include `anchor` (GuiAnchor: "Where to position the child element when in the `relative` element."), `tags` (Tags), `name` ("unique within the parent"), `type` (GuiElementType), `caption`, `tooltip`, `elem_tooltip`, `enabled`, `visible`, `ignored_by_interaction`, `locked`, `raise_hover_events`, `style`, `index`. `LuaGuiElement.anchor` (attributes, read/write GuiAnchor): "The anchor for this relative widget, if any. Setting `nil` clears the anchor."

**`GuiAnchor`** (concepts → `GuiAnchor`) is a table:

| Field | Type | Req | Docs say |
|---|---|---|---|
| `gui` | `defines.relative_gui_type` | yes | (no description text) |
| `position` | `defines.relative_gui_position` | yes | (no description text) |
| `type` | `string` | no | "If provided, only anchors the GUI element when the opened things type matches the type." |
| `name` | `string` | no | "If provided, only anchors the GUI element when the opened thing matches the name. `name` takes precedence over `names`." |
| `names` | `array[string]` | no | "…matches one of the names. When reading an anchor, `names` is always populated." |
| `ghost_mode` | `"both" \| "only_ghosts" \| "only_real"` | no | "Defaults to `\"only_real\"`." |

The `name` filter is what pins the widget to the mod's turret only. **`defines.relative_gui_type` has 79 values, `turret_gui` among them**; the only turret-specific one — there is no artillery entry — with adjacent entity-ish values `generic_on_off_entity_gui`, `entity_with_energy_source_gui`, `additional_entity_info_gui`. All values carry no description text. `defines.relative_gui_position` is `top`/`bottom`/`left`/`right`.

**Not documented anywhere in the API JSON:** which widget types may be the root of a relative element (the concept `GuiElementType` merely enumerates all widget types, `checkbox` among them: "A clickable element with a check mark that can be turned off or on. Relevant event: on_gui_checked_state_changed"); whether adding a second element with the same anchor errors or stacks (the string "anchor" appears in exactly one description — `LuaGuiElement.anchor`'s — in the whole 157-class file); how the element behaves for a player who has not opened the anchored window (`ghost_mode` is the only hint that real/ghost variants exist).

**Changelog:** relative GUI was added in **1.1.0**, line 7507: "Added LuaGui 'relative' (player.gui.relative). For showing a CustomGuiElement relative to some base game C++ GUI." — the same version added `LuaGuiElement::tags` (line 7494). Fixes and extensions: 1.1.5 line 7041 (the relative gui `type` filter didn't work), 1.1.77 line 5594 (size issues), 1.1.101 line 5185 (a relative GUI element blocked focusing the train search), 2.0.44 line 2473 (layout with nested widgets), 2.1.7 lines 1189–1190 (anchors added/removed: `.alerts_config_gui`, `.boiler_gui`, `.electric_energy_interface_equipment_gui`, `.radar_gui` added, `.storage_tank_gui` removed — proof the set evolves). **No changelog line ever names `turret_gui`** (search `turret_gui|turret GUI`: 0 matches), and none says which turrets get the turret GUI; 2.0.7 line 4303's "All turrets (except for artillery)" is about the priority feature, not the anchor type. The mod's laser-turret copy does open `turret_gui` — measured in game on 28–29.11.2026 (see the Measured in game section above).

## 2. Knowing which turret's window is open

**`player.opened` is `LuaControl.opened`** (runtime-api.json → classes → `LuaControl` → attributes → `opened`; `LuaPlayer`'s parent is `LuaControl`): read and write, union of `LuaEntity | LuaItemStack | LuaEquipment | LuaEquipmentGrid | LuaPlayer | LuaGuiElement | LuaInventory | LuaLogisticNetwork | LuaTile | LuaRecord | defines.gui_type`, optional. Description: "The GUI the player currently has open. … If this attribute is non-nil, then writing `nil` or a new GUI to it will ask the existing GUI to close. Write supports any of the types." **It `raises` `on_gui_opened` "instantly" — "Raised when writing a valid GUI target to this attribute."** So `player.opened = turret` is documented, with no restriction stated — a headless test can open the turret's GUI and will receive the event. History: 2.1.15 lines 432–433 (permissions/server-config/player-management/alerts GUIs added), 2.1.25 line 82 ("LuaPlayer::opened supports LuaRecord. on_gui_opened and on_gui_closed provide record when opening records.").

**Events:** the scan of all 229 events found 15 with "gui" in the name: `on_gui_checked_state_changed`, `on_gui_click`, `on_gui_closed`, `on_gui_confirmed`, `on_gui_elem_changed`, `on_gui_hover`, `on_gui_inventory_action`, `on_gui_leave`, `on_gui_location_changed`, `on_gui_opened`, `on_gui_selected_tab_changed`, `on_gui_selection_state_changed`, `on_gui_switch_state_changed`, `on_gui_text_changed`, `on_gui_value_changed`. Outside that family only `on_mod_item_opened` mentions opening. `on_gui_location_changed` is for frames dragged in `player.gui.screen` — irrelevant here. The two the mod needs:

- **`on_gui_opened`** (added 0.16.0, changelog line 12840) — "Called when the player opens a GUI." Fields: `gui_type` (defines.gui_type, always present), `player_index`, `entity` (optional, "The entity or entity grid whose GUI was opened"), plus optional `element` (custom GUI element), `equipment`, `item`, `other_player`, `record`, `inventory`, `surface_index` (global electric network), `tile_position`, `name`, `tick`.
- **`on_gui_closed`** (same version) — same fields; description caveats: not raised if the player disconnects/dies/becomes spectator, and "It's not advised to open any other GUI during this event".

So the recipe's detection is `on_gui_opened`/`on_gui_closed` with `gui_type == defines.gui_type.entity` and `ev.entity.valid and ev.entity.name == "slowing-laser-turret"`, with `player.opened` as the cross-check.

## 3. The checkbox

**`on_gui_checked_state_changed`** (added 0.13.0, changelog line 15854): "Called when LuaGuiElement checked state is changed (related to checkboxes and radio buttons)." Data: `element` (LuaGuiElement, "The element whose checked state changed."), `player_index` ("The player who did the change."), `name`, `tick`. **The new state is not in the event** — read `ev.element.state`. **Script-set state:** the docs say nothing; of all 15 gui events only `on_gui_text_changed` names an actor ("changed by the player"), so whether `element.state = x` raises the event is not documented — treat as unverified and avoid/guard state writes.

Relevant `LuaGuiElement` attributes (runtime-api.json → classes → `LuaGuiElement` → attributes):

| Attribute | Docs say |
|---|---|
| `state` | "Is this checkbox or radiobutton checked?" — gated `subclasses: ["checkbox", "radiobutton"]`, read + write boolean |
| `caption` | "The text displayed on this element. For frames, this is the \"heading\". …" |
| `tooltip` | "The text to display when hovering over this element. Writing `\"\"` or `nil` will disable the tooltip." |
| `enabled` | "Whether this GUI element is enabled. Disabled GUI elements don't trigger events when clicked." |
| `visible` | "…visible or completely hidden, taking no space in the layout." |
| `tags` | "The tags associated with this LuaGuiElement." (read + write; 1.1.0, changelog line 7494) |

`mouse_filter` **does not exist in 2.1.25** — no such member on any class and no `defines.mouse_filter` group; the nearest is `mouse_button_filter` ("The mouse button filters for this button or sprite-button" — buttons only). Interaction control for the checkbox is `enabled`, plus the `add` parameters `ignored_by_interaction` and `locked`.

## 4. Per-entity data in blueprints

**There is no per-entity tag storage for real entities.** The member scan of `LuaEntity` finds only: `tags` (attribute, read/write Tags) — "The tags associated with this entity ghost. `nil` if this is not an entity ghost or when the ghost has no tags."; rich-text helpers `gps_tag`/`name_tag`. **`get_tag`, `set_tag`, `remove_tag`, `clear_tags`, `get_tags` do not exist on `LuaEntity`** (methods of those names exist only on `LuaItemCommon`/`LuaRecord`, for item-with-tags and blueprint records). Changelog 0.17.67 line 9065: "Added LuaEntity::tags read/write for entity ghosts." So the flag's home is `storage` keyed by `unit_number`; tags are only the *carrier* between blueprint and build.

**Carrier machinery (all 2.1.25):**

- `Tags` (concepts) — "A dictionary of string to the four basic Lua types: `string`, `boolean`, `number`, `table`." Caveats: reads return a plain table — "to modify a set of tags, the whole table needs to be written back"; tables with non-sequence numeric keys get their keys stringified.
- `BlueprintEntity` (concepts) — "The representation of an entity inside of a blueprint"; optional field `tags`: "The entity tags of the entity, if there are any."
- `LuaItemCommon` (subclass `BlueprintItem`) and `LuaRecord` (subclass `BlueprintRecord`): `get/set_blueprint_entity_tag(index, tag, value?)` — "…in this blueprint item/record", `value` "or `nil` to clear the tag"; `get/set_blueprint_entity_tags(index, tags)`; `get_blueprint_entities()` returns `array[BlueprintEntity]`.
- **`on_player_setup_blueprint`** — "Called when a player selects an area with a blueprint." Fields: `player_index`, `surface`, `area`, `position`, `cursor_position`, `item` (string), `stack` (LuaItemStack, optional), `record` (LuaRecord, optional — "This blueprint record is writable even if it is in the \"my blueprints\" shelf"), `quality`, `alt`, and `mapping` — a lazy `dictionary[uint32 → LuaEntity]`, "The blueprint entity index to source entity mapping. Note: if any mod changes the blueprint this will be incorrect." This is where the mod writes `stack.set_blueprint_entity_tag(idx, name, flag)` for each mapped turret.
- **Build events hand the tags back.** `on_built_entity`: field `tags` (optional), "The tags associated with this entity if any." `on_robot_built_entity`: same `tags` field. The origin is changelog-documented: 0.17.67 lines 9063–9064 — 'Added optional "tags" to entities in blueprints and entity ghosts.' / 'Added optional "tags" to `script_raised_revive`, `on_built_entity` and `on_robot_built_entity` events when reviving ghosts.' The event-field descriptions alone never say where the tags come from; the chain blueprint → ghost → build event rests on those two lines (plus 2.0.7 line 5045, "Fixed upgraded-modules undo action not saving or loading entity tags", showing undo round-trips entity tags).

**Headless test path:** `LuaSurface.create_entity` has **no `tags` parameter** (full parameter list checked; `raise_built=true` fires only `script_raised_built`, whose data is entity/name/tick — no tags). The scriptable way: `create_entity{name="entity-ghost", inner_name="slowing-laser-turret", position=…}`, set `ghost.tags = {…}` (documented write), then `ghost.revive{raise_revive=true}` → **`script_raised_revive`** carries `entity`, `tags` ("The tags associated with this entity, if any."), `tick`. Also useful: `LuaEntity::copy_settings(entity, by_player)` raises `on_entity_settings_pasted` (section 5), and `player.opened = turret` raises `on_gui_opened` instantly (section 2). Blueprint *content* is readable headlessly (`stack.get_blueprint_entity_tag`), but building from a blueprint needs a player — the end-to-end build round-trip is for the run/user. Note `on_entity_cloned` (source, destination, tick) carries **no tags** — a clone handler must copy the flag itself.

## 5. Copy-paste of settings

- **`on_entity_settings_pasted`** (0.13.0, changelog line 15796) — "Called after entity copy-paste is done." Fields: `player_index`, `source` ("The source entity settings were copied from."), `destination`, `name`, `tick`. `on_pre_entity_settings_pasted` mirrors it, "Called before".
- **`LuaEntity::copy_settings(entity, by_player?)`** (0.13.10 line 15225: "copies settings from one entity to another as if the player did it"; `by_player` added 0.18.26 line 8051; 0.17.45 line 9673: "also copy settings from ghosts"; 2.0.7 line 5064: "Fixed that LuaEntity::copy_settings() didn't respect normal copy logic.") — `by_player` (PlayerIdentification): "If provided, the copying is done 'as' this player and on_entity_settings_pasted is triggered." Returns `array[ItemWithQualityCount]`: "Any items removed from this entity as a result of copying the settings."
- **What the engine copies for a turret is not enumerated** anywhere in the docs ("Copies settings from the given entity onto this entity." is the whole description). Known engine-side: the vanilla priority list copy-pastes — 2.0.7 line 4304: "The priority settings can be copy-pasted between the different turret types and can be configured through the circuit network." The mod's flag is invisible to the engine, so the `on_entity_settings_pasted` handler must copy `storage[source.unit_number] → storage[destination.unit_number]` itself.

## 6. Changelog 2.0/2.1 must-knows

| Version | Line | Fact |
|---|---|---|
| 2.0.7 | 4303–4304 | per-turret priority GUI for all turrets except artillery; priority settings copy-paste + circuit |
| 2.0.7 | 4955–4956 | `set/get_priority_target`, `ignore_unprioritised_targets` |
| 2.0.7 | 5045 | "Fixed upgraded-modules undo action not saving or loading entity tags." |
| 2.0.7 | 5064 | `copy_settings` respects normal copy logic |
| 2.0.17 | 3711 | blueprint export/import fixed "for turret priorities with gaps" (per-entity data rides blueprint strings) |
| 2.0.35 | 2791 | drag-to-reorder turret priorities |
| 2.0.44 | 2473 | relative GUI nesting layout fix |
| 2.0.64 | 1765 | `priority_targets` read |
| 2.1.7 | 1114, 1177, 1189–1190 | `LuaItemCommon::get_tag_names()`, `on_blueprint_settings_pasted`, relative anchors added/removed |
| 2.1.15 | 432–433 | `LuaControl::opened` supports more GUI kinds |
| 2.1.25 | 82 | `opened` supports LuaRecord; `on_gui_opened`/`on_gui_closed` provide `record` |

Nothing else in 2.0/2.1 touched entity tags, blueprint entity tags or `on_gui_checked_state_changed`; the tag machinery dates from 0.13.0–0.17.67, the relative GUI from 1.1.0.

## Not verified

1. Which **widget types may root a relative element**, whether **two elements with the same anchor** error or stack, and how a relative element behaves **while the anchored window is closed** — none of it documented; only live behaviour can tell (measured in game 28–29.11.2026: whichever the position, the widget lands outside the window frame — see the Measured in game section).
2. Whether **script-set `element.state` raises `on_gui_checked_state_changed`** — undocumented; guard instead of assuming.
3. That the **blueprint → build round-trip** delivers the mod's tag in `ev.tags` end-to-end in game — changelog 0.17.67 documents the pieces (tags on blueprint entities/ghosts, tags on build events "when reviving ghosts") but the event docs never state the origin; a run must confirm.
4. Whether **pipette (Q)** and **undo/redo** of a placed turret preserve the flag (undo interacts with entity tags per 2.0.7 line 5045, but not for mod-written tags).
5. Which fields `copy_settings` copies for a turret — the docs enumerate nothing.
6. `player.opened = turret` in a **headless scenario** needs a player controller; the write is documented, the scenario context is not.
