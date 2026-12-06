-- SPDX-License-Identifier: LGPL-3.0-only
-- A large group of request depots (fetching the same item on one surface) is checked over several
-- ticks, a few depots each, and still decides together (scripts/logistics.lua: depots_due). Run by
-- tests/lua/logistics.lua, which is at the size CI downloads.
local harness = require("tests.lua.harness")
local entity, stack, check, trips_from = harness.entity, harness.stack, harness.check, harness.trips_from

-- Ten request depots for 100 of item a, with a near provider holding one freighter's load and a
-- far one holding plenty. The pathfinder answers each question in the tick it is asked, after the
-- tick's depot checks, as in the game. `freighted(request)`, if given, says which have freighters.
local logistics, requests, near, far, depots
local function setup(freighted)
  logistics = harness.reset()
  local _
  _, requests = harness.state()
  near = entity("jatz-provider-depot", 10.5, 0.5, { a = 100 })
  far = entity("jatz-provider-depot", 200.5, 0.5, { a = 100000 })
  logistics.add(near)
  logistics.add(far)
  depots = {}
  for index = 1, 10 do
    local request = entity("jatz-request-depot", 0.5 + 3 * index, 20.5)
    logistics.add(request)
    assert(logistics.set_request(request, "a", 100))
    if not freighted or freighted(request) then
      assert(logistics.put_freighters(request, stack("jatz-quinityn-freighter", 2)) == 2)
    end
    depots[index] = request
  end
end
setup()

