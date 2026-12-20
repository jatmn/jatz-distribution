-- SPDX-License-Identifier: LGPL-3.0-only
-- Freighters asked of construction robots, and taken away by them: item request proxies on a
-- request depot's truck chest. Split out of scripts/logistics.lua, whose main chunk had reached
-- Lua's limit of 200 locals (issue #69). logistics.lua keeps the entry points
-- (`logistics.request_freighters` and the others), and hands this module the helpers it shares
-- with it when it loads (requests.install).
local requests = {}

-- One target owner, including saves from before replenishment had a named phase. Idle is nil;
-- outstanding plans live in Factorio, so reconciliation derives whether more chest room is needed.
-- Second: the quality robots bring for it (scripts/quality.lua; nil for normal): a freighter
-- ghost's from the panel, a lost freighter's for its replacement, the latest asked for. Those still
-- waiting for a free chest stack keep the quality each was asked for at
-- (`replenishment.waiting`, see request_up_to).
function requests.target(depot)
  if depot.freighter_target ~= nil then
    depot.replenishment = { phase = "reconciling", target = depot.freighter_target }
    depot.freighter_target = nil
  end
  return depot.replenishment and depot.replenishment.target, depot.replenishment and depot.replenishment.quality
end

function requests.set_target(depot, target, grade)
  depot.freighter_target = nil
  depot.replenishment = target and { phase = "reconciling", target = target, quality = grade } or nil
end

local function awaiting(depot, total, target)
  local short = total < target
  depot.replenishment.phase = short and "waiting-for-space" or "requested"
  if not short then
    depot.replenishment.waiting = nil
  end
end

-- scripts/logistics.lua, and its helpers, from requests.install.
local logistics, request_depot, truck_chest, freighter_chest, trucks_of, a_freighter, parked_fuel
local freighter_stack_size, QUALITY

function requests.install(owner, shared)
  logistics = owner
  request_depot, truck_chest, freighter_chest = shared.request_depot, shared.truck_chest, shared.freighter_chest
  trucks_of, a_freighter, parked_fuel = shared.trucks_of, shared.a_freighter, shared.parked_fuel
  freighter_stack_size, QUALITY = shared.freighter_stack_size, shared.quality
end

-- Freighters can also be requested, like modules or fuel: an item request proxy asks construction
-- robots to deliver them into the depot's truck chest, from where they move into the slot. This is how a
-- player in remote view (or anywhere without freighters in hand) stocks a depot.
local PROXY = "item-request-proxy"

local function item_name(id)
  return type(id) == "string" and id or id.name
end
requests.item_name = item_name

