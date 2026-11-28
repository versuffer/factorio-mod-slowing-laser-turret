-- Throwaway load test for the look prototype: the game loads the mod's data stage and
-- runs its on_init (the display), then this scenario reports what was built, watches the
-- indicator appear and disappear with turret 3's fire/pause cycle, and exits.

local function count(names)
  return #game.surfaces[1].find_entities_filtered { name = names }
end

local function report(tag)
  local surface = game.surfaces[1]
  local turrets = count({ "laser-turret", "slowing-laser-proto-look-turret-a", "slowing-laser-proto-look-turret-b" })
  local biters = #surface.find_entities_filtered { name = "big-biter" }
  local stickers = count({ "slowing-laser-proto-look-sticker" })
  local beams = #surface.find_entities_filtered { type = "beam" }
  log(string.format("LOOK|%s|turrets=%d/3|big biters=%d/3|indicator stickers=%d|beams=%d",
    tag, turrets, biters, stickers, beams))
end

-- Turret 3 fires during seconds 0-9 of every 15 and pauses during 10-14.
script.on_event(defines.events.on_tick, function(ev)
  local t = ev.tick
  if t == 420 then report("second 7: all three firing") end            -- expect 2 stickers
  if t == 660 then report("second 11: turret 3 paused for 1 s") end    -- expect 1 sticker
  if t == 840 then report("second 14: turret 3 still paused") end      -- expect 1 sticker
  if t == 1140 then report("second 19: turret 3 firing again") end     -- expect 2 stickers
  if t == 1200 then script.finish_test(true) end
end)
