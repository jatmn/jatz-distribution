-- SPDX-License-Identifier: LGPL-3.0-only
-- The engine cannot raise on_player_dropped_item_into_entity by script. Supply its payload to
-- the production handler after moving one real item; control-events.lua checks the event wiring.
-- Real inventories and a burner inserter check that nothing remains available for extraction.
local gui = require("__jatz-distribution__/scripts/request-gui")
local logistics = require("__jatz-distribution__/scripts/logistics")
local FREIGHTER = logistics.freighter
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
  logistics.apply_tags(built, tags)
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

script.on_event(defines.events.on_tick, function(event)
  local player = game.get_player(1)
  if not player then
    return
  end
  if event.tick == 1 then
    local surface = game.create_surface("drop-check", { width = 64, height = 64 })
    surface.request_to_generate_chunks({ 0, 0 }, 2)
    surface.force_generate_chunk_requests()
    check_storage_panel(player, surface)
    local pockets, cursor = player.get_main_inventory(), player.cursor_stack
    pockets.clear()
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
  elseif event.tick == 180 then
    for index, output in pairs(storage.outputs) do
      local expected = index == 1 and 1 or 0 -- The request depot's cargo, never its internal fleet.
      assert(output.get_inventory(defines.inventory.chest).get_item_count(FREIGHTER) == expected)
    end
    helpers.write_file("jatz-drop-check.json", helpers.table_to_json({ passed = true }))
    script.finish_test(true)
  end
end)
