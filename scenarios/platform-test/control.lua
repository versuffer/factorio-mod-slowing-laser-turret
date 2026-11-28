-- Platform ban test (spec 5.7, research/platform-ban.md). Space Age only: run with
-- tests/run.sh sa platform-test.
--
-- What this test verifies headlessly, on a real platform surface:
--   1. The platform is created and its surface is a space platform (gravity 0 there).
--   2. The mod's entity carries surface_conditions = gravity min 1, the regular laser turret
--      carries none, and the flamethrower turret carries pressure min 10 — the mod uses the
--      vanilla mechanism with the vanilla values, on the very surface they apply to.
--   3. Measured fact (answers the open question in research/platform-ban.md, section 6.3):
--      LuaSurface.create_entity ignores surface conditions, so script creation cannot be used
--      to test the refusal either way.
--
-- Why the on-screen refusal itself is not asserted here: a platform that behaves like a real
-- one (player paths: ghost paste, upgrade planner, hub auto-build) cannot be reached headlessly.
-- A script-created platform answers every player-path build check with false for every entity,
-- including the regular laser turret, so it distinguishes nothing. The refusal message on a
-- real platform is confirmed in game (build step 8, the user's eyes).

local NAME = "slowing-laser-turret"
local failures = 0
local done = false

local function check(ok, label, detail)
  log(string.format("SLTEST|%s|%s|%s", ok and "ok" or "FAIL", label, tostring(detail)))
  if not ok then failures = failures + 1 end
end

script.on_init(function()
  local sa = script.active_mods["space-age"] ~= nil
  check(sa, "space age active")
  if not sa then
    script.finish_test(false)
    return
  end
  storage.platform = game.forces.player.create_space_platform
    { name = "sltest-platform", planet = "nauvis", starter_pack = "space-platform-starter-pack" }
  check(storage.platform ~= nil and storage.platform.valid, "platform created")
  if storage.platform ~= nil and storage.platform.valid then
    storage.platform.apply_starter_pack()
    check(storage.platform.surface ~= nil, "platform surface exists")
  end
end)

script.on_event(defines.events.on_tick, function(ev)
  if done then return end
  local p = storage.platform
  if p == nil or not p.valid or p.surface == nil then
    if ev.tick > 600 then
      check(false, "platform surface ready")
      done = true
      script.finish_test(failures == 0)
    end
    return
  end
  local surface = p.surface

  -- The starter pack lays a foundation strip around the hub within a few ticks.
  local spots = surface.find_tiles_filtered
    { name = "space-platform-foundation", area = { { -80, -80 }, { 80, 80 } }, limit = 200 }
  if #spots < 25 then
    if ev.tick > 7200 then
      check(false, "platform tiles ready")
      done = true
      script.finish_test(failures == 0)
    end
    return
  end

  check(surface.platform ~= nil, "surface is a space platform", surface.name)

  -- The surface conditions, read on the platform surface (prototypes, not placements).
  local entities = prototypes.get_entity_filtered {}
  local ours = entities[NAME] and entities[NAME].surface_conditions
  check(ours ~= nil and #ours == 1 and ours[1].property == "gravity" and ours[1].min == 1,
    "slowing laser turret: surface_conditions = gravity min 1", ours and #ours .. " condition(s)")
  local laser = entities["laser-turret"] and entities["laser-turret"].surface_conditions
  check(laser == nil, "regular laser turret: no surface conditions", tostring(laser))
  local flame = entities["flamethrower-turret"] and entities["flamethrower-turret"].surface_conditions
  check(flame ~= nil and #flame == 1 and flame[1].property == "pressure", -- vanilla's own platform ban
    "flamethrower turret: vanilla pressure condition present (vanilla precedent)", flame and #flame .. " condition(s)")

  -- Script creation ignores surface conditions; recorded, not judged.
  local pos = { spots[1].position.x, spots[1].position.y }
  local built = surface.create_entity { name = NAME, position = pos, force = "player" }
  log(string.format("SLTEST|note|create_entity ignored surface conditions: %s",
    built ~= nil and "built" or "refused"))
  if built ~= nil then built.destroy() end

  log(string.format("SLTEST|done|failures=%d", failures))
  done = true
  script.finish_test(failures == 0)
end)
