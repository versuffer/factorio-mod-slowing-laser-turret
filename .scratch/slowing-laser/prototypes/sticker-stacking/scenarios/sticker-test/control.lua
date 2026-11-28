-- Throwaway measurement scenario for ticket 09 (sticker stacking).
-- Prints one RESULT|<number>|<PASS|FAIL|UNKNOWN|SKIPPED>|<detail> line per
-- numbered item of the ticket, through log() and game.print(). Extra numbers
-- go to INFO| lines (log only). Ends with script.finish_test(true): the
-- harness ran, the verdicts are in the log.
-- Run headlessly via run.sh in the mod folder (base-only or with Space Age).

local SA      -- true when space-age is loaded (set in on_init)
local QUALITY -- true when the quality mod is loaded (set in on_init)

local surface
local our_units = {} -- unit_number -> true, for enemy units this scenario created
local created_stickers = 0

local SLOW_50 = "slowing-laser-proto-slow-50"
local SLOW_30 = "slowing-laser-proto-slow-30"
local COMBO_A = "slowing-laser-proto-combo-a"
local COMBO_B = "slowing-laser-proto-combo-b"

local RATIO_LO, RATIO_HI = 0.38, 0.62 -- acceptable band for a 50% sticker
local WINDOW, EVERY = 120, 5          -- sample every 5 ticks for 120 ticks

-- output ----------------------------------------------------------------------

local function result(n, verdict, detail)
  local line = "RESULT|" .. n .. "|" .. verdict .. "|" .. detail
  log(line)
  game.print(line)
end

local function info(line)
  log("INFO|" .. line)
end

local function f(x)
  if type(x) ~= "number" then return tostring(x) end
  return string.format("%.3f", x)
end

local function dist(a, b)
  local dx, dy = a.x - b.x, a.y - b.y
  return math.sqrt(dx * dx + dy * dy)
end

-- coroutine scheduler -----------------------------------------------------------
-- The whole test is one coroutine resumed once per tick from on_tick; wait(n)
-- yields n ticks. os.clock() samples therefore run inside the on_tick handler.

local thread

local function wait(ticks)
  for _ = 1, ticks do coroutine.yield() end
end

-- world helpers -----------------------------------------------------------------

local function pick_surface()
  for _, s in pairs(game.surfaces) do return s end
  return nil
end

local function mark_ours(ent)
  local ok, un = pcall(function() return ent.unit_number end)
  if ok and un then our_units[un] = true end
end

-- True when no foreign enemy entity sits in the box (our own units and the
-- stickers they carry are ignored). Keeps measurement lanes away from nests.
local function area_clear(center, radius)
  local box = {{center.x - radius, center.y - radius}, {center.x + radius, center.y + radius}}
  local ok, ents = pcall(surface.find_entities_filtered, surface, {area = box})
  if not ok or not ents then return false end
  for _, e in ipairs(ents) do
    if e.valid and e.type ~= "sticker" then
      local okf, force_name = pcall(function() return e.force.name end)
      if okf and force_name == "enemy" then
        local oku, un = pcall(function() return e.unit_number end)
        if not (oku and un and our_units[un]) then return false end
      end
    end
  end
  return true
end

local function find_clear_center(hint, radius)
  for d = 0, 400, 40 do
    for _, ang in ipairs({0, 90, 180, 270, 45, 135, 225, 315}) do
      local rad = math.rad(ang)
      local c = {x = hint.x + d * math.cos(rad), y = hint.y + d * math.sin(rad)}
      if area_clear(c, radius) then return c end
    end
  end
  info("no clear center near " .. f(hint.x) .. "," .. f(hint.y) .. "; using hint anyway")
  return hint
end

local function place_unit(name, pos, quality)
  local okf, spot = pcall(surface.find_non_colliding_position, surface, name, pos, 16, 1)
  if not okf or not spot then return nil, "no free position near " .. f(pos.x) .. "," .. f(pos.y) end
  local ok, ent = pcall(surface.create_entity, surface, {name = name, position = spot, force = "enemy", quality = quality})
  if not ok then return nil, tostring(ent) end
  if not ent then return nil, "create_entity(" .. name .. ") returned nil" end
  mark_ours(ent)
  return ent
end

-- The one attach shape under test: create_entity{sticker, position, target, cause}.
local function attach_sticker(unit, sticker_name, quality)
  local ok, st = pcall(surface.create_entity, surface, {
    name = sticker_name,
    position = unit.position,
    target = unit,
    cause = unit,
    force = "enemy",
    quality = quality,
  })
  if not ok then return nil, tostring(st) end
  if not st then return nil, "create_entity(" .. sticker_name .. ") returned nil" end
  created_stickers = created_stickers + 1
  return st
