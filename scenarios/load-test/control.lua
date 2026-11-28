-- Skeleton load test (handoff section 9, step 4): the mod must load and build its turret in
-- both Space Age states. Prints one SLTEST| line per check into the log; the test passes only
-- if every check holds. Run it with tests/run.sh (base = without Space Age, sa = with it).

local NAME = "slowing-laser-turret"
local failures = 0

local function check(ok, label, detail)
  log(string.format("SLTEST|%s|%s|%s", ok and "ok" or "FAIL", label, tostring(detail)))
  if not ok then failures = failures + 1 end
end

script.on_init(function()
  local sa = script.active_mods["space-age"] ~= nil
  local quality = script.active_mods["quality"] ~= nil
  log(string.format("SLTEST|env|space-age=%s|quality=%s", tostring(sa), tostring(quality)))

  -- Prototypes (2.1 serves them through prototypes.get_*_filtered; game.*_prototypes is gone).
  -- A data-stage load error would have stopped the game before this runs.
  local entities = prototypes.get_entity_filtered {}
  local items = prototypes.get_item_filtered {}
  local recipes = prototypes.get_recipe_filtered {}
  local techs = prototypes.get_technology_filtered {}

  local entity = entities[NAME]
  check(entity ~= nil, "entity exists")
  check(entities[NAME .. "-beam"] ~= nil, "beam exists")

  -- Slow stickers, one per percent up to the 90% cap.
  local stickers_ok = true
  for pct = 1, 90 do
    if entities[string.format("%s-slow-%02d", NAME, pct)] == nil then
      stickers_ok = false
      check(false, "sticker exists", string.format("%s-slow-%02d", NAME, pct))
      break
    end
  end
  check(stickers_ok, "all 90 slow stickers exist")

  if entity ~= nil then
    check(entity.type == "electric-turret", "entity type is electric-turret", entity.type)
    -- Range: 36 = the regular laser's 24 x 1.5 (spec 5.6). turret_range is a plain number in the
    -- runtime API (uint32 on turret prototypes); attack_parameters serves a table with range and
    -- the beam's ammo_type (its action is an array of trigger items).
    local ok, r = pcall(function() return entity.turret_range end)
    check(ok and math.abs(r - 36) < 0.01, "turret range is 36 (the regular laser's 24 x 1.5)",
      ok and tostring(r) or "read failed")
    local ap_ok, ap = pcall(function() return entity.attack_parameters end)
    if ap_ok and type(ap) == "table" then
      local max_length = "?"
      pcall(function()
        local actions = ap.ammo_type.action
        local first = type(actions) == "table" and (actions[1] or actions) or nil
        local del = type(first) == "table" and first.action_delivery or nil
        if type(del) == "table" then
          max_length = tostring(type(del[1]) == "table" and del[1].max_length or del.max_length)
        end
      end)
      log("SLTEST|note|attack range=" .. tostring(ap.range) .. "|max_length=" .. max_length)
      if type(ap.range) == "number" then
        check(math.abs(ap.range - 36) < 0.01, "attack_parameters range is 36", tostring(ap.range))
      end
    else
      log("SLTEST|note|attack_parameters not readable at runtime")
    end
    -- The copy is made after Space Age's data-updates, so it carries heating_energy (spec 5.1).
    if sa then
      local ok, heating = pcall(function() return entity.heating_energy end)
      check(ok and heating ~= nil and heating > 0, "heating_energy present with Space Age", ok and tostring(heating) or "read failed")
    end
    -- The platform ban is set only behind the space_travel flag (spec 5.7, research/platform-ban.md).
    local ok, sc = pcall(function() return entity.surface_conditions end)
    if sa then
      check(ok and type(sc) == "table" and #sc == 1 and sc[1].property == "gravity" and sc[1].min == 1,
        "surface_conditions = gravity min 1 with Space Age", ok and (sc and tostring(#sc) or "nil") or "read failed")
    else
      check(ok and sc == nil, "no surface_conditions without Space Age", tostring(sc))
    end
  end

  local item = items[NAME]
  check(item ~= nil, "item exists")
  check(item ~= nil and item.place_result ~= nil and item.place_result.name == NAME, "item places the entity")

  -- The item's description carries the base slow power: data.lua computes 187.5 x the slow
  -- coefficient, formatted without trailing zeros, into {"item-description.<name>", text}.
  local desc = item and item.localised_description or nil
  local coef = settings.startup[NAME .. "-slow-coefficient"]
  local expected_text = string.format("%.2f", 187.5 * (coef and coef.value or 1))
  expected_text = expected_text:gsub("0+$", "")
  expected_text = expected_text:gsub("%.$", "")
  if type(desc) ~= "table" then
    check(false, "item description carries the base slow power",
      "localised_description is " .. (desc == nil and "nil" or type(desc)))
  else
    check(desc[1] == "item-description." .. NAME, "item description uses the locale key", tostring(desc[1]))
    check(desc[2] == expected_text, "item description carries the base slow power", tostring(desc[2]))
  end

  check(recipes[NAME] ~= nil, "recipe exists")

  local tech = techs[NAME]
  check(tech ~= nil, "technology exists")
  if tech ~= nil then
    -- prerequisites maps technology name to prototype, so count it by iteration (spec 5.5).
    local count, only = 0, nil
    for name in pairs(tech.prerequisites) do
      count = count + 1
      only = name
    end
    check(count == 1 and only == "laser-turret", "prerequisite is the laser turret research", count .. " prerequisite(s)")
    check(tech.research_unit_count == 500, "research costs 500 of each pack", tostring(tech.research_unit_count))
    check(#tech.research_unit_ingredients == 4, "research takes 4 science pack kinds", tostring(#tech.research_unit_ingredients))
    check(tech.research_unit_energy ~= nil and tech.research_unit_energy > 0, "research takes time", tostring(tech.research_unit_energy))
  end

  local setting = settings.startup[NAME .. "-damage-share"]
  check(setting ~= nil and setting.value == 10, "damage share defaults to 10", setting and tostring(setting.value))
  local coefficient = settings.startup[NAME .. "-slow-coefficient"]
  local v = coefficient and coefficient.value or nil
  check(type(v) == "number" and v >= 0.1 and v <= 10, "slow coefficient is set within its range",
    tostring(v))

  -- Build one turret near the spawn, like the player would.
  local surface = game.surfaces[1]
  local force = game.forces.player
  local spawn = force.get_spawn_position(surface)
  surface.request_to_generate_chunks(spawn, 4)
  surface.force_generate_chunk_requests()
  local pos = surface.find_non_colliding_position(NAME, spawn, 32, 0.5)
  check(pos ~= nil, "found a build position near spawn")
  if pos ~= nil then
    local turret = surface.create_entity { name = NAME, position = pos, force = force }
    check(turret ~= nil and turret.valid, "turret built on the ground")
    if turret ~= nil and turret.valid then turret.destroy() end
  end

  -- Until the research is done the recipe is locked; the technology unlocks it.
  local recipe = force.recipes[NAME]
  check(recipe ~= nil and recipe.enabled == false, "recipe locked before the research", recipe and tostring(recipe.enabled))
  force.research_all_technologies()
  check(recipe ~= nil and recipe.enabled == true, "recipe unlocked by the research", recipe and tostring(recipe.enabled))

  log(string.format("SLTEST|done|failures=%d", failures))
end)

-- finish_test is called from a tick, as in the proven prototypes.
script.on_event(defines.events.on_tick, function()
  script.finish_test(failures == 0)
end)
