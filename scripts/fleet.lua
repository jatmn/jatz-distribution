-- SPDX-License-Identifier: LGPL-3.0-only
-- Depot freighter fleet management: counts, slot transfers, robot request cancellation,
-- /jatz-freighters diagnostics, parked fuel & Fuel depot tank helpers, and mining/destroy refunds.
-- Split out of scripts/logistics.lua so the core runtime stays small and easy to extend.
local quality = require("scripts.quality")
local transfer = require("scripts.cargo")
local fueling = require("scripts.fuel")
local robot_requests = require("scripts.freighter-requests")
local robot_access = require("scripts.robot-access")

local fleet = {}

local logistics, fleet_depot, request_depot, inventory, truck_chest, freighter_chest
local fuel_tank, trucks_of, trips_of, parked_fuel, count_freighters
local FREIGHTER, FREIGHTER_CAPACITY, QUALITY

function fleet.install(owner, shared)
  logistics = owner
  fleet_depot, request_depot = shared.fleet_depot, shared.request_depot
  inventory, truck_chest, freighter_chest = shared.inventory, shared.truck_chest, shared.freighter_chest
  fuel_tank, trucks_of, trips_of = shared.fuel_tank, shared.trucks_of, shared.trips_of
  parked_fuel, count_freighters = shared.parked_fuel, shared.count_freighters
  FREIGHTER, FREIGHTER_CAPACITY, QUALITY = shared.freighter, shared.freighter_capacity, shared.quality
end

