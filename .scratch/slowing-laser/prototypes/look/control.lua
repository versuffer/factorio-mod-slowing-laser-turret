-- PROTOTYPE display, second round: three turrets in a row next to the player's spawn, each
-- with its own caged biter 12 tiles south (kept alive by healing):
--   1 vanilla laser-turret      fires constantly, no slow
--   2 A winter (grey-blue head) fires constantly, slows: the frost indicator stays on its biter
--   3 B vivid (sky-blue head)   fires 10 s, pauses 5 s, repeats: the frost appears while it
--                               fires and disappears about 1 s after it stops
-- Each turret is powered by a free electric-energy-interface + substation and is indestructible.
-- The slow logic here is the real one in miniature (same as the end-to-end prototype):
-- every hit records the turret's contribution for 1 s; the indicator lives exactly as long.

local PREFIX = "slowing-laser-proto-look"
local STICKER_NAME = PREFIX .. "-sticker"
local HIT_EFFECT = PREFIX .. "-hit"
local LIFETIME = 60
local CYCLE_SECONDS = 15
local PAUSE_AFTER_SECONDS = 10

local ROW =
{
  { turret = "laser-turret", item = "laser-turret", slow = false, pause = false,
    label = "1 vanilla laser-turret, no slow" },
  { turret = PREFIX .. "-turret-a", item = PREFIX .. "-item-a", slow = true, pause = false,
    label = "2 A winter: fires constantly, frost stays" },
  { turret = PREFIX .. "-turret-b", item = PREFIX .. "-item-b", slow = true, pause = true,
    label = "3 B vivid: pauses 5 s every 10 s, frost disappears 1 s after it stops" },
}

local hits = {} -- [biter unit number] = { [turret unit number] = last hit tick }
local scheduled = {} -- [tick] = { [biter unit number] = true }
local slowed = {} -- [biter unit number] = biter

local function place(surface, name, position, force)
  local pos = surface.find_non_colliding_position(name, position, 10, 0.5)
  if not pos then
    return nil
  end
  return surface.create_entity { name = name, position = pos, force = force }
end

local function make_indestructible(entity)
  -- `minable` is read-only in 2.1; indestructible is enough for a display.
  if entity then
    entity.destructible = false
  end
end

local function indicator_of(unit)
  for _, s in ipairs(unit.stickers or {}) do
    if s.name == STICKER_NAME then return s end
  end
  return nil
end

local function refresh(unit)
  local key = unit.unit_number
  local c = hits[key]
  if c == nil then return end
  local now, earliest = game.tick, nil
  for turret_key, tick in pairs(c) do
    if now - tick >= LIFETIME then
      c[turret_key] = nil
    elseif earliest == nil or tick < earliest then
      earliest = tick
    end
  end
  if earliest == nil then
    hits[key], slowed[key] = nil, nil
    pcall(function()
      local s = indicator_of(unit)
      if s then s.destroy() end
    end)
    return
  end
  local s = indicator_of(unit)
  if s then
    s.time_to_live = LIFETIME
  else
    pcall(function()
      unit.surface.create_entity { name = STICKER_NAME, position = unit.position, target = unit, cause = unit }
    end)
  end
  slowed[key] = unit
  local at = earliest + LIFETIME
  scheduled[at] = scheduled[at] or {}
  scheduled[at][key] = true
end

script.on_event(defines.events.on_script_trigger_effect, function(ev)
  if ev.effect_id ~= HIT_EFFECT then return end
  local unit, turret = ev.target_entity, ev.source_entity
  if not (unit and unit.valid and turret and turret.valid) then return end
  if unit.type ~= "unit" and unit.type ~= "spider-unit" then return end
  local key = unit.unit_number
  hits[key] = hits[key] or {}
  hits[key][turret.unit_number] = game.tick
  refresh(unit)
end)

script.on_event(defines.events.on_tick, function(ev)
  local due = scheduled[ev.tick]
  if not due then return end
  scheduled[ev.tick] = nil
  for key in pairs(due) do
    local unit = slowed[key]
    if unit and unit.valid then
      refresh(unit)
    else
      hits[key], slowed[key] = nil, nil
    end
  end
end)

script.on_init(function()
  local surface = game.surfaces[1]
  local force = game.forces.player
  local spawn = force.get_spawn_position(surface)

  local area = { { spawn.x - 10, spawn.y - 12 }, { spawn.x + 26, spawn.y + 34 } }
  for _, entity in ipairs(surface.find_entities_filtered { area = area, type = { "tree", "simple-entity", "cliff" } }) do
    entity.destroy()
  end
  surface.destroy_decoratives { area = area }

  local row_y = spawn.y + 5
  storage.turrets = {}
  storage.biters = {}
  for index, entry in ipairs(ROW) do
    local x = spawn.x + 3 + (index - 1) * 9
    local turret = place(surface, entry.turret, { x = x, y = row_y }, force)
    make_indestructible(turret)
    make_indestructible(place(surface, "electric-energy-interface", { x = x + 2, y = row_y - 4 }, force))
    make_indestructible(place(surface, "substation", { x = x + 2, y = row_y - 2 }, force))
    storage.turrets[index] = turret

    -- One caged biter per turret, 12 tiles south. It stays destructible (turrets ignore
    -- indestructible units) and is kept alive by healing.
    local pos = { x = x + 1.5, y = row_y + 12 }
    local biter = place(surface, "big-biter", pos, "enemy")
    storage.biters[index] = biter
    if biter then
      local bx, by = biter.position.x, biter.position.y
      for dx = -2, 2 do
        for dy = -2, 2 do
          if math.abs(dx) == 2 or math.abs(dy) == 2 then
            local wall_position = { x = bx + dx, y = by + dy }
            if surface.can_place_entity { name = "stone-wall", position = wall_position } then
              make_indestructible(surface.create_entity { name = "stone-wall", position = wall_position, force = force })
            end
          end
        end
      end
    end
  end

  for _, player in pairs(game.players) do
    for _, entry in ipairs(ROW) do
      player.insert { name = entry.item, count = 1 }
    end
  end

  game.print("PROTOTYPE look — " .. ROW[1].label .. "  |  " .. ROW[2].label .. "  |  " .. ROW[3].label)
end)

-- Once a second: keep the targets alive, and run turret 3's fire/pause cycle. The turret is
-- paused with `disabled_by_script` (`active` is read-only in 2.1, and a turret keeps firing
-- at a target that turns indestructible while it is already acquired).
script.on_nth_tick(60, function()
  local second = math.floor(game.tick / 60) % CYCLE_SECONDS
  for index, entry in ipairs(ROW) do
    local turret = storage.turrets[index]
    if turret and turret.valid and entry.pause then
      turret.disabled_by_script = second >= PAUSE_AFTER_SECONDS
    end
    local biter = storage.biters[index]
    if biter and biter.valid then
      biter.health = biter.prototype.get_max_health(biter.quality)
    end
  end
end)
