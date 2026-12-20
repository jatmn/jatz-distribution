-- SPDX-License-Identifier: LGPL-3.0-only
-- Depot cloning, in-place replacement (quality upgrades / depot swaps / legacy migration),
-- lost-quality cleanup, configuration-change reconciliation (`add_all`), and research/force events.
-- Split out of scripts/logistics.lua so the core runtime stays small and easy to extend.
local roads = require("scripts.road-tiles")
local paint = require("scripts.freighter-paint")
local quality = require("scripts.quality")
local research = require("scripts.research")
local transfer = require("scripts.cargo")
local depot_circuit = require("scripts.depot-circuit")
local switching = require("scripts.circuit-switch")
local blueprints = require("scripts.blueprints")
local robot_requests = require("scripts.freighter-requests")
local robot_access = require("scripts.robot-access")
local collection = require("scripts.storage-depot")
local bonus_gui = require("scripts.bonus-gui")
local impact = require("scripts.impact")
local lifecycle = require("scripts.trip-state")
local ledger = require("scripts.promises")

local depot_lifecycle = {}

local logistics, init_storage, index_depot, cancel_search, truck_chest, tank_owner, fuel_tank
local exists, request_limit, trips_of, upgrade, end_trip, search_again, paint_of
local DRONE, FUEL, FUEL_TANK, TRUCK_CHEST, LIQUID, FLEET, DRY_SPEED

function depot_lifecycle.install(owner, shared)
  logistics = owner
  init_storage, index_depot, cancel_search = shared.init_storage, shared.index_depot, shared.cancel_search
  truck_chest, tank_owner, fuel_tank = shared.truck_chest, shared.tank_owner, shared.fuel_tank
  exists, request_limit, trips_of = shared.exists, shared.request_limit, shared.trips_of
  upgrade, end_trip, search_again, paint_of = shared.upgrade, shared.end_trip, shared.search_again, shared.paint_of
  DRONE, FUEL, FUEL_TANK, TRUCK_CHEST = shared.drone, shared.fuel, shared.fuel_tank_name, shared.truck_chest_name
  LIQUID, FLEET, DRY_SPEED = shared.liquid, shared.fleet, shared.dry_speed
end

-- A cloned depot is a new depot with the original's request; a cloned freighter has no trip.
-- Whether a cloned Fuel depot tank belongs to a Fuel depot cloned with it: one that owns it
-- already, or one standing on it whose own clone event hasn't come yet (fuel_tank adopts it then).
local function cloned_tank_kept(tank)
  if tank_owner(tank) then
    return true
  end
  local here = tank.position
  for _, entity in pairs(tank.surface.find_entities_filtered({ name = FUEL, position = here, radius = 0.1 })) do
    local depot = storage.depots[entity.unit_number]
    if entity.position.x == here.x and entity.position.y == here.y then
      return not depot or fuel_tank(entity) == tank
    end
  end
  return false
end

function depot_lifecycle.on_cloned(source, destination)
  -- A Fuel depot's tank cloned with its depot stays, with its fluid (the depot adopts it); one cloned
  -- without its depot goes, as do cloned freighters, truck chests and circuit output combinators:
  -- the cloned depot makes its own.
  if destination.name == FUEL_TANK then
    if not cloned_tank_kept(destination) then
      destination.destroy()
    end
    return
  end
  if
    paint.is_drone(destination.name)
    or destination.name == TRUCK_CHEST
    or destination.name == logistics.storage_intake
    or destination.name == switching.output_name
  then
    destination.destroy()
    return
  end
  logistics.add(destination)
  if destination.name == FUEL then
    -- Cloned without its tank, it has a new, empty one: it takes the original tank's fluid.
    local tank = fuel_tank(destination)
    local from = storage.depots[source.unit_number]
    local held = from and from.tank and from.tank.valid and from.tank.get_fluid(1)
    if tank and held and not tank.get_fluid(1) then
      tank.set_fluid(1, held)
    end
  end
  blueprints.copy_request(source, destination)
end

