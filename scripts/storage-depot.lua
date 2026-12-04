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

local function storage_space(depot, except)
  local chest = logistics.inventory(depot.entity)
  local reserved = reserved_slots(depot, except)
  return { chest = chest, reserved = reserved, free = chest.count_empty_stacks(false, false) - reserved }
end

-- Storage inventories have a bar and unfiltered slots. Copy the usable inventory in order,
-- omitting empty slots reserved for other freighters. Factorio decides which actual stacks merge
-- when we insert into the copy. Neither inventory in the world is changed by the probe.
local function copy_unreserved_space(space)
  local chest, reserved = space.chest, space.reserved
  local usable = chest.supports_bar() and chest.get_bar() - 1 or #chest
  if usable <= reserved then
    return nil
  end
  local copy = game.create_inventory(usable - reserved)
  local target = 1
  for index = 1, usable do
    local slot = chest[index]
    if slot.valid_for_read then
      copy[target].set_stack(slot)
      target = target + 1
    elseif reserved > 0 then
      reserved = reserved - 1
    else
      target = target + 1
    end
  end
  return copy
end

local function fit_load(from, space, stacks, item, into)
  local name, grade = item.name, item.quality
  local limit = math.min(item.count, stacks * cargo.stack_size_of(name))
  if limit <= 0 or space.free < 0 then
    return 0
  end
  if space.free >= stacks then
    -- Even a cargo full of nonmerging stacks has an empty destination slot for each one.
    return into and cargo.load(from, into, name, limit, nil, grade) or limit
  end

  local copy = copy_unreserved_space(space)
  if not copy then
    return 0
  end
  local moved, used = 0, 0
  for index = 1, #from do
    local slot = from[index]
    if slot.valid_for_read and slot.name == name and slot.quality.name == grade then
      local count = math.min(copy.insert(slot), limit - moved)
      if count > 0 then
        used = used + 1
        -- Keep the same stacks in the same order as the probe so unloading can replay it.
        if into then
          into[used].transfer_stack(slot, count)
        end
        moved = moved + count
        if moved == limit or used == stacks then
          break
        end
      end
    end
  end
  copy.destroy()
  return moved
end

-- Offer the largest usable load at this source. Ties use item and quality names so the result
-- does not depend on the inventory's enumeration order.
local function offer(source, space, stacks)
  local from = logistics.inventory(source.entity)
  local best
  local stocked = false
  for _, item in ipairs(trash.contents(source) or {}) do
    stocked = true
    local count = fit_load(from, space, stacks, item)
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
  local space = storage_space(depot)
  local stacks = research.cargo_stacks(home.force, logistics.next_freighter(depot))
  local ids, positions, distances, ranks = {}, {}, {}, {}
  local waiting, cramped
  for _, role in ipairs(SOURCE_ROLES) do
    for id in pairs(depots_at(home.surface_index, role)) do
      local source = storage.depots[id]
      if source_eligible(home, source) then
        local position, on_road = loading_tile(source.entity)
        if on_road and enabled(source, true) then
          local load, stocked = offer(source, space, stacks)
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
  local load = offer(source, storage_space(depot), research.cargo_stacks(home.force, grade))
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
  fit_load(logistics.inventory(source.entity), storage_space(depot, trip.drone.unit_number), #trip.cargo, {
    name = name,
    quality = grade,
    count = math.min(left, trip.planned),
  }, trip.cargo)
end

return collection