end

local function all_stickers(unit)
  local ok, list = pcall(function() return unit.stickers end)
  local out = {}
  if ok and type(list) == "table" then
    for _, s in ipairs(list) do
      if s.valid then table.insert(out, s) end
    end
  end
  return out
end

local function stickers_named(unit, sticker_name)
  local out = {}
  for _, s in ipairs(all_stickers(unit)) do
    if s.name == sticker_name then table.insert(out, s) end
  end
  return out
end

-- The refresh under test: rewrite time_to_live on the sticker found via the
-- unit. Drops dead stickers from the list.
local function refresh(list)
  for i = #list, 1, -1 do
    local st = list[i]
    if not st.valid then
      table.remove(list, i)
    else
      pcall(function() st.time_to_live = 60 end)
    end
  end
end

-- measurement ---------------------------------------------------------------------

-- Commands every entry, then samples all of them over one window (120 ticks,
-- every 5 ticks). entries: array of {unit = LuaEntity, stickers = {...}}.
-- Returns array of speeds in tiles per tick (nil where the unit failed).
local function measure_units(entries)
  for _, e in ipairs(entries) do
    if e.unit.valid then
      local from = e.unit.position
      local ok, err = pcall(function()
        e.unit.commandable.set_command{
          type = defines.command.go_to_location,
          destination = {x = from.x + 60, y = from.y},
          distraction = defines.distraction.none,
        }
      end)
      e.cmd_error = ok and nil or tostring(err)
    else
      e.failed = "dead before measure"
    end
  end
  wait(15) -- pathfinder lead-in
  local travelled, last = {}, {}
  for i, e in ipairs(entries) do
    travelled[i] = 0
    last[i] = e.unit.valid and e.unit.position or nil
  end
  for _ = 1, WINDOW / EVERY do
    wait(EVERY)
    for _, e in ipairs(entries) do refresh(e.stickers) end
    for i, e in ipairs(entries) do
      if last[i] and e.unit.valid then
        local p = e.unit.position
        travelled[i] = travelled[i] + dist(last[i], p)
        last[i] = p
      elseif not e.failed then
        e.failed = not e.unit.valid and "died mid-measure" or (e.cmd_error or "no start position")
        last[i] = nil
      end
    end
  end
  local speeds = {}
  for i, e in ipairs(entries) do
    speeds[i] = (last[i] and not e.cmd_error) and travelled[i] / WINDOW or nil
  end
  -- park the units so they do not cross the next measurement's lanes
  for _, e in ipairs(entries) do
    if e.unit.valid then
      pcall(function() e.unit.commandable.set_command{type = defines.command.stop} end)
    end
  end
  return speeds
end

-- specs: array of {label, unit, quality, stickers = {{name, quality}}}.
-- Returns res (label -> record), records (array), center used.
local function measure_group(specs, hint)
  local center = find_clear_center(hint, 60)
  local records = {}
  for i, spec in ipairs(specs) do
    local col = (i - 1) % 8
    local row = math.floor((i - 1) / 8)
    local slot = {x = center.x + col * 8, y = center.y + row * 12}
    local rec = {label = spec.label}
    local u, err = place_unit(spec.unit, slot, spec.quality)
    if not u then
      rec.error = "place " .. spec.unit .. ": " .. err
    else
      rec.unit = u
      rec.stickers = {}
      for _, s in ipairs(spec.stickers or {}) do
        local st, aerr = attach_sticker(u, s.name, s.quality)
        if not st then
          rec.attach_errors = (rec.attach_errors and rec.attach_errors .. ";" or "") .. s.name .. ": " .. aerr
        else
          rec.attach_ok = (rec.attach_ok or 0) + 1
          local ok1, to = pcall(function() return st.sticked_to end)
          if ok1 and to == u then rec.sticked_to_ok = (rec.sticked_to_ok or 0) + 1 end
          local ok2, listed = pcall(function()
            for _, x in ipairs(u.stickers) do
              if x == st then return true end
            end
            return false
          end)
          if ok2 and listed then rec.in_list_ok = (rec.in_list_ok or 0) + 1 end
          table.insert(rec.stickers, st)
        end
      end
    end
    records[i] = rec
  end
  local entries = {}
  for _, rec in ipairs(records) do
    if rec.unit then table.insert(entries, {unit = rec.unit, stickers = rec.stickers}) end
  end
  local speeds = measure_units(entries)
  local j = 0
  for _, rec in ipairs(records) do
    if rec.unit then
      j = j + 1
      rec.speed = speeds[j]
      rec.failed = entries[j].failed or entries[j].cmd_error
    end
  end
  local res = {}
  for _, rec in ipairs(records) do res[rec.label] = rec end
  return res, records, center
