-- Slowing Laser Turret — data stage.
-- Everything that does not depend on Space Age's edits to the vanilla laser turret: the slow
-- stickers, the item, the recipe and the technology. The turret and the beam are copied in
-- data-final-fixes.lua, which always runs after Space Age's data-updates (spec 5.1).

local NAME = "slowing-laser-turret"
local LIFETIME = 60 -- ticks a laser's contribution lives after its last hit (spec 5.2)
local CAP = 90 -- slow cap in percent; the applied slow never exceeds it (spec 5.2)

local item_sounds = require("__base__.prototypes.item_sounds")

-- The item's description carries the base slow power: 187.5 x the slow coefficient setting, as
-- text. Description text is fixed at load, so it cannot carry the research bonus — the placed
-- turret's tooltip shows the live slow power (control.lua, tooltip_text). Same number format.
local slow_setting = settings.startup["slowing-laser-turret-slow-coefficient"]
local slow_power = 187.5 * (slow_setting and slow_setting.value or 1)
local slow_text = string.format("%.2f", slow_power)
slow_text = slow_text:gsub("0+$", "")
slow_text = slow_text:gsub("%.$", "")

----------------------------------------------------------------------------------------------------
-- Slow stickers: one hidden sticker per percent of slow, 1% steps (spec 11.2; behaviour carried
-- over from prototypes/end-to-end). The engine does not add two stickers of one type, so the mod
-- swaps in a stronger sticker instead of stacking (spec 5.2). The animation is the vanilla
-- slowdown-sticker sprite tinted sky blue (spec 7): the sprite is near-white, so the tint alone
-- gives it the colour.
----------------------------------------------------------------------------------------------------

local stickers = {}
for pct = 1, CAP do
  stickers[#stickers + 1] =
  {
    type = "sticker",
    name = string.format("%s-slow-%02d", NAME, pct),
    hidden = true,
    duration_in_ticks = LIFETIME,
    target_movement_modifier = 1 - pct / 100,
    animation =
    {
      filename = "__base__/graphics/entity/slowdown-sticker/slowdown-sticker.png",
      line_length = 5,
      width = 42,
      height = 48,
      frame_count = 50,
      animation_speed = 0.5,
      tint = { 0.55, 0.8, 1.0, 0.694 },
      shift = util.by_pixel(2, -0.5),
      scale = 0.5
    }
  }
end
data:extend(stickers)

----------------------------------------------------------------------------------------------------
-- Item, recipe, technology — everything as the regular laser's (spec 5.5, 5.6).
----------------------------------------------------------------------------------------------------

data:extend
{
  {
    type = "item",
    name = NAME,
    icons = { { icon = "__" .. NAME .. "__/graphics/icons/icon.png", icon_size = 64 } },
    localised_description = { "item-description." .. NAME, slow_text },
    subgroup = "turret",
    order = "b[turret]-bb[slowing-laser-turret]", -- right after the regular laser (b), before the flamethrower (c)
    inventory_move_sound = item_sounds.turret_inventory_move,
    pick_sound = item_sounds.turret_inventory_pickup,
    drop_sound = item_sounds.turret_inventory_move,
    place_result = NAME,
    stack_size = 50,
    weight = 40 * kg
  },
  {
    type = "recipe",
    name = NAME,
    enabled = false, -- unlocked by the technology below, like the vanilla laser turret
    energy_required = 20,
    ingredients =
    {
      { type = "item", name = "steel-plate", amount = 20 },
      { type = "item", name = "electronic-circuit", amount = 20 },
      { type = "item", name = "battery", amount = 12 }
    },
    results = { { type = "item", name = NAME, amount = 1 } }
  },
  {
    type = "technology",
    name = NAME,
    icons = { { icon = "__" .. NAME .. "__/graphics/technology/technology.png", icon_size = 256 } },
    effects = { { type = "unlock-recipe", recipe = NAME } },
    prerequisites = { "laser-turret" },
    unit =
    {
      count = 500,
      ingredients =
      {
        { "automation-science-pack", 1 },
        { "logistic-science-pack", 1 },
        { "military-science-pack", 1 },
        { "chemical-science-pack", 1 }
      },
      time = 30
    }
  }
}