-- A depot the game knew as `old_id` is now `entity`, a new entity of the same depot standing where
-- it stood (scripts/legacy-depots.lua, scripts/depot-upgrades.lua, scripts/depot-swap.lua).
-- Everything kept by its unit number moves to the new one, so its settings, freighters, trips and
-- the promises made to it carry on.
function depot_lifecycle.replaced(old_id, entity)
  local depots = storage.depots
  local depot = depots and depots[old_id]
  local id = entity.unit_number
  if not (depot and id) then
    return
  end
  index_depot(old_id, depot, false)
  depots[old_id], depots[id] = nil, depot
  local role = logistics.depots[entity.name] or depot.role
  depot.role = role
  index_depot(id, depot, true)
  depot.entity = entity
  depot.unit_number = id
  -- The old entity's inventory, and its custom status, which the new one doesn't show yet. A Fuel
  -- depot's tank follows its quality (fuel_tank), which the new one may not have.
  depot.stock_inventory, depot.chest_inventory, depot.shown_off, depot.tank_graded = nil, nil, nil, nil
  local request = depot.request
  if request and exists(depot.fluid, request.item) then
    request.count = math.min(request.count, request_limit(depot, request.item))
  end
  -- Its circuit output combinator was wired to the old one: the next check makes a new one.
  switching.remove_output(depot)
  script.register_on_object_destroyed(entity)
  for _, other in pairs(depots) do
    local cooldowns = other.cooldowns
    if cooldowns and cooldowns[old_id] then
      cooldowns[id], cooldowns[old_id] = cooldowns[old_id], nil
    end
  end
  for _, trip in pairs(storage.trips) do
    if trip.request == old_id then
      trip.request = id
    end
    if trip.provider == old_id then
      trip.provider = id
    end
    local filed = trip.promise
    if filed and filed.provider == old_id then
      filed.provider = id
    end
    if trip.refuel == old_id then
      trip.refuel = id
    end
    if trip.passed == old_id then
      trip.passed = id
    end
  end
  for _, name in ipairs({ "promised", "promise_totals", "coming", "coming_totals", "spoiling", "circuit_watch" }) do
    local by_depot = storage[name]
    if by_depot and by_depot[old_id] ~= nil then
      by_depot[id], by_depot[old_id] = by_depot[old_id], nil
    end
  end
  -- The second's plan of depot checks names the old one: planned again.
  if storage.passes then
    storage.passes.depots, storage.passes.dirty = nil, true
  end
end

-- Qualities a mod change took away (the Quality mod removed, say: scripts/quality.lua), which the
-- game's calls would refuse, are forgotten.
function depot_lifecycle.forget_lost_qualities(depot, trip)
  local function lost(name)
    return name ~= nil and not prototypes.quality[name]
  end
  if depot then
    if depot.storage_filters then
      collection.set_filters(depot.entity, depot.storage_filters)
    elseif depot.role == "storage" then
      robot_access.sync_storage(depot)
    end
    local request = depot.request
    if request and lost(request.quality) then
      request.quality = nil
      request.comparator = request.comparator == quality.any and quality.any or nil
    end
    for name in pairs(depot.graded_fuel or {}) do
      if lost(name) then
        depot.graded_fuel[name] = nil
      end
    end
    if depot.replenishment and lost(depot.replenishment.quality) then
      depot.replenishment.quality = nil
    end
    for _, part in ipairs(depot.replenishment and depot.replenishment.waiting or {}) do
      if lost(part.quality) then
        part.quality = nil
      end
    end
  end
  if trip then
    if lost(trip.freighter_quality) then
      trip.freighter_quality = nil
      local drone = trip.drone
      if drone.valid then
        local speed = research.freighter_speed(drone.force)
        drone.speed = trip.dry and speed * DRY_SPEED or speed
      end
    end
    local kept, changed = {}, false
    for name, amount in pairs(trip.mix or {}) do
      if lost(name) then
        changed = true
      else
        kept[quality.key(trip.item, name)] = amount
      end
    end
    if changed then
      logistics.set_parts(trip, kept)
    end
  end
end

