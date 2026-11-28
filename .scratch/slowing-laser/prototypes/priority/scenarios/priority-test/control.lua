-- Target re-aiming measurement (ticket 26): one real slowing laser turret at (0,0) with idle big
-- biters around it; the scenario assigns the turret's shooting_target in phases and samples what
-- the engine does; from tick 1200 the prototype mod's candidate logic is active too (its
-- SLPP|LOGIC| lines land in the same log). The scenario has no pass/fail about the engine: every
-- SLPP|RESULT| line's verdict is about the measurement's success, and the run itself must reach
-- finish_test at tick 2600, well inside --test-ticks 4000. Run: run.sh [base|sa] priority-test.
--
-- Phase table (windows are [start, end); every handler is pcall'd so the run never dies early):
--   0  ticks    0-199  automatic: the turret picks its target itself
--   1  tick     200    assign Uother (the first of A, B, C that is not the automatic target),
--      ticks   200-599 observe: does the turret keep a target assigned by script?
--   2  tick     600    assign D (45 tiles away, out of the 36 range),
--      ticks   600-899 observe: does an out-of-range assignment block the turret?
--   3  tick     900    assign the automatic target again (or A),
--      ticks   900-999 observe: recovery
--   4  tick    1000    destroy the turret's current target if it is A/B/C/E (never D/F/G; if the
--                       target is nil or D/F/G nothing is destroyed),
--      ticks  1001-1099 observe what happens when the ASSIGNED target dies: the first tick a valid
--                       target is back, which unit, the first hit on it
--      tick    1100    make sure E is alive: if E was the destroyed unit, recreate it at (6,0)
--                       (force "enemy"; hold_units commands it home, it is unslowed until phase 5)
--      ticks  1100-1199 settle before phase 5
--   5  tick    1200    pre-slow E with the mod's slow-50 sticker (re-attached every 30 ticks until
--                       the turret itself hits E at tick >= 1200); no assignment: the candidate
--      ticks  1200-1999 logic is active and its re-aiming is measured
--   6  tick    2000    create a fresh unslowed biter H at (0,-9) (fallbacks: nearby offsets, then G),
--      ticks  2000-2599 observe: how fast the logic or the turret goes for the fresh unit
--   end tick   2600    results, finish_test(true)
--
-- Every unit is held at its creation point: each tick its commandable is re-issued a
-- go_to_location command there (idle biters aggro and walk away — the first run drifted up to 65
-- tiles and confounded the phases). M6 reports ticks 1200-1999 and M7 ticks 2000-2599; through
-- the latter the turret's target is sampled every 10 ticks for a slow sticker (M7's fraction).

local NAME = "slowing-laser-turret"
local HIT_EFFECT = NAME .. "-hit"
local SLOW_PREFIX = NAME .. "-slow-"
local STICKER_50 = NAME .. "-slow-50"
local LOGIC_FROM = 1200 -- must match the prototype mod's LOGIC_FROM_TICK
local END_TICK = 2600

local surface, T
local units = {} -- name -> { unit = , creation = {x, y}, max_dist = squared, recreated_at = , dead_note = }
local by_num = {} -- unit_number -> name (kept for destroyed units too: past samples still name them)
local targets = {} -- tick -> shooting_target unit_number, or false for nil
local hits = {} -- { tick = , src = , tgt = } one entry per hook hit
local last_target
local assigns = {} -- tag -> { ok = , err = , to = , read_back = }
local Uauto_num, other_num, out_num, again_num
local dead_name
local first_hit_E -- first hook hit on E at tick >= LOGIC_FROM
local fresh_name, fresh_num
local other_unit -- the phase-1 assignment: sampled for its distance from the turret (M2)
local other_dist = {} -- tick -> squared distance of the assigned unit from the turret
local slowed_samples, slowed_total -- M7: turret's target with a slow sticker, every 10 ticks 2000-2599

----------------------------------------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------------------------------------

local function name_of(num)
  if num and by_num[num] then return by_num[num] end
  return "nil"
end

local function alive(name)
  local rec = units[name]
  return (rec and rec.unit and rec.unit.valid) and rec.unit or nil
