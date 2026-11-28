# Research: forbidding placement on space platforms (Factorio 2.1.25)

Ticket: `issues/05-platform-ban.md`. Status: **partially verified** — every fact below is cited; the open points are listed in section 6.

## 0. Sources and conventions

- Data paths are relative to `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data` (mods `base/`, `core/`, `quality/`, `space-age/`, `elevated-rails/`, all `2.1.25` per their `info.json`). `changelog.txt` is the changelog shipped in that directory.
- API pages are from `https://lua-api.factorio.com/latest/` (header: "Version 2.1.25").
- "Binary" means strings extracted from `factorio.app/Contents/MacOS/factorio` (the shipped executable). The game was **not** run.
- The wiki is used only as secondary confirmation and is marked as such.

## 1. Answer in short

1. **The only mechanism vanilla 2.1.25 uses to keep an entity off space platforms is `surface_conditions` on the entity prototype.** Vanilla turrets that may be built on platforms (gun, laser, tesla) simply have no `surface_conditions`; the flamethrower turret is kept off by `surface_conditions = {{property = "pressure", min = 10}}`.
2. **There is no collision-mask route.** `space-platform-layer` does not exist anywhere: not in the Lua of the five mods, not in the executable's strings. The platform foundation tile is an ordinary `ground_tile`-only tile.
3. **Vanilla changes nothing on the item, the recipe or the technology** of the entities it bans (checked for the flamethrower turret and the other `base-data-updates.lua` bans).
4. **`surface_conditions` requires the `space_travel` feature flag.** The docs mark it "Requires Space Age to use", and the executable contains the error text "Surface conditions are disabled and can not be used. Surface conditions require space-travel." So the assignment must be guarded by the data-stage `feature_flags` table, which is the pattern the official docs show.

## 2. `surface_conditions`: syntax and vanilla usage

