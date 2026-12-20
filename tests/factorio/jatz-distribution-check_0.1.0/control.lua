-- SPDX-License-Identifier: LGPL-3.0-only
-- Checks what every Jat'z Distribution recipe takes once researched, that each item can be placed,
-- that research unlocks the recipes and makes freighters faster and bigger, that every
-- depot works in all four directions with its pipe ports, that the freighter can be driven, and
-- that freighters deliver from provider to request depots driving only on road.
-- Writes script-output/jatz-distribution-check.json; tools/test_mod.py runs it headless.

local FREIGHTER = "jatz-quinityn-freighter"
-- With Space Age, its second recipe, fuelled with carbon.
local FREIGHTER_CARBON = "jatz-quinityn-freighter-carbon"
-- The mod's own research levels (scripts/research.lua), checked against the game's technologies.
local research = require("__jatz-distribution__/scripts/research")
local ROLES =
  { "provider", "request", "buffer", "storage", "fuel", "liquid-provider", "liquid-request", "liquid-buffer" }
local HEADINGS = { defines.direction.north, defines.direction.east, defines.direction.south, defines.direction.west }
local VECTORS = { [0] = { 0, -1 }, [4] = { 1, 0 }, [8] = { 0, 1 }, [12] = { -1, 0 } }
local DRIVE_TICKS = 120
local ROAD = "jatz-road"
local ASPHALT = "Arci-asphalt"
local function marked_asphalt()
  -- Basic and line markings can be disabled in Asphalt Roads Patched's startup settings.
  return prototypes.tile["Arci-marking-white-straight-horizontal"] and "Arci-marking-white-straight-horizontal"
    or ASPHALT
