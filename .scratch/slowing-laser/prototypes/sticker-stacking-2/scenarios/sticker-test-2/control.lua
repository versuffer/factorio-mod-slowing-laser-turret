-- Throwaway scenario (ticket 09): measures how stickers slow units.
-- One job at a time: each job walks one unit north for 240 ticks and reports its speed
-- (tiles per tick) in three windows, plus what stickers it carries at four moments.

local SA = false
local QUALITY = false
local LEN = 240

local jobs = {}
local ji, cur = 0, nil

local function out(s)
  log("S2|" .. s)
  pcall(function() game.print(s) end)
end

local function add(job)
  jobs[#jobs + 1] = job
end

local function desc(e)
  if e == nil then return "nil" end
  local ok, s = pcall(function() return e.name .. "/" .. e.type end)
  if ok and s ~= nil then return s end
  return "<invalid>"
end

local function stickers_of(u)
  local names = {}
  pcall(function()
    for _, s in ipairs(u.stickers) do
      names[#names + 1] = s.name .. "@" .. tostring(s.time_to_live) .. "/" .. tostring(s.quality)
    end
  end)
  if #names == 0 then return "-" end
  return table.concat(names, ",")
end

local function attach(name, u)
  local ok, res = pcall(function()
    return u.surface.create_entity { name = name, position = u.position, target = u, cause = u }
  end)
  if not ok then return "ERR:" .. tostring(res) end
  if res == nil then return "nil" end
  local ttl, q = "?", "?"
  pcall(function() ttl = tostring(res.time_to_live) end)
  pcall(function() q = tostring(res.quality) end)
  return "ok(ttl=" .. ttl .. ",q=" .. q .. ")"
end

local function window(ys, a, b)
  return (ys[b] - ys[a]) / (b - a)
end

local function start_job()
  ji = ji + 1
  if ji > #jobs then
    out("DONE|jobs=" .. tostring(#jobs))
    script.finish_test(true)
    return
  end
  local j = jobs[ji]
  local ok, err = pcall(function()
    if j.special == "demolisher" then
      local head = surface.create_entity { name = "small-demolisher", position = { 0, 0 }, force = "enemy" }
      if head == nil then
        out("RES|" .. j.id .. "|small-demolisher not created")
      else
        out("RES|" .. j.id .. "|created " .. desc(head) .. "|attach=" .. attach("s2-slow-a50", head)
          .. "|stickers=" .. stickers_of(head))
      end
      cur = { job = j, ys = {}, t0 = game.tick, unit = head, head = head }
      return
    end
    if j.special == "cost" then
      local clock = (os and os.clock) or nil
      local t0 = clock and clock() or 0
      local units, failed = {}, 0
      for i = 1, 300 do
        local u = surface.create_entity
        {
          name = "medium-biter",
          position = { 30 + (i % 15), -8 + math.floor(i / 15) },
          force = "enemy"
        }
        if u then
          units[#units + 1] = u
          if attach("s2-slow-50", u):sub(1, 2) ~= "ok" then failed = failed + 1 end
        end
      end
      cur = { job = j, ys = {}, t0 = game.tick, unit = units[1], units = units, clock0 = t0, has_clock = clock ~= nil }
      out("RES|" .. j.id .. "|created " .. tostring(#units) .. " biters with stickers; attach failures=" .. failed
        .. "; os.clock=" .. tostring(clock ~= nil) .. "; attach+create seconds=" .. tostring(clock and (clock() - t0) or "?"))
      return
    end
    local x0 = -8 + (ji % 8) * 8 -- every job walks down its own lane
    local u = surface.create_entity { name = j.kind, position = { x0, 0 }, force = "enemy", quality = j.quality }
    if u == nil then
      out("RES|" .. j.id .. "|" .. j.kind .. " not created")
      return
    end
    cur = { job = j, ys = { [0] = 0 }, acc = { [0] = 0 }, last = u.position, t0 = game.tick, unit = u }
    local att = "-"
    if j.stickers then
      att = ""
      for _, s in ipairs(j.stickers) do att = att .. attach(s, u) .. " " end
    end
    cur.attach_result = att
    if j.speed_factor then
      pcall(function() u.speed = u.speed * j.speed_factor end)
    end
    local cmd_ok, cmd_err = pcall(function()
      u.commandable.set_command
      {
        type = defines.command.go_to_location,
        destination = { x0, 100 },
        distraction = defines.distraction.none
      }
    end)
    if not cmd_ok then out("NOTE|" .. j.id .. "|command error: " .. tostring(cmd_err)) end
  end)
  if not ok then
    out("RES|" .. j.id .. "|ERROR " .. tostring(err))
    cur = nil
    start_job()
  end
end

local function finish_job()
  local j, ys = cur.job, cur.ys
  if j.special == "cost" then
    local alive, with_sticker = 0, 0
    for _, u in ipairs(cur.units) do
      if u.valid then
        alive = alive + 1
        pcall(function() if #u.stickers > 0 then with_sticker = with_sticker + 1 end end)
      end
    end
    local secs = "?"
    if cur.has_clock then secs = tostring(os.clock() - cur.clock0) end
    out(string.format("RES|%s|ticks=%d|alive=%d|with sticker=%d|seconds=%s", j.id, LEN, alive, with_sticker, secs))
  elseif j.special == "demolisher" then
    pcall(function() cur.head.destroy() end)
  else
    local maxhp = "?"
    pcall(function() maxhp = tostring(cur.unit.prototype.get_max_health(cur.unit.quality)) end)
    out(string.format("RES|%s|%s|q=%s|y20-50=%.4f|y80-110=%.4f|d20-50=%.4f|d80-110=%.4f|d200-230=%.4f|dend=%.4f|maxhp=%s|attach=%s|stickers@1=%s|@30=%s|@61=%s|@120=%s",
      j.id, j.kind, tostring(cur.unit.quality):gsub("^%[LuaQualityPrototype: ", ""):gsub(" %(quality%)%]$", ""), window(ys, 20, 50), window(ys, 80, 110),
      window(cur.acc, 20, 50), window(cur.acc, 80, 110), window(cur.acc, 200, 230),
      window(cur.acc, (j.len or LEN) - 120, (j.len or LEN) - 90),
      maxhp, cur.attach_result or "-", cur.snap1 or "-", cur.snap30 or "-", cur.snap61 or "-", cur.snap120 or "-"))
    pcall(function() cur.unit.destroy() end)
  end
  for _, u in ipairs(cur.units or {}) do pcall(function() u.destroy() end) end
  cur = nil
end

local function setup()
  SA = script.active_mods["space-age"] ~= nil
  QUALITY = script.active_mods["quality"] ~= nil
  surface = game.surfaces[1]
  local area = { { -24, -24 }, { 72, 128 } }
  surface.request_to_generate_chunks({ 24, 52 }, 50)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -10, 60 do
    for y = -10, 110 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  for _, e in ipairs(surface.find_entities_filtered { area = area }) do
    if e.type ~= "character" then pcall(function() e.destroy() end) end
  end
  pcall(function() game.map_settings.enemy_expansion.enabled = false end)
  pcall(function() game.map_settings.enemy_evolution.enabled = false end)
  pcall(function() game.forces["enemy"].kill_all_units() end)
  pcall(function()
    game.player.teleport({ -400, -400 })
    game.player.character.destructible = false
  end)
  out("INIT|sa=" .. tostring(SA) .. " quality=" .. tostring(QUALITY) .. " os=" .. type(os) .. " os.clock=" .. tostring(os ~= nil and os.clock ~= nil))

  add { id = "01-small-base", kind = "small-biter" }
  add { id = "02-small-95", kind = "small-biter", stickers = { "s2-slow-95" } }
  add { id = "03-medium-base", kind = "medium-biter" }
  add { id = "04-medium-50", kind = "medium-biter", stickers = { "s2-slow-a50" } }
  add { id = "05-medium-50plus50", kind = "medium-biter", stickers = { "s2-slow-a50", "s2-slow-b50" } }
  add { id = "06-medium-50twice", kind = "medium-biter", stickers = { "s2-slow-a50", "s2-slow-a50" } }
  add { id = "07-medium-95", kind = "medium-biter", stickers = { "s2-slow-95" } }
  add { id = "08-medium-50-refreshed", kind = "medium-biter", stickers = { "s2-slow-a50" }, refresh_until = 150 }
  add { id = "09-big-base", kind = "big-biter" }
  add { id = "10-big-10", kind = "big-biter", stickers = { "s2-slow-10" } }
  add { id = "11-behemoth-base", kind = "behemoth-biter" }
  add { id = "12-behemoth-05", kind = "behemoth-biter", stickers = { "s2-slow-05" } }
  add { id = "13-spitter-base", kind = "medium-spitter" }
  add { id = "14-spitter-50", kind = "medium-spitter", stickers = { "s2-slow-a50" } }
  add { id = "15-medium-speed-half", kind = "medium-biter", speed_factor = 0.5 }
  if QUALITY then
    add { id = "16-medium-legendary-base", kind = "medium-biter", quality = "legendary" }
    add { id = "17-medium-legendary-50", kind = "medium-biter", quality = "legendary", stickers = { "s2-slow-a50" } }
  end
  if SA then
    add { id = "18-wriggler-base", kind = "medium-wriggler-pentapod" }
    add { id = "19-wriggler-50-always", kind = "medium-wriggler-pentapod", stickers = { "s2-slow-a50" }, refresh_always = true }
    add { id = "20-strafer-base", kind = "medium-strafer-pentapod" }
    add { id = "21-strafer-50-always", kind = "medium-strafer-pentapod", stickers = { "s2-slow-a50" }, refresh_always = true }
    add { id = "22-stomper-base", kind = "medium-stomper-pentapod" }
    add { id = "23-stomper-50-always", kind = "medium-stomper-pentapod", stickers = { "s2-slow-a50" }, refresh_always = true }
    add { id = "24-demolisher-attach", special = "demolisher" }
  end
  -- Does a heavily slowed unit keep crawling? One medium biter per level, sticker kept alive for 900 ticks.
  for _, pct in ipairs({ 80, 85, 88, 90, 92, 94, 95 }) do
    add { id = string.format("30-medium-%d-always", pct), kind = "medium-biter",
      stickers = { string.format("s2-slow-%02d", pct) }, refresh_always = true, len = 1200, series = true }
  end
  add { id = "25-cost-300-stickers", special = "cost" }
  start_job()
end

script.on_init(setup)

script.on_event(defines.events.on_tick, function(ev)
  if cur == nil then return end
  local t = ev.tick - cur.t0
  local j = cur.job
  if j.special == "demolisher" then
    if t == 2 then
      out("RES|" .. j.id .. "|after 2 ticks stickers=" .. stickers_of(cur.head))
      finish_job()
      start_job()
    end
    return
  end
  if j.special == "cost" then
    if t >= LEN then
      finish_job()
      start_job()
    end
    return
  end
  local u = cur.unit
  if not u.valid then
    out("RES|" .. j.id .. "|unit invalid at tick " .. tostring(t))
    cur = nil
    start_job()
    return
  end
  cur.ys[t] = u.position.y
  local p = u.position
  cur.acc[t] = (cur.acc[t - 1] or 0) + math.sqrt((p.x - cur.last.x) ^ 2 + (p.y - cur.last.y) ^ 2)
  cur.last = p
  if (j.refresh_always or (j.refresh_until and t <= j.refresh_until)) and t % 30 == 0 then
    pcall(function()
      for _, s in ipairs(u.stickers or {}) do
        if s.name:sub(1, 8) == "s2-slow-" then s.time_to_live = 60 end
      end
    end)
  end
  if t == 1 then cur.snap1 = stickers_of(u)
  elseif t == 30 then cur.snap30 = stickers_of(u)
  elseif t == 61 then cur.snap61 = stickers_of(u)
  elseif t == 120 then cur.snap120 = stickers_of(u) end
  if j.series and t % 150 == 0 then
    out(string.format("BLK|%s|t%d-%d=%.4f|stickers=%s", j.id, t - 150, t, window(cur.acc, t - 150, t), stickers_of(u)))
  end
  if t >= (j.len or LEN) then
    finish_job()
    start_job()
  end
end)
