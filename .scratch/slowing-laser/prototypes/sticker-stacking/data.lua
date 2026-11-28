-- Throwaway sticker prototypes for ticket 09 (sticker stacking measurement).
-- 19 slow levels (5% steps, 0.95..0.05 modifiers) plus two differently named
-- 50% stickers for the combination test. All share the vanilla
-- slowdown-sticker sprite with a sky-blue tint as the indicator. No damage;
-- the mod defines no items and no entities.

local sky_blue = {0.529, 0.807, 0.922, 0.694} -- #87CEEB, alpha as vanilla slowdown-sticker

local function animation()
  return {
    filename = "__base__/graphics/entity/slowdown-sticker/slowdown-sticker.png",
    line_length = 5,
    width = 42,
    height = 48,
    frame_count = 50,
    animation_speed = 0.5,
    tint = sky_blue,
    shift = util.by_pixel(2, -0.5),
    scale = 0.5,
  }
end

local function sticker(name, modifier)
  return {
    type = "sticker",
    name = name,
    animation = animation(),
    duration_in_ticks = 60,
    target_movement_modifier = modifier,
  }
end

local stickers = {}
for percent = 5, 95, 5 do
  table.insert(stickers, sticker(string.format("slowing-laser-proto-slow-%02d", percent), 1 - percent / 100))
end
table.insert(stickers, sticker("slowing-laser-proto-combo-a", 0.5))
table.insert(stickers, sticker("slowing-laser-proto-combo-b", 0.5))
data:extend(stickers)