end

local function ratio(rec, base_rec)
  if rec and base_rec and rec.speed and base_rec.speed and base_rec.speed > 0.01 then
    return rec.speed / base_rec.speed
  end
  return nil
end

-- items -----------------------------------------------------------------------------

local BASE_KINDS = {
  "small-biter", "medium-biter", "big-biter", "behemoth-biter",
  "small-spitter", "medium-spitter", "big-spitter", "behemoth-spitter",
}

-- 1. create_entity attaches the sticker; measured slow movement for every
-- base unit kind (+ wrigglers with Space Age), each against a same-run
-- baseline twin, 50% sticker kept refreshed during the window.
local function item1()
  local kinds = {}
  for _, k in ipairs(BASE_KINDS) do table.insert(kinds, k) end
  local sa_part = false
  if SA then
    sa_part = true
    table.insert(kinds, "small-wriggler-pentapod")
    table.insert(kinds, "medium-wriggler-pentapod")
    table.insert(kinds, "big-wriggler-pentapod")
  end
  local specs = {}
  for _, k in ipairs(kinds) do
    table.insert(specs, {label = k .. " base", unit = k})
    table.insert(specs, {label = k .. " slow", unit = k, stickers = {{name = SLOW_50}}})
  end
  local res = measure_group(specs, {x = 100, y = 0})
  local attach_n, ok_n = 0, 0
  local rmin, rmax
  for _, k in ipairs(kinds) do
    local b, s = res[k .. " base"], res[k .. " slow"]
    local r = ratio(s, b)
    local verified = s and (s.attach_ok or 0) >= 1 and (s.sticked_to_ok or 0) >= 1 and (s.in_list_ok or 0) >= 1
    info(string.format("kind %s base=%s slow=%s ratio=%s attach=%s sticked_to=%s in_list=%s err=%s",
      k, f(b and b.speed), f(s and s.speed), f(r),
      tostring(s and s.attach_ok), tostring(s and s.sticked_to_ok), tostring(s and s.in_list_ok),
      tostring((s and (s.error or s.attach_errors)) or (b and b.error))))
    if verified and r then
      attach_n = attach_n + 1
      if r >= RATIO_LO and r <= RATIO_HI then ok_n = ok_n + 1 end
      if not rmin or r < rmin then rmin = r end
      if not rmax or r > rmax then rmax = r end
    end
  end
  local detail = string.format("attached+verified %d/%d kinds; ratios %s..%s; in-band %d/%d%s",
    attach_n, #kinds, f(rmin), f(rmax), ok_n, #kinds, sa_part and "" or "; wrigglers skipped (no SA)")
  if attach_n == 0 then
    result(1, "UNKNOWN", detail)
  elseif ok_n == #kinds then
    result(1, "PASS", detail)
  else
    result(1, "FAIL", detail)
  end
end

-- 2. What a second copy of the same sticker type does while the first lives.
local function item2()
  local center = find_clear_center({x = 250, y = 0}, 60)
  local base = place_unit("small-biter", {x = center.x, y = center.y})
  local one = place_unit("small-biter", {x = center.x + 8, y = center.y})
  local two = place_unit("small-biter", {x = center.x + 16, y = center.y})
  if not (base and one and two) then
    result(2, "UNKNOWN", "placement failed")
    return
  end
  local st1 = attach_sticker(one, COMBO_A)
  local stA = attach_sticker(two, COMBO_A)
  if not (st1 and stA) then
    result(2, "UNKNOWN", "attach failed: " .. tostring(st1) .. "/" .. tostring(stA))
    return
  end
  wait(25)
  local okt, ttl_before = pcall(function() return stA.time_to_live end)
  local before = #stickers_named(two, COMBO_A)
  local stB, berr = attach_sticker(two, COMBO_A) -- second copy, same prototype
  local now = stickers_named(two, COMBO_A)
  local ttls = {}
  for _, s in ipairs(now) do
    local ok, t = pcall(function() return s.time_to_live end)
    ttls[#ttls + 1] = ok and tostring(t) or "?"
  end
  wait(40) -- no refresh: let whatever the engine decided play out
  local later = #stickers_named(two, COMBO_A)
  local speeds = measure_units({
    {unit = base, stickers = {}},
    {unit = one, stickers = stickers_named(one, COMBO_A)},
    {unit = two, stickers = stickers_named(two, COMBO_A)},
  })
  local r_one = ratio({speed = speeds[2]}, {speed = speeds[1]})
  local r_two = ratio({speed = speeds[3]}, {speed = speeds[1]})
  info(string.format("second-copy: before=%d ttl=%s; 2nd attach ok=%s (%s); right after copies=%d ttls=[%s]; 40 ticks later copies=%d; ratio one=%s two=%s",
    before, f(okt and ttl_before), tostring(stB ~= nil), tostring(berr), #now, table.concat(ttls, ","), later, f(r_one), f(r_two)))
  if not (r_one and r_two) then
    result(2, "UNKNOWN", "measure failed; copies after 2nd attach=" .. #now .. "; 2nd attach ok=" .. tostring(stB ~= nil))
    return
  end
  if not stB then
    result(2, "PASS", "second attach returned nil (" .. tostring(berr) .. "); copies stayed " .. #now .. "; ratio one=" .. f(r_one) .. " two=" .. f(r_two))
    return
  end
  local kind
  if #now == 1 then
    kind = "single copy"
    if okt and type(ttl_before) == "number" and now[1] and now[1].valid then
      local ok2, ttl_after = pcall(function() return now[1].time_to_live end)
      if ok2 and type(ttl_after) == "number" and ttl_after > ttl_before + 10 then kind = "replaced" end
    end
  else
    kind = "coexist"
  end
  local verdict = (#now >= 2 and r_two < RATIO_LO) and "FAIL" or "PASS"
  result(2, verdict, string.format("copies before=%d after=%d (%s) ttls=[%s] later=%d; ratio one=%s two=%s",
    before, #now, kind, table.concat(ttls, ","), later, f(r_one), f(r_two)))
end

-- 3. How several target_movement_modifier values combine (30%+50% and 50%+50%).
local function item3()
  local specs = {
    {label = "base", unit = "small-biter"},
    {label = "s30", unit = "small-biter", stickers = {{name = SLOW_30}}},
    {label = "s50", unit = "small-biter", stickers = {{name = SLOW_50}}},
    {label = "both", unit = "small-biter", stickers = {{name = SLOW_30}, {name = SLOW_50}}},
    {label = "ab", unit = "small-biter", stickers = {{name = COMBO_A}, {name = COMBO_B}}},
  }
  local res = measure_group(specs, {x = 400, y = 0})
  local r30 = ratio(res["s30"], res["base"])
  local r50 = ratio(res["s50"], res["base"])
  local rboth = ratio(res["both"], res["base"])
  local rab = ratio(res["ab"], res["base"])
  -- does effective_speed include the sticker modifiers?
  local slowed = res["s50"]
  if slowed and slowed.unit and slowed.unit.valid then
    local ok1, sp = pcall(function() return slowed.unit.speed end)
    local ok2, eff = pcall(function() return slowed.unit.effective_speed end)
    info(string.format("slowed unit reads: speed=%s effective_speed=%s (measured walk %s)",
      f(ok1 and sp), f(ok2 and eff), f(slowed.speed)))
  end
  info(string.format("single modifiers r30=%s (pred 0.700) r50=%s (pred 0.500); combos 30+50=%s 50+50=%s",
    f(r30), f(r50), f(rboth), f(rab)))
  if not (r30 and r50 and rboth and rab) then
    result(3, "UNKNOWN", "measure failed: r30=" .. f(r30) .. " r50=" .. f(r50) .. " rboth=" .. f(rboth) .. " rab=" .. f(rab))
    return
  end
  local function close(m, p) return math.abs(m - p) <= 0.10 * math.max(p, 0.05) + 0.03 end
  local rules = {
    {name = "multiply", p1 = 0.7 * 0.5, p2 = 0.5 * 0.5},
    {name = "add", p1 = 0.7 - 0.5, p2 = 0.0},
    {name = "strongest", p1 = 0.5, p2 = 0.5},
  }
  local matched, m1, m2
  for _, rule in ipairs(rules) do
    if close(rboth, rule.p1) and close(rab, rule.p2) then
      matched, m1, m2 = rule.name, rule.p1, rule.p2
    end
  end
  if matched then
    result(3, "PASS", string.format("rule=%s: 30%%+50%%=%.3f (pred %.3f); 50%%+50%%=%.3f (pred %.3f); singles %.3f/%.3f",
      matched, rboth, m1, rab, m2, r30, r50))
  else
    result(3, "UNKNOWN", string.format("no rule matched: 30%%+50%%=%.3f; 50%%+50%%=%.3f; singles %.3f/%.3f", rboth, rab, r30, r50))
  end
end

-- 4. Writing time_to_live as a refresh; also what ttl = 0 does.
local function item4()
  local center = find_clear_center({x = 550, y = 0}, 60)
  local u = place_unit("small-biter", {x = center.x, y = center.y})
  local b = place_unit("small-biter", {x = center.x + 8, y = center.y})
  if not (u and b) then
    result(4, "UNKNOWN", "placement failed")
    return
  end
  local st = attach_sticker(u, SLOW_50)
  if not st then
    result(4, "UNKNOWN", "attach failed")
    return
  end
  local ok0, ttl0 = pcall(function() return st.time_to_live end)
  wait(10)
  local ok1, ttl1 = pcall(function() return st.time_to_live end)
  local okw, werr = pcall(function() st.time_to_live = 600 end)
  wait(1)
  local ok2, ttl2 = pcall(function() return st.time_to_live end)
  wait(25)
  local alive_mid = st.valid
  -- what does ttl = 0 do?
  local s2 = attach_sticker(u, COMBO_B)
  local okz, zerr
  if s2 then okz, zerr = pcall(function() s2.time_to_live = 0 end) end
  wait(2)
  local zero_result = (s2 == nil) and "no sticker" or tostring(not s2.valid and "destroyed" or "survived")
  wait(45) -- ~83 ticks since attach: past the nominal 60
  local alive_past = st.valid
  local listed_past = #stickers_named(u, SLOW_50) > 0
  local speeds = measure_units({
    {unit = u, stickers = stickers_named(u, SLOW_50)},
    {unit = b, stickers = {}},
  })
  local r = ratio({speed = speeds[1]}, {speed = speeds[2]})
  info(string.format("refresh: ttl@attach=%s ttl@+10=%s write600 ok=%s err=%s ttl-after=%s alive@+36=%s ttl0-%s(ok=%s err=%s) alive@+83=%s listed=%s walk=%s/%s",
    f(ok0 and ttl0), f(ok1 and ttl1), tostring(okw), tostring(werr), f(ok2 and ttl2),
    tostring(alive_mid), zero_result, tostring(okz), tostring(zerr), tostring(alive_past), tostring(listed_past), f(speeds[1]), f(speeds[2])))
  if not (okw and alive_past and r) then
    result(4, "UNKNOWN", "write600 ok=" .. tostring(okw) .. " err=" .. tostring(werr) .. " alive@+83=" .. tostring(alive_past) .. " ratio=" .. f(r))
    return
  end
  local verdict = (r >= RATIO_LO and r <= RATIO_HI) and "PASS" or "FAIL"
  result(4, verdict, string.format("ttl %s->write600->%s; alive at +83 ticks (nominal 60); ttl=0 -> %s; still slowed ratio=%.3f",
    f(ok0 and ttl0), f(ok2 and ttl2), zero_result, r))
end

-- 5. What writing LuaEntity::speed on a unit overrides and restores.
local function item5()
  local center = find_clear_center({x = 700, y = 0}, 60)
  local u = place_unit("small-biter", {x = center.x, y = center.y})
  if not u then
    result(5, "UNKNOWN", "placement failed")
    return
  end
  local okp, proto_speed = pcall(function() return u.prototype.speed end)
  if not (okp and type(proto_speed) == "number") then
    result(5, "UNKNOWN", "cannot read prototype.speed")
    return
  end
  local function reads(tag)
    local ok1, sp = pcall(function() return u.speed end)
    local ok2, eff = pcall(function() return u.effective_speed end)
    info(string.format("speed-write %s: unit.speed=%s effective_speed=%s", tag, f(ok1 and sp), f(ok2 and eff)))
  end
  reads("initial")
  local v0 = measure_units({{unit = u, stickers = {}}})[1]
  local okw1, werr1 = pcall(function() u.speed = proto_speed * 0.5 end)
  reads("after write 0.5x")
  local v1 = okw1 and measure_units({{unit = u, stickers = {}}})[1] or nil
  local okw2, werr2 = pcall(function() u.speed = proto_speed end)
  reads("after write-back")
  local v2 = measure_units({{unit = u, stickers = {}}})[1]
  local st = attach_sticker(u, SLOW_50)
  local v3 = st and measure_units({{unit = u, stickers = {st}}})[1] or nil
  reads("after sticker on written base")
  local r1 = (v0 and v1) and v1 / v0 or nil
  local r2 = (v0 and v2) and v2 / v0 or nil
  local r3 = (v0 and v3) and v3 / v0 or nil
  info(string.format("speed-write walk: v0=%s v1=%s v2=%s v3=%s proto=%s errs=%s/%s",
    f(v0), f(v1), f(v2), f(v3), f(proto_speed), tostring(werr1), tostring(werr2)))
  if not (v0 and r2) then
    result(5, "UNKNOWN", "measure failed v0=" .. f(v0) .. " v1=" .. f(v1) .. " v2=" .. f(v2))
    return
  end
  result(5, "PASS", string.format("write 0.5x ok=%s -> %s; write-back -> %.3fx; 50%% sticker on written base -> %s",
    tostring(okw1), f(r1), r2, f(r3)))
end

-- 6. Whether stompers and strafers (spider-unit) accept stickers.
local function item6()
  if not SA then
    result(6, "SKIPPED", "no space-age")
    return
  end
  local kinds = {"medium-strafer-pentapod", "big-strafer-pentapod", "medium-stomper-pentapod", "big-stomper-pentapod"}
  local specs = {}
  for _, k in ipairs(kinds) do
    table.insert(specs, {label = k .. " base", unit = k})
    table.insert(specs, {label = k .. " slow", unit = k, stickers = {{name = SLOW_50}}})
  end
  local res = measure_group(specs, {x = 850, y = 0})
  local measured, accepted, slowed_n = 0, 0, 0
  for _, k in ipairs(kinds) do
    local b, s = res[k .. " base"], res[k .. " slow"]
    local r = ratio(s, b)
    info(string.format("spider-unit %s base=%s slow=%s ratio=%s attach=%s sticked_to=%s in_list=%s err=%s",
      k, f(b and b.speed), f(s and s.speed), f(r),
      tostring(s and s.attach_ok), tostring(s and s.sticked_to_ok), tostring(s and s.in_list_ok),
      tostring((s and (s.error or s.attach_errors)) or (b and b.error))))
    if s and s.speed then
      measured = measured + 1
      if (s.attach_ok or 0) >= 1 and (s.in_list_ok or 0) >= 1 then accepted = accepted + 1 end
      if r and r >= RATIO_LO and r <= RATIO_HI then slowed_n = slowed_n + 1 end
    end
  end
  if measured == 0 then
    result(6, "UNKNOWN", "no spider-unit could be created headlessly (see INFO lines)")
  elseif accepted == measured and slowed_n == measured then
    result(6, "PASS", measured .. "/4 measured; all accepted stickers and moved slowed")
  elseif accepted == measured then
    result(6, "FAIL", measured .. "/4 measured; stickers accepted but only " .. slowed_n .. " slowed in band")
  else
    result(6, "FAIL", measured .. "/4 measured; only " .. accepted .. " accepted stickers")
  end
end

-- 7. Demolisher: sticker attempt, then rewriting LuaSegmentedUnit::speed
-- every tick for 120 ticks against a baseline window.
local function item7()
  if not SA then
    result(7, "SKIPPED", "no space-age")
    return
  end
  local DEMO = "small-demolisher"
  local center = find_clear_center({x = 1000, y = 0}, 70)
  local okspot, spot = pcall(surface.find_non_colliding_position, surface, DEMO, center, 30, 2)
  if not okspot or not spot then spot = center end
  local head, seg, how, errs
  local ok1, err1 = pcall(function() head = surface.create_entity{name = DEMO, position = spot, force = "enemy"} end)
  if ok1 and head then
    how = "create_entity"
    mark_ours(head)
    local ok2, s = pcall(function() return head.segmented_unit end)
    if ok2 then seg = s end
    if not seg then errs = "create_entity ok but head.segmented_unit is nil" end
  else
    errs = ok1 and "create_entity returned nil" or ("create_entity errored: " .. tostring(err1))
    local ok3, err3 = pcall(function() seg = surface.create_segmented_unit{name = DEMO, position = spot, force = "enemy"} end)
    if ok3 and seg then
      how = "create_segmented_unit"
      local ok4, segs = pcall(function() return seg.segments end)
      if ok4 and segs and segs[1] then
        local ok5, e = pcall(function() return segs[1].entity end)
        if ok5 then head = e end
      end
      if head then mark_ours(head) end
    else
      errs = errs .. "; create_segmented_unit: " .. tostring(err3)
    end
  end
  if not seg then
    result(7, "UNKNOWN", "cannot create demolisher: " .. tostring(errs))
    return
  end
  local function headpos()
    if head and head.valid then return head.position end
    local ok, p = pcall(function() return seg.segments[1].position end)
    if ok then return p end
    return nil
  end
  local ai_ok, ai_res = pcall(function() seg.set_ai_state{type = defines.segmented_unit_ai_state.patrolling} end)
  local ai_note = ai_ok and "ok" or ("error: " .. tostring(ai_res))
  -- sticker attempt
  local stick_out
  if head then
    local okc, cerr = pcall(function()
      local st = surface.create_entity{name = SLOW_50, position = head.position, target = head, cause = head, force = "enemy"}
      if not st then error("create_entity returned nil") end
    end)
    stick_out = okc and "create returned a sticker (no .stickers to verify on)" or ("failed: " .. tostring(cerr))
  else
    stick_out = "no head entity to target"
  end
  -- baseline window
  local p = headpos()
  if not p then
    result(7, "UNKNOWN", "created via " .. tostring(how) .. " but head position unreadable")
    return
  end
  local travelled, ts_min, ts_max = 0, nil, nil
  local last = p
  for _ = 1, WINDOW / EVERY do
    wait(EVERY)
    local q = headpos()
    if not q then
      result(7, "UNKNOWN", "demolisher dissolved mid-baseline; sticker: " .. stick_out)
      return
    end
    travelled = travelled + dist(last, q)
    last = q
    local okts, ts = pcall(function() return seg.target_speed end)
    if okts and type(ts) == "number" then
      if not ts_min or ts < ts_min then ts_min = ts end
      if not ts_max or ts > ts_max then ts_max = ts end
    end
  end
  local v0 = travelled / WINDOW
  -- rewrite window: write speed every tick for 120 ticks
  local target = v0 * 0.5
  travelled = 0
  last = headpos()
  local writes_ok, writes_err = 0, nil
  for i = 1, WINDOW do
    local okw, werr = pcall(function() seg.speed = target end)
    if okw then writes_ok = writes_ok + 1 else writes_err = werr end
    wait(1)
    if i % EVERY == 0 then
      local q = headpos()
      if q then
        travelled = travelled + dist(last, q)
        last = q
      end
    end
  end
  local v1 = travelled / WINDOW
  local r = (v0 > 0.02 and v1) and v1 / v0 or nil
  info(string.format("demolisher via %s; ai_nudge %s; baseline v=%s target_speed %s..%s; rewrite ok %d/120 err=%s rewritten v=%s ratio=%s",
    tostring(how), ai_note, f(v0), f(ts_min), f(ts_max), writes_ok, tostring(writes_err), f(v1), f(r)))
  if not r then
    result(7, "UNKNOWN", "baseline idle (v=" .. f(v0) .. "); sticker: " .. stick_out .. "; speed writes accepted " .. writes_ok .. "/" .. WINDOW)
    return
  end
  result(7, "PASS", string.format("sticker: %s; every-tick speed write -> %.3fx baseline (v %s -> %s; writes %d/%d)",
    stick_out, r, f(v0), f(v1), writes_ok, WINDOW))
end

-- 8. Unit speed across qualities, and the quality a created sticker gets.
local function item8()
  if not SA then
    result(8, "SKIPPED", "no space-age")
    return
  end
  local specs = {
    {label = "common base", unit = "small-biter", quality = "common"},
    {label = "common slow", unit = "small-biter", quality = "common", stickers = {{name = SLOW_50}}},
    {label = "legendary base", unit = "small-biter", quality = "legendary"},
    {label = "legendary slow", unit = "small-biter", quality = "legendary", stickers = {{name = SLOW_50}}},
  }
  local res = measure_group(specs, {x = 1150, y = 0})
  local rc = ratio(res["common slow"], res["common base"])
  local rl = ratio(res["legendary slow"], res["legendary base"])
  local hp_ok_c, hp_c = pcall(function() return prototypes["small-biter"].get_max_health("common") end)
  local hp_ok_l, hp_l = pcall(function() return prototypes["small-biter"].get_max_health("legendary") end)
  local function quality_of(st)
    if not st then return "n/a" end
    local ok, q = pcall(function() return st.quality.name end)
    return ok and tostring(q) or "unreadable"
  end
  local st_q = "n/a"
  local slowed = res["common slow"]
  if slowed and slowed.stickers and slowed.stickers[1] then
    st_q = quality_of(slowed.stickers[1])
  end
  local st2 = nil
  if slowed and slowed.unit and slowed.unit.valid then st2 = attach_sticker(slowed.unit, COMBO_A, "legendary") end
  local dur_ok_c, dur_c = pcall(function() return prototypes[SLOW_50].get_duration("common") end)
  local dur_ok_l, dur_l = pcall(function() return prototypes[SLOW_50].get_duration("legendary") end)
  info(string.format("quality: max_health %s/%s; sticker quality default=%s explicit-legendary=%s; get_duration %s/%s",
    f(hp_ok_c and hp_c), f(hp_ok_l and hp_l), st_q, quality_of(st2), f(dur_ok_c and dur_c), f(dur_ok_l and dur_l)))
  if not (rc and rl) then
    result(8, "UNKNOWN", "measure failed rc=" .. f(rc) .. " rl=" .. f(rl))
    return
  end
  local in_band = (rc >= RATIO_LO and rc <= RATIO_HI and rl >= RATIO_LO and rl <= RATIO_HI)
  result(8, in_band and "PASS" or "FAIL",
    string.format("speed ratio common=%.3f legendary=%.3f; max_health %s -> %s; created sticker quality %s/%s",
      rc, rl, f(hp_ok_c and hp_c), f(hp_ok_l and hp_l), st_q, quality_of(st2)))
end

-- 9. Cost of hundreds of live stickers: 500 biters, 600 ticks with and
-- without stickers, os.clock() sampled at the window edges from the
-- per-tick handler; the sticker is kept alive by ttl refreshes every 30
-- ticks (what the real mod does on every hit).
local function item9()
  local N = 500
  local center = find_clear_center({x = 1300, y = 0}, 75)
  local units = {}
  local cols = 25
  for i = 0, N - 1 do
    local col = i % cols
    local row = math.floor(i / cols)
    local u = place_unit("small-biter", {x = center.x + col * 4, y = center.y + row * 4})
    if u then units[#units + 1] = u end
  end
  local okc, t0 = pcall(function() return os.clock() end)
  if not okc then
    result(9, "UNKNOWN", "os.clock unavailable (" .. tostring(t0) .. "); placed " .. #units .. " units")
    return
  end
  wait(600) -- window A: plain units
  local okc1, t1 = pcall(function() return os.clock() end)
  local stickers = {}
  local attach_fail = 0
  for _, u in ipairs(units) do
    local st = attach_sticker(u, SLOW_50)
    if st then stickers[#stickers + 1] = st else attach_fail = attach_fail + 1 end
  end
  local okc2, t2 = pcall(function() return os.clock() end)
  for i = 1, 600 do -- window B: every unit carries a sticker
    wait(1)
    if i % 30 == 0 then refresh(stickers) end
  end
  local okc3, t3 = pcall(function() return os.clock() end)
  if not (okc1 and okc2 and okc3) then
    result(9, "UNKNOWN", "os.clock failed mid-run; placed " .. #units .. ", attached " .. #stickers)
    return
  end
  local msA = (t1 - t0) / 600 * 1000
  local msB = (t3 - t2) / 600 * 1000
  result(9, "PASS", string.format("%d units; %.3f ms/tick plain -> %.3f ms/tick with %d stickers (+%.3f; attach fails %d)",
    #units, msA, msB, #stickers, msB - msA, attach_fail))
end

-- main ------------------------------------------------------------------------

local function main_body()
  surface = pick_surface()
  if not surface then
    result(0, "FAIL", "no surface")
    return
  end
  local mods = {}
  for name, version in pairs(script.active_mods) do
    mods[#mods + 1] = name .. " " .. version
  end
  table.sort(mods)
  local flags = {}
  for flag in pairs(script.feature_flags) do flags[#flags + 1] = flag end
  table.sort(flags)
  info("env mods=[" .. table.concat(mods, ", ") .. "] feature_flags=[" .. table.concat(flags, ",") .. "] surface=" .. surface.name)
  local items = {
    {1, item1}, {2, item2}, {3, item3}, {4, item4}, {5, item5},
    {6, item6}, {7, item7}, {8, item8}, {9, item9},
  }
  for _, it in ipairs(items) do
    local ok, err = pcall(it[2])
    if not ok then
      result(it[1], "UNKNOWN", "error: " .. tostring(err))
    end
  end
  info("all items done at tick " .. game.tick .. "; stickers created: " .. created_stickers)
end

script.on_init(function()
  SA = script.active_mods["space-age"] ~= nil
  QUALITY = script.active_mods["quality"] ~= nil
  our_units = {}
  created_stickers = 0
  thread = coroutine.create(main_body)
end)

script.on_event(defines.events.on_tick, function()
  if not thread then return end
  local ok, err = coroutine.resume(thread)
  if not ok then
    result(0, "FAIL", "coroutine error: " .. tostring(err))
    script.finish_test(true)
    thread = nil
    return
  end
  if coroutine.status(thread) == "dead" then
    script.finish_test(true)
    thread = nil
  end
end)
