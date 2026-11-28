-- Tooltip test (ticket 23): checks the runtime tooltip line of the slowing laser turret from outside
-- the mod — one line per check, SLTEST|...; the test passes only if every check holds. Run with
-- tests/run.sh sa tooltip-test [slow-coefficient]; the expectations below are derived from the
-- startup slow coefficient (tests/run.sh writes it into the mod's settings file).
--
-- The checked line is the slow power: the coefficient K the slow of one turret is computed from,
-- slow (percent) = min(90%, K / max HP); K = 187.5 x (the startup slow coefficient) x (1 + the
-- force's laser damage bonus).
--
-- Checks:
--   A  turret built by script before the first tick: the per-load pass set its line (187.5 x c)
--   B  turret built by script after the pass (raises no build event): the line is set on its first hit
--   B' the coefficient acts on the slow: within 40 ticks of the first hit the biter wears the
--      sticker of min(90%, 50 x c); and not on the damage: 3 hits average the unchanged 2 per hit
--   C  a clone of A gets its line at once (on_entity_cloned)
--   1  laser-weapons-damage-1, bonus 0.2     -> K x 1.2 on A, B and C
--   2  automation, bonus unchanged           -> unchanged, still exactly one field on A
--   3  laser-weapons-damage-2..4, bonus 1.1  -> K x 2.1
--   4  laser-weapons-damage-5..6, bonus 2.3  -> K x 3.3
--   5  laser-weapons-damage-7.level = 11, ten completed levels, bonus 5.1 -> K x 6.1 (not capped)
--   6  a.clear_tooltip_fields()              -> 0 fields; level = 12 (bonus 5.8) -> the rescan
--                                             restores exactly one field, K x 6.8
--
-- Turret B is built around {60, 0}, out of turret A's 36 range: only B's slow and damage reach
-- the biter, so the worn percent is exactly one turret's contribution (A's would stack with it
-- into the 90% cap).

local NAME = "slowing-laser-turret"
local KEY = "tooltip.slowing-laser-turret-slow"
local SLOW_PREFIX = NAME .. "-slow-"
local TICK_LIMIT = 5000

local failures = 0
local surface
local c = 1 -- the run's startup slow coefficient, read in on_init
local a, b -- turrets: A (built at init near the origin), B (built after the per-load pass)
local cc -- the clone of A (kept off the name b to stay out of the ways of the biter variable)
local biter
local hook_hits = 0
local biter_hits, biter_dmg = 0, 0
local hit_tick, hits0, dmg0 = nil, 0, 0
local stage = "wait-first"
local name_form_logged = false

local function check(ok, label, detail)
  log(string.format("SLTEST|%s|%s|%s", ok and "ok" or "FAIL", label, tostring(detail)))
  if not ok then failures = failures + 1 end
end

-- The expected tooltip text for a laser damage bonus, from the run's startup coefficient: the same
-- rule the mod applies, K = 187.5 x c x (1 + bonus), up to two decimals, no trailing zeros.
local function expected_text(bonus)
  local power = 18750 * c * (1 + bonus) / 100
  local text = string.format("%.2f", power)
  text = text:gsub("0+$", "")
  text = text:gsub("%.$", "")
  return text .. " / max HP"
end

-- The worn slow of a unit, in percent, from the sticker the mod keeps on it.
local function worn_pct(unit)
  for _, s in ipairs(unit.stickers or {}) do
    if string.sub(s.name, 1, #SLOW_PREFIX) == SLOW_PREFIX then
      return tonumber(string.sub(s.name, #SLOW_PREFIX + 1)) or -1
    end
  end
  return 0
end

-- The turret's tooltip fields, or nil if the call fails.
local function fields_of(turret)
  local ok, fields = pcall(function() return turret.get_tooltip_fields() end)
  if not ok then
    log("SLTEST|note|get_tooltip_fields failed: " .. tostring(fields))
    return nil
  end
  return fields
end

-- Exactly one tooltip field, named by the mod's key (or the game's resolved string), with the given
-- value. Logs once which form the game returns for the name, and the raw value it carries.
local function check_line(turret, expected, label)
  local fields = fields_of(turret)
  if fields == nil then check(false, label, "get_tooltip_fields failed") return end
  if #fields ~= 1 then
    check(false, label, "expected 1 field, saw " .. #fields)
    return
  end
  local f = fields[1]
  local form, name = type(f.name), f.name
  if form == "table" then name = f.name[1] end
  if not name_form_logged then
    name_form_logged = true
    log(string.format("SLTEST|note|field id=%s name type=%s value=%s",
      tostring(f.id), form, tostring(f.value)))
  end
  check(name == KEY or name == "Slow", label .. " (name)",
    "expected " .. KEY .. " or the resolved string, saw " .. tostring(name))
  check(f.value == expected, label .. " (value)",
    "expected \"" .. expected .. "\", saw " .. tostring(f.value))
end

-- Place a helper entity (power pole, energy interface), nudging it onto a free spot if needed.
local function place(kind, pos)
  local e = surface.create_entity { name = kind, position = pos, force = "player" }
  if e and e.valid then return e end
  local spot = surface.find_non_colliding_position(kind, pos, 8, 0.5) or pos
  return surface.create_entity { name = kind, position = spot, force = "player" }
end

-- Build turret B by script after the per-load pass (so neither the pass nor a build event can give
-- it the line), its power, and a big biter above it walking into B's range.
local function build_b()
  local pos = surface.find_non_colliding_position(NAME, { 60, 0 }, 16, 0.5) or { 60, 0 }
  b = surface.create_entity { name = NAME, position = pos, force = "player" }
  storage.b = b
  if not (b and b.valid) then
    log("SLTEST|note|turret B not created: " .. tostring(b))
    return
  end
  b.destructible = false
  place("medium-electric-pole", { b.position.x + 2.2, b.position.y + 2.2 })
  place("electric-energy-interface", { b.position.x + 4.4, b.position.y })
  local spot = surface.find_non_colliding_position("big-biter", { b.position.x, b.position.y - 10 }, 8, 0.5)
    or { b.position.x, b.position.y - 10 }
  local ok, created = pcall(function()
    return surface.create_entity { name = "big-biter", position = spot, force = "enemy" }
  end)
  if ok and created and created.valid then
    biter = created
    pcall(function()
      biter.commandable.set_command
      {
        type = defines.command.go_to_location,
        destination = { b.position.x, b.position.y },
        distraction = defines.distraction.none
      }
    end)
  else
    log("SLTEST|note|biter not created: " .. tostring(created))
  end
end

local steps = {}

-- A was built by script before the first tick, so only the per-load pass can have set its line.
steps["wait-first"] = function(t)
  if t < 5 then return end
  check_line(a, expected_text(0), "A: line set by the first-tick pass")
  stage = "build-b"
end

steps["build-b"] = function()
  build_b()
  stage = "wait-hit"
end

-- B raises no build event and the per-load pass is done: its first hook hit is the line's setter.
steps["wait-hit"] = function(t)
  if hook_hits >= 1 then
    check_line(b, expected_text(0), "B: line set on the first hit")
    hit_tick, hits0, dmg0 = t, biter_hits, biter_dmg
    stage = "worn"
  elseif t >= 1500 then
    check(false, "B: line set on the first hit", "no hook hit on B by tick 1500")
    stage = "pre-clone"
  end
end

-- The coefficient acts on the slow: within 40 ticks of the first hit the biter wears the sticker
-- of exactly one turret's percent, min(90%, 50 x c) (50 x c = 187.5 x c / 375 max HP).
steps["worn"] = function(t)
  local worn = (biter and biter.valid) and worn_pct(biter) or 0
  local want = math.min(90, math.floor(50 * c + 0.5))
  if worn ~= 0 then
    check(worn == want, "B: worn slow follows the coefficient",
      "expected " .. want .. ", saw " .. worn)
    stage = "dmg"
  elseif t - hit_tick >= 40 then
    check(false, "B: worn slow follows the coefficient",
      "no sticker within 40 ticks of the first hit (want " .. want .. ")")
    stage = "dmg"
  end
end

-- ...and it does not act on the damage: once the biter has taken 3 hits of its own, they average
-- the unchanged 2 per hit (the damage share is a separate startup setting).
steps["dmg"] = function(t)
  local hits = biter_hits - hits0
  if hits >= 3 then
    local per = (biter_dmg - dmg0) / hits
    check(math.abs(per - 2.0) <= 0.05, "B: damage ignores the coefficient",
      string.format("expected 2.00, saw %.3f over %d hits", per, hits))
    stage = "pre-clone"
  elseif t - hit_tick >= 1200 then
    check(false, "B: damage ignores the coefficient",
      "only " .. hits .. " hits within the tick budget")
    stage = "pre-clone"
  end
end

steps["pre-clone"] = function()
  if not (a and a.valid and b and b.valid) then
    log("SLTEST|note|clone not possible: turret A or B is gone")
    stage = "research-1"
    return
  end
  local ok, cloned = pcall(function()
    return a.clone { position = { b.position.x + 6, b.position.y }, force = "player" }
  end)
  if ok and cloned and cloned.valid then
    cc = cloned
    storage.c = cc
    stage = "check-clone"
  else
    log("SLTEST|note|clone not possible: " .. tostring(cloned))
    stage = "research-1"
  end
end

steps["check-clone"] = function()
  check_line(cc, expected_text(0), "C: clone gets the line")
  stage = "research-1"
end

steps["research-1"] = function()
  local ok, err = pcall(function() game.forces.player.technologies["laser-weapons-damage-1"].researched = true end)
  if not ok then log("SLTEST|note|laser-weapons-damage-1 write failed: " .. tostring(err)) end
  stage = "check-research-1"
end

steps["check-research-1"] = function()
  check_line(a, expected_text(0.2), "A: follows research level 1")
  check_line(b, expected_text(0.2), "B: follows research level 1")
  if cc and cc.valid then check_line(cc, expected_text(0.2), "C: follows research level 1") end
  stage = "research-unrelated"
end

steps["research-unrelated"] = function()
  local ok, err = pcall(function() game.forces.player.technologies["automation"].researched = true end)
  if not ok then log("SLTEST|note|automation write failed: " .. tostring(err)) end
  stage = "check-unrelated"
end

steps["check-unrelated"] = function()
  check_line(a, expected_text(0.2), "A: unrelated research changes nothing")
  stage = "research-2-4"
end

steps["research-2-4"] = function()
  for _, name in ipairs({ "laser-weapons-damage-2", "laser-weapons-damage-3", "laser-weapons-damage-4" }) do
    local ok, err = pcall(function() game.forces.player.technologies[name].researched = true end)
    if not ok then log("SLTEST|note|" .. name .. " write failed: " .. tostring(err)) end
  end
  stage = "check-cap"
end

steps["check-cap"] = function()
  check_line(a, expected_text(1.1), "A: follows research to the cap")
  check_line(b, expected_text(1.1), "B: follows research to the cap")
  if cc and cc.valid then check_line(cc, expected_text(1.1), "C: follows research to the cap") end
  stage = "research-5-6"
end

steps["research-5-6"] = function()
  for _, name in ipairs({ "laser-weapons-damage-5", "laser-weapons-damage-6" }) do
    local ok, err = pcall(function() game.forces.player.technologies[name].researched = true end)
    if not ok then log("SLTEST|note|" .. name .. " write failed: " .. tostring(err)) end
  end
  stage = "check-5-6"
end

steps["check-5-6"] = function()
  check_line(a, expected_text(2.3), "A: follows research levels 1-6")
  check_line(b, expected_text(2.3), "B: follows research levels 1-6")
  if cc and cc.valid then check_line(cc, expected_text(2.3), "C: follows research levels 1-6") end
  stage = "level-11"
end

steps["level-11"] = function()
  local ok, err = pcall(function() game.forces.player.technologies["laser-weapons-damage-7"].level = 11 end)
  if not ok then log("SLTEST|note|laser-weapons-damage-7 level write failed: " .. tostring(err)) end
  stage = "check-level-11"
end

steps["check-level-11"] = function()
  check_line(a, expected_text(5.1), "A: ten completed levels (power is not capped)")
  check_line(b, expected_text(5.1), "B: ten completed levels (power is not capped)")
  stage = "clear-fields"
end

steps["clear-fields"] = function()
  local ok = pcall(function() a.clear_tooltip_fields() end)
  local fields = ok and fields_of(a) or nil
  check(fields ~= nil and #fields == 0, "A: fields cleared",
    fields and tostring(#fields) or "get_tooltip_fields failed")
  local ok, err = pcall(function() game.forces.player.technologies["laser-weapons-damage-7"].level = 12 end)
  if not ok then log("SLTEST|note|laser-weapons-damage-7 level write failed: " .. tostring(err)) end
  stage = "check-restored"
end

steps["check-restored"] = function()
  check_line(a, expected_text(5.8), "A: line restored after clearing")
  stage = "cleanup"
end

steps["cleanup"] = function()
  if biter and biter.valid then pcall(function() biter.destroy() end) end
  log(string.format("SLTEST|done|failures=%d", failures))
  script.finish_test(failures == 0)
  stage = "done"
end

script.on_event(defines.events.on_script_trigger_effect, function(ev)
  if ev.effect_id ~= NAME .. "-hit" then return end
  if ev.source_entity == b then hook_hits = hook_hits + 1 end
end)

script.on_event(defines.events.on_entity_damaged, function(ev)
  if biter and ev.entity == biter then
    biter_hits = biter_hits + 1
    biter_dmg = biter_dmg + (ev.final_damage_amount or 0)
  end
end)

script.on_event(defines.events.on_tick, function(ev)
  if stage == "done" then return end
  if ev.tick >= TICK_LIMIT and stage ~= "cleanup" then
    check(false, "reached the tick limit", "stuck in stage " .. tostring(stage))
    stage = "cleanup"
  end
  local step = steps[stage]
  if step then step(ev.tick) end
end)

----------------------------------------------------------------------------------------------------
-- Setup
----------------------------------------------------------------------------------------------------

script.on_init(function()
  local sa = script.active_mods["space-age"] ~= nil
  local quality = script.active_mods["quality"] ~= nil
  local okc, coef = pcall(function() return settings.startup["slowing-laser-turret-slow-coefficient"].value end)
  c = (okc and type(coef) == "number") and coef or 1
  log(string.format("SLTEST|env|space-age=%s|quality=%s|slow-coefficient=%s",
    tostring(sa), tostring(quality), tostring(c)))
  surface = game.surfaces[1]
  surface.request_to_generate_chunks({ 0, 0 }, 3)
  surface.request_to_generate_chunks({ 60, 0 }, 3)
  surface.force_generate_chunk_requests()

  -- Flat grass over both play boxes so the placements are deterministic (the mechanics test's
  -- method), then clear everything but the player out of them.
  local tiles = {}
  for x = -24, 24 do
    for y = -24, 24 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  for x = 36, 84 do
    for y = -24, 24 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, box in ipairs({ { { -24, -24 }, { 24, 24 } }, { { 36, -24 }, { 84, 24 } } }) do
    for _, e in ipairs(surface.find_entities_filtered { area = box }) do
      if e.type ~= "character" then pcall(function() e.destroy() end) end
    end
  end
  pcall(function() game.map_settings.enemy_expansion.enabled = false end)
  pcall(function() game.map_settings.enemy_evolution.enabled = false end)
  pcall(function() game.forces["enemy"].kill_all_units() end)
  pcall(function()
    game.player.teleport({ -400, -400 })
    game.player.character.destructible = false
  end)

  -- Turret A: built by script before the first tick, so only the per-load pass can have given it
  -- the line — script-made entities raise no build event.
  local pos = surface.find_non_colliding_position(NAME, { 0, 0 }, 16, 0.5) or { 0, 0 }
  a = surface.create_entity { name = NAME, position = pos, force = "player" }
  storage.a = a
  if a and a.valid then
    a.destructible = false
    place("medium-electric-pole", { a.position.x + 2.2, a.position.y + 2.2 })
    place("electric-energy-interface", { a.position.x + 4.4, a.position.y })
  else
    log("SLTEST|note|turret A not created: " .. tostring(a))
  end
  stage = "wait-first"
end)
