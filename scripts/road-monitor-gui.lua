-- SPDX-License-Identifier: LGPL-3.0-only
-- The road network monitor's panel: opening a monitor shows this instead of the constant
-- combinator's own window, so players choose what it reads (scripts/road-monitor.lua) and inspect
-- its road/wire status and live output signals without editing the combinator's filters directly.
-- It is the player's opened GUI, so E, Esc and the titlebar × button close it.
-- scripts/request-gui.lua passes the GUI events and periodic refresh on to it.
local road_monitor = require("scripts.road-monitor")

local monitor_gui = {}

local FRAME = "jatz_monitor_frame"
local CLOSE = "jatz_monitor_close"
local LAYOUT = 1
-- One radio button per reading: "jatz_monitor_reading_supply", "..._providers", and so on.
local READING = "jatz_monitor_reading_"
local SIGNAL_COLUMNS = 8
local MAX_SIGNALS = 16

local function frame_of(player)
  return player and player.valid and player.gui.screen[FRAME] or nil
end

local function close(player)
  local frame = frame_of(player)
  if frame then
    frame.destroy()
  end
  if storage.monitor_gui and player then
    storage.monitor_gui[player.index] = nil
  end
end

-- Each signal type, and where `prototypes` lists that type's prototypes (matching scripts/depot-circuit.lua).
local PROTO_GROUPS = {
  item = "item",
  fluid = "fluid",
  virtual = "virtual_signal",
  entity = "entity",
  recipe = "recipe",
  ["space-location"] = "space_location",
  ["asteroid-chunk"] = "asteroid_chunk",
  quality = "quality",
}

local function signal_key(value)
  return (value.type or "item") .. "/" .. value.name .. "/" .. (value.quality or "normal")
end

local function sprite_path(value)
  local kind = value.type or "item"
  return (kind == "virtual" and "virtual-signal" or kind) .. "/" .. value.name
end

local function signal_tooltip(value, count)
  local kind, name, grade = value.type or "item", value.name, value.quality
  local group = PROTO_GROUPS[kind]
  local list = group and prototypes[group]
  local proto = list and list[name]
  local label = proto and proto.localised_name or name
  if grade and grade ~= "normal" then
    local qproto = prototypes.quality and prototypes.quality[grade]
    local qlabel = qproto and qproto.localised_name or grade
    return { "jatz-gui.monitor-signal-quality-tooltip", label, qlabel, count }
  end
  return { "jatz-gui.monitor-signal-tooltip", label, count }
end

