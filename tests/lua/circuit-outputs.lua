-- SPDX-License-Identifier: LGPL-3.0-only
-- What depots send on their wires besides their contents (scripts/circuit-output.lua): the
-- requested amount and the freighter signals, a Fuel depot's liquid fuel, a liquid depot's parked
-- fluid and own tank, all through the depot's own connector, and left out of what a condition
-- reading the network sees. Run by tests/lua/logistics.lua, which hands it its helpers (`h`): that
-- file is at the size CI downloads.
local harness = require("tests.lua.harness")
local check, entity, tank, stack = harness.check, harness.entity, harness.tank, harness.stack
local answer, trips_from, supplied = harness.answer, harness.trips_from, harness.supplied
local script_inventory = harness.script_inventory

local RED, GREEN = 1, 2
local SEGMENT, CONTENTS, NONE = 2, 1, 0

return function(h)
  local reset, setup, liquids, wire, fuel_depot = h.reset, h.setup, h.liquids, h.wire, h.fuel_depot

  local function surface()
    return (harness.state())
  end

  -- What the depot's combinator sends, as counts by "type:name" ("type:name:quality" for another
  -- quality), and the combinator; nil if it has none.
  local function sent(target)
    local combinator = storage.depots[target.unit_number].circuit_output
    if not (combinator and combinator.valid) then
      return nil
    end
    local found = {}
    for _, filter in ipairs(combinator.section.filters or {}) do
      local value = filter.value
      local name = value.type .. ":" .. value.name
      found[value.quality == "normal" and name or name .. ":" .. value.quality] = filter.min
    end
    return found, combinator
  end

  local function count(found)
    local total = 0
    for _ in pairs(found) do
      total = total + 1
    end
    return total
  end

  -- A storage tank's control behavior in `mode`, wired red (and green if `green`).
  local function wire_tank(target, mode, green)
    local network = {
      get_signal = function()
        return 0
      end,
    }
    target.get_circuit_network = function(connector)
      return (connector == RED or green) and network or nil
    end
    local behavior = { type = 7, circuit_exclusive_mode_of_operation = mode, output_networks = {} }
    target.get_control_behavior = function()
      return behavior
    end
    return behavior
  end

  do -- A request depot sends its requested amount and its freighters on the wires it has.
    local logistics = reset()
    local request = setup(logistics)
    logistics.on_tick()
    check("a depot never wired gets no circuit output", #surface().outputs == 0)
    request.chest.contents.a = 4
    wire(request, { ["item:a"] = 4 })
    game.tick = 60
    logistics.on_tick()
    local found, combinator = sent(request)
    check("wired, it gets one", found and #surface().outputs == 1)
    check(
      "on the depot's own connector, by script, on the red wire it has only",
      combinator.wired[RED] == request.get_wire_connector(RED) and not combinator.wired[GREEN]
    )
    check("and nothing to see or select", combinator.position.x == request.position.x)
    check(
      "the request of 10 a, as its own signal, with the 5 freighters it has and wants",
      found["virtual:jatz-signal-requested"] == 10
        and found["virtual:jatz-signal-freighters"] == 5
        and found["virtual:jatz-signal-freighters-wanted"] == 5
    )
    check("never the item: the 4 a it holds aren't added to", found["item:a"] == nil and count(found) == 3)
    answer(logistics, 1, "route")
    game.tick = 120
    logistics.on_tick()
    found = sent(request)
    check(
      "a freighter out on a trip is still present",
      #trips_from(request) == 1
        and logistics.freighter_counts(request) == 4
        and found["virtual:jatz-signal-freighters"] == 5
    )
    logistics.set_request(request, nil)
    game.tick = 180
    logistics.on_tick()
    check("without a request, no requested amount", sent(request)["virtual:jatz-signal-requested"] == nil)
    logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = request.unit_number })
    check("it goes with its depot", not combinator.valid)
  end

  do -- Freighters wanted: what a lost freighter is replaced to, while robots bring it.
    local logistics = reset()
    local request = supplied(logistics, 2)
    local trucks = script_inventory(4)
    storage.depots[request.unit_number].chest.get_inventory = function()
      return trucks
    end
    wire(request, {})
    logistics.on_tick()
    answer(logistics, 1, "route")
    local trip = trips_from(request)[1]
    logistics.on_object_destroyed({ type = defines.target_type.entity, useful_id = trip.drone.unit_number })
    game.tick = 60
    logistics.on_tick()
    local found = sent(request)
    check(
      "1 present, 2 wanted",
      found["virtual:jatz-signal-freighters"] == 1 and found["virtual:jatz-signal-freighters-wanted"] == 2
    )
  end

  do -- A storage depot's freighters are its slot's: freighter items in its chest are cargo.
    local logistics = reset()
    local depot = entity("jatz-storage-depot", 0.5, 0.5, { ["jatz-quinityn-freighter"] = 7 })
    logistics.add(depot)
    assert(logistics.put_freighters(depot, stack("jatz-quinityn-freighter", 2)) == 2)
    wire(depot, { ["item:jatz-quinityn-freighter"] = 7 })
    -- (Marked for deconstruction, it sends no freighter out to collect.)
    depot.marked = true
    logistics.on_tick()
    local found = sent(depot)
    check(
      "2 present and wanted, no request",
      found["virtual:jatz-signal-freighters"] == 2
        and found["virtual:jatz-signal-freighters-wanted"] == 2
        and count(found) == 2
    )
  end

  do -- An item provider depot sends only its contents, which the game sends.
    local logistics = reset()
    local _, provider = setup(logistics)
    wire(provider, { ["item:a"] = 20 })
    logistics.on_tick()
    check("no combinator for it", sent(provider) == nil and #surface().outputs == 0)
  end

  do -- Only the colours the depot sends on, and only while a player's wire is there.
    local logistics = reset()
    local request = setup(logistics)
    wire(request, {}, {})
    request.get_control_behavior().output_networks = { red = false, green = true }
    logistics.on_tick()
    local _, combinator = sent(request)
    check("sending on green only: wired green only", combinator.wired[GREEN] and not combinator.wired[RED])
    request.get_control_behavior().output_networks = { red = true, green = true }
    game.tick = 60
    logistics.on_tick()
    check("both: both", combinator.wired[GREEN] and combinator.wired[RED])
    -- Another mod destroys the combinator, and with it its wires; the player's red one stays.
    combinator.destroy()
    request.get_wire_connector(GREEN).player = 0
    check("its destroyed combinator's wire isn't taken for the player's", logistics.get_circuit(request).connected)
    request.get_wire_connector(GREEN).player = nil
    logistics.on_tick()
    _, combinator = sent(request)
    check("its next check makes a new one", combinator and combinator.wired[GREEN] and combinator.wired[RED])
    -- The player takes the red wire away: the network stays, through the combinator's.
    request.get_wire_connector(RED).player = 0
    check("with the green one left, the depot is still wired", logistics.get_circuit(request).connected)
    request.get_wire_connector(GREEN).player = 0
    check("the combinator's own wires alone are no wire to it", not logistics.get_circuit(request).connected)
    game.tick = 120
    logistics.on_tick()
    check("and with no player's wire left, the combinator goes", not combinator.valid and sent(request) == nil)
  end

  do -- A condition reading the network leaves out what the depot's combinator sent, once it is on
    -- the wire: a combinator's signals reach it at the next circuit update.
    local logistics = reset()
    local request = setup(logistics)
    local present = { type = "virtual", name = "jatz-signal-freighters" }
    -- Its own 5 and 2 from another depot.
    wire(request, { ["jatz-signal-freighters"] = 7 })
    assert(logistics.set_circuit(request, true, { first_signal = present, comparator = ">", constant = 5 }))
    logistics.on_tick()
    check("wired this tick, the wire doesn't carry its 5 yet", logistics.get_circuit(request).fulfilled)
    game.tick = 1
    check("a tick later the 5 are its own: 2 > 5 doesn't hold", not logistics.get_circuit(request).fulfilled)
    logistics.take_freighters(request, nil, nil, script_inventory(10))
    game.tick = 60
    logistics.on_tick()
    check(
      "all taken out this tick, the wire still carries the 5 it sent before",
      sent(request)["virtual:jatz-signal-freighters"] == nil and not logistics.get_circuit(request).fulfilled
    )
    game.tick = 61
    check("and a tick later none: 7 > 5 holds", logistics.get_circuit(request).fulfilled)
  end

  do -- A Fuel depot sends its liquid fuel, in whole units, while it reads its contents.
    local logistics = reset()
    local fuel = fuel_depot(logistics, 0.5, 0.5, { { "coal", 20 } }, "petroleum-gas", 50.7)
    wire(fuel, { ["item:coal"] = 20 })
    logistics.on_tick()
    local found = sent(fuel)
    check(
      "50 petroleum gas, beside the 20 coal the game sends",
      found["fluid:petroleum-gas"] == 50 and count(found) == 1
    )
    fuel.get_control_behavior().read_contents = false
    game.tick = 60
    logistics.on_tick()
    check("none while it doesn't read its contents", count(sent(fuel)) == 0)
  end

  do -- A liquid depot sends its own tank, never its pipe segment, and its parked fluid with it.
    local logistics = reset()
    local request = liquids(logistics, 800, 3)
    local behavior = wire_tank(request, SEGMENT)
    local depot = storage.depots[request.unit_number]
    -- Full: the parked fluid stays in the freighters.
    request.held.name, request.held.amount = "water", 25000
    depot.freighter_storage = true
    depot.reserve = { name = "water", amount = 750.6, temperature = 15 }
    logistics.on_tick()
    check(
      "sending its pipe segment, it sends its own tank instead",
      behavior.circuit_exclusive_mode_of_operation == CONTENTS
    )
    local found = sent(request)
    check(
      "the 750 its parked freighters hold, the 800 requested, its 3 freighters",
      found["fluid:water"] == 750
        and found["virtual:jatz-signal-requested"] == 800
        and found["virtual:jatz-signal-freighters"] == 3
        and count(found) == 4
    )
    behavior.circuit_exclusive_mode_of_operation = NONE
    game.tick = 60
    logistics.on_tick()
    check("sending nothing, no parked fluid either", sent(request)["fluid:water"] == nil)
    behavior.circuit_exclusive_mode_of_operation = CONTENTS
    assert(logistics.set_freighter_storage(request, false))
    game.tick = 120
    logistics.on_tick()
    check(
      "with Use freighter storage unticked, its parked fluid isn't sent, though they still hold it",
      sent(request)["fluid:water"] == nil and depot.reserve.amount == 750.6
    )
    local provider = tank("jatz-liquid-provider-depot", 30.5, 0.5, "water", 1000)
    logistics.add(provider)
    behavior = wire_tank(provider, SEGMENT)
    logistics.add_all()
    check(
      "after an update, a liquid provider reads its own tank",
      behavior.circuit_exclusive_mode_of_operation == CONTENTS and sent(provider) == nil
    )
  end

  do -- A depot replaced by a new entity, or cloned, makes its own combinator.
    local logistics = reset()
    local request = setup(logistics)
    wire(request, {})
    logistics.on_tick()
    local _, combinator = sent(request)
    local swapped = entity("jatz-buffer-depot", 0.5, 0.5)
    wire(swapped, {})
    logistics.replaced(request.unit_number, swapped)
    check("replaced, its old combinator goes", not combinator.valid)
    game.tick = 60
    logistics.on_tick()
    local _, made = sent(swapped)
    check("and the new one gets one", made and made.valid and made.wired[RED] == swapped.get_wire_connector(RED))
    local clone = entity("jatz-depot-circuit-output", 40.5, 0.5)
    function clone.destroy()
      clone.valid = false
    end
    logistics.on_cloned(made, clone)
    check("a cloned combinator is removed", not clone.valid and made.valid)
  end
end
