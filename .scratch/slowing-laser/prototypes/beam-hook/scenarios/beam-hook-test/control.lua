-- Throwaway headless test for ticket 16: what does a beam-delivered "script" trigger
-- effect report in on_script_trigger_effect, and how often does it fire per shot?
-- Three turrets (a = script in beam action, b = same with damage 0, c = script in the
-- turret's own action, Tesla style), each running 600 ticks against a medium biter and
-- 600 ticks against a 100% laser resistant target (small demolisher with Space Age,
-- else the slpl-proto-resist-unit). Run through run.sh in the mod root.

local PREFIX = "slpl-proto-hit-"
local TURRETS =
{
  a = { name = "slpl-proto-turret-a", x = -30 },
  b = { name = "slpl-proto-turret-b", x = 0 },
  c = { name = "slpl-proto-turret-c", x = 30 }
}
local HALF_AREA = 45
local CASE_TICKS = 600

-- print = log() + game.print, as the ticket asks.
local function out(line)
  log(line)
  pcall(function() game.print(line) end)
end

local function desc(entity)
  if entity == nil then return "nil" end
  local ok, result = pcall(function() return entity.name .. "/" .. entity.type end)
  if not ok then return "<invalid>" end
  return result
end

local cases = {} -- "letter:target" -> accumulator
local active = {} -- letter -> target key of the currently open case
local power_built = {}

local function case(letter, target_key)
  local key = letter .. ":" .. target_key
  if cases[key] == nil then
    cases[key] =
    {
      letter = letter,
      target = target_key,
      target_name = "-",
      target_ref = nil,
      script_ticks = {},
      damaged_ticks = {},
      seg_ticks = {},
      source = "nil",
      cause = "nil",
      target_desc = "nil",
      seg_target_desc = "nil",
      seg_unit_desc = "nil",
      dmg_samples = {}
    }
  end
  return cases[key]
end

local function is_our_turret(entity)
  if entity == nil or not entity.valid then return nil end
  for letter, t in pairs(TURRETS) do
    if entity.name == t.name then return letter end
  end
  return nil
end

-- Events ---------------------------------------------------------

script.on_event(defines.events.on_script_trigger_effect, function(event)
  local ok, err = pcall(function()
    out(string.format(
      "EVT|%d|on_script_trigger_effect|effect_id=%s|source_entity=%s|cause_entity=%s|target_entity=%s",
      event.tick, tostring(event.effect_id), desc(event.source_entity), desc(event.cause_entity), desc(event.target_entity)))
    if type(event.effect_id) ~= "string" or string.sub(event.effect_id, 1, #PREFIX) ~= PREFIX then return end
    local letter = string.sub(event.effect_id, #PREFIX + 1, #PREFIX + 1)
    local target_key = active[letter]
    if target_key == nil then return end
    local c = case(letter, target_key)
    table.insert(c.script_ticks, event.tick)
    c.source = desc(event.source_entity)
    c.cause = desc(event.cause_entity)
    c.target_desc = desc(event.target_entity)
    -- What a segmented unit reports: the hit entity may be a segment; map it to the unit.
    if event.target_entity ~= nil and event.target_entity.valid and event.target_entity.type == "segment" then
      c.seg_target_desc = desc(event.target_entity)
      c.seg_unit_desc = desc(event.target_entity.segmented_unit)
    end
  end)
  if not ok then out("ERR|on_script_trigger_effect|" .. tostring(err)) end
end)

script.on_event(defines.events.on_entity_damaged, function(event)
  local ok, err = pcall(function()
    out(string.format(
      "EVT|%d|on_entity_damaged|effect_id=-|target_entity=%s|source_entity=%s|cause_entity=%s|damage=%s->%s %s",
      event.tick, desc(event.entity), desc(event.source), desc(event.cause),
      tostring(event.original_damage_amount), tostring(event.final_damage_amount), tostring(event.damage_type)))
    -- attribute the event to a case only when our turret pulled the trigger (or our beam dealt it)
    local letter = is_our_turret(event.cause)
    if letter == nil and event.source ~= nil and event.source.valid then
      for l in pairs(TURRETS) do
        if event.source.name == "slpl-proto-beam-" .. l then letter = l end
      end
    end
    if letter ~= nil and active[letter] ~= nil then
      local c = case(letter, active[letter])
      table.insert(c.damaged_ticks, event.tick)
      if #c.dmg_samples < 5 then
        table.insert(c.dmg_samples, tostring(event.original_damage_amount) .. "->" .. tostring(event.final_damage_amount))
      end
    end
  end)
  if not ok then out("ERR|on_entity_damaged|" .. tostring(err)) end
end)

-- Extra fact for the demolisher case: which damage event does a segmented unit raise.
pcall(function()
  script.on_event(defines.events.on_segmented_unit_damaged, function(event)
    local ok, err = pcall(function()
      out(string.format(
        "EVT|%d|on_segmented_unit_damaged|effect_id=-|segmented_unit=%s|source_entity=%s|cause_entity=%s|damage=%s->%s %s",
        event.tick, desc(event.segmented_unit), desc(event.source), desc(event.cause),
        tostring(event.original_damage_amount), tostring(event.final_damage_amount), tostring(event.damage_type)))
      local letter = is_our_turret(event.cause)
      if letter == nil and event.source ~= nil and event.source.valid then
        for l in pairs(TURRETS) do
          if event.source.name == "slpl-proto-beam-" .. l then letter = l end
        end
      end
      if letter ~= nil and active[letter] ~= nil then
        local c = case(letter, active[letter])
        table.insert(c.seg_ticks, event.tick)
      end
    end)
    if not ok then out("ERR|on_segmented_unit_damaged|" .. tostring(err)) end
  end)
end)

-- Setup and cases ------------------------------------------------

local function build_turrets(surface)
  for letter, t in pairs(TURRETS) do
    local ok, err = pcall(function()
      local turret = surface.create_entity { name = t.name, position = { t.x, 0 }, force = "player" }
      power_built[letter] = false
      if turret == nil then
        out("NOTE|turret " .. letter .. " failed to build at " .. t.x)
        return
      end
      turret.destructible = false -- the targets must not break the case by damaging it
      local pole = surface.create_entity { name = "medium-electric-pole", position = { t.x + 2.2, 2.2 }, force = "player" }
      local power = surface.create_entity { name = "slpl-proto-power", position = { t.x + 4.4, 0 }, force = "player" }
      if pole ~= nil then pole.destructible = false end
      if power ~= nil then
        power.destructible = false
        power_built[letter] = true
      end
      out("INIT|turret " .. letter .. " built, power=" .. tostring(power_built[letter] and pole ~= nil))
    end)
    if not ok then out("ERR|build " .. letter .. "|" .. tostring(err)) end
  end
end

local function flatten(surface)
  local tiles = {}
  for x = -HALF_AREA, HALF_AREA do
    for y = -HALF_AREA, HALF_AREA do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  local area = { { -HALF_AREA, -HALF_AREA }, { HALF_AREA, HALF_AREA } }
  for _, ent in ipairs(surface.find_entities_filtered { area = area }) do
    if ent.type ~= "character" then
      pcall(function() ent.destroy() end)
    end
  end
  pcall(function() game.map_settings.enemy_expansion.enabled = false end)
  pcall(function() game.forces["enemy"].kill_all_units() end)
  if game.player ~= nil and game.player.valid then
    pcall(function() game.player.teleport({ 0, 30 }) end)
    -- a demolisher that wanders toward the player must not end the test
    pcall(function() game.player.character.destructible = false end)
  end
end

local function setup()
  out("INIT|space-age=" .. tostring(script.active_mods["space-age"] ~= nil)
    .. " segmented_units=" .. tostring(script.feature_flags["segmented_units"] ~= nil))
  local surface = game.surfaces[1]
  flatten(surface)
  build_turrets(surface)
end

local function spawn_targets(target_key)
  local surface = game.surfaces[1]
  local has_sa = script.active_mods["space-age"] ~= nil
  for letter, t in pairs(TURRETS) do
    local ok, err = pcall(function()
      active[letter] = letter .. ":" .. target_key
      local c = case(letter, target_key)
      local name, dy
      if target_key == "biter" then
        name, dy = "medium-biter", 12
      elseif has_sa then
        name, dy = "small-demolisher", 16 -- segmented-unit, laser resistance 100
      else
        name, dy = "slpl-proto-resist-unit", 12
      end
      local ent = surface.create_entity { name = name, position = { t.x, dy }, force = "enemy" }
      if ent == nil and name == "small-demolisher" then
        out("NOTE|small-demolisher could not be created for turret " .. letter .. "; using resist unit")
        name, dy = "slpl-proto-resist-unit", 12
        ent = surface.create_entity { name = name, position = { t.x, dy }, force = "enemy" }
      end
      c.target_name = name
      c.target_ref = ent
      if ent == nil then
        out("NOTE|no target for turret " .. letter .. " case " .. target_key)
        active[letter] = nil
      end
    end)
    if not ok then out("ERR|spawn " .. letter .. ":" .. target_key .. "|" .. tostring(err)) end
  end
end

local function close_targets(target_key)
  for letter in pairs(TURRETS) do
    local key = letter .. ":" .. target_key
    local c = cases[key]
    if c ~= nil then
      if c.target_ref ~= nil and c.target_ref.valid then
        pcall(function() c.target_ref.destroy() end)
      end
      c.target_ref = nil
    end
    if active[letter] == key then active[letter] = nil end
  end
end

local function teardown()
  local surface = game.surfaces[1]
  local names = {}
  for _, t in pairs(TURRETS) do names[#names + 1] = t.name end
  names[#names + 1] = "slpl-proto-power"
  names[#names + 1] = "medium-electric-pole"
  for _, ent in ipairs(surface.find_entities_filtered { name = names }) do
    pcall(function() ent.destroy() end)
  end
end

-- Reporting ------------------------------------------------------

local function offsets(ticks, limit)
  if #ticks == 0 then return "-" end
  local parts = {}
  for i, tk in ipairs(ticks) do
    if i > limit then break end
    parts[#parts + 1] = tostring(tk - ticks[1])
  end
  return table.concat(parts, ",")
end

local function trigger_finding(c)
  local n, d = #c.script_ticks, #c.damaged_ticks
  local per_shot = "unknown"
  if d > 0 then
    if n == d then per_shot = "1/shot"
    elseif n == 2 * d then per_shot = "2/shot"
    else per_shot = n .. "/" .. d .. "shot" end
  end
  local deltas = {}
  local pairs_n = math.min(n, d, 6)
  for i = 1, pairs_n do
    deltas[#deltas + 1] = tostring(c.damaged_ticks[i] - c.script_ticks[i])
  end
  return string.format(
    "%d script events / %d damaged events, per shot=%s, rel tick pattern=[%s], script->damage tick delta=[%s]",
    n, d, per_shot, offsets(c.script_ticks, 8), table.concat(deltas, ","))
end

local function verdict_for_triggers(c)
  local n, d = #c.script_ticks, #c.damaged_ticks
  if n == 0 then return "UNKNOWN" end
  if d > 0 and n == d then return "PASS" end
  if n == 2 * d and n > 0 then return "FAIL" end
  return "UNKNOWN"
end

local function identities_finding(c)
  local turret_name = TURRETS[c.letter].name
  local route = "neither cause_entity nor source_entity names the turret"
  if string.find(c.cause, turret_name, 1, true) then route = "cause_entity is the turret"
  elseif string.find(c.source, "slpl-proto-beam-" .. c.letter, 1, true) then route = "source_entity is the beam" end
  return route .. " (source_entity=" .. c.source .. ", cause_entity=" .. c.cause .. ", target_entity=" .. c.target_desc .. ")"
end

local function verdict_for_identities(c)
  if c.source == "nil" and c.cause == "nil" then return "UNKNOWN" end
  local turret_name = TURRETS[c.letter].name
  if string.find(c.cause, turret_name, 1, true) or string.find(c.source, "slpl-proto-beam-" .. c.letter, 1, true) then
    return "PASS"
  end
  return "FAIL"
end

local function report_and_finish()
  local has_sa = script.active_mods["space-age"] ~= nil
  if not has_sa then out("SKIPPED|no space-age") end

  local function emit(letter, target_key, verdict, finding)
    out("RESULT|" .. string.upper(letter) .. "|" .. verdict .. "|" .. target_key .. ": " .. finding)
  end

  -- 1. triggers per shot and their ticks (turret A, plain damage)
  local a = cases["a:biter"]
  if a == nil or #a.script_ticks == 0 then
    out("RESULT|A|UNKNOWN|biter: no script events measured; case failed to build or never fired")
  else
    emit("a", "biter", verdict_for_triggers(a), "script in beam action: " .. trigger_finding(a))
  end

  -- 2. what source_entity / cause_entity are for a beam delivery
  if a ~= nil then
    emit("a", "biter", verdict_for_identities(a), "script in beam action: " .. identities_finding(a))
  end
  local b = cases["b:biter"]
  if b ~= nil and #b.script_ticks > 0 then
    emit("b", "biter", verdict_for_identities(b), "zero damage: " .. identities_finding(b))
  end

  -- 3. zero damage (turret B)
  if b == nil then
    out("RESULT|B|UNKNOWN|biter: case failed to build or never fired")
  else
    local n, d = #b.script_ticks, #b.damaged_ticks
    local verdict = "UNKNOWN"
    if n > 0 then verdict = "PASS" end
    emit("b", "biter", verdict,
      "zero damage: " .. trigger_finding(b) .. "; the effect fires with zero damage: " .. tostring(n > 0)
      .. "; on_entity_damaged fired: " .. tostring(d > 0))
  end

  -- 4. 100% laser resistance (turrets A/B against demolisher or resist unit)
  local function resist_case(letter)
    local c = cases[letter .. ":resist"]
    if c == nil then
      emit(letter, "resist", "UNKNOWN", "case failed to build or never fired")
      return
    end
    local n, d, s = #c.script_ticks, #c.damaged_ticks, #c.seg_ticks
    local verdict = "UNKNOWN"
    if n > 0 then verdict = "PASS" end
    emit(letter, "resist", verdict,
      "target=" .. c.target_name .. ": script events=" .. n .. ", on_entity_damaged=" .. d
      .. " (samples " .. table.concat(c.dmg_samples, " ") .. "), on_segmented_unit_damaged=" .. s
      .. "; the effect fires at 100% resistance: " .. tostring(n > 0))
  end
  resist_case("a")
  resist_case("b")
  resist_case("c")

  -- 5. what target_entity is for a segmented unit
  local a_resist = cases["a:resist"]
  if not has_sa then
    out("RESULT|A|UNKNOWN|resist: segmented-unit case not run in this variant")
  elseif a_resist ~= nil and a_resist.target_name == "small-demolisher" then
    local verdict = (#a_resist.script_ticks > 0) and "PASS" or "UNKNOWN"
    out("RESULT|A|" .. verdict .. "|resist: target_entity=" .. a_resist.target_desc
      .. ", of the segment entities hit: " .. a_resist.seg_target_desc
      .. ", its segmented_unit=" .. a_resist.seg_unit_desc)
  else
    out("RESULT|A|UNKNOWN|resist: demolisher not used (fallback target=" .. (a_resist and a_resist.target_name or "-") .. ")")
  end

  -- 6. turret C, script effect beside the beam delivery (Tesla style)
  local c = cases["c:biter"]
  if c == nil or #c.script_ticks == 0 then
    out("RESULT|C|UNKNOWN|biter: no script events measured; case failed to build or never fired")
  else
    emit("c", "biter", verdict_for_triggers(c), "script in turret action: " .. trigger_finding(c))
    emit("c", "biter", verdict_for_identities(c), "script in turret action: " .. identities_finding(c))
    -- comparison with turret A
    local same = (a ~= nil) and (#c.script_ticks == #a.script_ticks) or false
    out("RESULT|C|UNKNOWN|biter: comparison with A - same script-event count=" .. tostring(same)
      .. " (A=" .. (a and #a.script_ticks or -1) .. ", C=" .. #c.script_ticks .. ")"
      .. "; A rel pattern=[" .. (a and offsets(a.script_ticks, 8) or "-") .. "]"
      .. ", C rel pattern=[" .. offsets(c.script_ticks, 8) .. "]"
      .. "; A source=" .. (a and a.source or "-") .. ", C source=" .. c.source)
  end

  out("DONE|measured; calling finish_test")
  local ok, err = pcall(function() script.finish_test(true) end)
  if not ok then out("ERR|finish_test|" .. tostring(err)) end
end

-- Schedule -------------------------------------------------------

script.on_init(function()
  local ok, err = pcall(setup)
  if not ok then out("ERR|setup|" .. tostring(err)) end
end)

local steps =
{
  { tick = 10, fn = function() spawn_targets("biter") end },
  { tick = 10 + CASE_TICKS, fn = function()
      close_targets("biter")
      spawn_targets("resist")
    end },
  { tick = 10 + 2 * CASE_TICKS, fn = function() close_targets("resist") end },
  { tick = 10 + 2 * CASE_TICKS + 40, fn = function()
      teardown()
      report_and_finish()
    end }
}

script.on_event(defines.events.on_tick, function(event)
  for _, s in ipairs(steps) do
    if not s.done and event.tick >= s.tick then
      s.done = true
      local ok, err = pcall(s.fn)
      if not ok then out("ERR|step@" .. s.tick .. "|" .. tostring(err)) end
    end
  end
end)