local function show_output(inner, entity)
  local info = road_monitor.inspect(entity)
  if not info then
    return
  end
  local header = inner.section_output_header
  if header and header.depot_count then
    header.depot_count.caption = { "jatz-gui.monitor-depots", info.depots }
  end
  local output = inner.section_output
  if not output then
    return
  end
  local status = output.status_row
  if status then
    local light, label = status.status_light, status.status_label
    if not info.road then
      light.sprite = "utility/status_yellow"
      label.caption = { "jatz-gui.monitor-status-no-road" }
    elseif info.red and info.green then
      light.sprite = "utility/status_working"
      label.caption = { "jatz-gui.monitor-status-both" }
    elseif info.red then
      light.sprite = "utility/status_working"
      label.caption = { "jatz-gui.monitor-status-red" }
    elseif info.green then
      light.sprite = "utility/status_working"
      label.caption = { "jatz-gui.monitor-status-green" }
    else
      light.sprite = "utility/status_inactive"
      label.caption = { "jatz-gui.monitor-status-no-wire" }
    end
  end
  local grid, more = output.signals_table, output.signals_more
  if not (grid and more) then
    return
  end
  local signals = info.signals
  local shown = math.min(#signals, MAX_SIGNALS)
  grid.visible = shown > 0
  if shown == 0 then
    grid.clear()
    more.visible = true
    more.caption = { "jatz-gui.monitor-output-empty" }
    return
  end
  -- Reuse existing slots when the signal list order matches, so tooltips stay stable while hovered.
  local slots = grid.children
  local same = #slots == shown
  for index = 1, shown do
    same = same and slots[index].name == signal_key(signals[index].value)
  end
  if same then
    for index = 1, shown do
      local filter = signals[index]
      slots[index].number = filter.min
      slots[index].tooltip = signal_tooltip(filter.value, filter.min)
    end
  else
    grid.clear()
    for index = 1, shown do
      local filter = signals[index]
      local v = filter.value
      grid.add({
        type = "sprite-button",
        name = signal_key(v),
        style = "transparent_slot",
        sprite = sprite_path(v),
        number = filter.min,
        tooltip = signal_tooltip(v, filter.min),
      })
    end
  end
  local overflow = #signals - shown
  more.visible = overflow > 0
  if overflow > 0 then
    more.caption = { "jatz-gui.monitor-output-more", overflow }
  end
end

-- Update the radio selection, road/wire status, and live signal preview.
local function show(frame, entity)
  local inner = frame.inner
  local section = inner and inner.section_reading
  if not section then
    return
  end
  local reading = road_monitor.get_reading(entity)
  for _, name in ipairs(road_monitor.readings) do
    section[READING .. name].state = name == reading
  end
  show_output(inner, entity)
end

function monitor_gui.open(player, entity)
  close(player)
  local frame = player.gui.screen.add({
    type = "frame",
    name = FRAME,
    direction = "vertical",
    tags = { layout = LAYOUT },
  })
  frame.auto_center = true
  local titlebar = frame.add({ type = "flow", name = "titlebar", direction = "horizontal" })
  titlebar.drag_target = frame
  titlebar.add({
    type = "label",
    caption = entity.localised_name,
    style = "frame_title",
    ignored_by_interaction = true,
  })
  local handle =
    titlebar.add({ type = "empty-widget", style = "draggable_space_header", ignored_by_interaction = true })
  handle.style.height = 24
  handle.style.horizontally_stretchable = true
  titlebar.add({
    type = "sprite-button",
    name = CLOSE,
    style = "frame_action_button",
    sprite = "utility/close",
    tooltip = { "gui.close-instruction" },
  })
  local inner = frame.add({
    type = "frame",
    name = "inner",
    style = "inside_shallow_frame",
    direction = "vertical",
  })
  local reading_header = inner.add({
    type = "frame",
    name = "section_reading_header",
    style = "subheader_frame",
    direction = "horizontal",
  })
  reading_header.style.horizontally_stretchable = true
  reading_header.add({
    type = "label",
    style = "subheader_caption_label",
    caption = { "jatz-gui.monitor-reading" },
  })
  local reading_body = inner.add({ type = "flow", name = "section_reading", direction = "vertical" })
  reading_body.style.padding = { 8, 12 }
  reading_body.style.vertical_spacing = 4
  for _, name in ipairs(road_monitor.readings) do
    reading_body.add({
      type = "radiobutton",
      name = READING .. name,
      state = false,
      caption = { "jatz-gui.monitor-reading-" .. name },
      tooltip = { "jatz-gui.monitor-reading-" .. name .. "-tooltip" },
    })
  end
  local output_header = inner.add({
    type = "frame",
    name = "section_output_header",
    style = "repeated_subheader_frame",
    direction = "horizontal",
  })
  output_header.style.horizontally_stretchable = true
  output_header.add({
    type = "label",
    style = "subheader_caption_label",
    caption = { "jatz-gui.monitor-output" },
  })
  local spacer = output_header.add({ type = "empty-widget" })
  spacer.style.horizontally_stretchable = true
  output_header.add({ type = "label", name = "depot_count", style = "subheader_right_aligned_label" })
  local output_body = inner.add({ type = "flow", name = "section_output", direction = "vertical" })
  output_body.style.padding = { 8, 12 }
  output_body.style.vertical_spacing = 6
  local status = output_body.add({ type = "flow", name = "status_row", direction = "horizontal" })
  status.style.vertical_align = "center"
  status.add({ type = "sprite", name = "status_light", style = "status_image" })
  status.add({ type = "label", name = "status_label" })
  output_body.add({ type = "table", name = "signals_table", column_count = SIGNAL_COLUMNS })
  output_body.add({ type = "label", name = "signals_more" })
  storage.monitor_gui = storage.monitor_gui or {}
  storage.monitor_gui[player.index] = entity
  show(frame, entity)
  -- Closes the combinator's own window, which the game opened first.
  player.opened = frame
end

-- A monitor opened: its panel instead. Returns whether the event was the monitor's.
function monitor_gui.on_gui_opened(event)
  local entity = event.entity
  if not (entity and entity.valid and entity.name == road_monitor.name) then
    return false
  end
  local player = game.get_player(event.player_index)
  if player then
    monitor_gui.open(player, entity)
  end
  return true
end

-- The panel closed (E, Esc or opening something else). Returns whether it was the panel.
function monitor_gui.on_gui_closed(event)
  local element = event.element
  if not (element and element.valid and element.name == FRAME) then
    return false
  end
  close(game.get_player(event.player_index))
  return true
end

-- The titlebar close button clicked. Returns whether the event was the monitor's.
function monitor_gui.on_gui_click(event)
  if event.element.name ~= CLOSE then
    return false
  end
  close(game.get_player(event.player_index))
  return true
end

-- A reading chosen. Returns whether the event was the panel's.
function monitor_gui.on_gui_checked_state_changed(event)
  local reading = event.element.name:match("^" .. READING .. "(%a+)$")
  if not reading then
    return false
  end
  local player = game.get_player(event.player_index)
  local entity = storage.monitor_gui and storage.monitor_gui[event.player_index]
  if entity and entity.valid then
    road_monitor.set_reading(entity, reading)
    local frame = frame_of(player)
    if frame then
      if not (frame.tags and frame.tags.layout == LAYOUT) then
        monitor_gui.open(player, entity)
      else
        show(frame, entity)
      end
    end
  else
    -- The monitor is gone.
    close(player)
  end
  return true
end

-- Keep any open monitor window's reading, road/wire status and live signal preview current.
function monitor_gui.refresh()
  if not storage.monitor_gui or next(storage.monitor_gui) == nil then
    return
  end
  for index, entity in pairs(storage.monitor_gui) do
    local player = game.get_player(index)
    local frame = frame_of(player)
    if frame and entity.valid then
      if not (frame.tags and frame.tags.layout == LAYOUT and frame.inner and frame.inner.section_output) then
        monitor_gui.open(player, entity)
      else
        show(frame, entity)
      end
    else
      if frame then
        frame.destroy()
      end
      storage.monitor_gui[index] = nil
    end
  end
end

function monitor_gui.on_configuration_changed()
  for index, entity in pairs(storage.monitor_gui or {}) do
    local player = game.get_player(index)
    if player and player.valid and entity.valid and frame_of(player) then
      monitor_gui.open(player, entity)
    end
  end
end

function monitor_gui.on_player_removed(player_index)
  if storage.monitor_gui then
    storage.monitor_gui[player_index] = nil
  end
end

return monitor_gui
