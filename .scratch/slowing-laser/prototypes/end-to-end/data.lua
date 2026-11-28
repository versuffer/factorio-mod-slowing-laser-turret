-- Throwaway prototype (ticket 10): one slowing laser in miniature.
-- Stickers in 1% steps, a beam with the hit hook, two turret copies (damage share 0% and 10%)
-- and free power for the headless run.

local anim = util.table.deepcopy(data.raw["sticker"]["slowdown-sticker"].animation)
anim.tint = { 0.55, 0.8, 1.0, 0.694 }

local all = {}
for pct = 1, 95 do
  all[#all + 1] =
  {
    type = "sticker",
    name = string.format("e2e-slow-%02d", pct),
    hidden = true,
    duration_in_ticks = 60,
    target_movement_modifier = 1 - pct / 100,
    animation = util.table.deepcopy(anim)
  }
end

-- The hook sits in the beam's own action; the damage effect is dropped for the 0% turret.
local function beam(name, damage)
  local b = util.table.deepcopy(data.raw["beam"]["laser-beam"])
  b.name = name
  local effects = { { type = "script", effect_id = "e2e-hit" } }
  if damage > 0 then
    effects[#effects + 1] = { type = "damage", damage = { amount = damage, type = "laser" } }
  end
  b.action.action_delivery.target_effects = effects
  return b
end

local function turret(name, beam_name)
  local t = util.table.deepcopy(data.raw["electric-turret"]["laser-turret"])
  t.name = name
  t.flags = { "placeable-player", "placeable-enemy", "player-creation" }
  t.hidden = true
  t.minable = nil
  t.fast_replaceable_group = nil
  t.attack_parameters.ammo_type.action.action_delivery.beam = beam_name
  return t
end

local power = util.table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
power.name = "e2e-power"
power.flags = { "placeable-neutral", "player-creation" }
power.hidden = true
power.minable = nil

all[#all + 1] = beam("e2e-beam-0", 0)
all[#all + 1] = beam("e2e-beam-2", 1) -- vanilla beam damage 10 x turret modifier 2 = 20; 1 x 2 = 2 is the 10% share
all[#all + 1] = turret("e2e-turret-0", "e2e-beam-0")
all[#all + 1] = turret("e2e-turret-10", "e2e-beam-2")
all[#all + 1] = power

-- A target that stands still, for an exact damage-per-shot measurement.
local target = util.table.deepcopy(data.raw["unit"]["medium-biter"])
target.name = "e2e-target"
target.max_health = 10000000
target.movement_speed = 0
all[#all + 1] = target

data:extend(all)
