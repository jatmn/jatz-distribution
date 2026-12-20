-- SPDX-License-Identifier: LGPL-3.0-only
-- Tunnel crossings after the roads are known: a busy pathfinder, a reroute underground, a road
-- that joins the two networks, two tunnels in a row, and migration of a saved crossing. Run by
-- tests/lua/logistics.lua, which hands it its helpers (`h`): that file is at the size CI downloads.
return function(h)
  local harness = require("tests.lua.harness")
  local entity, stack, supplied = harness.entity, harness.stack, harness.supplied
  local answer, arrive, plan_of = h.answer, h.arrive, h.plan_of
  local reset, check, settle, trip_of = h.reset, h.check, h.settle, h.trip_of
  local road_removed, tunnelled, joined_round = h.road_removed, h.tunnelled, h.joined_round
  local one_network, stocked, round_between = h.one_network, h.stocked, h.round_between

  do -- A freighter waiting for its roads to be measured, the pathfinder busy: it asks again at its check.
    local logistics = reset()
    local request, _, _, _, restore = joined_round(logistics, "round")
    local trip = trip_of(request)
    trip.drone.position = { x = 10.5, y = 0.5 }
    road_removed(logistics)
    check("setup: waiting for its roads", trip.planning ~= nil)
    local asked = {}
    for asked_id in pairs(storage.tunnel_leg_asks) do
      asked[#asked + 1] = asked_id
    end
    for _, asked_id in ipairs(asked) do
      logistics.on_script_path_request_finished({ id = asked_id, try_again_later = true })
    end
    check("busy, it still waits", trip.planning ~= nil and next(storage.tunnel_leg_asks) == nil)
    game.tick = game.tick + 60
    logistics.on_tick()
    check("at its check it asks again", next(storage.tunnel_leg_asks) ~= nil)
    settle(logistics)
    local drive = trip.drone.commands[#trip.drone.commands]
    check("and goes on through the tunnel", trip.planning == nil and trip.tunnel and drive.destination.x == 20.5)
    restore()
  end

  do -- Rerouted under ground to a provider back on the side it went in at: back through the tunnel.
    local logistics = reset()
    local requests = h.requests()
    local request, provider = tunnelled(logistics, true)
    local other = entity("jatz-provider-depot", 10.5, 0.5)
    stocked(other, "a", 20)
    logistics.add(other)
    -- The east provider first: the west one waits out a cooldown.
    storage.depots[request.unit_number].cooldowns[other.unit_number] = game.tick + 100000
    logistics.on_tick()
    answer(logistics, 1, "none")
    local trip = trip_of(request)
    storage.depots[request.unit_number].cooldowns[other.unit_number] = nil
    trip.drone.position = { x = 20.5, y = 0.5 }
    arrive(logistics, trip)
    provider.valid = false
    logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = provider.unit_number })
    check(
      "setup: a reroute under ground searches from the west mouth",
      trip.search and requests[#requests].start.x == 20.5
    )
    arrive(logistics, trip)
    check("setup: out at the east mouth", trip.drone.position.x == 30.5)
    answer(logistics, #requests, "route")
    local drive = trip.drone.commands[#trip.drone.commands]
    check(
      "found from the west mouth, it plans afresh from the east one: back through the tunnel",
      trip.provider == other.unit_number and trip.tunnel and drive.destination.x == 30.5
    )
  end

  do -- Just after road joins two networks, their tunnel is no longer than the road the pathfinder found.
    local logistics = reset()
    local surface, requests = h.surface(), h.requests()
    local whole = surface.get_connected_tiles
    local request = tunnelled(logistics, true)
    check("setup: two networks known", plan_of(logistics, { x = 0.5, y = 2.5 }, { x = 40.5, y = 2.5 }) ~= nil)
    -- Road laid between them: what is known of the networks is forgotten only a second later.
    surface.get_connected_tiles = one_network
    logistics.on_roads_changed(1, true, false)
    logistics.on_tick()
    answer(logistics, #requests, "route")
    local trip = trip_of(request)
    check("the road found is the way, not the longer one through the tunnel", trip and math.abs(trip.leg - 40) < 1e-6)
    surface.get_connected_tiles = whole
  end

  do -- Two tunnels one after another on one road network, both shorter than the road round: through both.
    local logistics = reset()
    local surface, requests = h.surface(), h.requests()
    local request = entity("jatz-request-depot", 0.5, 0.5)
    local provider = entity("jatz-provider-depot", 40.5, 0.5)
    stocked(provider, "a", 20)
    stocked(request)
    logistics.add(request)
    logistics.add(provider)
    assert(logistics.set_request(request, "a", 10))
    assert(logistics.put_freighters(request, stack("jatz-quinityn-freighter", 1)) == 1)
    local whole = surface.get_connected_tiles
    surface.get_connected_tiles = one_network
    -- West of x 20, the one tile x 25 between the tunnels, east of x 31: any road between two of
    -- them goes round.
    h.set_leg_road(round_between(function(point)
      return point.x < 21 and "west" or point.x < 26 and "middle" or "east"
    end))
    local road_tile = surface.get_tile
    function surface.get_tile(x)
      return { valid = true, name = x == 26 and "grass-1" or "jatz-road" }
    end
    local tunnels = require("scripts.tunnels")
    local function portal(x, facing)
      local made = entity("jatz-road-tunnel", x, 0.5)
      made.direction = defines.direction[facing]
      return made
    end
    local a, b, c, d = portal(21, "west"), portal(24, "east"), portal(27, "west"), portal(30, "east")
    a.fluidbox_neighbours, b.fluidbox_neighbours = { { b } }, { { a } }
    c.fluidbox_neighbours, d.fluidbox_neighbours = { { d } }, { { c } }
    for _, made in ipairs({ a, b, c, d }) do
      tunnels.add(made)
    end
    logistics.on_roads_changed(1, true, true)
    logistics.on_tick()
    logistics.on_script_path_request_finished({
      id = 1,
      path = h.get_leg_road()(requests[1].start, requests[1].goal),
    })
    settle(logistics)
    local trip = trip_of(request)
    check(
      "the way counts through both tunnels",
      trip and math.abs(trip.leg - (math.sqrt(19 ^ 2 + 2 ^ 2) + 6 + 6 + math.sqrt(9 ^ 2 + 2 ^ 2))) < 1e-6
    )
    check("into the first tunnel", trip.tunnel and trip.tunnel.exit.x == 25.5)
    arrive(logistics, trip)
    arrive(logistics, trip)
    trip.drone.position = { x = 25.5, y = 0.5 }
    arrive(logistics, trip)
    check(
      "out of the first, on into the second",
      trip.tunnel and trip.tunnel.entry.x == 25.5 and trip.tunnel.exit.x == 31.5
    )
    arrive(logistics, trip)
    arrive(logistics, trip)
    arrive(logistics, trip)
    local drive = trip.drone.commands[#trip.drone.commands]
    check("out of the second, on to the provider", trip.tunnel == nil and drive.destination.x == 40.5)
    arrive(logistics, trip)
    drive = trip.drone.commands[#trip.drone.commands]
    check("and home through both again", trip.tunnel and drive.destination.x == 31.5 and trip.tunnel.exit.x == 25.5)
    h.set_leg_road(nil)
    surface.get_tile = road_tile
    surface.get_connected_tiles = whole
  end

  do -- A failure queued before a new tunnel wait must not complete that new command.
    local logistics = reset()
    local request = tunnelled(logistics, true)
    logistics.on_tick()
    answer(logistics, 1, "none")
    local trip = trip_of(request)
    logistics.on_ai_command_completed({ unit_number = trip.id, result = defines.behavior_result.fail })
    road_removed(logistics) -- replaces the failed approach command
    settle(logistics) -- once its roads are measured again
    arrive(logistics, trip) -- the replacement reaches the mouth and begins its timed crossing
    local crossing, command = trip.tunnel, trip.command_id
    logistics.failed_commands()
    check(
      "a stale approach failure cannot finish a new tunnel crossing",
      trip.movement == "underground" and trip.tunnel == crossing and trip.command_id == command
    )
    arrive(logistics, trip)
    check("the current tunnel completion still brings it out", trip.movement == "exiting-tunnel")
  end

  do -- A configuration change forgets the zone while the truck still has its destination.
    local logistics = reset()
    local request = tunnelled(logistics, true)
    local surface = h.surface()
    function surface.get_tile(x, y)
      local beside = y == 2 and (x == 39 or x == 41)
      return { valid = true, name = beside and "grass-1" or "jatz-road" }
    end
    logistics.on_tick()
    answer(logistics, 1, "none")
    local trip = trip_of(request)
    arrive(logistics, trip)
    logistics.add_all()
    arrive(logistics, trip)
    arrive(logistics, trip)
    local drive = trip.drone.commands[#trip.drone.commands]
    check("the last leg still slows for the provider bay", drive.destination.x == 40.5 and drive.radius > 1)
  end

  do -- Upgrade a saved loading stop, then complete it through the ordinary event path.
    local logistics = reset()
    local request, provider = supplied(logistics, 1)
    stocked(provider, "a", 30)
    stocked(request, "a", 0, 4)
    assert(logistics.set_request(request, "a", 10))
    logistics.on_tick()
    answer(logistics, 1, "route")
    local trip = trip_of(request)
    local key = trip.key
    logistics.on_ai_command_completed({ unit_number = trip.id, result = defines.behavior_result.success })
    trip.lifecycle_version, trip.movement, trip.service, trip.fuel_check = nil, nil, nil, nil
    trip.loading, trip.refueled = true, true
    logistics.add_all()
    logistics.add_all()
    check("loading survives repeated configuration migration", trip.service.kind == "loading" and trip.key == key)
    arrive(logistics, trip)
    check(
      "the migrated stop loads once and rebinds without changing its logical identity",
      trip.state == "to-request" and trip.key == key and trip.cargo.get_item_count("a") == 10
    )
    local drone, truck, cargo = trip.drone, trip.truck, trip.cargo
    arrive(logistics, trip)
    logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = drone.unit_number })
    logistics.on_ai_command_completed({ unit_number = drone.unit_number, result = defines.behavior_result.success })
    local home, out = logistics.freighter_counts(request)
    check(
      "completion followed by duplicate events refunds once and destroys both inventories",
      home == 1 and out == 0 and not truck.valid and not cargo.valid and trip.movement == "ended"
    )
  end

  do -- A saved search and underground crossing are independent; configuration restarts only the search.
    local logistics = reset()
    local requests = h.requests()
    local request, provider = tunnelled(logistics, true)
    local other = entity("jatz-provider-depot", 50.5, 0.5)
    stocked(other, "a", 20)
    logistics.add(other)
    logistics.on_tick()
    answer(logistics, 1, "none")
    local trip = trip_of(request)
    arrive(logistics, trip)
    provider.valid = false
    logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = provider.unit_number })
    local old_answer, key, command = #requests, trip.key, trip.command_id
    trip.searching, trip.search_token = trip.search.since, trip.search.token
    trip.search, trip.lifecycle_version, trip.movement, trip.fuel_check = nil, nil, nil, nil
    trip.tunnel.under, trip.tunnel.started = true, true
    logistics.add_all()
    check(
      "migration restarts the search without replacing the underground wait",
      trip.movement == "underground" and trip.search and trip.command_id == command and trip.key == key
    )
    arrive(logistics, trip)
    local live_answer, live_token = #requests, trip.search.token
    answer(logistics, old_answer, "none")
    check(
      "the old saved answer cannot claim the search after exiting",
      trip.search.token == live_token and trip.movement == "road"
    )
    answer(logistics, live_answer, "none")
    check(
      "the migrated search resumes the same trip at its new provider",
      trip.provider == other.unit_number and trip.key == key and trip.search == nil
    )
  end
end
