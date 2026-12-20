-- SPDX-License-Identifier: LGPL-3.0-only
-- Saved freighter state and its transitions. Search and movement are independent: a new
-- provider may be sought while the current tunnel crossing must still finish.
local state = {}

function state.cancel_search(owner)
  owner.search = nil
end

function state.begin_search(owner, kind, token, tick)
  owner.search = { kind = kind, phase = "pending", token = token, since = tick }
  if owner.drone then
    -- A search decides where it goes: no longer waiting for a plan to drive one (drive).
    owner.planning = nil
    state.travel(owner)
  end
end

function state.retry_search(owner, tick)
  local search = owner.search
  if search then
    search.phase, search.token, search.since = "retry", nil, tick
  end
end

-- The pathfinder was busy with a freighter's question: its search stands, and asks the same
-- question again at the freighter's next check (scripts/logistics.lua, logistics.ask_again).
function state.ask_again(owner, search)
  local current = owner.search
  if current then
    current.again = search
  end
end

function state.owns_search(owner, token)
  local search = owner and owner.search
  return search and search.phase == "pending" and search.token == token
end

-- Each blocked stop holds dispatch until it finishes or its trip ends, even on a failed command.
function state.wait_to_unload(trip, depot)
  if not trip.service.blocked then
    trip.service.blocked = true
    depot.blocked_unloads = (depot.blocked_unloads or 0) + 1
    state.cancel_search(depot)
  end
end

-- Keep the recovered load first in line through replans, fuel stops and partial unloads.
function state.prioritize_delivery(trip, depot)
  if not trip.retrying_delivery then
    trip.retrying_delivery = true
    depot.retrying_deliveries = (depot.retrying_deliveries or 0) + 1
    state.cancel_search(depot)
  end
end

function state.travel(trip)
  if trip.service and trip.service.blocked then
    local depot = storage.depots[trip.request]
    if depot then
      depot.blocked_unloads = depot.blocked_unloads - 1
    end
  end
  trip.service = nil
end

function state.begin_service(trip, tick)
  local kind = trip.refuel and "refueling" or (trip.state == "to-provider" and "loading" or "unloading")
  trip.service = { kind = kind, since = tick }
end

-- Mission changes and their ledger update have one owner. The caller settles the cargo first.
function state.mission(trip, mission, promise)
  trip.state = mission
  state.travel(trip)
  promise(trip)
end

function state.clear_route_search(trip)
  state.cancel_search(trip)
  trip.refuel, trip.planning = nil, nil
  state.travel(trip)
end

function state.begin_leg(trip)
  trip.fuel_check = "unchecked"
end

function state.fuel_checked(trip)
  state.cancel_search(trip)
  trip.refuel, trip.fuel_check = nil, "checked"
end

function state.turning(trip)
  return trip.bay == "align" or trip.bay == "turn"
end

-- Replacing a bay command cancels its phase. Only entering or leaving the turn changes speed.
function state.set_bay(trip, phase)
  local turning = state.turning(trip)
  trip.bay = phase
  return turning ~= state.turning(trip)
end

function state.move(trip, phase, tunnel)
  trip.movement, trip.tunnel = phase, tunnel
end

function state.road(trip, tunnel)
  state.travel(trip)
  state.move(trip, tunnel and "approaching-tunnel" or "road", tunnel)
end

-- Only this boundary touches the retired representation. Also used by add_all before events
-- can inspect old trips; safe to repeat on a new save or after configuration changes.
function state.upgrade_search(owner)
  if not owner.search and owner.searching then
    owner.search = {
      kind = owner.fuel_search and "fuel" or "provider",
      phase = owner.search_token and "pending" or "retry",
      token = owner.search_token,
      since = owner.searching,
    }
  end
  owner.searching, owner.search_token, owner.fuel_search = nil, nil, nil
end

function state.upgrade(trip)
  if trip.lifecycle_version == 1 then
    return
  end
  state.upgrade_search(trip)
  if not trip.movement then
    local tunnel = trip.tunnel
    trip.movement = trip.departing and "departing"
      or (tunnel and (tunnel.started and "underground" or "approaching-tunnel"))
      or (trip.coming_out and "exiting-tunnel")
      or "road"
  end
  if trip.loading and not trip.search then
    state.begin_service(trip, game.tick)
  end
  trip.fuel_check = trip.refueled and "checked" or "unchecked"
  trip.departing, trip.coming_out, trip.loading, trip.refueled = nil, nil, nil, nil
  if trip.tunnel then
    trip.tunnel.under, trip.tunnel.started = nil, nil
  end
  trip.lifecycle_version = 1
end

-- Repainting changes the engine identity, never the logical reservation key.
function state.rebind(trip, old_id, drone, home_trips)
  storage.trips[old_id], storage.trips[drone.unit_number] = nil, trip
  if home_trips then
    home_trips[old_id], home_trips[drone.unit_number] = nil, true
  end
  trip.id, trip.drone = drone.unit_number, drone
end

-- Detach before destroying engine objects: their later destruction events become no-ops.
function state.finish(trip, id, promise)
  storage.trips[id] = nil
  if trip.retrying_delivery then
    local depot = storage.depots[trip.request]
    if depot then
      depot.retrying_deliveries = depot.retrying_deliveries - 1
    end
  end
  promise(trip, true)
  state.clear_route_search(trip)
  state.move(trip, "ended")
end

return state
