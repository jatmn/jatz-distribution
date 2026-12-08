-- SPDX-License-Identifier: LGPL-3.0-only
-- The depot panel's Circuit control section: enable/disable toggle, reading mode radios,
-- condition editor, status light, and extra circuit output signals (scripts/request-gui.lua).
local depot_circuit = require("scripts.depot-circuit")

local circuit_gui = {}

local SECTION = "section_circuit"
local ENABLED = "jatz_circuit_enabled"
local STATUS = "jatz_circuit_status"
local FIRST = "jatz_circuit_first"
local COMPARATOR = "jatz_circuit_comparator"
local SECOND = "jatz_circuit_second"
local CONSTANT = "jatz_circuit_constant"
local FIELDS = {
  [FIRST] = "first_signal",
  [COMPARATOR] = "comparator",
  [SECOND] = "second_signal",
  [CONSTANT] = "constant",
}
-- One radio button per mode: "jatz_circuit_mode_network" and "jatz_circuit_mode_contents".
local MODE = "jatz_circuit_mode_"
local COMPARATORS = depot_circuit.comparators

local logistics, ghost_settings, editor, section_of, edited_depot, FLEET

function circuit_gui.install(helpers)
  logistics = helpers.logistics
  ghost_settings = helpers.ghost_settings
  editor = helpers.editor
  section_of = helpers.section_of
  edited_depot = helpers.edited_depot
  FLEET = logistics.fleet
end

-- The light beside "Enable/disable": green while the condition holds, red while it disables the
-- depot, grey while it has no effect (not ticked, or reading the circuit network with no wire).
function circuit_gui.show_status(inner, entity)
  local section = section_of(inner, SECTION)
  local row = section and section.circuit_row
  local light = row and row[STATUS]
  local circuit = light and logistics.get_circuit(entity)
  if not circuit then
    return
  end
  local state = not circuit.enabled and "off"
    or not (circuit.connected or circuit.mode == depot_circuit.contents) and "not-connected"
    or circuit.fulfilled and "enabled"
    or "disabled"
  light.sprite = state == "enabled" and "utility/status_working"
    or state == "disabled" and "utility/status_not_working"
    or "utility/status_inactive"
  light.tooltip = { "jatz-circuit-status." .. state }
end

-- Show the depot's condition in its editor, as stored (anything unusable was dropped).
function circuit_gui.show_condition(inner, entity)
  local section = section_of(inner, SECTION)
  local row = section and section.condition_row
  local depot_settings = editor(entity)
  local circuit = row and depot_settings.get_circuit(entity)
  if not circuit then
    return
  end
  local condition = circuit.condition
  row[FIRST].elem_value = condition.first_signal
  row[SECOND].elem_value = condition.second_signal
  for index, comparator in ipairs(COMPARATORS) do
    if comparator == condition.comparator then
      row[COMPARATOR].selected_index = index
    end
  end
  row[CONSTANT].text = tostring(condition.constant or 0)
  -- The constant counts only without a second signal, as in the game's own condition editor.
  row[CONSTANT].enabled = condition.second_signal == nil
  section.circuit_row[ENABLED].state = circuit.enabled
  for _, mode in ipairs(depot_circuit.modes) do
    section.circuit_mode_row[MODE .. mode].state = circuit.mode == mode
  end
  circuit_gui.show_status(section, entity)
end

-- What the depot sends on its wires besides its contents (scripts/circuit-output.lua), as signal
-- slots with their amounts, after a caption: our own signals (the requested amount, freighters
-- present and wanted), a liquid depot's parked fluid. Only depots with a fleet have the row
-- (`sends_more`): providers, Mining Drones' mining depot among them, send nothing more. Built again
-- only when the signals change, so a tooltip being read stays.
local function sends_more(entity)
  return FLEET[entity.name]
end

function circuit_gui.show_outputs(inner, entity)
  local section = section_of(inner, SECTION)
  local row = section and section.outputs_row
  local list = row and logistics.circuit_outputs(entity)
  if not list then
    return
  end
  local slots = row.children
  local same = #slots == #list + 1 or (#list == 0 and #slots == 2 and slots[2].type == "label")
  for index, filter in ipairs(list) do
    same = same and slots[index + 1].name == filter.value.type .. "/" .. filter.value.name
  end
  if same then
    for index, filter in ipairs(list) do
      slots[index + 1].number = filter.min
    end
    return
  end
  row.clear()
  row.add({
    type = "label",
    caption = { "jatz-gui.circuit-outputs" },
    tooltip = { "jatz-gui.circuit-outputs-tooltip" },
  })
  if #list == 0 then
    row.add({ type = "label", caption = { "jatz-gui.circuit-outputs-none" } })
  end
  for _, filter in ipairs(list) do
    local value = filter.value
    local virtual = value.type == "virtual"
    local prototype = (virtual and prototypes.virtual_signal or prototypes[value.type])[value.name]
    row.add({
      type = "sprite-button",
      name = value.type .. "/" .. value.name,
      style = "transparent_slot",
      sprite = (virtual and "virtual-signal" or value.type) .. "/" .. value.name,
      number = filter.min,
      tooltip = { "jatz-gui.circuit-output-tooltip", prototype.localised_name },
    })
  end
end

