-- SPDX-License-Identifier: LGPL-3.0-only
-- The engine cannot raise on_player_dropped_item_into_entity by script. Supply its payload to
-- the production handler after moving one real item; control-events.lua checks the event wiring.
-- Real inventories and a burner inserter check that nothing remains available for extraction.
local gui = require("__jatz-distribution__/scripts/request-gui")
local logistics = require("__jatz-distribution__/scripts/logistics")
local FREIGHTER = logistics.freighter
local REMOTE = "jatz-distribution"
gui.register()
script.on_event(defines.events.on_player_cursor_stack_changed, gui.on_player_cursor_stack_changed)

-- GUI input events cannot be raised by script. Exercise their registered handlers on the real
-- depot panel, including Factorio's numeric textfields and slider.
local function check_quantity(player, depot)
  assert(logistics.set_request(depot, "iron-plate", 10))
  script.get_event_handler(defines.events.on_gui_opened)({ player_index = player.index, entity = depot })
  local frame = player.gui.relative.jatz_request_frame
  local inner = frame.children[1]
  local amount = inner.section_request.request_row.jatz_request_count
  amount.text = "0000"
  local changed = { player_index = player.index, element = amount, text = amount.text }
  script.get_event_handler(defines.events.on_gui_text_changed)(changed)
  assert(amount.text == "0000" and logistics.get_request(depot).count == 0, "editing did not keep the typed amount")
  script.get_event_handler(defines.events.on_gui_confirmed)({ player_index = player.index, element = amount })
  assert(amount.text == "0", "confirming the amount did not remove leading zeros")
  local rules = inner.section_rules
  local minimum_row = rules.minimum_load_row
  local slider = minimum_row.jatz_request_minimum_load_slider
  local minimum = minimum_row.jatz_request_minimum_load_count
  local full = rules.jatz_request_full_loads
  full.state = true
  script.get_event_handler(defines.events.on_gui_checked_state_changed)({ player_index = player.index, element = full })
  assert(not slider.enabled and not minimum.enabled, "ticking Full loads only did not disable the minimum inputs")
  full.state = false
  script.get_event_handler(defines.events.on_gui_checked_state_changed)({ player_index = player.index, element = full })
  assert(slider.enabled and minimum.enabled, "unticking Full loads only did not enable the minimum inputs")
  slider.slider_value = 15
  local move_slider = script.get_event_handler(defines.events.on_gui_value_changed)
  move_slider({ player_index = player.index, element = slider })
  assert(minimum.text == "15" and not full.enabled, "slider and checkbox did not follow the minimum")
  minimum.text = "001000"
  script.get_event_handler(defines.events.on_gui_text_changed)({
    player_index = player.index,
    element = minimum,
    text = minimum.text,
  })
  assert(minimum.text == "1000" and slider.slider_value == 1000, "typing did not normalize and resize the slider")
  assert(logistics.set_full_loads(depot, true))
  local change_minimum = script.get_event_handler(defines.events.on_gui_text_changed)
  minimum.text = ""
  change_minimum({ player_index = player.index, element = minimum, text = minimum.text })
  assert(
    minimum.text == "" and minimum.enabled and slider.slider_value == 1000 and logistics.get_minimum_load(depot) == 1000,
    "an empty edit locked the minimum field before typing a replacement"
  )
  minimum.text = "75"
  change_minimum({ player_index = player.index, element = minimum, text = minimum.text })
  assert(minimum.text == "75" and slider.slider_value == 75, "typing a replacement minimum did not update the slider")
  assert(logistics.set_minimum_load(depot, 90))
  minimum.text = ""
  change_minimum({ player_index = player.index, element = minimum, text = minimum.text })
  script.get_event_handler(defines.events.on_gui_confirmed)({ player_index = player.index, element = minimum })
  assert(
    minimum.text == "90" and slider.slider_value == 90 and logistics.get_minimum_load(depot) == 90,
    "a stale empty edit cleared a newer minimum"
  )
  slider.slider_value = 0
  move_slider({ player_index = player.index, element = slider })
  assert(
    minimum.text == "0" and full.enabled and full.state and not slider.enabled and not minimum.enabled,
    "zero did not restore Full loads only and disable minimum editing"
  )
  assert(logistics.set_full_loads(depot, false))
  script.get_event_handler(defines.events.on_gui_closed)({ player_index = player.index, entity = depot })
  frame.destroy()
  assert(logistics.set_request(depot, nil))
