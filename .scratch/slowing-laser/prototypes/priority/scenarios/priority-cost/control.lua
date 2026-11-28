-- Cost measurement (ticket 26): the candidate logic (the prototype mod's control.lua) under load —
-- 50 real slowing laser turrets in a 5x10 grid (x = 0..60 step 15, y = 0..135 step 15), each with
-- its own medium-electric-pole and electric-energy-interface, and 150 big biters (three per turret
-- at ~8 tiles) kept alive by restoring their health every 30 ticks and held at their spawn points
-- by re-issued go_to_location commands every 5 ticks (idle biters aggro and walk away). With the
-- units held, every turret's target is slowed after its first hit, so the worst case really
-- happens: 50 area queries every 10 ticks. SLPP|MARK| lines at ticks 0, 1200 and 3600 timestamp
-- the log: the wall time between their log-line timestamps compares the logic-off window (0-1200)
-- with the logic-on window (1200-3600). The mod logs its own SLPP|STATS| at 3600.
-- Run: run.sh [base|sa] priority-cost.

local NAME = "slowing-laser-turret"
local SLOW_PREFIX = NAME .. "-slow-"
local END_TICK = 3600

local surface
local turrets, biters = {}, {} -- biters: { unit = , maxhp = }

script.on_init(function()
  local sa = script.active_mods["space-age"] ~= nil
  log(string.format("SLPP|env|space-age=%s", tostring(sa)))
  surface = game.surfaces[1]
  surface.request_to_generate_chunks({ 30, 67 }, 8)
  -- the player's corner is outside the radius-8 request above: generate its chunk too
  surface.request_to_generate_chunks({ -400, -400 }, 1)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -15, 75 do
    for y = -15, 150 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities_filtered { area = { { -15, -15 }, { 75, 150 } } }) do
    if e.type ~= "character" then pcall(function() e.destroy() end) end
  end
  pcall(function() game.map_settings.enemy_expansion.enabled = false end)
  pcall(function() game.map_settings.enemy_evolution.enabled = false end)
  pcall(function() game.forces["enemy"].kill_all_units() end)
  pcall(function()
    game.player.teleport({ -400, -400 })
    if game.player.character then game.player.character.destructible = false end
  end)

  -- biter offsets ~8 tiles out, asymmetric so neighbouring turrets' biters cannot overlap
  local offsets = { { 8, 0 }, { -5, 6 }, { -3, -7 } }
  for ix = 0, 4 do
    for iy = 0, 9 do
      local x, y = ix * 15, iy * 15
      local t = surface.create_entity { name = NAME, position = { x, y }, force = "player" }
      if t and t.valid then
        t.destructible = false
        turrets[#turrets + 1] = t
        surface.create_entity { name = "medium-electric-pole", position = { x + 2.2, y + 2.2 }, force = "player" }
        surface.create_entity { name = "electric-energy-interface", position = { x + 4.4, y }, force = "player" }
      end
      for _, off in ipairs(offsets) do
        local u = surface.create_entity { name = "big-biter", position = { x + off[1], y + off[2] }, force = "enemy" }
        if u and u.valid then
          biters[#biters + 1] = { unit = u, maxhp = u.health, home = { x + off[1], y + off[2] } }
        end
      end
    end
  end
  storage.turrets = turrets
  storage.biters = biters
  log(string.format("SLPP|setup|tick=%d|turrets=%d|biters=%d", game.tick, #turrets, #biters))
end)

-- Hold every biter at its spawn point: idle biters aggro and walk away, which would thin out the
-- turret neighbourhoods this run measures. Every 5 ticks is enough at this scale.
local function hold_units()
  for _, b in ipairs(biters) do
    local u = b.unit
    if u.valid and u.commandable then
      pcall(function()
        u.commandable.set_command
        {
          type = defines.command.go_to_location,
          destination = { b.home[1], b.home[2] },
          distraction = defines.distraction.none
        }
      end)
    end
  end
end

script.on_event(defines.events.on_tick, function(ev)
  local tick = ev.tick
  if tick == 0 or tick == 1200 or tick == END_TICK then
    log("SLPP|MARK|tick=" .. tick)
  end
  if tick % 5 == 0 then pcall(hold_units) end
  if tick == 60 then
    local held, total = 0, 0
    for _, b in ipairs(biters) do
      local u = b.unit
      if u.valid then
        total = total + 1
        if u.commandable then held = held + 1 end
      end
    end
    log(string.format("SLPP|HOLD|tick=60|units=%d|under_command=%d", total, held))
  end
  if tick == 60 then
    local powered, sample_energy = 0, nil
    for _, t in ipairs(turrets) do
      local e = t.valid and t.energy or 0
      if e and e > 0 then powered = powered + 1 end
      sample_energy = sample_energy or e
    end
    log(string.format("SLPP|PWR|tick=60|turrets=%d|powered=%d|sample_energy=%s",
      #turrets, powered, tostring(sample_energy)))
  end
  if tick % 30 == 0 then
    for _, b in ipairs(biters) do
      local u = b.unit
      if u.valid then pcall(function() u.health = b.maxhp end) end
    end
  end
  if tick == END_TICK then
    local slowed, with_target = 0, 0
    for _, t in ipairs(turrets) do
      local tgt = t.valid and t.shooting_target or nil
      if tgt and tgt.valid then
        with_target = with_target + 1
        for _, s in ipairs(tgt.stickers or {}) do
          if string.sub(s.name, 1, #SLOW_PREFIX) == SLOW_PREFIX then
            slowed = slowed + 1
            break
          end
        end
      end
    end
    log(string.format("SLPP|SLOWED|tick=%d|turrets_with_slowed_target=%d|of=%d", tick, slowed, #turrets))
    log(string.format("SLPP|TARGETS|tick=%d|turrets_with_valid_target=%d|of=%d", tick, with_target, #turrets))
    log(string.format("SLPP|done|tick=%d", tick))
    pcall(function() script.finish_test(true) end)
  end
end)