-- The item request proxies targeting a request depot; how many freighters they still ask robots to
-- bring, and to take away; and the chest stacks (0-based) freighters are to be taken from.
-- When counting toward a fleet target, only deduct pickups of that fleet's item.
-- A truck of the previous type can still be awaiting collection after a road change.
local function freighter_requests(entity, removal_item)
  local proxies, requested, removing, marked = {}, 0, 0, {}
  -- Its requests are on its truck chest.
  entity = truck_chest(entity)
  -- Usually none at all: then the ground needn't be searched for them.
  if not entity.item_request_proxy then
    return proxies, requested, removing, marked
  end
  local x, y = entity.position.x, entity.position.y
  for _, proxy in
    pairs(entity.surface.find_entities_filtered({
      name = PROXY,
      area = { { x - 0.5, y - 0.5 }, { x + 0.5, y + 0.5 } },
    }))
  do
    if proxy.proxy_target == entity then
      proxies[#proxies + 1] = proxy
      for _, request in pairs(proxy.item_requests) do
        if logistics.is_freighter(item_name(request.name)) then
          requested = requested + request.count
        end
      end
      for _, plan in pairs(proxy.removal_plan) do
        local name = item_name(plan.id.name)
        if (not removal_item or name == removal_item) and logistics.is_freighter(name) then
          for _, position in pairs(plan.items.in_inventory or {}) do
            removing = removing + (position.count or 1)
            marked[position.stack] = (marked[position.stack] or 0) + (position.count or 1)
          end
        end
      end
    end
  end
  return proxies, requested, removing, marked
end
requests.freighter_requests = freighter_requests

-- A pasted depot can ask robots for trucks before its magnetic paving arrives.
-- Switch only the outstanding deliveries. Keep each stack, count and quality,
-- and leave removals of real vehicles alone.
function requests.change_vehicle(entity, item)
  local proxies = freighter_requests(entity)
  for _, proxy in ipairs(proxies) do
    local plans, changed = proxy.insert_plan, false
    for _, plan in pairs(plans) do
      local name = item_name(plan.id.name)
      if name ~= item and logistics.is_freighter(name) then
        plan.id.name = item
        changed = true
      end
    end
    if changed then
      proxy.insert_plan = plans
    end
  end
end

-- How many freighters a request depot has asked robots to bring, and to take away.
function requests.requested_freighters(entity)
  if not request_depot(entity) then
    return 0, 0
  end
  local _, requested, removing = freighter_requests(entity)
  return requested, removing
end

-- Chest stacks (0-based) that are empty and in no request's plan, as a list.
local function free_chest_stacks(chest, proxies)
  local taken = {}
  for _, proxy in ipairs(proxies) do
    for _, plans in ipairs({ proxy.insert_plan, proxy.removal_plan }) do
      for _, plan in pairs(plans) do
        for _, position in pairs(plan.items.in_inventory or {}) do
          taken[position.stack] = true
        end
      end
    end
  end
  local free = {}
  for index = 1, #chest do
    if not chest[index].valid_for_read and not taken[index - 1] then
      free[#free + 1] = index - 1
    end
  end
  return free
end

-- Positions for `amount` freighters, a stack at a time, in the given chest stacks (0-based), which
-- are taken off the list; the amount that fits, and the positions.
local function spread(amount, stacks)
  local stack_size = freighter_stack_size()
  local positions, placed = {}, 0
  while placed < amount and #stacks > 0 do
    local count = math.min(stack_size, amount - placed)
    positions[#positions + 1] = { inventory = defines.inventory.chest, stack = table.remove(stacks, 1), count = count }
    placed = placed + count
  end
  return placed, positions
end

-- The freighters a request depot asked robots for, a chest stack at a time, in the order asked:
-- `depot.freighter_asks`, a list of { stack (0-based), quality (nil for normal) }. The game sorts a
-- proxy's insert plans by quality and joins plans of one quality (probed on 2.1.24: rare then
-- normal reads back normal, rare), so the plans can't tell which was asked for last; this list can.
-- A chest stack is in one plan at a time, so a stack asked for again replaces its older ask.
local function note_asks(depot, positions, grade)
  local asks = depot.freighter_asks or {}
  for _, position in ipairs(positions) do
    for index = #asks, 1, -1 do
      if asks[index].stack == position.stack then
        table.remove(asks, index)
      end
    end
    asks[#asks + 1] = { stack = position.stack, quality = grade }
  end
  depot.freighter_asks = asks
end

-- Add an insert or removal plan to a depot's request proxy, making one if it has none.
local function add_plan(entity, proxies, plan, removal)
  entity = truck_chest(entity)
  local proxy = proxies[1]
  if proxy then
    local plans = removal and proxy.removal_plan or proxy.insert_plan
    plans[#plans + 1] = plan
    if removal then
      proxy.removal_plan = plans
    else
      proxy.insert_plan = plans
    end
  else
    entity.surface.create_entity({
      name = PROXY,
      position = entity.position,
      force = entity.force,
      target = entity,
      modules = removal and {} or { plan },
      removal_plan = removal and { plan } or nil,
    })
  end
end

-- Ask construction robots to bring freighters into a request depot's chest until it has `goal`
-- (within its slot's limit), counting freighters in its slot, out, in its chest (except those
-- waiting to be taken away) and already requested. `goal` becomes the depot's target, what the
-- requests are for: freighters arriving some other way (put in by hand) count towards it, and
-- requests beyond it are cancelled. It is kept even when the chest has no free stacks for some or
-- all of them yet (it also holds the depot's cargo): trim_freighter_requests asks for the rest as
-- stacks free up. Robots bring freighters of quality `grade` (nil: normal), except those still
-- waiting for a free stack from before, which keep the quality they were asked for at. Returns how
-- many were requested now.
local function request_up_to(entity, goal, grade)
  local in_slot, out, capacity = logistics.freighter_counts(entity)
  if not in_slot then
    return 0
  end
  local chest = freighter_chest(entity)
  local in_chest, item = logistics.waiting_freighters(entity)
  local proxies, requested, removing = freighter_requests(entity, item)
  local have = in_slot + out + in_chest - removing + requested
  goal = math.min(goal, capacity)
  if goal <= have then
    return 0
  end
  local depot = request_depot(entity)
  -- What to ask for, by quality, those asked for first first: the ones still waiting from before
  -- (as many as its earlier target still lacks; freighters put in by hand count for the last
  -- asked), then the rest of the way to `goal`, of `grade`.
  local owed, left = {}, math.min(goal, depot.replenishment and depot.replenishment.target or 0) - have
  -- (A quality asked for again straight after itself shares its entry; asked for again after
  -- another, it is a new one, so the order asked stays and the last asked stays last.)
  local function owe(name, count)
    if count <= 0 then
      return
    end
    local last = owed[#owed]
    if last and last.quality == name then
      last.count = last.count + count
    else
      owed[#owed + 1] = { quality = name, count = count }
    end
  end
  for _, part in ipairs(depot.replenishment and depot.replenishment.waiting or {}) do
    local count = math.min(part.count, left)
    owe(part.quality, count)
    left = left - math.max(count, 0)
  end
  local earlier = 0
  for _, part in ipairs(owed) do
    earlier = earlier + part.count
  end
  owe(grade, goal - have - earlier)
  requests.set_target(depot, goal, grade)
  -- A stack at a time, into chest stacks that are empty and in no other plan; a plan for each
  -- quality, as a plan names its items' quality. What doesn't fit waits, by quality.
  local free, placed, waiting = free_chest_stacks(chest, proxies), 0, nil
  for _, part in ipairs(owed) do
    local amount, positions = spread(part.count, free)
    if amount > 0 then
      add_plan(entity, proxies, {
        id = { name = item, quality = part.quality or QUALITY },
        items = { in_inventory = positions },
      })
      note_asks(depot, positions, part.quality)
      -- A new proxy made for the first plan takes the others.
      if #proxies == 0 then
        proxies = freighter_requests(entity)
      end
      placed = placed + amount
    end
    if amount < part.count then
      waiting = waiting or {}
      waiting[#waiting + 1] = { quality = part.quality, count = part.count - amount }
    end
  end
  depot.replenishment.waiting = waiting
  awaiting(depot, have + placed, goal)
  return placed
end

-- Ask construction robots to bring `count` more freighters (or as many as the slot has room for)
-- into a request depot's chest: more than it has and has already asked for, including freighters
-- still waiting for a free chest stack (its target). Of quality `grade` (a name; normal if nil: the
-- panel passes the freighter ghost's). Returns how many were requested now.
function requests.request_freighters(entity, count, grade)
  local depot = request_depot(entity)
  if not depot or (grade ~= nil and not (type(grade) == "string" and prototypes.quality[grade])) then
    return 0
  end
  grade = grade ~= QUALITY and grade or nil
  local have, capacity = logistics.freighter_total(entity)
  local asked = math.max(have, requests.target(depot) or 0)
  local room = capacity - asked
  local amount = math.min(math.floor(tonumber(count) or room), room)
  if amount <= 0 then
    return 0
  end
  return request_up_to(entity, asked + amount, grade)
end

-- Have construction robots take `count` freighters (or all) out of a request depot's slot, as
-- from remote view: they move into an empty chest stack marked for removal, and robots carry them
-- to storage. Returns how many were marked.
function requests.remove_freighters(entity, count)
  local depot = request_depot(entity)
  if not depot then
    return 0
  end
  -- Taking freighters away on purpose: no longer top the depot up to an earlier target.
  requests.set_target(depot, nil)
  local item = logistics.freighter_for(entity)
  local slot = trucks_of(depot)
  local wanted = math.min(math.floor(tonumber(count) or slot.get_item_count()), slot.get_item_count())
  if wanted <= 0 then
    return 0
  end
  local chest = freighter_chest(entity)
  local proxies = freighter_requests(entity)
  -- A stack at a time from the slot into empty chest stacks, each marked for removal: one plan per
  -- quality, as a removal plan names its items' quality (scripts/quality.lua).
  local positions, order, moved = {}, {}, 0
  for _, index in ipairs(free_chest_stacks(chest, proxies)) do
    local from = a_freighter(depot)
    if moved >= wanted or not from then
      break
    end
    local into = chest[index + 1]
    into.transfer_stack(from, math.min(from.count, wanted - moved))
    if into.valid_for_read then
      local grade = into.quality.name
      if not positions[grade] then
        positions[grade] = {}
        order[#order + 1] = grade
      end
      local list = positions[grade]
      list[#list + 1] = { inventory = defines.inventory.chest, stack = index, count = into.count }
      moved = moved + into.count
    end
  end
  for _, grade in ipairs(order) do
    add_plan(
      entity,
      proxies,
      { id = { name = item, quality = grade }, items = { in_inventory = positions[grade] } },
      true
    )
    -- A new proxy made for the first plan takes the others.
    if #proxies == 0 then
      proxies = freighter_requests(entity)
    end
  end
  -- The freighters leaving take their fuel entries, as in take_freighters.
  parked_fuel(depot)
  return moved
end

-- Cancel the robots' removal of a request depot's freighters; they go back into its slot at the
-- next dispatch. Returns how many were waiting to be taken.
-- Freighters a request depot has or will have: in its slot, out on trips, in its chest (except
-- those being taken away) and coming. Also the slot's limit and how many are coming.
local function freighter_total(entity)
  local in_slot, out, capacity = logistics.freighter_counts(entity)
  local in_chest, item = logistics.waiting_freighters(entity)
  local _, coming, removing = freighter_requests(entity, item)
  return in_slot + out + in_chest - removing + coming, capacity, coming
end
requests.freighter_total = freighter_total

-- Ask robots for as many freighters as it takes for a request depot to have `total` (within its
-- slot's limit), of quality `grade` (nil: normal; a lost freighter's replacement is its quality).
-- Returns how many were requested.
function requests.match_freighters(entity, total, grade)
  local depot = request_depot(entity)
  if not depot then
    return 0
  end
  total = math.max(0, math.floor(tonumber(total) or 0))
  grade = grade ~= QUALITY and type(grade) == "string" and prototypes.quality[grade] and grade or nil
  local have = freighter_total(entity)
  if total > have then
    return request_up_to(entity, total, grade)
  end
  -- Already as many or more: freighter requests beyond `total` are cancelled. Freighters already
  -- in the depot stay; they are the player's, and taking them away is the player's call.
  requests.set_target(depot, total, grade)
  logistics.trim_freighter_requests(entity)
  return 0
end

-- Lower a depot's freighter requests by `excess`, editing its request proxies' plans in place,
-- rather than replacing them. An open container window keeps showing the requests of the proxy it
-- opened with: replacing the proxy (cancel, then request anew) left the chest slot's ghost hidden
-- until the window was reopened. The last asked go first, as freighters put in by hand count for
-- the last ask: by `depot.freighter_asks` (see note_asks), as the game reads plans back by quality.
-- Plans it has no ask for (a blueprint's, another mod's, a save's from before) then go from the
-- last position back.
local function reduce_freighter_requests(entity, excess)
  local depot = request_depot(entity)
  local proxies = freighter_requests(entity)
  -- Each proxy's plans, read once (each read is a copy), and where each chest stack's are.
  local lists, at, cut = {}, {}, {}
  for index, proxy in ipairs(proxies) do
    lists[index] = proxy.insert_plan
    for _, plan in ipairs(lists[index]) do
      if logistics.is_freighter(item_name(plan.id.name)) then
        for _, position in ipairs(plan.items.in_inventory or {}) do
          at[position.stack] = { proxy = index, plan = plan, position = position }
        end
      end
    end
  end
  local function lower(planned)
    local count = planned.position.count or 1
    local taken = math.min(count, excess)
    if taken > 0 then
      excess = excess - taken
      planned.position.count = count - taken
      cut[planned.proxy] = true
    end
  end
  -- The last asked first; asks whose freighters are all brought or cancelled are forgotten.
  local asks, kept = depot.freighter_asks or {}, {}
  for index = #asks, 1, -1 do
    local ask = asks[index]
    local planned = at[ask.stack]
    local grade = planned and planned.plan.id.quality
    grade = type(grade) == "table" and grade.name or grade
    if planned and (grade ~= QUALITY and grade or nil) == ask.quality then
      lower(planned)
      if (planned.position.count or 1) > 0 then
        table.insert(kept, 1, ask)
      end
    end
  end
  depot.freighter_asks = #kept > 0 and kept or nil
  -- Then any others, from the last position back.
  for index = #lists, 1, -1 do
    local plans = lists[index]
    for plan_index = #plans, 1, -1 do
      local plan = plans[plan_index]
      if logistics.is_freighter(item_name(plan.id.name)) then
        local positions = plan.items.in_inventory or {}
        for position_index = #positions, 1, -1 do
          lower({ proxy = index, position = positions[position_index] })
        end
      end
    end
  end
  -- Write back the proxies changed: without the positions and plans left with none.
  for index, proxy in ipairs(proxies) do
    if cut[index] then
      local plans = lists[index]
      for plan_index = #plans, 1, -1 do
        local plan = plans[plan_index]
        if logistics.is_freighter(item_name(plan.id.name)) then
          local positions = plan.items.in_inventory or {}
          for position_index = #positions, 1, -1 do
            if (positions[position_index].count or 1) <= 0 then
              table.remove(positions, position_index)
            end
          end
          if #positions == 0 then
            table.remove(plans, plan_index)
          else
            plan.items.in_inventory = positions
          end
        end
      end
      if #plans == 0 and #proxy.removal_plan == 0 then
        proxy.destroy()
      else
        proxy.insert_plan = plans
      end
    end
  end
end

-- Keep a request depot's freighter requests to what they are for (`depot.replenishment.target`: the
-- total the depot should end up with), until it has them:
-- * beyond the target (freighters arrived some other way, put in by hand, say): the excess
--   requests are cancelled, so robots never bring more, nor overfill the slot;
-- * short of it with nothing requested to cover it: the shortfall is requested again. Factorio
--   drops an item request a player fills by hand even when they only put in part of it; the
--   target is what remembers the rest;
-- * once the depot has them all: the target is forgotten.
-- Without a target, requests are only kept within the slot's limit. Runs with every dispatch and
-- whenever freighters are put in by hand.
function requests.trim_freighter_requests(entity)
  local depot = request_depot(entity)
  -- Freighters asked of an item depot's own chest, by an item request proxy targeting the depot: a
  -- blueprint ghost's insert plan, a request from a save from before the truck chest, or another
  -- mod's. Inserters unloading the depot could take them before they reach the slot, so they are
  -- asked of its truck chest instead: dropped here, and requested again below as part of its
  -- target, which they become if it has none. Robots taking freighters away from its own chest (a
  -- save from before) stop; those stay in the depot.
  -- Several proxies can target it, and `item_request_proxy` names only the first found (another
  -- item's, say), so it only says whether to look: every one targeting the depot is looked at, and
  -- their freighters are added up before any becomes the target.
  -- A storage depot uses its main inventory for cargo, including plans to insert freighter items.
  if not depot.fluid and depot.role ~= "storage" and entity.item_request_proxy then
    local x, y = entity.position.x, entity.position.y
    local moved = 0
    for _, proxy in
      pairs(entity.surface.find_entities_filtered({
        name = PROXY,
        area = { { x - 0.5, y - 0.5 }, { x + 0.5, y + 0.5 } },
      }))
    do
      -- Not its truck chest's, at the same spot.
      if proxy.proxy_target == entity then
        local changed = false
        local inserts, removals = {}, {}
        for _, plan in pairs(proxy.insert_plan) do
          if logistics.is_freighter(item_name(plan.id.name)) then
            for _, position in pairs(plan.items.in_inventory or {}) do
              moved = moved + (position.count or 1)
            end
            changed = true
          else
            inserts[#inserts + 1] = plan
          end
        end
        for _, plan in pairs(proxy.removal_plan) do
          if logistics.is_freighter(item_name(plan.id.name)) then
            changed = true
          else
            removals[#removals + 1] = plan
          end
        end
        if changed then
          if #inserts == 0 and #removals == 0 then
            proxy.destroy()
          else
            proxy.insert_plan = inserts
            proxy.removal_plan = removals
          end
        end
      end
    end
    if moved > 0 and not requests.target(depot) then
      requests.set_target(depot, freighter_total(entity) + moved)
    end
  end
  if not requests.target(depot) and not truck_chest(entity).item_request_proxy then
    -- No target and no requests: nothing to keep.
    return
  end
  local total, capacity, coming = freighter_total(entity)
  if not requests.target(depot) and coming > 0 then
    -- Freighters requested without a target: Factorio's own request from a blueprint ghost (a
    -- player building over a ghost doesn't pass its tags on), or one set by another mod. What the
    -- depot has and is asking for is what it should end up with.
    requests.set_target(depot, total)
  end
  local target = requests.target(depot)
  local wanted = target and math.min(target, capacity)
  if not wanted then
    return
  end
  if total - coming >= wanted then
    -- All there, without the requests: they are done.
    if coming > 0 then
      logistics.cancel_freighter_requests(entity)
    end
    requests.set_target(depot, nil)
  elseif total > wanted then
    -- More coming than still needed: lower the requests by the excess, in place.
    reduce_freighter_requests(entity, total - wanted)
    awaiting(depot, wanted, wanted)
  elseif total < wanted then
    -- Short, with nothing requested to cover it: ask again for the rest, of the quality it was for.
    request_up_to(entity, wanted, select(2, requests.target(depot)))
  else
    awaiting(depot, total, wanted)
  end
end

return requests
