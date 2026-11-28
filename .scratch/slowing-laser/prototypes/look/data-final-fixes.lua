-- PROTOTYPE look, second round: two variants of the slowing laser next to the vanilla one.
--   a "winter": the head's gold accents turned grey-blue, its metal cooled a little.
--   b "vivid":  the head's gold accents turned saturated sky blue.
-- Both fire a beam that is the vanilla beam recoloured sky blue (same brightness and volume).
--
-- The colours come from recoloured copies of the vanilla sprites in graphics/ (made by a
-- script from the game's own files: hue shifted, shading untouched). Tinting alone could not
-- do it: a tint only darkens, so the gold accents went olive and the beam went thin and pale.
--
-- Runs in data-final-fixes so the copies are made AFTER Space Age's data-updates edits
-- to the laser turret (e.g. heating_energy). Vanilla prototypes are never modified.

local PREFIX = "slowing-laser-proto-look"
local MOD = "__" .. PREFIX .. "__"

local VARIANTS =
{
  {
    suffix = "a",
    label = "2 A winter: grey-blue head",
    head = MOD .. "/graphics/turret/head-winter-",
    icon = MOD .. "/graphics/icons/icon-winter.png",
  },
  {
    suffix = "b",
    label = "3 B vivid: sky-blue head",
    head = MOD .. "/graphics/turret/head-vivid-",
    icon = MOD .. "/graphics/icons/icon-vivid.png",
  }
}

local BEAM_BODY = MOD .. "/graphics/beam/slowing-beam-body.png"
local BEAM_END = MOD .. "/graphics/beam/slowing-beam-end.png"
local GROUND_GLOW = { 0.1, 0.35, 0.7 } -- replaces the vanilla red {0.5, 0.05, 0.05}

local function has_flag(layer, flag)
  for _, f in ipairs(layer.flags or {}) do
    if f == flag then return true end
  end
  return false
end

-- Point the head's own sprite sheets (not shadows) at the recoloured copies, and drop the
-- mask layers: a mask layer with `apply_runtime_tint` is painted in the force's colour, which
-- laid the player force's yellowish colour over the recoloured shell.
local function retarget(animation, variant)
  local layers = animation.layers
  if layers == nil then
    layers = { animation }
  end
  local kept = {}
  for _, layer in ipairs(layers) do
    if has_flag(layer, "mask") then
      -- dropped
    else
      if not layer.draw_as_shadow and type(layer.filename) == "string" then
        local f = layer.filename
        if string.find(f, "laser-turret-shooting-light.png", 1, true) then
          layer.filename = variant.head .. "shooting-light.png"
        elseif string.find(f, "laser-turret-shooting.png", 1, true) then
          layer.filename = variant.head .. "shooting.png"
        elseif string.find(f, "laser-turret-raising.png", 1, true) then
          layer.filename = variant.head .. "raising.png"
        end
      end
      kept[#kept + 1] = layer
    end
  end
  if animation.layers ~= nil then
    animation.layers = kept
  end
end

local function retarget_beam(table_)
  for key, value in pairs(table_) do
    if key == "filename" and type(value) == "string" then
      if string.find(value, "laser-body.png", 1, true) then
        table_.filename = BEAM_BODY
      elseif string.find(value, "laser-end.png", 1, true) then
        table_.filename = BEAM_END
      elseif string.find(value, "laser-ground-light", 1, true) then
        table_.tint = GROUND_GLOW
      end
    elseif type(value) == "table" then
      retarget_beam(value)
    end
  end
end

local vanilla_turret = data.raw["electric-turret"]["laser-turret"]
local vanilla_recipe = data.raw["recipe"]["laser-turret"]
local vanilla_beam = data.raw["beam"]["laser-beam"]

for _, variant in ipairs(VARIANTS) do
  local turret_name = PREFIX .. "-turret-" .. variant.suffix
  local item_name = PREFIX .. "-item-" .. variant.suffix
  local beam_name = PREFIX .. "-beam-" .. variant.suffix

  local beam = util.table.deepcopy(vanilla_beam)
  beam.name = beam_name
  retarget_beam(beam.graphics_set)
  -- The hit hook and the 10% damage share (vanilla beam damage 10 x turret modifier 2 = 20; 1 x 2 = 2).
  beam.action.action_delivery.target_effects =
  {
    { type = "script", effect_id = PREFIX .. "-hit" },
    { type = "damage", damage = { amount = 1, type = "laser" } }
  }

  local turret = util.table.deepcopy(vanilla_turret)
  turret.name = turret_name
  turret.icon = nil
  turret.icons = { { icon = variant.icon, icon_size = 64 } }
  turret.minable.result = item_name
  turret.fast_replaceable_group = turret_name
  for _, field in ipairs({ "folded_animation", "preparing_animation", "prepared_animation", "folding_animation", "energy_glow_animation" }) do
    if turret[field] then retarget(turret[field], variant) end
  end
  turret.attack_parameters.ammo_type.action.action_delivery.beam = beam_name

  local item =
  {
    type = "item",
    name = item_name,
    icons = { { icon = variant.icon, icon_size = 64 } },
    subgroup = "turret",
    order = "b[turret]-z[proto-" .. variant.suffix .. "]",
    place_result = turret_name,
    stack_size = 50,
  }

  -- Same ingredients and category as the vanilla laser turret, craftable from the start.
  local recipe = util.table.deepcopy(vanilla_recipe)
  recipe.name = PREFIX .. "-recipe-" .. variant.suffix
  recipe.enabled = true
  recipe.results = { { type = "item", name = item_name, amount = 1 } }

  data:extend({ beam, turret, item, recipe })
end

-- Indicator sticker: the vanilla slowdown-sticker animation (near-white sprite, tint
-- gives the colour), sky blue, 2 s duration, 50% slow.
data:extend(
{
  {
    type = "sticker",
    name = PREFIX .. "-sticker",
    hidden = true,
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
    },
    duration_in_ticks = 120,
    target_movement_modifier = 0.5
  }
})

-- Diagnostic for the load test: which picture files does the winter turret point at?
do
  local files = {}
  local function walk(table_)
    for key, value in pairs(table_) do
      if key == "filename" and type(value) == "string" then
        files[#files + 1] = value
      elseif type(value) == "table" then
        walk(value)
      end
    end
  end
  walk(data.raw["electric-turret"][PREFIX .. "-turret-a"])
  table.sort(files)
  for _, file in ipairs(files) do
    log("LOOKFILE|" .. file)
  end
end
