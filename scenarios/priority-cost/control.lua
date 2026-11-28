-- Priority cost test (ticket 27): measures the mod's per-poll target priority load in four phases
-- — all 50 turrets switched off (baseline), all switched on and locked (steady state, no queries),
-- a churn phase where every turret loses its target at once, and a forced-search phase where no
-- turret can adopt or choose anything (the worst case for the per-poll query budget). The lead
-- reads the wall time between the SLTEST|MARK lines' log timestamps. Run with
-- tests/run.sh [base|sa] priority-cost.
--
-- Phase table:
--   A ticks    0-1200  baseline, switches OFF: 50 turrets in a 5x10 grid (x = 0,15,30,45,60;
--                      y = 0,15,...,135), each built through a ghost with the switch OFF; 3 big
--                      biters per turret at (8,0), (-5,6), (-3,-7), held home every 5 ticks,
--                      healed to creation health every 30; MARK tick=0 and tick=1200
--   B ticks 1600-4000  steady state ON: at 1200 everything phase A built is destroyed and the
--                      switched-on set is built the normal way (surface.create_entity; the default
--                      switch is on) on the same grid, with its power and 150 held units at the
--                      same offsets; the locks settle by 1600 and every turret keeps its unit: no
--                      queries; MARK tick=1600 (valid_targets=) and tick=4000 (valid_targets=)
--   C ticks 4000-6400  churn: every 200 ticks each grid turret's current target is destroyed and
--                      recreated at its home in the same tick (unslowed, held), so all 50 turrets
--                      must choose again at once and the budget spreads the searches over several
--                      polls; MARK tick=4000 and tick=6400 (valid_targets=, max_changes_per_tick=
--                      over the phase)
--   D ticks 6400-8800  forced searching: the locks settled in C are broken by one more churn round
--                      at 6400, and from 6400 every held unit wears the mod's slow-50 sticker
--                      (re-attached, replacing the old one, every 30 ticks), so no turret can
--                      adopt or choose and each one asks for a search on every poll (the budget
--                      throttles them); MARK tick=6400 and tick=8800 (valid_targets=)
--   end      tick 8800  SLTEST|done, finish_test(true); the MARK timestamps give ms/tick for A
--                      (off), B (on, steady), C (on, churn), D (on, forced searching)
--
-- The scenario must never raise: create/destroy calls are pcall'd, the tick handler is pcall'd,
-- and the ghost build falls back to a normal build (the note line says how many went through
-- ghosts).

local NAME = "slowing-laser-turret"
local HIT_EFFECT = NAME .. "-hit"
local PRIORITY_TAG = "slowing-laser-turret-priority"
local STICKER_50 = NAME .. "-slow-50"
local END_TICK = 8800
local A_END = 1200 -- phase A (off) ends: teardown, then the switched-on rebuild
local B_SETTLE = 1600 -- the on-set's locks have settled: phase B's first MARK
local CHURN_FROM = 4000
local CHURN_EVERY = 200
local D_FROM = 6400

local surface
local done = false
local turrets = {} -- the 50 grid turrets, in build order
local helpers = {} -- the poles and interfaces the scenario built, for the phase teardown
local units = {} -- { ent = , home = {x, y}, h0 = , ti = } one entry per living unit
local slot_of = {} -- unit_number -> index in units
local prev_target = {} -- turret index -> last sampled target unit_number or false
local changes_this_tick, max_changes = 0, 0 -- target changes per tick, the phase C spike
local valid_target_count = 0
local via_ghosts = 0
local hook_hits = 0

----------------------------------------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------------------------------------

local function mark(extra)
  log("SLTEST|MARK|tick=" .. game.tick .. (extra and ("|" .. extra) or ""))
end

-- game.players (and game.forces/game.surfaces) are userdata: pairs iterates them, next/# do not.
local function first_player()
  for _, p in pairs(game.players) do return p end
  return nil
end

