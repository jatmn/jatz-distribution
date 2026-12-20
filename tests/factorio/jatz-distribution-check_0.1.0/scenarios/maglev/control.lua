-- SPDX-License-Identifier: LGPL-3.0-only
-- Exercise native platform construction, hub requests and engine pathfinding.
local ROAD, TRUSS = "jatz-magnetic-road", "jatz-truss-freighter"
local MAGLEV = "jatz-truss-freighter-drone"
local function call(method, ...)
  return remote.call("jatz-distribution", method, ...)
end

local function depot(surface, role, x, loading_y)
  local params = {
    name = "jatz-" .. role .. "-depot",
    position = { x + 0.5, (loading_y or 0) - 1.5 },
    force = "player",
    raise_built = true,
  }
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
    force.create_space_platform({ name = "Vortizer", planet = "nauvis", starter_pack = "space-platform-starter-pack" })
  platform.apply_starter_pack()
  local surface = platform.surface
  local tiles = {}
  for x = 5, 30 do
    for y = -4, 11 do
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
  -- Player paste obeys surface restrictions. Direct script set_recipe bypasses them.
  local target = ground.create_entity({ name = "assembling-machine-3", position = { 15.5, 6.5 }, force = force })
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
    assembler.set_recipe("iron-gear-wheel")
    target.copy_settings(assembler, player)
    assert(target.get_recipe().name == "iron-gear-wheel", "ordinary settings paste failed")
    target.set_recipe(nil)
    assembler.set_recipe(name)
    target.copy_settings(assembler, player)
    assert(not target.get_recipe(), "could paste " .. name .. " on a planet")
    assert(prototypes.recipe[name].hidden_from_player_crafting)
    for _, part in ipairs(recipe.ingredients) do
      assert(assembler.insert({ name = part.name, count = part.amount }) == part.amount)
      assert(player.insert({ name = part.name, count = part.amount }) == part.amount)
    end
    assert(player.get_craftable_count(name) == 0, "handcraftable on Nauvis")
    storage.machines[name] = assembler
  end
  target.destroy()
  -- A separate three-wide road carries fluid traffic alongside the single lane.
  assert(platform.hub.insert({ name = ROAD, count = 52 }) == 52)
  for x = 8, 20 do
    for _, y in ipairs({ 0, 9, 10, 11 }) do
      assert(surface.create_entity({
        name = "tile-ghost",
        inner_name = ROAD,
        position = { x + 0.5, y + 0.5 },
        force = force,
      }))
    end
  end
  storage.surface = surface
  storage.ground = ground
end

