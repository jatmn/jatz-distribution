-- SPDX-License-Identifier: LGPL-3.0-only
-- Depot request, load-threshold, liquid freighter-storage, priority, and status configuration.
-- Split out of scripts/logistics.lua so the core runtime stays small and easy to extend.
local quality = require("scripts.quality")
local research = require("scripts.research")
local transfer = require("scripts.cargo")
local lifecycle = require("scripts.trip-state")

local config = {}

local logistics, request_depot, fleet_depot, supplying_depot
local inventory, trips_of, cancel_search, exists, promise, restart_searches
local SEARCH_TIMEOUT, PRIORITY_MIN, PRIORITY_MAX, PRIORITY_DEFAULT, QUALITY, TO_PROVIDER

function config.install(owner, shared)
  logistics = owner
  request_depot, fleet_depot, supplying_depot = shared.request_depot, shared.fleet_depot, shared.supplying_depot
  inventory, trips_of, cancel_search = shared.inventory, shared.trips_of, shared.cancel_search
  exists, promise, restart_searches = shared.exists, shared.promise, shared.restart_searches
  SEARCH_TIMEOUT = shared.search_timeout
  PRIORITY_MIN, PRIORITY_MAX, PRIORITY_DEFAULT = shared.priority_min, shared.priority_max, shared.priority_default
  QUALITY, TO_PROVIDER = shared.quality, shared.to_provider
end

-- The request of a request depot: { item = name, count = n, quality =, comparator = }, or nil. The
-- quality is there only when not normal, the comparator only when not "=" ("any" for any quality,
-- with no quality): scripts/quality.lua. With `asked`, the amount set, when that is more: a liquid
-- depot asks for it as far as it can hold, which can change (logistics.fit_request).
function config.get_request(entity)
  local depot = request_depot(entity)
  local request = depot and depot.request
  local asked = request and request.asked
  return request
    and {
      item = request.item,
      count = request.count,
      asked = asked and asked > request.count and asked or nil,
      quality = request.quality,
      comparator = request.comparator,
    }
end

-- Drop the searches under way for a requesting depot, which were for the old set or order of depots
-- to fetch from: its own, and those of its freighters being rerouted. Both start afresh at the next
-- once-a-second check.
local function restart_depot_searches(depot)
  cancel_search(depot)
  for id in pairs(trips_of(depot)) do
    local trip = storage.trips[id]
    if trip and trip.search then
      lifecycle.retry_search(trip, game.tick - SEARCH_TIMEOUT)
    end
  end
end

-- Whether a request depot fetches from buffer depots first, like a requester chest's "request from
-- buffer chests" (without it, buffers come after providers, for what no provider can supply). Only
-- request depots have it: buffer depots fetch from providers, and with the startup opt-in from
-- lower-priority buffers ranked with them by priority.
function config.get_from_buffers(entity)
  local depot = request_depot(entity)
  return depot and depot.role == "request" and depot.from_buffers == true or false
end

-- Returns false, changing nothing, for anything but a request depot.
function config.set_from_buffers(entity, from_buffers)
  local depot = request_depot(entity)
  if not depot or depot.role ~= "request" then
    return false
  end
  depot.from_buffers = from_buffers == true
  depot.cooldowns = {}
  depot.retry_at = 0
  if storage.passes then
    storage.passes.dirty = true
  end
  restart_depot_searches(depot)
  return true
end

-- Whether a request or buffer depot sends only freighters that can load a full load (see
-- full_load), rather than one for whatever little a provider has or the depot has room for.
function config.get_full_loads(entity)
  local depot = request_depot(entity)
  return depot and depot.full_loads == true or false
end

-- Returns false, changing nothing, for anything but a request or buffer depot.
function config.set_full_loads(entity, full_loads)
  local depot = request_depot(entity)
  if not depot then
    return false
  end
  depot.full_loads = full_loads == true
  depot.cooldowns = {}
  depot.retry_at = 0
  if storage.passes then
    storage.passes.dirty = true
  end
  restart_depot_searches(depot)
  return true
end

-- A positive minimum overrides Full loads only for an item request or buffer depot. Keep its
-- checkbox preference so setting the minimum back to zero restores how it sent freighters before.
function config.get_minimum_load(entity)
  local depot = request_depot(entity)
  return depot and depot.minimum_load or 0
end

function config.set_minimum_load(entity, count)
  local depot = request_depot(entity)
  if not depot or depot.fluid or type(count) ~= "number" or count ~= count then
    return false
  end
  -- Factorio's item count is unsigned 32-bit.
  count = math.min(2 ^ 32 - 1, math.max(0, math.floor(count)))
  if count ~= (depot.minimum_load or 0) then
    depot.minimum_load = count > 0 and count or nil
    depot.cooldowns = {}
    depot.retry_at = 0
    restart_depot_searches(depot)
  end
  return true
end

