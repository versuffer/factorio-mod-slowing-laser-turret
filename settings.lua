-- Slowing Laser Turret — mod settings.
-- The damage share (GLOSSARY: damage share): the slowing laser turret's damage as a percentage of
-- the regular laser's damage. A startup setting (spec 5.4): changing it restarts the game.

data:extend
{
  {
    type = "double-setting",
    name = "slowing-laser-turret-damage-share",
    setting_type = "startup",
    default_value = 10,
    minimum_value = 0,
    maximum_value = 100
  }
}
