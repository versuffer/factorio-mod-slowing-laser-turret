-- Throwaway scenario (ticket 10): the slowing laser's logic in miniature, then a test
-- that walks units past turrets and measures their speed.

----------------------------------------------------------------------------------------------------
-- The logic
----------------------------------------------------------------------------------------------------

local SLOW_POWER = 18750 -- percent x max HP: 50% at 375 max HP (a big biter)
local CAP = 95
local LIFETIME = 60 -- ticks a turret's contribution lives after its last hit

local contributions = {} -- [unit number] = { [turret unit number] = last hit tick }
local tracked = {} -- [unit number] = unit
local schedule = {} -- [tick] = { [unit number] = true }
local wearing = {} -- [unit number] = percent currently worn

local hits, skipped, swaps, attach_errors = 0, 0, 0, 0

local function out(s)
  log("E2E|" .. s)
  pcall(function() game.print(s) end)
end

local function can_slow(e)
  return e.type == "unit" or e.type == "spider-unit"
end

local function per_laser(unit)
  local ok, maxhp = pcall(function() return unit.prototype.get_max_health(unit.quality) end)
  if not ok or maxhp == nil or maxhp <= 0 then return 0 end
  local pct = math.floor(SLOW_POWER / maxhp + 0.5)
  if pct > CAP then pct = CAP end
  return pct
end

local function find_worn(unit)
  for _, s in ipairs(unit.stickers or {}) do
    if s.name:sub(1, 9) == "e2e-slow-" then return s end
  end
  return nil
end

local function forget(key, unit)
  if unit and unit.valid then
    pcall(function()
      local s = find_worn(unit)
      if s then s.destroy() end
    end)
  end
  contributions[key], tracked[key], wearing[key] = nil, nil, nil
end

local function apply(unit)
  local key = unit.unit_number
  local c = contributions[key]
  if c == nil then return end
  local now, count, earliest = game.tick, 0, nil
  for tkey, tick in pairs(c) do
    if now - tick >= LIFETIME then
      c[tkey] = nil
    else
      count = count + 1
      if earliest == nil or tick < earliest then earliest = tick end
    end
  end
  local pct = math.min(CAP, count * per_laser(unit))
  if pct <= 0 then
    forget(key, unit)
    return
  end
  local current = find_worn(unit)
  local wanted = string.format("e2e-slow-%02d", pct)
  if current == nil or current.name ~= wanted then
    if current then current.destroy() end
    local ok, err = pcall(function()
      unit.surface.create_entity { name = wanted, position = unit.position, target = unit }
    end)
    if not ok then
      attach_errors = attach_errors + 1
      out("ERR|attach|" .. tostring(err))
    end
    swaps = swaps + 1
  else
    pcall(function() current.time_to_live = LIFETIME end)
  end
  wearing[key] = pct
  local at = earliest + LIFETIME
  schedule[at] = schedule[at] or {}
  schedule[at][key] = true
  tracked[key] = unit
end

local function register_hit(unit, id)
  local key = unit.unit_number
  contributions[key] = contributions[key] or {}
  contributions[key][id] = game.tick
  apply(unit)
end

script.on_event(defines.events.on_script_trigger_effect, function(ev)
  if ev.effect_id ~= "e2e-hit" then return end
  local unit, turret = ev.target_entity, ev.source_entity
  if not (unit and unit.valid and turret and turret.valid) then return end
  if not can_slow(unit) then
    skipped = skipped + 1
    return
  end
  hits = hits + 1
  register_hit(unit, turret.unit_number)
end)

local function logic_tick(tick)
  local due = schedule[tick]
  if not due then return end
  schedule[tick] = nil
  for key in pairs(due) do
    local unit = tracked[key]
    if unit and unit.valid then
      apply(unit)
    else
      contributions[key], tracked[key], wearing[key] = nil, nil, nil
    end
  end
end

----------------------------------------------------------------------------------------------------
-- The test
----------------------------------------------------------------------------------------------------

local SA, QUALITY = false, false
local surface
local jobs, ji, cur = {}, 0, nil
local arg_is_cost = false

