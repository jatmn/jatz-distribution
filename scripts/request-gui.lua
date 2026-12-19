-- SPDX-License-Identifier: LGPL-3.0-only
-- The depot panel: attached to the right of a depot's window, grouped into labeled sections in a
-- consistent order across every depot type (omitting any section with no controls for that type):
-- 1. What this depot handles (Request: item/fluid, amount, status light, optional Quality row and
--    "Request from buffer depots"; or Fuel: liquid fuel, amount, flush).
-- 2. Pickup & load rules ("Minimum items per load", "Full loads only", "Trash unrequested", or
--    liquid "Use freighter storage" and its stored-amount line).
-- 3. Network & priority (the priority slider and "Logistic robots can use it").
-- 4. Freighters & fuel (the freighter slot, out/in counts, storage status light, fuel line).
-- 5. Circuit control ("Enable/disable", mode radios, condition editor, and extra output signals).
-- Liquid depots attach beside their storage tank window (a pipe window in Factorio 2.1). That
-- window does not show the character inventory a chest does, so a liquid depot also shows the
-- player's inventory on its left. Changes apply as they are made. Factorio shows the panel only
-- with these depots' windows.
--
-- The freighter slot works like an inventory slot: click with freighters in hand to put them in
-- (right-click: one), click with an empty hand to take them all (right-click: half), and
-- shift-click to move them to your inventory. It holds 100, counting freighters out on trips.
-- With a freighter ghost in the cursor (remote view, or no freighters in hand), clicking asks
-- construction robots to bring freighters instead (right-click: one more). In remote view, where
-- items can't be moved by hand, a click with an empty cursor cancels those requests, and a
-- right-click has robots take the slot's freighters away (again: cancel that). Pipette (Q) over
-- the slot picks up a freighter, or its ghost, as over any inventory slot.
--
-- With the Quality mod (scripts/quality.lua), an item request also has a quality, on its own row under
-- the item and amount: "Quality", a drop-down of how qualities compare ("=", "≠", ">", "<", "≥", "≤",
-- as the game's logistic requests have, or "Any quality"), then the quality compared with, so it
-- reads "Quality ≥ rare". Kept apart from the amount, so a comparator never reads as comparing it.
-- Without it the panel is as it was.
--
-- Every panel ends with the depot's circuit condition, like a logistic chest's: "Enable/disable",
-- what the condition reads (the circuit network without the depot's own contents, or its own
-- contents) and the condition (a signal compared with another signal or a constant), with a light
-- saying whether the depot is enabled now.
local roads = require("scripts.road-tiles")
local logistics = require("scripts.logistics")
local ghost_settings = require("scripts.blueprints").ghost
local blueprint_settings = require("scripts.depot-settings")
local robot_access = require("scripts.robot-access")
local collection = require("scripts.storage-depot")
local quality = require("scripts.quality")
local circuit_gui = require("scripts.depot-gui-circuit")
local fleet_gui = require("scripts.depot-gui-fleet")
-- The road network monitor's panel gets the GUI events first (scripts/road-monitor-gui.lua).
local monitor_gui = require("scripts.road-monitor-gui")
-- And the freighter bonuses beside the game's Bonuses window (scripts/bonus-gui.lua).
local bonus_gui = require("scripts.bonus-gui")
-- And the freighter network window, which the shortcut bar opens (scripts/network-gui.lua).
local network_gui = require("scripts.network-gui")

local request_gui = {}

local FRAME = "jatz_request_frame"
local LAYOUT = 1
local SECTION_REQUEST = "section_request"
local SECTION_FUEL = "section_fuel"
local SECTION_RULES = "section_rules"
local SECTION_NETWORK = "section_network"
local SECTION_FREIGHTERS = "section_freighters"
local SECTION_CIRCUIT = "section_circuit"
local ITEM = "jatz_request_item"
local COUNT = "jatz_request_count"
local QUALITY_COMPARATOR = "jatz_request_quality_comparator"
local QUALITY_LEVEL = "jatz_request_quality"
local STATUS = "jatz_request_status"
local FROM_BUFFERS = "jatz_request_from_buffers"
local FULL_LOADS = "jatz_request_full_loads"
local MINIMUM_LOAD_SLIDER = "jatz_request_minimum_load_slider"
local MINIMUM_LOAD_COUNT = "jatz_request_minimum_load_count"
local TRASH_UNREQUESTED = "jatz_trash_unrequested"
local FREIGHTER_STORAGE = "jatz_request_freighter_storage"
local PRIORITY = "jatz_depot_priority"
local PRIORITY_VALUE = "jatz_depot_priority_value"
local ROBOT_ACCESS = "jatz_depot_robot_access"
local GHOST_FREIGHTERS = "jatz_ghost_freighters"
local STORAGE_FILTER = "jatz_storage_filter_"
-- The depots with a request, freighters and status: request and buffer depots, item and liquid.
local REQUESTING = logistics.requesting
local FLEET = logistics.fleet
-- Liquid depots: storage tanks, whose window is a storage tank window, requesting fluids.
local LIQUID = logistics.liquid
-- Every depot's role (provider, request, buffer or fuel): all have this panel, provider depots
-- with only the priority slider, the Fuel depot with its liquid fuel.
local ROLES = logistics.depots
local PANELLED_NAMES = {}
for name in pairs(ROLES) do
  PANELLED_NAMES[#PANELLED_NAMES + 1] = name
end
table.sort(PANELLED_NAMES)
-- What the chooser offers: no hidden items or fluids, and no blueprint parameters. Fluids have no
-- "is-parameter" filter (FluidPrototypeFilter); parameter fluids are in the "parameters" subgroup.
local ITEM_FILTERS = { { filter = "hidden", invert = true }, { filter = "is-parameter", invert = true, mode = "and" } }
local FLUID_FILTERS = {
  { filter = "hidden", invert = true },
  { filter = "subgroup", subgroup = "parameters", invert = true, mode = "and" },
}

local function frame_of(player)
  return player.gui.relative[FRAME]
end

local function depot_name(entity)
  return entity.type == "entity-ghost" and entity.ghost_name or entity.name
end

local function editor(entity)
  return entity.type == "entity-ghost" and ghost_settings or logistics
end

local function section_of(inner, name)
  return inner and (inner[name] or inner) or nil
end

local function add_section(inner, name, caption)
  local header = inner.add({
    type = "frame",
    name = name .. "_header",
    style = #inner.children == 0 and "subheader_frame" or "repeated_subheader_frame",
    direction = "horizontal",
  })
  header.style.horizontally_stretchable = true
  header.add({ type = "label", style = "subheader_caption_label", caption = caption })
  local body = inner.add({ type = "flow", name = name, direction = "vertical" })
  body.style.padding = { 8, 12 }
  body.style.vertical_spacing = 4
  return body
end

local function status_caption(entity)
  local status = logistics.get_status(entity) or "none"
  if
    ROLES[entity.name] == "storage" and (status == "searching" or status == "delivering" or status == "unreachable")
  then
    status = "storage-" .. status
  end
  if roads.enabled then
    if status == "no-trucks" and logistics.freighter_counts(entity) > 0 then
      return { "jatz-request-status.wrong-fleet" }
    end
    if status == "no-road" and entity.surface.platform then
      return { "jatz-request-status.no-magnetic-road" }
    end
  end
  local magnetic = logistics.freighter_for(entity) == roads.truss
  return {
    "jatz-request-status." .. status,
    magnetic and "[item=" .. roads.truss .. "]" or "[item=" .. logistics.freighter .. "]",
    magnetic and "[item=" .. roads.magnetic .. "]" or "[item=jatz-road]",
  }
end

-- The status light beside the request: the game's own status indicators, answering "can I get
-- this item?". Hovering it shows the status in words.
-- * green: stocked, or on its way (a freighter out, or finding the depot to fetch from by road);
-- * yellow: the item is there, but something is in the way (no road route right now, no
--   freighters, loading zone not on road, the depot full or its tank holding another fluid, a
--   freighter couldn't be sent, waiting for a full load);
-- * red: no depot it fetches from has the item (no provider, nor any buffer for a request depot),
--   or its freighters need fuel and no Fuel depot is connected by road;
--   or its circuit condition switched it off;
-- * grey: nothing requested.
local LIGHTS = {
  -- Switched off by its circuit condition, as the game shows an entity disabled by the circuit
  -- network.
  disabled = "utility/status_not_working",
  satisfied = "utility/status_working",
  delivering = "utility/status_working",
  searching = "utility/status_working",
  unreachable = "utility/status_yellow",
  ["no-trucks"] = "utility/status_yellow",
  ["no-road"] = "utility/status_yellow",
  full = "utility/status_yellow",
  ["no-freighter"] = "utility/status_yellow",
  ["other-fluid"] = "utility/status_yellow",
  ["no-fuel"] = "utility/status_yellow",
  ["full-load"] = "utility/status_yellow",
  ["minimum-load"] = "utility/status_yellow",
  ["least-fluid"] = "utility/status_yellow",
  ["no-provider"] = "utility/status_not_working",
  ["no-trash"] = "utility/status_inactive",
  ["no-fuel-depot"] = "utility/status_not_working",
  none = "utility/status_inactive",
}
request_gui.lights = LIGHTS

local function show_status(light, entity)
  local status = logistics.get_status(entity) or "none"
  light.sprite = LIGHTS[status] or "utility/status_inactive"
  light.tooltip = status_caption(entity)
end

request_gui.freighter_caption = fleet_gui.freighter_caption

-- Settings can be edited on either form. Inventory actions require a built depot.
local function edited_depot(player, requesting)
  local entity = storage.request_gui and storage.request_gui[player.index]
  return entity and entity.valid and (not requesting or REQUESTING[depot_name(entity)]) and entity or nil
end

local function opened_depot(player, requesting)
  local entity = edited_depot(player, requesting)
  return entity and entity.type ~= "entity-ghost" and entity or nil
end

-- Freighters a player carries: in their inventory and in their cursor. Moving them between the
-- two changes nothing; putting some into a depot (from either) makes it smaller.
local function carried(player)
  local pockets = player.get_main_inventory()
  local cursor = player.cursor_stack
  local held = cursor and cursor.valid_for_read and logistics.is_freighter(cursor.name) and cursor.count or 0
  local count = pockets and logistics.count_freighters(pockets) or 0
  if pockets and roads.enabled then
    count = count + logistics.count_freighters(pockets, roads.truss)
  end
  return count + held, pockets
end

-- Count a player's freighters before they can move any: when they open a request depot or point
-- at one.
local function count_pockets(player)
  if player then
    storage.pocket_freighters = storage.pocket_freighters or {}
    storage.pocket_freighters[player.index] = carried(player)
  end
end

-- True while this mod is moving freighters into the slot itself. That drop in what the player
-- carries is already accounted for. The inventory-changed handler below must not also treat it as
-- freighters just put into the depot's chest: `take_in_freighters` would then pull that many out
-- of the truck chest (robot deliveries still waiting) into the slot, or hand them back.
local accounting_carried = false

local function account_carried(player, move)
  accounting_carried = true
  local ok, err = pcall(move)
  accounting_carried = false
  count_pockets(player)
  if not ok then
    error(err, 0)
  end
end

-- How long after the last key a request amount being typed is left as typed.
local TYPING_TICKS = 120

circuit_gui.install({
  logistics = logistics,
  ghost_settings = ghost_settings,
  quality = quality,
  editor = editor,
  section_of = section_of,
  edited_depot = edited_depot,
  depot_name = depot_name,
  typing_ticks = TYPING_TICKS,
})

fleet_gui.install({
  logistics = logistics,
  ghost_settings = ghost_settings,
  quality = quality,
  STATUS = STATUS,
  frame_of = frame_of,
  section_of = section_of,
  show_status = show_status,
  edited_depot = edited_depot,
  opened_depot = opened_depot,
  account_carried = account_carried,
  typing_ticks = TYPING_TICKS,
})

-- The request amount as the depot asks for it: an amount above what it can hold shows as what it
-- can, and a liquid depot's follows its limit (logistics.fit_request). Not while a player is
-- typing (`tags.typed_at`, the tick of the last key; `now` shows it at once): rewriting the field
-- under their cursor would make the next key add to the shown amount, not to what they typed.
local function show_request_count(field, entity, now)
  local request = editor(entity).get_request(entity)
  local typed_at = field.tags and field.tags.typed_at
  if not request or (not now and typed_at and game.tick - typed_at < TYPING_TICKS) then
    return
  end
  local text = field.text
  if (tonumber(text) or 0) ~= request.count or text:find("^0%d") then
    field.text = tostring(request.count)
  end
  field.tags = {}
end

-- The item or fluid the depot asks for. Written whenever the panel is refreshed, as the amount
-- and the quality row are: another player, Copy and Paste settings or a mod can change it while
-- the window stays open (#94 refreshed the quality row and left this chooser).
local function show_request_item(row, entity)
  local button = row and row[ITEM]
  if not button then
    return
  end
  local request = editor(entity).get_request(entity)
  local item = request and request.item or nil
  if button.elem_value ~= item then
    button.elem_value = item
  end
end

-- A saved minimum takes precedence over the full-load preference, including on pasted depots.
local function minimum_load_enabled(count, full_loads)
  return count > 0 or not full_loads
end

-- The slider covers one load of the selected item and still represents any higher typed amount.
-- Leave a cleared field blank while the player edits it; a slider move or Enter writes zero.
local function show_minimum_load(inner, entity, normalize_empty)
  local section = section_of(inner, SECTION_RULES)
  local row = section and section.minimum_load_row
  if not row then
    return
  end
  local depot_settings = editor(entity)
  local count = depot_settings.get_minimum_load(entity)
  local slider, field = row[MINIMUM_LOAD_SLIDER], row[MINIMUM_LOAD_COUNT]
  local full = row.parent[FULL_LOADS]
  local full_loads = depot_settings.get_full_loads(entity)
  if full.state ~= full_loads then
    full.state = full_loads
  end
  local enabled = minimum_load_enabled(count, full_loads)
  slider.enabled, field.enabled = enabled, enabled
  local maximum = math.max(1, depot_settings.item_load_capacity(entity), count)
  if slider.get_slider_maximum() ~= maximum then
    slider.set_slider_minimum_maximum(0, maximum)
  end
  if slider.slider_value ~= count then
    slider.slider_value = count
  end
  local pending_clear = field.tags and field.tags.minimum_before_clear
  local keep_blank = not normalize_empty and full_loads and pending_clear == count and field.text == ""
  if not keep_blank and (count > 0 or field.text ~= "" or normalize_empty or pending_clear) then
    local text = tostring(count)
    if field.text ~= text then
      field.text = text
    end
    if pending_clear then
      field.tags = {}
    end
  end
  section[FULL_LOADS].enabled = count == 0
end

local function add_minimum_load(inner, entity)
  local depot_settings = editor(entity)
  local count = depot_settings.get_minimum_load(entity)
  local enabled = minimum_load_enabled(count, depot_settings.get_full_loads(entity))
  local row = inner.add({ type = "flow", name = "minimum_load_row", direction = "horizontal" })
  row.style.vertical_align = "center"
  local tooltip = { "jatz-gui.request-minimum-load-tooltip" }
  row.add({ type = "label", caption = { "jatz-gui.request-minimum-load" }, tooltip = tooltip })
  row.add({
    type = "slider",
    name = MINIMUM_LOAD_SLIDER,
    enabled = enabled,
    minimum_value = 0,
    maximum_value = math.max(1, depot_settings.item_load_capacity(entity), count),
    value = count,
    value_step = 1,
    discrete_values = true,
    tooltip = tooltip,
  })
  local field = row.add({
    type = "textfield",
    name = MINIMUM_LOAD_COUNT,
    enabled = enabled,
    text = tostring(count),
    numeric = true,
    allow_decimal = false,
    allow_negative = false,
    lose_focus_on_confirm = true,
    tooltip = tooltip,
  })
  field.style.width = 80
end

-- Show a provider or buffer depot's priority on its slider and beside it.
local function show_priority(inner, entity)
  local section = section_of(inner, SECTION_NETWORK)
  local row = section and section.priority_row
  local priority = row and editor(entity).get_priority(entity)
  if priority then
    row[PRIORITY].slider_value = priority
    row[PRIORITY_VALUE].caption = tostring(priority)
  end
end

-- The robot access checkbox of item provider and buffer depots: their setting, or, greyed out,
-- what their own circuit condition (the game's, in their circuit settings) makes it.
local function show_robot_access(checkbox, entity)
  local ghost = entity.type == "entity-ghost"
  local controlled = not ghost and robot_access.circuit_controlled(entity)
  if ghost then
    checkbox.state = ghost_settings.get_robot_access(entity)
  else
    checkbox.state = robot_access.get(entity) or false
  end
  checkbox.enabled = not controlled
  checkbox.tooltip = controlled and { "jatz-gui.robot-access-circuit-tooltip" }
    or { "jatz-gui.robot-access-tooltip-" .. ROLES[depot_name(entity)] }
end

-- The priority slider of provider and buffer depots: 1 to 10, higher first.
local function add_priority(inner, entity)
  local range = logistics.priority
  local row = inner.add({ type = "flow", name = "priority_row", direction = "horizontal" })
  row.style.vertical_align = "center"
  local tooltip = { "jatz-gui.priority-tooltip-" .. ROLES[depot_name(entity)] }
  row.add({ type = "label", caption = { "jatz-gui.priority" }, tooltip = tooltip })
  row.add({
    type = "slider",
    name = PRIORITY,
    minimum_value = range.min,
    maximum_value = range.max,
    value = editor(entity).get_priority(entity) or range.default,
    value_step = 1,
    discrete_values = true,
    tooltip = tooltip,
  })
  local value = row.add({ type = "label", name = PRIORITY_VALUE, tooltip = tooltip })
  value.style.minimal_width = 20
  value.style.horizontal_align = "right"
  show_priority(inner, entity)
end

-- A request panel's quality row (scripts/quality.lua) as `request` has it: how qualities compare,
-- and the quality compared with, which any quality has none of, so that drop-down is hidden. The one
-- place a request becomes the row: when the panel is built and at each refresh.
local function show_quality(graded, request)
  local comparator = request.comparator or "="
  local chosen = 1
  for index, known in ipairs(quality.comparators) do
    if known == comparator then
      chosen = index
    end
  end
  local grade = request.quality or quality.normal
  local level = 1
  for index, name in ipairs(quality.names()) do
    if name == grade then
      level = index
    end
  end
  -- Written only when it differs, so a drop-down the player has open is left alone.
  local comparators, levels = graded[QUALITY_COMPARATOR], graded[QUALITY_LEVEL]
  if comparators.selected_index ~= chosen then
    comparators.selected_index = chosen
  end
  if levels.selected_index ~= level then
    levels.selected_index = level
  end
  local visible = comparator ~= quality.any
  if levels.visible ~= visible then
    levels.visible = visible
  end
end

local function show_storage_filters(row, entity)
  local filters = editor(entity).get_storage_filters(entity)
  for slot = 1, collection.filter_slots do
    local button = row[STORAGE_FILTER .. slot]
    local filter = filters and filters[slot]
    local current = button.elem_value
    if
      (current and current.name) ~= (filter and filter.name)
      or (current and current.quality) ~= (filter and filter.quality)
    then
      button.elem_value = filter
    end
  end
end

local function add_storage_filters(network, entity)
  network.add({ type = "label", caption = { "jatz-gui.storage-filters" } })
  local row = network.add({ type = "flow", name = "storage_filter_row", direction = "horizontal" })
  for slot = 1, collection.filter_slots do
    row.add({
      type = "choose-elem-button",
      name = STORAGE_FILTER .. slot,
      elem_type = "item-with-quality",
      elem_filters = ITEM_FILTERS,
      tooltip = { "jatz-gui.storage-filters-tooltip" },
    })
  end
  show_storage_filters(row, entity)
end

local function add_request_section(inner, entity)
  local section = add_section(inner, SECTION_REQUEST, { "jatz-gui.section-request" })
  local prototype = depot_name(entity)
  local liquid = LIQUID[prototype]
  local request = editor(entity).get_request(entity) or {}
  local row = section.add({ type = "flow", name = "request_row", direction = "horizontal" })
  row.style.vertical_align = "center"
  row.add({
    type = "choose-elem-button",
    name = ITEM,
    elem_type = liquid and "fluid" or "item",
    item = not liquid and request.item or nil,
    fluid = liquid and request.item or nil,
    elem_filters = liquid and FLUID_FILTERS or ITEM_FILTERS,
    tooltip = { liquid and "jatz-gui.request-fluid-tooltip" or "jatz-gui.request-item-tooltip" },
  })
  local count = row.add({
    type = "textfield",
    name = COUNT,
    text = request.count and tostring(request.count) or "",
    numeric = true,
    allow_decimal = false,
    allow_negative = false,
    lose_focus_on_confirm = true,
    tooltip = { liquid and "jatz-gui.request-amount-tooltip" or "jatz-gui.request-count-tooltip" },
  })
  count.style.width = 80
  if entity.type ~= "entity-ghost" then
    show_status(row.add({ type = "sprite", name = STATUS, style = "status_image" }), entity)
  end
  -- With qualities to choose from (scripts/quality.lua), an item request's quality, on its own row:
  -- "Quality", how qualities compare, and the quality compared with (none for any quality).
  if not liquid and quality.available() then
    local graded = section.add({ type = "flow", name = "quality_row", direction = "horizontal" })
    graded.style.vertical_align = "center"
    graded.add({
      type = "label",
      caption = { "jatz-gui.request-quality" },
      tooltip = { "jatz-gui.request-quality-tooltip" },
    })
    local comparators = {}
    for index, comparator in ipairs(quality.comparators) do
      comparators[index] = comparator == quality.any and { "jatz-gui.any-quality" } or comparator
    end
    graded.add({
      type = "drop-down",
      name = QUALITY_COMPARATOR,
      items = comparators,
      tooltip = { "jatz-gui.request-quality-tooltip" },
    })
    local levels = {}
    for index, name in ipairs(quality.names()) do
      levels[index] = { "", "[quality=" .. name .. "] ", prototypes.quality[name].localised_name }
    end
    graded.add({
      type = "drop-down",
      name = QUALITY_LEVEL,
      items = levels,
      tooltip = { "jatz-gui.request-quality-level-tooltip" },
    })
    show_quality(graded, request)
  end
  if ROLES[prototype] == "request" then
    -- Like a requester chest's "request from buffer chests".
    section.add({
      type = "checkbox",
      name = FROM_BUFFERS,
      state = editor(entity).get_from_buffers(entity),
      caption = { "jatz-gui.request-from-buffers" },
      tooltip = { "jatz-gui.request-from-buffers-tooltip" },
    })
  end
end

local function add_rules_section(inner, entity)
  local section = add_section(inner, SECTION_RULES, { "jatz-gui.section-rules" })
  local liquid = LIQUID[depot_name(entity)]
  local depot_settings = editor(entity)
  if not liquid then
    add_minimum_load(section, entity)
  end
  section.add({
    type = "checkbox",
    name = FULL_LOADS,
    state = depot_settings.get_full_loads(entity),
    enabled = depot_settings.get_minimum_load(entity) == 0,
    caption = { "jatz-gui.request-full-loads" },
    tooltip = {
      liquid and "jatz-gui.request-full-loads-fluid-tooltip" or "jatz-gui.request-full-loads-tooltip",
    },
  })
  if liquid then
    section.add({
      type = "checkbox",
      name = FREIGHTER_STORAGE,
      state = depot_settings.get_freighter_storage(entity),
      caption = { "jatz-gui.request-freighter-storage" },
      tooltip = { "jatz-gui.request-freighter-storage-tooltip" },
    })
    if entity.type ~= "entity-ghost" then
      section.add({ type = "label", name = "freighter_stored" })
      fleet_gui.show_freighter_stored(section, entity)
    end
  else
    section.add({
      type = "checkbox",
      name = TRASH_UNREQUESTED,
      state = depot_settings.get_trash_unrequested(entity),
      caption = { "jatz-gui.trash-unrequested" },
      tooltip = { "jatz-gui.trash-unrequested-tooltip" },
    })
  end
end

local function open(player, entity)
  local old = frame_of(player)
  if old then
    old.destroy()
  end
  local ghost = entity.type == "entity-ghost"
  local name = depot_name(entity)
  local liquid = LIQUID[name]
  local entity_type = ghost and entity.ghost_type or entity.type
  fleet_gui.show_player_inventory(player, not ghost and liquid)
  local role = ROLES[name]
  local title = { "jatz-gui." .. (liquid and "liquid-" or "") .. role .. "-title" }
  local frame = player.gui.relative.add({
    type = "frame",
    name = FRAME,
    caption = ghost and { "jatz-gui.ghost-title", title } or title,
    direction = "vertical",
    tags = { layout = LAYOUT },
    anchor = {
      -- Factorio 2.1 dropped storage_tank_gui: storage tanks open the pipe window. A mining
      -- depot (Mining Drones) is an assembling machine.
      gui = liquid and defines.relative_gui_type.pipe_gui
        or entity_type == "assembling-machine" and defines.relative_gui_type.assembling_machine_gui
        or defines.relative_gui_type.container_gui,
      position = defines.relative_gui_position.right,
      names = PANELLED_NAMES,
      ghost_mode = ghost and "only_ghosts" or nil,
    },
  })
  local inner = frame.add({ type = "frame", style = "inside_shallow_frame", direction = "vertical" })
  storage.request_gui = storage.request_gui or {}
  storage.request_gui[player.index] = entity
  if role == "fuel" then
    return fleet_gui.add_fuel(add_section(inner, SECTION_FUEL, { "jatz-gui.section-fuel" }), entity)
  end
  if REQUESTING[name] then
    if ghost then
      blueprint_settings.prepare_ghost(entity)
    end
    add_request_section(inner, entity)
    add_rules_section(inner, entity)
  end
  local access
  if ghost then
    access = ghost_settings.get_robot_access(entity)
  else
    access = robot_access.get(entity)
  end
  if role ~= "request" or access ~= nil then
    local network = add_section(inner, SECTION_NETWORK, { "jatz-gui.section-network" })
    if role ~= "request" then
      add_priority(network, entity)
    end
    if access ~= nil then
      show_robot_access(
        network.add({ type = "checkbox", name = ROBOT_ACCESS, caption = { "jatz-gui.robot-access" }, state = access }),
        entity
      )
    end
    if role == "storage" then
      add_storage_filters(network, entity)
    end
  end
  if FLEET[name] then
    if ghost then
      fleet_gui.add_ghost_freighters(
        add_section(inner, SECTION_FREIGHTERS, { "jatz-gui.section-ghost-freighters" }),
        entity
      )
    else
      fleet_gui.add_freighter_slot(add_section(inner, SECTION_FREIGHTERS, { "jatz-gui.section-freighters" }), entity)
    end
  end
  circuit_gui.add(add_section(inner, SECTION_CIRCUIT, { "jatz-gui.section-circuit" }), entity)
end

local function on_gui_opened(event)
  if monitor_gui.on_gui_opened(event) or bonus_gui.on_gui_opened(event) then
    return
  end
  local entity = event.entity
  if not (entity and entity.valid) then
    return
  end
  local role = ROLES[depot_name(entity)]
  if entity.type == "entity-ghost" then
    if role and role ~= "fuel" then
      open(game.get_player(event.player_index), entity)
    end
  elseif role == "provider" or role == "fuel" then
    open(game.get_player(event.player_index), entity)
  elseif FLEET[entity.name] then
    local player = game.get_player(event.player_index)
    -- Before the player can put any freighters in by hand: note what the depot's freighter
    -- requests are for, so a request Factorio drops when partly filled is asked again.
    logistics.trim_freighter_requests(entity)
    open(player, entity)
    count_pockets(player)
  end
end

local function on_gui_closed(event)
  if monitor_gui.on_gui_closed(event) or network_gui.on_gui_closed(event) then
    return
  end
  if event.entity and storage.request_gui then
    storage.request_gui[event.player_index] = nil
  end
  if storage.slot_hovered then
    storage.slot_hovered[event.player_index] = nil
  end
end

-- The quality and comparator a request panel's quality row shows (nil, nil without one): the quality
-- compared with, nil for any quality.
local function chosen_quality(inner)
  local section = section_of(inner, SECTION_REQUEST)
  local graded = section and section.quality_row
  if not graded then
    return nil, nil
  end
  local comparator = quality.comparators[graded[QUALITY_COMPARATOR].selected_index]
  return comparator ~= quality.any and quality.names()[graded[QUALITY_LEVEL].selected_index] or nil, comparator
end

local function on_gui_elem_changed(event)
  if network_gui.on_gui_elem_changed(event) or circuit_gui.on_elem_changed(event) then
    return
  end
  local name = event.element.name
  local slot = tonumber(name:match("^" .. STORAGE_FILTER .. "(%d)$"))
  if slot and slot >= 1 and slot <= collection.filter_slots then
    local entity = edited_depot(game.get_player(event.player_index))
    if entity and ROLES[depot_name(entity)] == "storage" then
      local depot_settings = editor(entity)
      local filters = depot_settings.get_storage_filters(entity) or {}
      filters[slot] = event.element.elem_value
      depot_settings.set_storage_filters(entity, filters)
    end
    return
  end
  if name ~= ITEM then
    return
  end
  local player = game.get_player(event.player_index)
  local entity = edited_depot(player)
  if not entity then
    return
  end
  local item = event.element.elem_value
  -- The quality stays what the request has, which another player, Copy and Paste settings or a mod
  -- may have changed since the row last showed it; with no request (the item was cleared), what
  -- its row shows, where qualities can be chosen, waits for the next item.
  local depot_settings = editor(entity)
  local current = depot_settings.get_request(entity)
  local section = event.element.parent.parent
  local grade, comparator
  if current then
    grade, comparator = current.quality, current.comparator
  else
    grade, comparator = chosen_quality(section)
  end
  local field = event.element.parent[COUNT]
  local ghost = entity.type == "entity-ghost"
  local liquid = LIQUID[depot_name(entity)]
  local amount
  if ghost then
    -- Another panel may have changed the amount since this one opened.
    amount = current and current.count or 0
  else
    amount = tonumber(field.text) or 0
    -- A liquid depot's field shows its request as far as the depot can hold now (show_request_count):
    -- the amount set, kept above that (logistics.fit_request), stays the amount for another fluid.
    if liquid and current and current.asked and amount == current.count then
      amount = current.asked
    end
  end
  -- A newly chosen item starts at the default request (startup settings, settings.lua: stacks of
  -- an item, an amount of a fluid; one stack and 1,000 unless changed), so the request does
  -- something straight away.
  if item and amount == 0 and (not ghost or not current) then
    amount = liquid and settings.startup["jatz-default-fluid-request"].value
      or settings.startup["jatz-default-item-request"].value * prototypes.item[item].stack_size
    field.text = tostring(amount)
  end
  depot_settings.set_request(entity, item, amount, grade, comparator)
  show_request_count(field, entity, true)
  show_minimum_load(section.parent or section, entity)
end

local function on_gui_text_changed(event)
  if fleet_gui.on_text_changed(event) or circuit_gui.on_text_changed(event) then
    return
  end
  if event.element.name == MINIMUM_LOAD_COUNT then
    local entity = edited_depot(game.get_player(event.player_index), true)
    if entity then
      local field = event.element
      local depot_settings = editor(entity)
      local count = depot_settings.get_minimum_load(entity)
      local full_loads = depot_settings.get_full_loads(entity)
      local enabled = minimum_load_enabled(count, full_loads)
      if enabled then
        if event.text == "" and full_loads then
          -- Keep a blank draft only for the minimum this panel was showing.
          if field.parent[MINIMUM_LOAD_SLIDER].slider_value == count then
            field.tags = { minimum_before_clear = count }
          end
        else
          depot_settings.set_minimum_load(entity, tonumber(event.text) or 0)
        end
      end
      show_minimum_load(field.parent.parent, entity, not enabled)
    end
    return
  end
  if event.element.name ~= COUNT then
    return
  end
  local player = game.get_player(event.player_index)
  local entity = edited_depot(player)
  local request = entity and editor(entity).get_request(entity)
  if request then
    editor(entity).set_request(entity, request.item, tonumber(event.text) or 0, request.quality, request.comparator)
    -- Shown as the depot asks for it when confirmed, or once typing stops (show_request_count).
    event.element.tags = { typed_at = game.tick }
  end
end

-- Enter in a quantity field shows the depot's current setting.
local function on_gui_confirmed(event)
  if fleet_gui.on_confirmed(event) or circuit_gui.on_confirmed(event) then
    return
  end
  local name = event.element.name
  if name ~= COUNT and name ~= MINIMUM_LOAD_COUNT then
    return
  end
  local entity = edited_depot(game.get_player(event.player_index), true)
  if entity then
    if name == COUNT then
      show_request_count(event.element, entity, true)
    else
      local field = event.element
      local pending_clear = field.tags and field.tags.minimum_before_clear
      if
        field.text == ""
        and pending_clear == editor(entity).get_minimum_load(entity)
        and editor(entity).get_full_loads(entity)
      then
        editor(entity).set_minimum_load(entity, 0)
      end
      show_minimum_load(field.parent.parent, entity, true)
    end
  end
end

local function on_gui_click(event)
  if monitor_gui.on_gui_click(event) or network_gui.on_gui_click(event) or fleet_gui.on_click(event) then
    return
  end
end

-- Freighters a player moves into a request depot (ctrl+click moves all of them, shift+click a
-- stack, in the depot's window; ctrl+click on the depot itself in the world; placed from the
-- cursor) go straight into its freighter slot, filling it; the rest go back to the player. How many
-- they moved is how many fewer freighters they carry (inventory and cursor) than last counted. The depot is
-- the one whose window is open, or the one the player points at (ctrl+click in the world).
-- Registered in control.lua.
function request_gui.on_selected_entity_changed(event)
  local player = game.get_player(event.player_index)
  local selected = player and player.selected
  if selected and selected.valid and REQUESTING[selected.name] then
    count_pockets(player)
  end
end

function request_gui.on_player_main_inventory_changed(event)
  local player = game.get_player(event.player_index)
  if not player then
    return
  end
  storage.pocket_freighters = storage.pocket_freighters or {}
  local now, pockets = carried(player)
  local before = storage.pocket_freighters[event.player_index]
  if accounting_carried then
    storage.pocket_freighters[event.player_index] = now
    return
  end
  storage.pocket_freighters[event.player_index] = now
  if not before or now >= before then
    return
  end
  local selected = player.selected
  -- A single-item drop supplies its actual destination. Cursor/inventory notifications don't.
  local entity = event.entity
    or opened_depot(player, true)
    or (selected and selected.valid and REQUESTING[selected.name] and selected)
  if entity and entity.valid and REQUESTING[entity.name] then
    -- The drop event confirms one arrival; inventory/cursor changes only infer a transfer.
    local dropped = event.entity ~= nil
    local taken = logistics.take_in_freighters(entity, pockets, dropped and 1 or before - now, dropped)
    local frame = taken > 0 and opened_depot(player, true) == entity and frame_of(player)
    if frame then
      fleet_gui.show_freighters(frame.children[1], entity)
    end
  end
  -- Freighters given back changed the inventory again; count from here.
  storage.pocket_freighters[event.player_index] = carried(player)
end

-- A freighter placed from the cursor into a request depot's chest goes to its freighter slot at
-- once too, rather than at the next dispatch.
request_gui.on_player_cursor_stack_changed = request_gui.on_player_main_inventory_changed

local function on_gui_checked_state_changed(event)
  if monitor_gui.on_gui_checked_state_changed(event) or circuit_gui.on_checked_state_changed(event) then
    return
  end
  if event.element.name == FULL_LOADS then
    local entity = edited_depot(game.get_player(event.player_index))
    if entity then
      if editor(entity).get_minimum_load(entity) == 0 then
        editor(entity).set_full_loads(entity, event.element.state)
      end
      if event.element.parent then
        show_minimum_load(event.element.parent, entity)
      end
    end
    return
  end
  if event.element.name == FREIGHTER_STORAGE then
    local entity = edited_depot(game.get_player(event.player_index))
    if entity then
      editor(entity).set_freighter_storage(entity, event.element.state)
      local section = event.element.parent
      local inner = section and section.parent or section
      if inner then
        fleet_gui.show_freighter_stored(inner, entity)
        local request = section_of(inner, SECTION_REQUEST)
        if request and request.request_row then
          show_request_count(request.request_row[COUNT], entity, true)
        end
      end
    end
    return
  end
  if event.element.name == ROBOT_ACCESS then
    local entity = edited_depot(game.get_player(event.player_index))
    if entity then
      if entity.type == "entity-ghost" then
        ghost_settings.set_robot_access(entity, event.element.state)
      else
        robot_access.set(entity, event.element.state)
      end
    end
    return
  end
  if event.element.name == TRASH_UNREQUESTED then
    local entity = edited_depot(game.get_player(event.player_index))
    if entity then
      editor(entity).set_trash_unrequested(entity, event.element.state)
    end
    return
  end
  if event.element.name ~= FROM_BUFFERS then
    return
  end
  local entity = edited_depot(game.get_player(event.player_index))
  if entity then
    editor(entity).set_from_buffers(entity, event.element.state)
  end
end

local function on_gui_value_changed(event)
  if event.element.name == MINIMUM_LOAD_SLIDER then
    local entity = edited_depot(game.get_player(event.player_index), true)
    if entity then
      if minimum_load_enabled(editor(entity).get_minimum_load(entity), editor(entity).get_full_loads(entity)) then
        editor(entity).set_minimum_load(entity, event.element.slider_value)
      end
      show_minimum_load(event.element.parent.parent, entity, true)
    end
    return
  end
  if event.element.name ~= PRIORITY then
    return
  end
  local entity = edited_depot(game.get_player(event.player_index))
  if entity then
    editor(entity).set_priority(entity, event.element.slider_value)
    show_priority(event.element.parent.parent, entity)
  end
end

local function on_gui_selection_state_changed(event)
  if network_gui.on_gui_selection_state_changed(event) or circuit_gui.on_selection_state_changed(event) then
    return
  end
  if event.element.name ~= QUALITY_COMPARATOR and event.element.name ~= QUALITY_LEVEL then
    return
  end
  -- How qualities compare, or the quality compared with: the request takes those
  -- (scripts/quality.lua). Any quality compares with none, so that one is hidden.
  local row = event.element.parent
  row[QUALITY_LEVEL].visible = quality.comparators[row[QUALITY_COMPARATOR].selected_index] ~= quality.any
  local entity = edited_depot(game.get_player(event.player_index), true)
  local request = entity and editor(entity).get_request(entity)
  if request then
    local grade, comparator = chosen_quality(row.parent)
    editor(entity).set_request(entity, request.item, request.count, grade, comparator)
  end
end

local function panel_valid(frame, inner, entity)
  if not (frame.tags and frame.tags.layout == LAYOUT) then
    return false
  end
  local name = depot_name(entity)
  local ghost = entity.type == "entity-ghost"
  local role = ROLES[name]
  if role == "fuel" then
    local fuel = inner[SECTION_FUEL]
    return fuel ~= nil and fuel.fuel_row ~= nil
  end
  if REQUESTING[name] then
    local request, rules = inner[SECTION_REQUEST], inner[SECTION_RULES]
    if not (request and request.request_row and rules and rules[FULL_LOADS]) then
      return false
    end
    if not ghost and not request.request_row[STATUS] then
      return false
    end
    -- (Qualities came, or went, with a change of mods.)
    if (request.quality_row ~= nil) ~= (not LIQUID[name] and quality.available()) then
      return false
    end
    if role == "request" and not request[FROM_BUFFERS] then
      return false
    end
    if LIQUID[name] then
      if not rules[FREIGHTER_STORAGE] then
        return false
      end
      if not ghost and not rules.freighter_stored then
        return false
      end
    elseif not (rules[TRASH_UNREQUESTED] and rules.minimum_load_row) then
      return false
    end
  end
  local access
  if ghost then
    access = ghost_settings.get_robot_access(entity)
  else
    access = robot_access.get(entity)
  end
  local needs_robot = access ~= nil
  if role ~= "request" or needs_robot then
    local network = inner[SECTION_NETWORK]
    if not network then
      return false
    end
    if role ~= "request" and not network.priority_row then
      return false
    end
    if needs_robot and not network[ROBOT_ACCESS] then
      return false
    end
    if role == "storage" and not network.storage_filter_row then
      return false
    end
  end
  if FLEET[name] then
    local freighters = inner[SECTION_FREIGHTERS]
    local row = freighters and freighters.freighter_row
    if ghost then
      if not (row and row[GHOST_FREIGHTERS]) then
        return false
      end
    elseif not (row and freighters.freighter_fuel) then
      return false
    elseif role == "storage" and not row[STATUS] then
      return false
    end
  end
  return circuit_gui.valid(inner, entity)
end

-- Keep every control in step with the depot while the window is open, including a ghost's tags.
-- Other players, Copy and Paste settings and mods change the depot without a GUI event. A control
-- left out here stays wrong until the window is built again, and the next edit writes that stale
-- value back (#94 quality row, #159 load rules, #161 ghost panels).
local function refresh()
  monitor_gui.refresh()
  if not storage.request_gui then
    return
  end
  for index, entity in pairs(storage.request_gui) do
    local player = game.get_player(index)
    local frame = player and player.valid and frame_of(player)
    if not (frame and entity.valid) then
      storage.request_gui[index] = nil
    else
      local inner = frame.children[1]
      if not (inner and panel_valid(frame, inner, entity)) then
        -- A panel opened before an update that changed its layout: build it again.
        open(player, entity)
        inner = frame_of(player).children[1]
      end
      local name = depot_name(entity)
      local ghost = entity.type == "entity-ghost"
      local role = ROLES[name]
      local depot_settings = editor(entity)
      if role == "fuel" then
        if not ghost then
          fleet_gui.show_fuel(inner, entity)
        end
      else
        if FLEET[name] then
          if ghost then
            fleet_gui.show_ghost_freighters(inner, entity)
          else
            fleet_gui.show_freighters(inner, entity)
            fleet_gui.show_freighter_fuel(inner, entity)
          end
        end
        if role == "storage" and not ghost then
          show_status(inner[SECTION_FREIGHTERS].freighter_row[STATUS], entity)
        end
        if REQUESTING[name] then
          local request, rules = inner[SECTION_REQUEST], inner[SECTION_RULES]
          if not ghost then
            show_status(request.request_row[STATUS], entity)
          end
          rules[FULL_LOADS].state = depot_settings.get_full_loads(entity)
          show_minimum_load(inner, entity)
          show_request_item(request.request_row, entity)
          -- With no request (the item was cleared), the row is as the player left it for the next item.
          local graded, current = request.quality_row, depot_settings.get_request(entity)
          if graded and current then
            show_quality(graded, current)
          end
          show_request_count(request.request_row[COUNT], entity)
          if rules[FREIGHTER_STORAGE] then
            rules[FREIGHTER_STORAGE].state = depot_settings.get_freighter_storage(entity)
            if not ghost then
              fleet_gui.show_freighter_stored(inner, entity)
            end
          end
          if rules[TRASH_UNREQUESTED] then
            rules[TRASH_UNREQUESTED].state = depot_settings.get_trash_unrequested(entity)
          end
          local from_buffers = request[FROM_BUFFERS]
          if from_buffers then
            from_buffers.state = depot_settings.get_from_buffers(entity)
          end
        end
        show_priority(inner, entity)
        local network = inner[SECTION_NETWORK]
        if network and network[ROBOT_ACCESS] then
          show_robot_access(network[ROBOT_ACCESS], entity)
        end
        if role == "storage" then
          show_storage_filters(network.storage_filter_row, entity)
        end
        circuit_gui.show_condition(inner, entity)
        if not ghost then
          circuit_gui.show_outputs(inner, entity)
        end
      end
    end
  end
end

-- After a change of mods, panels still open from the save are built again. The game keeps a mod's
-- GUI as it was, with its quality drop-down's items and selected index, but the qualities may now
-- be others, or in another order (a mod added, removed or changed one): the index would then name
-- another quality than the one shown, and the drop-down's events (chosen_quality) read it in
-- today's list. Built again after the depots' requests are normalized (a request for a quality
-- that is gone is normal now), so each panel shows and means what the request is.
function request_gui.on_configuration_changed()
  monitor_gui.on_configuration_changed()
  for index, entity in pairs(storage.request_gui or {}) do
    local player = game.get_player(index)
    if player and player.valid and entity.valid and frame_of(player) then
      open(player, entity)
    end
  end
end

function request_gui.register()
  script.on_event(defines.events.on_gui_opened, on_gui_opened)
  script.on_event(defines.events.on_gui_closed, on_gui_closed)
  script.on_event(defines.events.on_gui_elem_changed, on_gui_elem_changed)
  script.on_event(defines.events.on_gui_text_changed, on_gui_text_changed)
  script.on_event(defines.events.on_gui_confirmed, on_gui_confirmed)
  script.on_event(defines.events.on_gui_click, on_gui_click)
  script.on_event(defines.events.on_gui_checked_state_changed, on_gui_checked_state_changed)
  script.on_event(defines.events.on_gui_value_changed, on_gui_value_changed)
  script.on_event(defines.events.on_gui_selection_state_changed, on_gui_selection_state_changed)
  script.on_event(defines.events.on_gui_hover, fleet_gui.on_hover)
  script.on_event(defines.events.on_gui_leave, fleet_gui.on_leave)
  script.on_event(defines.events.on_gui_inventory_action, fleet_gui.on_inventory_action)
  -- Both of a player's force-wide windows show their new force's at once.
  script.on_event(defines.events.on_player_changed_force, function(event)
    bonus_gui.on_player_changed_force(event)
    network_gui.on_player_changed_force(event)
  end)
  script.on_event(defines.events.on_lua_shortcut, network_gui.on_lua_shortcut)
  script.on_event(defines.events.on_gui_selected_tab_changed, network_gui.on_gui_selection_state_changed)
  script.on_event("jatz-pipette", fleet_gui.on_pipette)
  script.on_nth_tick(30, refresh)
end

function request_gui.on_player_removed(player_index)
  if storage.request_gui then
    storage.request_gui[player_index] = nil
  end
  if storage.slot_hovered then
    storage.slot_hovered[player_index] = nil
  end
  if storage.pocket_freighters then
    storage.pocket_freighters[player_index] = nil
  end
  monitor_gui.on_player_removed(player_index)
  network_gui.on_player_removed(player_index)
end

return request_gui