-- The slider spans one freighter of the selected item. Until an item is chosen, use a 100-item
-- stack as a reference. The GUI extends the range when it needs to show a higher saved value.
function config.item_load_capacity(entity)
  local depot = request_depot(entity)
  if not depot or depot.fluid then
    return 0
  end
  local request = depot.request
  local size = request and exists(false, request.item) and transfer.stack_size_of(request.item) or 100
  return research.cargo_stacks(entity.force, logistics.next_freighter(depot)) * size
end

-- Whether a liquid request or buffer depot uses its freighters as storage: it can then hold, and
-- ask for, as much as all its freighters carry, when that is more than its tank (fluid_limit).
function config.get_freighter_storage(entity)
  local depot = request_depot(entity)
  return depot and depot.fluid and depot.freighter_storage == true or false
end

-- Returns false, changing nothing, for anything but a liquid request or buffer depot. Fluid its
-- freighters already hold stays with them, going into the tank as it has room, ticked or not.
function config.set_freighter_storage(entity, freighter_storage)
  local depot = request_depot(entity)
  if not (depot and depot.fluid) then
    return false
  end
  depot.freighter_storage = freighter_storage == true or nil
  config.fit_request(depot)
  depot.cooldowns = {}
  depot.retry_at = 0
  if storage.passes then
    storage.passes.dirty = true
  end
  restart_depot_searches(depot)
  return true
end

-- The most a liquid request or buffer depot can hold, and its tank's size. Its tank's size; or,
-- using its freighters as storage, what all of them carry (parked and out, at the force's fluid
-- capacity) when that is more: the owner's rule (November 14, 2026), 25,000 and 50 freighters of
-- 2,625 hold 131,250, the freighters 106,250 of it.
function config.fluid_limit(depot)
  -- Whole units, as request_limit reads it: a better tank holds a hair over a round number.
  local tank = math.floor(depot.entity.get_fluid_capacity(1))
  if not depot.freighter_storage then
    return tank, tank
  end
  local parked, out = logistics.freighter_counts(depot.entity)
  return math.max(tank, (parked + out) * research.fluid_capacity_of(depot.entity.force)), tank
end

