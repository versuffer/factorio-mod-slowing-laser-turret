-- Throwaway scenario (ticket 16): one row of five test turrets, each with its own target.
-- Logs every hook event (H2|EV|...) and the shooting_target transitions of each turret,
-- then prints one summary line per turret and finishes the test.

local TURRETS =
{
  a = { name = "h2-turret-a", x = 0 },
  d = { name = "h2-turret-d", x = 40 },
  e = { name = "h2-turret-e", x = 80 },
  f = { name = "h2-turret-f", x = 120 },
  g = { name = "h2-turret-g", x = 160 }
}
local ORDER = { "a", "d", "e", "f", "g" }
local RUN_TICKS = 500

local refs = {}
local last_target = {}
local transitions = {}
local counts = {}

local function out(s)
  log("H2|" .. s)
  pcall(function() game.print(s) end)
end

local function desc(e)
  if e == nil then return "nil" end
  local ok, s = pcall(function() return e.name .. "/" .. e.type end)
  if ok and s ~= nil then return s end
  return "<invalid>"
end

local function letter_of(e)
  if e == nil then return "?" end
  local ok, n = pcall(function() return e.name end)
  if not ok or n == nil then return "?" end
  if n:find("marker0", 1, true) then return "f" end
  if n:find("marker", 1, true) then return "e" end
  return n:sub(-1)
end

local function bump(kind, letter)
  counts[kind] = counts[kind] or {}
  counts[kind][letter] = (counts[kind][letter] or 0) + 1
end

local function keys_of(t)
  if type(t) ~= "table" then return tostring(t) end
  local keys = {}
  for k, _ in pairs(t) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  return table.concat(keys, ",")
end

local function setup()
  local surface = game.surfaces[1]
  local tiles = {}
  for x = -20, 200 do
    for y = -34, 34 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities_filtered { area = { { -20, -34 }, { 200, 34 } } }) do
    if e.type ~= "character" then pcall(function() e.destroy() end) end
  end
  pcall(function() game.map_settings.enemy_expansion.enabled = false end)
  pcall(function() game.forces["enemy"].kill_all_units() end)
  pcall(function()
    game.player.teleport({ 0, 28 })
    game.player.character.destructible = false
  end)

  local has_sa = script.active_mods["space-age"] ~= nil
  for _, l in ipairs(ORDER) do
    local t = TURRETS[l]
    local ok, err = pcall(function()
      local tur = surface.create_entity { name = t.name, position = { t.x, 0 }, force = "player" }
      tur.destructible = false
      local pole = surface.create_entity { name = "medium-electric-pole", position = { t.x + 2.2, 2.2 }, force = "player" }
      pole.destructible = false
      local pow = surface.create_entity { name = "h2-power", position = { t.x + 4.4, 0 }, force = "player" }
      pow.destructible = false
      refs[l] = tur

      local tname = "h2-target"
      if l == "e" and has_sa then tname = "small-demolisher" end
      if l == "g" or (l == "e" and not has_sa) then tname = "h2-target-resist" end
      -- Indestructible units are not targeted by turrets, so the targets stay destructible
      -- and simply have a huge health pool.
      local tgt = surface.create_entity { name = tname, position = { t.x, -12 }, force = "enemy" }
      if tgt == nil then out("INIT|target not created " .. l .. " " .. tname) end
    end)
    if not ok then out("INIT|err " .. l .. "|" .. tostring(err)) end
    transitions[l] = {}
    last_target[l] = nil
  end
  out("INIT|done sa=" .. tostring(has_sa))
end

script.on_init(setup)

script.on_event(defines.events.on_script_trigger_effect, function(ev)
  local letter = letter_of(ev.cause_entity) .. "/" .. letter_of(ev.source_entity)
  bump("script", letter_of(ev.cause_entity))
  out(string.format("EV|script|%d|%s|src=%s|cause=%s|target=%s",
    ev.tick, tostring(ev.effect_id), desc(ev.source_entity), desc(ev.cause_entity), desc(ev.target_entity)))
end)

script.on_event(defines.events.on_entity_damaged, function(ev)
  local letter = letter_of(ev.cause)
  bump("damaged", letter)
  out(string.format("EV|damaged|%d|%s|src=%s|cause=%s|%s->%s",
    ev.tick, desc(ev.entity), desc(ev.source), desc(ev.cause),
    tostring(ev.original_damage_amount), tostring(ev.final_damage_amount)))
end)

script.on_event(defines.events.on_trigger_created_entity, function(ev)
  local letter = letter_of(ev.entity)
  local extra = ""
  pcall(function()
    local s = ev.source
    extra = "|src=" .. desc(s)
    if s and s.type == "beam" then
      local bs = s.get_beam_source()
      if bs == nil then
        extra = extra .. "|beamsource=nil"
      else
        extra = extra .. "|beamsource.entity=" .. desc(bs.entity) .. "|beamsource.keys=" .. keys_of(bs)
      end
    end
  end)
  local stuck = "?"
  pcall(function() stuck = desc(ev.entity.sticked_to) end)
  bump("created", letter)
  out(string.format("EV|created|%d|%s|sticked_to=%s%s", ev.tick, desc(ev.entity), stuck, extra))
end)

script.on_event(defines.events.on_tick, function(ev)
  local tick = ev.tick
  for _, l in ipairs(ORDER) do
    local tur = refs[l]
    if tur ~= nil and tur.valid then
      local ok, tgt = pcall(function() return tur.shooting_target end)
      local id = "nil"
      if ok and tgt ~= nil and tgt.valid then id = desc(tgt) end
      if id ~= last_target[l] then
        last_target[l] = id
        local tr = transitions[l]
        if #tr < 16 then tr[#tr + 1] = tostring(tick) .. ":" .. id end
      end
    end
  end
  if tick == RUN_TICKS then
    for _, l in ipairs(ORDER) do
      out(string.format("SUM|%s|script=%d|damaged=%d|created=%d|target transitions=%s",
        l, (counts.script or {})[l] or 0, (counts.damaged or {})[l] or 0, (counts.created or {})[l] or 0,
        table.concat(transitions[l], " ")))
    end
    script.finish_test(true)
  end
end)