local function trips()
  local list = {}
  for _, trip in pairs(storage.trips) do
    list[#list + 1] = trip
  end
  return list
end

-- A second of spread checks from `from` (`ahead`, if given, runs before each tick's). Returns the
-- tick each depot asked the pathfinder in (by unit number), how many asked in each tick, and the
-- freighters out after each tick.
local function second(from, ahead)
  local asked, in_tick, out = {}, {}, {}
  for tick = from, from + 59 do
    game.tick = tick
    if ahead then
      ahead(tick)
    end
    local before = #requests
    logistics.on_tick_share(tick)
    for id = before + 1, #requests do
      local unit = storage.searches[id].request
      asked[unit] = asked[unit] and -1 or tick
      in_tick[tick] = (in_tick[tick] or 0) + 1
    end
    for id = before + 1, #requests do
      logistics.on_script_path_request_finished({ id = id, path = { { position = requests[id].goal } } })
    end
    out[tick] = #trips()
  end
  return asked, in_tick, out
end

local asked, in_tick, out = second(0)
local once, first, last, most = true, math.huge, -1, 0
for _, request in ipairs(depots) do
  local tick = asked[request.unit_number]
  once = once and tick ~= nil and tick >= 0
  first, last = math.min(first, tick or first), math.max(last, tick or last)
end
for _, count in pairs(in_tick) do
  most = math.max(most, count)
end
check("in a second, every depot of a large group searches once", once and #requests == 10)
check(
  "a few in a tick, over the ticks after the group's own",
  most <= logistics.group_share and last - first == math.ceil(10 / logistics.group_share) - 1
)
check("none sends a freighter before the last of the group has looked", out[last - 1] == 0 and out[last] == 1)
local sent = trips()
check(
  "they decide together: one freighter goes for the near stock, and nothing for the far provider",
  #sent == 1 and sent[1].provider == near.unit_number and out[59] == 1
)
local sender = storage.depots[sent[1].request]
check(
  "the wait for the last of its group doesn't delay a depot's next freighter",
  asked[sent[1].request] == first and sender.next_send == first + 60
)

-- The next second, from the roads they remember: the near provider has another load.
near.chest.contents.a = 200
local again, _, out_again = second(60)
sent = trips()
check("from remembered roads they ask nothing", next(again) == nil and #requests == 10)
check(
  "and still decide together, once the last has looked",
  out_again[60 + last - 1] == 1
    and #sent == 2
    and sent[1].provider == near.unit_number
    and sent[2].provider == near.unit_number
)

-- A provider gone (with no event yet) between the group's ticks is left out by the depots checked
-- after: they look to the far one, as depots checked in a later tick always did.
near.chest.contents.a = 300
for tick = 120, 120 + first do
  game.tick = tick
  logistics.on_tick_share(tick)
end
near.valid = false
for tick = 121 + first, 120 + last do
  game.tick = tick
  logistics.on_tick_share(tick)
end
local to_far = 0
for id = 11, #requests do
  to_far = to_far + (requests[id].goal.x == 200.5 and 1 or 0)
end
check(
  "a provider gone between the group's ticks is left out by the depots checked after",
  to_far > 0 and to_far == #requests - 10
)

-- What makes a provider one to fetch from can change between the group's ticks with no event: an
-- inserter empties it, a script gives it to another force. The depots checked after the change look
-- at it again, as depots checked in a later tick always did (Pullfrog's review of 773be46: they were
-- given the group's first look, and fetched nothing, or from the other force's depot).
local function changed_between(change)
  setup()
  local looked = second(0, function(tick)
    if tick == first + 1 then
      change()
    end
  end)
  local after, right = 0, 0
  for _, request in ipairs(depots) do
    if looked[request.unit_number] > first then
      after = after + 1
      local fetching = trips_from(request)
      right = right + ((#fetching == 1 and fetching[1].provider == far.unit_number) and 1 or 0)
    end
  end
  return after, right
end

local after, right = changed_between(function()
  near.chest.contents.a = 0
end)
check(
  "the near provider emptied between the group's ticks, every depot checked after fetches from the far one",
  after == #depots - logistics.group_share and right == after
)
after, right = changed_between(function()
  near.force_index = 2
end)
check(
  "the near provider given to another force between the group's ticks, every depot checked after fetches from the far one",
  after == #depots - logistics.group_share and right == after
)

-- Stock a depot of the group lets go of between the group's ticks (filled some other way, it lets
-- its freighter's promise go: release_excess) goes to the depots checked after it, as in one tick:
-- its check drops the group's kept look (logistics.look_afresh), made while that stock was promised.
-- (`asked` holds each depot's tick from the first second; setup numbers the depots the same.)
local middle
setup(function(request)
  if not middle and asked[request.unit_number] == first + 1 then
    middle = request
    return true
  end
  return false
end)
second(0)
local fetching = trips_from(middle)
assert(#fetching == 1 and fetching[1].provider == near.unit_number, "the middle depot fetches the near stock")
for _, request in ipairs(depots) do
  local at = asked[request.unit_number]
  if at == first or at > first + 1 then
    assert(logistics.put_freighters(request, stack("jatz-quinityn-freighter", 2)) == 2)
  end
end
second(60, function(tick)
  if tick == 60 + first + 1 then
    middle.chest.contents.a = 100
  end
end)
local before_near, after_near = 0, 0
for _, request in ipairs(depots) do
  local at = asked[request.unit_number]
  for _, trip in ipairs(trips_from(request)) do
    if trip.provider == near.unit_number and at == first then
      before_near = before_near + 1
    elseif trip.provider == near.unit_number and at > first + 1 then
      after_near = after_near + 1
    end
  end
end
check(
  "stock a depot lets go of between the group's ticks goes to a depot checked after it",
  before_near == 0 and after_near == 1
)

-- Give the ordinary depot's road answer first when both depots search on the same tick.
local function mixed_liquid_group(change_fluid)
  logistics = harness.reset()
  local _
  _, requests = harness.state()
  local tank = harness.tank
  near = tank("jatz-liquid-provider-depot", 12.5, 1.5, "water", change_fluid and 1500 or 750)
  far = tank("jatz-liquid-provider-depot", 120.5, 1.5, "water", 15000)
  logistics.add(near)
  logistics.add(far)
  local ordinary = tank("jatz-liquid-request-depot", 0.5, 20.5)
  local fast = tank("jatz-liquid-request-depot", 6.5, 20.5)
  for _, depot in ipairs({ ordinary, fast }) do
    logistics.add(depot)
    assert(logistics.set_freighter_storage(depot, depot == fast))
    assert(logistics.set_full_loads(depot, true))
    assert(logistics.set_request(depot, change_fluid and depot == fast and "steam" or "water", 25000))
    assert(logistics.put_freighters(depot, stack("jatz-quinityn-freighter", 4)) == 4)
  end
  storage.check_phases = { ["1 fluid water"] = 37, ["1 fluid steam"] = 7 }
  local answered = 0
  local function answer_road(id)
    logistics.on_script_path_request_finished({ id = id, path = { { position = requests[id].goal } } })
  end
  for tick = 0, change_fluid and 119 or 59 do
    game.tick = tick
    if change_fluid and tick == 1 then
      assert(logistics.set_request(fast, "water", 25000))
    end
    logistics.on_tick_share(tick)
    local last_request = #requests
    for id = answered + 1, last_request do
      if storage.searches[id].request == ordinary.unit_number then
        answer_road(id)
      end
    end
    for id = answered + 1, last_request do
      if storage.searches[id] then
        answer_road(id)
      end
    end
    answered = last_request
    if change_fluid and tick == 59 then
      check("changing fluids does not send freighters in the old group's slot", #trips_from(fast) == 0)
    end
  end
  return trips_from(ordinary), trips_from(fast)
end

local regular_trips, fast_trips = mixed_liquid_group(false)
check(
  "the ordinary depot can claim the nearer load",
  #regular_trips == 1 and regular_trips[1].provider == near.unit_number
)
check("the storage fleet ships all four loads in the same dispatch cycle", #fast_trips == 4)
for _, trip in ipairs(fast_trips) do
  check("each storage freighter uses the farther supplier", trip.provider == far.unit_number)
end

regular_trips, fast_trips = mixed_liquid_group(true)
check(
  "the ordinary depot still gets the nearby stock when another changes fluids",
  #regular_trips == 2
    and regular_trips[1].provider == near.unit_number
    and regular_trips[2].provider == near.unit_number
)
check("the depot sends its fleet after its new group checks", #fast_trips == 4)

-- Two storage fleets getting remembered answers together should share one liquid tank scan.
logistics = harness.reset()
local _
_, requests = harness.state()
near = harness.tank("jatz-liquid-provider-depot", 12.5, 1.5, "water", 3750)
local unrelated = harness.tank("jatz-liquid-provider-depot", 50.5, 1.5, "steam", 1000)
local stock = unrelated.get_fluid_count
local water_reads = {}
function unrelated.get_fluid_count(name)
  if name == "water" then
    water_reads[game.tick] = (water_reads[game.tick] or 0) + 1
  end
  return stock(name)
end
logistics.add(near)
logistics.add(unrelated)
local water_depots = {}
for index = 1, 2 do
  local depot = harness.tank("jatz-liquid-request-depot", index * 4 + 0.5, 20.5)
  logistics.add(depot)
  assert(logistics.set_freighter_storage(depot, true))
  assert(logistics.set_full_loads(depot, true))
  assert(logistics.set_request(depot, "water", 25000))
  assert(logistics.put_freighters(depot, stack("jatz-quinityn-freighter", 4)) == 4)
  water_depots[index] = depot
end
storage.check_phases = { ["1 fluid water"] = 37 }
local _, _, burst_out = second(0)
check("both follow-ups share one scan for water", burst_out[38] == 4 and water_reads[38] == 1)
check("the fleets reserve only the five loads their supplier holds", burst_out[59] == 5)

-- Both depots know the road and try for the same last load with neither fleet out.
for _, trip in ipairs(trips()) do
  for _ = 1, 4 do
    harness.arrive(logistics, trip)
  end
end
for _, depot in ipairs(water_depots) do
  depot.held.amount = 0
end
near.held.amount = 750
second(60)
local last_load = trips()
assert(#last_load == 1, "only one depot should get the last known load")
local waiting = last_load[1].request == water_depots[1].unit_number and water_depots[2] or water_depots[1]
check("a fully reserved tank does not report a partial load", logistics.get_status(waiting) == "no-provider")