-- The amount a liquid depot's request keeps (`asked`) to fill the depot, whatever it can hold:
-- the most a blueprint parameter holds (a condition's int32, scripts/depot-settings.lua), so tags,
-- blueprints and copy and paste carry it as they do any amount set. No depot holds as much.
config.request_fill = 2147483647

-- A liquid depot's request is the amount set as far as it can hold: that follows the depot's
-- limit as freighters come and go, research raises their capacity, or freighter storage is ticked
-- (checked once a second, from dispatch).
function config.fit_request(depot)
  local request = depot.request
  if not (request and depot.fluid) then
    return
  end
  local limit, tank = config.fluid_limit(depot)
  if request.asked == nil then
    local capped = request.count == tank or (depot.role == "request" and request.count >= 25000)
    request.asked = capped and config.request_fill or request.count
  elseif request.asked == math.huge then
    request.asked = config.request_fill
  end
  request.count = math.min(request.asked, limit)
end

-- How much of `name` (any fluid, without) a liquid depot's parked freighters hold for its tank.
function config.reserve_of(depot, name)
  local reserve = depot.reserve
  return reserve and (name == nil or reserve.name == name) and reserve.amount or 0
end

-- Fluid a freighter brought home that its depot's tank had no room for stays in the depot's parked
-- freighters, as far as they have room (the depot's limit less its tank's size, less what they
-- hold already, all of one fluid): only the fluid the depot asks for now, so one fetched before
-- its request changed goes back rather than wait to be pumped into pipes now meant for another.
-- What doesn't fit stays aboard. Returns how much was kept.
function config.store_in_freighters(depot, trip)
  local reserve, request = depot.reserve, depot.request
  if
    not depot.freighter_storage
    or trip.fluid.amount <= 0
    or not (request and request.item == trip.item)
    or (reserve and reserve.name ~= trip.item)
  then
    return 0
  end
  local limit, tank = config.fluid_limit(depot)
  local held = reserve and reserve.amount or 0
  local kept = math.min(trip.fluid.amount, limit - tank - held)
  if kept <= 0 then
    return 0
  end
  local temperature = trip.fluid.temperature or 15
  if reserve then
    reserve.temperature = (reserve.temperature * held + temperature * kept) / (held + kept)
    reserve.amount = held + kept
  else
    depot.reserve = { name = trip.item, amount = kept, temperature = temperature }
  end
  trip.fluid.amount = trip.fluid.amount - kept
  return kept
end

-- Pump what a liquid depot's parked freighters hold into its tank, as far as it has room: while
-- the depot asks for that fluid, or for nothing. Held for a request since changed to another
-- fluid, it waits (the tank's pipes are now for the other), until that fluid is asked for again.
function config.drain_reserve(depot)
  local reserve, request = depot.reserve, depot.request
  if not reserve or (request and request.item ~= reserve.name) then
    return
  end
  if reserve.amount > 0 then
    reserve.amount = reserve.amount
      - depot.entity.insert_fluid({ name = reserve.name, amount = reserve.amount, temperature = reserve.temperature })
  end
  if reserve.amount <= 0 then
    depot.reserve = nil
  end
end

-- What a liquid request or buffer depot's freighters hold for its tank and have room for, for its
-- panel: { fluid = name or nil, amount, room }. Nil for anything else.
function config.freighter_stored(entity)
  local depot = request_depot(entity)
  if not (depot and depot.fluid) then
    return nil
  end
  local limit, tank = config.fluid_limit(depot)
  return { fluid = depot.reserve and depot.reserve.name, amount = config.reserve_of(depot), room = limit - tank }
end

-- A supplying depot's priority (1 to 10, PRIORITY_DEFAULT if never set), or nil.
function config.get_priority(entity)
  local depot = supplying_depot(entity)
  return depot and (depot.priority or PRIORITY_DEFAULT) or nil
end

-- Set a supplying depot's priority, a whole number from 1 to 10 (others are rounded and
-- clamped). Returns false, changing nothing, for anything else or a priority that isn't a number.
function config.set_priority(entity, priority)
  local depot = supplying_depot(entity)
  -- A number, not text that reads as one (remote callers and blueprint tags can pass anything).
  if not depot or type(priority) ~= "number" or priority ~= priority then
    return false
  end
  priority = math.max(PRIORITY_MIN, math.min(PRIORITY_MAX, math.floor(priority + 0.5)))
  if priority == (depot.priority or PRIORITY_DEFAULT) then
    return true
  end
  depot.priority = priority
  -- Searches under way on its surface ranked depots by the old priority.
  restart_searches(depot.entity.surface_index)
  return true
end

-- Each chest slot holds one stack. A ghost uses the inventory its prototype and quality will build.
function config.item_request_limit(entity, item)
  local slots
  if entity.type == "entity-ghost" then
    slots = entity.ghost_prototype.get_inventory_size(defines.inventory.chest, entity.quality)
  else
    slots = #inventory(entity)
  end
  return slots * transfer.stack_size_of(item)
end

-- The most a request depot can request of `item`: its tank or freighter storage for liquids,
-- and its chest's capacity for items. The chest size depends on the depot type, startup
-- settings, and the depot's quality.
function config.request_limit(depot, item)
  if depot.fluid then
    return (config.fluid_limit(depot))
  end
  return config.item_request_limit(depot.entity, item)
end

-- Set a request depot's request, or clear it with a nil item. Returns false, changing nothing,
-- for anything but a request depot, an item that doesn't exist, or a count that isn't a number.
function config.set_request(entity, item, count, grade, comparator)
  local depot = request_depot(entity)
  if not depot then
    return false
  end
  if item == nil then
    depot.request = nil
  else
    count = tonumber(count or 0)
    -- An item for an item depot, a fluid for a liquid depot.
    local kinds = depot.fluid and prototypes.fluid or prototypes.item
    if type(item) ~= "string" or not kinds[item] or not count then
      return false
    end
    local ok
    ok, grade, comparator = quality.normalize(grade, comparator)
    if not ok or (depot.fluid and (grade or comparator)) then
      return false
    end
    count = math.max(0, math.floor(count))
    if depot.fluid then
      -- The amount set, and as far as the depot can hold (fit_request): its tank's size, not a
      -- constant (tank sizes are startup settings), or more using its freighters as storage.
      depot.request = { item = item, count = count, asked = count }
      config.fit_request(depot)
    else
      depot.request = {
        item = item,
        count = math.min(count, config.request_limit(depot, item)),
        quality = grade,
        comparator = comparator,
      }
    end
  end
  depot.cooldowns = {}
  depot.retry_at = 0
  if storage.passes then
    storage.passes.dirty = true
  end
  -- A search under way was for the old request.
  cancel_search(depot)
  -- Freighters on their way out for another item (or for qualities it no longer takes) will load
  -- nothing of it (arrived_at_provider checks the request), so their promises no longer hold that
  -- provider's stock; what they promised of qualities it still takes stays promised.
  local request = depot.request
  for id in pairs(trips_of(depot)) do
    local trip = storage.trips[id]
    if trip and trip.state == TO_PROVIDER then
      if trip.item ~= (request and request.item) then
        trip.planned, trip.mix = 0, nil
        promise(trip)
      elseif not trip.fluid and (trip.mix or not quality.plain(request)) then
        local kept = {}
        for grade_, amount in pairs(trip.mix or { [QUALITY] = trip.planned or 0 }) do
          if quality.takes(request, grade_) then
            kept[quality.key(trip.item, grade_)] = amount
          end
        end
        logistics.set_parts(trip, kept)
        promise(trip)
      end
    end
  end
  return true
end

function config.get_status(entity)
  local depot = fleet_depot(entity)
  return depot and depot.status
end

return config
