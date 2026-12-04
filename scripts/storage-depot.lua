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
local CHARGED_ITEMS = { ammo = "ammo", ["repair-tool"] = "durability", tool = "durability" }
local charged_items = {}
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
  local empty = chest.count_empty_stacks(false, false)
  return { chest = chest, reserved = reserved, free = empty - reserved, full = empty == 0 and chest.is_full() }
end

local function usable_slots(chest)
  return chest.supports_bar() and chest.get_bar() - 1 or #chest
end

-- A count-full stack has room only when it can absorb charge of the same item and quality.
local function has_charge_room(chest, item, field)
  local prototype = prototypes.item[item.name]
  local maximum = field == "ammo" and prototype.magazine_size or prototype.get_durability(item.quality)
  if not maximum then
    return false
  end
  for index = 1, usable_slots(chest) do
    local stack = chest[index]
    if
      stack.valid_for_read
      and stack.name == item.name
      and stack.quality.name == item.quality
      and stack[field] < maximum
    then
      return true
    end
  end
  return false
end

-- Storage inventories have a bar and unfiltered slots. Copy the usable inventory in order,
-- omitting empty slots reserved for other freighters. Factorio decides which actual stacks merge
-- when we insert into the copy. Neither inventory in the world is changed by the probe.
local function copy_unreserved_space(space, item)
  local chest, reserved = space.chest, space.reserved
  local usable = usable_slots(chest)
  if usable <= reserved then
    return nil
  end
  local copy = game.create_inventory(usable - reserved)
  local restore = item and {}
  local target = 1
  for index = 1, usable do
    local slot = chest[index]
    if slot.valid_for_read or reserved == 0 then
      local destination = copy[target]
      if slot.valid_for_read then
        destination.set_stack(slot)
      end
      if restore and (not slot.valid_for_read or (slot.name == item.name and slot.quality.name == item.quality)) then
        restore[#restore + 1] = { original = slot, destination = destination }
      end
      target = target + 1
    else
      reserved = reserved - 1
    end
  end
  return copy, restore
end

-- Probe a cargo slot using the same transfer that will load it. The engine checks the
-- stack data and tells us how many items that slot can take.
local function cargo_room(source, target, sample, trial, size, limit)
  local count = math.min(source.count, limit)
  if not target.valid_for_read then
    return math.min(count, size)
  end
  if target.count >= size then
    return 0
  end
  sample.set_stack(source)
  trial.set_stack(target)
  trial.transfer_stack(sample, count)
  return source.count - (sample.valid_for_read and sample.count or 0)
end

-- Packing partly used tools or magazines can change the count and charge of the resulting
-- cargo. Try the proposed stack, then replay all cargo in the same order as a real unload.
local function charged_load_fits(probe, source, slot, count)
  -- Splitting into an empty slot bounds source removal. A direct merge with a worn cargo
  -- stack can consume more units than requested even when transfer_stack returns true.
  probe.sample.set_stack(source)
  probe.slice.clear()
  probe.slice.transfer_stack(probe.sample, count)
  if source.count - (probe.sample.valid_for_read and probe.sample.count or 0) ~= count then
    return false
  end
  local target = probe.hold[slot]
  if target.valid_for_read then
    probe.trial.set_stack(target)
  else
    probe.trial.clear()
  end
  probe.trial.transfer_stack(probe.slice)
  if probe.slice.valid_for_read then
    return false
  end
  for _, stack in ipairs(probe.restore) do
    if stack.original.valid_for_read then
      stack.destination.set_stack(stack.original)
    else
      stack.destination.clear()
    end
  end
  for index = 1, #probe.hold do
    local stack = index == slot and probe.trial or probe.hold[index]
    if stack.valid_for_read and probe.destination.insert(stack) < stack.count then
      return false
    end
  end
  return true
end

local function charged_room(probe, source, slot, limit)
  -- Packing changes the leading item's remaining charge. A smaller amount can fail after
  -- a larger one fits, so each amount above the accepted one must be checked.
  for count = math.min(source.count, limit), 1, -1 do
    if charged_load_fits(probe, source, slot, count) then
      return count
    end
  end
  return 0
end

local function fit_stacks(from, space, stacks, item, into, size, limit, charged)
  local copy, restore = copy_unreserved_space(space, charged and item)
  if not copy then
    return 0
  end
  if restore and #restore == 0 then
    copy.destroy()
    return 0
  end

  local hold = into or game.create_inventory(stacks)
  local scratch = game.create_inventory(charged and 4 or (into and 2 or 3))
  local sample, trial = scratch[1], scratch[2]
  local probe = charged
    and { hold = hold, destination = copy, restore = restore, sample = sample, trial = trial, slice = scratch[4] }
  local moved = 0
  for index = 1, #from do
    if moved == limit then
      break
    end
    local source = from[index]
    if source.valid_for_read and source.name == item.name and source.quality.name == item.quality then
      if not into then
        scratch[3].set_stack(source)
        source = scratch[3]
      end
      for slot = 1, stacks do
        if moved == limit or not source.valid_for_read then
          break
        end
        local target = hold[slot]
        local count = 0
        if charged then
          count = charged_room(probe, source, slot, limit - moved)
        else
          local room = cargo_room(source, target, sample, trial, size, limit - moved)
          if room > 0 then
            sample.set_stack(source)
            trial.clear()
            trial.transfer_stack(sample, room)
            count = copy.insert(trial)
            if count == 0 then
              break
            end
          end
        end
        if count > 0 then
          if charged then
            -- The successful probe already holds the exact remainder and the packed result.
            if sample.valid_for_read then
              source.set_stack(sample)
            else
              source.clear()
            end
            target.set_stack(trial)
          else
            target.transfer_stack(source, count)
          end
          moved = moved + count
        end
      end
    end
  end
  scratch.destroy()
  if not into then
    hold.destroy()
  end
  copy.destroy()
  return moved
end

local function fit_load(from, space, stacks, item, into)
  if space.free < 0 then
    return 0
  end
  local size = cargo.stack_size_of(item.name)
  local limit = math.min(item.count, stacks * size)
  if limit <= 0 then
    return 0
  end
  if space.free >= stacks and not into then
    return limit
  end
  local field = charged_items[item.name]
  if field == nil then
    field = CHARGED_ITEMS[prototypes.item[item.name].type] or false
    charged_items[item.name] = field
  end
  if space.free >= stacks and not field then
    -- Even a cargo full of nonmerging stacks has an empty destination slot for each one.
    return cargo.load(from, into, item.name, limit, nil, item.quality)
  end
  if space.full and (not field or not has_charge_room(space.chest, item, field)) then
    return 0
  end
  return fit_stacks(from, space, stacks, item, into, size, limit, field)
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
