-- Mechanics test (handoff section 9, step 5): drives enemy units past real slowing laser turrets and
-- checks the approved spec numbers from outside the mod — by the stickers on the unit, by the
-- measured speeds, and by the damage events. One line per job and per check, SLTEST|RES|...;
-- the test passes only if every check holds. Run with tests/run.sh [base|sa] mechanics-test.
--
-- Checks, and where each number comes from:
--   01 big biter, one laser   slow 50% (187.5 / 375 max HP), damage 2 per hit (10% share)
--   02 medium biter           capped at 90% and still crawling (not frozen)
--   03 behemoth, two lasers   stacking 6% + 6% = 12%
--   04 second turret destroyed
--                             contributions outlive the turret: 12% -> 6% -> 0%
--   05 legendary big biter    max HP with quality 937.5 -> slow 20% (Space Age quality)
--   06 medium strifer         a spider-unit takes the sticker, 187.5 / 1400 -> 13%
--   07 demolisher             is shot (hook fires) but gets no sticker and no damage
--   08 small worm             is shot but gets no sticker
--   09 worm at 30 tiles       shot: range 36 = the regular laser's 24 x 1.5 (spec 5.6)
--   10 worm at 40 tiles       not shot in 300 ticks: outside the range
--   11 Laser Weapons Damage 1 bonus +20%: big biter 60%, damage 2 x 1.2 = 2.4 per hit
--   12 levels 1-4             bonus +110%: big biter capped at 90%, damage 4.2 per hit
--   13 levels 1-6             bonus +230%: behemoth 20.6% -> 21%, damage 6.6 per hit
--   14 level 10               bonus +510%: behemoth 38.1% -> 38%, damage 12.2 per hit
--
-- Jobs 09-14 run after 01-08 on purpose: their research changes the force for every later job.
-- The slow-progression jobs also check that the number the mod reads
-- (LuaForce::get_ammo_damage_modifier("laser")) is vanilla's cumulative bonus.
--
-- Speed bounds are wide (the measured ratios include each unit's acceleration); the exact
-- assertions are the worn percents, which are read from the sticker's name on the unit.

local NAME = "slowing-laser-turret"
local SLOW_PREFIX = NAME .. "-slow-"

local failures = 0
local jobs, cur = {}, nil
local surface
local hits, dmg_total, dmg_events = 0, 0, 0

local function res(ok, label, detail)
  log(string.format("SLTEST|RES|%s|%s|%s", ok and "PASS" or "FAIL", label, tostring(detail)))
  if not ok then failures = failures + 1 end
end

local function worn_pct(u)
  for _, s in ipairs(u.stickers or {}) do
    if string.sub(s.name, 1, #SLOW_PREFIX) == SLOW_PREFIX then
      return tonumber(string.sub(s.name, #SLOW_PREFIX + 1)) or -1
    end
  end
  return 0
end

local function sticker_count(u)
  local n = 0
  for _, s in ipairs(u.stickers or {}) do
    if string.sub(s.name, 1, #SLOW_PREFIX) == SLOW_PREFIX then n = n + 1 end
  end
  return n
end

----------------------------------------------------------------------------------------------------
-- Job flow
----------------------------------------------------------------------------------------------------

local function clear_area()
  for _, e in ipairs(surface.find_entities_filtered { area = { { -30, -85 }, { 30, 145 } } }) do
    if e.type ~= "character" then pcall(function() e.destroy() end) end
  end
end

local function speed_in(t1, t2)
  local total, count = 0, 0
  for t = t1, t2 do
    if cur.d[t] then
      total = total + cur.d[t]
      count = count + 1
    end
  end
  return count > 0 and total / count or 0
end

local function distinct_in(samples, t1, t2)
  local seen = {}
  for t = t1, t2 do
    if samples[t] ~= nil then seen[samples[t]] = true end
  end
  local list = {}
  for v in pairs(seen) do list[#list + 1] = v end
  table.sort(list)
  return list
end

local function list_to_string(list)
  local out = {}
  for _, v in ipairs(list) do out[#out + 1] = tostring(v) end
  return table.concat(out, ",")
end

-- Walking units are measured in bands of the y coordinate, the way the end-to-end prototype
-- measured: when the unit crossed the band, was it slowed and how fast did it move there.
-- A band is immune to the shot timing (acquisition and the raising animation shift the first
-- hit in time, but the unit is slowed from a fixed position on).
local function band_report(y1, y2)
  local worns, sns, dist, count = {}, {}, 0, 0
  for t = 0, cur.len do
    local yy = cur.y[t]
    if yy ~= nil and yy >= y1 and yy <= y2 then
      worns[cur.w[t]] = true
      sns[cur.sn[t]] = true
      if cur.d[t] then
        dist = dist + cur.d[t]
        count = count + 1
      end
    end
  end
  local function keys(map)
    local list = {}
    for v in pairs(map) do list[#list + 1] = v end
    table.sort(list)
    return list
  end
  return keys(worns), keys(sns), count > 0 and dist / count or 0
end

local function finish_job()
  local j = cur
  log(string.format("SLTEST|job-end|%s|ticks=%d|hook hits=%d|final y=%s",
    j.id, j.len, hits - j.hits0, j.last_pos and string.format("%.1f", j.last_pos.y) or "?"))

  for _, w in ipairs(j.windows or {}) do
    if w.y1 ~= nil then
      local worns, sns, sp = band_report(w.y1, w.y2)
      res(#worns == 1 and worns[1] == w.worn, j.id .. ": worn " .. w.name,
        "expected " .. w.worn .. ", saw " .. (#worns == 0 and "nothing" or list_to_string(worns)))
      if w.lo ~= nil then
        res(sp >= w.lo and sp <= w.hi, j.id .. ": speed " .. w.name,
          string.format("expected %.3f..%.3f, saw %.4f", w.lo, w.hi, sp))
      end
      if w.stickers ~= nil then
        res(#sns == 1 and sns[1] == w.stickers, j.id .. ": sticker count " .. w.name,
          "expected " .. w.stickers .. ", saw " .. (#sns == 0 and "nothing" or list_to_string(sns)))
      end
    else
      local worns = distinct_in(j.w, w.t1, w.t2)
      res(#worns == 1 and worns[1] == w.worn, j.id .. ": worn " .. w.name,
        "expected " .. w.worn .. ", saw " .. (#worns == 0 and "nothing" or list_to_string(worns)))
      if w.lo ~= nil then
        local sp = speed_in(w.t1, w.t2)
        res(sp >= w.lo and sp <= w.hi, j.id .. ": speed " .. w.name,
          string.format("expected %.3f..%.3f, saw %.4f", w.lo, w.hi, sp))
      end
      if w.stickers ~= nil then
        local sns = distinct_in(j.sn, w.t1, w.t2)
        res(#sns == 1 and sns[1] == w.stickers, j.id .. ": sticker count " .. w.name,
          "expected " .. w.stickers .. ", saw " .. tostring(sns[1] or "nothing"))
      end
    end
  end

  for _, w in ipairs(j.post or {}) do
    local worns = distinct_in(j.w, j.destroyed_rel + w.t1, j.destroyed_rel + w.t2)
    if w.worn_any then
      local allowed, ok = {}, #worns > 0
      for _, v in ipairs(w.worn_any) do allowed[v] = true end
      for _, v in ipairs(worns) do
        if not allowed[v] then ok = false end
      end
      res(ok, j.id .. ": after destroy " .. w.name,
        "expected only " .. list_to_string(w.worn_any) .. ", saw " .. list_to_string(worns))
    else
      res(#worns == 1 and worns[1] == w.worn, j.id .. ": after destroy " .. w.name,
        "expected " .. w.worn .. ", saw " .. list_to_string(worns))
    end
  end

  if j.damage then
    local h = hits - j.hits0
    local per = h > 0 and (dmg_total - j.dmg0) / h or 0
    res(h >= j.damage.min_hits, j.id .. ": was shot often enough", tostring(h) .. " hits")
    res(math.abs(per - j.damage.per_hit) <= 0.05, j.id .. ": damage per hit",
      string.format("expected %.2f, saw %.3f over %d hits", j.damage.per_hit, per, h))
  end

  if j.hold_ticks ~= nil then
    res(j.unit ~= nil and j.unit.valid, j.id .. ": target was created", j.unit and j.unit.name or "nil")
  end

  if j.expect then
    res(hits - j.hits0 >= (j.expect.min_hits or 0), j.id .. ": was shot",
      tostring(hits - j.hits0) .. " hits")
    if j.expect.max_hits ~= nil then
      res(hits - j.hits0 <= j.expect.max_hits, j.id .. ": was not shot", tostring(hits - j.hits0) .. " hits")
    end
    if j.unit and j.unit.valid then
      res(sticker_count(j.unit) == (j.expect.stickers or 0), j.id .. ": sticker count",
        tostring(sticker_count(j.unit)))
    end
    if j.expect.damage_events ~= nil then
      res(dmg_events - j.ev0 == j.expect.damage_events, j.id .. ": damage events on it",
        tostring(dmg_events - j.ev0))
    end
  end

  if j.min_final_y then
    local fy = j.last_pos and j.last_pos.y or -999
    res(fy >= j.min_final_y, j.id .. ": kept crawling",
      string.format("final y %.1f, need >= %s", fy, tostring(j.min_final_y)))
  end

  if j.unit and j.unit.valid then j.unit.destroy() end
  clear_area()
  cur = nil
end

local function start_job()
  cur = jobs[1]
  table.remove(jobs, 1)
  if cur == nil then
    log(string.format("SLTEST|done|failures=%d", failures))
    script.finish_test(failures == 0)
    return
  end
  cur.t0 = game.tick
  -- Slow progression jobs set the force's research before the turret is built, and check that the
  -- number the mod reads (LuaForce::get_ammo_damage_modifier) is vanilla's cumulative bonus.
  if cur.setup then
    local force = game.forces.player
    for _, name in ipairs(cur.setup.research or {}) do
      force.technologies[name].researched = true
    end
    if cur.setup.level7 then
      local ok, err = pcall(function() force.technologies["laser-weapons-damage-7"].level = cur.setup.level7 end)
      if not ok then log("SLTEST|note|laser-weapons-damage-7 level write failed: " .. tostring(err)) end
    end
    local tech = force.technologies["laser-weapons-damage-7"]
    log(string.format("SLTEST|note|%s|laser damage bonus=%.4f|laser-weapons-damage-7 level=%d researched=%s",
      cur.id, force.get_ammo_damage_modifier("laser"), tech.level, tostring(tech.researched)))
  end
  if cur.bonus then
    local seen = game.forces.player.get_ammo_damage_modifier("laser")
    res(math.abs(seen - cur.bonus) < 0.001, cur.id .. ": laser damage bonus is vanilla's",
      string.format("expected %.2f, saw %.4f", cur.bonus, seen))
  end
  cur.y, cur.d, cur.w, cur.sn = {}, {}, {}, {}
  cur.len = 0
  cur.hits0, cur.dmg0, cur.ev0 = hits, dmg_total, dmg_events
  cur.built = {}
  for i, t in ipairs(cur.turrets or {}) do
    local tur = surface.create_entity { name = NAME, position = { t.x, t.y }, force = "player" }
    tur.destructible = false
    surface.create_entity { name = "medium-electric-pole", position = { t.x + 2.2, t.y + 2.2 }, force = "player" }
    surface.create_entity { name = "electric-energy-interface", position = { t.x + 4.4, t.y }, force = "player" }
    cur.built[i] = tur
  end
  if cur.kind then
    local params = { name = cur.kind, position = cur.start or { 0, -60 }, force = "enemy" }
    if cur.quality then params.quality = cur.quality end
    cur.unit = surface.create_entity(params)
    if cur.unit and cur.unit.valid and cur.hold_ticks == nil then
      pcall(function()
        cur.unit.commandable.set_command
        {
          type = defines.command.go_to_location,
          destination = { 0, 140 },
          distraction = defines.distraction.none
        }
      end)
    end
  end
  log(string.format("SLTEST|job|%s", cur.id))
end

script.on_event(defines.events.on_tick, function(ev)
  if cur == nil then return end
  local t = ev.tick - cur.t0
  cur.len = t
  local u = cur.unit
  local p = (u and u.valid) and u.position or nil
  if p then
    if cur.heal and u.valid then u.health = math.max(u.health, 40) end
    cur.y[t] = p.y
    cur.d[t] = cur.last_pos and math.sqrt((p.x - cur.last_pos.x) ^ 2 + (p.y - cur.last_pos.y) ^ 2) or 0
    cur.w[t] = worn_pct(u)
    cur.sn[t] = sticker_count(u)
    cur.last_pos = p
    if cur.destroy_at_y ~= nil and cur.destroyed_at == nil and p.y >= cur.destroy_at_y then
      cur.destroyed_at = ev.tick
      cur.destroyed_rel = t
      local victim = cur.built[cur.destroy_index or 1]
      if victim and victim.valid then victim.destroy() end
    end
  end
  local done = false
  if cur.hold_ticks ~= nil then
    done = t >= cur.hold_ticks
  elseif u == nil or not u.valid then
    done = true -- died on the way; evaluate what was collected
  elseif p ~= nil and p.y >= (cur.stop_y or 100) then
    done = true
  elseif t >= (cur.max_ticks or 3000) then
    done = true
  end
  if done then
    finish_job()
    start_job()
  end
end)

script.on_event(defines.events.on_script_trigger_effect, function(ev)
  if cur == nil or ev.effect_id ~= NAME .. "-hit" then return end
  hits = hits + 1
end)

script.on_event(defines.events.on_entity_damaged, function(ev)
  if cur ~= nil and cur.unit ~= nil and ev.entity == cur.unit then
    dmg_total = dmg_total + (ev.final_damage_amount or 0)
    dmg_events = dmg_events + 1
  end
end)

----------------------------------------------------------------------------------------------------
-- Setup
----------------------------------------------------------------------------------------------------

script.on_init(function()
  local sa = script.active_mods["space-age"] ~= nil
  local quality = script.active_mods["quality"] ~= nil
  log(string.format("SLTEST|env|space-age=%s|quality=%s", tostring(sa), tostring(quality)))
  surface = game.surfaces[1]
  surface.request_to_generate_chunks({ 0, -45 }, 30)
  surface.request_to_generate_chunks({ 0, 40 }, 60)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -24, 24 do
    for y = -80, 140 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  clear_area()
  pcall(function() game.map_settings.enemy_expansion.enabled = false end)
  pcall(function() game.map_settings.enemy_evolution.enabled = false end)
  pcall(function() game.forces["enemy"].kill_all_units() end)
  pcall(function()
    game.player.teleport({ -400, -400 })
    game.player.character.destructible = false
  end)

  -- Walking units are measured in bands of the y coordinate (the end-to-end prototype's
  -- method); hold-in-place jobs use tick windows. With the 36 range (the regular laser's
  -- 24 x 1.5, spec 5.6): the turret at (14, 45) covers y 11.8..78.2; the pair at
  -- (14, 60) + (-14, 45) covers y 11.8..93.2 with an overlap from y 26.8.
  jobs[#jobs + 1] =
  { -- slow curve: 187.5 / 375 max HP = 50%; damage share 10% = 2 damage per hit (spec 5.4, 5.8)
    id = "01-big-biter-50pct",
    kind = "big-biter",
    turrets = { { x = 14, y = 45 } },
    windows =
    {
      { name = "before-range", y1 = -40, y2 = -20, worn = 0, lo = 0.20, hi = 0.26, stickers = 0 },
      { name = "slowed", y1 = 36, y2 = 56, worn = 50, lo = 0.09, hi = 0.14, stickers = 1 }
    },
    damage = { per_hit = 2.0, min_hits = 6 },
    stop_y = 100, max_ticks = 1200, min_final_y = 90
  }
  jobs[#jobs + 1] =
  { -- cap: 187.5 / 75 = 250 -> capped at 90%; the unit still crawls (spec 5.2)
    -- With the 36 range the turret lands about 65 shots on the crawling unit (130 damage, more
    -- than a medium biter's 75 HP), so this job keeps the unit alive.
    id = "02-medium-biter-cap",
    kind = "medium-biter",
    turrets = { { x = 14, y = 45 } },
    heal = true,
    windows = { { name = "slowed", y1 = 36, y2 = 56, worn = 90, lo = 0.012, hi = 0.06, stickers = 1 } },
    stop_y = 100, max_ticks = 2200, min_final_y = 50
  }
  jobs[#jobs + 1] =
  { -- one laser on a behemoth: 6.25% rounded to 6% (spec 5.2, 11.2)
    id = "03a-behemoth-one-laser",
    kind = "behemoth-biter",
    turrets = { { x = -14, y = 45 } },
    windows = { { name = "one-laser", y1 = 44, y2 = 52, worn = 6, lo = 0.25, hi = 0.30, stickers = 1 } },
    stop_y = 70, max_ticks = 1200, min_final_y = 58
  }
  jobs[#jobs + 1] =
  { -- stacking: two lasers 6% + 6% = 12% (spec 5.2, measured)
    id = "03b-behemoth-stacking",
    kind = "behemoth-biter",
    turrets = { { x = 14, y = 60 }, { x = -14, y = 45 } },
    windows = { { name = "both", y1 = 52, y2 = 57, worn = 12, lo = 0.22, hi = 0.28, stickers = 1 } },
    stop_y = 75, max_ticks = 1500, min_final_y = 65
  }
  jobs[#jobs + 1] =
  { -- lifetime: contributions outlive the destroyed turret by 1 s (spec 5.2)
    id = "04-second-turret-destroyed",
    kind = "behemoth-biter",
    turrets = { { x = 14, y = 60 }, { x = -14, y = 45 } },
    windows = { { name = "both", y1 = 52, y2 = 57, worn = 12, lo = 0.22, hi = 0.28, stickers = 1 } },
    destroy_at_y = 58,
    destroy_index = 2,
    post =
    {
      -- The destroyed turret's contribution lives out the second after its last hit (its expiry
      -- falls anywhere in 0..60 ticks after the destruction), then only the survivor remains.
      { name = "destroyed-turret-contribution", t1 = 0, t2 = 60, worn_any = { 6, 12 } },
      -- By tick 61 the destroyed turret's contribution has certainly expired; the survivor at
      -- (14, 60) still reaches the unit until y 93.2 (36 range), so it is exactly the survivor's 6%.
      { name = "survivor-contribution", t1 = 61, t2 = 100, worn = 6 },
      -- The unit leaves the survivor's range about 126 ticks after the destruction; its
      -- contribution has expired by tick 186.
      { name = "expired", t1 = 200, t2 = 230, worn = 0 }
    },
    stop_y = 135, max_ticks = 900, min_final_y = 125
  }
  if quality then
    jobs[#jobs + 1] =
    { -- quality: legendary big biter has 375 x 2.5 = 937.5 max HP -> 20% (spec 5.8)
      id = "05-big-biter-legendary",
      kind = "big-biter",
      quality = "legendary",
      turrets = { { x = 14, y = 45 } },
      windows = { { name = "slowed", y1 = 36, y2 = 56, worn = 20, lo = 0.16, hi = 0.21, stickers = 1 } },
      stop_y = 90, max_ticks = 900, min_final_y = 75
    }
  end
  if sa then
    jobs[#jobs + 1] =
    { -- spider-unit accepts the sticker; 187.5 / 1400 = 13.4 -> 13 (spec 5.3, 5.8).
      -- Commanded to walk like every other unit: free-roaming pentapods wander wide circles
      -- out of range, and wall rings do not hold them.
      id = "06-medium-strafer-slowed",
      kind = "medium-strafer-pentapod",
      turrets = { { x = 14, y = 45 } },
      windows = { { name = "slowed", y1 = 36, y2 = 56, worn = 13, lo = 0.20, hi = 0.30, stickers = 1 } },
      stop_y = 90, max_ticks = 1200, min_final_y = 70
    }
    jobs[#jobs + 1] =
    { -- demolishers are shot but never slowed and take no damage (spec 5.3)
      id = "07-demolisher-shot-not-slowed",
      kind = "small-demolisher",
      turrets = { { x = 14, y = 5 } },
      start = { 0, 5 },
      hold_ticks = 400,
      expect = { min_hits = 1, stickers = 0, damage_events = 0 }
    }
  end
  jobs[#jobs + 1] =
  { -- worms are shot but never slowed (spec 5.3)
    id = "08-worm-shot-not-slowed",
    kind = "small-worm-turret",
    turrets = { { x = 14, y = 45 } },
    start = { 0, 45 },
    hold_ticks = 400,
    expect = { min_hits = 1, stickers = 0 }
  }
  jobs[#jobs + 1] =
  { -- range: 36 = the regular laser's 24 x 1.5 (spec 5.6). A worm stands still: at 30 tiles it is
    -- inside the new range and outside the old one, so it must be shot; worms are never slowed.
    id = "09-range-worm-at-30-is-shot",
    kind = "small-worm-turret",
    turrets = { { x = 14, y = 45 } },
    start = { 14, 15 },
    hold_ticks = 300,
    expect = { min_hits = 1, stickers = 0 }
  }
  jobs[#jobs + 1] =
  { -- at 40 tiles the worm is outside the 36 range: no shot in 300 ticks
    id = "10-range-worm-at-40-is-not-shot",
    kind = "small-worm-turret",
    turrets = { { x = 14, y = 45 } },
    start = { 14, 5 },
    hold_ticks = 300,
    expect = { max_hits = 0, stickers = 0 }
  }
  jobs[#jobs + 1] =
  { -- slow progression: Laser Weapons Damage 1 -> bonus +20% -> slow power 225 -> big biter 60%;
    -- damage per hit 2 x 1.2 = 2.4 (spec 5.2)
    id = "11-lwd1-big-biter-60pct",
    setup = { research = { "laser-weapons-damage-1" } },
    bonus = 0.2,
    kind = "big-biter",
    turrets = { { x = 14, y = 45 } },
    windows = { { name = "slowed", y1 = 36, y2 = 56, worn = 60, stickers = 1 } },
    damage = { per_hit = 2.4, min_hits = 6 },
    stop_y = 100, max_ticks = 1400, min_final_y = 90
  }
  jobs[#jobs + 1] =
  { -- levels 1-4 -> bonus +110% -> slow power 393.75 -> big biter capped at 90%; damage 4.2 per hit
    id = "12-lwd4-big-biter-cap",
    setup = { research = { "laser-weapons-damage-2", "laser-weapons-damage-3", "laser-weapons-damage-4" } },
    bonus = 1.1,
    kind = "big-biter",
    turrets = { { x = 14, y = 45 } },
    windows = { { name = "slowed", y1 = 36, y2 = 56, worn = 90, stickers = 1 } },
    damage = { per_hit = 4.2, min_hits = 6 },
    stop_y = 100, max_ticks = 2600, min_final_y = 50
  }
  jobs[#jobs + 1] =
  { -- levels 1-6 -> bonus +230% -> slow power 618.75 -> behemoth 20.6% -> 21%; damage 6.6 per hit
    id = "13-lwd6-behemoth-21pct",
    setup = { research = { "laser-weapons-damage-5", "laser-weapons-damage-6" } },
    bonus = 2.3,
    kind = "behemoth-biter",
    turrets = { { x = -14, y = 45 } },
    windows = { { name = "one-turret", y1 = 44, y2 = 52, worn = 21, stickers = 1 } },
    damage = { per_hit = 6.6, min_hits = 6 },
    stop_y = 70, max_ticks = 1200, min_final_y = 58
  }
  jobs[#jobs + 1] =
  { -- infinite level 10 -> bonus +510% -> slow power 1143.75 -> behemoth 38.1% -> 38%; damage 12.2
    -- Measured on 2.1.25: writing `.level = N` on the infinite technology applies N - 7 completions
    -- (10 gave bonus 4.4), so 11 stands for ten completed levels.
    id = "14-lwd10-behemoth-38pct",
    setup = { research = {}, level7 = 11 },
    bonus = 5.1,
    kind = "behemoth-biter",
    turrets = { { x = -14, y = 45 } },
    windows = { { name = "one-turret", y1 = 44, y2 = 52, worn = 38, stickers = 1 } },
    damage = { per_hit = 12.2, min_hits = 6 },
    stop_y = 70, max_ticks = 1200, min_final_y = 58
  }

  start_job()
end)