local function deliver(surface, hub)
  local provider, request = depot(surface, "provider", 8), depot(surface, "request", 20)
  assert(provider.insert({ name = "iron-plate", count = 25 }) == 25)
  if hub then
    -- One spare. Destroy the first vehicle on its outward leg below.
    assert(hub.insert({ name = TRUSS, count = 2 }) == 2)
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
    -- Startup settings must keep their icons even after opting out.
    assert(helpers.is_valid_sprite_path("jatz-vortizer-icon"))
    assert(helpers.is_valid_sprite_path("jatz-magnetic-road-icon"))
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
            or prototypes.surface_property["jatz-space-platform"]
            or prototypes.tile["space-platform-foundation"].allows_being_covered
          )
      )
      helpers.write_file("maglev.json", helpers.table_to_json({ enabled = false }))
      return
    end
    local stack_size = settings.startup["jatz-road-stack-size"].value
    assert(prototypes.item["jatz-road"].stack_size == stack_size and prototypes.item[ROAD].stack_size == stack_size)
    setup(game.get_player(1))
    if script.active_mods["blueprint-sandboxes"] then
      local lab = game.create_surface("bpsb-lab-p-check", { width = 64, height = 64 })
      lab.request_to_generate_chunks({ 0, 0 }, 2)
      lab.force_generate_chunk_requests()
      line(lab, "space-platform-foundation")
      storage.lab_request = deliver(lab)
      assert(lab.get_tile(20, 0).name == "space-platform-foundation", "depot paved over the lab deck")
      local ordinary = depot(lab, "request", 14, 8)
      assert(call("request_freighters", ordinary, 1) == 1)
      local order = lab.find_entities_filtered({ name = "item-request-proxy", position = ordinary.position })[1]
      assert(order.item_requests[1].name == "jatz-quinityn-freighter", "ordinary lab road changed fleet")
    end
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
    if storage.lab_request then
      assert(call("freighter_counts", storage.lab_request) == 1, "lab did not accept a parked Vortizer")
      assert(storage.lab_request.get_item_count("iron-plate") == 0, "drove on bare foundation")
      line(storage.lab_request.surface, ROAD)
    end
    storage.request = deliver(surface, surface.platform.hub)
    local provider = depot(surface, "liquid-provider", 8, 9)
    local liquid = depot(surface, "liquid-request", 20, 9)
    assert(provider.insert_fluid({ name = "water", amount = 500 }) == 500)
    assert(call("add_freighters", liquid, 1, "uncommon") == 1)
    assert(call("set_request", liquid, "water", 500))
    storage.liquid = liquid

    -- Ten tiles of fuel for a nine-tile trip each way. The Vortizer runs dry on the return leg.
    local bend = {}
    for y = 0, 5 do
      bend[#bend + 1] = { name = ROAD, position = { 24, y } }
    end
    for x = 25, 28 do
      bend[#bend + 1] = { name = ROAD, position = { x, 5 } }
    end
    surface.set_tiles(bend)
    local dry = depot(surface, "request", 28, 5)
    assert(depot(surface, "provider", 24).insert({ name = "copper-plate", count = 1 }) == 1)
    assert(call("add_freighters", dry, 1) == 1)
    assert(call("set_freighter_fuel", dry, 100000) == 1)
    assert(call("set_request", dry, "copper-plate", 1))
    storage.dry = dry

    if settings.startup["jatz-maglev-on-planets"].value then
      local ground = storage.ground
      for _, e in pairs(ground.find_entities({ { 6, -4 }, { 23, 2 } })) do
        e.destroy()
      end
      -- A real truck is going back to storage. Only the incoming order should
      -- change type when the magnetic road arrives.
      local changing = depot(ground, "request", 13)
      assert(call("add_freighters", changing, 1, "rare") == 1)
      assert(call("remove_freighters", changing, 1) == 1)
      assert(call("request_freighters", changing, 1, "uncommon") == 1)
      line(ground, ROAD)
      ground.set_tiles({ { name = "jatz-road", position = { 14, 0 } } }, true, false, true, true)
      storage.planet_request = deliver(ground)
    end
  elseif tick == 650 and storage.planet_request then
    local proxies = storage.ground.find_entities_filtered({ name = "item-request-proxy", position = { 13.5, -1.5 } })
    local plan = proxies[1].item_requests[1]
    assert(plan.name == TRUSS and plan.quality == "uncommon" and plan.count == 1, "wrong robot request after paving")
    local pickup = proxies[1].removal_plan[1].id
    assert(pickup.name == "jatz-quinityn-freighter" and pickup.quality == "rare", "changed the outgoing truck")
    assert(storage.planet_request.get_item_count("iron-plate") == 0, "crossed ordinary paving")
    line(storage.ground, ROAD)
  elseif tick == 1320 then
    if storage.lab_request then
      assert(storage.lab_request.get_item_count("iron-plate") == 25, "missing sandbox delivery")
    end
    assert(storage.lost and storage.seen and storage.loaded, "replacement Vortizer never drove both ways")
    assert(surface.platform.hub.get_item_count(TRUSS) == 0, "did not use the spare Vortizer")
    assert(storage.liquid.get_fluid_count("water") == 500, "missing three-wide fluid delivery")
    assert(
      storage.request.get_item_count("iron-plate") == 25 and call("freighter_counts", storage.request) == 1,
      "missing delivery or parked Vortizer"
    )
    if storage.planet_request then
      assert(storage.planet_request.get_item_count("iron-plate") == 25, "planetary delivery")
    end
    assert(surface.get_tile(14, 0).order_deconstruction("player"))
  elseif tick == 1550 then
    assert(storage.east and storage.dry.get_item_count("copper-plate") == 1, "missing dry delivery")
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
      if truck.position.x > 23 then
        -- Half a sprite direction either side of east on the straight after the bend.
        if truck.speed < truck.prototype.speed and truck.position.x > 26.5 and truck.position.x < 27.5 then
          assert(math.abs(truck.orientation - 0.25) < 1 / 128, "dry Vortizer driving at an angle")
          storage.east = true
        end
      elseif truck.position.y < 2 then
        if not storage.lost then
          assert(truck.name == MAGLEV and truck.die(), "could not destroy the first Vortizer")
          storage.lost = true
        elseif truck.name == MAGLEV then
          storage.seen = true
        elseif truck.name == MAGLEV .. "-233" then
          storage.loaded = true
        end
      end
    end
  end
end)