local function add_power(t)
  local pole = surface.create_entity
    { name = "medium-electric-pole", position = { t.position.x + 2.2, t.position.y + 2.2 }, force = "player" }
  local iface = surface.create_entity
    { name = "electric-energy-interface", position = { t.position.x + 4.4, t.position.y }, force = "player" }
  if pole and pole.valid then helpers[#helpers + 1] = pole end
  if iface and iface.valid then helpers[#helpers + 1] = iface end
end

-- One turret through a ghost carrying the switch OFF; falls back to a normal build (the switch
-- would then be ON, so the MARK line reports how many went through ghosts).
local function build_turret_ghost(x, y)
  local ok, ghost = pcall(function()
    return surface.create_entity
      { name = "entity-ghost", inner_name = NAME, position = { x, y }, force = "player", create_build_effect = false }
  end)
  if ok and ghost and ghost.valid then
    ghost.tags = { [PRIORITY_TAG] = false }
    local revived = pcall(function() ghost.revive { raise_revive = true } end)
    local found = revived and surface.find_entities_filtered { name = NAME, position = { x, y }, radius = 0.5 }
    local t = found and found[1]
    if t and t.valid then
      via_ghosts = via_ghosts + 1
      return t
    end
  end
  log(string.format("SLTEST|note|tick=%d|ghost path failed at %.0f,%.0f, building normally",
    game.tick, x, y))
  return surface.create_entity { name = NAME, position = { x, y }, force = "player" }
end

local function spawn_unit(x, y)
  local ok, u = pcall(function()
    return surface.create_entity { name = "big-biter", position = { x, y }, force = "enemy" }
  end)
  if not (ok and u and u.valid) then
    local spot = surface.find_non_colliding_position("big-biter", { x, y }, 4, 0.5) or { x, y }
    local ok2, u2 = pcall(function()
      return surface.create_entity { name = "big-biter", position = spot, force = "enemy" }
    end)
    u = ok2 and u2 or nil
  end
  if u and u.valid then return u end
  log(string.format("SLTEST|note|tick=%d|unit spawn failed at %.0f,%.0f", game.tick, x, y))
  return nil
end

-- Idle biters wander, so every unit is re-commanded home, every 5 ticks.
local function hold_all()
  for _, rec in ipairs(units) do
    local u = rec.ent
    if u.valid then
      pcall(function()
        u.commandable.set_command
        {
          type = defines.command.go_to_location,
          destination = { rec.home[1], rec.home[2] },
          distraction = defines.distraction.none
        }
      end)
    end
  end
end

-- No unit may die of damage, so every unit is healed back to its creation health, every 30 ticks.
local function heal_all()
  for _, rec in ipairs(units) do
    local u = rec.ent
    if u.valid and u.health < rec.h0 then pcall(function() u.health = rec.h0 end) end
  end
end

-- Every tick: each turret's target; changes are counted in phase C for the spike indicator.
local function sample(t)
  changes_this_tick = 0
  for i, t_ent in ipairs(turrets) do
    if t_ent.valid then
      local cur = t_ent.shooting_target
      local num = (cur and cur.valid) and cur.unit_number or false
      if num ~= prev_target[i] then
        prev_target[i] = num
        if t >= CHURN_FROM then changes_this_tick = changes_this_tick + 1 end
      end
    end
  end
  if changes_this_tick > max_changes then max_changes = changes_this_tick end
end

local function count_valid_targets()
  valid_target_count = 0
  for _, t_ent in ipairs(turrets) do
    if t_ent.valid then
      local cur = t_ent.shooting_target
      if cur and cur.valid then valid_target_count = valid_target_count + 1 end
    end
  end
end

----------------------------------------------------------------------------------------------------
-- Phase builds
----------------------------------------------------------------------------------------------------

-- Phase A: the 50 turrets through switch-off ghosts, with their power and their 3 units each.
local function build_all()
  local n = 0
  for ix = 0, 4 do
    for iy = 0, 9 do
      local x, y = ix * 15, iy * 15
      local t = build_turret_ghost(x, y)
      if t and t.valid then
        t.destructible = false
        add_power(t)
        turrets[#turrets + 1] = t
        n = n + 1
        for _, off in ipairs({ { 8, 0 }, { -5, 6 }, { -3, -7 } }) do
          local u = spawn_unit(x + off[1], y + off[2])
          if u then
            units[#units + 1] = { ent = u, home = { u.position.x, u.position.y }, h0 = u.health, ti = #turrets }
            slot_of[u.unit_number] = #units
          end
        end
      else
        log(string.format("SLTEST|note|tick=%d|turret not created at %.0f,%.0f", game.tick, x, y))
      end
    end
  end
  log(string.format("SLTEST|note|tick=%d|turrets=%d|via_ghosts=%d|units=%d",
    game.tick, n, via_ghosts, #units))
end

-- Tick 1200: destroy everything phase A built — turrets, their power, the held units — so phase B
-- can build the switched-on set from scratch on the same grid.
local function teardown_all()
  local n = 0
  for _, e in ipairs(turrets) do
    if e.valid then n = n + 1 end
    pcall(function() if e.valid then e.destroy() end end)
  end
  for _, e in ipairs(helpers) do
    pcall(function() if e.valid then e.destroy() end end)
  end
  for _, rec in ipairs(units) do
    pcall(function() if rec.ent.valid then rec.ent.destroy() end end)
  end
  turrets, helpers, units, slot_of, prev_target = {}, {}, {}, {}, {}
  log(string.format("SLTEST|note|tick=%d|teardown destroyed=%d turrets", game.tick, n))
end

-- The switched-on set: 50 turrets built the normal way (the default switch is on) on the same
-- grid, with their power and 150 held units at the same offsets.
local function build_on_set()
  local n = 0
  for ix = 0, 4 do
    for iy = 0, 9 do
      local x, y = ix * 15, iy * 15
      local ok, t = pcall(function()
        return surface.create_entity { name = NAME, position = { x, y }, force = "player" }
      end)
      if ok and t and t.valid then
        t.destructible = false
        add_power(t)
        turrets[#turrets + 1] = t
        n = n + 1
        for _, off in ipairs({ { 8, 0 }, { -5, 6 }, { -3, -7 } }) do
          local u = spawn_unit(x + off[1], y + off[2])
          if u then
            units[#units + 1] = { ent = u, home = { u.position.x, u.position.y }, h0 = u.health, ti = #turrets }
            slot_of[u.unit_number] = #units
          end
        end
      else
        log(string.format("SLTEST|note|tick=%d|on-set turret not created at %.0f,%.0f", game.tick, x, y))
      end
    end
  end
  log(string.format("SLTEST|note|tick=%d|on set turrets=%d|units=%d", game.tick, n, #units))
end

-- Phase D: every held unit wears the mod's slow sticker — the old one is destroyed first, so the
-- re-attach every 30 ticks replaces instead of stacking — and no turret can adopt or choose a
-- target, so each one asks for a search on every poll.
local function preslow_all()
  for _, rec in ipairs(units) do
    local u = rec.ent
    if u.valid then
      pcall(function()
        for _, s in ipairs(u.stickers or {}) do
          if string.sub(s.name, 1, #STICKER_50) == STICKER_50 then s.destroy() end
        end
        surface.create_entity { name = STICKER_50, position = u.position, target = u }
      end)
    end
  end
end

-- One churn round: every grid turret's current target is destroyed and recreated at its home in
-- the same tick (unslowed, held), so every turret must choose again in the same poll window.
local function churn()
  local destroyed = 0
  for i, t_ent in ipairs(turrets) do
    if t_ent.valid then
      local cur = t_ent.shooting_target
      local idx = cur and cur.valid and slot_of[cur.unit_number]
      local rec = idx and units[idx]
      if rec then
        local ti = rec.ti
        slot_of[cur.unit_number] = nil
        pcall(function() cur.destroy() end)
        local u = spawn_unit(rec.home[1], rec.home[2])
        if u then
          units[idx] = { ent = u, home = rec.home, h0 = u.health, ti = ti }
          slot_of[u.unit_number] = idx
        end
        destroyed = destroyed + 1
      end
    end
  end
  log(string.format("SLTEST|note|tick=%d|churn destroyed=%d", game.tick, destroyed))
end

----------------------------------------------------------------------------------------------------
-- Handlers and setup
----------------------------------------------------------------------------------------------------

local function tick_work(t)
  if t >= END_TICK then
    count_valid_targets()
    mark(string.format("valid_targets=%d", valid_target_count))
    log(string.format("SLTEST|done|tick=%d|valid_targets=%d|hook_hits=%d",
      t, valid_target_count, hook_hits))
    pcall(function() script.finish_test(true) end)
    done = true
    return
  end
  sample(t)
  if t == 1 then build_all() end -- tick 1, not on_init: the revive events must reach the mod
  if t % 5 == 0 then hold_all() end
  if t % 30 == 0 then heal_all() end
  if t == A_END then
    mark() -- phase A's end; the rebuild lands in the settle window that follows
    teardown_all()
    build_on_set()
  end
  if t == B_SETTLE or t == CHURN_FROM then
    count_valid_targets()
    mark(string.format("valid_targets=%d", valid_target_count))
  end
  if t == D_FROM then
    count_valid_targets()
    mark(string.format("valid_targets=%d|max_changes_per_tick=%d", valid_target_count, max_changes))
    churn() -- break the locks settled in C: every turret loses its target one last time
    preslow_all() -- and every unit is slowed in the same tick, so nothing can be adopted or chosen
    log(string.format("SLTEST|note|tick=%d|preslowed=%d units, re-attached every 30 ticks",
      t, #units))
  end
  if t >= D_FROM and t % 30 == 0 then preslow_all() end
  if t >= CHURN_FROM and t < D_FROM and t % CHURN_EVERY == 0 then churn() end
end

script.on_event(defines.events.on_tick, function(ev)
  if done then return end
  local ok, err = pcall(tick_work, ev.tick)
  if not ok then
    log("SLTEST|note|tick " .. ev.tick .. " failed: " .. tostring(err))
    pcall(function() script.finish_test(false) end)
    done = true
  end
end)

script.on_event(defines.events.on_script_trigger_effect, function(ev)
  if ev.effect_id == HIT_EFFECT then hook_hits = hook_hits + 1 end
end)

script.on_init(function()
  log("SLTEST|env|priority-cost|50 turrets x 3 biters")
  surface = game.surfaces[1]
  surface.request_to_generate_chunks({ 30, 70 }, 8)
  -- the player's corner is outside the radius-8 request above: generate its chunk too
  surface.request_to_generate_chunks({ -400, -400 }, 1)
  surface.force_generate_chunk_requests()

  -- Flat grass over the whole play box so the placements are deterministic (the mechanics test's
  -- method), then clear everything but the player out of it.
  local tiles = {}
  for x = -10, 80 do
    for y = -10, 150 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities_filtered { area = { { -10, -10 }, { 80, 150 } } }) do
    if e.type ~= "character" then pcall(function() e.destroy() end) end
  end
  pcall(function() game.map_settings.enemy_expansion.enabled = false end)
  pcall(function() game.map_settings.enemy_evolution.enabled = false end)
  pcall(function() game.forces["enemy"].kill_all_units() end)
  local first = first_player()
  if first then
    pcall(function()
      first.teleport({ -400, -400 })
      if first.character then first.character.destructible = false end
    end)
  end
  mark() -- phase A begins; the turrets are built on tick 1 (all handlers registered by then)
end)
