-- SPDX-License-Identifier: LGPL-3.0-only
-- Deterministic stateful property-test fuzzer and implicit-invariant verifier.
-- Exercises randomized interleavings of the historical runtime bug classes (ledger conservation,
-- callbacks/races, reroutes, road cuts, circuit minimums, quality matching, liquid freighter
-- storage, storage trash collection, fuel depletion, deconstruction, depot replacement, and
-- mid-flight configuration changes) and asserts conservation + structural invariants at every step.
-- luacheck: globals prototypes storage game defines settings script rendering
local h = require("tests.lua.harness")
local quality = require("scripts.quality")
local check, assert_invariants, reset, entity, tank, stack =
  h.check, h.assert_invariants, h.reset, h.entity, h.tank, h.stack
local script_inventory, answer, arrive = h.script_inventory, h.answer, h.arrive

local FREIGHTER = "jatz-quinityn-freighter"

-- Deterministic LCG so every seed reproduces identically on Lua 5.2.
local function new_rng(seed)
  local state = seed % 2147483647
  if state == 0 then
    state = 1
  end
  local r = {}
  function r.next()
    state = (state * 48271) % 2147483647
    return state
  end
  function r.int(lo, hi)
    return lo + (r.next() % (hi - lo + 1))
  end
  function r.pick(list)
    return list[r.int(1, #list)]
  end
  function r.chance(num, den)
    return r.int(1, den) <= num
  end
  return r
end

local function make_chest(slots)
  local inv = script_inventory(slots or 8)
  function inv.get_contents()
    local counts, out = {}, {}
    for i = 1, #inv do
      local s = inv[i]
      if s.valid_for_read then
        local g = s.quality and s.quality.name or "normal"
        local k = s.name .. "\0" .. g
        if not counts[k] then
          counts[k] = { name = s.name, quality = g, count = 0 }
          out[#out + 1] = counts[k]
        end
        counts[k].count = counts[k].count + s.count
      end
    end
    return out
  end
  function inv.remove(spec)
    local left, taken = spec.count or 0, 0
    local want_grade = spec.quality
    if type(want_grade) == "table" then
      want_grade = want_grade.name
    end
    want_grade = want_grade or "normal"
    for i = 1, #inv do
      local s = inv[i]
      if left <= 0 then
        break
      end
      local s_grade = s.quality and (type(s.quality) == "table" and s.quality.name or s.quality) or "normal"
      if s.valid_for_read and s.name == spec.name and s_grade == want_grade then
        local take = math.min(left, s.count)
        left, taken = left - take, taken + take
        if take >= s.count then
          s.clear()
        else
          s.count = s.count - take
        end
      end
    end
    return taken
  end
  return inv
end

local function count_inv_item(inv, item)
  if not (inv and inv.valid) then
    return 0
  end
  local total = 0
  for i = 1, #inv do
    local s = inv[i]
    if s.valid_for_read and s.name == item then
      total = total + s.count
    end
  end
  return total
end

local function count_inv_all_items(inv, items_set)
  if not (inv and inv.valid) then
    return 0
  end
  local total = 0
  for i = 1, #inv do
    local s = inv[i]
    if s.valid_for_read and items_set[s.name] then
      total = total + s.count
    end
  end
  return total
end

local function count_spilled(surface, items_set)
  local total = 0
  for _, drop in ipairs(surface.spilled) do
    if items_set[drop.name] then
      total = total + drop.count
    end
  end
  return total
end

local function live_trip_ids()
  local ids = {}
  for id in pairs(storage.trips or {}) do
    ids[#ids + 1] = id
  end
  table.sort(ids)
  return ids
end

local function pending_search_ids()
  local ids = {}
  for id in pairs(storage.searches or {}) do
    ids[#ids + 1] = id
  end
  table.sort(ids)
  return ids
end

local function attach_chest(ent, slots)
  local inv = make_chest(slots)
  ent.get_inventory = function()
    return inv
  end
  return inv
end

-- Property 1: Stateful multi-depot item delivery fuzzer.
-- Verifies lifecycle + ledger bijections, exact item conservation, exact freighter conservation,
-- deconstruction non-dispatch, and request-limit bounds across randomized event interleavings.
do
  local ITEMS = { "a", "b" }
  local ITEM_SET = { a = true, b = true }
  local FREIGHTER_SET = { [FREIGHTER] = true }

  for seed = 1, 5 do
    local r = new_rng(1000 + seed * 97)
    local logistics = reset()
    local surface = h.state()
    h.SETTINGS["jatz-freighter-fuel-per-tile"] = 0
    local depots, chests, total_items, total_freighters, lost_freighters = {}, {}, 0, 0, 0

    local function spawn_depot(name, x, slots)
      local d = entity(name, x, 0.5)
      local inv = attach_chest(d, slots or 10)
      logistics.add(d)
      depots[#depots + 1] = d
      chests[d.unit_number] = inv
      local rec = storage.depots[d.unit_number]
      if rec and rec.chest then
        attach_chest(rec.chest, 4)
      end
      return d, inv
    end

    local providers = {}
    for i = 1, 3 do
      local p, inv = spawn_depot("jatz-provider-depot", i * 12 + 0.5, 10)
      local init_a, init_b = r.int(20, 120), r.int(0, 80)
      if init_a > 0 then
        total_items = total_items + inv.insert({ name = "a", count = init_a })
      end
      if init_b > 0 then
        total_items = total_items + inv.insert({ name = "b", count = init_b })
      end
      if i == 1 then
        assert(
          logistics.set_circuit(
            p,
            true,
            { first_signal = { type = "item", name = "a" }, comparator = ">", constant = 30 },
            "contents"
          )
        )
      end
      providers[#providers + 1] = p
    end

    local buffers = {}
    for i = 1, 2 do
      local b, inv = spawn_depot("jatz-buffer-depot", 50 + i * 12 + 0.5, 10)
      assert(logistics.set_priority(b, r.int(1, 10)))
      assert(logistics.set_request(b, r.pick(ITEMS), r.int(20, 120)))
      local n = r.int(2, 4)
      total_freighters = total_freighters + logistics.put_freighters(b, stack(FREIGHTER, n))
      local init_a = r.int(0, 30)
      if init_a > 0 then
        total_items = total_items + inv.insert({ name = "a", count = init_a })
      end
      buffers[#buffers + 1] = b
    end

    local requesters = {}
    for i = 1, 3 do
      local req = spawn_depot("jatz-request-depot", 80 + i * 12 + 0.5, 10)
      assert(logistics.set_request(req, r.pick(ITEMS), r.int(30, 150)))
      local n = r.int(2, 5)
      total_freighters = total_freighters + logistics.put_freighters(req, stack(FREIGHTER, n))
      requesters[#requesters + 1] = req
    end

    local function assert_conservation(tag)
      local items_now, freighters_now = 0, lost_freighters + (surface.deaths or 0)
      for _, d in ipairs(depots) do
        local inv = chests[d.unit_number]
        if d.valid and storage.depots[d.unit_number] then
          items_now = items_now + count_inv_all_items(inv, ITEM_SET)
          freighters_now = freighters_now + count_inv_item(inv, FREIGHTER)
          local rec = storage.depots[d.unit_number]
          if rec.trucks and rec.trucks.valid then
            freighters_now = freighters_now + count_inv_item(rec.trucks, FREIGHTER)
          end
          if rec.chest and rec.chest.valid then
            freighters_now = freighters_now
              + count_inv_item(rec.chest.get_inventory(defines.inventory.chest), FREIGHTER)
          end
        end
      end
      for _, trip in pairs(storage.trips) do
        items_now = items_now + count_inv_all_items(trip.cargo, ITEM_SET)
        freighters_now = freighters_now + count_inv_item(trip.truck, FREIGHTER)
      end
      items_now = items_now + count_spilled(surface, ITEM_SET)
      freighters_now = freighters_now + count_spilled(surface, FREIGHTER_SET)
      check(tag .. ": item conservation (" .. items_now .. " == " .. total_items .. ")", items_now == total_items)
      check(
        tag .. ": freighter conservation (" .. freighters_now .. " == " .. total_freighters .. ")",
        freighters_now == total_freighters
      )
    end

    for step = 1, 160 do
      game.tick = game.tick + r.int(1, 30)
      local action = r.int(1, 12)
      if action <= 3 then
        if r.chance(1, 2) then
          logistics.on_tick()
        else
          logistics.on_tick_share(game.tick)
        end
      elseif action <= 5 then
        local ids = pending_search_ids()
        if #ids > 0 then
          local sid = r.pick(ids)
          local mode = r.int(1, 6)
          if mode <= 4 then
            answer(logistics, sid, "route")
          elseif mode == 5 then
            answer(logistics, sid, nil)
          else
            logistics.on_script_path_request_finished({ id = sid, try_again_later = true })
          end
        end
      elseif action <= 7 then
        local ids = live_trip_ids()
        if #ids > 0 then
          local trip = storage.trips[r.pick(ids)]
          if trip and trip.drone.valid then
            if r.chance(1, 8) then
              trip.drone.stickers = { { valid = true, name = "fire-sticker" } }
            elseif trip.drone.stickers then
              trip.drone.stickers = nil
            end
            if r.chance(1, 7) then
              arrive(logistics, trip, defines.behavior_result.fail)
              if storage.failed_trips then
                logistics.failed_commands()
              end
            else
              arrive(logistics, trip)
            end
          end
        end
      elseif action == 8 then
        -- Stock churn at a provider or request depot (simulating inserters).
        local p = r.pick(providers)
        if p.valid and storage.depots[p.unit_number] then
          local inv = chests[p.unit_number]
          local item = r.pick(ITEMS)
          if r.chance(1, 2) then
            total_items = total_items + inv.insert({ name = item, count = r.int(5, 40) })
          else
            local taken = inv.remove({ name = item, count = r.int(1, 25) })
            total_items = total_items - taken
          end
        end
      elseif action == 9 then
        -- Mutate a request depot's configuration.
        local req = r.pick(requesters)
        if req.valid and storage.depots[req.unit_number] then
          local sub = r.int(1, 5)
          if sub == 1 then
            local item = r.pick(ITEMS)
            local asked = r.int(10, 5000)
            assert(logistics.set_request(req, item, asked))
            local got = logistics.get_request(req)
            check(
              "seed " .. seed .. " step " .. step .. ": request capped at chest limit",
              got and got.count <= logistics.item_request_limit(req, item)
            )
          elseif sub == 2 then
            logistics.set_from_buffers(req, r.chance(1, 2))
          elseif sub == 3 then
            logistics.set_full_loads(req, r.chance(1, 2))
          elseif sub == 4 then
            logistics.set_minimum_load(req, r.chance(1, 2) and r.int(10, 80) or 0)
          else
            local mark = r.chance(1, 2)
            req.to_be_deconstructed = function()
              return mark
            end
          end
        end
      elseif action == 10 then
        -- Road change or circuit toggle.
        if r.chance(1, 2) then
          logistics.on_roads_changed(1, r.chance(1, 2), r.chance(1, 2))
        else
          local p = providers[1]
          if p.valid and storage.depots[p.unit_number] then
            assert(
              logistics.set_circuit(
                p,
                r.chance(2, 3),
                { first_signal = { type = "item", name = "a" }, comparator = ">", constant = r.int(10, 60) },
                "contents"
              )
            )
          end
        end
      elseif action == 11 then
        -- Mid-flight freighter destruction or configuration change.
        if r.chance(1, 2) then
          local ids = live_trip_ids()
          if #ids > 0 then
            local tid = r.pick(ids)
            local trip = storage.trips[tid]
            if trip and trip.drone.valid then
              -- Spilled cargo when destroyed? Destroyed freighters lose their cargo and the truck itself.
              total_items = total_items - count_inv_all_items(trip.cargo, ITEM_SET)
              lost_freighters = lost_freighters + count_inv_item(trip.truck, FREIGHTER)
              trip.drone.destroy()
              logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = tid })
            end
          end
        else
          logistics.add_all()
        end
      else
        -- Swap a buffer <-> request depot in place (historical bug #108 / depot-swap).
        local b = buffers[1]
        if b.valid and storage.depots[b.unit_number] then
          local new_name = b.name == "jatz-buffer-depot" and "jatz-request-depot" or "jatz-buffer-depot"
          local replacement = entity(new_name, b.position.x, b.position.y)
          local old_inv = chests[b.unit_number]
          replacement.get_inventory = function()
            return old_inv
          end
          local old_id = b.unit_number
          logistics.replaced(old_id, replacement)
          chests[replacement.unit_number] = old_inv
          chests[old_id] = nil
          b.valid = false
          buffers[1] = replacement
          for idx, d in ipairs(depots) do
            if d == b then
              depots[idx] = replacement
            end
          end
        end
      end
      assert_invariants("prop1 seed " .. seed .. " step " .. step)
      if step % 10 == 0 then
        assert_conservation("prop1 seed " .. seed .. " step " .. step)
      end
    end
    assert_conservation("prop1 seed " .. seed .. " final")
  end
end

-- Property 2: Stateful quality multi-grade fuzzer.
do
  local GRADES = { "normal", "uncommon", "rare", "epic", "legendary" }
  local COMPARATORS = { "=", "≠", ">", "<", "≥", "≤", "any" }
  local ITEM_SET = { a = true }

  for seed = 1, 4 do
    local r = new_rng(2000 + seed * 131)
    local saved_qualities = prototypes.quality
    prototypes.quality = {
      normal = { name = "normal", level = 0, order = "a", default_multiplier = 1 },
      uncommon = { name = "uncommon", level = 1, order = "b", default_multiplier = 1.3 },
      rare = { name = "rare", level = 2, order = "c", default_multiplier = 1.6 },
      epic = { name = "epic", level = 3, order = "d", default_multiplier = 1.9 },
      legendary = { name = "legendary", level = 5, order = "e", default_multiplier = 2.5 },
    }
    local logistics = reset()
    local surface = h.state()
    h.SETTINGS["jatz-freighter-fuel-per-tile"] = 0

    local total_items = 0
    local provs, reqs, chests = {}, {}, {}
    for i = 1, 2 do
      local p = entity("jatz-provider-depot", i * 15 + 0.5, 0.5)
      local inv = attach_chest(p, 12)
      for _, g in ipairs(GRADES) do
        local c = r.int(0, 40)
        if c > 0 then
          total_items = total_items + inv.insert({ name = "a", count = c, quality = g })
        end
      end
      logistics.add(p)
      provs[#provs + 1], chests[p.unit_number] = p, inv
    end
    for i = 1, 2 do
      local req = entity("jatz-request-depot", 50 + i * 15 + 0.5, 0.5)
      local inv = attach_chest(req, 6)
      logistics.add(req)
      attach_chest(storage.depots[req.unit_number].chest, 4)
      local comp = r.pick(COMPARATORS)
      local g = nil
      if comp ~= "any" then
        g = r.pick(GRADES)
      end
      assert(logistics.set_request(req, "a", r.int(20, 120), g, comp))
      assert(logistics.put_freighters(req, stack(FREIGHTER, 3)) == 3)
      reqs[#reqs + 1], chests[req.unit_number] = req, inv
    end

    local checked_stacks = 0
    for step = 1, 100 do
      game.tick = game.tick + r.int(1, 25)
      local action = r.int(1, 5)
      if action == 1 then
        logistics.on_tick()
      elseif action == 2 then
        local ids = pending_search_ids()
        if #ids > 0 then
          answer(logistics, r.pick(ids), r.chance(4, 5) and "route" or nil)
        end
      elseif action == 3 then
        local ids = live_trip_ids()
        if #ids > 0 then
          local trip = storage.trips[r.pick(ids)]
          if trip and trip.drone.valid then
            local was_outbound = trip.state == "to-provider"
            local depot = storage.depots[trip.request]
            local req_before = depot and depot.request
            arrive(logistics, trip)
            -- If it just loaded at provider under an active request, every loaded stack must match.
            if was_outbound and trip.state == "to-request" and req_before and trip.cargo and trip.cargo.valid then
              for slot_i = 1, #trip.cargo do
                local s = trip.cargo[slot_i]
                if s.valid_for_read and s.name == "a" then
                  local loaded_grade = s.quality and s.quality.name or "normal"
                  checked_stacks = checked_stacks + 1
                  check(
                    "prop2 seed " .. seed .. " step " .. step .. ": loaded quality matches request",
                    quality.takes(req_before, loaded_grade)
                  )
                end
              end
            end
          end
        end
      elseif action == 4 then
        local req = r.pick(reqs)
        local comp = r.pick(COMPARATORS)
        local g = nil
        if comp ~= "any" then
          g = r.pick(GRADES)
        end
        assert(logistics.set_request(req, "a", r.int(15, 120), g, comp))
      else
        if r.chance(1, 3) then
          logistics.add_all()
        else
          local p = r.pick(provs)
          local inv = chests[p.unit_number]
          total_items = total_items + inv.insert({ name = "a", count = r.int(5, 25), quality = r.pick(GRADES) })
        end
      end
      assert_invariants("prop2 seed " .. seed .. " step " .. step)
      if step % 10 == 0 then
        local now = count_spilled(surface, ITEM_SET)
        for _, inv in pairs(chests) do
          now = now + count_inv_all_items(inv, ITEM_SET)
        end
        for _, trip in pairs(storage.trips) do
          now = now + count_inv_all_items(trip.cargo, ITEM_SET)
        end
        check("prop2 seed " .. seed .. " step " .. step .. ": quality item conservation", now == total_items)
      end
    end
    check("prop2 seed " .. seed .. ": loaded quality stacks were verified", checked_stacks > 0)
    prototypes.quality = saved_qualities
  end
end

-- Property 3: Stateful liquid & freighter-storage fuzzer (historical bugs #74, #83, #168).
do
  local FREIGHTER_SET = { [FREIGHTER] = true }
  for seed = 1, 4 do
    local r = new_rng(3000 + seed * 149)
    local logistics = reset()
    local surface = h.state()
    h.SETTINGS["jatz-freighter-fuel-per-tile"] = 0

    local p = tank("jatz-liquid-provider-depot", 10.5, 0.5, "water", 15000)
    -- Pre-fill the 25,000-unit tank near full and give the fleet 40 freighters (30,000 fluid
    -- capacity > tank capacity) so freighter-storage overflow actively exercises depot.reserve.
    local req = tank("jatz-liquid-request-depot", 0.5, 0.5, "water", 24000)
    logistics.add(p)
    logistics.add(req)
    attach_chest(storage.depots[req.unit_number].chest, 4)
    local total_freighters = logistics.put_freighters(req, stack(FREIGHTER, 40))
    assert(total_freighters == 40)
    assert(logistics.set_freighter_storage(req, true))
    assert(logistics.set_request(req, "water", 28000))
    local total_fluid = 15000 + 24000
    local tank_cap = math.floor(req.get_fluid_capacity(1))
    local saw_reserve, saw_reserve_drain = false, false

    for step = 1, 100 do
      game.tick = game.tick + r.int(1, 25)
      local action = r.int(1, 5)
      if action == 1 then
        local dep_before = storage.depots[req.unit_number]
        local reserve_before = dep_before.reserve and dep_before.reserve.amount or 0
        logistics.on_tick()
        local reserve_after = dep_before.reserve and dep_before.reserve.amount or 0
        if reserve_before > 0 and reserve_after < reserve_before then
          saw_reserve_drain = true
        end
      elseif action == 2 then
        local ids = pending_search_ids()
        if #ids > 0 then
          answer(logistics, r.pick(ids), "route")
        end
      elseif action == 3 then
        local ids = live_trip_ids()
        if #ids > 0 then
          local trip = storage.trips[r.pick(ids)]
          if trip and trip.drone.valid then
            arrive(logistics, trip)
          end
        end
      elseif action == 4 then
        local use_storage = r.chance(3, 4)
        logistics.set_freighter_storage(req, use_storage)
        logistics.set_full_loads(req, r.chance(1, 2))
        local expected_limit = use_storage and math.max(tank_cap, total_freighters * 750) or tank_cap
        local got = logistics.get_request(req)
        check(
          "prop3 seed " .. seed .. " step " .. step .. ": liquid request <= expected limit",
          got.count <= expected_limit
        )
      else
        -- Consume from the request tank when reserve holds overflow so reserve drainage is
        -- exercised, or top up the provider while it still has headroom for returning freighters.
        local dep_cur = storage.depots[req.unit_number]
        local has_reserve = dep_cur.reserve and dep_cur.reserve.amount > 0
        if has_reserve and (not saw_reserve_drain or r.chance(1, 2)) then
          local drained = req.remove_fluid(1, r.int(200, 1000))
          total_fluid = total_fluid - (drained and drained.amount or 0)
        elseif p.get_fluid_count("water") < 12000 then
          local add = r.int(200, 2000)
          local inserted = p.insert_fluid({ name = "water", amount = add, temperature = 15 })
          total_fluid = total_fluid + inserted
        end
      end
      assert_invariants("prop3 seed " .. seed .. " step " .. step)
      local dep_now = storage.depots[req.unit_number]
      if dep_now.reserve and dep_now.reserve.amount > 0 then
        saw_reserve = true
      end
      if step % 10 == 0 then
        local now = p.get_fluid_count("water")
          + req.get_fluid_count("water")
          + (dep_now.reserve and dep_now.reserve.amount or 0)
        local trucks_now = count_spilled(surface, FREIGHTER_SET)
        if dep_now.trucks and dep_now.trucks.valid then
          trucks_now = trucks_now + count_inv_item(dep_now.trucks, FREIGHTER)
        end
        if dep_now.chest and dep_now.chest.valid then
          trucks_now = trucks_now + count_inv_item(dep_now.chest.get_inventory(defines.inventory.chest), FREIGHTER)
        end
        for _, trip in pairs(storage.trips) do
          if trip.fluid then
            now = now + trip.fluid.amount
          end
          trucks_now = trucks_now + count_inv_item(trip.truck, FREIGHTER)
        end
        check("prop3 seed " .. seed .. " step " .. step .. ": fluid conservation", math.abs(now - total_fluid) < 1e-6)
        check("prop3 seed " .. seed .. " step " .. step .. ": freighter conservation", trucks_now == total_freighters)
      end
    end
    check("prop3 seed " .. seed .. ": freighter storage reserve was exercised", saw_reserve)
    check("prop3 seed " .. seed .. ": freighter storage reserve drained into tank", saw_reserve_drain)
  end
end

-- Property 4: Storage depot trash collection & logistic filter enforcement (#140, #141, #147, #163).
do
  local ITEMS = { "a", "b" }
  local ITEM_SET = { a = true, b = true }
  for seed = 1, 3 do
    local r = new_rng(4000 + seed * 173)
    local logistics = reset()
    local surface = h.state()
    h.SETTINGS["jatz-freighter-fuel-per-tile"] = 0

    local req = entity("jatz-request-depot", 0.5, 0.5)
    local req_inv = attach_chest(req, 8)
    local stor = entity("jatz-storage-depot", 15.5, 0.5)
    local stor_inv = attach_chest(stor, 4)
    logistics.add(req)
    logistics.add(stor)
    attach_chest(storage.depots[req.unit_number].chest, 4)
    attach_chest(storage.depots[stor.unit_number].chest, 4)
    -- Request an unrelated item so both 'a' and 'b' are eligible trash; only the storage
    -- filter ({ name = "b" }) keeps 'a' out of the storage depot.
    assert(logistics.set_request(req, "coal", 50))
    assert(logistics.set_trash_unrequested(req, true))
    assert(logistics.set_storage_filters(stor, { { name = "b" } }))
    assert(logistics.put_freighters(stor, stack(FREIGHTER, 3)) == 3)
    local total_items = req_inv.insert({ name = "b", count = 80 }) + req_inv.insert({ name = "a", count = 20 })

    for step = 1, 80 do
      game.tick = game.tick + r.int(1, 25)
      local action = r.int(1, 4)
      if action == 1 then
        logistics.on_tick()
      elseif action == 2 then
        local ids = pending_search_ids()
        if #ids > 0 then
          answer(logistics, r.pick(ids), "route")
        end
      elseif action == 3 then
        local ids = live_trip_ids()
        if #ids > 0 then
          local trip = storage.trips[r.pick(ids)]
          if trip and trip.drone.valid then
            arrive(logistics, trip)
          end
        end
      else
        local item = r.pick(ITEMS)
        total_items = total_items + req_inv.insert({ name = item, count = r.int(5, 25) })
      end
      assert_invariants("prop4 seed " .. seed .. " step " .. step)
      check(
        "prop4 seed " .. seed .. " step " .. step .. ": filtered storage never collects unpermitted 'a'",
        count_inv_item(stor_inv, "a") == 0
      )
    end
    check("prop4 seed " .. seed .. ": filtered storage collected permitted 'b'", count_inv_item(stor_inv, "b") > 0)
    local now = count_inv_all_items(req_inv, ITEM_SET)
      + count_inv_all_items(stor_inv, ITEM_SET)
      + count_spilled(surface, ITEM_SET)
    for _, trip in pairs(storage.trips) do
      now = now + count_inv_all_items(trip.cargo, ITEM_SET)
    end
    check("prop4 seed " .. seed .. ": trash collection item conservation", now == total_items)
  end
end

-- Property 5: Fuel depletion, low-fuel departure, and dry-crawl invariants (#57).
do
  for seed = 1, 3 do
    local r = new_rng(5000 + seed * 191)
    local logistics = reset()
    local surface = h.state()
    h.SETTINGS["jatz-freighter-fuel-capacity"] = 10
    h.SETTINGS["jatz-freighter-fuel-per-tile"] = 100

    local req = entity("jatz-request-depot", 0.5, 0.5)
    local prov = entity("jatz-provider-depot", 30.5, 0.5)
    local fuel = entity("jatz-fuel-depot", 15.5, 0.5)
    attach_chest(req, 8)
    local prov_inv = attach_chest(prov, 8)
    local fuel_inv = attach_chest(fuel, 8)
    prov_inv.insert({ name = "a", count = 400 })
    fuel_inv.insert({ name = "coal", count = 50 })
    logistics.add(req)
    logistics.add(prov)
    logistics.add(fuel)
    attach_chest(storage.depots[req.unit_number].chest, 4)
    assert(logistics.set_request(req, "a", 200))
    local total_freighters = logistics.put_freighters(req, stack(FREIGHTER, 4))
    logistics.set_freighter_fuel(req, r.int(0, 5) * 1000000)

    for step = 1, 100 do
      game.tick = game.tick + r.int(5, 30)
      local action = r.int(1, 5)
      if action == 1 then
        logistics.on_tick()
      elseif action == 2 then
        local ids = pending_search_ids()
        if #ids > 0 then
          answer(logistics, r.pick(ids), r.chance(4, 5) and "route" or nil)
        end
      elseif action == 3 then
        local ids = live_trip_ids()
        if #ids > 0 then
          local trip = storage.trips[r.pick(ids)]
          if trip and trip.drone.valid then
            -- Simulate movement so burn() deducts real distance.
            trip.drone.position = { x = trip.drone.position.x + r.int(1, 12), y = trip.drone.position.y }
            arrive(logistics, trip)
          end
        end
      elseif action == 4 then
        h.SETTINGS["jatz-freighter-fuel-per-tile"] = r.chance(4, 5) and 100 or 0
      else
        if r.chance(1, 2) then
          fuel_inv.insert({ name = "coal", count = 10 })
        else
          fuel_inv.remove({ name = "coal", count = 5 })
        end
      end
      assert_invariants("prop5 seed " .. seed .. " step " .. step)
      for _, trip in pairs(storage.trips) do
        check("prop5 seed " .. seed .. " step " .. step .. ": fuel energy non-negative", (trip.energy or 0) >= 0)
      end
    end
    local rec = storage.depots[req.unit_number]
    local trucks_now = count_inv_item(rec.trucks, FREIGHTER) + count_spilled(surface, { [FREIGHTER] = true })
    for _, trip in pairs(storage.trips) do
      trucks_now = trucks_now + count_inv_item(trip.truck, FREIGHTER)
    end
    check("prop5 seed " .. seed .. ": fuel fuzzer freighter conservation", trucks_now == total_freighters)
  end
end

-- Property 6: Circuit minimum enforcement (#67) across exact-cutoff and randomized cases.
do
  local r = new_rng(6001)
  local cases = {
    { stock = 100, min = 100 }, -- starts on exact cutoff: 0 trips admitted
    { stock = 200, min = 100 }, -- one 100-item promise lands on exact cutoff: 2nd trip rejected
  }
  for _ = 1, 20 do
    local stock_n = r.int(20, 300)
    cases[#cases + 1] = { stock = stock_n, min = r.int(10, stock_n) }
  end
  for case, cfg in ipairs(cases) do
    local logistics = reset()
    h.SETTINGS["jatz-freighter-fuel-per-tile"] = 0
    local stock_n, min_n = cfg.stock, cfg.min
    local prov = entity("jatz-provider-depot", 20.5, 0.5)
    local prov_inv = attach_chest(prov, 12)
    prov_inv.insert({ name = "a", count = stock_n })
    logistics.add(prov)
    assert(
      logistics.set_circuit(
        prov,
        true,
        { first_signal = { type = "item", name = "a" }, comparator = ">", constant = min_n },
        "contents"
      )
    )
    local req = entity("jatz-request-depot", 0.5, 0.5)
    attach_chest(req, 12)
    logistics.add(req)
    attach_chest(storage.depots[req.unit_number].chest, 4)
    local fleet_size = 8
    assert(logistics.set_request(req, "a", 500))
    assert(logistics.put_freighters(req, stack(FREIGHTER, fleet_size)) == fleet_size)

    for sec = 0, 8 do
      game.tick = sec * 60
      logistics.on_tick()
      for _, sid in ipairs(pending_search_ids()) do
        answer(logistics, sid, "route")
      end
    end
    -- Dispatch must continue while stock minus promises stays strictly above min_n, then stop
    -- with spare freighters still parked once promises bring remaining stock <= min_n.
    local promised = 0
    local trips = {}
    for _, trip in pairs(storage.trips) do
      trips[#trips + 1] = trip
      promised = promised + (trip.planned or 0)
    end
    table.sort(trips, function(x, y)
      return (x.queued or 0) < (y.queued or 0)
    end)
    if stock_n > min_n then
      local before_last = #trips > 0 and (promised - (trips[#trips].planned or 0)) or 0
      check(
        "prop6 case " .. case .. ": dispatched until promises crossed minimum and then stopped",
        #trips > 0 and #trips < fleet_size and stock_n - before_last > min_n and stock_n - promised <= min_n
      )
    else
      check("prop6 case " .. case .. ": no freighter admitted when stock <= minimum", #trips == 0)
    end
  end
end

-- Property 7: Candidate heap extraction strictly matches reference total-order sort (#147, #149).
do
  local r = new_rng(7001)
  local ROLES = { "jatz-provider-depot", "jatz-buffer-depot", "jatz-storage-depot" }
  for case = 1, 25 do
    local logistics = reset()
    h.SETTINGS["jatz-freighter-fuel-per-tile"] = 0
    local req = entity("jatz-request-depot", 0.5, 0.5)
    attach_chest(req, 8)
    logistics.add(req)
    attach_chest(storage.depots[req.unit_number].chest, 4)
    local prefer_buffers = r.chance(1, 2)
    logistics.set_from_buffers(req, prefer_buffers)
    assert(logistics.set_request(req, "a", 100))
    assert(logistics.put_freighters(req, stack(FREIGHTER, 1)) == 1)

    local expected = {}
    local count = r.int(3, 12)
    for _ = 1, count do
      local kind = r.pick(ROLES)
      local x = r.int(5, 80) + 0.5
      local y = r.int(-30, 30) + 0.5
      local d = entity(kind, x, y)
      local inv = attach_chest(d, 4)
      inv.insert({ name = "a", count = 50 })
      logistics.add(d)
      local prio = r.int(1, 10)
      assert(logistics.set_priority(d, prio))
      local role = storage.depots[d.unit_number].role
      local tier = role == "storage" and -10 or ((role == "buffer") == prefer_buffers and 0 or 10)
      local dx, dy = x - 0.5, (y + 2) - 2.5
      expected[#expected + 1] = {
        id = d.unit_number,
        rank = tier + 10 - prio,
        dist = math.sqrt(dx * dx + dy * dy),
      }
    end
    table.sort(expected, function(a, b)
      if a.rank ~= b.rank then
        return a.rank < b.rank
      end
      if a.dist ~= b.dist then
        return a.dist < b.dist
      end
      return a.id < b.id
    end)

    logistics.on_tick()
    local sid = pending_search_ids()[1]
    local search = sid and storage.searches[sid]
    check("prop7 case " .. case .. ": search started", search ~= nil)
    local got = { search.candidates[1].id }
    while true do
      local nxt = logistics.candidate(search.rest)
      if not nxt then
        break
      end
      got[#got + 1] = nxt.id
    end
    local matches = #got == #expected
    for i = 1, #expected do
      if got[i] ~= expected[i].id then
        matches = false
        break
      end
    end
    check("prop7 case " .. case .. ": heap extraction matches reference total order", matches)
  end
end

-- Property 8: Adversarial chaos fuzzer — mid-flight depot destruction, stale path callbacks,
-- request clearing, buffer-priority-pull cycles, and provider/request replacement races.
do
  local ITEM_SET = { a = true, b = true }
  local FREIGHTER_SET = { [FREIGHTER] = true }
  for seed = 1, 5 do
    local r = new_rng(8000 + seed * 211)
    local logistics = reset()
    local surface = h.state()
    h.SETTINGS["jatz-freighter-fuel-per-tile"] = 0
    h.STARTUP["jatz-buffer-priority-pull"] = { value = true }

    local total_items, total_freighters = 0, 0
    local depots, chests, search_history, seen_searches = {}, {}, {}, {}
    local stale_replays = 0

    local function add_depot(kind, x)
      local d = entity(kind, x, 0.5)
      local inv = attach_chest(d, 8)
      logistics.add(d)
      depots[#depots + 1] = d
      chests[d.unit_number] = inv
      local rec = storage.depots[d.unit_number]
      if rec and rec.chest then
        attach_chest(rec.chest, 4)
      end
      return d, inv
    end

    for i = 1, 3 do
      local _, inv = add_depot("jatz-provider-depot", i * 10 + 0.5)
      total_items = total_items + inv.insert({ name = "a", count = r.int(30, 100) })
    end
    for i = 1, 2 do
      local b, inv = add_depot("jatz-buffer-depot", 40 + i * 10 + 0.5)
      assert(logistics.set_priority(b, r.int(1, 10)))
      assert(logistics.set_request(b, "a", r.int(30, 100)))
      total_freighters = total_freighters + logistics.put_freighters(b, stack(FREIGHTER, 3))
      total_items = total_items + inv.insert({ name = "a", count = r.int(0, 30) })
    end
    for i = 1, 2 do
      local req = add_depot("jatz-request-depot", 70 + i * 10 + 0.5)
      assert(logistics.set_request(req, "a", r.int(40, 120)))
      assert(logistics.set_from_buffers(req, true))
      total_freighters = total_freighters + logistics.put_freighters(req, stack(FREIGHTER, 3))
    end

    for step = 1, 120 do
      game.tick = game.tick + r.int(1, 25)
      local action = r.int(1, 9)
      if action <= 2 then
        logistics.on_tick()
        for _, sid in ipairs(pending_search_ids()) do
          if not seen_searches[sid] then
            seen_searches[sid] = true
            search_history[#search_history + 1] = sid
          end
        end
      elseif action == 3 then
        -- Answer either a live search or replay a stale historical search id directly into the handler.
        local stale = {}
        for _, sid in ipairs(search_history) do
          if not storage.searches[sid] then
            stale[#stale + 1] = sid
          end
        end
        if #stale > 0 and r.chance(1, 3) then
          local stale_id = r.pick(stale)
          local fake_path = r.chance(1, 2)
              and { { position = { x = 0.5, y = 0.5 } }, { position = { x = 10.5, y = 0.5 } } }
            or nil
          logistics.on_script_path_request_finished({ id = stale_id, path = fake_path })
          stale_replays = stale_replays + 1
        else
          local ids = pending_search_ids()
          if #ids > 0 then
            answer(logistics, r.pick(ids), r.chance(3, 4) and "route" or nil)
          end
        end
      elseif action == 4 then
        local ids = live_trip_ids()
        if #ids > 0 then
          local trip = storage.trips[r.pick(ids)]
          if trip and trip.drone.valid then
            arrive(logistics, trip)
          end
        end
      elseif action == 5 then
        -- Clear or change a request mid-flight.
        local d = r.pick(depots)
        if
          d.valid
          and storage.depots[d.unit_number]
          and (d.name == "jatz-request-depot" or d.name == "jatz-buffer-depot")
        then
          if r.chance(1, 2) then
            assert(logistics.set_request(d, nil))
          else
            assert(logistics.set_request(d, "a", r.int(10, 150)))
          end
        end
      elseif action == 6 then
        -- Mutate buffer priorities mid-flight.
        for _, d in ipairs(depots) do
          if d.valid and d.name == "jatz-buffer-depot" and storage.depots[d.unit_number] then
            assert(logistics.set_priority(d, r.int(1, 10)))
          end
        end
      elseif action == 7 then
        -- Destroy a depot mid-flight (releasing its freighters and redirecting trips), then respawn a fresh one.
        local alive = {}
        for _, d in ipairs(depots) do
          if d.valid and storage.depots[d.unit_number] then
            alive[#alive + 1] = d
          end
        end
        if #alive > 2 then
          local victim = r.pick(alive)
          local vid = victim.unit_number
          local inv = chests[vid]
          -- Chest contents go with the chest. Parked freighters drop and active ones die.
          total_items = total_items - count_inv_all_items(inv, ITEM_SET)
          logistics.on_depot_destroyed({ entity = victim })
          victim.valid = false
          logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = vid })
        end
      elseif action == 8 then
        logistics.on_roads_changed(1, r.chance(1, 2), true)
      else
        logistics.add_all()
      end
      assert_invariants("prop8 seed " .. seed .. " step " .. step)
      if step % 15 == 0 then
        local items_now, trucks_now =
          count_spilled(surface, ITEM_SET), count_spilled(surface, FREIGHTER_SET) + (surface.deaths or 0)
        for _, d in ipairs(depots) do
          if d.valid and storage.depots[d.unit_number] then
            local inv = chests[d.unit_number]
            local rec = storage.depots[d.unit_number]
            items_now = items_now + count_inv_all_items(inv, ITEM_SET)
            trucks_now = trucks_now + count_inv_item(inv, FREIGHTER)
            if rec.trucks and rec.trucks.valid then
              trucks_now = trucks_now + count_inv_item(rec.trucks, FREIGHTER)
            end
            if rec.chest and rec.chest.valid then
              trucks_now = trucks_now + count_inv_item(rec.chest.get_inventory(defines.inventory.chest), FREIGHTER)
            end
          end
        end
        for _, trip in pairs(storage.trips) do
          items_now = items_now + count_inv_all_items(trip.cargo, ITEM_SET)
          trucks_now = trucks_now + count_inv_item(trip.truck, FREIGHTER)
        end
        check(
          "prop8 seed "
            .. seed
            .. " step "
            .. step
            .. ": chaos item conservation ("
            .. items_now
            .. " == "
            .. total_items
            .. ")",
          items_now == total_items
        )
        check(
          "prop8 seed "
            .. seed
            .. " step "
            .. step
            .. ": chaos freighter conservation ("
            .. trucks_now
            .. " == "
            .. total_freighters
            .. ")",
          trucks_now == total_freighters
        )
      end
    end
    check("prop8 seed " .. seed .. ": stale path callbacks were replayed", stale_replays > 0)
  end
  h.STARTUP["jatz-buffer-priority-pull"] = { value = false }
end

-- Property 9: Commutativity of destroying both endpoints {provider, request} while cargo is
-- in flight (TO_REQUEST): destroying P then R must end the trip, spill cargo, and leave no
-- dangling storage.coming[R], matching the symmetric R-then-P destruction order.
do
  for _, order in ipairs({ "R-then-P", "P-then-R" }) do
    local logistics = reset()
    local surface = h.state()
    h.SETTINGS["jatz-freighter-fuel-per-tile"] = 0
    local req = entity("jatz-request-depot", 0.5, 0.5)
    local prov = entity("jatz-provider-depot", 20.5, 0.5)
    attach_chest(req, 8)
    local prov_inv = attach_chest(prov, 8)
    prov_inv.insert({ name = "a", count = 50 })
    logistics.add(req)
    logistics.add(prov)
    attach_chest(storage.depots[req.unit_number].chest, 4)
    assert(logistics.set_request(req, "a", 50))
    assert(logistics.put_freighters(req, stack(FREIGHTER, 1)) == 1)

    logistics.on_tick()
    answer(logistics, pending_search_ids()[1], "route")
    local trip = storage.trips[live_trip_ids()[1]]
    arrive(logistics, trip) -- loads 50 'a', now TO_REQUEST
    check("prop9 " .. order .. ": setup loaded TO_REQUEST", trip.state == "to-request")

    local first, second = req, prov
    if order == "P-then-R" then
      first, second = prov, req
    end
    logistics.on_depot_destroyed({ entity = first })
    first.valid = false
    logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = first.unit_number })
    logistics.on_depot_destroyed({ entity = second })
    second.valid = false
    logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = second.unit_number })

    check("prop9 " .. order .. ": no live trips remain after both endpoints removed", next(storage.trips) == nil)
    check(
      "prop9 " .. order .. ": no dangling coming ledger for removed request",
      storage.coming[req.unit_number] == nil
    )
    check("prop9 " .. order .. ": cargo conserved via spill", count_spilled(surface, { a = true }) == 50)
    check(
      "prop9 " .. order .. ": one freighter destroyed, none refunded",
      surface.deaths == 1 and count_spilled(surface, { [FREIGHTER] = true }) == 0
    )
  end
end

print("all property invariant checks passed")
