# How is placement on space platforms forbidden in 2.1?

Type: research
Status: resolved
Blocked by: —

## Question

The slowing laser must not be placeable on a space platform, while the regular laser can be. What is the correct way to express that for a Factorio 2.1 mod that runs with and without Space Age?

To find, with exact 2.1 facts:

- `surface_conditions` on the entity: its syntax, and whether it is enough on its own.
- The collision-mask route (`space-platform-layer`): how vanilla lets turrets onto platforms, and whether both routes are needed.
- Whether the item, the recipe or the technology need matching restrictions (for example building from the platform hub's cursor), and what the player sees when trying to place it.
- How to write it so the mod still loads without Space Age installed.

## Answer

*Parent's call on the open choice: `gravity`, `min = 1` — the condition vanilla uses for vehicles and rails. It differs from `pressure min = 10` only on modded surfaces, and the spec lists it among the calls the user can veto.*

Partially verified (stopped early on request); the game was not run. Full findings with every citation: [`../research/platform-ban.md`](../research/platform-ban.md). Data paths below are relative to the game's `data` directory.

**Verified**

- **`surface_conditions` is the mechanism.** `EntityPrototype::surface_conditions :: array[SurfaceCondition] optional`; `SurfaceCondition` = `property` (a surface-property name) + optional `min` / `max` ([EntityPrototype#surface_conditions](https://lua-api.factorio.com/latest/prototypes/EntityPrototype.html#surface_conditions), [types/SurfaceCondition](https://lua-api.factorio.com/latest/types/SurfaceCondition.html)). Vanilla keeps the flamethrower turret off platforms with `{property = "pressure", min = 10}`, exactly like the burner devices (`space-age/base-data-updates.lua:163-189`), and keeps rails, vehicles and the landing pad off with `{property = "gravity", min = 1}` (173-212). A platform surface has gravity 0 and pressure 0 (`space-age/prototypes/surface.lua:3-16`); every vanilla planet has gravity ≥ 8 and pressure ≥ 300 (`base/prototypes/planet/planet.lua:28-31`, `space-age/prototypes/planet/planet.lua:42-49, 144-151, 312-319, 637-645`).
- **Vanilla lets turrets onto platforms by setting nothing.** Laser turret (`base/prototypes/entity/turrets.lua:590-735`), gun turret (456-587) and tesla turret (`space-age/prototypes/entity/turrets.lua:554-564`) have no `surface_conditions`; Space Age changes the laser turret only by `heating_energy` (`space-age/base-data-updates.lua:128`).
- **There is no collision-mask route.** `space-platform-layer` appears nowhere: not in the Lua of `base`, `core`, `quality`, `space-age`, `elevated-rails`, not in the executable's strings. The platform tile is an ordinary `ground_tile`-only tile (`space-age/prototypes/tile/tiles.lua:258-269`, `base/prototypes/tile/tile-collision-masks.lua:58-63`). Vanilla bans nothing from platforms through collision masks, so a second route is not needed.
- **Item, recipe and technology need nothing.** For the flamethrower turret only the entity gets `surface_conditions`; its item (`base/prototypes/item.lua:4633-4645`), recipe and technology are untouched. Recipe-level `surface_conditions` exist but govern crafting on a surface, not building.
- **Player-facing text:** "`__1__` can't be built on this surface." (`core/locale/en/core.cfg:401`, `[cant-build-reason]`), with a "Construction surface conditions" tooltip section (1589) and reasons like "The __1__ is too low." (291-292).
- **Space Age dependency.** The docs tag `surface_conditions` and `SurfaceCondition` "Requires Space Age to use"; the executable contains "Surface conditions are disabled and can not be used. Surface conditions require space-travel." The flag is enabled by `space_travel_required` ([mod-structure#space_travel_required](https://lua-api.factorio.com/latest/auxiliary/mod-structure.html#space_travel_required)), which `space-age/info.json` declares. The documented data-stage pattern is the `feature_flags` table ([types/FeatureFlags](https://lua-api.factorio.com/latest/types/FeatureFlags.html)):

  ```lua
  if feature_flags["space_travel"] then
    data.raw["electric-turret"]["slowing-laser"].surface_conditions = {{property = "gravity", min = 1}}
  end
  ```

  Without Space Age there are no platforms, so the entity simply stays unrestricted. Do not declare `space_travel_required` in the mod's own `info.json`: that would make the mod require the expansion.

**Decision left open:** `gravity min = 1` or `pressure min = 10`. Both work on all vanilla planets and fail on platforms; they differ only on modded surfaces with zero gravity or zero pressure.

**Correction to the ticket:** a solar panel and an assembler are not platform-forbidden in 2.1.25 — neither has `surface_conditions` anywhere (`base/prototypes/entity/entities.lua:5312-5316`, `3162-3166`; the wiki's restriction list agrees). The platform-forbidden turret is the flamethrower turret.

**Not verified**

1. That an unguarded `surface_conditions` actually fails mod loading without the `space_travel` flag (only the error string and the docs tag were seen).
2. That the bounds are inclusive and that an absent `surface_conditions` means unrestricted (inferred from vanilla data such as `min = 0, max = 0` on platform-only entities, and from locale; the docs state neither).
3. Behaviour of each placement path in game: ghost from the hub's remote view, blueprint paste, upgrade planner and fast-replace from the regular laser, hub auto-build. Only the changelog was read: 2.1.18 "Fixed that upgrade planners let entities bypass surface conditions" (`changelog.txt:347`). `LuaSurface::create_entity` docs are silent on the check.
4. The exact on-screen result of a refused placement (locale strings only).
5. Whether the platform hub's requests or rocket logistics treat the item any differently.
6. In-game confirmation that solar panels and assemblers can be placed on platforms (data says yes).

Points 2, 3 and 4 fit the end-to-end prototype.