end
-- The delivering freighter, empty; loaded ones are its painted twins (scripts/freighter-paint.lua),
-- so finding freighters looks for every one of them.
local DRONE = "jatz-freighter-drone"
-- In a road tunnel, it is the same freighter, unseen (scripts/logistics.lua: into_tunnel).
local UNDERGROUND = DRONE .. "-underground"
local DRONES = { DRONE, DRONE .. "-loaded", UNDERGROUND }
for r = 0, 5 do
  for g = 0, 5 do
    for b = 0, 5 do
      DRONES[#DRONES + 1] = string.format("%s-%d%d%d", DRONE, r, g, b)
    end
  end
end
-- Iron plates take iron ore's map color, water its own (prototypes/freighter-colors.lua).
local IRON_PAINT, WATER_PAINT = DRONE .. "-233", DRONE .. "-023"
-- Stuck to the sticky pair's freighter as it reaches the provider, for this long (data.lua): it
-- wears off a little after loading, on the way home.
local STICKER, STICKER_TICKS = "jatz-check-sticker", 90
local MONITOR = "jatz-road-monitor"
local TUNNEL = "jatz-road-tunnel"
-- Deliveries have this long to finish; tools/test_mod.py runs a little longer. The dry freighter
-- sets the pace: it waits out the 10-second retry after coal arrives at tick 300, then crawls to
-- the Fuel depot at a tenth of the drone's 0.066 tiles a tick before its round trip.
local DELIVERY_DEADLINE = 2500
-- A failed route must have been tried and reported before the report is written.
local DELIVERY_SETTLE = 600
-- The designed pipe ports (assets/depots/README.md, "Using it in Factorio"), written out here
-- independently of the generated depot definitions the prototypes are built from, so a port
-- moved in the data fails this check. Unrotated positions in tiles; directions face outward.
local EXPECTED_PORTS = {
  provider = {},
  request = {},
  buffer = {},
  storage = {},
  -- Shown half a turn from its artwork so its opening faces south: the port is on the east.
  fuel = { { x = 1, y = 0, direction = defines.direction.east } },
  ["liquid-provider"] = { { x = 0, y = -1, direction = defines.direction.north } },
  ["liquid-request"] = { { x = 0, y = -1, direction = defines.direction.north } },
  ["liquid-buffer"] = {
    { x = -1, y = -1, direction = defines.direction.north },
    { x = 1, y = -1, direction = defines.direction.north },
  },
}

local function rotated(x, y, turns)
  for _ = 1, turns do
    x, y = -y, x
  end
  return x, y
end

-- Where our items must appear in the crafting menu and Factoriopedia, in order.
local ROW = {
  "jatz-provider-depot",
  "jatz-request-depot",
  "jatz-buffer-depot",
  "jatz-storage-depot",
  "jatz-liquid-provider-depot",
  "jatz-liquid-request-depot",
  "jatz-liquid-buffer-depot",
  "jatz-fuel-depot",
  FREIGHTER,
  ROAD,
  MONITOR,
}

-- Our row must be in the car and tank's tab, directly above their row, and in ROW order.
local function check_menu_placement(result)
  local ours, transport = prototypes.item_subgroup["jatz-distribution"], prototypes.item_subgroup["transport"]
  assert(ours.group.name == transport.group.name, "our row must be in the car and tank's tab")
  assert(ours.order < transport.order, "our row must come before the car and tank row")
  for name, subgroup in pairs(prototypes.item_subgroup) do
    if subgroup.group.name == ours.group.name and name ~= ours.name and name ~= transport.name then
      assert(
        not (subgroup.order > ours.order and subgroup.order < transport.order),
        name .. " sits between our row and the car row"
      )
    end
  end
  for index, name in ipairs(ROW) do
    local item = prototypes.item[name]
    assert(item.subgroup.name == ours.name, name .. ": not in our row")
    if index > 1 then
      assert(prototypes.item[ROW[index - 1]].order < item.order, name .. ": out of order in our row")
    end
  end
  result.menu_tab = ours.group.name
  result.menu_row_order = ours.order
  result.car_row_order = transport.order
end

local function locale_key(localised)
  -- An upgrade level's name joins its technology's name and its number: { "", name, ... }.
  if type(localised) == "table" and localised[1] == "" then
    return locale_key(localised[2])
  end
  return type(localised) == "table" and localised[1] or localised
end

-- What a recipe takes, once researched: { time = seconds, ingredients = { [name] = amount },
-- made = amount }, for tools/test_mod.py to compare with its list. It must make one `product`.
local function record_recipe(name, product, result)
  local recipe = game.forces.player.recipes[name]
  assert(recipe and recipe.enabled, name .. ": recipe must be available once researched")
  assert(#recipe.products == 1 and recipe.products[1].name == product, name .. ": recipe must make " .. product)
  local ingredients = {}
  for _, ingredient in ipairs(recipe.ingredients) do
    ingredients[ingredient.name] = ingredient.amount
  end
  result.recipes[name] = { time = recipe.energy, ingredients = ingredients, made = recipe.products[1].amount }
end

-- unplaceable: the item must not place its entity, which stays defined but hidden (the freighter
-- without the jatz-freighter-drivable setting).
local function check_recipe(name, result, unplaceable)
  local item = prototypes.item[name]
  if unplaceable then
    assert(item and not item.place_result, name .. ": item must not place the entity")
    assert(prototypes.entity[name].hidden, name .. ": an entity no item places must be hidden")
  else
    assert(item and item.place_result and item.place_result.name == name, name .. ": item must place the entity")
  end
  -- tools/test_mod.py checks that each of these keys has an English translation.
  result.localised_names[name] = {
    entity = locale_key(prototypes.entity[name].localised_name),
    item = locale_key(item.localised_name),
    recipe = locale_key(prototypes.recipe[name].localised_name),
  }
  record_recipe(name, name, result)
end

-- The Fuel depot is a container; its port is on the hidden tank under it, which holds its liquid fuel.
local FUEL_TANK = "jatz-fuel-depot-tank"

-- Every recipe is locked until researched: the freight system unlocks its recipes, and the liquid
-- ones stay locked until liquid freight is researched after it, the road network monitor until its
-- own research.
local function check_research(result)
  local force = game.forces.player
  result.research_unlocks = {}
  -- Road tunnels came after research, so they aren't among the unlocks of saves from before it.
  local unlocking = { table.unpack(research.unlocks) }
  unlocking[#unlocking + 1] = research.tunnels
  if script.active_mods["space-age"] then
    unlocking[#unlocking + 1] = "jatz-maglev"
  end
  for _, name in ipairs(unlocking) do
    local technology = prototypes.technology[name]
    local unlocks = { prerequisites = {}, recipes = {}, locked = 0, unlocked = 0 }
    for prerequisite in pairs(technology.prerequisites) do
      unlocks.prerequisites[#unlocks.prerequisites + 1] = prerequisite
    end
    table.sort(unlocks.prerequisites)
    for _, effect in ipairs(technology.effects) do
      if effect.type == "unlock-recipe" then
        unlocks.recipes[#unlocks.recipes + 1] = effect.recipe
        if not force.recipes[effect.recipe].enabled then
          unlocks.locked = unlocks.locked + 1
        end
      end
    end
    force.technologies[name].researched = true
    for _, recipe in ipairs(unlocks.recipes) do
      if force.recipes[recipe].enabled then
        unlocks.unlocked = unlocks.unlocked + 1
      end
    end
    result.research_unlocks[name] = unlocks
    result.localised_names[name] = { technology = locale_key(technology.localised_name) }
  end
  -- Speed: four levels, then an infinite one; item capacity: ten levels; fluid capacity: ten.
  -- Each after the one before; fluid capacity after liquid freight.
  local speed_top = prototypes.technology[research.speed .. "-" .. (research.speed_levels + 1)]
  result.speed_infinite = speed_top.max_level == 4294967295 and speed_top.research_unit_count_formula ~= nil
  result.research_levels = {}
  for name, upgrade in pairs({
    [research.speed] = { levels = research.speed_levels + 1, first = research.system },
    [research.item_capacity] = { levels = research.capacity_levels, first = research.system },
    [research.fluid_capacity] = { levels = research.fluid_capacity_levels, first = research.liquid },
  }) do
    for level = 1, upgrade.levels do
      local technology = prototypes.technology[name .. "-" .. level]
      local before = level > 1 and name .. "-" .. (level - 1) or upgrade.first
      assert(technology and technology.prerequisites[before], name .. "-" .. level .. ": must follow " .. before)
      result.localised_names[technology.name] = { technology = locale_key(technology.localised_name) }
    end
    result.research_levels[name] = upgrade.levels
  end
  -- The levels a force has, from the game's own technologies: four speed levels and the infinite
  -- one written to level 7 (5 and 6 done) are six; a new force has none.
  local researched = game.create_force("jatz-researched")
  local technologies = researched.technologies
  technologies[research.system].researched = true
  technologies[research.liquid].researched = true
  for level = 1, research.speed_levels do
    technologies[research.speed .. "-" .. level].researched = true
  end
  technologies[speed_top.name].level = 7
  for level = 1, 2 do
    technologies[research.item_capacity .. "-" .. level].researched = true
  end
  for level = 1, 3 do
    technologies[research.fluid_capacity .. "-" .. level].researched = true
  end
  result.researched_levels = {
    speed = research.levels(researched, research.speed),
    item_capacity = research.levels(researched, research.item_capacity),
    fluid_capacity = research.levels(researched, research.fluid_capacity),
    fresh = research.levels(game.create_force("jatz-unresearched"), research.speed),
  }
end

local function check_port_layout(name, role)
  local expected = EXPECTED_PORTS[role]
  if role == "fuel" then
    assert(#prototypes.entity[name].fluidbox_prototypes == 0, name .. ": the port belongs to its tank")
    name = FUEL_TANK
  end
  local fluidboxes = prototypes.entity[name].fluidbox_prototypes
  if #expected == 0 then
    assert(#fluidboxes == 0, name .. ": a cargo depot must not have pipe ports")
    return
  end
  assert(#fluidboxes == 1, name .. ": expected one fluid box")
  local connections = fluidboxes[1].pipe_connections
  assert(#connections == #expected, name .. ": wrong number of pipe ports")
  for _, port in ipairs(expected) do
    local found = false
    for _, connection in ipairs(connections) do
      local position = connection.positions[1]
      found = found or (position.x == port.x and position.y == port.y and connection.direction == port.direction)
    end
    assert(found, string.format("%s: no port at (%d, %d) facing %d", name, port.x, port.y, port.direction))
  end
end

local function check_depot(surface, role, row, result)
  local name = "jatz-" .. role .. "-depot"
  check_recipe(name, result)
  check_port_layout(name, role)
  for index, heading in ipairs(HEADINGS) do
    local position = { -30 + (index - 1) * 16 + 0.5, -56 + row * 8 + 0.5 }
    local ghost = surface.create_entity({
      name = "entity-ghost",
      inner_name = name,
      position = position,
      direction = heading,
      force = "player",
    })
    assert(ghost and ghost.direction == heading, name .. ": ghost direction")
    ghost.destroy()
    result.ghosts = result.ghosts + 1
    assert(
      surface.can_place_entity({ name = name, position = position, direction = heading, force = "player" }),
      name .. ": cannot place"
    )
    -- Built as a player would (raising the event), a Fuel depot gets its tank.
    local entity = surface.create_entity({
      name = name,
      position = position,
      direction = heading,
      force = "player",
      raise_built = role == "fuel",
    })
    assert(entity and entity.direction == heading, name .. ": placed direction")
    local tank = role == "fuel" and surface.find_entity(FUEL_TANK, position)
    assert(role ~= "fuel" or (tank and tank.direction == heading), name .. ": no tank facing as it does")
    result.placed = result.placed + 1
    for step = 1, 4 do
      assert(entity.rotate({}), name .. ": rotation failed")
      assert(entity.direction == HEADINGS[(index - 1 + step) % 4 + 1], name .. ": rotation direction")
      result.rotations = result.rotations + 1
    end
    for _, port in ipairs(EXPECTED_PORTS[role]) do
      local vector = VECTORS[port.direction]
      local x, y = rotated(port.x + vector[1], port.y + vector[2], index - 1)
      local pipe =
        surface.create_entity({ name = "pipe", position = { position[1] + x, position[2] + y }, force = "player" })
      local connected = false
      for _, connection in ipairs((tank or entity).get_fluid_box_pipe_connections(1)) do
        connected = connected or connection.target == pipe
      end
      assert(connected, name .. ": pipe port did not connect")
      result.pipe_connections = result.pipe_connections + 1
    end
    -- Every depot takes a red wire, facing any way.
    local combinator = surface.create_entity({
      name = "constant-combinator",
      position = { position[1] + 4, position[2] },
      force = "player",
    })
    local red = defines.wire_connector_id.circuit_red
    assert(
      entity.get_wire_connector(red, true).connect_to(combinator.get_wire_connector(red, true), false),
      name .. ": no circuit wire"
    )
    assert(entity.get_circuit_network(red), name .. ": wired, but on no circuit network")
    combinator.destroy()
    result.wired_depots = result.wired_depots + 1
    -- Item provider and buffer depots are logistic containers (scripts/robot-access.lua).
    local chest = entity.type == "container" or entity.type == "logistic-container"
    if chest then
      assert(entity.insert({ name = "iron-plate", count = 10 }) == 10, name .. ": cannot store items")
      result.slot_counts[role] = #entity.get_inventory(defines.inventory.chest)
    end
    if not chest or tank then
      result.tank_sizes[role] = (tank or entity).get_fluid_capacity(1)
      local fluid = role == "fuel" and "light-oil" or "water"
      assert((tank or entity).insert_fluid({ name = fluid, amount = 500 }) == 500, name .. ": cannot store fluid")
    end
    if tank and index == 1 then
      -- Turned by a script, which raises no event: its tank must follow within a second.
      assert(entity.rotate({}), name .. ": rotation failed")
      storage.turned_fuel = { depot = entity, tank = tank, from = heading }
    elseif index > 1 then
      -- Destroyed, it leaves its own wreck, facing as it did (prototypes/remnants.lua).
      assert(entity.die(), name .. ": did not die")
      local wrecks = surface.find_entities_filtered({ type = "corpse", position = position, radius = 0.5 })
      assert(#wrecks == 1, name .. ": " .. #wrecks .. " wrecks")
      result.wrecks[wrecks[1].name .. "/" .. wrecks[1].direction] = true
    end
  end
end

-- Building a depot clears decoratives whose footprint overlaps its loading zone tile, and only
-- those: a floor-layer sand rock on the zone goes, a desert bush two tiles further out stays.
local function check_loading_zone_clearing(surface, result)
  for row, role in ipairs(ROLES) do
    local name = "jatz-" .. role .. "-depot"
    for turn, heading in ipairs(HEADINGS) do
      local position = { 30 + (turn - 1) * 8 + 0.5, -56 + (row - 1) * 8 + 0.5 }
      local zx, zy = rotated(0, 2, turn - 1)
      local fx, fy = rotated(0, 4, turn - 1)
      local zone = { x = position[1] + zx - 0.5, y = position[2] + zy - 0.5 }
      local beyond = { x = position[1] + fx - 0.5, y = position[2] + fy - 0.5 }
      -- Decoratives grow on natural ground, not concrete: give them desert sand to sit on.
      surface.set_tiles({ { name = "sand-1", position = zone }, { name = "sand-1", position = beyond } })
      surface.create_decoratives({
        check_collision = false,
        decoratives = {
          { name = "medium-sand-rock", position = zone, amount = 1 },
          { name = "white-desert-bush", position = beyond, amount = 1 },
        },
      })
      assert(#surface.find_decoratives_filtered({ position = zone }) == 1, name .. ": test rock not placed")
      surface.create_entity({
        name = name,
        position = position,
        direction = heading,
        force = "player",
        raise_built = true,
      })
      assert(#surface.find_decoratives_filtered({ position = zone }) == 0, name .. ": loading zone not cleared")
      assert(
        #surface.find_decoratives_filtered({ position = beyond, name = "white-desert-bush" }) == 1,
        name .. ": cleared decoratives beyond the loading zone"
      )
      result.cleared_zones = result.cleared_zones + 1
    end
  end
end

-- The road item is free and lays the road tile.
local function check_road(result)
  local item = prototypes.item[ROAD]
  assert(item.place_as_tile_result and item.place_as_tile_result.result.name == ROAD, "road: item must lay the tile")
  result.localised_names[ROAD] = {
    tile = locale_key(prototypes.tile[ROAD].localised_name),
    item = locale_key(item.localised_name),
    recipe = locale_key(prototypes.recipe[ROAD].localised_name),
  }
  record_recipe(ROAD, ROAD, result)
  -- Its stack size and a rocket's load of it, in stacks, are startup settings (250 and 2 by
  -- default, as here). The capacity is the item tooltip's "Rocket capacity": the base game's silo
  -- doesn't lift to space platforms, so its own lift weight is unlimited.
  result.road_stack_size = item.stack_size
  result.road_rocket_capacity = prototypes.utility_constants.default_rocket_lift_weight / item.weight
  assert(not prototypes.tile[ROAD].collision_mask.layers.jatz_off_road, "road: must not be off-road")
  if script.active_mods.AsphaltRoadsPatched then
    assert(prototypes.tile[ASPHALT], "asphalt: base tile missing")
    for name, tile in pairs(prototypes.tile) do
      if name:match("^Arci%-") then
        assert(not tile.collision_mask.layers.jatz_off_road, "asphalt: freighters collide with " .. name)
      end
    end
  end
  assert(prototypes.tile.concrete.collision_mask.layers.jatz_off_road, "concrete: must be off-road")
  -- Players run on both road tiles as fast as on Transport Drones' road.
  for _, tile in ipairs({ ROAD, "jatz-depot-road" }) do
    local speed = prototypes.tile[tile].walking_speed_modifier
    assert(speed == 1.5, tile .. ": walking speed must be 1.5, got " .. speed)
  end
end

-- Road is built like any floor tile: from a ghost, on ordinary ground but not on water.
local function check_road_placement(surface, result)
  surface.set_tiles({ { name = "grass-1", position = { 66, 66 } }, { name = "water", position = { 68, 66 } } })
  for _, case in ipairs({ { 66, "road_on_grass" }, { 68, "road_on_water" } }) do
    local ghost = surface.create_entity({
      name = "tile-ghost",
      inner_name = ROAD,
      position = { case[1], 66 },
      force = "player",
    })
    if ghost then
      ghost.revive()
    end
    result[case[2]] = surface.get_tile(case[1], 66).name == ROAD
  end
  -- Nothing but belts, pipes, train tracks and vehicles can be built on road, and depots and their
  -- ghosts can't either; a depot's loading zone can be road (here the road just laid at 66, 66,
  -- south of an unrotated depot at 66.5, 64.5).
  local function can_place(name, position, check)
    return surface.can_place_entity({
      name = name,
      position = position,
      force = "player",
      build_check_type = defines.build_check_type[check or "manual"],
    })
  end
  result.depot_on_road = can_place("jatz-request-depot", { 66.5, 66.5 })
  result.depot_ghost_on_road = can_place("jatz-request-depot", { 66.5, 66.5 }, "manual_ghost")
  result.depot_zone_on_road = can_place("jatz-request-depot", { 66.5, 64.5 })
  result.on_road = {}
  for _, name in ipairs({ "small-electric-pole", "inserter", "wooden-chest", "transport-belt", "pipe", FREIGHTER }) do
    result.on_road[name] = can_place(name, { 66.5, 66.5 })
  end
  result.on_road["straight-rail"] = can_place("straight-rail", { 67, 67 })
  -- The road network monitor is a building like any other: beside road, never on it (freighters
  -- would drive through it).
  result.on_road[MONITOR] = can_place(MONITOR, { 66.5, 66.5 })
  -- So is a road tunnel's portal: it stands at the end of a road, its mouth to it.
  result.on_road[TUNNEL] = can_place(TUNNEL, { 66.5, 66.5 })
  result.monitor_beside_road = can_place(MONITOR, { 66.5, 67.5 })
  -- Road can't be laid through a cliff, from a ghost or as building a tile does, but a road tunnel
  -- goes under one: portals north and south of it pair up (the owner's report, November 14, 2026).
  assert(surface.count_entities_filtered({ area = { { 56, 62 }, { 64, 72 } } }) == 0, "cliff: area not clear")
  local cliff = surface.create_entity({ name = "cliff", position = { 60, 67 }, cliff_orientation = "west-to-east" })
  local box = cliff.bounding_box
  local x = math.floor((box.left_top.x + box.right_bottom.x) / 2)
  local y = math.floor((box.left_top.y + box.right_bottom.y) / 2)
  surface.set_tiles({ { name = ROAD, position = { x, y } } }, true, "abort_on_collision")
  local ghost =
    surface.create_entity({ name = "tile-ghost", inner_name = ROAD, position = { x - 1, y }, force = "player" })
  if ghost then
    ghost.revive()
  end
  result.road_through_cliff = {
    laid = surface.get_tile(x, y).name == ROAD,
    from_ghost = surface.get_tile(x - 1, y).name == ROAD,
  }
  local north = surface.create_entity({
    name = TUNNEL,
    position = { x + 0.5, math.floor(box.left_top.y) - 1 },
    direction = defines.direction.north,
    force = "player",
  })
  local south = surface.create_entity({
    name = TUNNEL,
    position = { x + 0.5, math.ceil(box.right_bottom.y) + 1 },
    direction = defines.direction.south,
    force = "player",
  })
  local paired = north and south and north.fluidbox_neighbours[1] or {}
  result.road_through_cliff.tunnel_under = paired[1] ~= nil and paired[1].unit_number == south.unit_number
  cliff.destroy()
  north.destroy()
  south.destroy()
  -- Road can't be laid under them either, a gate included while it stands open (an open gate
  -- uses its opened collision mask): an open gate, a closed one and a pole on grass, where
  -- `lay_road_under` tries road once the first is open.
  local under = {}
  for index, name in ipairs({ "gate", "gate", "small-electric-pole" }) do
    local position = { 70 + index * 2, 66 }
    surface.set_tiles({ { name = "grass-1", position = position } })
    under[index] = surface.create_entity({
      name = name,
      position = { position[1] + 0.5, position[2] + 0.5 },
      force = "player",
    })
  end
  under[1].request_to_open("player", 3600)
  storage.road_under = under
end

-- Once the open gate is fully open, try laying road under it, the closed gate and the pole, one
-- tile at a time, as building a tile does: refused wherever an entity collides with road.
local function lay_road_under(surface, result)
  local under = storage.road_under
  if result.road_under or not under[1].is_opened() then
    return
  end
  result.road_under = {}
  for index, key in ipairs({ "open_gate", "closed_gate", "pole" }) do
    local position = { 70 + index * 2, 66 }
    surface.set_tiles({ { name = ROAD, position = position } }, true, "abort_on_collision")
    result.road_under[key] = surface.get_tile(position[1], position[2]).name
  end
  result.road_under.gate_still_open = under[1].is_opened()
  result.road_under.gate_closed = under[2].is_closed()
end

-- Lay road over every tile from one corner to the other (inclusive).
local function lay_road(surface, x1, y1, x2, y2)
  local tiles = {}
  for x = math.min(x1, x2), math.max(x1, x2) do
    for y = math.min(y1, y2), math.max(y1, y2) do
      tiles[#tiles + 1] = { name = ROAD, position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
end

-- Request, buffer and storage depots get `trucks` freighters in their slot (3 unless given).
local function depot(surface, role, x, y, trucks, force, tags)
  local entity = surface.create_entity({
    name = "jatz-" .. role .. "-depot",
    position = { x, y },
    force = force or "player",
    raise_built = not tags,
  })
  if tags then
    script.raise_script_built({ entity = entity, tags = tags })
  end
  if (role == "request" or role == "buffer" or role == "storage") and (trucks or 3) > 0 then
    local added = remote.call("jatz-distribution", "add_freighters", entity, trucks or 3)
    assert(added == (trucks or 3), "cannot stock freighters")
  end
  return entity
end

-- An asphalt lane may have buildings. Give a request depot only one route through a real wall.
local function setup_asphalt_obstacle(mode)
  local area = game.create_surface("jatz-asphalt-obstacle-" .. mode, { width = 32, height = 32 })
  area.request_to_generate_chunks({ 0, 0 }, 1)
  area.force_generate_chunk_requests()
  for _, entity in pairs(area.find_entities()) do
    entity.destroy()
  end
  local tiles = {}
  for x = -7, 7 do
    tiles[#tiles + 1] = { name = ASPHALT, position = { x, 2 } }
  end
  area.set_tiles(tiles)
  local position = { 0, 2 }
  if mode == "paved" then
    area.set_tiles({ { name = "concrete", position = position } })
  end
  local wall_spec = {
    name = "stone-wall",
    position = { 0.5, 2.5 },
    force = "player",
    raise_built = mode ~= "raised",
  }
  assert(area.can_place_entity(wall_spec), "asphalt: native placement must allow a wall")
  local wall = assert(area.create_entity(wall_spec), "asphalt: cannot create wall")
  if mode == "paved" then
    local marking = marked_asphalt()
    area.set_tiles({ { name = marking, position = position } }, true, "abort_on_collision", true, true)
    assert(area.get_tile(position).name == marking and wall.valid, "asphalt: cannot pave under an existing wall")
  end
  local provider = depot(area, "provider", -6.5, 0.5)
  local request = depot(area, "request", 7.5, 0.5, 1)
  assert(provider.insert({ name = "iron-plate", count = 10 }) == 10)
  assert(remote.call("jatz-distribution", "set_request", request, "iron-plate", 10))
  return { surface = area, request = request, wall = wall, mode = mode }
end

local function setup_storage_delivery()
  local area = game.create_surface("jatz-storage-delivery", { width = 96, height = 96 })
  area.request_to_generate_chunks({ 0, 0 }, 2)
  area.force_generate_chunk_requests()
  for _, object in pairs(area.find_entities()) do
    object.destroy()
  end
  local tiles = {}
  for x = -33, 33 do
    for y = -3, 18 do
      tiles[#tiles + 1] = { name = "concrete", position = { x = x, y = y } }
    end
  end
  area.set_tiles(tiles)
  local row = {
    collector = depot(area, "storage", -22.5, 0.5, 2, nil, {
      jatz_storage_filters = { [1] = { name = "copper-plate" }, [4] = { name = "stone" } },
    }),
    source = depot(area, "request", -10.5, 0.5, 0),
    buffer = depot(area, "buffer", -0.5, 0.5, 0),
    off = depot(area, "request", -17.5, 0.5, 0),
    provider = depot(area, "provider", 7.5, 0.5),
    destination = depot(area, "request", 14.5, 0.5, 1),
  }
  lay_road(area, -23, 2, 14, 2)
  for _, source in ipairs({ row.source, row.buffer, row.off, row.provider }) do
    assert(source.insert({ name = "stone", count = 20 }) == 20)
  end
  assert(row.source.insert({ name = "iron-plate", count = 12 }) == 12)
  assert(row.source.insert({ name = "iron-gear-wheel", count = 40 }) == 40)
  assert(row.buffer.insert({ name = "copper-plate", count = 14 }) == 14)
  assert(remote.call("jatz-distribution", "set_request", row.source, "iron-plate", 10))
  assert(remote.call("jatz-distribution", "set_request", row.buffer, "copper-plate", 10))
  assert(remote.call("jatz-distribution", "set_trash_unrequested", row.source, true))
  assert(remote.call("jatz-distribution", "set_trash_unrequested", row.buffer, true))
  assert(remote.call("jatz-distribution", "get_priority", row.collector) == 5)
  assert(remote.call("jatz-distribution", "set_priority", row.provider, 10))
  assert(remote.call("jatz-distribution", "set_priority", row.buffer, 10))
  assert(remote.call("jatz-distribution", "set_from_buffers", row.destination, true))
  assert(remote.call("jatz-distribution", "get_robot_access", row.collector) == false)
  assert(remote.call("jatz-distribution", "set_robot_access", row.collector, true))
  assert(remote.call("jatz-distribution", "get_robot_access", row.collector) == true)
  storage.storage_delivery = row

  -- On a separate road, the only usable slot has room for a matching damaged stack.
  -- A nearer source offers intact furnaces, which do not fit that slot.
  local collector = depot(area, "storage", -22.5, 14.5, 1)
  local near = depot(area, "request", -17.5, 14.5, 0)
  local far = depot(area, "buffer", -10.5, 14.5, 0)
  lay_road(area, -23, 16, -10, 16)
  local function furnaces(entity, index, amount, health)
    local chest = entity.get_inventory(defines.inventory.chest)
    assert(chest[index].set_stack({ name = "stone-furnace", count = amount }))
    chest[index].health = health
    return chest
  end
  local chest = furnaces(collector, 1, 5, 0.5)
  local intact = furnaces(near, 1, 10, 1)
  -- The farther offer has one intact stack followed by compatible singles.
  -- The freighter needs to pack the damaged units together to move them in one trip.
  local damaged = furnaces(far, 1, 3, 1)
  for index = 2, 8 do
    furnaces(far, index, 1, 0.5)
  end
  chest.set_bar(2)
  assert(chest.get_insertable_count("stone-furnace") >= 10, "fixture needs a positive nominal capacity")
  assert(not chest.can_insert(intact[1]) and chest.can_insert(damaged[2]), "fixture needs incompatible stack data")
  assert(remote.call("jatz-distribution", "set_trash_unrequested", near, true))
  assert(remote.call("jatz-distribution", "set_trash_unrequested", far, true))
  storage.storage_stack_fit = { collector = collector, near = near, far = far }
end

local function setup_storage_charged()
  local area = game.create_surface("jatz-storage-charged", { width = 48, height = 96 })
  area.request_to_generate_chunks({ 0, 0 }, 2)
  area.force_generate_chunk_requests()
  for _, object in pairs(area.find_entities()) do
    object.destroy()
  end
  local rows = {
    { key = "limited_repair", item = "repair-pack", field = "durability", stock = 100, charge = 30, split = true },
    { key = "limited_ammo", item = "firearm-magazine", field = "ammo", stock = 100, charge = 1, split = true },
    { key = "full_stack", item = "repair-pack", field = "durability", stock = 100, charge = 30 },
    { key = "packed", item = "repair-pack", field = "durability", stock = 99, charge = 150 },
    {
      key = "largest",
      item = "repair-pack",
      field = "durability",
      stock = 98,
      charge = 25,
      extra = { 83, 100 },
      offers = { { 4, 175 }, { 16, 125 } },
    },
  }
  for index, row in ipairs(rows) do
    local y = -25 + (index - 1) * 15
    row.collector = depot(area, "storage", -9.5, y + 0.5, 1)
    row.source = depot(area, "request", 7.5, y + 0.5, 0)
    row.chest = row.collector.get_inventory(defines.inventory.chest)
    local source = row.source.get_inventory(defines.inventory.chest)
    lay_road(area, -10, y + 2, 7, y + 2)
    assert(row.chest[1].set_stack({ name = row.item, count = row.stock }))
    row.chest[1][row.field] = row.charge
    row.chest.set_bar((row.split or row.extra) and 3 or 2)
    if row.split then
      -- The other occupied slot defeats the full-inventory shortcut and forces a limited pickup.
      assert(row.chest[2].set_stack({ name = "iron-plate", count = 1 }))
    end
    if row.extra then
      assert(row.chest[2].set_stack({ name = row.item, count = row.extra[1] }))
      row.chest[2][row.field] = row.extra[2]
    end
    local offers = row.offers or { { row.split and 2 or 1, row.charge } }
    if row.key == "packed" then
      offers = { { 1, row.charge }, { 1, row.charge }, { 1, row.charge } }
    end
    for slot, offer in ipairs(offers) do
      assert(source[slot].set_stack({ name = row.item, count = offer[1] }))
      source[slot][row.field] = offer[2]
    end
    assert(remote.call("jatz-distribution", "set_trash_unrequested", row.source, true))
  end
  storage.storage_charged = rows
end

-- Two suppliers can cover every available freighter at each liquid depot.
local function setup_liquid_storage_dispatch()
  local surface = game.create_surface("jatz-liquid-storage-dispatch", { width = 160, height = 32 })
  surface.request_to_generate_chunks({ 0, 0 }, 3)
  surface.force_generate_chunk_requests()
  for _, entity in pairs(surface.find_entities()) do
    entity.destroy()
  end
  storage.liquid_storage_dispatch = {}
  local function call(name, ...)
    return remote.call("jatz-distribution", name, ...)
  end
  for index, role in ipairs({ "liquid-request", "liquid-buffer" }) do
    local fluid = index == 1 and "water" or "crude-oil"
    local y = -13 + 10 * index
    lay_road(surface, -60, y + 2, 45, y + 2)
    local home = depot(surface, role, 0.5, y + 0.5)
    local east = depot(surface, "liquid-provider", 45.5, y + 0.5)
    local west = depot(surface, "liquid-provider", -59.5, y + 0.5)
    assert(east.insert_fluid({ name = fluid, amount = 22500 }) == 22500)
    assert(west.insert_fluid({ name = fluid, amount = 33750 }) == 33750)
    assert(call("add_freighters", home, 75) == 75)
    assert(call("set_freighter_storage", home, true))
    assert(call("set_full_loads", home, true))
    assert(call("set_request", home, fluid, 1000000))
    storage.liquid_storage_dispatch[role] = { home = home, east = east, west = west, fluid = fluid }
  end
end

local function check_liquid_storage_dispatch(tick)
  if tick == 180 then
    local counts = {}
    for role, row in pairs(storage.liquid_storage_dispatch) do
      local parked, out = remote.call("jatz-distribution", "freighter_counts", row.home)
      assert(parked + out == 75, "liquid storage dispatch changed the fleet size")
      counts[role] = out
    end
    local request, buffer = counts["liquid-request"], counts["liquid-buffer"]
    local summary = ("liquid storage dispatch after three seconds: request %d, buffer %d"):format(request, buffer)
    log(summary)
    assert(request == 75 and buffer == 75, summary)
  elseif tick == 2400 then
    for role, row in pairs(storage.liquid_storage_dispatch) do
      local stored = remote.call("jatz-distribution", "get_freighter_stored", row.home)
      local received = row.home.get_fluid_count(row.fluid) + stored.amount
      assert(received == 56250, ("%s: received %s of 56250"):format(role, received))
      assert(row.east.get_fluid_count(row.fluid) == 0 and row.west.get_fluid_count(row.fluid) == 0)
    end
  end
end

local function setup_storage_promises()
  local area = game.create_surface("jatz-storage-promises", { width = 160, height = 48 })
  area.request_to_generate_chunks({ 0, 0 }, 3)
  area.force_generate_chunk_requests()
  for _, object in pairs(area.find_entities()) do
    object.destroy()
  end
  local source = depot(area, "request", -34.5, 0.5, 0)
  local near = depot(area, "storage", -25.5, 0.5, 0)
  local far = depot(area, "storage", 15.5, 0.5, 1)
  lay_road(area, -35, 2, 15, 2)
  local function stock(entity, index, amount, durability)
    local chest = entity.get_inventory(defines.inventory.chest)
    assert(chest[index].set_stack({ name = "repair-pack", count = amount }))
    chest[index].durability = durability
    return chest
  end
  stock(source, 1, 1, 100)
  stock(source, 2, 2, 100)
  stock(near, 1, 97, 300).set_bar(2)
  local far_chest = stock(far, 1, 100, 150)
  far_chest.set_bar(2)
  assert(remote.call("jatz-distribution", "set_trash_unrequested", source, true))
  storage.storage_promises = { source = source, near = near, far = far, far_chest = far_chest }
end

local function check_trash_unrequested(surface)
  for index, role in ipairs({ "request", "buffer" }) do
    local entity = depot(surface, role, 10.5 * index, 0.5, 1)
    local function call(name, ...)
      return remote.call("jatz-distribution", name, entity, ...)
    end
    local function offered()
      local stock = {}
      for _, item in ipairs(call("get_trash_contents") or {}) do
        stock[item.name] = item.count
      end
      return stock
    end
    assert(call("set_request", "iron-plate", 5))
    assert(entity.insert({ name = "iron-plate", count = 15 }) == 15)
    assert(entity.insert({ name = "copper-plate", count = 9 }) == 9)
    assert(call("get_trash_contents") == nil, role .. " trash should be off by default")
    assert(call("set_trash_unrequested", true))
    local stock = offered()
    assert(stock["copper-plate"] == 9 and stock["iron-plate"] == nil, role .. " must keep all requested plates")
    assert(entity.insert({ name = "stone", count = 3 }) == 3)
    assert(call("set_request", "copper-plate", 1))
    stock = offered()
    assert(stock["iron-plate"] == 15 and stock.stone == 3 and stock["copper-plate"] == nil, role .. " stale trash")
    assert(stock[FREIGHTER] == nil, role .. " must keep its freighter slot")
    assert(call("set_request", "copper-plate", 0))
    assert(offered()["copper-plate"] == 9, role .. " with a zero request should offer its copper")
    assert(call("set_trash_unrequested", false))
    assert(call("get_trash_contents") == nil, role .. " kept offering trash after disabling it")
    entity.destroy({ raise_destroy = true })
  end
end

-- A spot with nothing on it yet for a 3x3 depot and its loading zone (create_entity doesn't check
-- collisions, so a test could stack depots unseen). Returns the position.
local function free(surface, x, y)
  local found = surface.count_entities_filtered({ area = { { x - 1.5, y - 1.5 }, { x + 1.5, y + 2.5 } } })
  assert(found == 0, string.format("%d entities at %g,%g", found, x, y))
  return { x, y }
end

-- Freighters lying on the ground in an area, and other items there.
local function on_ground(surface, area)
  local freighters, other = 0, 0
  for _, item in pairs(surface.find_entities_filtered({ type = "item-entity", area = area })) do
    if item.stack.name == FREIGHTER then
      freighters = freighters + item.stack.count
    else
      other = other + 1
    end
  end
  return freighters, other
end

-- Every depot lays road under its loading zone sign, and takes it away again when removed, but
-- only road it laid itself. Row at y 9.5 (loading zones at y 11), west of the freighter's drive.
local function setup_depot_roads(surface, result)
  local function zone_tile(x, name)
    surface.set_tiles({ { name = name, position = { x, 11 } } })
  end
  local roads = {}
  storage.depot_roads = roads
  -- Road one tile short of each depot's loading zone still connects: a provider and a request
  -- depot on grass, with road between their zones but not on them.
  zone_tile(-67, "grass-1")
  zone_tile(-57, "grass-1")
  roads.provider = depot(surface, "provider", -66.5, 9.5)
  roads.request = depot(surface, "request", -56.5, 9.5)
  lay_road(surface, -66, 11, -58, 11)
  result.depot_road_laid = surface.get_tile(-67, 11).name
  result.depot_road_hides = surface.get_hidden_tile({ -67, 11 })
  assert(roads.provider.insert({ name = "small-electric-pole", count = 5 }) == 5, "poles: cannot stock")
  assert(remote.call("jatz-distribution", "set_request", roads.request, "small-electric-pole", 5), "poles: refused")
  -- Removing a depot puts back what its road covered: concrete, and grass.
  roads.on_concrete = depot(surface, "provider", -46.5, 9.5)
  zone_tile(-41, "grass-1")
  roads.on_grass = depot(surface, "provider", -40.5, 9.5)
  -- Road already there isn't the depot's: it stays.
  zone_tile(-35, "jatz-road")
  roads.on_road = depot(surface, "provider", -34.5, 9.5)
  result.road_kept_on_build = surface.get_tile(-35, 11).name
  -- A tile placed over the depot's road is the player's: it stays.
  roads.covered = depot(surface, "provider", -28.5, 9.5)
  surface.set_tiles({ { name = "stone-path", position = { -29, 11 } } })
  -- Nothing is laid on water.
  zone_tile(-23, "water")
  roads.on_water = depot(surface, "provider", -22.5, 9.5)
  result.water_left = surface.get_tile(-23, 11).name
  for _, key in ipairs({ "on_concrete", "on_grass", "on_road", "covered", "on_water" }) do
    roads[key].destroy()
  end
  -- Two depots loading from one tile: the road stays until the second goes.
  roads.shared_a = depot(surface, "provider", 40.5, 9.5)
  roads.shared_b = depot(surface, "provider", 40.5, 13.5)
  roads.shared_b.direction = defines.direction.south
  roads.shared_b.destroy()
  roads.shared_b = surface.create_entity({
    name = "jatz-provider-depot",
    position = { 40.5, 13.5 },
    direction = defines.direction.south,
    force = "player",
    raise_built = true,
  })
  roads.shared_a.destroy()
end

-- Pasting over a matching depot raises the settings ghost's event, without rebuilding the depot.
local function check_blueprint_overlay()
  local surface = game.create_surface("jatz-blueprint-overlay", { width = 32, height = 32 })
  surface.request_to_generate_chunks({ 0, 0 }, 1)
  surface.force_generate_chunk_requests()
  for _, entity in pairs(surface.find_entities()) do
    entity.destroy()
  end
  local tiles = {}
  for x = -13, 13 do
    for y = -3, 3 do
      tiles[#tiles + 1] = { name = "concrete", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)

  local function mod(method, ...)
    return remote.call("jatz-distribution", method, ...)
  end

  local holder = game.create_inventory(1)
  holder.insert({ name = "blueprint" })
  local blueprint = holder[1]
  local function paste(source, standing)
    local x, y = source.position.x, source.position.y
    local mapping = blueprint.create_blueprint({
      surface = surface,
      force = "player",
      area = { { x - 1.5, y - 1.5 }, { x + 1.5, y + 1.5 } },
    })
    assert(mod("setup_blueprint", blueprint, mapping) == 1, "overlay blueprint did not capture its depot")
    for _, ghost in
      pairs(blueprint.build_blueprint({
        surface = surface,
        force = "player",
        position = standing.position,
        raise_built = true,
      }))
    do
      assert(not ghost.valid, "a blueprint overlay left a ghost")
    end
  end

  free(surface, -10.5, 0.5)
  free(surface, -3.5, 0.5)
  local source = depot(surface, "buffer", -10.5, 0.5, 0)
  local standing = depot(surface, "buffer", -3.5, 0.5, 0)
  assert(mod("set_priority", standing, 10))
  assert(mod("set_robot_access", standing, true))
  assert(mod("set_circuit", standing, true, { first_signal = { name = "wood" } }, "contents"))
  paste(source, standing)
  assert(mod("get_priority", standing) == mod("get_priority", source), "overlay kept a non-default priority")
  assert(mod("get_robot_access", standing) == false, "overlay left robot access on")
  local circuit = mod("get_circuit", standing)
  assert(
    not circuit.enabled and not circuit.condition.first_signal and circuit.mode == "network",
    "overlay kept the circuit"
  )

  free(surface, 3.5, 0.5)
  free(surface, 10.5, 0.5)
  source = depot(surface, "liquid-request", 3.5, 0.5)
  standing = depot(surface, "liquid-request", 10.5, 0.5)
  assert(mod("set_freighter_storage", source, true))
  assert(mod("set_from_buffers", standing, true))
  paste(source, standing)
  assert(mod("get_freighter_storage", standing), "overlay lost liquid freighter storage")
  assert(not mod("get_from_buffers", standing), "overlay left request from buffers on")
  holder.destroy()
end

-- Requests built as a player would, south and north-west of the other checks. Each uses its own
-- item, so no request can be served by another check's provider.
-- * connected: provider and request depots 20 tiles apart, joined by a U-shaped road that
--   detours 10 tiles south. The straight line between their loading zones is concrete, so the
--   freighter must follow the road there and back.
-- * island: a request depot whose loading zone is a single road tile, joined to nothing. A
--   freighter can't reach the provider, so nothing arrives.
-- * unpaved: a request depot with no road at its loading zone. No freighter is sent.
-- The rest are pairs 12 or 24 tiles apart on a straight road (see pair()).
local function setup_deliveries(surface, result)
  -- Unrotated depots load from the tile two south of their centre.
  local provider = depot(surface, "provider", -60.5, 45.5)
  local connected = depot(surface, "request", -40.5, 45.5)
  lay_road(surface, -61, 47, -61, 57)
  lay_road(surface, -61, 57, -41, 57)
  lay_road(surface, -41, 47, -41, 57)
  local island = depot(surface, "request", -20.5, 45.5)
  lay_road(surface, -21, 47, -21, 47)
  local unpaved = depot(surface, "request", -20.5, 60.5)
  -- Depots lay road under their loading zone; cover it, as a player paving over it would.
  assert(surface.get_tile(-21, 62).name == "jatz-depot-road", "unpaved: depot laid no road")
  surface.set_tiles({ { name = "concrete", position = { -21, 62 } } })
  assert(provider.insert({ name = "iron-plate", count = 50 }) == 50, "provider: cannot stock")
  assert(remote.call("jatz-distribution", "set_request", connected, "iron-plate", 30), "request: not registered")
  assert(remote.call("jatz-distribution", "set_request", island, "iron-plate", 10), "island: not registered")
  assert(remote.call("jatz-distribution", "set_request", unpaved, "iron-plate", 10), "unpaved: not registered")
  local request = remote.call("jatz-distribution", "get_request", connected)
  assert(request.item == "iron-plate" and request.count == 30, "request: not stored")
  local deliveries = {
    provider = provider,
    connected = connected,
    island = island,
    unpaved = unpaved,
    road_samples = 0,
    deepest = 0,
    -- Every cargo icon seen on a freighter.
    cargo_icons = {},
    -- Ticks the connected pair's freighter reached the provider's loading zone, loaded, got home
    -- and unloaded.
    stops = {},
  }
  storage.deliveries = deliveries

  -- A provider at (x, y) and a request depot `apart` tiles east, joined by a straight road
  -- between their loading zones; the provider holds `stock`, the request asks for `count`.
  local function pair(x, y, apart, item, stock, count)
    local from = depot(surface, "provider", x + 0.5, y + 0.5)
    local to = depot(surface, "request", x + apart + 0.5, y + 0.5)
    lay_road(surface, x, y + 2, x + apart, y + 2)
    assert(from.insert({ name = item, count = stock }) == stock, item .. ": cannot stock")
    assert(remote.call("jatz-distribution", "set_request", to, item, count), item .. ": request refused")
    return { provider = from, request = to, item = item }
  end

  -- A force with six speed levels and two item capacity levels (check_research): its one freighter
  -- leaves at 2.2 times the speed and carries 4 stacks of iron plates (400), not 2. Speed
  -- research undone while it is out (watch_researched) slows it down on the road.
  deliveries.researched = {
    provider = depot(surface, "provider", -65.5, -7.5, nil, "jatz-researched"),
    request = depot(surface, "request", -56.5, -7.5, 1, "jatz-researched"),
  }
  -- Both signs are one tile off a through road. A fast truck used to pass the turn,
  -- steer back and forth along the road and sometimes give up on the pickup.
  lay_road(surface, -71, -5, -51, -5)
  assert(deliveries.researched.provider.insert({ name = "iron-plate", count = 2000 }) == 2000, "researched: stock")
  assert(
    remote.call("jatz-distribution", "set_request", deliveries.researched.request, "iron-plate", 2000),
    "researched: request refused"
  )

  -- Item data survives the trip: armor keeps the equipment in its grid.
  deliveries.armor = pair(-66, 2, 12, "modular-armor", 1, 1)
  local armor = deliveries.armor.provider.get_inventory(defines.inventory.chest).find_item_stack("modular-armor")
  assert(armor.grid.put({ name = "solar-panel-equipment" }), "armor: cannot equip")
  -- Space Age: food keeps how far it has spoiled.
  if prototypes.item.yumako then
    deliveries.food = pair(-46, 2, 12, "yumako", 20, 20)
    local food = deliveries.food.provider.get_inventory(defines.inventory.chest).find_item_stack("yumako")
    food.spoil_percent = 0.5
  end
  -- A request depot with no room: nothing is fetched, nothing is spilled.
  deliveries.full = pair(-26, 2, 12, "copper-plate", 50, 10)
  local chest = deliveries.full.request.get_inventory(defines.inventory.chest)
  chest.insert({ name = "stone", count = #chest * 50 })
  assert(chest.get_insertable_count("copper-plate") == 0, "full: request depot still has room")
  -- A freighter killed by a script on its way out (die(), as from the console: its health still
  -- shows as it fails its command): it is lost, its depot asks robots for a replacement, and the
  -- request sends another and is filled.
  deliveries.destroyed = pair(20, 2, 12, "steel-plate", 30, 30)
  -- The request changes to another item while the freighter is on its way out: it must not load
  -- the old item.
  deliveries.changed = pair(40, 2, 12, "plastic-bar", 20, 10)
  -- The request depot is filled some other way (here by script) while its freighter is on its way
  -- out: it lets its promise go and the freighter turns home, never reaching the provider 48 tiles
  -- away, which keeps its stock.
  -- Keep this lane clear of the liquid fuel delivery's depot footprints to the south.
  deliveries.handfilled = pair(60, -41, 48, "stone-furnace", 20, 10)
  -- The request depot is marked for deconstruction while its freighter is on its way out: it
  -- fetches nothing more, so the freighter turns home, never reaching the provider 48 tiles away,
  -- and no other is sent (freighters refilled what robots emptied: the owner's report, November
  -- 14, 2026). Out of every roboport's reach, so it stays marked.
  deliveries.deconstructing = pair(60, -52, 48, "boiler", 20, 10)
  -- Something stuck to the freighter when it loads (interfere sticks a sticker to it): it keeps
  -- its paint, and the sticker, until the sticker wears off. A long road, so that is on the way.
  deliveries.sticky = pair(-10, 2, 24, "iron-plate", 10, 10)
  deliveries.sticky.road = { { -10, 3 }, { 14, 6 } }
  -- Cut the road after pickup, then mend it. The same freighter must complete the delivery.
  deliveries.cut = pair(20, 20, 24, "iron-gear-wheel", 30, 20)
  if script.active_mods.AsphaltRoadsPatched then
    surface.set_tiles({ { name = marked_asphalt(), position = { 32, 22 } } })
  end
  -- A road with a gap: the first trip fails; mending the road sends a freighter at once, without
  -- waiting for the retry cooldown.
  deliveries.mended = pair(-66, 20, 12, "pipe", 20, 20)
  surface.set_tiles({ { name = "concrete", position = { -60, 22 } } })
  -- Two providers on one road; the nearer one is removed while a freighter heads for it: the
  -- freighter goes on to the other.
  deliveries.rerouted = pair(-46, 20, 20, "stone-brick", 10, 10)
  deliveries.rerouted.nearer = depot(surface, "provider", -37.5, 20.5)
  assert(deliveries.rerouted.nearer.insert({ name = "stone-brick", count = 10 }) == 10, "brick: cannot stock")
  -- Nearest by road, not in a straight line: the request depot's nearer provider (8 tiles away) is
  -- reachable only by a 34-tile U; a farther one (16 tiles) has a straight 16-tile road. The
  -- freighter must use the farther one.
  local shortest = {
    request = depot(surface, "request", 30.5, 45.5),
    near = depot(surface, "provider", 22.5, 45.5),
    far = depot(surface, "provider", 46.5, 45.5),
  }
  lay_road(surface, 30, 47, 46, 47)
  lay_road(surface, 22, 47, 22, 60)
  lay_road(surface, 22, 60, 30, 60)
  lay_road(surface, 30, 47, 30, 60)
  assert(shortest.near.insert({ name = "coal", count = 10 }) == 10, "coal: cannot stock")
  assert(shortest.far.insert({ name = "coal", count = 10 }) == 10, "coal: cannot stock")
  assert(remote.call("jatz-distribution", "set_request", shortest.request, "coal", 10), "coal: request refused")
  deliveries.shortest = shortest
  -- Remove the request depot when its loaded freighter is halfway home.
  deliveries.orphaned = pair(50, 20, 12, "wooden-chest", 10, 10)
  -- Enemies on the road. A medium biter, held still and ignoring everything, stands on the road
  -- between a provider and a request depot, beside a player: the freighter runs the biter over
  -- and drives on, and the player is unhurt.
  deliveries.runover = pair(-9, 64, 20, "iron-ore", 10, 10)
  -- Two road networks that no road joins, with stone walls between them: a road tunnel's two
  -- portals, one at the end of each road, mouths to it, join them under the walls. The request
  -- depot's freighter goes under (unseen) to fetch radars from the provider on the other network,
  -- and back. West of x 0, so it comes out of the west mouth at negative x, where the game rounds
  -- positions towards the portal: one that appeared touching the portal's tile was off road there
  -- and found no way on (the owner's save, November 8, 2026).
  local tunnel = {
    provider = depot(surface, "provider", free(surface, -70.5, -50.5)[1], -50.5),
    request = depot(surface, "request", free(surface, -44.5, -50.5)[1], -50.5),
  }
  lay_road(surface, -71, -49, -63, -49)
  lay_road(surface, -54, -49, -45, -49)
  if script.active_mods.AsphaltRoadsPatched then
    surface.set_tiles({
      { name = ASPHALT, position = { -63, -49 } },
      { name = marked_asphalt(), position = { -54, -49 } },
    })
  end
  for x = -60, -57 do
    for y = -51, -47 do
      surface.create_entity({ name = "stone-wall", position = { x + 0.5, y + 0.5 }, force = "player" })
    end
  end
  -- Each one tile wide and two deep (tiles -62 to -61 and -56 to -55), its mouth on the road.
  tunnel.west = surface.create_entity({
    name = TUNNEL,
    position = { -61, -48.5 },
    direction = defines.direction.west,
    force = "player",
    raise_built = true,
  })
  tunnel.east = surface.create_entity({
    name = TUNNEL,
    position = { -55, -48.5 },
    direction = defines.direction.east,
    force = "player",
    raise_built = true,
  })
  assert(tunnel.provider.insert({ name = "radar", count = 10 }) == 10, "radar: cannot stock")
  assert(remote.call("jatz-distribution", "set_request", tunnel.request, "radar", 10), "radar: request refused")
  deliveries.tunnel = tunnel
  -- The same east of x 0, but with a road round the walls too (south, along y -59): one road
  -- network, 8 tiles longer by road than through the tunnel. A tunnel counts as road, so the
  -- freighter goes under, there and back, and never drives round (the owner's report, November
  -- 13, 2026: the road round always won).
  local shortcut = {
    provider = depot(surface, "provider", free(surface, 30.5, -64.5)[1], -64.5),
    request = depot(surface, "request", free(surface, 56.5, -64.5)[1], -64.5),
  }
  assert(
    surface.count_entities_filtered({ area = { { 35, -60 }, { 52, -58 } } }) == 0,
    "shortcut: something stands where the road round goes"
  )
  lay_road(surface, 30, -63, 38, -63)
  lay_road(surface, 47, -63, 56, -63)
  lay_road(surface, 35, -63, 35, -59)
  lay_road(surface, 35, -59, 51, -59)
  lay_road(surface, 51, -63, 51, -59)
  for x = 41, 44 do
    for y = -65, -61 do
      surface.create_entity({ name = "stone-wall", position = { x + 0.5, y + 0.5 }, force = "player" })
    end
  end
  for _, mouth in ipairs({ { 40, defines.direction.west }, { 46, defines.direction.east } }) do
    surface.create_entity({
      name = TUNNEL,
      position = { mouth[1], -62.5 },
      direction = mouth[2],
      force = "player",
      raise_built = true,
    })
  end
  local joined = false
  for _, tile in pairs(surface.get_connected_tiles({ 31, -63 }, { ROAD, "jatz-depot-road" })) do
    joined = joined or (tile.x == 56 and tile.y == -63)
  end
  assert(joined, "shortcut: the road round doesn't join the two sides")
  assert(shortcut.provider.insert({ name = "small-lamp", count = 10 }) == 10, "lamp: cannot stock")
  assert(remote.call("jatz-distribution", "set_request", shortcut.request, "small-lamp", 10), "lamp: request refused")
  deliveries.shortcut = shortcut
  -- Two tunnels one after the other on one road network (the owner, November 14, 2026: no penalty
  -- for going under, even several in series): road at y -73 from the provider (x 20) to the first
  -- tunnel's west mouth (x 28), the one tile x 37 between the two tunnels, and from the second's
  -- east mouth (x 46) to the request depot (x 56); every part also joined by a road round to the
  -- north (y -78, and x 37 up to it). Through both is 36 tiles; any way using the road round, 46 or
  -- more. The freighter goes under at both outer mouths and the middle one, and never drives round.
  assert(
    surface.count_entities_filtered({ area = { { 18, -80 }, { 58, -70 } } }) == 0,
    "series: something stands where the tunnels go"
  )
  local series = {
    provider = depot(surface, "provider", free(surface, 20.5, -74.5)[1], -74.5),
    request = depot(surface, "request", free(surface, 56.5, -74.5)[1], -74.5),
  }
  lay_road(surface, 20, -73, 28, -73)
  lay_road(surface, 37, -73, 37, -78)
  lay_road(surface, 46, -73, 56, -73)
  lay_road(surface, 24, -73, 24, -78)
  lay_road(surface, 24, -78, 52, -78)
  lay_road(surface, 52, -78, 52, -73)
  for _, walls in ipairs({ 31, 40 }) do
    for x = walls, walls + 3 do
      for y = -75, -71 do
        surface.create_entity({ name = "stone-wall", position = { x + 0.5, y + 0.5 }, force = "player" })
      end
    end
  end
  for _, mouth in ipairs({
    { 30, defines.direction.west },
    { 36, defines.direction.east },
    { 39, defines.direction.west },
    { 45, defines.direction.east },
  }) do
    surface.create_entity({
      name = TUNNEL,
      position = { mouth[1], -72.5 },
      direction = mouth[2],
      force = "player",
      raise_built = true,
    })
  end
  assert(series.provider.insert({ name = "medium-electric-pole", count = 10 }) == 10, "series: cannot stock")
  assert(
    remote.call("jatz-distribution", "set_request", series.request, "medium-electric-pole", 10),
    "series: request refused"
  )
  series.under = {}
  deliveries.series = series
  local biter = surface.create_entity({ name = "medium-biter", position = { 1.5, 66.5 }, force = "enemy" })
  biter.commandable.set_command({ type = defines.command.stop, distraction = defines.distraction.none })
  deliveries.runover.biter_id = biter.unit_number
  deliveries.runover.bystander =
    surface.create_entity({ name = "character", position = { 5.5, 66.5 }, force = "player" })
  -- On a second road, behemoth biters are set on a freighter as it drives out: they destroy it,
  -- with any cargo it has loaded, and it explodes and leaves a wreck where it dies. Its depot
  -- asks robots for a replacement, which the roboport's robots bring. Its other freighters fill
  -- the request from the provider's other 10.
  deliveries.ambush = pair(-9, 54, 20, "copper-ore", 20, 10)
  -- Buffer depots, on one road (loading zones at y -25): a provider (100 copper cable), a request
  -- depot 10 tiles away set to request from buffer depots, a buffer depot right beside it asking
  -- for 15, and a buffer depot 20 tiles away holding 30 with no request of its own. The request
  -- depot takes its 20 from the farther buffer, not the nearer provider; the asking buffer fills
  -- from the provider only, never from the other buffer.
  local buffering = {
    provider = depot(surface, "provider", -66.5, -26.5),
    request = depot(surface, "request", -56.5, -26.5, 2),
    filling = depot(surface, "buffer", -46.5, -26.5, 2),
    stocked = depot(surface, "buffer", -36.5, -26.5, 0),
  }
  lay_road(surface, -67, -25, -37, -25)
  assert(buffering.provider.insert({ name = "copper-cable", count = 100 }) == 100, "cable: cannot stock")
  assert(buffering.stocked.insert({ name = "copper-cable", count = 30 }) == 30, "cable: cannot stock buffer")
  assert(remote.call("jatz-distribution", "set_request", buffering.request, "copper-cable", 20), "cable: refused")
  assert(remote.call("jatz-distribution", "set_from_buffers", buffering.request, true), "from buffers: refused")
  -- A request above what an item depot's slots hold is a full chest of the item: with this mod's
  -- slot settings (settings-updates.lua), 56 stacks of copper cable (200 each) for a buffer depot,
  -- and 52 of nuclear reactors (10 each) for a request depot.
  assert(remote.call("jatz-distribution", "set_request", buffering.filling, "copper-cable", 1000000), "cable: refused")
  result.item_buffer_request_capped = remote.call("jatz-distribution", "get_request", buffering.filling).count
  assert(remote.call("jatz-distribution", "set_request", buffering.request, "nuclear-reactor", 1000000), "reactor")
  result.item_request_capped = remote.call("jatz-distribution", "get_request", buffering.request).count
  assert(remote.call("jatz-distribution", "set_request", buffering.request, "copper-cable", 20), "cable: refused")
  assert(remote.call("jatz-distribution", "set_request", buffering.filling, "copper-cable", 15), "buffer: refused")
  result.buffer_has_no_from_buffers = remote.call("jatz-distribution", "set_from_buffers", buffering.filling, true)
  deliveries.buffering = buffering
  -- On a separate road for each kind, a central buffer empties the middle buffer, which refills
  -- from the local one. The local and its equal-priority neighbour cannot pull stock back down.
  do
    local area = game.create_surface("jatz-buffer-priority", { width = 96, height = 96 })
    area.request_to_generate_chunks({ 0, 0 }, 2)
    area.force_generate_chunk_requests()
    for _, object in pairs(area.find_entities()) do
      object.destroy()
    end
    local tiles = {}
    for x = -40, 40 do
      for y = -20, 20 do
        tiles[#tiles + 1] = { name = "concrete", position = { x, y } }
      end
    end
    area.set_tiles(tiles)
    deliveries.upward = {}
    for index, fluid in ipairs({ false, true }) do
      local role, item, amount =
        fluid and "liquid-buffer" or "buffer", fluid and "water" or "iron-plate", fluid and 300 or 20
      local y = index * 10 - 15.5
      local row = { fluid = fluid, item = item, amount = amount, depots = {} }
      for n, priority in ipairs({ 2, 5, 8, 2 }) do
        local buffer = depot(area, role, -30.5 + (n - 1) * 20, y, 0)
        assert(remote.call("jatz-distribution", "add_freighters", buffer, 1) == 1)
        assert(remote.call("jatz-distribution", "set_priority", buffer, priority))
        assert(remote.call("jatz-distribution", "set_request", buffer, item, amount))
        if n <= 2 then
          if fluid then
            assert(buffer.insert_fluid({ name = item, amount = amount, temperature = 80 }) == amount)
          else
            assert(buffer.insert({ name = item, count = amount }) == amount)
          end
        end
        row.depots[n] = buffer
      end
      lay_road(area, -31, math.floor(y) + 2, 30, math.floor(y) + 2)
      deliveries.upward[index] = row
    end
    -- An ordinary requester pickup survives its home being upgraded to a buffer on the way.
    -- The equal default priorities would forbid a newly dispatched buffer-to-buffer trip.
    local pickup = {
      home = depot(area, "request", -10.5, 15.5, 1),
      source = depot(area, "buffer", -30.5, 15.5),
    }
    assert(pickup.source.insert({ name = "wood", count = 20 }) == 20)
    assert(remote.call("jatz-distribution", "set_request", pickup.home, "wood", 10))
    lay_road(area, -31, 17, -10, 17)
    deliveries.swap_pickup = pickup
  end
  -- Priority, on one road (loading zones at y -25): a request depot for 10 stone, a provider 10
  -- tiles away at priority 2 and one 30 tiles away at priority 9, each holding 20. The freighter
  -- goes to the farther one, for its higher priority.
  local prioritised = {
    request = depot(surface, "request", 20.5, -26.5, 1),
    near = depot(surface, "provider", 30.5, -26.5),
    far = depot(surface, "provider", 50.5, -26.5),
  }
  lay_road(surface, 20, -25, 50, -25)
  assert(prioritised.near.insert({ name = "stone", count = 20 }) == 20, "stone: cannot stock")
  assert(prioritised.far.insert({ name = "stone", count = 20 }) == 20, "stone: cannot stock")
  result.priority_default = remote.call("jatz-distribution", "get_priority", prioritised.near)
  assert(remote.call("jatz-distribution", "set_priority", prioritised.near, 2), "priority: refused")
  assert(remote.call("jatz-distribution", "set_priority", prioritised.far, 9), "priority: refused")
  result.request_has_no_priority = remote.call("jatz-distribution", "set_priority", prioritised.request, 9)
  assert(remote.call("jatz-distribution", "set_request", prioritised.request, "stone", 10), "stone: refused")
  deliveries.prioritised = prioritised
  -- Full loads only, on one road (loading zones at y -5): a request depot set to it asks for 30
  -- iron chests, less than a freighter load, so a full load is all 30; a provider 10 tiles away
  -- holds 10 and one 24 tiles away 40. The freighter passes the nearer one by and fetches all 30
  -- from the farther one in one trip.
  local full_loads = {
    request = depot(surface, "request", 20.5, -6.5, 1),
    near = depot(surface, "provider", 30.5, -6.5),
    far = depot(surface, "provider", 44.5, -6.5),
  }
  lay_road(surface, 20, -5, 44, -5)
  assert(full_loads.near.insert({ name = "iron-chest", count = 10 }) == 10, "chests: cannot stock")
  assert(full_loads.far.insert({ name = "iron-chest", count = 40 }) == 40, "chests: cannot stock")
  result.full_loads_default = remote.call("jatz-distribution", "get_full_loads", full_loads.request)
  assert(remote.call("jatz-distribution", "set_full_loads", full_loads.request, true), "full loads: refused")
  result.provider_has_no_full_loads = remote.call("jatz-distribution", "set_full_loads", full_loads.near, true)
  assert(remote.call("jatz-distribution", "set_request", full_loads.request, "iron-chest", 30), "chests: refused")
  deliveries.full_loads = full_loads
  -- The buffer takes a 35-item load from the farther source. The 20 at the nearer source and the
  -- 15 still wanted after delivery are both below its 30-item minimum.
  local minimum_item = "advanced-circuit"
  local minimum_load = {
    request = depot(surface, "buffer", 20.5, -20.5, 1),
    near = depot(surface, "provider", 30.5, -20.5),
    far = depot(surface, "provider", 44.5, -20.5),
    item = minimum_item,
  }
  lay_road(surface, 20, -19, 44, -19)
  assert(minimum_load.near.insert({ name = minimum_item, count = 20 }) == 20, "minimum load: near stock")
  assert(minimum_load.far.insert({ name = minimum_item, count = 35 }) == 35, "minimum load: far stock")
  assert(
    remote.call("jatz-distribution", "set_full_loads", minimum_load.request, true),
    "minimum load: full-load preference"
  )
  assert(remote.call("jatz-distribution", "set_minimum_load", minimum_load.request, 30), "minimum load: threshold")
  assert(
    remote.call("jatz-distribution", "set_request", minimum_load.request, minimum_item, 50),
    "minimum load: request"
  )
  deliveries.minimum_load = minimum_load
  -- Liquid depots, on one road (loading zones at y -35): a liquid request depot with 3 freighters
  -- asks for 1200 water from a liquid provider holding 2000, 750 a freighter.
  local liquid = {
    request = depot(surface, "liquid-request", 20.5, -36.5),
    provider = depot(surface, "liquid-provider", 30.5, -36.5),
  }
  lay_road(surface, 20, -35, 30, -35)
  assert(liquid.provider.insert_fluid({ name = "water", amount = 2000 }) == 2000, "water: cannot stock")
  assert(remote.call("jatz-distribution", "add_freighters", liquid.request, 3) == 3, "liquid: no freighters")
  result.liquid_refuses_items = remote.call("jatz-distribution", "set_request", liquid.request, "iron-plate", 10)
  result.item_depot_refuses_fluids = remote.call("jatz-distribution", "set_request", prioritised.request, "water", 10)
  -- A request above the tank's size is its size: 35,000 for a liquid request, 15,000 for a liquid
  -- buffer here (settings-updates.lua).
  assert(remote.call("jatz-distribution", "set_request", liquid.request, "water", 1000000), "water: refused")
  result.liquid_request_capped = remote.call("jatz-distribution", "get_request", liquid.request).count
  assert(remote.call("jatz-distribution", "set_request", liquid.request, "water", 1200), "water: refused")
  result.truck_chests = #surface.find_entities_filtered({ name = "jatz-truck-chest", position = { 20.5, -36.5 } })
  result.provider_truck_chests =
    #surface.find_entities_filtered({ name = "jatz-truck-chest", position = { 30.5, -36.5 } })
  deliveries.liquid = liquid
  -- Liquid buffers (loading zones at y -45): a liquid request depot set to request from buffer
  -- depots asks for 300 steam; a liquid provider 10 tiles away holds 1000 at 165 degrees, a liquid
  -- buffer 30 tiles away 1000 at 500 degrees. The steam comes from the buffer, still at 500.
  local steam = {
    request = depot(surface, "liquid-request", 20.5, -46.5),
    provider = depot(surface, "liquid-provider", 30.5, -46.5),
    buffer = depot(surface, "liquid-buffer", 50.5, -46.5),
  }
  lay_road(surface, 20, -45, 50, -45)
  assert(steam.provider.insert_fluid({ name = "steam", amount = 1000, temperature = 165 }) == 1000, "steam")
  assert(steam.buffer.insert_fluid({ name = "steam", amount = 1000, temperature = 500 }) == 1000, "hot steam")
  assert(remote.call("jatz-distribution", "set_request", steam.buffer, "steam", 1000000), "buffer: refused")
  result.liquid_buffer_request_capped = remote.call("jatz-distribution", "get_request", steam.buffer).count
  assert(remote.call("jatz-distribution", "set_request", steam.buffer, nil), "buffer: not cleared")
  assert(remote.call("jatz-distribution", "add_freighters", steam.request, 1) == 1, "steam: no freighters")
  assert(remote.call("jatz-distribution", "set_from_buffers", steam.request, true), "steam: from buffers refused")
  assert(remote.call("jatz-distribution", "set_request", steam.request, "steam", 300), "steam: refused")
  deliveries.steam = steam
  -- Liquid fallback (loading zones at y -15): a liquid request depot NOT set to request from
  -- buffer depots asks for 300 crude oil; the liquid provider 10 tiles away is empty, and a liquid
  -- buffer 30 tiles away holds 1000. With no provider able to supply it, the oil comes from the
  -- buffer.
  local fallback = {
    request = depot(surface, "liquid-request", 20.5, -16.5),
    provider = depot(surface, "liquid-provider", 30.5, -16.5),
    buffer = depot(surface, "liquid-buffer", 50.5, -16.5),
  }
  lay_road(surface, 20, -15, 50, -15)
  assert(fallback.buffer.insert_fluid({ name = "crude-oil", amount = 1000 }) == 1000, "oil: cannot stock buffer")
  assert(remote.call("jatz-distribution", "add_freighters", fallback.request, 1) == 1, "oil: no freighters")
  result.fallback_from_buffers = remote.call("jatz-distribution", "get_from_buffers", fallback.request)
  assert(remote.call("jatz-distribution", "set_request", fallback.request, "crude-oil", 300), "oil: refused")
  deliveries.fallback = fallback
  -- Freighter storage (loading zones at y -35, east of the liquid depots above): a liquid request
  -- depot with its 35,000 tank full (settings-updates.lua) and 50 freighters of 750 uses them as
  -- storage, so it can hold, and asks for, 37,500 water. All 2,000 a liquid provider 10 tiles
  -- away holds comes though the tank is full, and waits in its parked freighters.
  local stored = {
    request = depot(surface, "liquid-request", table.unpack(free(surface, 70.5, -36.5))),
    provider = depot(surface, "liquid-provider", table.unpack(free(surface, 80.5, -36.5))),
  }
  lay_road(surface, 70, -35, 80, -35)
  assert(stored.request.insert_fluid({ name = "water", amount = 35000 }) == 35000, "stored: cannot fill the tank")
  assert(stored.provider.insert_fluid({ name = "water", amount = 2000 }) == 2000, "stored: cannot stock")
  assert(remote.call("jatz-distribution", "add_freighters", stored.request, 50) == 50, "stored: no freighters")
  assert(remote.call("jatz-distribution", "set_request", stored.request, "water", 1000000), "stored: refused")
  result.storage_request_before = remote.call("jatz-distribution", "get_request", stored.request).count
  result.storage_default = remote.call("jatz-distribution", "get_freighter_storage", stored.request)
  assert(remote.call("jatz-distribution", "set_freighter_storage", stored.request, true), "stored: not set")
  result.storage_request = remote.call("jatz-distribution", "get_request", stored.request).count
  deliveries.stored = stored
  -- Fuel (loading zones at y 66). Each request depot has one freighter, its tank set low.
  -- * fuelled: fuel for 10 tiles and a provider 20 tiles east: it first drives 4 tiles west to a
  --   Fuel depot holding coal, fills up (5 coal for 20 MJ), then fetches 10 iron ore.
  -- * liquid_fuelled: the same with a Fuel depot holding 100 petroleum gas, which the mod makes
  --   burn at 0.4 MJ (data-final-fixes.lua): it takes 50, and fetches 10 copper ore.
  -- * dry: an empty tank, and the only Fuel depot on its road holds stone. The freighter can't
  --   reach the provider and stays home (status no-fuel), until coal is put in that Fuel depot
  --   (tick 300): then it sets off at once (delivering by tick 420), crawls there, fills up, and
  --   fetches 10 sulfur.
  local fuelled = {
    fuel = depot(surface, "fuel", -70.5, 64.5),
    request = depot(surface, "request", -66.5, 64.5, 1),
    provider = depot(surface, "provider", -46.5, 64.5),
  }
  lay_road(surface, -71, 66, -47, 66)
  assert(fuelled.fuel.insert({ name = "coal", count = 10 }) == 10, "fuel: cannot stock coal")
  assert(fuelled.provider.insert({ name = "iron-ore", count = 20 }) == 20, "ore: cannot stock")
  assert(remote.call("jatz-distribution", "set_freighter_fuel", fuelled.request, 100000) == 1, "fuel: not set")
  assert(remote.call("jatz-distribution", "set_request", fuelled.request, "iron-ore", 10), "ore: refused")
  deliveries.fuelled = fuelled
  local liquid_fuelled = {
    fuel = depot(surface, "fuel", -40.5, 64.5),
    request = depot(surface, "request", -34.5, 64.5, 1),
    provider = depot(surface, "provider", -24.5, 64.5),
  }
  lay_road(surface, -41, 66, -25, 66)
  liquid_fuelled.tank = surface.find_entity(FUEL_TANK, liquid_fuelled.fuel.position)
  assert(liquid_fuelled.tank.insert_fluid({ name = "petroleum-gas", amount = 100 }) == 100, "fuel: no gas")
  assert(liquid_fuelled.provider.insert({ name = "copper-ore", count = 20 }) == 20, "copper ore: cannot stock")
  assert(remote.call("jatz-distribution", "set_freighter_fuel", liquid_fuelled.request, 100000) == 1, "not set")
  assert(remote.call("jatz-distribution", "set_request", liquid_fuelled.request, "copper-ore", 10), "refused")
  deliveries.liquid_fuelled = liquid_fuelled
  local dry = {
    request = depot(surface, "request", -14.5, 64.5, 1),
    fuel = depot(surface, "fuel", -10.5, 64.5),
    provider = depot(surface, "provider", 5.5, 64.5),
  }
  lay_road(surface, -15, 66, 5, 66)
  assert(dry.fuel.insert({ name = "stone", count = 10 }) == 10, "dry: cannot stock stone")
  assert(dry.provider.insert({ name = "sulfur", count = 20 }) == 20, "sulfur: cannot stock")
  assert(remote.call("jatz-distribution", "set_freighter_fuel", dry.request, 0) == 1, "dry: not set")
  assert(remote.call("jatz-distribution", "set_request", dry.request, "sulfur", 10), "sulfur: refused")
  deliveries.dry = dry
  -- Freighters, one after another, from more than one provider: a request depot with 5 freighters
  -- asks for 60 iron sticks; the provider 10 tiles away has 30, the one 30 tiles away 40.
  local multi = {
    request = depot(surface, "request", -66.5, 28.5, 5),
    near = depot(surface, "provider", -56.5, 28.5),
    far = depot(surface, "provider", -36.5, 28.5),
    seen = {},
  }
  lay_road(surface, -67, 30, -37, 30)
  assert(multi.near.insert({ name = "iron-stick", count = 30 }) == 30, "sticks: cannot stock")
  assert(multi.far.insert({ name = "iron-stick", count = 40 }) == 40, "sticks: cannot stock")
  assert(remote.call("jatz-distribution", "set_request", multi.request, "iron-stick", 60), "sticks: refused")
  deliveries.multi = multi
  -- A provider keeping a minimum: 30 iron chests, switched on only while it holds more than 25 (its
  -- own contents), with two request depots for 10 each on its road. Once one freighter has
  -- promised 10, the 20 left would not be more than 25, so the other depot sends none: the
  -- provider keeps 20, and 10 are delivered in all.
  local minimum = {
    first = depot(surface, "request", 0.5, 74.5, 1),
    second = depot(surface, "request", 10.5, 74.5, 1),
    provider = depot(surface, "provider", 20.5, 74.5),
  }
  lay_road(surface, 0, 76, 20, 76)
  assert(minimum.provider.insert({ name = "iron-chest", count = 30 }) == 30, "minimum: cannot stock")
  assert(
    remote.call(
      "jatz-distribution",
      "set_circuit",
      minimum.provider,
      true,
      { first_signal = { type = "item", name = "iron-chest" }, comparator = ">", constant = 25 },
      "contents"
    ),
    "minimum: condition refused"
  )
  for _, name in ipairs({ "first", "second" }) do
    assert(remote.call("jatz-distribution", "set_request", minimum[name], "iron-chest", 10), "minimum: refused")
  end
  deliveries.minimum = minimum
  -- No freighters: nothing is sent, and the depot says so.
  -- Circuit conditions and the road network monitor (loading zones at y 39). On one road: a
  -- request depot for 10 stone walls, a provider holding 20 switched off by a combinator until
  -- tick 300 (signal-A > 0), a liquid provider holding 1000 water, and a monitor beside the road.
  -- On another: a request depot for 10 small lamps, switched off by a combinator until tick 300
  -- (signal-B > 0), and a provider holding them.
  local function combinator(x, y, target)
    local entity = surface.create_entity({ name = "constant-combinator", position = { x, y }, force = "player" })
    local red = defines.wire_connector_id.circuit_red
    assert(target.get_wire_connector(red, true).connect_to(entity.get_wire_connector(red, true), false), "no wire")
    entity.get_or_create_control_behavior().add_section()
    return entity
  end
  local circuit = {
    request = depot(surface, "request", 0.5, 37.5, 1),
    gated = depot(surface, "provider", 10.5, 37.5),
    water = depot(surface, "liquid-provider", 20.5, 37.5),
    lamps = depot(surface, "request", 30.5, 37.5, 1),
    lamp_provider = depot(surface, "provider", 40.5, 37.5),
  }
  lay_road(surface, 0, 39, 20, 39)
  if script.active_mods.AsphaltRoadsPatched then
    surface.set_tiles({
      { name = ASPHALT, position = { 0, 39 } },
      { name = ASPHALT, position = { 5, 39 } },
      { name = marked_asphalt(), position = { 8, 39 } },
    })
  end
  lay_road(surface, 30, 39, 40, 39)
  assert(circuit.gated.insert({ name = "stone-wall", count = 20 }) == 20, "walls: cannot stock")
  assert(circuit.water.insert_fluid({ name = "water", amount = 1000 }) == 1000, "water: cannot stock")
  assert(circuit.lamp_provider.insert({ name = "small-lamp", count = 10 }) == 10, "lamps: cannot stock")
  circuit.switch_a = combinator(13.5, 40.5, circuit.gated)
  circuit.switch_b = combinator(33.5, 40.5, circuit.lamps)
  local function signal(name)
    return { type = "virtual", name = name }
  end
  assert(
    remote.call(
      "jatz-distribution",
      "set_circuit",
      circuit.gated,
      true,
      { first_signal = signal("signal-A"), comparator = ">", constant = 0 }
    ),
    "provider condition refused"
  )
  assert(
    remote.call(
      "jatz-distribution",
      "set_circuit",
      circuit.lamps,
      true,
      { first_signal = signal("signal-B"), comparator = ">", constant = 0 }
    ),
    "request condition refused"
  )
  result.circuit_refused_elsewhere = remote.call("jatz-distribution", "set_circuit", circuit.switch_a, true, {})
  assert(remote.call("jatz-distribution", "set_request", circuit.request, "stone-wall", 10), "walls: refused")
  assert(remote.call("jatz-distribution", "set_request", circuit.lamps, "small-lamp", 10), "lamps: refused")
  -- The monitor, beside the first road, wired to a pole so its signals can be read.
  circuit.monitor =
    surface.create_entity({ name = MONITOR, position = { 5.5, 40.5 }, force = "player", raise_built = true })
  local pole = surface.create_entity({ name = "medium-electric-pole", position = { 7.5, 41.5 }, force = "player" })
  local red = defines.wire_connector_id.circuit_red
  assert(
    circuit.monitor.get_wire_connector(red, true).connect_to(pole.get_wire_connector(red, true), false),
    "monitor: no wire"
  )
  result.monitor_operable = circuit.monitor.operable
  -- Two more monitors on the same road, reading what request depots hold and what they still need.
  circuit.readings = {}
  for reading, x in pairs({ requests = 9.5, needs = 11.5 }) do
    local monitor =
      surface.create_entity({ name = MONITOR, position = { x, 40.5 }, force = "player", raise_built = true })
    assert(remote.call("jatz-distribution", "set_monitor_reading", monitor, reading), reading .. ": refused")
    circuit.readings[reading] = monitor
  end
  -- Copy and Paste settings from a constant combinator switched off, whose section is multiplied by
  -- 3 and belongs to a named group another combinator shares (signal-A = 123), onto a monitor on
  -- the same road: the monitor must show its own reading, and the group must stay as it is.
  circuit.pasted =
    surface.create_entity({ name = MONITOR, position = { 17.5, 40.5 }, force = "player", raise_built = true })
  circuit.grouped = {}
  for index, x in ipairs({ 17.5, 19.5 }) do
    local grouped = surface.create_entity({ name = "constant-combinator", position = { x, 43.5 }, force = "player" })
    local behavior = grouped.get_or_create_control_behavior()
    local section = behavior.get_section(1) or behavior.add_section()
    section.group = "jatz-check shared"
    if index == 1 then
      section.filters = {
        { value = { type = "virtual", name = "signal-A", quality = "normal", comparator = "=" }, min = 123 },
      }
      section.multiplier = 3
      behavior.enabled = false
    end
    circuit.grouped[index] = grouped
  end
  circuit.pasted.copy_settings(circuit.grouped[1])
  result.monitor_readings_refused = remote.call("jatz-distribution", "set_monitor_reading", circuit.monitor, "all")
  result.monitor_reading_default = remote.call("jatz-distribution", "get_monitor_reading", circuit.monitor)
  deliveries.circuit = circuit
  -- What a condition reads (loading zones at y 39, x 50 to 62). On one road, three providers:
  -- "wired" holding 300 wood, wired red to "remote" holding 2800; and "monitored" holding 300,
  -- wired green to a road network monitor beside the road. Both read the circuit network for
  -- wood > 3000, which must not hold: their own wood is on their wire (a depot sends its contents,
  -- and the monitor counts the depots switched on), and is left out. Off the road, "own" holding
  -- 200 wood reads its own contents, with no wire.
  local modes = {
    wired = depot(surface, "provider", 50.5, 37.5),
    remote = depot(surface, "provider", 56.5, 37.5),
    monitored = depot(surface, "provider", 62.5, 37.5),
    own = depot(surface, "provider", 55.5, 33.5),
  }
  lay_road(surface, 50, 39, 62, 39)
  for name, count in pairs({ wired = 300, remote = 2800, monitored = 300, own = 200 }) do
    assert(modes[name].insert({ name = "wood", count = count }) == count, name .. ": cannot stock wood")
  end
  modes.monitor =
    surface.create_entity({ name = MONITOR, position = { 59.5, 40.5 }, force = "player", raise_built = true })
  local green = defines.wire_connector_id.circuit_green
  assert(modes.wired.get_wire_connector(red, true).connect_to(modes.remote.get_wire_connector(red, true), false))
  assert(
    modes.monitored.get_wire_connector(green, true).connect_to(modes.monitor.get_wire_connector(green, true), false)
  )
  local wood = { type = "item", name = "wood" }
  for _, name in ipairs({ "wired", "monitored" }) do
    assert(
      remote.call(
        "jatz-distribution",
        "set_circuit",
        modes[name],
        true,
        { first_signal = wood, comparator = ">", constant = 3000 },
        "network"
      ),
      name .. ": condition refused"
    )
  end
  assert(
    remote.call(
      "jatz-distribution",
      "set_circuit",
      modes.own,
      true,
      { first_signal = wood, comparator = ">", constant = 100 },
      "contents"
    ),
    "own: condition refused"
  )
  result.circuit_mode_refused = remote.call("jatz-distribution", "set_circuit", modes.own, true, nil, "both")
  deliveries.modes = modes
  -- Another force's provider holding 50 copper plates on the same road: left out, until its force
  -- merges into the player's at tick 299, with no road or depot changing (Pullfrog's review of
  -- 08bed57).
  -- A provider holding 100 iron plates and a monitor beside its road, wired red (x -62 to -54, y
  -- 34 to 39). At tick 301, after the monitor counted it at 300, the provider reads the network
  -- for iron plate > 0, and the monitor is cloned, the clone wired to it too. Before any update,
  -- the clone must put nothing on the wire: the provider's own 100 and the monitor's count of it
  -- are all there is (Pullfrog's review of 99acef3).
  deliveries.cloning = { provider = depot(surface, "provider", -60.5, 35.5) }
  lay_road(surface, -61, 37, -55, 37)
  assert(deliveries.cloning.provider.insert({ name = "iron-plate", count = 100 }) == 100, "cloning: cannot stock")
  deliveries.cloning.monitor =
    surface.create_entity({ name = MONITOR, position = { -57.5, 38.5 }, force = "player", raise_built = true })
  assert(
    deliveries.cloning.provider
      .get_wire_connector(defines.wire_connector_id.circuit_red, true)
      .connect_to(deliveries.cloning.monitor.get_wire_connector(defines.wire_connector_id.circuit_red, true), false),
    "cloning: no wire"
  )
  local other = game.forces["jatz-check-other"] or game.create_force("jatz-check-other")
  modes.foreign = surface.create_entity({
    name = "jatz-provider-depot",
    position = { 53.5, 37.5 },
    force = other,
    raise_built = true,
  })
  assert(modes.foreign.insert({ name = "copper-plate", count = 50 }) == 50, "foreign: cannot stock copper")
  -- Conditions the game's own entities evaluate (x -30 to -15, y 34 to 41): for each case a red and
  -- a green constant combinator, wired to a powered lamp and to a provider depot, both given the
  -- same condition. A wildcard compared with a signal leaves that signal out, and red and green add
  -- up as signed 32-bit values (Pullfrog's review of bef0020).
  local virtual = function(name)
    return { type = "virtual", name = name }
  end
  local MAX = 2147483647
  local cases = {
    anything_ge_b = { green = { ["signal-B"] = 1 }, first = "signal-anything", comparator = "≥", second = "signal-B" },
    everything_gt_b = {
      green = { ["signal-B"] = 1 },
      first = "signal-everything",
      comparator = ">",
      second = "signal-B",
    },
    overflow = { red = { ["signal-A"] = MAX }, green = { ["signal-A"] = 1 }, first = "signal-A", comparator = ">" },
    wildcard_wrap = {
      red = { ["signal-A"] = MAX },
      green = { ["signal-A"] = MAX },
      first = "signal-anything",
      comparator = "<",
    },
  }
  surface.create_entity({ name = "substation", position = { -24, 32 }, force = "player" })
  surface.create_entity({ name = "electric-energy-interface", position = { -27, 31 }, force = "player" })
  deliveries.parity = {}
  local x = -30
  for _, name in ipairs({ "anything_ge_b", "everything_gt_b", "overflow", "wildcard_wrap" }) do
    local case = cases[name]
    local lamp = surface.create_entity({ name = "small-lamp", position = { x + 0.5, 36.5 }, force = "player" })
    local target = depot(surface, "provider", x + 1.5, 39.5)
    for offset, colour in ipairs({ "red", "green" }) do
      local wire = defines.wire_connector_id["circuit_" .. colour]
      local source =
        surface.create_entity({ name = "constant-combinator", position = { x + offset - 0.5, 34.5 }, force = "player" })
      local filters = {}
      for signal_name, count in pairs(case[colour] or {}) do
        filters[#filters + 1] =
          { value = { type = "virtual", name = signal_name, quality = "normal", comparator = "=" }, min = count }
      end
      local behavior = source.get_or_create_control_behavior();
      (behavior.get_section(1) or behavior.add_section()).filters = filters
      assert(source.get_wire_connector(wire, true).connect_to(lamp.get_wire_connector(wire, true), false))
      assert(lamp.get_wire_connector(wire, true).connect_to(target.get_wire_connector(wire, true), false))
    end
    local condition = {
      first_signal = virtual(case.first),
      comparator = case.comparator,
      second_signal = case.second and virtual(case.second) or nil,
      constant = 0,
    }
    local behavior = lamp.get_or_create_control_behavior()
    behavior.circuit_enable_disable = true
    behavior.circuit_condition = condition
    assert(remote.call("jatz-distribution", "set_circuit", target, true, condition, "network"), name)
    deliveries.parity[name] = { lamp = lamp, depot = target }
    x = x + 4
  end
  deliveries.no_trucks = depot(surface, "request", -20.5, 28.5, 0)
  assert(remote.call("jatz-distribution", "set_request", deliveries.no_trucks, "wood", 5), "wood: refused")
  -- Freighters put in a request depot's chest move into its slot.
  deliveries.absorbing = depot(surface, "request", -12.5, 28.5, 0)
  assert(deliveries.absorbing.insert({ name = FREIGHTER, count = 2 }) == 2, "cannot put freighters in the chest")
  -- A request depot destroyed leaves its freighters on the ground: a full slot (3, plus 97 added),
  -- and 2 put in its chest that can't move into the full slot.
  deliveries.dying = depot(surface, "request", 60.5, 28.5, 3)
  assert(deliveries.dying.insert({ name = FREIGHTER, count = 2 }) == 2, "cannot put freighters in the chest")
  -- Freighters requested as from remote view: construction robots bring them from storage into the
  -- depot's chest, and they move into its slot. A powered roboport with robots, a storage chest
  -- with 5 freighters, and a request depot holding 1.
  local port = surface.create_entity({ name = "roboport", position = { 20, 30 }, force = "player" })
  port.get_inventory(defines.inventory.roboport_robot).insert({ name = "construction-robot", count = 10 })
  surface.create_entity({ name = "electric-energy-interface", position = { 26, 30 }, force = "player" })
  surface.create_entity({ name = "medium-electric-pole", position = { 23.5, 30.5 }, force = "player" })
  deliveries.store = surface.create_entity({ name = "storage-chest", position = { 20.5, 26.5 }, force = "player" })
  -- 5 for the request depot below, 2 for the liquid one, and 3 to replace the freighters
  -- destroyed on the road (deliveries.destroyed, deliveries.ambush and deliveries.changed).
  -- 3 more for the unloaded request depot below.
  deliveries.store.insert({ name = FREIGHTER, count = 13 })
  -- Repair packs, and a damaged freighter standing on a road tile within the robots' reach: robots
  -- repair freighters as they do the player's other entities.
  deliveries.store.insert({ name = "repair-pack", count = 10 })
  lay_road(surface, 14, 36, 14, 36)
  assert(surface.count_entities_filtered({ area = { { 13, 35 }, { 16, 38 } } }) == 0, "patient: spot taken")
  deliveries.patient = surface.create_entity({ name = DRONE, position = { 14.5, 36.5 }, force = "player" })
  deliveries.patient.health = 100
  -- A request depot emptied by an inserter, as players unload them onto belts: the freighters
  -- robots bring it still reach its slot, none taken out by the inserter.
  deliveries.unloaded = depot(surface, "request", 38.5, 28.5, 0)
  local unloader = surface.create_entity({
    name = "burner-inserter",
    position = { 38.5, 26.5 },
    direction = defines.direction.south,
    force = "player",
  })
  -- It picks up from the depot (south of it) and drops into the chest north of it.
  if unloader.pickup_position.y < 26.5 then
    unloader.direction = defines.direction.north
  end
  assert(unloader.pickup_position.y > 27, "the unloader doesn't take from the depot")
  unloader.get_fuel_inventory().insert({ name = "coal", count = 5 })
  deliveries.unloaded_into =
    surface.create_entity({ name = "wooden-chest", position = { 38.5, 25.5 }, force = "player" })
  assert(remote.call("jatz-distribution", "request_freighters", deliveries.unloaded, 3) == 3, "unloaded: not requested")
  local remote_depot = depot(surface, "request", 30.5, 28.5, 1)
  deliveries.remote = remote_depot
  result.requested = remote.call("jatz-distribution", "request_freighters", remote_depot, 4)
  -- Never more than fits: 1 in the slot and 4 requested leave room for 95 of the 100 a depot holds.
  result.requested_beyond_limit = remote.call("jatz-distribution", "request_freighters", remote_depot, 200)
  result.cancelled = remote.call("jatz-distribution", "cancel_freighter_requests", remote_depot)
  result.requested_again = remote.call("jatz-distribution", "request_freighters", remote_depot, 3)
  -- Taking freighters away is cancellable too: the one marked goes back into the slot.
  result.removal_marked = remote.call("jatz-distribution", "remove_freighters", remote_depot, 1)
  result.removal_cancelled = remote.call("jatz-distribution", "cancel_freighter_removal", remote_depot)
  -- A liquid request depot (a storage tank, no chest): robots bring its 2 freighters into its
  -- truck chest, and they move into its slot.
  deliveries.liquid_remote = depot(surface, "liquid-request", 45.5, 28.5)
  result.liquid_requested = remote.call("jatz-distribution", "request_freighters", deliveries.liquid_remote, 2)
  -- Blueprints (and copy and paste) keep a request depot's request and freighters. Out of the
  -- roboport's reach, so requests stay pending to be counted. A depot asking for 7 wood, with 3
  -- freighters, is blueprinted, and a ghost from the blueprint is built.
  local source = depot(surface, "request", -66.5, -66.5, 3)
  assert(remote.call("jatz-distribution", "set_request", source, "wood", 7), "wood: refused")
  local holder = game.create_inventory(1)
  holder.insert({ name = "blueprint" })
  local blueprint = holder[1]
  local mapping =
    blueprint.create_blueprint({ surface = surface, force = "player", area = { { -68, -68 }, { -65, -65 } } })
  result.blueprinted = remote.call("jatz-distribution", "setup_blueprint", blueprint, mapping)
  local planned = blueprint.get_blueprint_entities()[1]
  result.blueprint_tag = planned.tags and planned.tags.jatz_request and planned.tags.jatz_request.item
  -- Freighters go by their tag, not an insert plan (whose item parametrising would offer to swap).
  result.blueprint_freighters = planned.tags and planned.tags.jatz_freighters
  result.blueprint_freighter_plan = planned.items ~= nil
  local revived
  for _, ghost in pairs(blueprint.build_blueprint({ surface = surface, force = "player", position = { -56.5, -66.5 } })) do
    -- (The depot built takes its request settings' ghost with it.)
    if ghost.valid then
      local _, entity = ghost.revive({ raise_revive = true })
      revived = entity or revived
    end
  end
  local copied = revived and remote.call("jatz-distribution", "get_request", revived)
  result.built_request = copied and (copied.item .. " x" .. copied.count) or "none"
  result.built_freighters_requested = revived and remote.call("jatz-distribution", "requested_freighters", revived)
  -- Blueprint parametrisation: the blueprint also holds the request and the freighters as request
  -- settings, which the game can parametrise. Changed as parametrising them to 11 iron plates and
  -- 5 freighters would, and pasted (the settings' ghost hands them to the depot's ghost and goes),
  -- robots build a depot asking for 11 iron plates, and for 5 freighters.
  local settings
  for _, entry in pairs(blueprint.get_blueprint_entities()) do
    if entry.name == "jatz-depot-settings" then
      settings = entry
    end
  end
  -- Decider conditions: the request compares its item to its amount, the freighters are a
  -- constant with no signal (so parametrising offers no item for them).
  local conditions = settings and settings.control_behavior.decider_conditions.conditions
  local wanted = conditions and conditions[1]
  result.blueprint_settings = wanted and wanted.first_signal and (wanted.first_signal.name .. " x" .. wanted.constant)
    or "none"
  local freighter_condition = conditions and conditions[2]
  result.blueprint_freighter_settings = freighter_condition
      and (freighter_condition.first_signal and freighter_condition.first_signal.name or "no signal") .. " x" .. freighter_condition.constant
    or "none"
  if wanted and freighter_condition then
    local entities = blueprint.get_blueprint_entities()
    for _, entry in pairs(entities) do
      if entry.name == "jatz-depot-settings" then
        local changed = entry.control_behavior.decider_conditions.conditions
        changed[1].first_signal.name = "iron-plate"
        changed[1].constant = 11
        changed[2].constant = 5
      end
    end
    blueprint.set_blueprint_entities(entities)
    local parametrised
    for _, ghost in
      pairs(blueprint.build_blueprint({
        surface = surface,
        force = "player",
        position = free(surface, -46.5, -70.5),
        raise_built = true,
      }))
    do
      if ghost.valid then
        local _, entity = ghost.revive({ raise_revive = true })
        parametrised = entity or parametrised
      end
    end
    local asked = parametrised and remote.call("jatz-distribution", "get_request", parametrised)
    result.parametrised_request = asked and (asked.item .. " x" .. asked.count) or "none"
    result.parametrised_freighters = parametrised
      and remote.call("jatz-distribution", "requested_freighters", parametrised)
    remote.call("jatz-distribution", "set_request", parametrised, nil)
    remote.call("jatz-distribution", "cancel_freighter_requests", parametrised)
  end
  -- The settings' ghost placed with no build event (a script's build_blueprint without
  -- raise_built), and the depot built over its ghost without tags (another mod's script): the depot
  -- takes them from the ghost (its tags naming the depot, its conditions read through the real
  -- control behavior), and the ghost goes. Here the settings say 13 iron plates, 2 freighters.
  local quiet = blueprint.get_blueprint_entities()
  for _, entry in pairs(quiet) do
    if entry.name == "jatz-depot-settings" then
      local changed = entry.control_behavior.decider_conditions.conditions
      changed[1].first_signal.name = "iron-plate"
      changed[1].constant = 13
      changed[2].constant = 2
    end
  end
  blueprint.set_blueprint_entities(quiet)
  local script_built, quiet_settings
  local quiet_ghosts =
    blueprint.build_blueprint({ surface = surface, force = "player", position = free(surface, -36.5, -70.5) })
  for _, ghost in pairs(quiet_ghosts) do
    if ghost.ghost_name == "jatz-depot-settings" then
      quiet_settings = ghost
    end
  end
  for _, ghost in pairs(quiet_ghosts) do
    if ghost.valid and ghost.ghost_name == "jatz-request-depot" then
      ghost.tags = nil
      local _, entity = ghost.revive({ raise_revive = true })
      script_built = entity
    end
  end
  local at_once_taken = script_built and remote.call("jatz-distribution", "get_request", script_built)
  result.quiet_settings_request = at_once_taken and (at_once_taken.item .. " x" .. at_once_taken.count) or "none"
  result.quiet_settings_freighters = script_built
    and remote.call("jatz-distribution", "requested_freighters", script_built)
  result.quiet_settings_left = quiet_settings ~= nil and quiet_settings.valid
  if script_built then
    remote.call("jatz-distribution", "set_request", script_built, nil)
    remote.call("jatz-distribution", "cancel_freighter_requests", script_built)
  end
  -- Pasted over a depot already there, a blueprint of a depot with no request and no freighters
  -- clears its request and cancels its requests for freighters (Pullfrog's review of 4a0d9b9).
  free(surface, -6.5, -70.5)
  depot(surface, "request", -6.5, -70.5, 0)
  local empty_holder = game.create_inventory(1)
  empty_holder.insert({ name = "blueprint" })
  local empty_print = empty_holder[1]
  remote.call(
    "jatz-distribution",
    "setup_blueprint",
    empty_print,
    empty_print.create_blueprint({ surface = surface, force = "player", area = { { -8, -72 }, { -5, -69 } } })
  )
  free(surface, 3.5, -70.5)
  local configured = depot(surface, "request", 3.5, -70.5, 0)
  remote.call("jatz-distribution", "set_request", configured, "wood", 7)
  remote.call("jatz-distribution", "request_freighters", configured, 5)
  for _, ghost in
    pairs(
      empty_print.build_blueprint({ surface = surface, force = "player", position = { 3.5, -70.5 }, raise_built = true })
    )
  do
    if ghost.valid then
      ghost.destroy()
    end
  end
  local left = remote.call("jatz-distribution", "get_request", configured)
  result.empty_pasted_over_request = left and (left.item .. " x" .. left.count) or "none"
  result.empty_pasted_over_freighters = remote.call("jatz-distribution", "requested_freighters", configured)
  empty_holder.destroy()
  -- A forced paste (as with Shift) of an item request depot's blueprint (9 wood, 3 freighters) over
  -- a liquid request depot asking for 1000 water and 5 freighters places no depot there, only the
  -- settings' ghost, which leaves the liquid depot alone (Pullfrog's review of 4a0d9b9).
  remote.call("jatz-distribution", "set_request", source, "wood", 9)
  local item_holder = game.create_inventory(1)
  item_holder.insert({ name = "blueprint" })
  local item_print = item_holder[1]
  remote.call(
    "jatz-distribution",
    "setup_blueprint",
    item_print,
    item_print.create_blueprint({ surface = surface, force = "player", area = { { -68, -68 }, { -65, -65 } } })
  )
  remote.call("jatz-distribution", "set_request", source, "wood", 7)
  free(surface, 13.5, -70.5)
  local liquid_target = depot(surface, "liquid-request", 13.5, -70.5)
  remote.call("jatz-distribution", "set_request", liquid_target, "water", 1000)
  remote.call("jatz-distribution", "request_freighters", liquid_target, 5)
  local placed = item_print.build_blueprint({
    surface = surface,
    force = "player",
    position = { 13.5, -70.5 },
    build_mode = defines.build_mode.forced,
    raise_built = true,
  })
  -- (The settings' ghost is handled, and gone, before build_blueprint returns.)
  local depot_ghosts = 0
  for _, ghost in pairs(placed) do
    if ghost.valid and ghost.ghost_name ~= "jatz-depot-settings" then
      depot_ghosts = depot_ghosts + 1
      ghost.destroy()
    end
  end
  local liquid_request = remote.call("jatz-distribution", "get_request", liquid_target)
  result.forced_over_liquid = string.format(
    "%d depot ghosts, %s, %d freighters requested",
    depot_ghosts,
    liquid_request and (liquid_request.item .. " x" .. liquid_request.count) or "none",
    remote.call("jatz-distribution", "requested_freighters", liquid_target)
  )
  result.forced_over_liquid_settings_left = #surface.find_entities_filtered({
    ghost_name = "jatz-depot-settings",
    position = { 13.5, -70.5 },
  })
  item_holder.destroy()
  -- A condition's constant is an int32: a request at that limit goes in the settings, and one
  -- above it stays in its tag only, the blueprint still made. Requests stop at a full chest,
  -- so this needs the data stage's item stacking to 100 million.
  local limits = game.create_inventory(1)
  limits.insert({ name = "blueprint" })
  local limit_print = limits[1]
  result.blueprint_count_limit = {}
  for _, count in ipairs({ 2147483647, 2147483648 }) do
    remote.call("jatz-distribution", "set_request", source, "jatz-check-crate", count)
    local limit_mapping =
      limit_print.create_blueprint({ surface = surface, force = "player", area = { { -68, -68 }, { -65, -65 } } })
    local made = pcall(remote.call, "jatz-distribution", "setup_blueprint", limit_print, limit_mapping)
    local tagged, in_settings = "none", "none"
    for _, entry in pairs(limit_print.get_blueprint_entities() or {}) do
      if entry.tags and entry.tags.jatz_request then
        tagged = string.format("%d", entry.tags.jatz_request.count)
      end
      if entry.name == "jatz-depot-settings" then
        local first = entry.control_behavior.decider_conditions.conditions[1]
        in_settings = first.first_signal and string.format("%d", first.constant) or "freighters only"
      end
    end
    result.blueprint_count_limit[#result.blueprint_count_limit + 1] = string.format(
      "%s: %s, tag %s, settings %s",
      string.format("%d", count),
      made and "made" or "failed",
      tagged,
      in_settings
    )
  end
  -- That last blueprint pasted over a depot already standing there: the depot has no build event
  -- to read its own tag, so the oversized request comes from the settings' ghost's tag.
  free(surface, -16.5, -70.5)
  local pasted_over = depot(surface, "request", -16.5, -70.5, 0)
  local function paste_over()
    for _, ghost in
      pairs(limit_print.build_blueprint({
        surface = surface,
        force = "player",
        position = { -16.5, -70.5 },
        raise_built = true,
      }))
    do
      if ghost.valid then
        ghost.destroy()
      end
    end
  end
  assert(remote.call("jatz-distribution", "set_trash_unrequested", pasted_over, true))
  assert(remote.call("jatz-distribution", "set_minimum_load", pasted_over, 25))
  assert(remote.call("jatz-distribution", "set_full_loads", pasted_over, true))
  paste_over()
  assert(not remote.call("jatz-distribution", "get_trash_unrequested", pasted_over), "blueprint overlay kept trash on")
  assert(remote.call("jatz-distribution", "get_minimum_load", pasted_over) == 0, "blueprint overlay kept the minimum")
  assert(remote.call("jatz-distribution", "set_trash_unrequested", source, true))
  assert(
    not remote.call("jatz-distribution", "get_full_loads", pasted_over),
    "blueprint overlay kept Full loads only on"
  )
  assert(remote.call("jatz-distribution", "set_minimum_load", source, 30))
  assert(remote.call("jatz-distribution", "set_full_loads", source, true))
  local settings_mapping =
    limit_print.create_blueprint({ surface = surface, force = "player", area = { { -68, -68 }, { -65, -65 } } })
  remote.call("jatz-distribution", "setup_blueprint", limit_print, settings_mapping)
  paste_over()
  assert(remote.call("jatz-distribution", "get_trash_unrequested", pasted_over), "blueprint overlay left trash off")
  assert(remote.call("jatz-distribution", "get_minimum_load", pasted_over) == 30, "blueprint overlay lost the minimum")
  assert(remote.call("jatz-distribution", "set_trash_unrequested", source, false))
  assert(remote.call("jatz-distribution", "set_minimum_load", pasted_over, 0))
  assert(remote.call("jatz-distribution", "get_full_loads", pasted_over), "clearing the minimum lost Full loads only")
  assert(remote.call("jatz-distribution", "set_minimum_load", source, 0))
  assert(remote.call("jatz-distribution", "set_full_loads", source, false))
  local over_request = remote.call("jatz-distribution", "get_request", pasted_over)
  result.pasted_over_oversized = over_request and string.format("%s x%d", over_request.item, over_request.count)
    or "none"
  result.pasted_over_freighters = remote.call("jatz-distribution", "requested_freighters", pasted_over)
  remote.call("jatz-distribution", "set_request", pasted_over, nil)
  remote.call("jatz-distribution", "cancel_freighter_requests", pasted_over)
  -- A depot requesting freighter items as cargo, with 3 freighters of its own: its blueprint
  -- settings hold both (in a logistic section the game kept one entry per signal and dropped the
  -- request; Pullfrog's review of db40d7c), and the depot built from them asks for both.
  remote.call("jatz-distribution", "set_request", source, FREIGHTER, 30)
  local cargo_mapping =
    limit_print.create_blueprint({ surface = surface, force = "player", area = { { -68, -68 }, { -65, -65 } } })
  remote.call("jatz-distribution", "setup_blueprint", limit_print, cargo_mapping)
  local cargo_settings = "none"
  for _, entry in pairs(limit_print.get_blueprint_entities()) do
    if entry.name == "jatz-depot-settings" then
      local parts = {}
      for _, condition in ipairs(entry.control_behavior.decider_conditions.conditions) do
        parts[#parts + 1] = (condition.first_signal and condition.first_signal.name or "no signal")
          .. " x"
          .. condition.constant
      end
      cargo_settings = table.concat(parts, ", ")
    end
  end
  result.freighter_cargo_settings = cargo_settings
  local cargo_built
  for _, ghost in
    pairs(limit_print.build_blueprint({
      surface = surface,
      force = "player",
      position = free(surface, -26.5, -70.5),
      raise_built = true,
    }))
  do
    if ghost.valid then
      local _, entity = ghost.revive({ raise_revive = true })
      cargo_built = entity or cargo_built
    end
  end
  local cargo_request = cargo_built and remote.call("jatz-distribution", "get_request", cargo_built)
  result.freighter_cargo_request = cargo_request and (cargo_request.item .. " x" .. cargo_request.count) or "none"
  result.freighter_cargo_freighters = cargo_built
    and remote.call("jatz-distribution", "requested_freighters", cargo_built)
  if cargo_built then
    remote.call("jatz-distribution", "set_request", cargo_built, nil)
    remote.call("jatz-distribution", "cancel_freighter_requests", cargo_built)
  end
  limits.destroy()
  remote.call("jatz-distribution", "set_request", source, "wood", 7)
  check_blueprint_overlay()
  result.settings_left = #surface.find_entities_filtered({ name = "jatz-depot-settings" })
    + #surface.find_entities_filtered({ ghost_name = "jatz-depot-settings" })
  -- Then filled by hand: the ghost's request for them goes away.
  remote.call("jatz-distribution", "add_freighters", revived, 3)
  deliveries.built = revived
  -- Setting a blueprint up keeps other items' insert plans, drops a freighter plan from before (the
  -- freighters go by their tag), and drops settings the depot no longer has. Here the blueprint
  -- already asks for 5 iron plates in chest stack 0, and 3 freighters in stack 1.
  local entities = blueprint.get_blueprint_entities()
  entities[1].items = {
    {
      id = { name = "iron-plate", quality = "normal" },
      items = { in_inventory = { { inventory = defines.inventory.chest, stack = 0, count = 5 } } },
    },
    {
      id = { name = FREIGHTER, quality = "normal" },
      items = { in_inventory = { { inventory = defines.inventory.chest, stack = 1, count = 3 } } },
    },
  }
  blueprint.set_blueprint_entities(entities)
  remote.call("jatz-distribution", "setup_blueprint", blueprint, mapping)
  local kept_iron, freighter_plan = false, false
  for _, plan in pairs(blueprint.get_blueprint_entities()[1].items) do
    local name = type(plan.id.name) == "string" and plan.id.name or plan.id.name.name
    kept_iron = kept_iron or name == "iron-plate"
    freighter_plan = freighter_plan or name == FREIGHTER
  end
  result.blueprint_kept_other_items = kept_iron
  result.blueprint_dropped_freighter_plan = not freighter_plan
  -- The same blueprint set up from a depot with no request and no freighters drops both.
  local plain = depot(surface, "request", -66.5, -56.5, 0)
  remote.call("jatz-distribution", "setup_blueprint", blueprint, { [1] = plain })
  local stale = blueprint.get_blueprint_entities()[1]
  result.blueprint_cleared = not (stale.tags and (stale.tags.jatz_request or stale.tags.jatz_freighters))
  -- Freighters still in the source's chest count: 2 in its slot and 3 in its chest make 5.
  local chested = depot(surface, "request", -56.5, -56.5, 2)
  chested.insert({ name = FREIGHTER, count = 3 })
  remote.call("jatz-distribution", "setup_blueprint", blueprint, { [1] = chested })
  local counted = blueprint.get_blueprint_entities()[1]
  result.blueprint_counts_chest = counted.tags and counted.tags.jatz_freighters
  -- A depot built over a ghost of a blueprint from before (which held the freighters as an insert
  -- plan) without its tags (another mod's script, say) gets only the ghost's request for 5
  -- freighters: it must still remember those 5 when a player fills it partly.
  depot(surface, "request", -6.5, -46.5, 5)
  local five_mapping =
    blueprint.create_blueprint({ surface = surface, force = "player", area = { { -8, -48 }, { -5, -45 } } })
  remote.call("jatz-distribution", "setup_blueprint", blueprint, five_mapping)
  -- As a blueprint from before: the depot alone (no request settings, which would give it the 5
  -- freighters themselves, whichever ghost is revived first: Copilot's review of acbe158), with
  -- its freighters as an insert plan.
  local from_before = {}
  for _, entry in pairs(blueprint.get_blueprint_entities()) do
    if entry.name == "jatz-request-depot" then
      entry.items = {
        {
          id = { name = FREIGHTER, quality = "normal" },
          items = { in_inventory = { { inventory = defines.inventory.chest, stack = 0, count = 5 } } },
        },
      }
      from_before[#from_before + 1] = entry
    end
  end
  blueprint.set_blueprint_entities(from_before)
  for _, ghost in pairs(blueprint.build_blueprint({ surface = surface, force = "player", position = { -66.5, -36.5 } })) do
    assert(ghost.ghost_name == "jatz-request-depot", "from before: " .. ghost.ghost_name)
    ghost.tags = nil
    local _, built = ghost.revive({ raise_revive = true })
    deliveries.untagged = built or deliveries.untagged
  end
  -- /jatz-freighters describes it (real request proxies, plans and counts).
  local described = remote.call("jatz-distribution", "describe_freighters", deliveries.untagged)
  assert(
    described
      and described:find("coming 5", 1, true)
      and described:find("insert jatz-quinityn-freighter [0:5]", 1, true),
    "describe: " .. tostring(described)
  )
  result.described = true
  holder.destroy()
  -- A ghost with malformed tags (from an edited blueprint string, say) still builds, untouched.
  local odd = surface.create_entity({
    name = "entity-ghost",
    inner_name = "jatz-request-depot",
    position = { -46.5, -56.5 },
    force = "player",
    tags = { jatz_request = 5, jatz_freighters = "many" },
  })
  local _, odd_depot = odd.revive({ raise_revive = true })
  result.malformed_tags_built = odd_depot ~= nil and remote.call("jatz-distribution", "get_request", odd_depot) == nil
  -- Pasting onto a depot asking for more than the source has: requests beyond it are cancelled.
  local over = depot(surface, "request", -36.5, -56.5, 0)
  remote.call("jatz-distribution", "request_freighters", over, 8)
  remote.call("jatz-distribution", "match_freighters", over, 3)
  result.matched_down = remote.call("jatz-distribution", "requested_freighters", over)
  -- Freighters put in by hand cancel requests at once, before robots could bring more.
  local at_once = depot(surface, "request", -26.5, -56.5, 0)
  remote.call("jatz-distribution", "request_freighters", at_once, 5)
  remote.call("jatz-distribution", "add_freighters", at_once, 5)
  result.trimmed_at_once = remote.call("jatz-distribution", "requested_freighters", at_once)
  -- Ctrl+click of freighters into a request depot's window drops them in its chest: they fill the
  -- slot at once, and the rest go back to the player. 95 in the slot, 15 dropped in: 5 taken, 10
  -- back.
  local nearly_full = depot(surface, "request", -16.5, -56.5, 95)
  nearly_full.insert({ name = FREIGHTER, count = 15 })
  -- Other items ctrl+clicked in alongside stay in the chest, as in any container.
  nearly_full.insert({ name = "iron-plate", count = 20 })
  local pockets = game.create_inventory(20)
  local taken, returned = remote.call("jatz-distribution", "take_in_freighters", nearly_full, pockets, 15)
  result.ctrl_click_taken, result.ctrl_click_returned = taken, returned
  result.ctrl_click_slot = remote.call("jatz-distribution", "freighter_counts", nearly_full)
  result.ctrl_click_left_in_chest = nearly_full.get_inventory(defines.inventory.chest).get_item_count(FREIGHTER)
  result.ctrl_click_pockets = pockets.get_item_count(FREIGHTER)
  result.ctrl_click_other_items_kept = nearly_full.get_inventory(defines.inventory.chest).get_item_count("iron-plate")
  result.ctrl_click_other_items_returned = pockets.get_item_count("iron-plate")
  -- Only freighters the player just moved: 3 already in a full depot's chest (an inserter's, say)
  -- stay through an unrelated inventory change, and when 2 more are moved in, those 2 go back.
  local full = depot(surface, "request", -66.5, -46.5, 100)
  full.insert({ name = FREIGHTER, count = 3 })
  remote.call("jatz-distribution", "take_in_freighters", full, pockets, 0)
  pockets.clear()
  full.insert({ name = FREIGHTER, count = 2 })
  local _, back = remote.call("jatz-distribution", "take_in_freighters", full, pockets, 2)
  result.ctrl_click_only_new_returned = back
  result.ctrl_click_existing_kept = full.get_inventory(defines.inventory.chest).get_item_count(FREIGHTER)
  -- Freighters put in while 5 wait in the depot's truck chest for robots to take them away: the
  -- newcomers go to the slot, the 5 waiting stay.
  local marked = depot(surface, "request", -56.5, -46.5, 5)
  remote.call("jatz-distribution", "remove_freighters", marked, 5)
  marked.insert({ name = FREIGHTER, count = 3 })
  result.ctrl_click_merged_taken = remote.call("jatz-distribution", "take_in_freighters", marked, pockets, 3)
  local waiting = surface.find_entities_filtered({ name = "jatz-truck-chest", position = marked.position })[1]
  result.ctrl_click_marked_left = waiting and waiting.get_inventory(defines.inventory.chest).get_item_count(FREIGHTER)
  -- Freighters of any quality fill the slot (Space Age has other qualities).
  if prototypes.quality.uncommon then
    local fine = depot(surface, "request", -46.5, -46.5, 0)
    fine.insert({ name = FREIGHTER, quality = "uncommon", count = 2 })
    local fine_taken = remote.call("jatz-distribution", "take_in_freighters", fine, pockets, 2)
    assert(fine_taken == 2, "uncommon freighters stayed out of the slot")
    result.ctrl_click_any_quality = fine_taken
  end
  -- A freighter put by hand onto a requested slot, then moved to the slot: the depot's request is
  -- lowered in place (the same request proxy, now for 4), so an open window keeps showing it.
  local kept_proxy = depot(surface, "request", -16.5, -36.5, 0)
  remote.call("jatz-distribution", "match_freighters", kept_proxy, 5)
  local function proxy_of(entity)
    return surface.find_entities_filtered({ name = "item-request-proxy", position = entity.position })[1]
  end
  local before_proxy = proxy_of(kept_proxy)
  kept_proxy.get_inventory(defines.inventory.chest)[1].set_stack({ name = FREIGHTER, count = 1 })
  remote.call("jatz-distribution", "take_in_freighters", kept_proxy, pockets, 1)
  local after_proxy = proxy_of(kept_proxy)
  result.hand_fill_same_proxy = before_proxy ~= nil and after_proxy == before_proxy
  result.hand_fill_requested = remote.call("jatz-distribution", "requested_freighters", kept_proxy)
  pockets.destroy()
  -- A pasted depot asking for 5 gets 1 by hand, and Factorio drops the request (it does when a player
  -- fills one by hand, even partly): the other 4 are requested again.
  deliveries.dropped = depot(surface, "request", -36.5, -46.5, 0)
  remote.call("jatz-distribution", "match_freighters", deliveries.dropped, 5)
  deliveries.dropped.insert({ name = FREIGHTER, count = 1 })
  for _, proxy in pairs(surface.find_entities_filtered({ name = "item-request-proxy", position = { -36.5, -46.5 } })) do
    proxy.destroy()
  end
  -- Taking freighters away on purpose stops topping up: asked for 5, given 2, then those 2 sent
  -- away by robots: only the 3 still requested stay requested.
  deliveries.sent_away = depot(surface, "request", -26.5, -46.5, 0)
  remote.call("jatz-distribution", "match_freighters", deliveries.sent_away, 5)
  remote.call("jatz-distribution", "add_freighters", deliveries.sent_away, 2)
  remote.call("jatz-distribution", "remove_freighters", deliveries.sent_away, 2)
  -- Copy and Paste settings asks robots for the freighters the destination lacks: with 1, to match 3.
  local pasted = depot(surface, "request", -46.5, -66.5, 1)
  result.matched = remote.call("jatz-distribution", "match_freighters", pasted, 3)
  -- Freighters put in by hand count towards what was requested; requests beyond it go: asked for
  -- 6, given 7, nothing is left to request.
  deliveries.trimmed = depot(surface, "request", -36.5, -66.5, 0)
  remote.call("jatz-distribution", "request_freighters", deliveries.trimmed, 6)
  remote.call("jatz-distribution", "add_freighters", deliveries.trimmed, 7)
  -- A pasted depot asking for 5 freighters, filled with 5 by hand: its request clears.
  deliveries.filled = depot(surface, "request", -26.5, -66.5, 0)
  remote.call("jatz-distribution", "match_freighters", deliveries.filled, 5)
  remote.call("jatz-distribution", "add_freighters", deliveries.filled, 5)
  -- Given only 2 by hand: it still asks for the other 3.
  deliveries.partly = depot(surface, "request", -16.5, -66.5, 0)
  remote.call("jatz-distribution", "match_freighters", deliveries.partly, 5)
  remote.call("jatz-distribution", "add_freighters", deliveries.partly, 2)
  -- Several item request proxies on one depot: freighters asked of its own chest by one, and an
  -- iron plate by another, which `item_request_proxy` names. The freighters are asked of its truck
  -- chest instead, the iron plate's plan stays. Out of the roboport's reach, so both stay pending.
  local two = depot(surface, "request", -6.5, -36.5, 0)
  local function ask(item, stack, count)
    surface.create_entity({
      name = "item-request-proxy",
      position = two.position,
      force = "player",
      target = two,
      modules = {
        {
          id = { name = item, quality = "normal" },
          items = { in_inventory = { { inventory = defines.inventory.chest, stack = stack, count = count } } },
        },
      },
    })
  end
  ask(FREIGHTER, 1, 5)
  ask("iron-plate", 0, 1)
  local named = two.item_request_proxy and two.item_request_proxy.insert_plan[1]
  result.two_proxies_named = named and (type(named.id.name) == "string" and named.id.name or named.id.name.name)
  deliveries.two_proxies = two
  -- The freighter slot can't be overfilled through the remote interface: 97 more fill it to 100.
  result.add_beyond_limit = remote.call("jatz-distribution", "add_freighters", deliveries.dying, 200)
  -- More than a stack (freighters stack to 10) is requested and taken away a stack at a time: 25
  -- requested spread over 3 chest stacks; 25 in the slot all marked for robots to take away.
  local many = depot(surface, "request", -6.5, -66.5, 0)
  result.requested_many = remote.call("jatz-distribution", "request_freighters", many, 25)
  result.requested_many_pending = remote.call("jatz-distribution", "requested_freighters", many)
  local leaving = depot(surface, "request", 6.5, -66.5, 25)
  result.removing_many = remote.call("jatz-distribution", "remove_freighters", leaving, 25)
  result.removing_many_pending = select(2, remote.call("jatz-distribution", "requested_freighters", leaving))
  result.removing_many_left = remote.call("jatz-distribution", "freighter_counts", leaving)

  -- Requests are validated, and clones keep them.
  local original = depot(surface, "request", 60.5, 45.5)
  assert(remote.call("jatz-distribution", "set_request", original, "wood", 5), "wood: request refused")
  result.bad_item_rejected = remote.call("jatz-distribution", "set_request", original, "no-such-item", 5) == false
    and remote.call("jatz-distribution", "set_request", original, "wood", "lots") == false
  local kept = remote.call("jatz-distribution", "get_request", original)
  result.refused_request_kept = kept ~= nil and kept.item == "wood" and kept.count == 5
  if not kept then
    remote.call("jatz-distribution", "set_request", original, "wood", 5)
  end
  local clone = original.clone({ position = { 60.5, 55.5 } })
  local cloned = remote.call("jatz-distribution", "get_request", clone)
  result.cloned_request = cloned and (cloned.item .. " x" .. cloned.count) or "none"
  result.request_cleared = remote.call("jatz-distribution", "set_request", clone, nil) == true
    and remote.call("jatz-distribution", "get_request", clone) == nil

  -- A cloned Fuel depot keeps its fuel, items and liquid: cloned alone (LuaEntity::clone) it gets the
  -- original's fluid in a tank of its own; cloned with its hidden tank (LuaSurface::clone_entities)
  -- it keeps that tank. The original keeps its own. Water, which needs no fuel value to be held.
  local fuel_source = depot(surface, "fuel", 64.5, -6.5)
  local source_tank = surface.find_entity(FUEL_TANK, fuel_source.position)
  assert(fuel_source.insert({ name = "coal", count = 10 }) == 10, "clone: cannot stock coal")
  assert(source_tank.insert_fluid({ name = "water", amount = 1234 }) == 1234, "clone: cannot fill the tank")
  local function fuel_held(entity)
    if not (entity and entity.valid) then
      return "missing"
    end
    local contents = remote.call("jatz-distribution", "fuel_contents", entity)
    local tanks = surface.find_entities_filtered({ name = FUEL_TANK, position = entity.position, radius = 0.5 })
    return string.format(
      "%s %d, %d coal, %d tank(s)",
      contents.fluid or "none",
      math.floor(contents.amount + 0.5),
      entity.get_item_count("coal"),
      #tanks
    )
  end
  result.fuel_clone_alone = fuel_held(fuel_source.clone({ position = { 64.5, 2.5 } }))
  surface.clone_entities({ entities = { fuel_source, source_tank }, destination_offset = { -10, 0 } })
  result.fuel_clone_with_tank = fuel_held(surface.find_entity("jatz-fuel-depot", { 54.5, -6.5 }))
  result.fuel_clone_source = fuel_held(fuel_source)
end

-- The sprites the mod draws on a freighter (its alt-mode cargo icon), in drawing order.
local function cargo_icons(drone)
  local sprites = {}
  for _, object in pairs(rendering.get_all_objects("jatz-distribution")) do
    if object.type == "sprite" and object.target.entity == drone then
      assert(object.only_in_alt_mode, "a freighter's cargo icon shows outside alt mode")
      sprites[#sprites + 1] = object.sprite
    end
  end
  return table.concat(sprites, " ")
end

-- Every freighter on the way must stand wholly on road.
local function check_freighters_on_road(surface)
  local deliveries = storage.deliveries
  for _, drone in pairs(surface.find_entities_filtered({ name = DRONES })) do
    local icons = cargo_icons(drone)
    if icons ~= "" then
      deliveries.cargo_icons[icons] = true
    end
    local box = drone.bounding_box
    for _, corner in ipairs({
      { box.left_top.x, box.left_top.y },
      { box.right_bottom.x - 0.001, box.left_top.y },
      { box.left_top.x, box.right_bottom.y - 0.001 },
      { box.right_bottom.x - 0.001, box.right_bottom.y - 0.001 },
    }) do
      local tile = surface.get_tile(math.floor(corner[1]), math.floor(corner[2]))
      assert(
        tile.name == ROAD or tile.name == "jatz-depot-road" or tile.name:match("^Arci%-"),
        string.format("freighter off road on %s at (%.2f, %.2f)", tile.name, drone.position.x, drone.position.y)
      )
    end
    deliveries.road_samples = deliveries.road_samples + 1
    if drone.name == UNDERGROUND then
      -- The series' tunnels are north of y -70; the shortcut's east of x 0; the first west of it.
      if drone.position.y < -70 then
        -- By mouth: the first tunnel's west one (x 28), the middle one (x 37) or the second's east
        -- one (x 46); it stands where it arrived, within reach of the mouth's tile.
        local x = drone.position.x
        deliveries.series.under[x < 33 and "west" or x < 42 and "middle" or "east"] = true
      elseif drone.position.x > 0 then
        deliveries.shortcut_under = true
      else
        deliveries.tunnel_under = true
      end
    end
    local x, y = drone.position.x, drone.position.y
    if drone.force.name == "jatz-researched" then
      local pair = deliveries.researched
      assert(x >= pair.provider.position.x - 0.5, "overshot the provider bay")
      assert(x <= pair.request.position.x + 0.5, "overshot the request bay")
      -- Research finishes during the first turn. It must not speed the truck past the bay.
      if not pair.raised and x < pair.provider.position.x + 1.5 then
        local technologies = pair.request.force.technologies
        technologies[research.speed .. "-" .. (research.speed_levels + 1)].level = 21
        technologies[research.speed .. "-" .. research.speed_levels].researched = true
        pair.raised = true
      end
      local command = drone.commandable.command
      if command and command.type == defines.command.stop then
        assert(surface.get_tile(drone.position).name == "jatz-depot-road", "stopped outside the loading bay")
        assert(
          pair.raised and math.abs(drone.speed / prototypes.entity[DRONE].speed - 5) < 0.001,
          "bay speed limit stuck"
        )
      elseif pair.raised and not pair.first_load and x < pair.provider.position.x + 1.5 and drone.name == DRONE then
        assert(drone.speed <= 0.151, "speed research broke the bay speed limit")
      end
    end
    -- On the road round the series' tunnels: everything there north of its road at y -73.
    if x > 23 and x < 54 and y > -79 and y < -73.3 then
      deliveries.series_round = true
    end
    -- On the road round the shortcut's tunnel.
    if drone.position.y > -59 and drone.position.y < -58 and drone.position.x > 35 and drone.position.x < 52 then
      deliveries.shortcut_round = true
    end
    -- The connected pair's U (its bottom row at y 57), not the fuel checks' road at y 66.
    if drone.position.x < -30 and drone.position.y > 40 and drone.position.y < 62 then
      deliveries.deepest = math.max(deliveries.deepest, drone.position.y)
    end
  end
end

local function count(entity, item)
  return entity.get_inventory(defines.inventory.chest).get_item_count(item or "iron-plate")
end

-- The researched force's freighter: its speed as it sets off, then undo a speed level (the
-- fourth, so the infinite levels after it no longer count either: 1.6 times) and read it again on
-- the road; and the first load it brings.
local function watch_researched(surface)
  local researched = storage.deliveries.researched
  local base = prototypes.entity[DRONE].speed
  if not researched.reversed_speed then
    local drone = surface.find_entities_filtered({ name = DRONES, force = "jatz-researched" })[1]
    if drone then
      researched.first_speed = drone.speed / base
      game.forces["jatz-researched"].technologies[research.speed .. "-" .. research.speed_levels].researched = false
      researched.reversed_speed = drone.speed / base
    end
  end
  if not researched.first_load and count(researched.request) > 0 then
    researched.first_load = count(researched.request)
  end
end

-- With one of the Mining Drones mods (tools/test_mod.py --mod): a mining depot is a provider of
-- what its drones mine, which collects in its output inventory. Facing north it mines to the north
-- and loads from the tile behind its southern end; a request depot for 30 of its 40 iron ore stands
-- 12 tiles along a straight road from there. North of everything else, by the map's edge.
local function setup_mining(surface)
  if not prototypes.entity["mining-depot"] then
    return
  end
  local mine =
    surface.create_entity({ name = "mining-depot", position = { 4.5, -66 }, force = "player", raise_built = true })
  mine.set_recipe("mine-iron-ore")
  assert(mine.get_output_inventory().insert({ name = "iron-ore", count = 40 }) == 40, "mining: cannot stock")
  local request = depot(surface, "request", 16.5, -63.5)
  lay_road(surface, 5, -62, 16, -62)
  assert(remote.call("jatz-distribution", "set_request", request, "iron-ore", 30), "mining: request refused")
  storage.deliveries.mining = { mine = mine, request = request, zone = surface.get_tile(4, -62).name }
end

-- What depots send on their wires besides their contents (scripts/circuit-output.lua), on a
-- surface of their own: one depot of each kind, wired red to an empty constant combinator, and a
-- request depot never wired. The request depot (125 wood asked for, 50 held, 5 freighters) is
-- wired green too but sends on red only, also reads its empty slots (signal-E), and has a
-- condition reading the network, "Depot requested amount > 100". The liquid provider is set to
-- send its pipe segment, as saves from before did.
local function setup_circuit_outputs()
  local area = game.create_surface("jatz-circuit-outputs", { width = 96, height = 32 })
  area.request_to_generate_chunks({ 0, 0 }, 2)
  area.force_generate_chunk_requests()
  for _, object in pairs(area.find_entities()) do
    object.destroy()
  end
  local tiles = {}
  for x = -40, 40 do
    for y = -6, 6 do
      tiles[#tiles + 1] = { name = "concrete", position = { x = x, y = y } }
    end
  end
  area.set_tiles(tiles)
  local red, green = defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green
  local function hub(target, wire, y)
    local combinator = area.create_entity({
      name = "constant-combinator",
      position = { target.position.x, target.position.y + y },
      force = "player",
    })
    assert(target.get_wire_connector(wire, true).connect_to(combinator.get_wire_connector(wire, true), false))
    return combinator
  end
  local outputs = {
    provider = depot(area, "provider", -30.5, 0.5),
    request = depot(area, "request", -20.5, 0.5, 5),
    buffer = depot(area, "buffer", -10.5, 0.5, 2),
    storage = depot(area, "storage", -0.5, 0.5, 2),
    fuel = depot(area, "fuel", 9.5, 0.5),
    water = depot(area, "liquid-provider", 19.5, 0.5),
    unwired = depot(area, "request", 29.5, 0.5, 1),
  }
  assert(outputs.provider.insert({ name = "iron-plate", count = 20 }) == 20)
  assert(remote.call("jatz-distribution", "set_request", outputs.request, "wood", 125))
  assert(outputs.request.insert({ name = "wood", count = 50 }) == 50)
  assert(remote.call("jatz-distribution", "set_request", outputs.buffer, "stone", 30))
  assert(remote.call("jatz-distribution", "set_request", outputs.unwired, "stone", 30))
  -- Freighter items in a storage depot's chest are cargo, not its fleet.
  assert(outputs.storage.insert({ name = FREIGHTER, count = 7 }) == 7)
  assert(outputs.fuel.insert({ name = "coal", count = 20 }) == 20)
  local tank = area.find_entity(FUEL_TANK, outputs.fuel.position)
  assert(tank.insert_fluid({ name = "petroleum-gas", amount = 50.5 }) == 50.5, "circuit outputs: no liquid fuel")
  assert(outputs.water.insert_fluid({ name = "water", amount = 1000 }) == 1000)
  outputs.hubs = {}
  for _, name in ipairs({ "provider", "request", "buffer", "storage", "fuel", "water" }) do
    outputs.hubs[name] = hub(outputs[name], red, 3)
  end
  outputs.green = hub(outputs.request, green, -3)
  local behavior = outputs.request.get_or_create_control_behavior()
  behavior.output_networks = { red = true, green = false }
  behavior.read_empty_slots = true
  local modes = defines.control_behavior.single_fluid_box.exclusive_mode
  outputs.water.get_or_create_control_behavior().circuit_exclusive_mode_of_operation = modes.send_segment_contents
  assert(
    remote.call(
      "jatz-distribution",
      "set_circuit",
      outputs.request,
      true,
      { first_signal = { type = "virtual", name = "jatz-signal-requested" }, comparator = ">", constant = 100 },
      "network"
    ),
    "circuit outputs: condition refused"
  )
  storage.circuit_outputs = outputs
end

-- The signals on an entity's `wire`, as "type:name=count", sorted.
local function wire_signals(entity, wire)
  local network = entity.get_circuit_network(wire)
  local list = {}
  for _, signal in ipairs(network and network.signals or {}) do
    local id = signal.signal
    list[#list + 1] = (id.type or "item") .. ":" .. id.name .. "=" .. signal.count
  end
  table.sort(list)
  return table.concat(list, ", ")
end

-- At tick 150, every depot has had its checks: what they send. Then the request depot's own wire
-- gets 200 Depot requested amount from elsewhere, and the buffer depot's wire is taken away.
local function watch_circuit_outputs(result)
  local outputs = storage.circuit_outputs
  local red, green = defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green
  local area = outputs.request.surface
  local row = { { -40, -6 }, { 40, 6 } }
  if game.tick == 150 then
    local found = {}
    for _, name in ipairs({ "provider", "request", "buffer", "storage", "fuel", "water" }) do
      found[name] = wire_signals(outputs[name], red)
    end
    local modes = defines.control_behavior.single_fluid_box.exclusive_mode
    result.circuit_outputs = {
      red = found,
      request_green = wire_signals(outputs.request, green),
      empty_slots = outputs.request.get_inventory(defines.inventory.chest).count_empty_stacks(),
      water_mode = outputs.water.get_control_behavior().circuit_exclusive_mode_of_operation == modes.send_contents
          and "send_contents"
        or "other",
      combinators = area.count_entities_filtered({ name = "jatz-depot-circuit-output", area = row }),
      unwired = outputs.unwired.get_control_behavior() == nil,
      fulfilled = remote.call("jatz-distribution", "get_circuit", outputs.request).fulfilled,
    }
    local behavior = outputs.hubs.request.get_or_create_control_behavior()
    behavior.add_section().filters = {
      { value = { type = "virtual", name = "jatz-signal-requested", quality = "normal" }, min = 200 },
    }
    outputs.hubs.buffer.destroy()
  elseif game.tick == 152 then
    result.circuit_outputs.fulfilled_with_200 =
      remote.call("jatz-distribution", "get_circuit", outputs.request).fulfilled
  elseif game.tick == 240 then
    result.circuit_outputs.unwired_buffer = wire_signals(outputs.buffer, red)
    result.circuit_outputs.combinators_after =
      area.count_entities_filtered({ name = "jatz-depot-circuit-output", area = row })
  end
end

-- Our Milestones preset addon (control.lua) must name only real items, as "name xquantity":
-- Milestones drops unknown names without a word. tools/test_mod.py --mod with Milestones checks
-- that Milestones loads the addon (it tracks only forces with players, so nothing is reached here).
-- Logistic robots and item provider and buffer depots (scripts/robot-access.lua), on a surface of
-- their own so the robots meet nothing else. A roboport's robots serve three requester chests
-- asking for 10 each: from a provider depot let in, from one left as built (robots stay out of a
-- new depot), and, set to request from buffers, from a buffer depot let in. A liquid provider has
-- no such setting. A blueprint keeps it, and the depot built from the blueprint is let in too.
-- An item provider depot from before they were logistic containers (built by a script, as an old
-- blueprint's would be) and the ghost of one become the depot, facing as they did, the ghost with
-- its tags, both with their chest settings (inventory limit and circuit reading), which the depot
-- built from the ghost has too.
local function setup_robot_access(result)
  local surface = game.create_surface("jatz-robots", { width = 96, height = 96 })
  surface.request_to_generate_chunks({ 0, 0 }, 2)
  surface.force_generate_chunk_requests()
  for _, entity in pairs(surface.find_entities()) do
    entity.destroy()
  end
  local tiles = {}
  for x = -40, 40 do
    for y = -40, 40 do
      tiles[#tiles + 1] = { name = "concrete", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  surface.create_entity({ name = "substation", position = { 0, 4 }, force = "player" })
  surface.create_entity({ name = "electric-energy-interface", position = { 3, 4 }, force = "player" })
  local port = surface.create_entity({ name = "roboport", position = { 0, 0 }, force = "player" })
  port.energy = 100e6
  port.get_inventory(defines.inventory.roboport_robot).insert({ name = "logistic-robot", count = 20 })
  local function requester(x, y, item, from_buffers)
    local chest = surface.create_entity({ name = "requester-chest", position = { x, y }, force = "player" })
    chest.request_from_buffers = from_buffers
    local point = chest.get_logistic_point(defines.logistic_member_index.logistic_container)
    point.get_section(1).set_slot(1, { value = item, min = 10 })
    return chest
  end
  local robots = {
    open = depot(surface, "provider", 10.5, -8.5),
    closed = depot(surface, "provider", 10.5, 8.5),
    buffer = depot(surface, "buffer", -10.5, -8.5, 0),
  }
  robots.open_requester = requester(-4.5, -12.5, "iron-plate", false)
  robots.closed_requester = requester(-2.5, -12.5, "copper-plate", false)
  robots.buffer_requester = requester(-0.5, -12.5, "stone", true)
  local filters = {
    { name = "steel-plate" },
    { name = "firearm-magazine" },
    { name = "stone-brick" },
    { name = "iron-gear-wheel", quality = script.active_mods.quality and "uncommon" or "normal" },
  }
  robots.storage = depot(surface, "storage", -9.5, 7.5, 0, nil, {
    jatz_storage_filters = filters,
    jatz_robot_access = true,
  })
  robots.closed_storage = depot(surface, "storage", -14.5, 7.5, 0, nil, { jatz_storage_filters = filters })
  robots.fallback = surface.create_entity({ name = "storage-chest", position = { -5.5, 7.5 }, force = "player" })
  robots.trash = surface.create_entity({ name = "active-provider-chest", position = { -8.5, 3.5 }, force = "player" })
  robots.storage_filters = filters
  for _, filter in ipairs(filters) do
    assert(robots.trash.insert({ name = filter.name, quality = filter.quality, count = 6 }) == 6)
  end
  assert(robots.trash.insert({ name = "battery", count = 6 }) == 6)
  if script.active_mods.quality then
    assert(robots.trash.insert({ name = "iron-gear-wheel", count = 6 }) == 6)
  end
  assert(robots.open.insert({ name = "iron-plate", count = 30 }) == 30, "iron: cannot stock")
  assert(robots.closed.insert({ name = "copper-plate", count = 30 }) == 30, "copper: cannot stock")
  assert(robots.buffer.insert({ name = "stone", count = 30 }) == 30, "stone: cannot stock")
  result.robot_access_default = remote.call("jatz-distribution", "get_robot_access", robots.open)
  assert(remote.call("jatz-distribution", "set_robot_access", robots.open, true), "robots: refused")
  assert(remote.call("jatz-distribution", "set_robot_access", robots.buffer, true), "robots: refused")
  local liquid = depot(surface, "liquid-provider", 24.5, 20.5)
  result.liquid_has_no_robot_access = remote.call("jatz-distribution", "set_robot_access", liquid, true)
  local holder = game.create_inventory(1)
  holder.insert({ name = "blueprint" })
  local blueprint = holder[1]
  local mapping = blueprint.create_blueprint({ surface = surface, force = "player", area = { { 9, -10 }, { 12, -7 } } })
  remote.call("jatz-distribution", "setup_blueprint", blueprint, mapping)
  local planned = blueprint.get_blueprint_entities()[1]
  result.blueprint_robot_access = planned.tags and planned.tags.jatz_robot_access
  local revived
  for _, ghost in pairs(blueprint.build_blueprint({ surface = surface, force = "player", position = { 24.5, -20.5 } })) do
    if ghost.valid then
      local _, entity = ghost.revive({ raise_revive = true })
      revived = entity or revived
    end
  end
  result.built_robot_access = revived and remote.call("jatz-distribution", "get_robot_access", revived)
  holder.destroy()
  -- Both set up as the game can't by default (contents not read, empty slots on Z, or with the
  -- signal cleared, the red wire only, 5 slots open) before their build event, which replaces them.
  local function configure(entity, signal)
    local behavior = entity.get_or_create_control_behavior()
    behavior.read_contents = false
    behavior.read_empty_slots = true
    behavior.empty_slots_signal = signal
    behavior.output_networks = { red = true, green = false }
    entity.set_inventory_bar(defines.inventory.chest, 6)
    script.raise_script_built({ entity = entity })
  end
  local function chest_settings(entity)
    local behavior = entity.get_control_behavior()
    local outputs = behavior and behavior.output_networks or {}
    local signal = behavior and behavior.empty_slots_signal
    return behavior
      and {
        behavior.read_contents,
        behavior.read_empty_slots,
        signal and signal.name or false,
        outputs.red,
        outputs.green,
        entity.get_inventory_bar(defines.inventory.chest),
      }
  end
  local Z = { type = "virtual", name = "signal-Z" }
  configure(
    surface.create_entity({
      name = "jatz-provider-depot-legacy",
      position = { -10.5, 8.5 },
      direction = defines.direction.west,
      force = "player",
    }),
    Z
  )
  local legacy = surface.find_entities_filtered({
    position = { -10.5, 8.5 },
    radius = 0.5,
    type = { "container", "logistic-container" },
  })[1]
  result.legacy_built = legacy
    and { legacy.name, legacy.direction, remote.call("jatz-distribution", "get_robot_access", legacy) }
  result.legacy_built_settings = legacy and chest_settings(legacy)
  configure(
    surface.create_entity({
      name = "entity-ghost",
      inner_name = "jatz-provider-depot-legacy",
      position = { -20.5, 8.5 },
      direction = defines.direction.south,
      force = "player",
      tags = { jatz_priority = 4 },
    }),
    Z
  )
  local ghost = surface.find_entities_filtered({ position = { -20.5, 8.5 }, radius = 0.5, type = "entity-ghost" })[1]
  result.legacy_ghost = ghost and { ghost.ghost_name, ghost.direction, ghost.tags and ghost.tags.jatz_priority }
  result.legacy_ghost_settings = ghost and chest_settings(ghost)
  local _, built = ghost.revive({ raise_revive = true })
  result.legacy_ghost_built_settings = built and chest_settings(built)
  -- With the empty-slot signal cleared, which the game would otherwise set to E: a depot, a ghost,
  -- and the depot built from that ghost.
  local cleared = {}
  configure(surface.create_entity({ name = "jatz-buffer-depot-legacy", position = { -10.5, 20.5 }, force = "player" }))
  configure(surface.create_entity({
    name = "entity-ghost",
    inner_name = "jatz-buffer-depot-legacy",
    position = { -20.5, 20.5 },
    force = "player",
  }))
  local depot_names = { "jatz-buffer-depot", "jatz-buffer-depot-legacy" }
  local cleared_depot =
    surface.find_entities_filtered({ position = { -10.5, 20.5 }, radius = 0.5, name = depot_names })[1]
  cleared[1] = cleared_depot and { cleared_depot.name, chest_settings(cleared_depot) }
  local cleared_ghost =
    surface.find_entities_filtered({ position = { -20.5, 20.5 }, radius = 0.5, ghost_name = depot_names })[1]
  cleared[2] = cleared_ghost and { cleared_ghost.ghost_name, chest_settings(cleared_ghost) }
  local _, cleared_built = cleared_ghost.revive({ raise_revive = true })
  cleared[3] = cleared_built and { cleared_built.name, chest_settings(cleared_built) }
  result.legacy_cleared_signal = cleared
  storage.robots = robots
end

-- What the robots took, once the deliveries are done.
local function record_robot_access(result)
  local robots = storage.robots
  result.robots_from_open = 30 - count(robots.open)
  result.robots_from_closed = 30 - count(robots.closed, "copper-plate")
  result.robots_from_buffer = 30 - count(robots.buffer, "stone")
  result.robots_requested = {
    count(robots.open_requester),
    count(robots.closed_requester, "copper-plate"),
    count(robots.buffer_requester, "stone"),
  }
end

local function check_storage_robot_transitions(tick, robots)
  local surface = robots.storage.surface
  local member = defines.logistic_member_index.logistic_container
  local function intake_at(entity)
    return surface.find_entities_filtered({
      name = "jatz-storage-depot-intake",
      position = entity.position,
      radius = 0.1,
    })[1]
  end
  local function wire_native_condition(receiver)
    local position = receiver.position
    local source = surface.create_entity({
      name = "constant-combinator",
      position = { position.x + 3, position.y },
      force = receiver.force,
    })
    local wire = defines.wire_connector_id.circuit_red
    assert(source.get_wire_connector(wire, true).connect_to(receiver.get_wire_connector(wire, true), false))
    local behavior = receiver.get_or_create_control_behavior()
    behavior.circuit_condition =
      { first_signal = { type = "virtual", name = "signal-A" }, comparator = ">", constant = 0 }
    behavior.circuit_condition_enabled = true
    return source.get_or_create_control_behavior().add_section()
  end
  local function pulse(signal)
    signal.set_slot(1, { value = { type = "virtual", name = "signal-A", quality = "normal" }, min = 1 })
  end
  if tick == 1 then
    local receiver = depot(surface, "storage", 34.5, 34.5, 0, nil, {
      jatz_robot_access = true,
      jatz_storage_filters = { [4] = { name = "stone" } },
      jatz_circuit = {
        enabled = true,
        condition = { first_signal = { type = "item", name = "stone" }, comparator = ">", constant = 0 },
        mode = "contents",
      },
    })
    assert(not remote.call("jatz-distribution", "get_circuit", receiver).fulfilled)
    assert(intake_at(receiver), "the road circuit should leave robot access alone")
    local clone = assert(receiver.clone({ position = { 34.5, 28.5 } }))
    local filters = remote.call("jatz-distribution", "get_storage_filters", clone)
    assert(filters[4].name == "stone" and intake_at(clone).storage_filter.name.name == "stone")
    clone.destroy()
    robots.transition = receiver
    receiver.force = "neutral"
  elseif tick == 2 or tick == 3 then
    local receiver = robots.transition
    local intake = assert(intake_at(receiver))
    assert(intake.force == receiver.force, "storage intake remained with the old force on the next tick")
    receiver.force = tick == 2 and "player" or "neutral"
  elseif tick == 4 then
    local receiver = robots.transition
    assert(intake_at(receiver).force == receiver.force, "storage intake missed another force change")
    robots.transition_signal = wire_native_condition(receiver)
  elseif tick == 7 then
    local receiver = robots.transition
    local intake = intake_at(receiver)
    assert(not receiver.get_logistic_point(member).enabled, "the native circuit did not switch the depot off")
    assert(not intake or not intake.get_logistic_point(member).enabled, "the native circuit left the intake enabled")
    assert(remote.call("jatz-distribution", "set_robot_access", receiver, true))
    intake = intake_at(receiver)
    assert(not intake or not intake.get_logistic_point(member).enabled, "a manual setting bypassed the native circuit")
    pulse(robots.transition_signal)
  elseif tick == 10 then
    local receiver = robots.transition
    local intake = assert(intake_at(receiver), "the intake did not reopen when the native circuit enabled it")
    assert(intake.get_logistic_point(member).enabled)
    receiver.destroy()
    robots.transition, robots.transition_signal = nil, nil
    local dormant = depot(surface, "storage", -37.5, 34.5, 0, "neutral")
    assert(not dormant.get_logistic_point(member).enabled and not intake_at(dormant))
    robots.dormant = dormant
    robots.dormant_signal = wire_native_condition(dormant)
  elseif robots.dormant then
    local dormant = robots.dormant
    if not robots.pulse_tick then
      assert(tick < 120, "the spread check never found the wired storage depot")
      -- The spread check also creates the output combinator. Wait for that check to see the
      -- native condition while false, then send a pulse entirely between regular checks.
      if surface.find_entity("jatz-depot-circuit-output", dormant.position) then
        assert(not dormant.get_logistic_point(member).enabled and not intake_at(dormant))
        pulse(robots.dormant_signal)
        robots.pulse_tick = tick
      end
    elseif tick == robots.pulse_tick + 3 then
      assert(dormant.get_logistic_point(member).enabled, "the visible depot did not observe the pulse")
      local intake = intake_at(dormant)
      assert(intake and intake.get_logistic_point(member).enabled, "the initially off depot missed the intake pulse")
      robots.dormant_signal.clear_slot(1)
    elseif tick == robots.pulse_tick + 6 then
      local intake = intake_at(dormant)
      assert(not dormant.get_logistic_point(member).enabled and not intake, "the intake stayed open after the pulse")
      dormant.destroy()
      robots.dormant, robots.dormant_signal, robots.pulse_tick = nil, nil, nil
    end
  end
end

local function watch_storage_robot_access(result)
  local robots = storage.robots
  if game.tick <= 10 or robots.dormant then
    check_storage_robot_transitions(game.tick, robots)
  end
  if game.tick == 2500 then
    assert(result.storage_robot_filters, "robots did not deliver all four matching items")
    assert(result.storage_robot_unfiltered, "robots did not begin general storage after clearing the filters")
    assert(result.storage_robot_recovered, "a staged item blocked compatible robot deliveries")
  end
  if not result.storage_robot_filters then
    if count(robots.fallback, "battery") ~= 6 then
      return
    end
    for _, filter in ipairs(robots.storage_filters) do
      if count(robots.storage, filter) ~= 6 then
        return
      end
      assert(count(robots.closed_storage, filter) == 0, "bots delivered to a depot with access off")
    end
    assert(count(robots.storage, "battery") == 0, "bots ignored the storage filters")
    if script.active_mods.quality then
      assert(count(robots.fallback, "iron-gear-wheel") == 6, "bots ignored the storage quality filter")
      assert(count(robots.storage, "iron-gear-wheel") == 0)
    end
    result.storage_robot_filters = true
    assert(remote.call("jatz-distribution", "set_storage_filters", robots.storage, {}))
    robots.fallback.destroy()
    assert(robots.trash.insert({ name = "plastic-bar", count = 1 }) == 1)
  end
  local inventory = robots.storage.get_inventory(defines.inventory.chest)
  if not result.storage_robot_unfiltered and count(robots.storage, "plastic-bar") == 1 then
    result.storage_robot_unfiltered = true
    local intake = robots.storage.surface.find_entities_filtered({ name = "jatz-storage-depot-intake" })[1]
    -- A delivery that arrived just before an inserter or a player took the last empty slot.
    assert(intake.insert({ name = "battery", count = 6 }) == 6)
    inventory.clear()
    inventory.set_bar(2)
    assert(inventory.insert({ name = "plastic-bar", count = 6 }) == 6)
    assert(robots.trash.insert({ name = "plastic-bar", count = 1 }) == 1)
  end
  if
    result.storage_robot_unfiltered
    and not result.storage_robot_partial
    and count(robots.storage, "plastic-bar") == 7
  then
    assert(count(robots.storage, "battery") == 0, "unstackable cargo entered the depot before space opened")
    result.storage_robot_partial = true
    inventory.set_bar()
  end
  if result.storage_robot_partial and not result.storage_robot_recovered and count(robots.storage, "battery") == 6 then
    result.storage_robot_recovered = true
    assert(remote.call("jatz-distribution", "set_robot_access", robots.storage, false))
    assert(robots.storage.surface.count_entities_filtered({ name = "jatz-storage-depot-intake" }) == 0)
  end
end

local function check_milestones(result)
  result.milestones = {}
  local addons = remote.call("jatz-distribution-milestones", "milestones_preset_addons")
  for _, milestone in ipairs(addons["Jat'z Distribution"].milestones) do
    if milestone.type == "item" then
      local known = prototypes.item[milestone.name] and "" or "unknown "
      result.milestones[#result.milestones + 1] = known .. milestone.name .. " x" .. milestone.quantity
    end
  end
end

local function watch_storage_delivery(result)
  local promises = storage.storage_promises
  local far_parked, far_out = remote.call("jatz-distribution", "freighter_counts", promises.far)
  if not promises.started and far_out == 1 then
    -- The farther freighter reserves one pack first. The nearer one can reach the source first.
    assert(remote.call("jatz-distribution", "add_freighters", promises.near, 1) == 1)
    promises.started = true
  end
  if not result.storage_promises and count(promises.near, "repair-pack") > 97 then
    result.storage_promises = { left = count(promises.source, "repair-pack"), far_out = far_out }
    -- The pack left after the split can have full durability. Give it an empty slot at the far depot.
    promises.far_chest.set_bar(3)
  end
  if result.storage_promises and far_parked == 1 then
    result.storage_promises.delivered = count(promises.far, "repair-pack") - 100
  end
  result.storage_charged = result.storage_charged or {}
  for _, row in ipairs(storage.storage_charged) do
    local stack = row.chest[1]
    -- Wait for the freighter to be available again, including a return trip if any cargo overflowed.
    if
      not result.storage_charged[row.key]
      and (stack.count ~= row.stock or stack[row.field] ~= row.charge or (row.key == "largest" and count(
        row.source,
        row.item
      ) < 20))
      and remote.call("jatz-distribution", "freighter_counts", row.collector) == 1
    then
      local left = count(row.source, row.item)
      result.storage_charged[row.key] = row.key == "largest" and { left = left }
        or { count = stack.count, charge = stack[row.field], left = left }
    end
  end
  local fit = storage.storage_stack_fit
  local collected = count(fit.collector, "stone-furnace")
  if not result.storage_stack_fit and collected > 5 then
    result.storage_stack_fit = {
      collected = collected - 5,
      intact_left = count(fit.near, "stone-furnace"),
      far_left = count(fit.far, "stone-furnace"),
      health = fit.collector.get_inventory(defines.inventory.chest)[1].health,
    }
  end
  if result.storage_delivery then
    return
  end
  local row = storage.storage_delivery
  if not row.supplying and count(row.collector, "stone") == 40 then
    -- Give the buffer stock to offer again after collection. Dispatch can now choose either
    -- higher-slider supplier nearby or storage at the other end of the road.
    assert(count(row.buffer, "stone") == 0)
    assert(remote.call("jatz-distribution", "set_trash_unrequested", row.buffer, false))
    assert(row.buffer.insert({ name = "stone", count = 20 }) == 20)
    assert(remote.call("jatz-distribution", "set_request", row.destination, "stone", 12))
    row.supplying = true
  end
  if row.supplying and count(row.destination, "stone") == 12 then
    assert(count(row.source, "iron-gear-wheel") == 40, "storage freighters collected unfiltered trash")
    assert(count(row.collector, "iron-gear-wheel") == 0, "unfiltered cargo reached storage")
    result.storage_delivery = {
      collected_left = count(row.collector, "stone"),
      source_left = count(row.source, "stone"),
      buffer_left = count(row.buffer, "stone"),
      opted_out_left = count(row.off, "stone"),
      provider_left = count(row.provider, "stone"),
      requested_iron = count(row.source, "iron-plate"),
      requested_copper = count(row.buffer, "copper-plate"),
      fleet = remote.call("jatz-distribution", "freighter_counts", row.collector),
    }
  end
end

local function status(entity)
  return remote.call("jatz-distribution", "get_status", entity)
end

local function watch_asphalt_obstacle(lane, tick)
  if lane.done then
    return
  end
  if not lane.cleared then
    assert(lane.surface.count_entities_filtered({ name = DRONES }) == 0, "asphalt: dispatched through a wall")
    assert(tick < 300, "asphalt: occupied lane never reported itself unreachable")
    if status(lane.request) == "unreachable" then
      assert(lane.wall.destroy({ raise_destroy = lane.mode == "raised" }), "asphalt: could not destroy wall")
      lane.cleared = tick
    end
  else
    lane.sent = lane.sent or lane.surface.count_entities_filtered({ name = DRONES }) > 0
    assert(
      lane.sent or tick - lane.cleared < 180,
      ("asphalt (%s): wall removal did not restore dispatch (%s)"):format(lane.mode, status(lane.request))
    )
    lane.done = count(lane.request, "iron-plate") == 10
  end
end

-- What a road network monitor puts on its red wire: stone walls, water and small lamps.
-- What each of the reading monitors shows, by reading: "name=count" for each of its signals (from
-- its sections), sorted and comma-separated ("" for none).
local function readings_shown(monitors)
  local shown = {}
  for reading, monitor in pairs(monitors) do
    local signals = {}
    local behavior = monitor.get_control_behavior()
    for index = 1, behavior and behavior.sections_count or 0 do
      for _, filter in pairs(behavior.get_section(index).filters) do
        if filter.value then
          signals[#signals + 1] = filter.value.name .. "=" .. filter.min
        end
      end
    end
    table.sort(signals)
    shown[reading] = table.concat(signals, ",")
  end
  return shown
end

local function monitor_reading(monitor)
  local network = monitor.get_circuit_network(defines.wire_connector_id.circuit_red)
  return {
    walls = network.get_signal({ type = "item", name = "stone-wall", quality = "normal" }),
    water = network.get_signal({ type = "fluid", name = "water" }),
    lamps = network.get_signal({ type = "item", name = "small-lamp", quality = "normal" }),
  }
end

-- Interfere with trips as they happen: destroy one freighter, change one request, cut one road.
local function interfere(surface)
  local pickup = storage.deliveries.swap_pickup
  if not pickup.swapped and status(pickup.home) == "delivering" then
    local home = pickup.home
    local area, position = home.surface, home.position
    assert(home.order_upgrade({ target = "jatz-buffer-depot", force = home.force }))
    assert(home.apply_upgrade(), "outbound request depot could not become a buffer")
    pickup.home = area.find_entities_filtered({ name = "jatz-buffer-depot", position = position })[1]
    assert(pickup.home, "outbound depot replacement is missing")
    pickup.swapped = true
  end
  if game.tick == 65 then
    -- After the first dispatch, a player puts 1 of the 5 freighters in by hand, and Factorio drops
    -- the request.
    local untagged = storage.deliveries.untagged
    untagged.insert({ name = FREIGHTER, count = 1 })
    for _, proxy in pairs(surface.find_entities_filtered({ name = "item-request-proxy", position = untagged.position })) do
      proxy.destroy()
    end
  end
  local roads = storage.depot_roads
  if game.tick == 30 then
    -- The first of two depots sharing a loading tile went at tick 0: the road is still there.
    roads.shared_kept = surface.get_tile(40, 11).name
    roads.shared_b.destroy()
  end
  local deliveries = storage.deliveries
  local circuit = deliveries.circuit
  local cloning = deliveries.cloning
  if game.tick == 301 then
    local red = defines.wire_connector_id.circuit_red
    local iron = { type = "item", name = "iron-plate" }
    assert(
      remote.call(
        "jatz-distribution",
        "set_circuit",
        cloning.provider,
        true,
        { first_signal = iron, comparator = ">", constant = 0 },
        "network"
      ),
      "cloning: condition refused"
    )
    cloning.before = {
      wire = cloning.provider.get_circuit_network(red).get_signal(iron),
      fulfilled = remote.call("jatz-distribution", "get_circuit", cloning.provider).fulfilled,
      monitor = readings_shown({ shown = cloning.monitor }).shown,
    }
    cloning.clone = cloning.monitor.clone({ position = { -55.5, 38.5 } })
    assert(
      cloning.clone.get_wire_connector(red, true).connect_to(cloning.provider.get_wire_connector(red, true), false),
      "cloning: no wire to the clone"
    )
    cloning.clone_shows = readings_shown({ shown = cloning.clone }).shown
  elseif game.tick == 302 then
    local red = defines.wire_connector_id.circuit_red
    local iron = { type = "item", name = "iron-plate" }
    cloning.after = {
      wire = cloning.provider.get_circuit_network(red).get_signal(iron),
      fulfilled = remote.call("jatz-distribution", "get_circuit", cloning.provider).fulfilled,
      clone_shows = cloning.clone_shows,
    }
  end
  if game.tick == 299 then
    -- Before the combinators switch them on: nothing moved, and the monitor left out the
    -- switched-off provider and the other road.
    circuit.before = {
      walls = count(circuit.request, "stone-wall"),
      lamps = count(circuit.lamps, "small-lamp"),
      walls_status = status(circuit.request),
      lamps_status = status(circuit.lamps),
      monitor = monitor_reading(circuit.monitor),
      readings = readings_shown(circuit.readings),
      -- The hover panel of the provider switched off, and of the request depot on its road.
      gated_status = circuit.gated.custom_status and {
        red = circuit.gated.custom_status.diode == defines.entity_status_diode.red,
        label = circuit.gated.custom_status.label[1],
      },
      request_status = circuit.request.custom_status ~= nil,
      -- The modes road's monitor, before the other force merges into the player's.
      merged_monitor = readings_shown({ shown = deliveries.modes.monitor }).shown,
    }
    game.merge_forces("jatz-check-other", "player")
    for _, switch in ipairs({ circuit.switch_a, circuit.switch_b }) do
      switch.get_control_behavior().get_section(1).set_slot(1, {
        value = { type = "virtual", name = switch == circuit.switch_a and "signal-A" or "signal-B", quality = "normal" },
        min = 1,
      })
    end
  end
  -- The connected pair's freighter stops at each loading zone before its cargo moves.
  local stops = deliveries.stops
  local function standing_at(x, y)
    for _, drone in pairs(surface.find_entities_filtered({ name = DRONES, position = { x, y }, radius = 3 })) do
      -- It stops about a tile short of the loading zone's centre.
      if (drone.position.x - x) ^ 2 + (drone.position.y - y) ^ 2 <= 1.25 ^ 2 then
        return drone
      end
    end
  end
  if not stops.at_provider then
    stops.drone = standing_at(-60.5, 47.5)
    if stops.drone then
      stops.at_provider = game.tick
      stops.empty_paint = stops.drone.name
      stops.empty_icons = cargo_icons(stops.drone)
    end
  end
  if stops.at_provider and not stops.loaded and count(deliveries.provider) < 50 then
    stops.loaded = game.tick
    -- It came empty, and loading put it in its cargo's paint: a new freighter where it stood (seen
    -- a tick later, so it may have moved off at 0.2 tiles a tick).
    stops.swapped = not stops.drone.valid
    local painted = standing_at(-60.5, 47.5)
    assert(
      painted and (painted.position.x - stops.standing.x) ^ 2 + (painted.position.y - stops.standing.y) ^ 2 < 0.3 ^ 2,
      "the loaded freighter is not the one that stood at the provider"
    )
    stops.drone = painted
    stops.home_paint = painted.name
  end
  -- A freighter with something stuck to it (here a sticker like fire) loads without being swapped,
  -- so the sticker and its damage go on exactly as they would, and takes its cargo's paint on the
  -- way home once the sticker has worn off.
  local sticky = deliveries.sticky
  if not sticky.drone then
    sticky.drone = standing_at(sticky.provider.position.x, sticky.provider.position.y + 2)
    if sticky.drone then
      sticky.sticker =
        surface.create_entity({ name = STICKER, position = sticky.drone.position, target = sticky.drone })
      assert(sticky.sticker and sticky.sticker.sticked_to == sticky.drone, "the test sticker did not stick")
      sticky.sticker.time_to_live = STICKER_TICKS
    end
  end
  if sticky.drone and not sticky.loaded and count(sticky.provider, sticky.item) < 10 then
    sticky.loaded = game.tick
    sticky.kept = sticky.drone.valid
      and sticky.drone.name == DRONE
      and sticky.sticker.valid
      and sticky.sticker.sticked_to == sticky.drone
    sticky.loaded_icons = cargo_icons(sticky.drone)
  end
  if sticky.loaded and not sticky.painted then
    for _, drone in pairs(surface.find_entities_filtered({ name = IRON_PAINT, area = sticky.road })) do
      sticky.painted = game.tick
      -- Painted where the old one was, after the sticker wore off, still on its way home.
      sticky.painted_after_sticker = not sticky.sticker.valid and not sticky.drone.valid
      sticky.painted_on_road = drone.position.x < sticky.request.position.x - 1
      sticky.painted_icons = cargo_icons(drone)
    end
  end
  if stops.at_provider and not stops.loaded then
    stops.standing = stops.drone.position
  end
  if stops.loaded and not stops.at_home and standing_at(-40.5, 47.5) then
    stops.at_home = game.tick
    stops.loaded_icons = cargo_icons(stops.drone)
  end
  if stops.at_home and not stops.unloaded and count(deliveries.connected) > 0 then
    stops.unloaded = game.tick
  end
  if stops.loaded and not stops.unloaded then
    assert(stops.drone and stops.drone.valid, "the freighter disappeared before unloading at home")
    if stops.at_home then
      assert(standing_at(-40.5, 47.5) == stops.drone, "a different freighter came home")
    end
  end
  -- Fuel: the low freighter stops at the Fuel depot before it loads at the provider; the dry one
  -- waits at home until there is fuel.
  local fuelled = deliveries.fuelled
  local at_fuel = not fuelled.at_fuel and standing_at(-70.5, 66.5)
  if at_fuel then
    fuelled.at_fuel = game.tick
    -- Its fuel on hover (its status), as the game reads it back: low, before it fills up.
    local hover = at_fuel.custom_status
    if hover then
      fuelled.hover = hover.label[1]
      for name, value in pairs(defines.entity_status_diode) do
        if hover.diode == value then
          fuelled.hover_diode = name
        end
      end
    end
  end
  if not fuelled.loaded and count(fuelled.provider, "iron-ore") < 20 then
    fuelled.loaded = game.tick
  end
  local dry = deliveries.dry
  if game.tick == 300 then
    dry.waiting_status = status(dry.request)
    dry.waiting_received = count(dry.request, "sulfur")
    assert(dry.fuel.insert({ name = "coal", count = 5 }) == 5, "dry: cannot add coal")
  elseif game.tick == 420 then
    -- Its depot looks every second for fuel to get, not after its 10-second wait.
    dry.after_coal_status = status(dry.request)
  end
  -- Once robots have brought the 3 requested freighters, have them take 2 away again.
  if not deliveries.removal_started then
    local in_slot = remote.call("jatz-distribution", "freighter_counts", deliveries.remote)
    local requested = remote.call("jatz-distribution", "requested_freighters", deliveries.remote)
    if in_slot == 4 and requested == 0 then
      deliveries.robots_delivered = in_slot
      deliveries.removal_started = remote.call("jatz-distribution", "remove_freighters", deliveries.remote, 2)
    end
  end
  local multi = deliveries.multi
  -- Freighters setting off, so still empty: loaded ones coming home are other, painted freighters.
  for _, drone in pairs(surface.find_entities_filtered({ name = DRONE, position = { -66.5, 30.5 }, radius = 1 })) do
    multi.seen[drone.unit_number] = multi.seen[drone.unit_number] or game.tick
  end
  if game.tick == 10 and deliveries.dying.valid then
    deliveries.dying.die()
  end
  local destroyed = deliveries.destroyed
  if not destroyed.done and status(destroyed.request) == "delivering" then
    local drones = surface.find_entities_filtered({ name = DRONES, position = { 32.5, 4.5 }, radius = 3 })
    if #drones == 1 then
      drones[1].die()
      destroyed.done = game.tick
    end
  end
  -- Before robots can bring it: whether its depot asked for a replacement.
  if destroyed.done and not destroyed.requested and game.tick >= destroyed.done + 5 then
    destroyed.requested = remote.call("jatz-distribution", "requested_freighters", destroyed.request)
  end
  -- The damaged freighter, once repaired (or given up on before the deadline), leaves, so every
  -- freighter is home at the end.
  local patient = deliveries.patient
  if patient.valid and (patient.health >= patient.max_health or game.tick >= DELIVERY_DEADLINE - 100) then
    deliveries.repaired = patient.health >= patient.max_health
    patient.destroy()
  end
  local ambush = deliveries.ambush
  if not ambush.drone then
    -- Its freighter, a few tiles out on the road (loading zones at y 56.5, request at x 11.5).
    local drone = surface.find_entities_filtered({ name = DRONES, area = { { -10, 55 }, { 8, 58 } } })[1]
    if drone then
      ambush.drone, ambush.drone_id = drone, drone.unit_number
      ambush.biters = {}
      for _, offset in ipairs({ { 0, -2 }, { 0, 2 }, { -2, -2 } }) do
        local behemoth = surface.create_entity({
          name = "behemoth-biter",
          position = { drone.position.x + offset[1], drone.position.y + offset[2] },
          force = "enemy",
        })
        behemoth.commandable.set_command({ type = defines.command.attack, target = drone })
        ambush.biters[#ambush.biters + 1] = behemoth
      end
    end
  elseif not ambush.killed and ambush.drone.valid then
    ambush.position = ambush.drone.position
    ambush.orientation = ambush.drone.orientation
  elseif not ambush.killed then
    ambush.killed = game.tick
    -- Where it died: an explosion, and the wreck it leaves.
    local around = { position = ambush.position, radius = 3 }
    around.name = "car-explosion"
    ambush.exploded = #surface.find_entities_filtered(around) > 0
    around.name = "jatz-freighter-remnants"
    local wrecks = surface.find_entities_filtered(around)
    ambush.wrecks = #wrecks
    -- Facing as the freighter last drove (a unit's orientation; directions are sixteenths).
    ambush.wreck_faces_freighter = wrecks[1] ~= nil
      and wrecks[1].direction == math.floor(ambush.orientation * 16 + 0.5) % 16
    ambush.requested = remote.call("jatz-distribution", "requested_freighters", ambush.request)
    for _, behemoth in ipairs(ambush.biters) do
      if behemoth.valid then
        behemoth.destroy()
      end
    end
  end
  local handfilled = deliveries.handfilled
  if not handfilled.done and status(handfilled.request) == "delivering" then
    assert(handfilled.request.insert({ name = handfilled.item, count = 10 }) == 10, "handfilled: cannot fill")
    handfilled.done = true
  end
  if handfilled.done and not handfilled.reached then
    -- Anywhere near the provider's loading zone (x 60, y -39).
    local near = surface.count_entities_filtered({ name = DRONES, area = { { 57, -41 }, { 66, -35 } } })
    handfilled.reached = near > 0 or nil
  end
  local deconstructing = deliveries.deconstructing
  if not deconstructing.done and status(deconstructing.request) == "delivering" then
    assert(deconstructing.request.order_deconstruction("player"), "deconstructing: cannot mark")
    deconstructing.done = true
  end
  if deconstructing.done and not deconstructing.reached then
    -- Anywhere near the provider's loading zone (x 60, y -50).
    local near = surface.count_entities_filtered({ name = DRONES, area = { { 57, -53 }, { 66, -47 } } })
    deconstructing.reached = near > 0 or nil
  end
  local cut = deliveries.cut
  if not cut.done and count(cut.provider, cut.item) < 30 then
    local truck = surface.find_entities_filtered({ name = DRONES, area = { { 24, 21 }, { 29, 24 } } })[1]
    if truck then
      cut.truck, cut.done = truck, game.tick
      surface.set_tiles({ { name = "concrete", position = { 32, 22 } } }, true, false, true, true)
    end
  end
  if cut.done and not cut.repaired and game.tick >= cut.done + 360 then
    assert(cut.truck.valid and count(cut.provider, cut.item) == 10, "cut road sent the load back")
    assert(count(cut.request, cut.item) == 0, "unloaded across a road gap")
    local pavement = script.active_mods.AsphaltRoadsPatched and marked_asphalt() or ROAD
    surface.set_tiles({ { name = pavement, position = { 32, 22 } } }, true, false, true, true)
    cut.repaired = game.tick
  end
  if cut.repaired and not cut.arrived then
    assert(cut.truck.valid, "the original loaded truck never reached the requester")
    cut.arrived = cut.truck.position.x >= cut.request.position.x - 1
  end
  local mended = deliveries.mended
  if not mended.done and status(mended.request) == "unreachable" then
    local pavement = script.active_mods.AsphaltRoadsPatched and marked_asphalt() or ROAD
    surface.set_tiles({ { name = pavement, position = { -60, 22 } } }, true, false, true, true)
    mended.done = game.tick
  end
  if mended.done and not mended.delivered and count(mended.request, mended.item) == 20 then
    mended.delivered = game.tick
  end
  -- The freighter that set off from a request depot's loading zone (centre 2 tiles south).
  local function freighter_of(entity)
    local drones = surface.find_entities_filtered({
      name = DRONES,
      position = { entity.position.x, entity.position.y + 2 },
      radius = 3,
    })
    return drones[1]
  end
  -- Block the equipped armor after pickup and keep the chest full for two unloading stops.
  local armor = deliveries.armor
  if not armor.blocked and count(armor.provider, armor.item) == 0 then
    local chest = armor.request.get_inventory(defines.inventory.chest)
    chest.insert({ name = "stone", count = #chest * 50 })
    assert(chest.get_insertable_count(armor.item) == 0)
    armor.blocked = true
  end
  if armor.blocked and not armor.released then
    armor.waiting = armor.waiting or freighter_of(armor.request)
    if armor.waiting then
      -- Fail the last tile of the drive by targeting the off-road depot building.
      -- The same loaded truck must retry the approach and then wait for space.
      if not armor.arrived and armor.waiting.position.x >= armor.request.position.x - 1 then
        armor.waiting.commandable.set_command({
          type = defines.command.go_to_location,
          destination = armor.request.position,
          radius = 0.5,
          distraction = defines.distraction.none,
          pathfind_flags = { no_break = true },
        })
        armor.arrived = game.tick
      end
      if armor.arrived and game.tick >= armor.arrived + 180 then
        assert(armor.waiting.valid and freighter_of(armor.request) == armor.waiting, "armor did not wait at the depot")
        armor.request.get_inventory(defines.inventory.chest).clear()
        armor.released = true
      end
    end
  end
  local changed = deliveries.changed
  if not changed.done and status(changed.request) == "delivering" then
    local truck = assert(freighter_of(changed.request))
    local id = truck.unit_number
    assert(remote.call("jatz-distribution", "set_request", changed.request, "electronic-circuit", 5), "change refused")
    assert(not truck.valid and storage.killed[id], "changing the request did not kill the outbound freighter")
    changed.done = true
  end
  -- No freighter is ever sent from the isolated road tile: the route is known missing beforehand.
  if freighter_of(deliveries.island) then
    deliveries.island_sent = true
  end
  local rerouted = deliveries.rerouted
  if not rerouted.done and status(rerouted.request) == "delivering" then
    rerouted.freighter = freighter_of(rerouted.request)
    rerouted.nearer.destroy()
    rerouted.done = true
  end
  if
    rerouted.done
    and not rerouted.freighter.valid
    and count(rerouted.request, "stone-brick") < 10
    and count(rerouted.provider, "stone-brick") == 10
  then
    -- The freighter gave up instead of going on to the other provider (it is repainted, so
    -- replaced, once it loads there).
    rerouted.replaced = true
  end
  local orphaned = deliveries.orphaned
  if not orphaned.done and count(orphaned.provider, orphaned.item) == 0 then
    local truck = surface.find_entities_filtered({ name = DRONES, position = { 56.5, 22.5 }, radius = 1 })[1]
    if truck then
      orphaned.freighter, orphaned.id, orphaned.position = truck, truck.unit_number, truck.position
      orphaned.request.destroy()
      orphaned.done = game.tick
    end
  end
  if orphaned.done and not orphaned.left and not orphaned.freighter.valid then
    assert(storage.killed[orphaned.id], "removing the depot did not kill the returning freighter")
    local dropped = 0
    for _, item in
      pairs(surface.find_entities_filtered({ type = "item-entity", position = orphaned.position, radius = 3 }))
    do
      assert(item.stack.name == orphaned.item)
      dropped = dropped + item.stack.count
      item.destroy()
    end
    assert(dropped == 10, "missing cargo at the freighter's last position")
    orphaned.left = game.tick
  end
end

-- Once every trip has played out, record what happened.
local function deliveries_finished(surface, tick, result)
  local deliveries = storage.deliveries
  local armor, full, destroyed, changed, cut =
    deliveries.armor, deliveries.full, deliveries.destroyed, deliveries.changed, deliveries.cut
  -- The upward buffer rows (on their own surface, so not in the freighters-out count below) are
  -- done once the central and middle buffers hold their requests: all the stock there is, so
  -- nothing is on its way.
  local upward = true
  for _, row in ipairs(deliveries.upward) do
    for n = 2, 3 do
      local buffer = row.depots[n]
      upward = upward and (row.fluid and buffer.get_fluid_count(row.item) or count(buffer, row.item)) == row.amount
    end
  end
  -- A depot's status updates at its next dispatch, up to a second after the last unload.
  local done = upward
    and not storage.asphalt_obstacles
    and result.storage_delivery ~= nil
    and result.storage_robot_recovered == true
    and result.storage_stack_fit ~= nil
    and result.storage_promises ~= nil
    and result.storage_promises.delivered ~= nil
    and count(deliveries.connected) >= 30
    and status(deliveries.connected) ~= "delivering"
    and count(deliveries.sticky.request, "iron-plate") == 10
    and armor.released
    and count(armor.request, armor.item) == 1
    and (not deliveries.food or count(deliveries.food.request, "yumako") == 20)
    and destroyed.done
    and count(destroyed.request, destroyed.item) == 30
    and changed.done
    and remote.call("jatz-distribution", "freighter_counts", changed.request) == 3
    and deliveries.handfilled.done
    and remote.call("jatz-distribution", "freighter_counts", deliveries.handfilled.request) == 3
    and deliveries.deconstructing.done
    and remote.call("jatz-distribution", "freighter_counts", deliveries.deconstructing.request) == 3
    and cut.arrived
    and count(cut.request, cut.item) == 20
    and status(cut.request) == "satisfied"
    and deliveries.mended.delivered
    and count(deliveries.rerouted.request, "stone-brick") == 10
    and deliveries.orphaned.left
    and count(deliveries.shortest.request, "coal") == 10
    and count(deliveries.tunnel.request, "radar") == 10
    and count(deliveries.shortcut.request, "small-lamp") == 10
    and count(deliveries.series.request, "medium-electric-pole") == 10
    and count(storage.depot_roads.request, "small-electric-pole") == 5
    and count(deliveries.multi.request, "iron-stick") == 60
    and count(deliveries.minimum.first, "iron-chest") + count(deliveries.minimum.second, "iron-chest") >= 10
    and count(deliveries.researched.request) == 2000
    and count(deliveries.runover.request, "iron-ore") == 10
    and deliveries.ambush.killed
    and count(deliveries.ambush.request, "copper-ore") == 10
    and remote.call("jatz-distribution", "freighter_counts", destroyed.request) == 3
    and remote.call("jatz-distribution", "freighter_counts", deliveries.ambush.request) == 3
    and count(deliveries.buffering.request, "copper-cable") == 20
    and count(deliveries.buffering.filling, "copper-cable") == 15
    and deliveries.swap_pickup.swapped
    and count(deliveries.swap_pickup.home, "wood") == 10
    and count(deliveries.prioritised.request, "stone") == 10
    and count(deliveries.full_loads.request, "iron-chest") == 30
    and count(deliveries.minimum_load.request, deliveries.minimum_load.item) == 35
    and status(deliveries.minimum_load.request) == "minimum-load"
    and (not deliveries.mining or count(deliveries.mining.request, "iron-ore") == 30)
    and count(deliveries.circuit.request, "stone-wall") == 10
    and count(deliveries.circuit.lamps, "small-lamp") == 10
    and deliveries.liquid.request.get_fluid_count("water") == 1200
    and deliveries.steam.request.get_fluid_count("steam") == 300
    and deliveries.fallback.request.get_fluid_count("crude-oil") == 300
    and remote.call("jatz-distribution", "get_freighter_stored", deliveries.stored.request).amount > 1999.99
    and remote.call("jatz-distribution", "freighter_counts", deliveries.liquid_remote) == 2
    and count(deliveries.fuelled.request, "iron-ore") == 10
    and count(deliveries.liquid_fuelled.request, "copper-ore") == 10
    and count(deliveries.dry.request, "sulfur") == 10
    and deliveries.removal_started
    and select(2, remote.call("jatz-distribution", "requested_freighters", deliveries.remote)) == 0
    and deliveries.store.get_item_count(FREIGHTER) == 4
    and #surface.find_entities_filtered({ name = DRONES }) == 0
  if not done or tick < DELIVERY_SETTLE then
    if tick >= DELIVERY_DEADLINE then
      error(
        string.format(
          "deliveries did not finish in time: fuel ore %d (%s), liquid fuel ore %d (%s), dry sulfur %d (%s), iron %d (%s), armor %d, steel %d (destroyed %s), plastic change %s, gears delivered %d (cut %s, %s), pipes after mending %d (%s), bricks rerouted %d, buffered request %d (%s), buffer filled %d (%s), prioritised %d (%s), water %d (%s), steam %d (%s), oil fallback %d (%s), in freighters %d (%s), liquid robots %d, run over %d (%s), ambushed %d (%s, killed %s), unloaded depot %d in slot (%d taken out, %d in storage), %d freighter(s) out",
          count(deliveries.fuelled.request, "iron-ore"),
          tostring(status(deliveries.fuelled.request)),
          count(deliveries.liquid_fuelled.request, "copper-ore"),
          tostring(status(deliveries.liquid_fuelled.request)),
          count(deliveries.dry.request, "sulfur"),
          tostring(status(deliveries.dry.request)),
          count(deliveries.connected),
          tostring(status(deliveries.connected)),
          count(armor.request, armor.item),
          count(destroyed.request, destroyed.item),
          tostring(destroyed.done),
          tostring(changed.done),
          count(cut.request, cut.item),
          tostring(cut.done),
          tostring(status(cut.request)),
          count(deliveries.mended.request, "pipe"),
          tostring(status(deliveries.mended.request)),
          count(deliveries.rerouted.request, "stone-brick"),
          count(deliveries.buffering.request, "copper-cable"),
          tostring(status(deliveries.buffering.request)),
          count(deliveries.buffering.filling, "copper-cable"),
          tostring(status(deliveries.buffering.filling)),
          count(deliveries.prioritised.request, "stone"),
          tostring(status(deliveries.prioritised.request)),
          deliveries.liquid.request.get_fluid_count("water"),
          tostring(status(deliveries.liquid.request)),
          deliveries.steam.request.get_fluid_count("steam"),
          tostring(status(deliveries.steam.request)),
          deliveries.fallback.request.get_fluid_count("crude-oil"),
          tostring(status(deliveries.fallback.request)),
          remote.call("jatz-distribution", "get_freighter_stored", deliveries.stored.request).amount,
          tostring(status(deliveries.stored.request)),
          remote.call("jatz-distribution", "freighter_counts", deliveries.liquid_remote),
          count(deliveries.runover.request, "iron-ore"),
          tostring(status(deliveries.runover.request)),
          count(deliveries.ambush.request, "copper-ore"),
          tostring(status(deliveries.ambush.request)),
          tostring(deliveries.ambush.killed),
          remote.call("jatz-distribution", "freighter_counts", deliveries.unloaded),
          count(deliveries.unloaded_into, FREIGHTER),
          deliveries.store.get_item_count(FREIGHTER),
          #surface.find_entities_filtered({ name = DRONES })
        )
      )
    end
    return false
  end
  result.delivered = count(deliveries.connected)
  local researched = deliveries.researched
  result.researched_speed = math.floor(researched.first_speed * 100 + 0.5) / 100
  result.researched_speed_reversed = math.floor(researched.reversed_speed * 100 + 0.5) / 100
  result.researched_first_load = researched.first_load
  result.researched_received = count(researched.request)
  if deliveries.mining then
    result.mining = {
      zone = deliveries.mining.zone,
      delivered = count(deliveries.mining.request, "iron-ore"),
      left = deliveries.mining.mine.get_output_inventory().get_item_count("iron-ore"),
    }
  end
  result.provider_left = count(deliveries.provider)
  result.island_received = count(deliveries.island)
  result.request_status = status(deliveries.connected)
  result.island_status = status(deliveries.island)
  result.unpaved_status = status(deliveries.unpaved)
  result.road_samples = deliveries.road_samples
  -- The road's south edge is the tile row at y 57; the straight route stays at y 47.
  result.detour = deliveries.deepest - 47.5
  assert(result.road_samples > 0, "no freighter was ever seen driving")
  -- It stands one second at each loading zone before loading, and before unloading.
  local stops = deliveries.stops
  result.loading_stop = stops.loaded - stops.at_provider
  result.unloading_stop = stops.unloaded - stops.at_home
  for _, stop in ipairs({ result.loading_stop, result.unloading_stop }) do
    assert(stop >= 50 and stop <= 70, "a freighter stood " .. stop .. " ticks to load or unload, not 60")
  end
  -- In alt mode a loaded freighter shows its cargo's icon, an empty one nothing.
  result.empty_icons = stops.empty_icons
  result.loaded_icons = stops.loaded_icons
  assert(stops.empty_icons == "", "an empty freighter shows a cargo icon: " .. stops.empty_icons)
  assert(
    stops.loaded_icons == "utility/entity_info_dark_background item/iron-plate",
    "a freighter loaded with iron plates shows: " .. stops.loaded_icons
  )
  -- Kept unswapped while the sticker lasts, it shows the icon; painted after, the new one does.
  for _, icons in ipairs({ deliveries.sticky.loaded_icons or "", deliveries.sticky.painted_icons or "" }) do
    assert(icons == "utility/entity_info_dark_background item/iron-plate", "the sticky freighter shows: " .. icons)
  end
  assert(
    deliveries.cargo_icons["utility/entity_info_dark_background fluid/water"],
    "no freighter carrying water showed its icon"
  )
  local home, out = remote.call("jatz-distribution", "freighter_counts", deliveries.connected)
  assert(home == 3 and out == 0, "the delivered freighter was not returned to its slot")
  assert(not stops.drone.valid, "the unloaded freighter did not park")
  -- Grey on the way out, iron plates' paint on the way home.
  result.paint_out = stops.empty_paint
  result.paint_home = stops.home_paint
  result.paint_swapped = stops.swapped
  local sticky = deliveries.sticky
  result.sticker_kept = sticky.kept == true
  result.sticker_then_painted = sticky.painted_after_sticker == true and sticky.painted_on_road == true
  result.sticky_received = count(sticky.request, sticky.item)
  local paints = prototypes.mod_data["jatz-freighter-colors"].data
  result.paint_iron_plate = paints.items["iron-plate"] == IRON_PAINT
  result.paint_water = paints.fluids.water == WATER_PAINT
  assert(result.detour > 9, "the freighter did not follow the road south")
  local delivered = armor.request.get_inventory(defines.inventory.chest).find_item_stack("modular-armor")
  result.armor_equipment = delivered.grid and #delivered.grid.equipment or 0
  if deliveries.food then
    local food = deliveries.food.request.get_inventory(defines.inventory.chest).find_item_stack("yumako")
    result.food_spoiled = food.spoil_percent
    assert(food.spoil_percent >= 0.5, "food arrived fresher than it left")
  end
  result.full_status = status(full.request)
  result.full_provider_left = count(full.provider, full.item)
  result.redelivered_after_destroy = count(destroyed.request, destroyed.item)
  -- Robots replaced the destroyed freighter: its depot asked for one, and has its 3 again.
  result.destroyed_replacement_requested = destroyed.requested
  result.destroyed_restocked = remote.call("jatz-distribution", "freighter_counts", destroyed.request)
  result.freighter_repaired = deliveries.repaired
  -- Enemies: the biter on the road was run over by the freighter (impact damage), which delivered
  -- anyway; the player beside it was unhurt. Biters destroyed the ambushed freighter; its depot
  -- asked for a replacement at once, its other freighters filled the request, and robots brought
  -- the replacement.
  local runover, ambush, killed = deliveries.runover, deliveries.ambush, storage.killed or {}
  result.runover_received = count(runover.request, runover.item)
  result.runover_biter = killed[runover.biter_id] or "alive"
  result.bystander_unhurt = runover.bystander.health == runover.bystander.max_health
  result.ambush_killed_by = killed[ambush.drone_id] or "unknown"
  result.ambush_exploded = ambush.exploded
  result.ambush_wrecks = ambush.wrecks
  result.ambush_wreck_faces_freighter = ambush.wreck_faces_freighter
  result.ambush_replacement_requested = ambush.requested
  result.ambush_received = count(ambush.request, ambush.item)
  result.ambush_freighters_home = remote.call("jatz-distribution", "freighter_counts", ambush.request)
  -- Freighters out pollute a little, credited to them in the pollution statistics.
  result.freighters_polluted = game.get_pollution_statistics(surface).get_input_count(DRONE) > 0
  result.filled_reached_provider = deliveries.handfilled.reached == true
  result.filled_provider_left = count(deliveries.handfilled.provider, deliveries.handfilled.item)
  result.filled_received = count(deliveries.handfilled.request, deliveries.handfilled.item)
  local deconstructing = deliveries.deconstructing
  result.deconstructing_reached_provider = deconstructing.reached == true
  result.deconstructing_provider_left = count(deconstructing.provider, deconstructing.item)
  result.deconstructing_received = count(deconstructing.request, deconstructing.item)
  result.deconstructing_still_marked = deconstructing.request.to_be_deconstructed()
  result.changed_provider_left = count(changed.provider, changed.item)
  result.changed_received = count(changed.request, changed.item)
  result.changed_status = status(changed.request)
  result.cut_provider_left = count(cut.provider, cut.item)
  result.cut_received = count(cut.request, cut.item)
  result.cut_status = status(cut.request)
  -- Without a retry on road changes, the 10 s cooldown would hold this one back. The trip includes
  -- its two 1 s stops to load and unload, and the 12-tile drive there and back at the drone's speed.
  result.mended_delay = deliveries.mended.delivered - deliveries.mended.done
  local mended_trip = 2 * 12 / prototypes.entity[DRONE].speed + 2 * 60
  assert(result.mended_delay < mended_trip + 280, "the mended road was used late: " .. result.mended_delay .. " ticks")
  result.rerouted_received = count(deliveries.rerouted.request, "stone-brick")
  result.rerouted_from_farther = 10 - count(deliveries.rerouted.provider, "stone-brick")
  result.orphaned_provider_left = count(deliveries.orphaned.provider, "wooden-chest")
  result.shortest_from_far = 10 - count(deliveries.shortest.far, "coal")
  result.shortest_from_near = 10 - count(deliveries.shortest.near, "coal")
  local tunnel = deliveries.tunnel
  local paired = tunnel.west.fluidbox_neighbours[1] or {}
  result.tunnel_paired = paired[1] ~= nil and paired[1].unit_number == tunnel.east.unit_number
  result.tunnel_received = count(tunnel.request, "radar")
  result.tunnel_went_under = deliveries.tunnel_under == true
  result.shortcut_received = count(deliveries.shortcut.request, "small-lamp")
  result.shortcut_went_under = deliveries.shortcut_under == true
  result.shortcut_drove_round = deliveries.shortcut_round == true
  result.series_received = count(deliveries.series.request, "medium-electric-pole")
  local under = deliveries.series.under
  result.series_went_under = under.west == true and under.middle == true and under.east == true
  result.series_drove_round = deliveries.series_round == true
  result.island_freighter_sent = deliveries.island_sent == true
  local roads = storage.depot_roads
  result.connected_by_depot_roads = count(roads.request, "small-electric-pole")
  result.concrete_restored = surface.get_tile(-47, 11).name
  result.grass_restored = surface.get_tile(-41, 11).name
  result.road_kept_on_removal = surface.get_tile(-35, 11).name
  result.covered_kept = surface.get_tile(-29, 11).name
  result.shared_kept = roads.shared_kept
  result.shared_restored = surface.get_tile(40, 11).name
  -- The freighter heading for the removed provider went on to the other one itself.
  result.rerouted_same_freighter = not deliveries.rerouted.replaced
  -- The freighter of a removed request depot left at once, rather than driving on.
  result.orphaned_left_after = deliveries.orphaned.left - deliveries.orphaned.done
  assert(result.orphaned_left_after <= 2, "orphaned freighter kept driving: " .. result.orphaned_left_after .. " ticks")
  -- Several freighters, sent one after another, from both providers, all back in the slot.
  local multi = deliveries.multi
  local departures = {}
  for _, departed in pairs(multi.seen) do
    departures[#departures + 1] = departed
  end
  table.sort(departures)
  result.multi_freighters_sent = #departures
  result.multi_spacing = departures[2] and departures[2] - departures[1] or 0
  -- At least a second between departures; the drone is sampled each tick near the zone.
  assert(result.multi_spacing >= 60, "freighters left too close together: " .. result.multi_spacing .. " ticks apart")
  result.multi_received = count(multi.request, "iron-stick")
  result.multi_from_near = 30 - count(multi.near, "iron-stick")
  result.multi_from_far = 40 - count(multi.far, "iron-stick")
  result.multi_freighters_home = remote.call("jatz-distribution", "freighter_counts", multi.request)
  -- Only one freighter fetched from the provider keeping a minimum.
  local minimum = deliveries.minimum
  result.minimum_delivered = count(minimum.first, "iron-chest") + count(minimum.second, "iron-chest")
  result.minimum_kept = count(minimum.provider, "iron-chest")
  result.no_trucks_status = status(deliveries.no_trucks)
  local buffering = deliveries.buffering
  result.buffered_request = count(buffering.request, "copper-cable")
  result.buffer_taken_from = 30 - count(buffering.stocked, "copper-cable")
  result.buffer_filled = count(buffering.filling, "copper-cable")
  result.buffer_provider_left = count(buffering.provider, "copper-cable")
  assert(count(deliveries.swap_pickup.source, "wood") == 10, "replacement lost its promised buffer pickup")
  result.upward_buffers = {}
  for index, row in ipairs(deliveries.upward) do
    local held = {}
    for n, buffer in ipairs(row.depots) do
      held[n] = row.fluid and buffer.get_fluid_count(row.item) or count(buffer, row.item)
    end
    result.upward_buffers[index] = held
  end
  result.upward_temperature = deliveries.upward[2].depots[3].get_fluid(1).temperature
  local circuit = deliveries.circuit
  result.circuit_before = circuit.before
  result.circuit_walls = count(circuit.request, "stone-wall")
  result.circuit_lamps = count(circuit.lamps, "small-lamp")
  result.circuit_after = monitor_reading(circuit.monitor)
  result.circuit_status_after = circuit.gated.custom_status == nil
  result.circuit_readings_after = readings_shown(circuit.readings)
  -- The pasted monitor took its output back; the shared group kept its signal.
  local pasted = circuit.pasted.get_control_behavior()
  local first = pasted.get_section(1)
  result.monitor_pasted = {
    shows = readings_shown({ pasted = circuit.pasted }).pasted,
    own = pasted.enabled
      and pasted.sections_count == 1
      and first.group == ""
      and first.active
      and first.multiplier == 1,
    group = readings_shown({ source = circuit.grouped[1], other = circuit.grouped[2] }),
  }
  -- Each depot condition against a lamp's, the game's own, on the same wires.
  result.condition_parity = {}
  for name, case in pairs(deliveries.parity) do
    result.condition_parity[name] = {
      native = not case.lamp.get_control_behavior().disabled,
      depot = remote.call("jatz-distribution", "get_circuit", case.depot).fulfilled,
    }
  end
  -- What each condition reads, long after the monitor first counted: the circuit network without
  -- the depot's own wood, or its own wood.
  local modes = deliveries.modes
  local function holds(name, constant)
    if constant then
      local condition = { first_signal = { type = "item", name = "wood" }, comparator = ">", constant = constant }
      remote.call("jatz-distribution", "set_circuit", modes[name], true, condition)
    end
    return remote.call("jatz-distribution", "get_circuit", modes[name]).fulfilled
  end
  result.circuit_modes = {
    -- What the wires carry: 300 + 2800 on the red one; on the green one, the monitor's 2800 (the
    -- remote provider: the other two are switched off) and the monitored depot's own 300.
    wired_wire = modes.wired
      .get_circuit_network(defines.wire_connector_id.circuit_red)
      .get_signal({ type = "item", name = "wood" }),
    monitored_wire = modes.monitored
      .get_circuit_network(defines.wire_connector_id.circuit_green)
      .get_signal({ type = "item", name = "wood" }),
    wired = holds("wired"),
    monitored = holds("monitored"),
    own = holds("own"),
    own_mode = remote.call("jatz-distribution", "get_circuit", modes.own).mode,
    wired_2700 = holds("wired", 2700),
    monitored_2700 = holds("monitored", 2700),
    own_300 = holds("own", 300),
  }
  -- Wood taken out of a depot reading the circuit network this tick, after the mod sampled it (its
  -- on_tick runs first): the wire still carries its 300, so 300 is what it takes back out
  -- (Pullfrog's review of 08bed57). 2800 elsewhere is not more than 2900, before or after.
  local before_transfer = holds("wired", 2900)
  modes.wired.remove_item({ name = "wood", count = 200 })
  result.circuit_transfer = {
    before = before_transfer,
    after = holds("wired"),
    wire = modes.wired
      .get_circuit_network(defines.wire_connector_id.circuit_red)
      .get_signal({ type = "item", name = "wood" }),
    held = modes.wired.get_item_count("wood"),
  }
  -- A cloned monitor put none of the original's count on the wire before its first update.
  result.monitor_clone = { before = deliveries.cloning.before, after = deliveries.cloning.after }
  -- The other force's provider, merged into the player's at tick 299, now counts.
  result.monitor_after_merge = readings_shown({ shown = modes.monitor }).shown
  local prioritised = deliveries.prioritised
  result.priority_from_far = 20 - count(prioritised.far, "stone")
  result.priority_from_near = 20 - count(prioritised.near, "stone")
  local full_loads = deliveries.full_loads
  result.full_loads_received = count(full_loads.request, "iron-chest")
  result.full_loads_from_near = 10 - count(full_loads.near, "iron-chest")
  result.full_loads_from_far = 40 - count(full_loads.far, "iron-chest")
  local minimum_load = deliveries.minimum_load
  result.minimum_load_received = count(minimum_load.request, minimum_load.item)
  result.minimum_load_near_left = count(minimum_load.near, minimum_load.item)
  result.minimum_load_far_left = count(minimum_load.far, minimum_load.item)
  local liquid = deliveries.liquid
  result.water_delivered = liquid.request.get_fluid_count("water")
  result.water_provider_left = liquid.provider.get_fluid_count("water")
  local steam = deliveries.steam
  result.steam_delivered = steam.request.get_fluid_count("steam")
  result.steam_temperature = math.floor(steam.request.get_fluid(1).temperature + 0.5)
  result.steam_buffer_left = steam.buffer.get_fluid_count("steam")
  result.steam_provider_left = steam.provider.get_fluid_count("steam")
  local fallback = deliveries.fallback
  result.fallback_delivered = fallback.request.get_fluid_count("crude-oil")
  result.fallback_buffer_left = fallback.buffer.get_fluid_count("crude-oil")
  local stored = deliveries.stored
  local in_freighters = remote.call("jatz-distribution", "get_freighter_stored", stored.request)
  result.storage_held = {
    tank = math.floor(stored.request.get_fluid_count("water") + 0.5),
    freighters = math.floor(in_freighters.amount + 0.5),
  }
  result.storage_provider_left = math.floor(stored.provider.get_fluid_count("water") + 0.5)
  result.liquid_robots_delivered = remote.call("jatz-distribution", "freighter_counts", deliveries.liquid_remote)
  result.trimmed_requests = remote.call("jatz-distribution", "requested_freighters", deliveries.trimmed)
  result.dropped_requested_again = remote.call("jatz-distribution", "requested_freighters", deliveries.dropped)
  result.dropped_slot = remote.call("jatz-distribution", "freighter_counts", deliveries.dropped)
  result.sent_away_requested = remote.call("jatz-distribution", "requested_freighters", deliveries.sent_away)
  result.untagged_requested_again = remote.call("jatz-distribution", "requested_freighters", deliveries.untagged)
  result.filled_by_hand_requests = remote.call("jatz-distribution", "requested_freighters", deliveries.filled)
  result.partly_filled_requests = remote.call("jatz-distribution", "requested_freighters", deliveries.partly)
  result.built_filled_requests = remote.call("jatz-distribution", "requested_freighters", deliveries.built)
  result.robots_delivered = deliveries.robots_delivered
  result.robots_removal_marked = deliveries.removal_started
  result.slot_after_removal = remote.call("jatz-distribution", "freighter_counts", deliveries.remote)
  result.storage_after_removal = deliveries.store.get_item_count(FREIGHTER)
  result.absorbed = remote.call("jatz-distribution", "freighter_counts", deliveries.absorbing)
  result.absorbed_left_in_chest = count(deliveries.absorbing, FREIGHTER)
  local on_depot, other_kept = 0, 0
  for _, proxy in
    pairs(surface.find_entities_filtered({ name = "item-request-proxy", position = deliveries.two_proxies.position }))
  do
    if proxy.proxy_target == deliveries.two_proxies then
      for _, plan in pairs(proxy.insert_plan) do
        local name = type(plan.id.name) == "string" and plan.id.name or plan.id.name.name
        for _, position in pairs(plan.items.in_inventory) do
          if name == FREIGHTER then
            on_depot = on_depot + (position.count or 1)
          elseif name == "iron-plate" then
            other_kept = other_kept + (position.count or 1)
          end
        end
      end
    end
  end
  result.two_proxies_left_on_depot = on_depot
  result.two_proxies_other_kept = other_kept
  result.two_proxies_requested = remote.call("jatz-distribution", "requested_freighters", deliveries.two_proxies)
  result.unloaded_slot = remote.call("jatz-distribution", "freighter_counts", deliveries.unloaded)
  result.unloaded_taken = count(deliveries.unloaded_into, FREIGHTER)
  -- Only parked freighters remain at the depot. The orphaned delivery exploded on the road.
  result.orphaned_freighters_dropped = on_ground(surface, { { 60, 18 }, { 66, 24 } })
  result.destroyed_freighters_dropped = on_ground(surface, { { 57, 25 }, { 64, 32 } })
  -- No other cargo was left on the ground.
  local _, other = on_ground(surface, { { -80, -80 }, { 80, 80 } })
  result.spilled = other
  -- Fuel: filled up before loading, 5 of 10 coal (20 MJ) or 50 of 100 petroleum gas taken, the
  -- freighter home with a full tank less the 44 tiles it drove after; the dry one stayed home
  -- until there was fuel. A Fuel depot turned by script turned its tank too.
  local fuelled, liquid_fuelled, dry = deliveries.fuelled, deliveries.liquid_fuelled, deliveries.dry
  result.fuel_stop_first = fuelled.at_fuel ~= nil and fuelled.loaded ~= nil and fuelled.at_fuel < fuelled.loaded
  result.fuel_delivered = count(fuelled.request, "iron-ore")
  result.fuel_coal_left = count(fuelled.fuel, "coal")
  result.fuel_hover, result.fuel_hover_diode = fuelled.hover, fuelled.hover_diode
  result.fuel_left_mj =
    math.floor(remote.call("jatz-distribution", "freighter_fuel", fuelled.request).home[1] / 1000000)
  result.liquid_fuel_delivered = count(liquid_fuelled.request, "copper-ore")
  result.liquid_fuel_taken = math.floor(100 - liquid_fuelled.tank.get_fluid_count("petroleum-gas") + 0.5)
  result.no_fuel_status = dry.waiting_status
  result.no_fuel_received_before = dry.waiting_received
  result.no_fuel_status_after_coal = dry.after_coal_status
  result.no_fuel_received_after = count(dry.request, "sulfur")
  result.no_fuel_coal_left = count(dry.fuel, "coal")
  local turned = storage.turned_fuel
  result.fuel_tank_turned = turned.tank.valid
    and turned.tank.direction == turned.depot.direction
    and turned.depot.direction ~= turned.from
  return true
end

script.on_init(function()
  -- The undo scenario (scenarios/undo) runs alone: no check world beside it.
  if script.level.mod_name == "jatz-distribution-check" then
    return
  end
  local surface = game.create_surface("jatz-check", { width = 160, height = 160 })
  surface.request_to_generate_chunks({ 0, 0 }, 3)
  surface.force_generate_chunk_requests()
  for _, entity in pairs(surface.find_entities()) do
    entity.destroy()
  end
  local tiles = {}
  for x = -72, 72 do
    for y = -72, 72 do
      tiles[#tiles + 1] = { name = "concrete", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  -- Start without any map-generated decoratives, so the loading zone checks see only their own.
  surface.destroy_decoratives({})

  local result = {
    engine = script.active_mods.base,
    mod = script.active_mods["jatz-distribution"],
    recipes = {},
    ghosts = 0,
    placed = 0,
    wrecks = {},
    rotations = 0,
    pipe_connections = 0,
    localised_names = {},
    cleared_zones = 0,
    slot_counts = {},
    tank_sizes = {},
    wired_depots = 0,
  }
  check_research(result)
  for row, role in ipairs(ROLES) do
    check_depot(surface, role, row - 1, result)
  end
  check_loading_zone_clearing(surface, result)

  -- Players place the freighter as a car only with the jatz-freighter-drivable startup setting,
  -- off by default (as here); the car stays defined, so a script-made one still drives below.
  result.freighter_placeable = settings.startup["jatz-freighter-drivable"].value
  check_recipe(FREIGHTER, result, not result.freighter_placeable)
  -- Drawn at 60% of the artwork's scale, with the boxes scaled to match.
  local box = prototypes.entity[FREIGHTER].collision_box
  result.freighter_box = { box.right_bottom.x - box.left_top.x, box.right_bottom.y - box.left_top.y }
  check_road(result)
  if script.active_mods["space-age"] then
    assert(settings.startup["jatz-maglev"].value and not settings.startup["jatz-maglev-on-planets"].value)
    local tech = prototypes.technology["jatz-maglev"]
    assert(tech.enabled and tech.research_unit_count == 200 and tech.research_unit_energy == 30 * 60)
    local packs = {
      ["automation-science-pack"] = true,
      ["logistic-science-pack"] = true,
      ["chemical-science-pack"] = true,
      ["space-science-pack"] = true,
    }
    for _, pack in ipairs(tech.research_unit_ingredients) do
      assert(packs[pack.name] and pack.amount == 1)
      packs[pack.name] = nil
    end
    assert(next(packs) == nil)
    for _, name in ipairs({ "jatz-truss-freighter", "jatz-magnetic-road" }) do
      record_recipe(name, name, result)
      local names = {
        item = locale_key(prototypes.item[name].localised_name),
        recipe = locale_key(prototypes.recipe[name].localised_name),
        description = locale_key(prototypes.item[name].localised_description),
      }
      if name == "jatz-truss-freighter" then
        names.entity = locale_key(prototypes.entity["jatz-truss-freighter-drone"].localised_name)
      else
        names.tile = locale_key(prototypes.tile[name].localised_name)
      end
      result.localised_names[name] = names
    end
  else
    assert(not settings.startup["jatz-maglev"] and not settings.startup["jatz-maglev-on-planets"])
    assert(not helpers.is_valid_sprite_path("jatz-vortizer-icon"))
    assert(not helpers.is_valid_sprite_path("jatz-magnetic-road-icon"))
    assert(not prototypes.tile["jatz-magnetic-road"] and not prototypes.item["jatz-truss-freighter"])
    assert(not prototypes.technology["jatz-maglev"] and not prototypes.surface_property["jatz-space-platform"])
  end
  check_recipe(MONITOR, result)
  check_recipe(TUNNEL, result)
  -- With Space Age, the freighter fuelled with carbon.
  if prototypes.recipe[FREIGHTER_CARBON] then
    record_recipe(FREIGHTER_CARBON, FREIGHTER, result)
    result.localised_names[FREIGHTER_CARBON] =
      { recipe = locale_key(prototypes.recipe[FREIGHTER_CARBON].localised_name) }
  end
  check_road_placement(surface, result)
  -- The request panel's status light uses the game's own status indicators.
  result.status_lights = 0
  for _, sprite in ipairs({
    "utility/status_working",
    "utility/status_yellow",
    "utility/status_not_working",
    "utility/status_inactive",
  }) do
    assert(helpers.is_valid_sprite_path(sprite), sprite .. " is not a sprite")
    result.status_lights = result.status_lights + 1
  end
  setup_depot_roads(surface, result)
  if script.active_mods.AsphaltRoadsPatched then
    local position = { -35, 11 }
    local marking = marked_asphalt()
    surface.set_tiles({ { name = marking, position = position } })
    local entity = depot(surface, "provider", -34.5, 9.5)
    assert(surface.get_tile(position).name == marking, "asphalt: depot paved over its loading zone")
    entity.destroy()
    assert(surface.get_tile(position).name == marking, "asphalt: removing the depot replaced the asphalt")
    surface.set_tiles({ { name = ROAD, position = position } })
  end
  check_menu_placement(result)
  check_trash_unrequested(surface)
  setup_deliveries(surface, result)
  setup_storage_delivery()
  if script.active_mods.AsphaltRoadsPatched then
    storage.asphalt_obstacles = {
      setup_asphalt_obstacle("built"),
      setup_asphalt_obstacle("paved"),
      setup_asphalt_obstacle("raised"),
    }
  end
  setup_storage_charged()
  setup_liquid_storage_dispatch()
  setup_storage_promises()
  setup_mining(surface)
  setup_circuit_outputs()
  setup_robot_access(result)
  check_milestones(result)
  local start = { 0.5, 30.5 }
  assert(surface.can_place_entity({ name = FREIGHTER, position = start, force = "player" }), "freighter: cannot place")
  local freighter = surface.create_entity({ name = FREIGHTER, position = start, force = "player" })
  assert(freighter.get_fuel_inventory().insert({ name = "coal", count = 50 }) == 50, "freighter: cannot fuel")
  local driver = surface.create_entity({ name = "character", position = { 3.5, 30.5 }, force = "player" })
  freighter.set_driver(driver)
  assert(freighter.get_driver() == driver, "freighter: cannot be entered")
  freighter.riding_state = {
    acceleration = defines.riding.acceleration.accelerating,
    direction = defines.riding.direction.straight,
  }
  storage.freighter = freighter
  storage.start = { x = freighter.position.x, y = freighter.position.y }
  storage.result = result
end)

-- What killed the entities the enemy checks watch, as "killer/damage type", by unit_number.
script.on_event(defines.events.on_entity_died, function(event)
  storage.killed = storage.killed or {}
  storage.killed[event.entity.unit_number] = string.format(
    "%s/%s",
    event.cause and event.cause.name or "none",
    event.damage_type and event.damage_type.name or "none"
  )
end)

script.on_event(defines.events.on_tick, function(event)
  local result = storage.result
  if result then
    check_liquid_storage_dispatch(event.tick)
  end
  if not result or result.written then
    return
  end
  local surface = game.surfaces["jatz-check"]
  if event.tick % 10 == 0 then
    check_freighters_on_road(surface)
  end
  watch_researched(surface)
  if storage.asphalt_obstacles then
    local done = true
    for _, lane in ipairs(storage.asphalt_obstacles) do
      watch_asphalt_obstacle(lane, event.tick)
      done = done and lane.done
    end
    if done then
      storage.asphalt_obstacles = nil
    end
  end
  watch_storage_delivery(result)
  watch_storage_robot_access(result)
  watch_circuit_outputs(result)
  interfere(surface)
  lay_road_under(surface, result)
  if not result.driven_tiles and event.tick >= DRIVE_TICKS then
    local freighter = storage.freighter
    local dx, dy = freighter.position.x - storage.start.x, freighter.position.y - storage.start.y
    result.driven_tiles = math.sqrt(dx * dx + dy * dy)
    result.speed = freighter.speed
    assert(result.driven_tiles > 1, "freighter: did not drive")
  end
  if result.driven_tiles and deliveries_finished(surface, event.tick, result) then
    result.written = true
    record_robot_access(result)
    helpers.write_file("jatz-distribution-check.json", helpers.table_to_json(result), false)
    log("JATZ_DISTRIBUTION_CHECK passed")
  end
end)
