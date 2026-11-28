-- Throwaway prototype (ticket 16): which hook fires once per shot of a beam turret?
-- Five hidden copies of the vanilla laser turret, each with its own beam copy:
--   a: script effect in the beam's action target_effects (damage 10)        -> target: plain
--   d: turret type "projectile", instant action [script, nested beam]       -> target: plain
--   e: create-sticker(marker, trigger_created_entity) in the beam's action   -> target: small demolisher (SA) / resist
--   f: the same marker effect, beam damage 0                                 -> target: plain
--   g: script effect in the beam's action (damage 10)                        -> target: 100% laser resist

local function beam(name, effects)
  local b = util.table.deepcopy(data.raw["beam"]["laser-beam"])
  b.name = name
  if effects then
    b.action.action_delivery.target_effects = effects
  end
  return b
end

local function script_fx(id)
  return { type = "script", effect_id = id }
end

local function dmg(n)
  return { type = "damage", damage = { amount = n, type = "laser" } }
end

local function marker()
  return { type = "create-sticker", sticker = "h2-marker", trigger_created_entity = true }
end

local function turret(name, beam_name)
  local t = util.table.deepcopy(data.raw["electric-turret"]["laser-turret"])
  t.name = name
  t.flags = { "placeable-player", "placeable-enemy", "player-creation" }
  t.hidden = true
  t.minable = nil
  t.fast_replaceable_group = nil
  t.max_health = 1000000
  t.attack_parameters.ammo_type.action.action_delivery.beam = beam_name
  return t
end

local turret_d = turret("h2-turret-d", "h2-beam-plain")
turret_d.attack_parameters.type = "projectile"
turret_d.attack_parameters.ammo_type.action =
{
  type = "direct",
  action_delivery =
  {
    type = "instant",
    target_effects =
    {
      script_fx("h2-hit-d"),
      {
        type = "nested-result",
        action =
        {
          type = "direct",
          action_delivery =
          {
            type = "beam",
            beam = "h2-beam-plain",
            max_length = 24,
            duration = 40,
            source_offset = { 0, -1.31439 }
          }
        }
      }
    }
  }
}

local function target(name, resist)
  local u = util.table.deepcopy(data.raw["unit"]["medium-biter"])
  u.name = name
  u.max_health = 1000000
  u.movement_speed = 0
  if resist then
    u.resistances = { { type = "laser", percent = 100 } }
  end
  return u
end

local power = util.table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
power.name = "h2-power"
power.flags = { "placeable-neutral", "player-creation" }
power.hidden = true
power.minable = nil

data:extend
{
  beam("h2-beam-plain"),
  beam("h2-beam-script", { script_fx("h2-hit"), dmg(10) }),
  beam("h2-beam-marker", { marker(), dmg(10) }),
  beam("h2-beam-marker0", { marker(), dmg(0) }),
  turret("h2-turret-a", "h2-beam-script"),
  turret_d,
  turret("h2-turret-e", "h2-beam-marker"),
  turret("h2-turret-f", "h2-beam-marker0"),
  turret("h2-turret-g", "h2-beam-script"),
  { type = "sticker", name = "h2-marker", flags = { "not-on-map" }, hidden = true, duration_in_ticks = 2 },
  target("h2-target", false),
  target("h2-target-resist", true),
  power
}
