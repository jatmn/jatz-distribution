-- SPDX-License-Identifier: LGPL-3.0-only
-- An open depot panel follows settings changed outside it. Run by tests/lua/control-events.lua.
-- Refresh used to update some controls and leave others, so the next edit wrote the stale value
-- back: the quality row (#94), the load rules (#159), and ghost panels (#161). The item chooser
-- and the circuit editor stayed stale on main after those fixes. A zero freighter count still
-- updates the line (0 is a count).
return function(h)
  local depot, fire, check, element, nth = h.depot, h.fire, h.check, h.element, h.nth
  local logistics = require("scripts.logistics")
  local relative = element()
  local player = { index = 42, valid = true, gui = { relative = relative }, get_main_inventory = function() end }
  game.get_player = function()
    return player
  end
  storage.request_gui = {}

  local entity = depot(860)
  entity.name = "jatz-request-depot"
  fire("on_built_entity", { entity = entity })
  fire("on_gui_opened", { player_index = 42, entity = entity })
  local frame = relative.jatz_request_frame
  local inner = frame.children[1]
  local row = inner.section_request.request_row
  local chooser = row.jatz_request_item
  assert(logistics.set_request(entity, "wood", 12))
  nth[30]()
  check(
    "an open panel follows an item set outside it",
    relative.jatz_request_frame == frame and chooser.elem_value == "wood" and row.jatz_request_count.text == "12"
  )

  local circuit = inner.section_circuit
  local constant = circuit.condition_row.jatz_circuit_constant
  assert(logistics.set_circuit(entity, true, {
    first_signal = { type = "virtual", name = "signal-A" },
    comparator = ">",
    constant = 4,
  }, "network"))
  nth[30]()
  check(
    "and follows a circuit set outside it",
    circuit.circuit_row.jatz_circuit_enabled.state
      and circuit.condition_row.jatz_circuit_first.elem_value.name == "signal-A"
      and constant.text == "4"
  )
  constant.text = "-"
  fire("on_gui_text_changed", { player_index = 42, element = constant, text = "-" })
  nth[30]()
  check("a circuit constant being typed is left alone", constant.text == "-")
  game.tick = game.tick + 120
  nth[30]()
  check("after typing stops the circuit constant shows the saved number", constant.text == "0")

  constant.text = "7"
  fire("on_gui_text_changed", { player_index = 42, element = constant, text = "7" })
  assert(logistics.set_circuit(entity, true, {
    first_signal = { type = "virtual", name = "signal-A" },
    comparator = ">",
    constant = 42,
  }, "network"))
  nth[30]()
  local comparator = circuit.condition_row.jatz_circuit_comparator
  comparator.selected_index = 1
  fire("on_gui_selection_state_changed", { player_index = 42, element = comparator })
  local saved = logistics.get_circuit(entity)
  check(
    "editing the comparator keeps a constant saved while the old draft is still showing",
    constant.text == "7" and saved.condition.constant == 42 and saved.condition.comparator == "<"
  )

  -- The game reads an item signal back with no type, and normal quality left out. The stored
  -- signal has type "item". Refresh must not write the chooser again for that same signal.
  local shown = { name = "iron-plate" }
  local first = circuit.condition_row.jatz_circuit_first
  first.elem_value = shown
  assert(logistics.set_circuit(entity, true, {
    first_signal = { type = "item", name = "iron-plate" },
    comparator = "<",
    constant = 42,
  }, "network"))
  nth[30]()
  nth[30]()
  check("an item signal read back without a type is not written again", first.elem_value == shown)
  shown = { name = "iron-plate", quality = "normal" }
  first.elem_value = shown
  nth[30]()
  check("normal quality filled in by the game matches a stored signal without one", first.elem_value == shown)

  local saved_counts = logistics.freighter_counts
  logistics.freighter_counts = function()
    return 0, 4, 100
  end
  nth[30]()
  local caption = inner.section_freighters.freighter_row.jatz_request_freighters_label.caption
  check(
    "an empty freighter slot still shows how many are out",
    type(caption) == "table" and caption[2][1] == "jatz-gui.freighters-out" and caption[2][2] == 4
  )
  logistics.freighter_counts = saved_counts

  local provider = {
    valid = true,
    name = "entity-ghost",
    type = "entity-ghost",
    ghost_name = "jatz-provider-depot",
    ghost_type = "logistic-container",
    insert_plan = {},
    tags = { jatz_priority = 2 },
  }
  fire("on_gui_opened", { player_index = 42, entity = provider })
  frame = relative.jatz_request_frame
  local slider = frame.children[1].section_network.priority_row.jatz_depot_priority
  check("a provider ghost opens at its priority", slider.slider_value == 2)
  provider.tags.jatz_priority = 9
  nth[30]()
  check(
    "and the open ghost panel follows a priority set outside it",
    relative.jatz_request_frame == frame and slider.slider_value == 9
  )

  local force = {
    index = 99,
    technologies = setmetatable({}, {
      __index = function()
        return { researched = false, level = 1 }
      end,
    }),
  }
  local request_ghost = {
    valid = true,
    name = "entity-ghost",
    type = "entity-ghost",
    ghost_name = "jatz-request-depot",
    ghost_type = "container",
    quality = { name = "normal" },
    force = force,
    position = { x = 1.5, y = 1.5 },
    surface = {
      find_entities_filtered = function()
        return {}
      end,
    },
    insert_plan = {},
    ghost_prototype = {
      get_inventory_size = function()
        return 48
      end,
    },
    tags = {
      jatz_request = { item = "iron-plate", count = 20 },
      jatz_from_buffers = false,
      jatz_freighters = 1,
    },
  }
  fire("on_gui_opened", { player_index = 42, entity = request_ghost })
  frame = relative.jatz_request_frame
  inner = frame.children[1]
  local from_buffers = inner.section_request.jatz_request_from_buffers
  local fleet = inner.section_freighters.freighter_row.jatz_ghost_freighters
  check("a request ghost opens with its request and fleet", fleet.text == "1" and from_buffers.state == false)
  request_ghost.tags.jatz_request = { item = "wood", count = 8 }
  request_ghost.tags.jatz_from_buffers = true
  request_ghost.tags.jatz_freighters = 6
  nth[30]()
  check(
    "and follows tags changed outside it without being rebuilt",
    relative.jatz_request_frame == frame
      and inner.section_request.request_row.jatz_request_item.elem_value == "wood"
      and inner.section_request.request_row.jatz_request_count.text == "8"
      and from_buffers.state
      and fleet.text == "6"
  )
  storage.request_gui = {}
end