end

local function res(id, verdict, text)
  log(string.format("SLPP|RESULT|%s|%s|%s", id, verdict, text))
end

local function spawn(name, x, y)
  local rec = units[name]
  if rec == nil then
    rec = { creation = { x, y }, max_dist = 0 }
    units[name] = rec
  else -- recreated: the wander measurement starts over for the new instance
    rec.recreated_at = game.tick
    rec.max_dist = 0
  end
  local u = surface.create_entity { name = "big-biter", position = { x, y }, force = "enemy" }
  if u and u.valid then
    rec.unit = u
    by_num[u.unit_number] = name
    return u
  end
  log(string.format("SLPP|note|tick=%d|spawn %s failed", game.tick, name))
  return nil
end

local function assign(tag, unit)
  local to = unit and unit.valid and unit.unit_number or nil
  local ok, err = pcall(function() T.shooting_target = unit end)
  local read = (T and T.valid) and T.shooting_target or nil
  local read_num = (read and read.valid) and read.unit_number or nil
  assigns[tag] = { ok = ok, err = ok and nil or tostring(err), to = to, read_back = read_num }
  log(string.format("SLPP|ASSIGN|tick=%d|%s|to=%s|ok=%s|read_back=%s|err=%s",
    game.tick, tag, tostring(to), tostring(ok), tostring(read_num), ok and "none" or tostring(err)))
end

-- Every tick: the turret's target (EVT line only when it changes) and every unit's distance from
-- its creation position (kept squared; the maximum is what M8 reports).
local function sample(tick)
  local t = (T and T.valid) and T.shooting_target or nil
  local num = (t and t.valid) and t.unit_number or false
  targets[tick] = num
  if num ~= last_target then
    log(string.format("SLPP|EVT|tick=%d|target=%s", tick, num and tostring(num) or "nil"))
    last_target = num
  end
  for _, rec in pairs(units) do
    local u = rec.unit
    if u and u.valid then
      local p = u.position
      local d = (p.x - rec.creation[1]) ^ 2 + (p.y - rec.creation[2]) ^ 2
      if d > rec.max_dist then rec.max_dist = d end
    end
  end
  if other_unit and other_unit.valid and T and T.valid then
    local p, tp = other_unit.position, T.position
    other_dist[tick] = (p.x - tp.x) ^ 2 + (p.y - tp.y) ^ 2
  end
end

-- Idle biters aggro and walk away, so every valid unit with a commandable is sent back to its
-- creation point, every tick (the leftover drift is what M8 reports).
local function hold_units()
  for _, rec in pairs(units) do
    local u = rec.unit
    if u and u.valid and u.commandable then
      pcall(function()
        u.commandable.set_command
        {
          type = defines.command.go_to_location,
          destination = { rec.creation[1], rec.creation[2] },
          distraction = defines.distraction.none
        }
      end)
    end
  end
end

----------------------------------------------------------------------------------------------------
-- Counters over the samples and the hook hits
----------------------------------------------------------------------------------------------------

local function count_target(num, t1, t2)
  local n = 0
  for t = t1, t2 do
    if targets[t] == num then n = n + 1 end
  end
  return n
end

local function first_change(t1, t2, baseline)
  for t = t1, t2 do
    if targets[t] ~= baseline then return t, targets[t] end
    baseline = targets[t]
  end
  return nil
end

local function hits_on(num, t1, t2)
  local n = 0
  for _, h in ipairs(hits) do
    if h.tgt == num and h.tick >= t1 and h.tick <= t2 then n = n + 1 end
  end
  return n
end

local function hits_in(t1, t2)
  local total, on = 0, {}
  for _, h in ipairs(hits) do
    if h.tick >= t1 and h.tick <= t2 then
      total = total + 1
      on[h.tgt] = (on[h.tgt] or 0) + 1
    end
  end
  return total, on
end

local function first_hit_on(num, t1, t2)
  for _, h in ipairs(hits) do
    if h.tgt == num and h.tick >= t1 and h.tick <= t2 then return h.tick end
  end
  return nil
