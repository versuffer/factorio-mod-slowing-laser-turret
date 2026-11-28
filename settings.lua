-- Slowing Laser Turret — mod settings.
-- The damage share (GLOSSARY: damage share): the slowing laser turret's damage as a percentage of
-- the regular laser's damage. A startup setting (spec 5.4): changing it restarts the game.
--
-- The slow coefficient: a startup setting that scales the slow power (spec 5.2), default 1. It is
-- read at each hit; changing it restarts the game, like the damage share.

data:extend
{
  {
    type = "double-setting",
    name = "slowing-laser-turret-damage-share",
    setting_type = "startup",
    default_value = 10,
    minimum_value = 0,
    maximum_value = 100
  },
  {
    type = "double-setting",
    name = "slowing-laser-turret-slow-coefficient",
    setting_type = "startup",
    default_value = 1,
    minimum_value = 0.1,
    maximum_value = 10
  }
}
