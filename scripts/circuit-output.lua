-- SPDX-License-Identifier: LGPL-3.0-only
-- What a depot sends on its wires besides the game's own chest or tank reading, through its own
-- connector: a hidden constant combinator (prototypes/circuit-signals.lua) wired to it by script,
-- on the colours the depot sends on (its control behavior's output_networks), and only while a
-- player's wire reaches the depot on that colour. It sends:
-- - request and buffer depots: their request's amount, as jatz-signal-requested, a signal of its
--   own, so it never adds to the stock's item or fluid signal and reads even with none in stock;
-- - request, buffer and storage depots (those with a fleet): the freighters present, in the slot
--   and out on trips, as jatz-signal-freighters, and how many it should have, as
--   jatz-signal-freighters-wanted: the total robots are asked to bring it to or a lost freighter
--   is replaced to, or else the freighters present;
-- - a Fuel depot: its hidden tank's liquid fuel, in whole units, while the chest reads contents;
-- - a liquid request or buffer depot with Use freighter storage ticked: the fluid its parked
--   freighters hold for the tank, in whole units, while the tank sends its contents (unticked, what
--   they still hold drains into the tank but isn't sent); and a liquid depot that
--   sends its whole pipe segment's fluid (the storage tank's other reading) sends its own instead.
-- Provider depots, Mining Drones' mining depot among them, send nothing more and are left alone.
-- Refreshed with the depot's once-a-second check, and when mods change.
local depot_circuit = require("scripts.depot-circuit")

local output = {}

output.name = "jatz-depot-circuit-output"
output.requested = "jatz-signal-requested"
output.present = "jatz-signal-freighters"
output.wanted = "jatz-signal-freighters-wanted"

local COLOURS = { "red", "green" }
local WIRES = { red = defines.wire_connector_id.circuit_red, green = defines.wire_connector_id.circuit_green }
local INT_MAX = 2147483647
local FLEET = { request = true, buffer = true, storage = true }

local function add(filters, counts, kind, name, quality, count)
  count = math.min(INT_MAX, math.floor(count))
  if count <= 0 then
    return
  end
  local signal = { type = kind, name = name, quality = quality or "normal", comparator = "=" }
  filters[#filters + 1] = { value = signal, min = count }
  local key = depot_circuit.key(signal)
  counts[key] = (counts[key] or 0) + count
end

-- What the depot's combinator sends: its filters, and the same as counts by depot_circuit.key.
-- `behavior`: the depot's control behavior, or nil for one never wired (its defaults: a chest reads
-- its contents, a tank sends them).
local function signals(depot, behavior, logistics)
  local filters, counts = {}, {}
  local entity = depot.entity
  local kind = defines.control_behavior.type
  local modes = defines.control_behavior.single_fluid_box.exclusive_mode
  if depot.role == "fuel" then
    -- (Its check has just looked after its tank, logistics.fuel_tank_of.)
    local tank = (not behavior or behavior.type == kind.container and behavior.read_contents) and depot.tank
    for name, amount in pairs(tank and tank.valid and tank.get_fluid_contents() or {}) do
      add(filters, counts, "fluid", name, nil, amount)
    end
  elseif depot.fluid and depot.freighter_storage and depot.reserve and depot.reserve.amount >= 1 then
    if
      not behavior
      or behavior.type == kind.single_fluid_box
        and behavior.circuit_exclusive_mode_of_operation == modes.send_contents
    then
      add(filters, counts, "fluid", depot.reserve.name, nil, depot.reserve.amount)
    end
  end
  local request = (depot.role == "request" or depot.role == "buffer") and depot.request
  if request then
    add(filters, counts, "virtual", output.requested, nil, request.count)
  end
  if FLEET[depot.role] then
    local in_slot, out = logistics.freighter_counts(entity)
    local present = (in_slot or 0) + (out or 0)
    add(filters, counts, "virtual", output.present, nil, present)
    add(filters, counts, "virtual", output.wanted, nil, logistics.freighter_target(depot) or present)
  end
  return filters, counts
end

local function same(a, b)
  for key, count in pairs(a) do
    if b[key] ~= count then
      return false
    end
  end
  for key in pairs(b) do
    if a[key] == nil then
      return false
    end
  end
  return true
end

-- What the depot sends besides its contents, wired or not (as it would once wired), for its panel:
-- a list of { value = SignalFilter, min = count }.
function output.signals(depot, logistics)
  return (signals(depot, depot.entity.get_control_behavior(), logistics))
end

-- Forget the depot's combinator, destroying it: the depot is gone, or replaced by a new entity
-- (scripts/depot-swap.lua, scripts/depot-upgrades.lua, scripts/legacy-depots.lua), whose next
-- check makes it a new one.
function output.remove(depot)
  local combinator = depot.circuit_output
  if combinator and combinator.valid then
    combinator.destroy()
  end
  depot.circuit_output, depot.output_wires = nil, nil
  depot.output_counts, depot.previous_output_counts, depot.output_tick = nil, nil, nil
end

-- Bring the depot's combinator up to date: made once a player's wire reaches the depot, wired to
-- it on the colours it sends on, its signals set; removed once no player's wire does.
function output.refresh(depot, logistics)
  if depot.role == "provider" and not depot.fluid then
    -- Its contents are all it sends, and the game sends those.
    return
  end
  local entity = depot.entity
  -- A depot's control behavior exists once it has been wired: most depots never are.
  local behavior = entity.get_control_behavior()
  if not behavior then
    return
  end
  if depot.fluid and behavior.type == defines.control_behavior.type.single_fluid_box then
    local modes = defines.control_behavior.single_fluid_box.exclusive_mode
    if behavior.circuit_exclusive_mode_of_operation == modes.send_segment_contents then
      behavior.circuit_exclusive_mode_of_operation = modes.send_contents
    end
  end
  if depot.role == "provider" then
    -- Its contents are all it sends, and the game sends those.
    return
  end
  local combinator = depot.circuit_output
  if combinator and not combinator.valid then
    -- Destroyed by another mod: made afresh.
    output.remove(depot)
    combinator = nil
  end
  -- The colours a player's wire reaches the depot on (besides ours) and it sends on.
  local wires = depot.output_wires or {}
  local selection = behavior.output_networks
  local targets, any = {}, false
  for _, colour in ipairs(COLOURS) do
    local connector = entity.get_wire_connector(WIRES[colour], false)
    local ours = wires[colour] and 1 or 0
    if connector and connector.real_connection_count > ours and not (selection and selection[colour] == false) then
      targets[colour], any = connector, true
    end
  end
  if not any then
    if combinator then
      output.remove(depot)
    end
    return
  end
  if not combinator then
    combinator = entity.surface.create_entity({ name = output.name, position = entity.position, force = entity.force })
    if not combinator then
      return
    end
    combinator.destructible = false
    combinator.operable = false
    depot.circuit_output, wires = combinator, {}
  end
  depot.output_wires = wires
  if combinator.force ~= entity.force then
    combinator.force = entity.force
  end
  for _, colour in ipairs(COLOURS) do
    local connector = targets[colour]
    local wire = WIRES[colour]
    if connector and not wires[colour] then
      if combinator.get_wire_connector(wire, true).connect_to(connector, false, defines.wire_origin.script) then
        wires[colour] = game.tick
      end
    elseif not connector and wires[colour] then
      local own = entity.get_wire_connector(wire, false)
      if own then
        combinator.get_wire_connector(wire, true).disconnect_from(own, defines.wire_origin.script)
      end
      wires[colour] = nil
    end
  end
  local filters, counts = signals(depot, behavior, logistics)
  if depot.output_counts and same(depot.output_counts, counts) then
    return
  end
  local control = combinator.get_or_create_control_behavior()
  local section = control.get_section(1) or control.add_section()
  section.filters = filters
  -- A combinator's signals reach the wire at the next circuit update: until then the wire carries
  -- what it sent before (output.sent).
  if depot.output_tick ~= game.tick then
    depot.previous_output_counts = depot.output_counts
  end
  depot.output_counts, depot.output_tick = counts, game.tick
end

-- What the depot's combinator puts on its `colour` wire now, as counts by key, or nil: a wire
-- carries what it sent at the last circuit update, so not on a wire connected this tick, and not
-- what it was given this tick.
function output.sent(depot, colour)
  local since = depot.output_wires and depot.output_wires[colour]
  if not (since and since < game.tick and depot.circuit_output and depot.circuit_output.valid) then
    return nil
  end
  if depot.output_tick == game.tick then
    return depot.previous_output_counts
  end
  return depot.output_counts
end

return output