**Syntax** (https://lua-api.factorio.com/latest/prototypes/EntityPrototype.html#surface_conditions, https://lua-api.factorio.com/latest/types/SurfaceCondition.html):

- `EntityPrototype::surface_conditions :: array[SurfaceCondition] optional` — no description text, no stated default, tagged "Requires Space Age to use".
- `SurfaceCondition :: struct` — "Requires Space Age to use." Fields: `property :: SurfacePropertyID` (the surface-property prototype or its name, https://lua-api.factorio.com/latest/concepts/SurfacePropertyID.html), `min :: double optional` (Default: Lowest double), `max :: double optional` (Default: Max double).
- Runtime read: `LuaEntityPrototype::surface_conditions :: Read array[SurfaceCondition]?` (https://lua-api.factorio.com/latest/classes/LuaEntityPrototype.html#surface_conditions).
- Recipes have a separate property of the same shape (`RecipePrototype::surface_conditions`, also "Requires Space Age to use"); it governs *crafting* on a surface, not building.

**Surface properties** are defined in **base**, so they exist without Space Age: `gravity` (default 10), `pressure` (1000), `magnetic-field` (90), `robot-energy-usage` (1), `solar-power` (100), `day-night-cycle` (300, `is_time`) — `base/prototypes/planet/surface-property.lua:1-33`, loaded by `base/data.lua:69`.

**Values per surface:**

| Surface | gravity | pressure | Source |
|---|---|---|---|
| space platform | 0 | 0 | `space-age/prototypes/surface.lua:3-16` (`gravity = 0, pressure = 0, ["magnetic-field"] = 0, ["day-night-cycle"] = 0`) |
| Nauvis | 10 (default) | 1000 (default) | `base/prototypes/planet/planet.lua:28-31` sets only `day-night-cycle` |
| Vulcanus | 40 | 4000 | `space-age/prototypes/planet/planet.lua:42-49` |
| Gleba | 20 | 2000 | `space-age/prototypes/planet/planet.lua:144-151` |
| Fulgora | 8 | 800 | `space-age/prototypes/planet/planet.lua:312-319` |
| Aquilo | 15 | 300 | `space-age/prototypes/planet/planet.lua:637-645` |

**How vanilla bans (all in `space-age/base-data-updates.lua`, `data-updates` stage):**

- `{property = "pressure", min = 10}` (`ten_pressure_condition()`, lines 163-171) for: flamethrower turret (183), stone furnace (184), burner mining drill (185), steel furnace (186), boiler (187), roboport (188), burner inserter (189).
- `{property = "gravity", min = 1}` (`one_gravity_condition()`, lines 173-181) for: car, tank, spidertron (190-192), all rails, rolling stock, train stop, signals, rail ramp and rail support (193-212).
- `{property = "gravity", min = 0.1}` for wooden/iron/steel chests and the logistic chests (lines 214-231).
- Rocket silo `{pressure, min = 1}` (135-141); cargo landing pad `{gravity, min = 1}` (145-151).
- In `space-age/prototypes/entity/entities.lua`: landing pad unloading bay `{gravity, min = 1}` (546-567); heating tower `{pressure, min = 10}` (2198-2210).

**How vanilla restricts to platforms or to one planet:**

- Platform-only: `{property = "pressure", min = 0, max = 0}` — asteroid collector (`entities.lua:686-702`), thruster (900-921); crusher uses `{property = "gravity", min = 0, max = 0}` (823-847).
- Nauvis-only: `{property = "pressure", min = 1000, max = 1000}` — biolab (`entities.lua:1689-1715`), planted tree (`space-age/prototypes/entity/plants.lua:757`).

**Bounds are inclusive — inferred, not stated in the docs.** The platform-only entities use `min = 0, max = 0` on surfaces whose value is 0, and the Nauvis-only ones `min = 1000, max = 1000` where the value is 1000; these only work if `min <= value <= max`. The locale agrees: `greater-than-or-equal-to=greater than or equal to __1__`, `less-than-or-equal-to=less than or equal to __1__`, `between=between __1__ and __2__` (`core/locale/en/core.cfg:61-63`).

**Absent means unrestricted — inferred.** The docs give no default. In the data, the entities known to be buildable on platforms (gun turret, laser turret, tesla turret, belts, inserters, …) carry no `surface_conditions` at all.

## 3. How vanilla lets turrets onto platforms, and the "forbidden" examples

- **Laser turret** — `base/prototypes/entity/turrets.lua:590-735`: `type = "electric-turret"` (591), `flags = {"placeable-player", "placeable-enemy", "player-creation"}` (594), no `collision_mask`, no `surface_conditions`. Space Age touches it only with `heating_energy = "50kW"` (`space-age/base-data-updates.lua:128`).
- **Gun turret** — `base/prototypes/entity/turrets.lua:456-587`, same picture (flags at 460); not modified for platforms.
- **Tesla turret** — `space-age/prototypes/entity/turrets.lua:554-564`: `flags = {"placeable-player", "placeable-enemy", "player-creation"}` (557), `collision_mask = {layers={item=true, object=true, player=true, water_tile=true, is_object=true, is_lower_object=true}}` (564) — i.e. the default building mask minus `meltable`; no `surface_conditions`.
- Default masks come from `core/lualib/collision-mask-defaults.lua`: `"ammo-turret"` (line 24) and `"electric-turret"` (line 36) are `building()` (line 1: item, meltable, object, player, water_tile, is_object, is_lower_object).

So nothing special is needed to *allow* a turret on a platform: absence of `surface_conditions` is the whole story, and the default building mask does not collide with the platform tile (section 4).

**Correction to the ticket's premises.** The ticket names a solar panel and an assembler as "clearly platform-forbidden". They are not, as far as the data goes: `solar-panel` (`base/prototypes/entity/entities.lua:5312-5316`) and `assembling-machine-1` (3162-3166) have no `surface_conditions` anywhere — `grep -rn surface_conditions` over `base/`, `core/`, `quality/` and `elevated-rails/` returns nothing, and the `space-age/` hits are the ones listed in section 2. The wiki's restriction list (secondary: https://wiki.factorio.com/Space_platform#Placement_restrictions) names only chests and unloading bays, robots/roboports, railway entities and burner devices — exactly the `surface_conditions` set above — and says "Technically, all the restrictions above are based on surface conditions." The clearly platform-forbidden turret is the **flamethrower turret**.

## 4. The collision-mask route: it does not exist in 2.1.25

- `grep -rn "space-platform-layer"` over all `.lua` of the five mods: **no hits**. `strings` of the executable filtered for `space-platform-layer`, `platform-layer`, `space_platform_layer`: **no hits**. (The similar string `space-platforms-buildable` in the executable sits next to `TerritoryVisibilityCondition` values — UI visibility, unrelated to placement.)
- All collision layers are prototypes: `base/prototypes/collision-layers.lua:1-29` (ground_tile, water_tile, resource, doodad, floor, rail, transport_belt, item, ghost, object, player, car, train, elevated_rail, elevated_train, empty_space, lava_tile, meltable, rail_support, trigger_target, cliff, is_lower_object, is_object, out_of_map). `empty_space` is the only space-related one and is used for underground-belt/pipe connections (`space-age/base-data-updates.lua:28-34`).
- The platform tile is an ordinary ground tile: `space-platform-foundation` has `collision_mask = tile_collision_masks.ground()` (`space-age/prototypes/tile/tiles.lua:258-269`), which is `{layers={ground_tile=true}}` (`base/prototypes/tile/tile-collision-masks.lua:58-63`). `empty-space` (`tiles.lua:211-230`) collides with ground_tile, water_tile, empty_space, resource, floor, item, object, player and doodad — that is what stops building outside the foundation.
- No vanilla entity gets a collision-mask change to be banned from or allowed on platforms (the only `collision_mask` edits in `space-age/base-data-updates.lua` are lines 28-34, underground connections).

**Conclusion:** there is no collision-mask route to reproduce, and no second route is needed alongside `surface_conditions` in vanilla's own data. A mod *could* invent one (add a new collision layer to the `space-platform-foundation` tile and to the slowing laser), but that is untested, non-vanilla practice, and would report a generic tile-collision reason instead of the surface-condition message.

## 5. Item, recipe, technology; what the player sees

**Vanilla precedent: entity only.** For the flamethrower turret, Space Age sets `surface_conditions` on the entity (`space-age/base-data-updates.lua:183`) and nothing else: the item is an ordinary placeable item with `weight = 50*kg` (`base/prototypes/item.lua:4633-4645`), its recipe and technology are untouched. The regular laser's item is `base/prototypes/item.lua:4620-4631` (`weight = 40*kg`, line 4630), recipe `base/prototypes/recipe.lua:663-675`, technology `base/prototypes/technology.lua:3466-3478` — none carries a surface condition. Recipe-level `surface_conditions` (`space-age/prototypes/recipe.lua`, many recipes) exists for planet-specific *crafting* only.

Item weight (https://lua-api.factorio.com/latest/auxiliary/item-weight.html) decides only how many fit on a rocket to a platform; it is not a placement restriction (the flamethrower turret is light enough to send and still cannot be placed).

**Player-facing text** (locale keys found; not observed in game):

- Build refused: `[cant-build-reason] bad-surface-conditions=__1__ can't be built on this surface.` — `core/locale/en/core.cfg:401` (section starts at 376; the executable holds the key `cant-build-reason.bad-surface-conditions`).
- Tooltip category `construction-surface-conditions=Construction surface conditions` — `core.cfg:1589` (section `[tooltip-category]`, 1567); reasons `surface-condition-too-low=The __1__ is too low.` / `surface-condition-too-high=The __1__ is too high.` — `core.cfg:291-292`; property names in `base/locale/en/base.cfg:1444-1452` (e.g. `pressure=Pressure`, unit `__1__ hPa` at 1455).
- Factoriopedia: `buildable-on=Buildable on` — `core.cfg:5456` (section `[factoriopedia]`, 5434); `can-be-placed-on=Can be placed on` nearby.
- Recipe-side (not needed for a building ban): `bad-surface-condition-recipe=__1__ can't be crafted on this surface.` — `core.cfg:293`.

**Build paths.** Platforms are edited only through remote-view ghosts, so every normal placement is a ghost placement, which is what the condition blocks. Changelog evidence that the checks are centralised and maintained: 2.1.18 "Fixed that upgrade planners let entities bypass surface conditions." (`changelog.txt:347`, version header at 306). Map editor escape hatch: `LuaSurface::ignore_surface_conditions` "If surface condition checks should not be performed on this surface." (https://lua-api.factorio.com/latest/classes/LuaSurface.html#ignore_surface_conditions; added in 2.0.27, `changelog.txt:3233`).

## 6. Not verified (would need the game or a prototype)

1. **Behaviour of the guard's absence.** That setting `surface_conditions` without the `space_travel` flag makes mod loading *fail* is supported only by the error string in the executable and by the docs' "Requires Space Age to use" tag; it was not reproduced.
2. **Inclusive bounds** and **absent = unrestricted** are inferences from vanilla data and locale, not doc statements.
3. **Each placement path in game**: ghost from the hub's remote view, blueprint paste, upgrade planner (laser turret → slowing laser if they share `fast_replaceable_group`), hand fast-replace while standing on the platform, hub auto-build of ghosts. The docs for `LuaSurface::create_entity` (https://lua-api.factorio.com/latest/classes/LuaSurface.html#create_entity) do not say whether script creation checks surface conditions.
4. **Exact on-screen result** (which message, where) — only locale strings were read.
5. **Item logistics**: whether the platform hub's request GUI or rocket logistics treat an item whose entity has surface conditions any differently. Not checked.
6. **In-game confirmation** that solar panels and assemblers are placeable on platforms (data says yes; not run).
7. `mods["space-age"]` as an alternative guard was not checked against the docs; only `feature_flags` was.

## 7. Resulting recommendation (for the map owner to decide)

Guarded assignment, in the data stage, following the documented pattern (https://lua-api.factorio.com/latest/types/FeatureFlags.html shows `if feature_flags["spoiling"] then data.raw.item.coal.spoil_ticks = 600 end`; `script.feature_flags` is documented at https://lua-api.factorio.com/latest/classes/LuaBootstrap.html#feature_flags):

```lua
if feature_flags["space_travel"] then
  data.raw["electric-turret"]["slowing-laser"].surface_conditions = {
    {property = "gravity", min = 1} -- or: {property = "pressure", min = 10}
  }
end
```

- **Why the guard**: `surface_conditions`, `SurfaceCondition` and `RecipePrototype::surface_conditions` carry the "Requires Space Age to use" tag; `space_travel_required` "Enables the feature flag for space travel, requiring ownership of the Space Age expansion. This allows all prototypes and properties marked as requiring Space Age and not covered by the other feature flags." (https://lua-api.factorio.com/latest/auxiliary/mod-structure.html#space_travel_required). The `space-age` mod itself declares `"space_travel_required": true` (`space-age/info.json`). Setting `space_travel_required` in the slowing laser's own `info.json` would make the mod require the expansion, which contradicts "runs without Space Age".
- **Without Space Age** there are no platforms, so nothing needs forbidding: the entity simply has no `surface_conditions`.
- **Open decision — which property**: `gravity min = 1` (vanilla: rails, vehicles, landing pad) and `pressure min = 10` (vanilla: flamethrower turret, burners) both hold on every vanilla planet (gravity ≥ 8, pressure ≥ 300) and fail on a platform (0). They differ only on modded surfaces with zero gravity or zero pressure. This is a design choice, and the chosen form should be confirmed in the end-to-end prototype together with item 3 of section 6.
- **Do not** add a collision layer for this; vanilla does not, and it is untested.
