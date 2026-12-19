-- SPDX-License-Identifier: LGPL-3.0-only
-- Exercise native platform construction, hub requests and engine pathfinding.
local ROAD, TRUSS = "jatz-magnetic-road", "jatz-truss-freighter"
local MAGLEV = "jatz-truss-freighter-drone"
local function call(method, ...)
  return remote.call("jatz-distribution", method, ...)
end

local function depot(surface, role, x)
  local params =
    { name = "jatz-" .. role .. "-depot", position = { x + 0.5, -1.5 }, force = "player", raise_built = true }
  assert(surface.can_place_entity(params), "cannot place " .. role)
  return assert(surface.create_entity(params))
end

local function line(surface, tile)
  local tiles = {}
  for x = 8, 20 do
    tiles[#tiles + 1] = { position = { x, 0 }, name = tile }
  end
  surface.set_tiles(tiles, true, false, true, true)
end

local function setup(player)
  local force = player.force
  local planets = settings.startup["jatz-maglev-on-planets"].value
  assert(prototypes.tile[ROAD].collision_mask.layers.jatz_off_road)
  assert(prototypes.entity[MAGLEV].collision_mask.layers.jatz_off_maglev)
  assert(prototypes.tile["jatz-road"].collision_mask.layers.jatz_off_maglev)
  assert(not force.recipes[ROAD].enabled and not force.recipes[TRUSS].enabled)
  force.technologies["jatz-maglev"].researched = true
  local platform =
    force.create_space_platform({ name = "Truss", planet = "nauvis", starter_pack = "space-platform-starter-pack" })
  platform.apply_starter_pack()
  local surface = platform.surface
  local tiles = {}
  for x = 5, 23 do
    for y = -4, 5 do
      tiles[#tiles + 1] = { name = "space-platform-foundation", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  local ground = game.surfaces.nauvis
  local here = player.position
  local pos = { math.floor(here.x) + 2, math.floor(here.y) }
  ground.set_tiles({ { name = "concrete", position = pos } })
  player.cursor_stack.set_stack({ name = ROAD, count = 1 })
  player.build_from_cursor({ position = { pos[1] + 0.5, pos[2] + 0.5 } })
  assert((ground.get_tile(pos).name == ROAD) == planets, "planetary placement")
  player.clear_cursor()
  storage.machines = {}
  for i, name in ipairs({ ROAD, TRUSS }) do
    local recipe = force.recipes[name]
    assert(recipe.enabled)
    local condition = prototypes.recipe[name].surface_conditions[1]
    assert(
      ground.get_property(condition.property) < condition.min
        and surface.get_property(condition.property) >= condition.min
    )
    local assembler =
      surface.create_entity({ name = "assembling-machine-3", position = { 5.5 + 4 * i, 3.5 }, force = force })
    assembler.set_recipe(name)
    for _, part in ipairs(recipe.ingredients) do
      assert(assembler.insert({ name = part.name, count = part.amount }) == part.amount)
    end
    storage.machines[name] = assembler
  end
  assert(platform.hub.insert({ name = ROAD, count = 13 }) == 13)
  for x = 8, 20 do
    assert(
      surface.create_entity({ name = "tile-ghost", inner_name = ROAD, position = { x + 0.5, 0.5 }, force = force })
    )
  end
  storage.surface = surface
  storage.ground = ground
end

local function deliver(surface, hub)
  local provider, request = depot(surface, "provider", 8), depot(surface, "request", 20)
  assert(provider.insert({ name = "iron-plate", count = 25 }) == 25)
  if hub then
    assert(hub.insert({ name = TRUSS, count = 1 }) == 1)
    assert(call("request_freighters", request, 1) == 1)
  else
    assert(request.insert({ name = TRUSS, count = 1 }) == 1)
  end
  assert(call("set_request", request, "iron-plate", 25))
  return request
end

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  if tick == 1 then
    if not settings.startup["jatz-maglev"].value then
      assert(
        not (
            prototypes.item[ROAD]
            or prototypes.item[TRUSS]
            or prototypes.tile[ROAD]
            or prototypes.recipe[ROAD]
            or prototypes.recipe[TRUSS]
            or prototypes.entity[MAGLEV]
            or prototypes.technology["jatz-maglev"]
          )
      )
      helpers.write_file("maglev.json", helpers.table_to_json({ enabled = false }))
      return
    end
    setup(game.get_player(1))
  end
  local surface = storage.surface
  if not surface then
    return
  end
  for _, machine in pairs(storage.machines) do
    machine.energy = 1e6
  end
  if tick == 120 then
    for x = 8, 20 do
      local tile = surface.get_tile(x, 0)
      assert(tile.name == ROAD and tile.hidden_tile == "space-platform-foundation", "platform did not pave " .. x)
    end
    storage.request = deliver(surface, surface.platform.hub)
    if settings.startup["jatz-maglev-on-planets"].value then
      local ground = storage.ground
      for _, e in pairs(ground.find_entities({ { 6, -4 }, { 23, 2 } })) do
        e.destroy()
      end
      line(ground, ROAD)
      ground.set_tiles({ { name = "jatz-road", position = { 14, 0 } } }, true, false, true, true)
      storage.planet_request = deliver(ground)
    end
  elseif tick == 650 and storage.planet_request then
    assert(storage.planet_request.get_item_count("iron-plate") == 0, "crossed ordinary paving")
    line(storage.ground, ROAD)
  elseif tick == 1320 then
    assert(storage.seen and storage.loaded, "Truss never drove both ways")
    assert(
      storage.request.get_item_count("iron-plate") == 25 and call("freighter_counts", storage.request) == 1,
      "missing delivery or parked Truss"
    )
    if storage.planet_request then
      assert(storage.planet_request.get_item_count("iron-plate") == 25, "planetary delivery")
    end
    assert(surface.get_tile(14, 0).order_deconstruction("player"))
  elseif tick == 1550 then
    assert(surface.get_tile(14, 0).name == "space-platform-foundation", "mining removed the foundation")
    for name, machine in pairs(storage.machines) do
      assert(machine.get_output_inventory().get_item_count(name) > 0, "did not craft " .. name)
    end
    helpers.write_file(
      "maglev.json",
      helpers.table_to_json({ enabled = true, planets = storage.planet_request ~= nil })
    )
  end
  if tick % 10 == 0 and tick < 1320 then
    for _, truck in pairs(surface.find_entities_filtered({ type = "unit", force = "player" })) do
      assert(surface.get_tile(truck.position).name == ROAD, "left magnetic road")
      if truck.name == MAGLEV then
        storage.seen = true
      end
      if truck.name == MAGLEV .. "-233" then
        storage.loaded = true
      end
    end
  end
end)
