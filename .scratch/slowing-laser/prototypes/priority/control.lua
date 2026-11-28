-- Throwaway prototype (ticket 26): can "prefer enemies that are not slowed yet" be emulated by
-- polling turrets and writing LuaEntity::shooting_target? This is the candidate logic, deliberately
-- minimal. It sleeps until LOGIC_FROM_TICK so the measurement scenarios' engine-behaviour phases run
-- undisturbed; then every POLL ticks it re-aims every slowing laser turret whose current target
-- wears a slow sticker at the nearest unslowed enemy unit within REACH tiles. Work is counted in
-- storage.stats; each assignment is logged as an SLPP|LOGIC| line and the stats themselves as
-- SLPP|STATS| at the scenarios' end ticks (run.sh prints both next to the scenarios' SLPP| lines).

local NAME = "slowing-laser-turret"
local SLOW_PREFIX = NAME .. "-slow-"
local LOGIC_FROM_TICK = 1200 -- the scenarios run their engine-behaviour phases before this tick
local POLL = 10 -- ticks between polls
local REACH = 35 -- tiles around the turret the logic looks in (the turret's range is 36)
local STATS_AT = { [2600] = true, [3600] = true } -- the two scenarios' end ticks
local TARGET_TYPES = { "unit", "spider-unit" }

local stats

local function is_slowed(unit)
  for _, sticker in ipairs(unit.stickers or {}) do
    if string.sub(sticker.name, 1, #SLOW_PREFIX) == SLOW_PREFIX then return true end
  end
  return false
end

-- One poll over every turret on every surface (prototype shortcut: all of them; the real feature
-- would track only the turrets whose switch is on).
local function poll(tick)
  for _, surface in pairs(game.surfaces) do
    for _, turret in ipairs(surface.find_entities_filtered { name = NAME }) do
      local target = turret.shooting_target
      if target and target.valid and (target.type == "unit" or target.type == "spider-unit")
        and is_slowed(target) then
        stats.queries = stats.queries + 1
        local pos = turret.position
        local best, best_dist
        for _, unit in ipairs(surface.find_entities_filtered
          { area = { { pos.x - 36, pos.y - 36 }, { pos.x + 36, pos.y + 36 } }, type = TARGET_TYPES }) do
          local dist = (unit.position.x - pos.x) ^ 2 + (unit.position.y - pos.y) ^ 2
          if unit.valid and dist <= REACH * REACH and not turret.force.is_friend(unit.force)
            and not is_slowed(unit) and (best == nil or dist < best_dist) then
            best, best_dist = unit, dist
          end
        end
        if best and best.valid then
          local from, to = target.unit_number, best.unit_number
          local ok, err = pcall(function() turret.shooting_target = best end)
          if ok then
            stats.assignments = stats.assignments + 1
          else
            stats.errors = stats.errors + 1
          end
          log(string.format("SLPP|LOGIC|tick=%d|turret=%d|from=%d|to=%d|err=%s",
            tick, turret.unit_number, from, to, ok and "none" or tostring(err)))
        end
      end
    end
  end
end

script.on_event(defines.events.on_tick, function(ev)
  if stats and STATS_AT[ev.tick] then
    log(string.format("SLPP|STATS|tick=%d|assignments=%d|queries=%d|errors=%d",
      ev.tick, stats.assignments, stats.queries, stats.errors))
  end
  if ev.tick >= LOGIC_FROM_TICK and (ev.tick - LOGIC_FROM_TICK) % POLL == 0 then poll(ev.tick) end
end)

local function load_state()
  stats = storage.stats
end

script.on_init(function()
  storage.stats = { assignments = 0, queries = 0, errors = 0 }
  load_state()
end)

script.on_load(load_state)