local function add(job)
  jobs[#jobs + 1] = job
end

local function clear_turrets()
  for _, e in ipairs(surface.find_entities_filtered
    {
      area = { { -40, -80 }, { 40, 140 } },
      name = { "e2e-turret-0", "e2e-turret-10", "e2e-power", "medium-electric-pole" }
    }) do
    pcall(function() e.destroy() end)
  end
end

local function build_turrets(list)
  local made = {}
  for i, t in ipairs(list or {}) do
    local ok, err = pcall(function()
      local tur = surface.create_entity { name = t.name, position = { t.x, t.y }, force = "player" }
      tur.destructible = false
      made[i] = tur
      local pole = surface.create_entity
        {
          name = "medium-electric-pole",
          position = { t.x + 2.2, t.y + 2.2 },
          force = "player"
        }
      pole.destructible = false
      local pow = surface.create_entity { name = "e2e-power", position = { t.x + 4.4, t.y }, force = "player" }
      pow.destructible = false
    end)
    if not ok then out("INIT|turret error|" .. tostring(err)) end
  end
  return made
end

-- Average speed from the first moment the unit's y reaches a to the first moment it reaches b.
local function yspeed(a, b)
  local total, count, started = 0, 0, false
  for t = 1, cur.len do
    if cur.y[t] >= b then break end
    if cur.y[t] >= a then started = true end
    if started then
      total = total + cur.d[t]
      count = count + 1
    end
  end
  if count == 0 then return "?" end
  return string.format("%.4f", total / count)
end

local function yworn(a)
  for t = 1, cur.len do
    if cur.y[t] >= a then return cur.w[t] or -1 end
  end
  return -1
end

local function tspeed(t0, a, b)
  local total, count = 0, 0
  for t = t0 + a, t0 + b do
    if cur.d[t] then
      total = total + cur.d[t]
      count = count + 1
    end
  end
  if count == 0 then return "?" end
  return string.format("%.4f", total / count)
end

local function quality_of(unit)
  local q = "?"
  pcall(function() q = tostring(unit.quality):gsub("^%[LuaQualityPrototype: ", ""):gsub(" %(quality%)%]$", "") end)
  return q
end

local function finish_job()
  local j = cur.job
  if j.special == "demolisher" then
    local stickers = "?"
    pcall(function() stickers = tostring(#(cur.unit.stickers or {})) end)
    out(string.format("RES|%s|small-demolisher|ticks=%d|hook hits on it=%d|skipped=%d|stickers=%s|worn=%s|attach_errors=%d",
      j.id, cur.len, hits - cur.hits0, skipped - cur.skipped0, stickers,
      tostring(wearing[cur.key]), attach_errors - cur.errors0))
  elseif j.special == "damage" then
    out(string.format("RES|%s|stationary target under the 10%% turret|hook hits=%d|damage events=%d|health loss per damage event=%.3f|per hook hit=%.3f",
      j.id, hits - cur.hits0, cur.dmg_n or 0, (cur.dmg_n or 0) > 0 and (cur.dmg or 0) / cur.dmg_n or 0,
      ((cur.dmg or 0) / math.max(1, hits - cur.hits0))))
  elseif j.special == "cost" then
    local alive = 0
    for _, u in ipairs(cur.units) do
      if u.valid then alive = alive + 1 end
    end
    local slowed = 0
    for _ in pairs(wearing) do slowed = slowed + 1 end
    out(string.format("RES|%s|ticks=%d|units alive=%d|slowed now=%d|hits=%d|swaps=%d|attach_errors=%d",
      j.id, cur.len, alive, slowed, hits - cur.hits0, swaps - cur.swaps0, attach_errors - cur.errors0))
  else
    local line = string.format("RES|%s|%s|q=%s", j.id, j.kind, quality_of(cur.unit))
    for _, w in ipairs(j.yw or { { "during", 36, 56 } }) do
      line = line .. string.format("|%s(y%d..%d)=%s@%d%%", w[1], w[2], w[3], yspeed(w[2], w[3]), yworn(w[2]))
    end
    if cur.destroyed then
      for _, w in ipairs(j.tw or {}) do
        line = line .. string.format("|%s(T+%d..%d)=%s@%d%%", w[1], w[2], w[3],
          tspeed(cur.destroyed, w[2], w[3]), cur.w[cur.destroyed + w[2] + 5] or -1)
      end
      line = line .. string.format("|destroyed@t%d", cur.destroyed)
    end
    line = line .. string.format("|last y=%.2f|ticks=%d|hits=%d|swaps=%d|attach_errors=%d|stuck=%s",
      cur.last_y, cur.len, hits - cur.hits0, swaps - cur.swaps0, attach_errors - cur.errors0,
      tostring(cur.stuck_since ~= nil))
    if cur.stuck_since then line = line .. string.format("@t%d", cur.stuck_since) end
    out(line)
  end
  if cur.unit then pcall(function() cur.unit.destroy() end) end
  for _, u in ipairs(cur.units or {}) do pcall(function() u.destroy() end) end
  clear_turrets()
  for key, unit in pairs(tracked) do forget(key, unit) end
  schedule = {}
  cur = nil
end

local function start_job()
  ji = ji + 1
  if ji > #jobs then
    out(string.format("DONE|hits=%d|skipped=%d|swaps=%d|attach_errors=%d", hits, skipped, swaps, attach_errors))
    script.finish_test(true)
    return
  end
  local j = jobs[ji]
  local ok, err = pcall(function()
    cur = { job = j, t0 = game.tick, y = {}, d = {}, w = {}, len = 0, hits0 = hits, swaps0 = swaps,
      errors0 = attach_errors, skipped0 = skipped, last_move = 0 }
    cur.turrets = build_turrets(j.turrets)
    if j.special == "cost" then
      cur.units = {}
      for i = 1, 300 do
        local x = -20 + (i % 41)
        local u = surface.create_entity { name = "big-biter", position = { x, -70 + math.floor(i / 41) }, force = "enemy" }
        if u then
          cur.units[#cur.units + 1] = u
          pcall(function()
            u.commandable.set_command
            {
              type = defines.command.go_to_location,
              destination = { x, 140 },
              distraction = defines.distraction.none
            }
          end)
        end
      end
      return
    end
    local start = { 0, -60 }
    if j.special == "damage" then start = { 0, 45 } end
    if j.special == "demolisher" then start = { 0, 5 } end
    local u = surface.create_entity { name = j.kind, position = start, force = "enemy", quality = j.quality }
    cur.unit = u
    cur.key = u.unit_number
    cur.last = u.position
    cur.last_y = start[2]
    cur.ref_y = start[2]
    cur.health0 = u.health
    cur.health = u.health
    if j.special ~= "damage" and j.special ~= "demolisher" then
      local ok_cmd, cmd_err = pcall(function()
        u.commandable.set_command
        {
          type = defines.command.go_to_location,
          destination = { 0, 140 },
          distraction = defines.distraction.none
        }
      end)
      if not ok_cmd then out("NOTE|" .. j.id .. "|command error: " .. tostring(cmd_err)) end
    end
  end)
  if not ok then
    out("RES|" .. j.id .. "|ERROR " .. tostring(err))
    cur = nil
    start_job()
  end
end

local function job_tick(tick)
  local j, u = cur.job, cur.unit
  local t = tick - cur.t0
  cur.len = t
  if j.special == "cost" then
    -- Synthetic stress: every 40 ticks every unit is "hit" by one laser through the same code
    -- path the real hook uses, so all 300 units stay slowed for the whole run.
    if arg_is_cost and t % 40 == 0 then
      for _, u in ipairs(cur.units) do
        if u.valid then
          hits = hits + 1
          register_hit(u, 1)
        end
      end
    end
    if t >= j.max_ticks then
      finish_job()
      start_job()
    end
    return
  end
  if not u.valid then
    out("RES|" .. j.id .. "|UNIT INVALID at t" .. t .. "|last y=" .. string.format("%.2f", cur.last_y)
      .. "|hits=" .. (hits - cur.hits0) .. "|worn=" .. tostring(wearing[cur.key]))
    cur.unit = nil
    clear_turrets()
    for key, unit in pairs(tracked) do forget(key, unit) end
    schedule = {}
    cur = nil
    start_job()
    return
  end
  local p = u.position
  cur.y[t] = p.y
  cur.d[t] = math.sqrt((p.x - cur.last.x) ^ 2 + (p.y - cur.last.y) ^ 2)
  cur.w[t] = wearing[cur.key] or 0
  cur.last = p
  cur.last_y = p.y
  pcall(function() cur.health = u.health end)
  if math.abs(p.y - cur.ref_y) > 0.01 then
    cur.ref_y = p.y
    cur.last_move = t
    cur.stuck_since = nil
  elseif cur.stuck_since == nil and t - cur.last_move > 300 then
    cur.stuck_since = cur.last_move
  end
  if j.destroy_at_y and cur.destroyed == nil and p.y >= j.destroy_at_y then
    cur.destroyed = t
    pcall(function() cur.turrets[j.destroy_index].destroy() end)
  end
  local done = false
  if j.special == "demolisher" and t >= j.max_ticks then done = true end
  if j.special == "damage" and (hits - cur.hits0) >= 20 and cur.damage_tick == nil then cur.damage_tick = t end
  if j.special == "damage" and cur.damage_tick ~= nil and t > cur.damage_tick + 5 then done = true end
  if j.special == nil then
    if p.y >= (j.stop_y or 100) or t >= (j.max_ticks or 9000) or (cur.stuck_since ~= nil and not j.no_stuck_stop) then done = true end
  end
  if done then
    finish_job()
    start_job()
  end
end

local function setup()
  SA = script.active_mods["space-age"] ~= nil
  QUALITY = script.active_mods["quality"] ~= nil
  surface = game.surfaces[1]
  local timed = (script.test_arg == "cost" or script.test_arg == "noload")
  surface.request_to_generate_chunks({ 0, -45 }, timed and 25 or 30)
  if not timed then
    surface.request_to_generate_chunks({ 0, 40 }, 70)
  end
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -24, 24 do
    for y = -80, 140 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities_filtered { area = { { -30, -85 }, { 30, 145 } } }) do
    if e.type ~= "character" then pcall(function() e.destroy() end) end
  end
  pcall(function() game.map_settings.enemy_expansion.enabled = false end)
  pcall(function() game.map_settings.enemy_evolution.enabled = false end)
  pcall(function() game.forces["enemy"].kill_all_units() end)
  pcall(function()
    game.player.teleport({ -400, -400 })
    game.player.character.destructible = false
  end)

  local single = { { name = "e2e-turret-0", x = 14, y = 45 } }
  local A = { name = "e2e-turret-0", x = 14, y = 60 }
  local B = { name = "e2e-turret-0", x = -14, y = 45 }
  local arg = script.test_arg
  out("INIT|sa=" .. tostring(SA) .. " quality=" .. tostring(QUALITY) .. " test_arg=" .. tostring(arg))

  if arg == "cost" or arg == "noload" then
    arg_is_cost = (arg == "cost")
    add { id = "cost-" .. arg, special = "cost", max_ticks = 3600 }
    start_job()
    return
  end

  local approach = { { "before", -40, -20 }, { "during", 36, 56 } }
  add { id = "01-big-single-0pct", kind = "big-biter", turrets = single, yw = approach }
  add { id = "02-behemoth-single", kind = "behemoth-biter", turrets = single, yw = approach }
  add { id = "03-medium-cap", kind = "medium-biter", turrets = single, yw = approach, no_stuck_stop = true, max_ticks = 4000 }
  add { id = "04-small-cap", kind = "small-biter", turrets = single, yw = approach }
  add
  {
    id = "05-behemoth-two-turrets",
    kind = "behemoth-biter",
    turrets = { A, B },
    yw = { { "before", -40, -20 }, { "onlyB", 30, 38 }, { "both", 52, 57 } }
  }
  add
  {
    id = "06-behemoth-second-destroyed",
    kind = "behemoth-biter",
    turrets = { A, B },
    yw = { { "onlyB", 30, 38 }, { "both", 52, 57 } },
    tw = { { "afterB", 10, 40 }, { "after", 105, 130 }, { "later", 200, 230 } },
    destroy_at_y = 58,
    destroy_index = 2,
    stop_y = 125
  }
  add { id = "07-big-single-10pct", kind = "big-biter", turrets = { { name = "e2e-turret-10", x = 14, y = 45 } }, yw = approach }
  add { id = "10-damage-per-hit", kind = "e2e-target", special = "damage", turrets = { { name = "e2e-turret-10", x = 14, y = 45 } } }
  if QUALITY then
    add { id = "08-big-legendary", kind = "big-biter", quality = "legendary", turrets = single, yw = approach }
  end
  if SA then
    add { id = "09-demolisher", kind = "small-demolisher", special = "demolisher", turrets = { { name = "e2e-turret-0", x = 14, y = 5 } }, max_ticks = 400 }
  end
  start_job()
end

script.on_init(setup)

script.on_event(defines.events.on_entity_died, function(ev)
  if cur ~= nil and cur.unit ~= nil and ev.entity == cur.unit then
    local cause = "nil"
    pcall(function() cause = ev.cause and (ev.cause.name .. "/" .. ev.cause.type) or "nil" end)
    out(string.format("RES|%s|DIED at t%d|y=%.2f|cause=%s", cur.job.id, ev.tick - cur.t0, ev.entity.position.y, cause))
  end
end)

script.on_event(defines.events.on_entity_damaged, function(ev)
  if cur ~= nil and cur.job.special == "damage" and ev.entity == cur.unit then
    cur.dmg = (cur.dmg or 0) + (ev.final_damage_amount or 0)
    cur.dmg_n = (cur.dmg_n or 0) + 1
  end
end)

script.on_event(defines.events.on_tick, function(ev)
  logic_tick(ev.tick)
  if cur ~= nil then job_tick(ev.tick) end
end)