-- Hand over every freighter a request depot holds, in its slot and out on trips: into `buffer`
-- (what a player or robot receives for mining it), or, without one or past its room, onto the
-- ground where the depot stood. Freighters out finish their trips, then just leave.
local function refund(depot, buffer, chest)
  local stacks = {}
  if depot.trucks and depot.trucks.valid then
    for index = 1, #depot.trucks do
      stacks[#stacks + 1] = depot.trucks[index]
    end
  end
  -- Freighters still in the chest of a depot about to be destroyed (its slot may be full).
  if chest then
    for index = 1, #chest do
      local stack = chest[index]
      if stack.valid_for_read and stack.name == FREIGHTER then
        stacks[#stacks + 1] = stack
      end
    end
  end
  for id in pairs(trips_of(depot)) do
    local trip = storage.trips[id]
    if trip and trip.truck and trip.truck.valid then
      stacks[#stacks + 1] = trip.truck[1]
    end
  end
  local surface = game.surfaces[depot.surface_index or (depot.entity.valid and depot.entity.surface_index)]
  for _, stack in ipairs(stacks) do
    if stack.valid_for_read and buffer then
      local inserted = buffer.insert(stack)
      if inserted >= stack.count then
        stack.clear()
      else
        stack.count = stack.count - inserted
      end
    end
    if stack.valid_for_read and surface then
      surface.spill_item_stack({
        position = depot.position or depot.entity.position,
        stack = stack,
        enable_looted = true,
        allow_belts = false,
      })
    end
    stack.clear()
  end
end
fleet.refund = refund

-- A request depot about to be destroyed (died, or a script raising script_raised_destroy): all its
-- freighters, in the slot, out on trips and still in its chest, are left where it stands.
-- (Those in its truck chest are left there too, when on_object_destroyed removes it.)
function fleet.on_depot_destroyed(event)
  local depot = fleet_depot(event.entity)
  if depot then
    -- Storage's main inventory may contain freighters as cargo, not as part of its fleet.
    local chest = depot.role ~= "storage" and inventory(depot.fluid and truck_chest(event.entity) or event.entity)
      or nil
    refund(depot, nil, chest)
  end
end

-- A request depot mined by a player, robot or platform: its freighters go with it, those waiting in
-- its truck chest too (an item depot's own chest is mined with it).
function fleet.on_depot_mined(event)
  local depot = fleet_depot(event.entity)
  if depot then
    refund(depot, event.buffer, freighter_chest(event.entity))
    if depot.role == "storage" then
      robot_access.remove_storage(depot, event.buffer)
    end
  end
end

-- A request depot's freighters: how many are in its slot, how many are out on trips, and the most
-- it can hold in all (FREIGHTER_CAPACITY). Nil for anything but a request depot.
function fleet.freighter_counts(entity)
  local depot = fleet_depot(entity)
  if not depot then
    return nil
  end
  local out = 0
  for id in pairs(trips_of(depot)) do
    local trip = storage.trips[id]
    if trip and trip.truck and trip.truck.valid and not trip.truck.is_empty() then
      out = out + 1
    end
  end
  return trucks_of(depot).get_item_count(), out, FREIGHTER_CAPACITY
end

-- The freighters in a request depot's slot by quality, best first: a list of { quality, count }.
-- Nil for anything but a request depot.
function fleet.freighters_by_quality(entity)
  local depot = fleet_depot(entity)
  if not depot then
    return nil
  end
  local list = {}
  for grade, count in pairs(trucks_of(depot).get_item_quality_counts(FREIGHTER)) do
    list[#list + 1] = { quality = grade, count = count }
  end
  table.sort(list, function(a, b)
    local first, second = quality.level(a.quality), quality.level(b.quality)
    return first > second or (first == second and a.quality < b.quality)
  end)
  return list
end

function fleet.cancel_freighter_removal(entity)
  if not fleet_depot(entity) then
    return 0
  end
  local proxies, _, removing = robot_requests.freighter_requests(entity)
  for _, proxy in ipairs(proxies) do
    local kept = {}
    for _, plan in pairs(proxy.removal_plan) do
      if robot_requests.item_name(plan.id.name) ~= FREIGHTER then
        kept[#kept + 1] = plan
      end
    end
    if #kept == 0 and #proxy.insert_plan == 0 then
      proxy.destroy()
    else
      proxy.removal_plan = kept
    end
  end
  return removing
end

-- Cancel a request depot's freighter requests (other requests on it stay). Returns how many.
function fleet.cancel_freighter_requests(entity)
  local depot = fleet_depot(entity)
  if not depot then
    return 0
  end
  robot_requests.set_target(depot, nil)
  depot.freighter_asks = nil
  local proxies, requested = robot_requests.freighter_requests(entity)
  for _, proxy in ipairs(proxies) do
    local kept = {}
    for _, plan in pairs(proxy.insert_plan) do
      if robot_requests.item_name(plan.id.name) ~= FREIGHTER then
        kept[#kept + 1] = plan
      end
    end
    if #kept == 0 and #proxy.removal_plan == 0 then
      proxy.destroy()
    else
      proxy.insert_plan = kept
    end
  end
  return requested
end

-- Chest stacks (1-based) with freighters waiting for robots to take them away, and how many of
-- each stack's freighters are waiting: those stay; any more merged into the stack don't.
function fleet.leaving(entity)
  local _, _, _, marked = robot_requests.freighter_requests(entity)
  local leave = {}
  for stack, count in pairs(marked) do
    leave[stack + 1] = count
  end
  return leave
end

-- Freighters a player has just put into a request depot's chest (ctrl+click or shift+click in its
-- window, ctrl+click on the depot itself) go into its freighter slot at once, filling it; those
-- that don't fit go back to `give_back` (the player's inventory) rather than staying in the chest.
function fleet.take_in_freighters(entity, give_back, moved, dropped)
  local depot = request_depot(entity)
  if not depot or (depot.request and depot.request.item == FREIGHTER) then
    return 0, 0
  end
  -- Freighters put in by hand go into an item depot's own chest (a liquid depot has none but its
  -- truck chest).
  local chest = inventory(depot.fluid and truck_chest(entity) or entity)
  local now = count_freighters(chest)
  local gained = dropped and math.min(now, 1) or math.max(0, now - (depot.chest_seen or 0))
  local new = math.min(gained, math.floor(tonumber(moved) or 0))
  if new <= 0 then
    depot.chest_seen = now
    return 0, 0
  end
  local slot = trucks_of(depot)
  local in_slot, out, capacity = fleet.freighter_counts(entity)
  -- Robots take freighters away from the truck chest only (a liquid depot's is its hand chest).
  local leave = depot.fluid and fleet.leaving(entity) or {}
  local taken = transfer.load(chest, slot, FREIGHTER, math.min(new, math.max(0, capacity - in_slot - out)), leave, true)
  local returned = 0
  if give_back then
    for index = 1, #chest do
      local stack = chest[index]
      local movable = stack.valid_for_read and stack.name == FREIGHTER and stack.count - (leave[index] or 0) or 0
      local amount = math.min(movable, new - taken - returned)
      if amount > 0 then
        local inserted
        if amount >= stack.count then
          inserted = give_back.insert(stack)
        else
          inserted = give_back.insert({ name = FREIGHTER, quality = stack.quality.name, count = amount })
        end
        returned = returned + inserted
        if inserted >= stack.count then
          stack.clear()
        elseif inserted > 0 then
          stack.count = stack.count - inserted
        end
      end
    end
  end
  depot.chest_seen = count_freighters(chest)
  if taken > 0 then
    logistics.trim_freighter_requests(entity)
  end
  return taken, returned
end

-- Put freighters from `stack` (a player's cursor, say) into a request depot's slot: `count` of
-- them, or all, as far as it has room counting those out on trips. Returns how many went in.
function fleet.put_freighters(entity, stack, count)
  local in_slot, out, capacity = fleet.freighter_counts(entity)
  if not in_slot or not stack.valid_for_read or stack.name ~= FREIGHTER then
    return 0
  end
  local amount = math.min(count or stack.count, stack.count, capacity - in_slot - out)
  if amount <= 0 then
    return 0
  end
  local slot, moved = trucks_of(fleet_depot(entity)), 0
  for index = 1, #slot do
    local into = slot[index]
    if moved >= amount or not stack.valid_for_read then
      break
    end
    if not into.valid_for_read or into.name == stack.name then
      local before = stack.count
      into.transfer_stack(stack, math.min(before, amount - moved))
      moved = moved + before - (stack.valid_for_read and stack.count or 0)
    end
  end
  -- Freighters put in by hand count towards what robots were asked for: cancel the rest now,
  -- before robots deliver it.
  if moved > 0 then
    logistics.trim_freighter_requests(entity)
  end
  return moved
end

-- Take freighters out of a request depot's slot: `count` of them (or all) into `stack` (a
-- player's cursor), or all into `into` (an inventory). Returns how many came out.
function fleet.take_freighters(entity, stack, count, into)
  local depot = fleet_depot(entity)
  if not depot then
    return 0
  end
  -- Taking freighters out on purpose: no longer top the depot up to an earlier target.
  robot_requests.set_target(depot, nil)
  local slot = trucks_of(depot)
  local before = slot.get_item_count()
  local wanted = math.min(count or before, before)
  for index = 1, #slot do
    local from = slot[index]
    local taken = before - slot.get_item_count()
    if taken >= wanted then
      break
    end
    if from.valid_for_read then
      if into then
        local inserted = into.insert(from)
        if inserted >= from.count then
          from.clear()
        else
          from.count = from.count - inserted
        end
      else
        -- Into the cursor: as much as it takes, at most one stack.
        local had = stack.valid_for_read and stack.count or 0
        stack.transfer_stack(from, math.min(from.count, wanted - taken))
        if (stack.valid_for_read and stack.count or 0) == had then
          break
        end
      end
    end
  end
  -- The freighters taken take their fuel entries, so freighters put in later come full.
  parked_fuel(depot)
  return before - slot.get_item_count()
end

-- Everything the freighter slot's requests are worked out from, for a request depot: for the
-- /jatz-freighters console command, to see what the game did when something looks wrong.
function fleet.describe_freighters(entity)
  local depot = fleet_depot(entity)
  if not depot then
    return nil
  end
  local in_slot, out, capacity = fleet.freighter_counts(entity)
  local proxies, coming, removing = robot_requests.freighter_requests(entity)
  local plans = {}
  for _, proxy in ipairs(proxies) do
    for _, kind in ipairs({ "insert", "removal" }) do
      for _, plan in pairs(kind == "insert" and proxy.insert_plan or proxy.removal_plan) do
        local positions = {}
        for _, position in pairs(plan.items.in_inventory or {}) do
          positions[#positions + 1] = position.stack .. ":" .. (position.count or 1)
        end
        plans[#plans + 1] = kind
          .. " "
          .. robot_requests.item_name(plan.id.name)
          .. " ["
          .. table.concat(positions, " ")
          .. "]"
      end
    end
  end
  return string.format(
    "depot %d tick %d: slot %d, out %d, chest %d, coming %d, leaving %d, target %s, total %d of %d; %d request proxies: %s",
    entity.unit_number,
    game.tick,
    in_slot,
    out,
    logistics.waiting_freighters(entity),
    coming,
    removing,
    tostring(robot_requests.target(depot)),
    robot_requests.freighter_total(entity),
    capacity,
    #proxies,
    #plans > 0 and table.concat(plans, "; ") or "none"
  )
end

-- A requesting depot's freighters' fuel, in joules: those in its slot, fullest first, and those
-- out on trips, with each one's full tank beside it (`home_tanks`, `out_tanks`: a better
-- freighter's holds more, scripts/quality.lua); what a normal full tank holds (`capacity`); and
-- whether fuel is used at all. Nil for anything else.
function fleet.freighter_fuel(entity)
  local depot = fleet_depot(entity)
  if not depot then
    return nil
  end
  local capacity = fueling.fuel_capacity()
  local slot = trucks_of(depot)
  local home, out = {}, {}
  for name, count in pairs(slot.get_item_quality_counts(FREIGHTER)) do
    local grade = name ~= QUALITY and name or nil
    local tank = fueling.fuel_capacity(grade)
    local parked = parked_fuel(depot, grade)
    for _ = 1, count - #parked do
      home[#home + 1] = { tank, tank }
    end
    for _, energy in ipairs(parked) do
      home[#home + 1] = { energy, tank }
    end
  end
  table.sort(home, function(a, b)
    return a[1] > b[1] or (a[1] == b[1] and a[2] > b[2])
  end)
  local home_tanks = {}
  for index, entry in ipairs(home) do
    home[index], home_tanks[index] = entry[1], entry[2]
  end
  local out_tanks = {}
  for id in pairs(trips_of(depot)) do
    local trip = storage.trips[id]
    if trip then
      local tank = fueling.tank_of(trip, capacity)
      out[#out + 1] = trip.energy or tank
      out_tanks[#out_tanks + 1] = tank
    end
  end
  return {
    home = home,
    out = out,
    capacity = capacity,
    home_tanks = home_tanks,
    out_tanks = out_tanks,
    used = fueling.fuel_per_tile() > 0,
  }
end

-- Give every freighter in a requesting depot's slot `energy` joules of fuel (other mods, tests).
-- Returns how many freighters that was.
function fleet.set_freighter_fuel(entity, energy)
  local depot = fleet_depot(entity)
  if not depot or type(energy) ~= "number" or energy ~= energy then
    return 0
  end
  local slot = trucks_of(depot)
  depot.fuel, depot.graded_fuel = {}, nil
  for name, count in pairs(slot.get_item_quality_counts(FREIGHTER)) do
    local grade = name ~= QUALITY and name or nil
    -- (Freighters with exactly a full tank of their quality have no entry.)
    if energy ~= fueling.fuel_capacity(grade) then
      local parked = parked_fuel(depot, grade)
      for index = 1, count do
        parked[index] = math.max(0, energy)
      end
    end
  end
  return slot.get_item_count()
end

-- What a Fuel depot's tank holds, for its panel: { fluid = name or nil, amount, capacity,
-- burnable }. Nil for anything else.
function fleet.fuel_contents(entity)
  local tank = entity and entity.valid and fuel_tank(entity)
  if not tank then
    return nil
  end
  local held = tank.get_fluid(1)
  return {
    fluid = held and held.name,
    amount = held and held.amount or 0,
    capacity = tank.get_fluid_capacity(1),
    burnable = held and fueling.burnable_fluid(held.name) ~= nil or false,
  }
end

-- Empty a Fuel depot's tank (a fluid piped in that doesn't burn blocks it). Returns false for
-- anything else.
function fleet.flush_fuel(entity)
  local tank = entity and entity.valid and fuel_tank(entity)
  if not tank then
    return false
  end
  tank.clear_fluid_inside()
  return true
end

return fleet
