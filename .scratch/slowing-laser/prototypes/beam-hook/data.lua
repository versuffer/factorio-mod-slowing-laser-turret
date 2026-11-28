-- Throwaway prototype for ticket 16 (what does a beam-delivered script effect report).
-- Three hidden test turrets, each a deepcopy of the vanilla laser turret with its own beam:
--   A: the beam's action carries a "script" trigger effect beside the damage (normal delivery).
--   B: the same, but the beam's damage amount is 0.
--   C: the "script" effect sits in the turret's own action beside the beam delivery,
--      the way the Tesla turret does it (space-age/prototypes/entity/turrets.lua:718-773).
-- Plus a test power interface (free electricity for the headless run) and a test unit
-- with 100% laser resistance for the run without Space Age.

local EFFECT_PREFIX = "slpl-proto-hit-"

-- Script effect first: vanilla puts the chain effect before the damage "in case the
-- beam kills the target" (space-age/prototypes/entity/turrets.lua:739), so the script
-- effect must also fire on a killing shot.
local function beam_effects(effect_id, amount)
  return
  {
    { type = "script", effect_id = effect_id },
    { type = "damage", damage = { amount = amount, type = "laser" } }
  }
end

-- Never share the vanilla beam; every turret gets its own deepcopy.
local function make_beam(name, effects)
  local beam = util.table.deepcopy(data.raw["beam"]["laser-beam"])
  beam.name = name
  if effects then
    beam.action.target_effects = effects
  end
  return beam
end

local function make_turret(name, beam_name)
  local turret = util.table.deepcopy(data.raw["electric-turret"]["laser-turret"])
  turret.name = name
  turret.flags = { "placeable-player", "placeable-enemy", "player-creation" }
  turret.hidden = true -- `hidden` is a property in 2.1, not a flag
  turret.minable = nil
  turret.fast_replaceable_group = nil
  turret.max_health = 1000000 -- the test targets must not end a case by killing the turret
  turret.attack_parameters.ammo_type.action.action_delivery.beam = beam_name
  return turret
end

data:extend
{
  make_beam("slpl-proto-beam-a", beam_effects(EFFECT_PREFIX .. "a", 10)),
  make_beam("slpl-proto-beam-b", beam_effects(EFFECT_PREFIX .. "b", 0)),
  make_beam("slpl-proto-beam-c", nil), -- vanilla action (damage only); C's script effect goes in the turret
  make_turret("slpl-proto-turret-a", "slpl-proto-beam-a"),
  make_turret("slpl-proto-turret-b", "slpl-proto-beam-b")
}

-- C: the turret's ammo action becomes a direct/instant delivery whose target_effects are
-- the script effect and a nested beam delivery, following the Tesla turret's structure.
local turret_c = make_turret("slpl-proto-turret-c", "slpl-proto-beam-c")
turret_c.attack_parameters.ammo_type.action =
{
  type = "direct",
  action_delivery =
  {
    type = "instant",
    target_effects =
    {
      { type = "script", effect_id = EFFECT_PREFIX .. "c" },
      {
        type = "nested-result",
        action =
        {
          type = "direct",
          action_delivery =
          {
            type = "beam",
            beam = "slpl-proto-beam-c",
            max_length = 24,
            duration = 40,
            source_offset = { 0, -1.31439 }
          }
        }
      }
    }
  }
}
data:extend { turret_c }

-- 100% laser resistance for the run without Space Age; with Space Age the scenario
-- uses a small demolisher (segmented-unit, laser resistance 100) instead. Copied from
-- the small biter so every field stays valid; pinned in place with movement_speed = 0.
local resist = util.table.deepcopy(data.raw["unit"]["small-biter"])
resist.name = "slpl-proto-resist-unit"
resist.max_health = 10000
resist.movement_speed = 0
resist.resistances = { { type = "laser", percent = 100 } }

-- Free power for the headless test: a copy of the vanilla electric-energy-interface
-- (base/prototypes/entity/entities.lua:8943). The turrets keep their vanilla electric
-- energy source; ElectricTurretPrototype requires ElectricEnergySource, so void energy
-- is not an option.
local power = util.table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
power.name = "slpl-proto-power"
power.flags = { "placeable-neutral", "player-creation" }
power.hidden = true -- `hidden` is a property in 2.1, not a flag
power.minable = nil

data:extend { resist, power }