-- Find every provider and request depot already in the game (new saves and updated ones), and
-- make trips, freighters and requests agree with the game as loaded.
function depot_lifecycle.add_all()
  init_storage()
  local names = {}
  for name in pairs(logistics.depots) do
    names[#names + 1] = name
  end
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({ name = names })) do
      logistics.add(entity)
    end
  end
  -- Searches still waiting for the pathfinder start again from scratch.
  storage.searches = {}
  -- Migrate before removing depots can inspect or redirect their live trips.
  for _, trip in pairs(storage.trips) do
    lifecycle.upgrade(trip)
  end
  for id, depot in pairs(storage.depots) do
    if not roads.enabled then
      depot.maglev = nil
    end
    depot.zone = nil -- A mod change can change which tiles count as road.
    lifecycle.upgrade_search(depot)
    cancel_search(depot)
    if not depot.entity.valid then
      logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = id })
    else
      depot.fluid = LIQUID[depot.entity.name] or nil
      if depot.request and not (depot.fluid and prototypes.fluid or prototypes.item)[depot.request.item] then
        depot.request = nil
      end
      depot_lifecycle.forget_lost_qualities(depot)
      if depot.reserve and not prototypes.fluid[depot.reserve.name] then
        depot.reserve = nil
      end
      if depot.circuit_condition then
        depot.circuit_condition = depot_circuit.condition(depot.circuit_condition)
      end
      depot.circuit_mode = depot_circuit.mode(depot.circuit_mode) or nil
      switching.watch(depot)
      if FLEET[depot.role] then
        robot_requests.target(depot)
        truck_chest(depot.entity)
      end
      depot.unit_number = id
      depot.stock_inventory, depot.chest_inventory = nil, nil
    end
  end
  for id, trip in pairs(storage.trips) do
    upgrade(trip)
    depot_lifecycle.forget_lost_qualities(nil, trip)
    local kept
    if trip.fluid then
      kept = trip.drone.valid and prototypes.fluid[trip.item]
    else
      kept = trip.drone.valid and trip.cargo.valid and prototypes.item[trip.item]
    end
    if not kept or (trip.maglev and not roads.allowed(trip.drone.surface)) then
      if trip.drone.valid and (trip.fluid or trip.cargo.valid) then
        transfer.spill(trip)
      end
      end_trip(id, trip)
    else
      if trip.drone.name ~= paint_of(trip) then
        trip.needs_repaint = true
      end
      trip.spoil_at = trip.drone.name ~= DRONE and ledger.cargo_spoil_tick(trip) or nil
    end
  end
  for _, surface in pairs(game.surfaces) do
    for _, drone in pairs(surface.find_entities_filtered({ name = logistics.drones })) do
      if not storage.trips[drone.unit_number] then
        drone.destroy()
      end
    end
  end
  for id, trip in pairs(storage.trips) do
    if trip.state == "returning" then
      logistics.resume_delivery(id, trip)
    end
    if trip.search then
      search_again(id, trip)
    end
  end
  for _, depot in pairs(storage.depots) do
    if FLEET[depot.role] then
      for id in pairs(trips_of(depot)) do
        if not storage.trips[id] then
          depot.trips[id] = nil
        end
      end
    end
    depot.position = depot.position or (depot.entity.valid and depot.entity.position)
    depot.surface_index = depot.surface_index or (depot.entity.valid and depot.entity.surface_index)
  end
  ledger.file_promises()
  -- Mods changed: roads, freighters and research may have too. The depot index is built afresh.
  storage.road_lengths, storage.road_answers, storage.research_levels = nil, nil, nil
  storage.depot_index = nil
  if storage.passes then
    storage.passes.depots, storage.passes.dirty = nil, true
  end
  for _, depot in pairs(storage.depots) do
    if depot.entity.valid then
      switching.refresh_output(depot)
    end
  end
end

function depot_lifecycle.init()
  init_storage()
  depot_lifecycle.add_all()
end

-- Freighter research finished (or undone): open Bonuses windows show it (scripts/bonus-gui.lua),
-- and for speed, the force's freighters on the road drive at the new speed.
function depot_lifecycle.on_research_changed(event)
  local technology = event.research
  if storage.research_levels then
    storage.research_levels[technology.force.index] = nil
  end
  if research.is_upgrade(technology) then
    bonus_gui.on_research_changed(technology.force)
  end
  if not research.is_speed(technology) then
    return
  end
  local force = technology.force
  for _, trip in pairs(storage.trips or {}) do
    local drone = trip.drone
    if drone.valid and drone.force.index == force.index then
      local speed = research.freighter_speed(force, trip.freighter_quality)
      drone.speed = trip.dry and speed * DRY_SPEED or speed
    end
  end
end

-- Forces reset, made or merged: forget every force's research (scripts/research.lua's research_of).
function depot_lifecycle.on_forces_changed(event)
  storage.research_levels = nil
  impact.on_forces_changed()
  if event and event.name == defines.events.on_force_reset then
    bonus_gui.on_research_changed(event.force)
  end
end

return depot_lifecycle