-- The enable/disable circuit condition of every delivery depot.
function circuit_gui.add(section, entity)
  local row = section.add({ type = "flow", name = "circuit_row", direction = "horizontal" })
  row.style.vertical_align = "center"
  row.add({
    type = "checkbox",
    name = ENABLED,
    state = false,
    caption = { "jatz-gui.circuit-enabled" },
    tooltip = { "jatz-gui.circuit-enabled-tooltip" },
  })
  local built = entity.type ~= "entity-ghost"
  if built then
    row.add({ type = "sprite", name = STATUS, style = "status_image" })
  end
  local modes = section.add({ type = "flow", name = "circuit_mode_row", direction = "horizontal" })
  for _, mode in ipairs(depot_circuit.modes) do
    modes.add({
      type = "radiobutton",
      name = MODE .. mode,
      state = mode == depot_circuit.network,
      caption = { "jatz-gui.circuit-mode-" .. mode },
      tooltip = { "jatz-gui.circuit-mode-" .. mode .. "-tooltip" },
    })
  end
  local condition = section.add({ type = "flow", name = "condition_row", direction = "horizontal" })
  condition.style.vertical_align = "center"
  condition.add({
    type = "choose-elem-button",
    name = FIRST,
    elem_type = "signal",
    tooltip = { "jatz-gui.circuit-first-tooltip" },
  })
  local comparators = condition.add({
    type = "drop-down",
    name = COMPARATOR,
    items = COMPARATORS,
    selected_index = 1,
    tooltip = { "jatz-gui.circuit-comparator-tooltip" },
  })
  comparators.style.width = 56
  condition.add({
    type = "choose-elem-button",
    name = SECOND,
    elem_type = "signal",
    tooltip = { "jatz-gui.circuit-second-tooltip" },
  })
  local constant = condition.add({
    type = "textfield",
    name = CONSTANT,
    text = "0",
    numeric = true,
    allow_decimal = false,
    allow_negative = true,
    lose_focus_on_confirm = true,
    tooltip = { "jatz-gui.circuit-constant-tooltip" },
  })
  constant.style.width = 80
  circuit_gui.show_condition(section, entity)
  if built and sends_more(entity) then
    local outputs = section.add({ type = "flow", name = "outputs_row", direction = "horizontal" })
    outputs.style.vertical_align = "center"
    circuit_gui.show_outputs(section, entity)
  end
end

-- Save just the changed field on a ghost so independent edits from other players survive.
local function apply_condition(entity, element, text)
  local row = element.parent
  local depot_settings = editor(entity)
  local circuit = depot_settings.get_circuit(entity)
  if not circuit then
    return
  end
  local typing = element.name == CONSTANT
  local constant = tonumber(typing and text or row[CONSTANT].text)
  local ghost = entity.type == "entity-ghost"
  if ghost and typing and constant == nil then
    return
  end
  local condition = {
    first_signal = row[FIRST].elem_value,
    comparator = COMPARATORS[row[COMPARATOR].selected_index],
    second_signal = row[SECOND].elem_value,
    constant = constant or 0,
  }
  if ghost then
    local field = FIELDS[element.name]
    circuit.condition[field] = condition[field]
    condition = circuit.condition
  end
  depot_settings.set_circuit(entity, circuit.enabled, condition)
  if typing then
    circuit_gui.show_status(row.parent, entity)
  else
    circuit_gui.show_condition(row.parent, entity)
  end
end

function circuit_gui.valid(inner, entity)
  local circuit = inner[SECTION]
  return circuit ~= nil
    and circuit.circuit_row ~= nil
    and circuit.circuit_mode_row ~= nil
    and circuit.condition_row ~= nil
    and (not sends_more(entity) or circuit.outputs_row ~= nil)
end

function circuit_gui.on_elem_changed(event)
  local name = event.element.name
  if name ~= FIRST and name ~= SECOND then
    return false
  end
  local entity = edited_depot(game.get_player(event.player_index))
  if entity then
    apply_condition(entity, event.element)
  end
  return true
end

function circuit_gui.on_text_changed(event)
  if event.element.name ~= CONSTANT then
    return false
  end
  local entity = edited_depot(game.get_player(event.player_index))
  if entity then
    -- Not written back while typing ("-" alone is on its way to a number).
    apply_condition(entity, event.element, event.text)
  end
  return true
end

function circuit_gui.on_confirmed(event)
  if event.element.name ~= CONSTANT then
    return false
  end
  local entity = edited_depot(game.get_player(event.player_index))
  if entity and entity.type == "entity-ghost" then
    local condition = ghost_settings.get_circuit(entity).condition
    event.element.text = tostring(condition.constant or 0)
  end
  return true
end

function circuit_gui.on_checked_state_changed(event)
  local mode = event.element.name:match("^" .. MODE .. "(%a+)$")
  if mode then
    local entity = edited_depot(game.get_player(event.player_index))
    local circuit = entity and editor(entity).get_circuit(entity)
    if circuit then
      editor(entity).set_circuit(entity, circuit.enabled, nil, mode)
      circuit_gui.show_condition(event.element.parent.parent, entity)
    end
    return true
  end
  if event.element.name == ENABLED then
    local entity = edited_depot(game.get_player(event.player_index))
    if entity then
      editor(entity).set_circuit(entity, event.element.state, nil)
      circuit_gui.show_status(event.element.parent.parent, entity)
    end
    return true
  end
  return false
end

function circuit_gui.on_selection_state_changed(event)
  if event.element.name ~= COMPARATOR then
    return false
  end
  local entity = edited_depot(game.get_player(event.player_index))
  if entity then
    apply_condition(entity, event.element)
  end
  return true
end

return circuit_gui
