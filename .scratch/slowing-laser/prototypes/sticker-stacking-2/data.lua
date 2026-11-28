-- Throwaway prototype (ticket 09): the stickers the measurements need.
-- 19 slow stickers in 5% steps, plus two differently named 50% stickers for the
-- combination test. One shared indicator animation: the vanilla slowdown sticker, sky blue.

local anim = util.table.deepcopy(data.raw["sticker"]["slowdown-sticker"].animation)
anim.tint = { 0.55, 0.8, 1.0, 0.694 }

local stickers = {}
for pct = 1, 95 do
  stickers[#stickers + 1] =
  {
    type = "sticker",
    name = string.format("s2-slow-%02d", pct),
    hidden = true,
    duration_in_ticks = 60,
    target_movement_modifier = 1 - pct / 100,
    animation = util.table.deepcopy(anim)
  }
end
for _, suffix in ipairs({ "a50", "b50" }) do
  stickers[#stickers + 1] =
  {
    type = "sticker",
    name = "s2-slow-" .. suffix,
    hidden = true,
    duration_in_ticks = 60,
    target_movement_modifier = 0.5
  }
end

data:extend(stickers)
