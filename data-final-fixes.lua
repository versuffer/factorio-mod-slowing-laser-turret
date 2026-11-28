-- Slowing Laser Turret — data-final-fixes: the turret and the beam.
-- This file always runs last, in particular after Space Age's data-updates edits to the vanilla
-- laser turret (it adds heating_energy, space-age/base-data-updates.lua:128), so the copies carry
-- them (spec 5.1). Vanilla prototypes are never modified: the mod points its own copies at
-- recoloured copies of the vanilla sprites (spec 7; the pictures are made by tools/recolor.py).
-- Structure carried over from prototypes/look (ticket 11), which the user approved in game.

local NAME = "slowing-laser-turret"
local MOD = "__" .. NAME .. "__"

local BEAM_BODY = MOD .. "/graphics/beam/beam-body.png"
local BEAM_END = MOD .. "/graphics/beam/beam-end.png"
local GROUND_GLOW = { 0.1, 0.35, 0.7 } -- replaces the vanilla red {0.5, 0.05, 0.05} (spec 7)

-- The damage share (a startup setting, 0–100, default 10; spec 5.4). The vanilla beam deals 10
-- damage per delivery and the turret's damage_modifier is 2, so a 100% share is the regular 20
-- damage per shot and the default 10% is 1×2 = 2. At 0% the damage effect is dropped and the
-- laser still slows: applying the slow never depends on the damage dealt (spec 5.4, measured).
local share = settings.startup["slowing-laser-turret-damage-share"].value
local beam_damage = 10 * share / 100

-- The turret's range as a multiple of the regular laser's (spec 5.6).
local RANGE_FACTOR = 1.5

local function has_flag(layer, flag)
  for _, f in ipairs(layer.flags or {}) do
    if f == flag then return true end
  end
  return false
end

-- Point the head's own sprite sheets (not shadows) at the recoloured copies, and drop the mask
-- layers: a mask layer with apply_runtime_tint is painted in the force's colour, which covered
-- the recoloured shell (spec 7, the user's diagnosis). The folded head uses the same sheet as
-- the raising animation (laser-turret-raising.png), so every head state is recoloured.
local function retarget(animation)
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
          layer.filename = MOD .. "/graphics/turret/head-shooting-light.png"
        elseif string.find(f, "laser-turret-shooting.png", 1, true) then
          layer.filename = MOD .. "/graphics/turret/head-shooting.png"
        elseif string.find(f, "laser-turret-raising.png", 1, true) then
          layer.filename = MOD .. "/graphics/turret/head-raising.png"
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

----------------------------------------------------------------------------------------------------
-- The beam: the mod's own copy of the vanilla laser-beam (the vanilla beam is shared with other
-- equipment and must not be edited; spec 8), with the recoloured sprites and the hit hook.
----------------------------------------------------------------------------------------------------

local beam = util.table.deepcopy(data.raw["beam"]["laser-beam"])
beam.name = NAME .. "-beam"
retarget_beam(beam.graphics_set)

-- The effect order is carried over from the prototypes: the script effect first, the damage
-- second (spec 11.8).
local effects = { { type = "script", effect_id = NAME .. "-hit" } }
if beam_damage > 0 then
  effects[#effects + 1] = { type = "damage", damage = { amount = beam_damage, type = "laser" } }
end
beam.action.action_delivery.target_effects = effects

----------------------------------------------------------------------------------------------------
-- The turret: a copy of the vanilla laser turret with its own beam, item, pictures and range.
----------------------------------------------------------------------------------------------------

local turret = util.table.deepcopy(data.raw["electric-turret"]["laser-turret"])
turret.name = NAME
turret.icon = nil
turret.icons = { { icon = MOD .. "/graphics/icons/icon.png", icon_size = 64 } }
turret.minable.result = NAME
turret.fast_replaceable_group = NAME
for _, field in ipairs({ "folded_animation", "preparing_animation", "prepared_animation", "folding_animation", "energy_glow_animation" }) do
  if turret[field] then retarget(turret[field]) end
end
turret.attack_parameters.ammo_type.action.action_delivery.beam = beam.name

-- Range: 1.5 times the regular laser's, taken from the copy at load time rather than fixed, so the
-- turret keeps the ratio whatever another mod does to the regular laser (spec 5.6). The beam's own
-- max length is scaled by the same factor: in vanilla it equals the range, and a beam is not
-- drawn past it.
turret.attack_parameters.range = math.floor(turret.attack_parameters.range * RANGE_FACTOR + 0.5)
local delivery = turret.attack_parameters.ammo_type.action.action_delivery
if delivery.max_length then
  delivery.max_length = math.floor(delivery.max_length * RANGE_FACTOR + 0.5)
end

-- Cannot be built on a space platform (spec 5.7); the field is only legal behind the
-- space_travel feature flag (research/platform-ban.md), and without Space Age there are no
-- platforms, so nothing needs forbidding.
if feature_flags["space_travel"] then
  turret.surface_conditions = { { property = "gravity", min = 1 } }
end

data:extend({ beam, turret })
