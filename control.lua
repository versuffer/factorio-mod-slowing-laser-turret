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
-- the turret's own damage by — times the slow coefficient, a startup setting
-- (slowing-laser-turret-slow-coefficient, default 1) that scales the turret's slow. The bonus is
-- read when a hit lands and a contribution keeps the slow it was given, so research that finishes
-- mid-fight applies with the turret's next shot.
--
-- Tooltip (ticket 23): every turret's tooltip carries one line: the slow power — the coefficient the slow is
-- computed from, slow (percent) = min(90%, slow power / max HP) — with the force's current laser damage bonus.
-- It is set when a turret appears, on the first tick after every load (script-made turrets raise no build
-- event), lazily on a turret's first hit, and refreshed when the force's laser damage bonus changes. Needs
-- base 2.1.7 (LuaEntity::set_tooltip_field).
--
-- Target priority (0.4.1, ticket 27): every turret locks the nearest enemy unit in range that is
-- not slowed yet and not locked by another turret, and keeps firing at it even once its own hits
-- have slowed it; it leaves the target only when that target dies or leaves the range, then
-- chooses again. With no un-slowed enemy in range the turret targets like a regular laser turret.
-- This is the turret's permanent behaviour with no switch and no persistence: a relative-GUI
-- widget cannot be placed inside the vanilla turret window (measured in game — all four anchor
-- positions land outside the frame), so no per-turret switch is offered. Measured engine facts
-- (ticket 26): a target written to shooting_target is honoured at once and kept while it is valid
-- and in range, so the mod only ever assigns when it has nothing valid locked. The check runs
-- every PRIORITY_POLL ticks; the area searches a fresh choice costs are capped per poll
-- (QUERY_BUDGET), turrets that had to wait are served first at the next poll (oldest first), so
-- heavy fighting can neither pile the searches into one tick nor starve a turret.