end

local function check_storage_panel(player, surface)
  local function storage_depot(x)
    local depot = surface.create_entity({
      name = "jatz-storage-depot",
      position = { x, 0 },
      force = player.force,
    })
    logistics.add(depot)
    return depot
  end
  local collector, built = storage_depot(-8), storage_depot(-16)
  script.get_event_handler(defines.events.on_gui_opened)({ player_index = player.index, entity = collector })
  local frame = player.gui.relative.jatz_request_frame
  local inner = frame.children[1]
  local priority, robots = inner.section_network.priority_row, inner.section_network.jatz_depot_robot_access
  assert(
    not inner.section_request and inner.section_freighters.freighter_row.jatz_request_freighters,
    "storage fleet panel"
  )
  assert(priority.jatz_depot_priority_value.caption == "5" and robots.state == false, "storage panel defaults")
  assert(not (logistics.settings_tags(collector) or {}).jatz_priority, "default storage priority tag")
  priority.jatz_depot_priority.slider_value = 8
  script.get_event_handler(defines.events.on_gui_value_changed)({
    player_index = player.index,
    element = priority.jatz_depot_priority,
  })
  robots.state = true
  script.get_event_handler(defines.events.on_gui_checked_state_changed)({
    player_index = player.index,
    element = robots,
  })
  local row = inner.section_network.storage_filter_row
  assert(#row.children == 4)
  local pick = row.jatz_storage_filter_4
  local changed = script.get_event_handler(defines.events.on_gui_elem_changed)
  pick.elem_value = { name = "stone" }
  changed({ player_index = player.index, element = pick })
  assert(collector.insert({ name = FREIGHTER, count = 3 }) == 3)
  local cargo_plan = assert(surface.create_entity({
    name = "item-request-proxy",
    position = collector.position,
    force = player.force,
    target = collector,
    modules = {
      {
        id = { name = FREIGHTER, quality = "normal" },
        items = { in_inventory = { { inventory = defines.inventory.chest, stack = 1, count = 1 } } },
      },
    },
  }))
  assert(logistics.match_freighters(collector, 2) == 2, "storage cargo was counted in the fleet")
  assert(cargo_plan.valid and cargo_plan.proxy_target == collector, "storage cargo plan was redirected to the fleet")
  local tags = logistics.settings_tags(collector)
  assert(tags.jatz_priority == 8 and tags.jatz_robot_access and tags.jatz_freighters == 2, "storage settings tags")
  assert(tags.jatz_storage_filters[4].name == "stone", "storage filter chooser did not update settings")
  local holder = game.create_inventory(1)
  holder.insert({ name = "blueprint" })
  local blueprint = holder[1]
  local mapping = blueprint.create_blueprint({
    surface = surface,
    force = player.force,
    area = collector.selection_box,
  })
  logistics.setup_blueprint(blueprint, mapping)
  local captured = blueprint.get_blueprint_entities()[1].tags
  assert(captured.jatz_storage_filters["4"].name == "stone", "blueprint did not capture the sparse filter")
  logistics.apply_tags(built, captured)
  holder.destroy()
  assert(logistics.settings_tags(built).jatz_storage_filters[4].name == "stone", "storage filter was not restored")
  assert(logistics.get_priority(built) == 8 and logistics.requested_freighters(built) == 2)
  assert(built.get_logistic_point()[1].enabled, "storage robot access was not restored")
  logistics.set_priority(built, 1)
  logistics.on_entity_settings_pasted({ source = collector, destination = built })
  assert(logistics.get_priority(built) == 8, "storage priority was not pasted")
  pick.elem_value = nil
  changed({ player_index = player.index, element = pick })
  logistics.on_entity_settings_pasted({ source = collector, destination = built })
  assert(not logistics.settings_tags(built).jatz_storage_filters, "pasting empty storage filters did not clear them")
  local intake = surface.find_entities_filtered({
    name = logistics.storage_intake,
    position = collector.position,
    radius = 0.1,
  })[1]
  assert(intake.insert({ name = "stone", count = 5 }) == 5)
  local mined = game.create_inventory(10)
  logistics.on_depot_mined({ entity = collector, buffer = mined })
  assert(mined.get_item_count("stone") == 5 and not intake.valid, "mining lost staged deliveries")
  mined.destroy()
  script.get_event_handler(defines.events.on_gui_closed)({ player_index = player.index, entity = collector })
  frame.destroy()
end

local function check_ghost_panels(player, surface)
  local character = player.character
  assert(player.teleport({ -4, -12 }, surface))
  player.set_controller({ type = defines.controllers.remote, surface = surface, position = { 0, -12 } })
  local function ghost(name, position, tags)
    return assert(surface.create_entity({
      name = "entity-ghost",
      inner_name = name,
      position = position,
      force = player.force,
      tags = tags,
    }))
  end
  local function open(entity)
    player.opened = entity -- The engine raises on_gui_opened for the ghost.
    local frame = player.gui.relative.jatz_request_frame
    assert(frame and frame.anchor.ghost_mode == "only_ghosts", "depot ghost did not open its settings panel")
    return frame.children[1]
  end
  local function edit(element, event, property, value)
    element[property] = value
    script.get_event_handler(defines.events[event])({
      player_index = player.index,
      element = element,
      text = property == "text" and value or nil,
    })
  end
  local inventory = game.create_inventory(1)
  local blueprint = inventory[1]
  blueprint.set_stack({ name = "blueprint" })
  local function place(entries, position)
    blueprint.set_blueprint_entities(entries)
    local depot, overlay
    for _, planned in pairs(blueprint.build_blueprint({ surface = surface, force = player.force, position = position })) do
      if planned.ghost_name == "jatz-request-depot" then
        depot = planned
      elseif planned.ghost_name == "jatz-depot-settings" then
        overlay = planned
      end
    end
    return assert(depot), overlay
  end
  local request, overlay = place({
    {
      entity_number = 1,
      name = "jatz-request-depot",
      position = { 0.5, 0.5 },
      tags = { jatz_request = { item = "copper-plate", count = 10 }, jatz_freighters = 6, fixture_tag = true },
    },
    {
      entity_number = 2,
      name = "jatz-depot-settings",
      position = { 0.5, 0.5 },
      tags = { jatz_settings_of = "jatz-request-depot" },
      control_behavior = {
        decider_conditions = {
          conditions = {
            { first_signal = { type = "item", name = "copper-plate" }, comparator = "=", constant = 20 },
            { comparator = "=", constant = 0 },
          },
          outputs = {},
        },
      },
    },
  }, { -4, -8 })
  assert(overlay and overlay.valid, "script placement did not leave a settings ghost")
  local inner = open(request)
  local row = inner.section_request.request_row
  assert(row.jatz_request_item.elem_value == "copper-plate" and row.jatz_request_count.text == "20")
  assert(
    inner.section_freighters.freighter_row.jatz_ghost_freighters.text == "0"
      and request.tags.jatz_freighters == 0
      and not overlay.valid,
    "an explicit zero in the overlay did not replace the previous fleet target"
  )
  edit(row.jatz_request_count, "on_gui_text_changed", "text", "37")
  -- Another player's panel may still show the amount from before this edit.
  row.jatz_request_count.text = "20"
  edit(row.jatz_request_item, "on_gui_elem_changed", "elem_value", "iron-plate")
  assert(row.jatz_request_count.text == "37", "changing the item overwrote the latest request amount")
  edit(inner.section_request.jatz_request_from_buffers, "on_gui_checked_state_changed", "state", true)
  local rules = inner.section_rules
  edit(rules.jatz_request_full_loads, "on_gui_checked_state_changed", "state", false)
  edit(rules.minimum_load_row.jatz_request_minimum_load_count, "on_gui_text_changed", "text", "5")
  edit(inner.section_freighters.freighter_row.jatz_ghost_freighters, "on_gui_text_changed", "text", "3")
  assert(request.tags.fixture_tag and not surface.find_entity(request.ghost_name, request.position))
  player.opened = nil
  row = open(request).section_request.request_row
  assert(row.jatz_request_item.elem_value == "iron-plate" and row.jatz_request_count.text == "37")

  local legacy_quality = script.active_mods.quality and "rare" or "normal"
  local legacy = place({
    {
      entity_number = 1,
      name = "jatz-request-depot",
      position = { 0.5, 0.5 },
      quality = legacy_quality,
      items = {
        {
          id = { name = FREIGHTER, quality = "normal" },
          items = { in_inventory = { { inventory = defines.inventory.chest, stack = 0, count = 5 } } },
        },
      },
    },
  }, { -11, -8 })
  assert(legacy.quality.name == legacy_quality, "blueprint did not place the intended depot quality")
  inner = open(legacy)
  local fleet = inner.section_freighters.freighter_row.jatz_ghost_freighters
  assert(fleet.text == "5", "legacy blueprint's fleet count was lost from the panel")
  edit(fleet, "on_gui_text_changed", "text", "2")
  row = inner.section_request.request_row
  edit(row.jatz_request_item, "on_gui_elem_changed", "elem_value", "iron-plate")
  edit(row.jatz_request_count, "on_gui_text_changed", "text", "1000000")
  script.get_event_handler(defines.events.on_gui_confirmed)({
    player_index = player.index,
    element = row.jatz_request_count,
  })
  local planned_count = tonumber(row.jatz_request_count.text)
  assert(planned_count < 1000000 and legacy.tags.jatz_request.count == planned_count, "ghost request exceeded capacity")
  edit(inner.section_rules.jatz_request_full_loads, "on_gui_checked_state_changed", "state", true)
  inventory.destroy()

  local tank = ghost("jatz-liquid-buffer-depot", { 5.5, -8.5 })
  inner = open(tank)
  row = inner.section_request.request_row
  edit(row.jatz_request_item, "on_gui_elem_changed", "elem_value", "water")
  edit(row.jatz_request_count, "on_gui_text_changed", "text", "0")
  row.jatz_request_count.text = "42"
  edit(row.jatz_request_item, "on_gui_elem_changed", "elem_value", "light-oil")
  assert(row.jatz_request_count.text == "0", "changing the fluid overwrote a saved zero amount")
  edit(row.jatz_request_item, "on_gui_elem_changed", "elem_value", "water")
  edit(row.jatz_request_count, "on_gui_text_changed", "text", "42")
  edit(inner.section_network.priority_row.jatz_depot_priority, "on_gui_value_changed", "slider_value", 7)
  edit(inner.section_rules.jatz_request_freighter_storage, "on_gui_checked_state_changed", "state", true)
  local circuit = inner.section_circuit
  edit(
    circuit.condition_row.jatz_circuit_first,
    "on_gui_elem_changed",
    "elem_value",
    { type = "fluid", name = "water" }
  )
  -- Simulate the controls of a second player whose panel still has the old signal.
  circuit.condition_row.jatz_circuit_first.elem_value = nil
  local constant = circuit.condition_row.jatz_circuit_constant
  edit(constant, "on_gui_text_changed", "text", "6")
  edit(constant, "on_gui_text_changed", "text", "-")
  assert(constant.text == "-", "an unfinished constant should remain visible while typing")
  script.get_event_handler(defines.events.on_gui_confirmed)({ player_index = player.index, element = constant })
  assert(constant.text == "6", "confirming an unfinished constant did not restore the saved value")
  edit(circuit.circuit_mode_row.jatz_circuit_mode_contents, "on_gui_checked_state_changed", "state", true)
  edit(circuit.circuit_row.jatz_circuit_enabled, "on_gui_checked_state_changed", "state", true)

  local collector = ghost("jatz-storage-depot", { -7.5, -15.5 }, {
    jatz_storage_filters = { { name = "copper-plate" } },
  })
  local filters = open(collector).section_network.storage_filter_row
  assert(filters.jatz_storage_filter_1.elem_value.name == "copper-plate", "storage ghost lost its filter tag")
  edit(filters.jatz_storage_filter_1, "on_gui_elem_changed", "elem_value", nil)
  edit(filters.jatz_storage_filter_4, "on_gui_elem_changed", "elem_value", { name = "stone" })
  assert(collector.tags.jatz_storage_filters["4"].name == "stone" and not collector.tags.jatz_storage_filters["1"])

  player.opened = nil
  player.set_controller({ type = defines.controllers.character, character = character })

  local function build(entity)
    local depot = { name = entity.ghost_name, quality = entity.quality.name }
    local position = entity.position
    player.cursor_stack.set_stack(depot)
    player.build_from_cursor({ position = position, direction = entity.direction })
    return assert(surface.find_entity(depot, position), "player did not build the depot ghost")
  end
  local built = build(request)
  local configured = remote.call(REMOTE, "get_request", built)
  assert(configured.item == "iron-plate" and configured.count == 37)
  assert(remote.call(REMOTE, "get_from_buffers", built) and remote.call(REMOTE, "requested_freighters", built) == 3)
  assert(remote.call(REMOTE, "get_minimum_load", built) == 5 and not remote.call(REMOTE, "get_full_loads", built))
  local legacy_built = build(legacy)
  local built_filters = remote.call(REMOTE, "get_storage_filters", build(collector))
  assert(built_filters[4].name == "stone" and not built_filters[1], "storage ghost edit did not survive construction")
  assert(remote.call(REMOTE, "requested_freighters", legacy_built) == 2, "edited fleet lost to legacy requests")
  assert(remote.call(REMOTE, "get_full_loads", legacy_built), "ghost full-loads edit did not survive construction")
  local capacity = #legacy_built.get_inventory(defines.inventory.chest) * prototypes.item["iron-plate"].stack_size
  assert(
    planned_count == capacity and remote.call(REMOTE, "get_request", legacy_built).count == planned_count,
    "ghost and built inventory limits differ"
  )

  local port = assert(surface.create_entity({ name = "roboport", position = { 10, -12 }, force = player.force }))
  port.get_inventory(defines.inventory.roboport_robot).insert({ name = "construction-robot", count = 1 })
  surface.create_entity({ name = "electric-energy-interface", position = { 14, -12 }, force = player.force })
  surface.create_entity({ name = "medium-electric-pole", position = { 12.5, -9.5 }, force = player.force })
  local chest =
    assert(surface.create_entity({ name = "storage-chest", position = { 8.5, -15.5 }, force = player.force }))
  chest.insert({ name = tank.ghost_name, count = 1 })
  storage.ghost_depot_position = tank.position
end

-- A Blueprint Sandboxes force lab has neither a planet nor a platform. Without
-- the optional mod even a lookalike surface must keep the ordinary fleet.
local function check_lab_slot(player)
  local lab = game.create_surface("bpsb-lab-f-player", { width = 64, height = 64 })
  lab.generate_with_lab_tiles = true
  lab.request_to_generate_chunks({ 0, 0 }, 2)
  lab.force_generate_chunk_requests()
  lab.set_tiles({ { name = "space-platform-foundation", position = { 8, 0 } } })
  lab.set_tiles({ { name = "jatz-magnetic-road", position = { 8, 0 } } })
  local depot = lab.create_entity({ name = "jatz-request-depot", position = { 8.5, -1.5 }, force = player.force })
  logistics.add(depot)
  local expected = script.active_mods["blueprint-sandboxes"] and "jatz-truss-freighter" or FREIGHTER
  local event = { player_index = player.index, entity = depot }
  script.get_event_handler(defines.events.on_gui_opened)(event)
  local frame = player.gui.relative.jatz_request_frame
  local slot = frame.children[1].section_freighters.freighter_row.jatz_request_freighters
  assert(slot.sprite == "item/" .. expected and slot.elem_tooltip.name == expected, "wrong lab freighter icon")
  local click = { player_index = player.index, element = slot, button = defines.mouse_button_type.right }
  local handle = script.get_event_handler(defines.events.on_gui_click)
  player.clear_cursor()
  script.get_event_handler(defines.events.on_gui_hover)(click)
  script.get_event_handler("jatz-pipette")(click)
  assert(player.cursor_ghost.name.name == expected, "wrong lab pipette ghost")
  handle(click)
  local proxy = lab.find_entities_filtered({ name = "item-request-proxy" })[1]
  assert(proxy.item_requests[1].name == expected and proxy.item_requests[1].count == 1, "wrong lab robot order")
  player.clear_cursor()
  player.cursor_stack.set_stack({ name = expected, count = 2 })
  handle(click)
  assert(player.cursor_stack.count == 1 and logistics.freighter_counts(depot) == 1, "lab slot rejected a freighter")
  assert(logistics.requested_freighters(depot) == 0, "manual insertion did not satisfy the lab request")
  script.get_event_handler(defines.events.on_gui_closed)(event)
  frame.destroy()
end

script.on_event(defines.events.on_tick, function(event)
  local player = game.get_player(1)
  if not player then
    return
  end
  if event.tick == 1 then
    local surface = game.create_surface("drop-check", { width = 64, height = 64 })
    surface.generate_with_lab_tiles = true
    surface.request_to_generate_chunks({ 0, 0 }, 2)
    surface.force_generate_chunk_requests()
    check_storage_panel(player, surface)
    check_ghost_panels(player, surface)
    local pockets, cursor = player.get_main_inventory(), player.cursor_stack
    pockets.clear()
    if prototypes.item["jatz-truss-freighter"] then
      check_lab_slot(player)
    end
    cursor.set_stack({ name = FREIGHTER, count = 5 })
    local function drop(entity, item)
      gui.on_player_main_inventory_changed({ player_index = 1 }) -- Count before the drop.
      assert(entity.insert({ name = item, count = 1 }) == 1)
      cursor.count = cursor.count - 1
      gui.on_player_main_inventory_changed({ player_index = 1, entity = entity })
    end
    for index, role in ipairs({ "request", "buffer" }) do
      local target = surface.create_entity({
        name = "jatz-" .. role .. "-depot",
        position = { index * 8, 0 },
        force = player.force,
      })
      logistics.add(target)
      check_quantity(player, target)
      assert(logistics.match_freighters(target, 2) == 2)
      drop(target, FREIGHTER)
      assert(logistics.freighter_counts(target) == 1, "Z drop did not reach " .. role .. " slot")
      assert(logistics.requested_freighters(target) == 1, "Z drop did not trim robot request")
      local chest = target.get_inventory(defines.inventory.chest)
      assert(chest.get_item_count(FREIGHTER) == 0, "freighter exposed to inserters")
      gui.on_player_cursor_stack_changed({ player_index = 1 })
      assert(logistics.freighter_counts(target) == 1, "delayed event counted the drop twice")
      -- Other items stay cargo, even when a freighter was already left in the chest.
      chest.insert({ name = FREIGHTER, count = 1 })
      cursor.set_stack({ name = "iron-plate", count = 2 })
      drop(target, "iron-plate")
      assert(chest.get_item_count(FREIGHTER) == 1 and chest.get_item_count("iron-plate") == 1)
      chest.clear()
      for _ = 1, 99 do
        cursor.set_stack({ name = FREIGHTER, count = 1 })
        assert(logistics.put_freighters(target, cursor, 1) == 1)
      end
      cursor.set_stack({ name = FREIGHTER, count = 3 })
      local before = pockets.get_item_count(FREIGHTER)
      drop(target, FREIGHTER)
      assert(logistics.freighter_counts(target) == 100 and pockets.get_item_count(FREIGHTER) == before + 1)
      assert(chest.get_item_count(FREIGHTER) == 0, "overflow left for inserters")
      -- Dispatch saw leftovers while the fleet was full. An inserter takes some or all,
      -- then the player makes room and drops one before the next dispatch.
      for removed = 1, 2 do
        assert(chest.insert({ name = FREIGHTER, count = 2 }) == 2)
        logistics.on_tick()
        assert(chest.remove({ name = FREIGHTER, count = removed }) == removed)
        cursor.clear()
        assert(logistics.take_freighters(target, cursor, 1) == 1)
        cursor.set_stack({ name = FREIGHTER, count = 3 })
        drop(target, FREIGHTER)
        assert(logistics.freighter_counts(target) == 100, "a removed leftover masked the Z drop")
        assert(chest.get_item_count(FREIGHTER) == 2 - removed, "Z drop consumed an existing leftover")
        gui.on_player_cursor_stack_changed({ player_index = 1 })
        assert(chest.get_item_count(FREIGHTER) == 2 - removed, "delayed event consumed a leftover")
        chest.clear()
      end
      local inserter = surface.create_entity({
        name = "burner-inserter",
        position = { index * 8, -2 },
        direction = defines.direction.south,
        force = player.force,
      })
      if inserter.pickup_position.y < -2 then
        inserter.direction = defines.direction.north
      end
      inserter.get_fuel_inventory().insert({ name = "coal", count = 5 })
      local output =
        surface.create_entity({ name = "wooden-chest", position = { index * 8, -3 }, force = player.force })
      storage.outputs = storage.outputs or {}
      storage.outputs[index] = output
      if index == 1 then
        -- A freighter requested as cargo stays cargo.
        assert(logistics.set_request(target, FREIGHTER, 10))
        drop(target, FREIGHTER)
        assert(chest.get_item_count(FREIGHTER) == 1 and logistics.freighter_counts(target) == 100)
      end
    end
  elseif event.tick >= 180 then
    local built = player.surface.find_entity("jatz-liquid-buffer-depot", storage.ghost_depot_position)
    if not built then
      return
    end
    local request = remote.call(REMOTE, "get_request", built)
    assert(request.item == "water" and request.count == 42, "robot-built depot lost its fluid request")
    assert(remote.call(REMOTE, "get_priority", built) == 7 and remote.call(REMOTE, "get_freighter_storage", built))
    local circuit = remote.call(REMOTE, "get_circuit", built)
    assert(
      circuit.enabled
        and circuit.mode == "contents"
        and circuit.condition.first_signal
        and circuit.condition.first_signal.name == "water"
        and circuit.condition.constant == 6,
      "a stale panel overwrote the saved circuit signal"
    )
    for index, output in pairs(storage.outputs) do
      local expected = index == 1 and 1 or 0 -- The request depot's cargo, never its internal fleet.
      assert(output.get_inventory(defines.inventory.chest).get_item_count(FREIGHTER) == expected)
    end
    helpers.write_file("jatz-drop-check.json", helpers.table_to_json({ passed = true }))
    script.finish_test(true)
  end
end)
