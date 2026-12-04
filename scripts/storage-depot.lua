-- SPDX-License-Identifier: LGPL-3.0-only
-- Storage depots collect live trash offers with ordinary freighter trips. Each trip carries one
-- item and quality. Pickups share the source's promise ledger with ordinary provider traffic.
local cargo = require("scripts.cargo")
local lifecycle = require("scripts.trip-state")
local quality = require("scripts.quality")
local research = require("scripts.research")
local routes = require("scripts.routes")
local trash = require("scripts.trash")

local collection = {}
local SOURCE_ROLES = { "request", "buffer" }
local logistics, depots_at, enabled, loading_tile, new_token, start_trip, retry_ticks

function collection.install(owner, shared)
  logistics = owner
  depots_at, enabled, loading_tile = shared.depots_at, shared.enabled, shared.loading_tile
  new_token, start_trip, retry_ticks = shared.new_token, shared.start_trip, shared.retry_ticks
end

local function source_eligible(home, source)
  return source
    and source.trash_unrequested
    and not source.fluid
    and (source.role == "request" or source.role == "buffer")
    and source.entity.valid
    and source.entity.surface_index == home.surface_index
    and source.entity.force_index == home.force_index
    and not source.entity.to_be_deconstructed()
end

-- Other outbound freighters can fill their allotted cargo slots before they get home. Reserve
-- enough slots even if their cargo cannot stack (tagged or spoiled items); once loaded, reserve
-- just the occupied slots. All reservation inputs are in the existing persistent trip records.
local function reserved_slots(depot, except)
  local reserved = 0
  for id in pairs(depot.trips) do
    local trip = storage.trips[id]
    if id ~= except and trip and trip.cargo and trip.cargo.valid then
      if trip.state == "to-provider" and not trip.passed then
        reserved = reserved + math.min(#trip.cargo, trip.planned or 0)
      elseif trip.state == "to-request" then
        for slot = 1, #trip.cargo do
          if trip.cargo[slot].valid_for_read then
            reserved = reserved + 1
          end
        end
      end
    end
  end
  return reserved
end

local function room(chest, reserved, name, grade, size)
  return math.max(0, chest.get_insertable_count(quality.id(quality.key(name, grade))) - reserved * size)
end

-- Offer the largest usable load at this source. Ties use item and quality names so the result
-- does not depend on the inventory's enumeration order.
local function offer(source, chest, reserved, stacks)
  local best
  local stocked = false
  for _, item in ipairs(trash.contents(source) or {}) do
    stocked = true
    local size = cargo.stack_size_of(item.name)
    local count = math.min(item.count, stacks * size, room(chest, reserved, item.name, item.quality, size))
    if
      count > 0
      and (
        not best
        or count > best.count
        or (count == best.count and (item.name < best.name or (item.name == best.name and item.quality < best.quality)))
      )
    then
      item.count = count
      best = item
    end
  end
  return best, stocked
end

function collection.search(depot, from)
  local home = depot.entity
  local chest, reserved = logistics.inventory(home), reserved_slots(depot)
  local stacks = research.cargo_stacks(home.force, logistics.next_freighter(depot))
  local ids, positions, distances, ranks = {}, {}, {}, {}
  local waiting, cramped
  for _, role in ipairs(SOURCE_ROLES) do
    for id in pairs(depots_at(home.surface_index, role)) do
      local source = storage.depots[id]
      if source_eligible(home, source) then
        local position, on_road = loading_tile(source.entity)
        if on_road and enabled(source, true) then
          local load, stocked = offer(source, chest, reserved, stacks)
          if not load then
            cramped = cramped or stocked
          elseif (depot.cooldowns[id] or 0) > game.tick then
            waiting = true
          else
            local dx, dy = position.x - from.x, position.y - from.y
            local i = #ids + 1
            ids[i], positions[i], distances[i], ranks[i] = id, position, math.sqrt(dx * dx + dy * dy), 0
          end
        end
      end
    end
  end
  if #ids == 0 then
    return false, waiting, cramped
  end
  local rest = { ids = ids, positions = positions, distances = distances, ranks = ranks }
  for i = math.floor(#ids / 2), 1, -1 do
    logistics.sift_candidate(rest, i, #ids)
  end
  local search = {
    token = new_token(),
    request = home.unit_number,
    collecting = true,
    from = from,
    candidates = { logistics.candidate(rest) },
    rest = rest,
    index = 1,
  }
  lifecycle.begin_search(depot, "provider", search.token, game.tick)
  routes.ask_route(search, home.surface, home.force)
  return true
end

function collection.finish_search(depot, search, source)
  lifecycle.cancel_search(depot)
  local home = depot.entity
  if home.to_be_deconstructed() or not enabled(depot) then
    return
  end
  if not search.best then
    depot.status = logistics.status.unreachable
    return
  end
  if not (source_eligible(home, source) and enabled(source, true)) then
    return
  end
  local from, home_road = loading_tile(home)
  local _, source_road = loading_tile(source.entity)
  if not (home_road and source_road) then
    return
  end
  local grade = logistics.next_freighter(depot)
  local load = offer(source, logistics.inventory(home), reserved_slots(depot), research.cargo_stacks(home.force, grade))
  if not load then
    return
  end
  local mix = load.quality ~= quality.normal and { [load.quality] = load.count } or nil
  depot.retry_status = nil
  if start_trip(depot, source, from, load.count, search.best_length, search.best_plan, mix, load) then
    depot.status = logistics.status.delivering
  elseif (depot.retry_at or 0) <= game.tick then
    depot.retry_at = game.tick + retry_ticks
    depot.status = logistics.status.no_freighter
  end
end

function collection.load(depot, trip)
  local source = storage.depots[trip.provider]
  local name, grade = trip.item, trip.trash_grade
  if
    not (
      depot
      and depot.entity.valid
      and not depot.entity.to_be_deconstructed()
      and enabled(depot)
      and source_eligible(depot.entity, source)
      and prototypes.quality[grade]
      and (trip.planned or 0) > 0
      and trash.is_unrequested(source, name, grade)
    )
  then
    return
  end
  local left = logistics.honoured(trip)
  if not left then
    return
  end
  local size = cargo.stack_size_of(name)
  local fits = room(logistics.inventory(depot.entity), reserved_slots(depot, trip.drone.unit_number), name, grade, size)
  cargo.load(logistics.inventory(source.entity), trip.cargo, name, math.min(left, fits, trip.planned), nil, grade)
end

return collection