end

local function on_whom(on)
  local parts = {}
  for num, n in pairs(on) do
    parts[#parts + 1] = name_of(num) .. "=" .. n
  end
  table.sort(parts)
  return #parts > 0 and table.concat(parts, " ") or "none"
end

-- Target segments (tick:unit) over a window, compressed; capped so a result line stays readable.
local function segments_text(t1, t2, cap)
  local segs, seg_name, seg_start = {}, nil, nil
  for t = t1, t2 do
    local n = name_of(targets[t])
    if n ~= seg_name then
      if seg_name then segs[#segs + 1] = seg_start .. ":" .. seg_name end
      seg_name, seg_start = n, t
    end
  end
  if seg_name then segs[#segs + 1] = seg_start .. ":" .. seg_name end
  local text = table.concat(segs, " ")
  if #segs > cap then
    text = table.concat(segs, " ", 1, cap) .. " (+" .. (#segs - cap) .. " more)"
  end
  return text
end

-- Hits per named unit in a window, in the fixed A B C E F G H order (any other target appended).
local function hits_per_unit(t1, t2)
  local counts = {}
  for _, h in ipairs(hits) do
    if h.tick >= t1 and h.tick <= t2 and h.tgt then
      local name = by_num[h.tgt] or tostring(h.tgt)
      counts[name] = (counts[name] or 0) + 1
    end
  end
  local parts = {}
  for _, name in ipairs({ "A", "B", "C", "E", "F", "G", "H" }) do
    parts[#parts + 1] = name .. "=" .. (counts[name] or 0)
  end
  for name, n in pairs(counts) do
    if name ~= "A" and name ~= "B" and name ~= "C" and name ~= "E" and name ~= "F"
      and name ~= "G" and name ~= "H" then
      parts[#parts + 1] = name .. "=" .. n
    end
  end
  return table.concat(parts, " ")
end

----------------------------------------------------------------------------------------------------
-- Phases
----------------------------------------------------------------------------------------------------

local function phase_1()
  local cur = (T and T.valid) and T.shooting_target or nil
  Uauto_num = (cur and cur.valid) and cur.unit_number or nil
  local pick
  for _, name in ipairs({ "A", "B", "C" }) do
    local u = alive(name)
    if u and (Uauto_num == nil or u.unit_number ~= Uauto_num) then
      pick = u
      break
    end
  end
  if pick then
    other_num = pick.unit_number
    other_unit = pick
    log(string.format("SLPP|PHASE|tick=%d|1|Uauto=%s|assign Uother=%s",
      game.tick, name_of(Uauto_num), name_of(other_num)))
    assign("1-Uother", pick)
  else
    log(string.format("SLPP|PHASE|tick=%d|1|no Uother available (Uauto=%s)", game.tick, name_of(Uauto_num)))
  end
end

local function phase_2()
  local d = alive("D")
  if d then
    out_num = d.unit_number
    log(string.format("SLPP|PHASE|tick=%d|2|assign D (out of range)=%d", game.tick, out_num))
    assign("2-out-of-range-D", d)
  else
    log(string.format("SLPP|PHASE|tick=%d|2|D missing, nothing assigned", game.tick))
  end
end

local function phase_3()
  local u = Uauto_num and alive(name_of(Uauto_num)) or nil
  if u == nil then u = alive("A") end
  if u then
    again_num = u.unit_number
    log(string.format("SLPP|PHASE|tick=%d|3|assign %s again=%d", game.tick, name_of(again_num), again_num))
    assign("3-again", u)
  else
    log(string.format("SLPP|PHASE|tick=%d|3|nothing to assign (Uauto=%s, A gone)", game.tick, name_of(Uauto_num)))
  end
end

local function phase_4()
  local cur = (T and T.valid) and T.shooting_target or nil
  local cur_name = (cur and cur.valid) and name_of(cur.unit_number) or "nil"
  -- only the units this prototype can spare: A/B/C and the phase-5 protagonist E (recreated at 1100)
  local destroyable = { A = true, B = true, C = true, E = true }
  if cur and cur.valid and destroyable[cur_name] then
    dead_name = cur_name
    units[cur_name].dead_note = "destroyed by phase 4 (was the turret's target)"
    log(string.format("SLPP|PHASE|tick=%d|4|destroy %s (the turret's current target)", game.tick, cur_name))
    cur.destroy()
  else
    log(string.format("SLPP|PHASE|tick=%d|4|current target was %s - not one of A/B/C/E, nothing destroyed",
      game.tick, cur_name))
  end
end

-- Make sure E exists before phase 5: if phase 4 destroyed it, recreate at its home (6,0). spawn()
-- repoints the "E" name at the new unit (M6-M9 keep working) and hold_units commands it home from
-- the next tick on; a fresh unit wears no sticker, so it is unslowed until phase 5 pre-slows it.
local function phase_4b()
  if alive("E") == nil then
    log(string.format("SLPP|PHASE|tick=%d|4b|recreating E at (6,0)", game.tick))
    spawn("E", 6, 0)
  end
end

-- Attach the mod's slow-50 sticker to E directly (pcall'd; repeated every 30 ticks until the
-- turret itself hits E in phase 5, so E counts as "already slowed" on every code path).
local function preslow_E()
  local e = alive("E")
  if e then
    local ok, err = pcall(function()
      surface.create_entity { name = STICKER_50, position = e.position, target = e }
    end)
    if not ok then
      log(string.format("SLPP|note|tick=%d|pre-slow of E failed: %s", game.tick, tostring(err)))
    end
  end
end

local function phase_5()
  for _, name in ipairs({ "E", "F" }) do
    if alive(name) == nil then
      local rec = units[name]
      log(string.format("SLPP|PHASE|tick=%d|5|recreating %s", game.tick, name))
      spawn(name, rec.creation[1], rec.creation[2])
    end
  end
  preslow_E()
  log(string.format("SLPP|PHASE|tick=%d|5|pre-slowed E; no assignment from here (the logic runs)", game.tick))
end

local function phase_6()
  -- H goes to (0,-9); if the idle G still stands there (or wandered onto a spot) try close offsets
  -- before falling back to G itself.
  for _, off in ipairs({ { 0, -9 }, { 1, -9 }, { -1, -9 }, { 0, -10 } }) do
    local h = spawn("H", off[1], off[2])
    if h then
      fresh_name, fresh_num = "H", h.unit_number
      break
    end
  end
  if fresh_num == nil then
    local g = alive("G")
    if g then fresh_name, fresh_num = "G", g.unit_number end
  end
  log(string.format("SLPP|PHASE|tick=%d|6|fresh unit=%s", game.tick, tostring(fresh_name)))
end

----------------------------------------------------------------------------------------------------
-- Results and the end of the run
----------------------------------------------------------------------------------------------------

local function results()
  if T == nil or not T.valid then
    res("M1-auto", "FAIL", "turret missing, nothing measured")
    return
  end

  -- M1: automatic acquisition in ticks 0-200
  local acq, acq_tick
  for t = 0, 200 do
    if targets[t] then
      acq, acq_tick = targets[t], t
      break
    end
  end
  res("M1-auto", "PASS", string.format(
    "automatic target by tick 200: %s|unit=%s|first_target_tick=%d|hits_on_it_0_200=%d",
    tostring(acq ~= nil), name_of(acq), acq_tick or -1, acq and hits_on(acq, 0, 200) or 0))

  -- M2: the assigned target (ticks 200-599)
  local a1 = assigns["1-Uother"]
  if a1 == nil then
    res("M2-kept", "UNKNOWN", "no assignment happened (no Uother was available)")
  elseif not a1.ok then
    res("M2-kept", "FAIL", "assignment errored: " .. a1.err)
  else
    local kept = count_target(other_num, 200, 599)
    local rev_t, rev_to
    if targets[201] ~= other_num then
      rev_t, rev_to = 201, targets[201]
    else
      rev_t, rev_to = first_change(202, 599, other_num)
    end
    local h_other = hits_on(other_num, 200, 599)
    local h_total = hits_in(200, 599)
    local fh = first_hit_on(other_num, 200, 599)
    local d_rev = rev_t and other_dist[rev_t] and string.format("%.1f", math.sqrt(other_dist[rev_t])) or "-"
    local d_end = other_dist[599] and string.format("%.1f", math.sqrt(other_dist[599])) or "-"
    res("M2-kept", "PASS", string.format(
      "assigned %s at tick 200: read_back_ok=%s|kept=%d/400 ticks|first_revert=%s(to=%s)|" ..
        "dist_of_assigned_at_revert=%s tiles|dist_of_assigned_at_phase_end=%s tiles|" ..
        "hits_on_it=%d|hits_on_others=%d|delay_assignment_to_first_hit=%s ticks",
      name_of(other_num), tostring(a1.read_back == other_num), kept,
      rev_t and tostring(rev_t) or "none", rev_t and name_of(rev_to) or "-",
      d_rev, d_end,
      h_other, h_total - h_other, fh and tostring(fh - 200) or "none"))
  end

  -- M3: out-of-range assignment (ticks 600-899)
  local a2 = assigns["2-out-of-range-D"]
  if a2 == nil then
    res("M3-outofrange", "UNKNOWN", "no assignment happened (D was missing)")
  else
    local seen = {}
    for t = 600, 899 do
      seen[targets[t] and tostring(targets[t]) or "nil"] = true
    end
    local list = {}
    for v in pairs(seen) do list[#list + 1] = v end
    table.sort(list)
    local h_total, h_on = hits_in(600, 899)
    res("M3-outofrange", a2.ok and "PASS" or "FAIL", string.format(
      "assigned D (45 tiles) at tick 600: read_back=%s|target_read_600_899=%s|kept_D=%d/300 ticks|" ..
        "hits_in_window=%d (%s)|err=%s",
      a2.read_back == out_num and "D" or tostring(a2.read_back),
      table.concat(list, ","),
      count_target(out_num, 600, 899), h_total, on_whom(h_on), a2.err or "none"))
  end

  -- M4: recovery after re-assigning an in-range unit (ticks 900-999)
  local a3 = assigns["3-again"]
  if a3 == nil then
    res("M4-recovery", "UNKNOWN", "no assignment happened")
  else
    local h_total, h_on = hits_in(900, 999)
    res("M4-recovery", a3.ok and "PASS" or "FAIL", string.format(
      "re-assigned %s at tick 900: read_back_ok=%s|hits_900_999=%d (%s)|err=%s",
      name_of(a3.to), tostring(a3.read_back == a3.to), h_total, on_whom(h_on), a3.err or "none"))
  end

  -- M5: what happens when the ASSIGNED target dies (observed in ticks 1001-1099)
  local back_t
  for t = 1001, 1099 do
    if targets[t] then
      back_t = t
      break
    end
  end
  local new5 = back_t and targets[back_t] or nil
  res("M5-after-death", "PASS", string.format(
    "destroyed=%s|target_back_at_tick=%s|new_target=%s|first_hit_on_new_target_tick=%s",
    dead_name or "nothing",
    back_t and tostring(back_t) or "-",
    back_t and name_of(new5) or "nil",
    new5 and tostring(first_hit_on(new5, back_t, 1099)) or "-"))

  -- M6: the candidate logic (ticks 1200-1999); the SLPP|LOGIC| lines name the exact assignment ticks
  local ch6_t, ch6_to = first_change(LOGIC_FROM, 1999, targets[LOGIC_FROM - 1])
  local switch_raw = ch6_t and targets[ch6_t + 1] -- the turret's target one tick after the change
  local switch_num = switch_raw or nil -- false (nil target) -> nil
  local e_num = alive("E") and alive("E").unit_number or nil
  res("M6-logic", "PASS", string.format(
    "target segments (tick:unit) 1200-1999: %s|hits_per_unit_1200_1999: %s|" ..
      "first_change=%s(to=%s)=%d ticks after 1200|switched_to=%s (the target one tick after the change)|" ..
      "hits_on_E_after_change=%s|hits_on_switched_to=%s|first_hit_on_E_at>=1200=%s",
    segments_text(LOGIC_FROM, 1999, 40),
    hits_per_unit(LOGIC_FROM, 1999),
    ch6_t and tostring(ch6_t) or "none", ch6_t and name_of(ch6_to) or "-",
    (ch6_t or LOGIC_FROM) - LOGIC_FROM,
    ch6_t and name_of(switch_raw) or "-",
    (ch6_t and e_num) and tostring(hits_on(e_num, ch6_t + 1, 1999)) or "-",
    switch_num and tostring(hits_on(switch_num, (ch6_t or 0) + 1, 1999)) or "-",
    tostring(first_hit_E)))

  -- M7: a fresh unslowed unit (ticks 2000-2599). The slowed fraction of the turret's target
  -- (sampled every 10 ticks) separates "the logic had no reason to switch" (fraction high,
  -- target slowed all along) from "the logic failed" (fraction low, no switch anyway).
  if fresh_num == nil then
    res("M7-new-unit", "FAIL", "no fresh unit exists (H spawn failed and G was gone)")
  else
    local ch7_t
    for t = 2001, 2599 do
      if targets[t] == fresh_num then
        ch7_t = t
        break
      end
    end
    local fh7 = first_hit_on(fresh_num, 2000, 2599)
    res("M7-new-unit", "PASS", string.format(
      "fresh unit=%s(unit %d)%s|first_targeted_at=%s|ticks_from_2000_to_first_hit=%s|" ..
        "target segments (tick:unit) 2000-2599: %s|hits_per_unit_2000_2599: %s|" ..
        "target_slowed_fraction_2000_2599=%d/%d (sampled every 10 ticks)",
      fresh_name, fresh_num, fresh_name == "G" and " (fallback: every H spawn failed)" or "",
      tostring(ch7_t), fh7 and tostring(fh7 - 2000) or "none",
      segments_text(2000, 2599, 40),
      hits_per_unit(2000, 2599),
      slowed_samples or 0, slowed_total or 0))
  end

  -- M8: wandering of the idle biters
  local parts = {}
  for _, name in ipairs({ "A", "B", "C", "E", "F" }) do
    local rec = units[name]
    local text = name .. "=" .. (rec and string.format("%.2f", math.sqrt(rec.max_dist)) or "?")
    if rec and rec.recreated_at then text = text .. "(recreated@" .. rec.recreated_at .. ")" end
    parts[#parts + 1] = text
  end
  res("M8-wander", "PASS", "max distance from creation (tiles): " .. table.concat(parts, " "))

  -- M9: survivors
  local hpp = {}
  for _, name in ipairs({ "A", "B", "C", "D", "E", "F", "G", "H" }) do
    local u = alive(name)
    if u then
      hpp[#hpp + 1] = string.format("%s=%.0f", name, u.health)
    else
      local rec = units[name]
      hpp[#hpp + 1] = name .. "=gone" .. (rec and rec.dead_note and (" (" .. rec.dead_note .. ")") or "")
    end
  end
  res("M9-alive", "PASS", "health at tick " .. END_TICK .. ": " .. table.concat(hpp, " "))
end

local function finish()
  results()
  log(string.format("SLPP|done|tick=%d|hook_hits=%d", game.tick, #hits))
  pcall(function() script.finish_test(true) end)
end

----------------------------------------------------------------------------------------------------
-- Setup and handlers
----------------------------------------------------------------------------------------------------

script.on_init(function()
  local sa = script.active_mods["space-age"] ~= nil
  local quality = script.active_mods["quality"] ~= nil
  log(string.format("SLPP|env|space-age=%s|quality=%s", tostring(sa), tostring(quality)))
  surface = game.surfaces[1]
  surface.request_to_generate_chunks({ 0, 0 }, 8)
  -- the player's corner is outside the radius-8 request above: generate its chunk too
  surface.request_to_generate_chunks({ -400, -400 }, 1)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -50, 50 do
    for y = -50, 50 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities_filtered { area = { { -50, -50 }, { 50, 50 } } }) do
    if e.type ~= "character" then pcall(function() e.destroy() end) end
  end
  pcall(function() game.map_settings.enemy_expansion.enabled = false end)
  pcall(function() game.map_settings.enemy_evolution.enabled = false end)
  pcall(function() game.forces["enemy"].kill_all_units() end)
  pcall(function()
    game.player.teleport({ -400, -400 })
    if game.player.character then game.player.character.destructible = false end
  end)

  T = surface.create_entity { name = NAME, position = { 0, 0 }, force = "player" }
  if T and T.valid then T.destructible = false end
  surface.create_entity { name = "medium-electric-pole", position = { 2.2, 2.2 }, force = "player" }
  surface.create_entity { name = "electric-energy-interface", position = { 4.4, 0 }, force = "player" }
  spawn("A", 8, 0)
  spawn("B", 0, 8)
  spawn("C", -8, 0)
  spawn("D", 45, 0)
  spawn("E", 6, 0)
  spawn("F", 0, 9)
  spawn("G", 0, -9)
  storage.turret = T
  storage.units = units
  local nums = {}
  for _, name in ipairs({ "A", "B", "C", "D", "E", "F", "G" }) do
    local u = alive(name)
    nums[#nums + 1] = name .. "=" .. (u and u.unit_number or "nil")
  end
  log(string.format("SLPP|setup|tick=%d|turret=%s|%s",
    game.tick, (T and T.valid) and T.unit_number or "nil", table.concat(nums, "|")))
end)

script.on_event(defines.events.on_tick, function(ev)
  local tick = ev.tick
  local ok, err = pcall(sample, tick)
  if not ok then log("SLPP|note|tick=" .. tick .. "|sample failed: " .. tostring(err)) end
  pcall(hold_units) -- every unit back to its creation point, every tick
  if tick == 60 then
    local held, total = 0, 0
    for _, rec in pairs(units) do
      local u = rec.unit
      if u and u.valid then
        total = total + 1
        if u.commandable then held = held + 1 end
      end
    end
    log(string.format("SLPP|HOLD|tick=60|units=%d|under_command=%d", total, held))
    if T and T.valid then
      log(string.format("SLPP|PWR|tick=60|turret_energy=%s", tostring(T.energy)))
    end
  end
  -- M7 support: every 10 ticks with H existing, does the turret's target wear a slow sticker?
  if tick >= 2000 and tick <= 2599 and tick % 10 == 0 then
    slowed_total = (slowed_total or 0) + 1
    local tgt = (T and T.valid) and T.shooting_target or nil
    if tgt and tgt.valid then
      for _, s in ipairs(tgt.stickers or {}) do
        if string.sub(s.name, 1, #SLOW_PREFIX) == SLOW_PREFIX then
          slowed_samples = (slowed_samples or 0) + 1
          break
        end
      end
    end
  end
  if tick == 200 then pcall(phase_1) end
  if tick == 600 then pcall(phase_2) end
  if tick == 900 then pcall(phase_3) end
  if tick == 1000 then pcall(phase_4) end
  if tick == 1100 then pcall(phase_4b) end
  if tick == LOGIC_FROM then pcall(phase_5) end
  -- keep E slowed until the turret's own first phase-5 hit (the sticker lives 60 ticks)
  if tick > LOGIC_FROM and tick % 30 == 0 and first_hit_E == nil then pcall(preslow_E) end
  if tick == 2000 then pcall(phase_6) end
  if tick == END_TICK then pcall(finish) end
end)

script.on_event(defines.events.on_script_trigger_effect, function(ev)
  if ev.effect_id ~= HIT_EFFECT then return end
  pcall(function()
    local tgt, src = ev.target_entity, ev.source_entity
    hits[#hits + 1] =
    {
      tick = ev.tick,
      src = (src and src.valid) and src.unit_number or nil,
      tgt = (tgt and tgt.valid) and tgt.unit_number or nil,
    }
    if first_hit_E == nil and ev.tick >= LOGIC_FROM then
      local e = alive("E")
      if e and tgt and tgt.valid and tgt.unit_number == e.unit_number then first_hit_E = ev.tick end
    end
  end)
end)
