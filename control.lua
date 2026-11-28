-- Slowing Laser Turret — control stage.
-- The slow mechanics, carried over from prototypes/end-to-end (control.lua, block "The logic")
-- with the approved spec numbers (spec 5.2): base slow power 187.5 (50% at 375 max HP — a big
-- biter), slow cap 90%, contribution lifetime 1 second (60 ticks), one sticker prototype per
-- percent. The sticker step (1%) and the rounding are unchanged from the prototype (spec 11.2).
--
-- How it works: every hit reports the turret and the target through the beam's script effect;
-- each turret's contribution lives 60 ticks after its last hit; the worn slow is the sum of the
-- live contributions capped at 90%, applied as a single sticker of the matching percent and
-- refreshed (time_to_live) while it keeps hitting. The indicator therefore shows exactly while
-- the slow lasts (spec 5.2, ticket 18).
--
-- Slow progression (spec 5.2, ticket 19): the slow power is the base times (1 + the laser damage
-- bonus of the force that owns the turret) — the number the Laser Weapons Damage research raises
-- the turret's own damage by. The bonus is read when a hit lands and a contribution keeps the
-- slow it was given, so research that finishes mid-fight applies with the turret's next shot.

local NAME = "slowing-laser-turret"
local HIT_EFFECT = NAME .. "-hit"
local SLOW_PREFIX = NAME .. "-slow-"
local BASE_SLOW_POWER = 18750 -- percent x max HP without slow progression: 50% at 375 max HP (a big biter) (spec 5.2)
local CAP = 90 -- slow cap in percent (spec 5.2; a unit on the cap still crawls)
local LIFETIME = 60 -- ticks a laser's contribution lives after its last hit (spec 5.2)

local contributions, tracked, schedule, wearing

local function load_state()
  contributions = storage.contributions
  tracked = storage.tracked
  schedule = storage.schedule
  wearing = storage.wearing
end

----------------------------------------------------------------------------------------------------
-- The logic
----------------------------------------------------------------------------------------------------

local function can_slow(entity)
  return entity.type == "unit" or entity.type == "spider-unit"
end

-- The slow of one turret, in percent, from the target's max HP with quality (spec 5.2), grown by
-- the slow progression: base slow power x (1 + laser damage bonus) / max HP.
local function per_laser(unit, bonus)
  local ok, maxhp = pcall(function() return unit.prototype.get_max_health(unit.quality) end)
  if not ok or maxhp == nil or maxhp <= 0 then return 0 end
  local pct = math.floor(BASE_SLOW_POWER * (1 + bonus) / maxhp + 0.5)
  if pct > CAP then pct = CAP end
  return pct
end

local function find_worn(unit)
  for _, s in ipairs(unit.stickers or {}) do
    if string.sub(s.name, 1, #SLOW_PREFIX) == SLOW_PREFIX then return s end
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

-- Recount the live contributions and apply the matching sticker (or drop it).
local function apply(unit)
  local key = unit.unit_number
  local c = contributions[key]
  if c == nil then return end
  local now, total, earliest = game.tick, 0, nil
  for tkey, hit in pairs(c) do
    if now - hit.tick >= LIFETIME then
      c[tkey] = nil
    else
      total = total + hit.pct
      if earliest == nil or hit.tick < earliest then earliest = hit.tick end
    end
  end
  local pct = math.min(CAP, total)
  if pct <= 0 then
    forget(key, unit)
    return
  end
  local current = find_worn(unit)
  local wanted = string.format("%s%02d", SLOW_PREFIX, pct)
  if current == nil or current.name ~= wanted then
    if current then current.destroy() end
    local ok, err = pcall(function()
      unit.surface.create_entity { name = wanted, position = unit.position, target = unit }
    end)
    if not ok then log("slowing laser turret: sticker attach failed: " .. tostring(err)) end
  else
    pcall(function() current.time_to_live = LIFETIME end)
  end
  wearing[key] = pct
  local at = earliest + LIFETIME
  schedule[at] = schedule[at] or {}
  schedule[at][key] = true
  tracked[key] = unit
end

-- A turret's contribution carries the slow its hit gave it: the bonus is read here, and the
-- turret reads it again with its next shot.
local function register_hit(unit, turret)
  local key = unit.unit_number
  local bonus = turret.force.get_ammo_damage_modifier("laser")
  contributions[key] = contributions[key] or {}
  contributions[key][turret.unit_number] = { tick = game.tick, pct = per_laser(unit, bonus) }
  apply(unit)
end

-- The hit hook: the script effect in the mod's own beam fires once per shot, independent of
-- damage, resistances and shields (spec 4.2, measured in prototypes/beam-hook-2).
script.on_event(defines.events.on_script_trigger_effect, function(ev)
  if ev.effect_id ~= HIT_EFFECT then return end
  local unit, turret = ev.target_entity, ev.source_entity
  if not (unit and unit.valid and turret and turret.valid) then return end
  if not can_slow(unit) then return end -- demolishers and worms are shot but never slowed (spec 5.3)
  register_hit(unit, turret)
end)

script.on_event(defines.events.on_tick, function(ev)
  local due = schedule[ev.tick]
  if not due then return end
  schedule[ev.tick] = nil
  for key in pairs(due) do
    local unit = tracked[key]
    if unit and unit.valid then
      apply(unit)
    else
      contributions[key], tracked[key], wearing[key] = nil, nil, nil
    end
  end
end)

script.on_init(function()
  storage.contributions = {}
  storage.tracked = {}
  storage.schedule = {}
  storage.wearing = {}
  load_state()
end)

script.on_load(load_state)