local NAME = "slowing-laser-turret"
local HIT_EFFECT = NAME .. "-hit"
local SLOW_PREFIX = NAME .. "-slow-"
local BASE_SLOW_POWER = 18750 -- percent x max HP without slow progression: 50% at 375 max HP (a big biter) (spec 5.2)
local CAP = 90 -- slow cap in percent (spec 5.2; a unit on the cap still crawls)
local LIFETIME = 60 -- ticks a laser's contribution lives after its last hit (spec 5.2)
local TOOLTIP_KEY = "tooltip.slowing-laser-turret-slow"
local SETTING_COEFFICIENT = "slowing-laser-turret-slow-coefficient"
local PRIORITY_POLL = 10 -- ticks between the target checks
local PRIORITY_RANGE = 35 -- tiles a locked or candidate target may be away (the turret's range is 36)
local REASSERT_LIMIT = 3 -- polls a dropped lock is re-assigned before it is given up
local QUERY_BUDGET = 6 -- area searches per poll at most; the rest wait for the next poll

local contributions, tracked, schedule, wearing
local pass_due = false -- set in on_init and on_load: the first tick then gives every turret its line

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

-- The slow coefficient, a startup setting that scales the slow power (default 1). It cannot
-- change during a game, so reading it per hit is cheap and always current.
local function coefficient()
  local s = settings.startup[SETTING_COEFFICIENT]
  return s and s.value or 1
end

-- The slow of one turret, in percent, from the target's max HP with quality (spec 5.2), grown by
-- the slow progression and scaled by the slow coefficient setting: base slow power x (1 + laser
-- damage bonus) x coefficient / max HP.
local function per_laser(unit, bonus)
  local ok, maxhp = pcall(function() return unit.prototype.get_max_health(unit.quality) end)
  if not ok or maxhp == nil or maxhp <= 0 then return 0 end
  local pct = math.floor(BASE_SLOW_POWER * (1 + bonus) * coefficient() / maxhp + 0.5)
  if pct > CAP then pct = CAP end
  return pct
end

-- The tooltip line's text: the slow power — the coefficient the slow of one turret is computed from,
-- slow (percent) = min(cap, slow power / max HP) — with the force's current laser damage bonus. Up to
-- two decimals, no trailing zeros.
local function tooltip_text(force)
  local bonus = force.get_ammo_damage_modifier("laser")
  local power = BASE_SLOW_POWER * (1 + bonus) * coefficient() / 100
  local text = string.format("%.2f", power)
  text = text:gsub("0+$", "")
  text = text:gsub("%.$", "")
  return text .. " / max HP"
end

-- Give the turret its tooltip line, or update it. The field's id is kept per turret so a refresh
-- updates the existing line instead of adding one. Needs base 2.1.7: on an older game the method
-- is missing and the line is simply absent.
local function show_tooltip(turret)
  if not (turret and turret.valid and turret.name == NAME) then return end
  -- Every turret the mod has met; the priority check polls exactly these.
  storage.turrets = storage.turrets or {}
  storage.turrets[turret.unit_number] = turret
  storage.tooltip = storage.tooltip or {}
  local field = { name = { TOOLTIP_KEY }, value = tooltip_text(turret.force) }
  local id = storage.tooltip[turret.unit_number]
  if id then field.id = id end
  local ok, new_id = pcall(function() return turret.set_tooltip_field(field) end)
  if ok and new_id then
    storage.tooltip[turret.unit_number] = new_id
  elseif not ok then
    log("slowing laser turret: tooltip field failed: " .. tostring(new_id))
  end
end

-- Set the line on every existing turret: run once on the first tick after every load.
local function tooltip_pass()
  for _, surface in pairs(game.surfaces) do
    for _, turret in ipairs(surface.find_entities_filtered { name = NAME }) do
      show_tooltip(turret)
    end
  end
end

local function bonus_of(force)
  return force.get_ammo_damage_modifier("laser")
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
  -- A turret made by script mid-game raises no build event and the per-load pass is long past: its
  -- first hit is the last chance to give it the line.
  if not (storage.tooltip and storage.tooltip[turret.unit_number]) then show_tooltip(turret) end
end

----------------------------------------------------------------------------------------------------
-- Target priority
----------------------------------------------------------------------------------------------------

local poll_queries = 0 -- area searches made in the current poll, reset by priority_check

local function is_enemy_unit(turret, e)
  return e.valid and (e.type == "unit" or e.type == "spider-unit") and e.force ~= nil
    and not turret.force.is_friend(e.force)
end

local function is_slowed(unit)
  return find_worn(unit) ~= nil
end

local function within_range(turret, unit)
  local a, b = turret.position, unit.position
  return ((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) ^ 0.5 <= PRIORITY_RANGE
end

local function release_lock(turret_id)
  storage.lock, storage.lock_owner = storage.lock or {}, storage.lock_owner or {}
  local lock = storage.lock[turret_id]
  if lock and storage.lock_owner[lock.id] == turret_id then storage.lock_owner[lock.id] = nil end
  storage.lock[turret_id] = nil
end

local function lock_on(turret, target)
  release_lock(turret.unit_number)
  storage.lock[turret.unit_number] = { target = target, id = target.unit_number, reassert = 0 }
  storage.lock_owner[target.unit_number] = turret.unit_number
end

-- Pick the nearest enemy unit in range that is not slowed and not locked by another turret. Costs
-- one area search; when the poll's budget is spent the turret stays unlocked — a regular laser
-- turret until its turn — and is marked waiting, and the next poll serves the oldest waiters first.
local function choose_target(turret)
  if poll_queries >= QUERY_BUDGET then
    storage.wait = storage.wait or {}
    storage.wait[turret.unit_number] = game.tick
    return
  end
  local pos, best, best_d = turret.position, nil, math.huge
  local r = PRIORITY_RANGE + 1
  local found = turret.surface.find_entities_filtered
    { area = { { pos.x - r, pos.y - r }, { pos.x + r, pos.y + r } }, type = { "unit", "spider-unit" } }
  poll_queries = poll_queries + 1
  if storage.wait then storage.wait[turret.unit_number] = nil end
  for _, e in ipairs(found) do
    if is_enemy_unit(turret, e) and not is_slowed(e) and not storage.lock_owner[e.unit_number] then
      local d = ((e.position.x - pos.x) ^ 2 + (e.position.y - pos.y) ^ 2) ^ 0.5
      if d <= PRIORITY_RANGE and d < best_d then best, best_d = e, d end
    end
  end
  if best then
    local ok = pcall(function() turret.shooting_target = best end)
    if ok then lock_on(turret, best) end
  end
end

local function forget_turret(turret_id)
  release_lock(turret_id)
  storage.turrets[turret_id] = nil
  if storage.tooltip then storage.tooltip[turret_id] = nil end
  if storage.wait then storage.wait[turret_id] = nil end
end

-- The target check, every PRIORITY_POLL ticks, over every turret the mod has met. Turrets that
-- waited for the query budget at an earlier poll are served first (oldest wait first), so no
-- turret starves.
local function priority_check()
  storage.turrets = storage.turrets or {}
  storage.lock, storage.lock_owner = storage.lock or {}, storage.lock_owner or {}
  storage.wait = storage.wait or {}
  poll_queries = 0
  local ids = {}
  for id in pairs(storage.turrets) do ids[#ids + 1] = id end
  table.sort(ids, function(a, b)
    local wa, wb = storage.wait[a], storage.wait[b]
    if wa and wb then return wa < wb end
    if wa then return true end
    if wb then return false end
    return a < b
  end)
  for _, id in ipairs(ids) do
    local turret = storage.turrets[id]
    if not turret.valid then
      forget_turret(id)
    else
      local lock = storage.lock[id]
      local current = turret.shooting_target
      if lock then
        local target = lock.target
        if target and target.valid and within_range(turret, target) then
          -- The engine dropped our target: ask for it again, a few times at most.
          if not (current and current.valid and current.unit_number == lock.id) then
            lock.reassert = lock.reassert + 1
            if lock.reassert > REASSERT_LIMIT then
              release_lock(id)
              choose_target(turret)
            else
              pcall(function() turret.shooting_target = target end)
            end
          end
        else
          release_lock(id) -- died or left the range: choose again
          choose_target(turret)
        end
      else
        -- No lock: adopt the engine's own choice when it is an unslowed, unclaimed enemy; else pick.
        if current and current.valid and within_range(turret, current) and is_enemy_unit(turret, current)
            and not is_slowed(current) and not storage.lock_owner[current.unit_number] then
          lock_on(turret, current)
        else
          choose_target(turret)
        end
      end
      if storage.lock[id] then storage.wait[id] = nil end
    end
  end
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
  if pass_due then
    pass_due = false
    tooltip_pass()
  end
  if ev.tick % PRIORITY_POLL == 0 then
    local ok, err = pcall(priority_check)
    if not ok then log("slowing laser turret: priority check failed: " .. tostring(err)) end
  end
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
  pass_due = true
end)

script.on_load(function()
  load_state()
  pass_due = true
end)

----------------------------------------------------------------------------------------------------
-- The tooltip line
----------------------------------------------------------------------------------------------------

-- A turret that appears by the player's or a robot's hand, or as a clone, gets its line at once.
local function turret_appeared(ev)
  local turret = ev.entity or ev.destination
  if turret then show_tooltip(turret) end
end
script.on_event(defines.events.on_built_entity, turret_appeared, { { filter = "name", name = NAME } })
script.on_event(defines.events.on_robot_built_entity, turret_appeared, { { filter = "name", name = NAME } })
script.on_event(defines.events.on_entity_cloned, turret_appeared, { { filter = "name", name = NAME } })

-- When a research changes the force's laser damage bonus, every turret of that force gets the new
-- value. Other research triggers nothing: the bonus is compared with the remembered one, so the
-- scan over the surfaces runs only for the few Laser Weapons Damage completions.
script.on_event(defines.events.on_research_finished, function(ev)
  local force = ev.research.force
  storage.laser_bonus = storage.laser_bonus or {}
  local bonus = bonus_of(force)
  if storage.laser_bonus[force.name] == bonus then return end
  storage.laser_bonus[force.name] = bonus
  for _, surface in pairs(game.surfaces) do
    for _, turret in ipairs(surface.find_entities_filtered { name = NAME, force = force }) do
      show_tooltip(turret)
    end
  end
end)
