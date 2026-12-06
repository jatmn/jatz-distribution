-- SPDX-License-Identifier: LGPL-3.0-only
-- Labeled sections on every depot panel. Run by tests/lua/control-events.lua, which is at the
-- size CI downloads.
return function(h)
  local depot, fire, check, element, nth = h.depot, h.fire, h.check, h.element, h.nth
  local robot_access = require("scripts.robot-access")
  local saved_robot = robot_access.get
  robot_access.get = function(entity)
    if
      entity.name == "jatz-provider-depot"
      or entity.name == "jatz-buffer-depot"
      or entity.name == "jatz-storage-depot"
    then
      return false
    end
    return nil
  end
  local relative = element()
  local player = { index = 40, valid = true, gui = { relative = relative }, get_main_inventory = function() end }
  game.get_player = function()
    return player
  end
  storage.request_gui = {}

  local HEADINGS = {
    section_request = "jatz-gui.section-request",
    section_fuel = "jatz-gui.section-fuel",
    section_rules = "jatz-gui.section-rules",
    section_network = "jatz-gui.section-network",
    section_freighters = "jatz-gui.section-freighters",
    section_circuit = "jatz-gui.section-circuit",
  }

  local cases = {
    {
      name = "jatz-provider-depot",
      sections = { "section_network", "section_circuit" },
      robot = true,
    },
    {
      name = "jatz-request-depot",
      sections = { "section_request", "section_rules", "section_freighters", "section_circuit" },
    },
    {
      name = "jatz-buffer-depot",
      sections = { "section_request", "section_rules", "section_network", "section_freighters", "section_circuit" },
      robot = true,
    },
    {
      name = "jatz-storage-depot",
      sections = { "section_network", "section_freighters", "section_circuit" },
      robot = true,
      storage = true,
    },
    {
      name = "jatz-liquid-provider-depot",
      liquid = true,
      sections = { "section_network", "section_circuit" },
    },
    {
      name = "jatz-liquid-request-depot",
      liquid = true,
      sections = { "section_request", "section_rules", "section_freighters", "section_circuit" },
    },
    {
      name = "jatz-liquid-buffer-depot",
      liquid = true,
      sections = { "section_request", "section_rules", "section_network", "section_freighters", "section_circuit" },
    },
    {
      name = "jatz-fuel-depot",
      sections = { "section_fuel" },
    },
    {
      name = "mining-depot",
      entity_type = "assembling-machine",
      sections = { "section_network", "section_circuit" },
    },
  }

  local built_by_name = {}
  for index, case in ipairs(cases) do
    local entity = depot(1100 + index * 10)
    entity.name = case.name
    if case.entity_type then
      entity.type = case.entity_type
    end
    if case.liquid then
      entity.get_fluid_count = function()
        return 0
      end
      entity.get_fluid_contents = function()
        return {}
      end
      entity.get_fluid_capacity = function()
        return 25000
      end
    end
    fire("on_built_entity", { entity = entity })
    built_by_name[case.name] = entity
    fire("on_gui_opened", { player_index = 40, entity = entity })
    local frame = relative.jatz_request_frame
    local inner = frame and frame.children[1]
    local ok = frame ~= nil
      and frame.tags ~= nil
      and frame.tags.layout == 1
      and inner ~= nil
      and inner.style.name == "inside_shallow_frame"
      and #inner.children == #case.sections * 2
    for pos, sec in ipairs(case.sections) do
      local header = inner.children[pos * 2 - 1]
      local body = inner.children[pos * 2]
      local expected_style = pos == 1 and "subheader_frame" or "repeated_subheader_frame"
      local label = header and header.children[1]
      ok = ok
        and header ~= nil
        and header.name == sec .. "_header"
        and header.style.name == expected_style
        and header.style.horizontally_stretchable == true
        and label ~= nil
        and label.type == "label"
        and label.style.name == "subheader_caption_label"
        and label.caption[1] == HEADINGS[sec]
        and body ~= nil
        and body.name == sec
        and body.type == "flow"
        and body.direction == "vertical"
        and body.style.padding[1] == 8
        and body.style.padding[2] == 12
        and body.style.vertical_spacing == 4
    end
    if case.robot then
      ok = ok and inner.section_network.jatz_depot_robot_access ~= nil
    elseif inner.section_network then
      ok = ok and inner.section_network.jatz_depot_robot_access == nil
    end
    if case.storage then
      ok = ok and inner.section_freighters.freighter_row.jatz_request_status ~= nil
    end
    if inner.section_circuit then
      ok = ok and (inner.section_circuit.outputs_row ~= nil) == (inner.section_freighters ~= nil)
    end
    check(case.name .. ": sections, order, headings and spacing match", ok)
    -- Refresh keeps the current sectioned panel in place.
    nth[30]()
    check(case.name .. ": refresh keeps the sectioned panel without rebuilding", relative.jatz_request_frame == frame)
  end

  -- Legacy flat panels (missing tags.layout) rebuild into the sectioned layout on refresh.
  for _, legacy_name in ipairs({ "jatz-provider-depot", "jatz-fuel-depot" }) do
    local entity = built_by_name[legacy_name]
    relative.jatz_request_frame.destroy()
    local old_frame = relative.add({ name = "jatz_request_frame" })
    local old_inner = old_frame.add({ type = "frame", style = "inside_shallow_frame_with_padding" })
    if legacy_name == "jatz-fuel-depot" then
      old_inner.add({ type = "flow", name = "fuel_row" })
    else
      old_inner.add({ type = "flow", name = "priority_row" })
      old_inner.add({ type = "flow", name = "circuit_mode_row" })
    end
    storage.request_gui = { [40] = entity }
    nth[30]()
    local rebuilt = relative.jatz_request_frame
    local inner = rebuilt and rebuilt.children[1]
    check(
      legacy_name .. ": legacy flat panel rebuilds into sectioned layout on refresh",
      rebuilt ~= old_frame
        and rebuilt.tags
        and rebuilt.tags.layout == 1
        and inner.style.name == "inside_shallow_frame"
        and (legacy_name == "jatz-fuel-depot" and inner.section_fuel ~= nil or inner.section_network ~= nil)
    )
  end

  -- Cross-section update: choosing an item in section_request resizes the minimum-load slider in section_rules.
  local req_depot = built_by_name["jatz-request-depot"]
  prototypes.item["small-stack"] = { name = "small-stack", stack_size = 5 }
  fire("on_gui_opened", { player_index = 40, entity = req_depot })
  local req_inner = relative.jatz_request_frame.children[1]
  local chooser = req_inner.section_request.request_row.jatz_request_item
  chooser.elem_value = "small-stack"
  fire("on_gui_elem_changed", { player_index = 40, element = chooser })
  local min_slider = req_inner.section_rules.minimum_load_row.jatz_request_minimum_load_slider
  check("choosing an item updates minimum-load slider across sections", min_slider.get_slider_maximum() == 10)
  prototypes.item["small-stack"] = nil

  robot_access.get = saved_robot
  storage.request_gui = {}
end
