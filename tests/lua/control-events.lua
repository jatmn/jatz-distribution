-- SPDX-License-Identifier: LGPL-3.0-only
-- control.lua's event wiring for depot roads, against a small fake of the Factorio runtime: the
-- real control.lua registers its handlers on a fake `script`, and this fires the game's events
-- at them (building, turning, removing a depot; a player placing or mining a tile over its road;
-- a script setting tiles), so a handler that is missing or routes to the wrong place fails here.
-- Run from the repository root with Lua 5.2 (tools/test_mod_setup.py does): lua5.2 tests/lua/control-events.lua
package.path = "./?.lua;" .. package.path

local handlers = {}
-- Event names used by this harness, verified against Factorio 2.1.25 runtime-api.json.
local EVENTS = {}
for _, name in ipairs({
  "on_ai_command_completed",
  "on_built_entity",
  "on_cancelled_deconstruction",
  "on_entity_cloned",
  "on_entity_died",
  "on_entity_settings_pasted",
  "on_force_created",
  "on_force_reset",
  "on_forces_merged",
  "on_gui_checked_state_changed",
  "on_gui_click",
  "on_gui_closed",
  "on_gui_confirmed",
  "on_gui_elem_changed",
  "on_gui_hover",
  "on_gui_inventory_action",
  "on_gui_leave",
  "on_gui_opened",
  "on_gui_selected_tab_changed",
  "on_gui_selection_state_changed",
  "on_gui_text_changed",
  "on_gui_value_changed",
  "on_lua_shortcut",
  "on_marked_for_deconstruction",
  "on_object_destroyed",
  "on_player_built_tile",
  "on_player_changed_force",
  "on_player_cursor_stack_changed",
  "on_player_dropped_item_into_entity",
  "on_player_flipped_entity",
  "on_player_main_inventory_changed",
  "on_player_mined_entity",
  "on_player_mined_tile",
  "on_player_rotated_entity",
  "on_player_setup_blueprint",
  "on_pre_build",
  "on_pre_player_mined_item",
  "on_redo_applied",
  "on_research_finished",
  "on_research_reversed",
  "on_robot_built_entity",
  "on_robot_built_tile",
  "on_robot_mined_entity",
  "on_robot_mined_tile",
  "on_robot_pre_mined",
  "on_script_path_request_finished",
  "on_selected_entity_changed",
  "on_space_platform_built_entity",
  "on_space_platform_built_tile",
  "on_space_platform_mined_entity",
  "on_space_platform_mined_tile",
  "on_space_platform_pre_mined",
  "on_technology_effects_reset",
  "on_tick",
  "on_undo_applied",
  "script_raised_built",
  "script_raised_destroy",
  "script_raised_revive",
  "script_raised_set_tiles",
}) do
  EVENTS[name] = name
end
defines = setmetatable({
  direction = { north = 0, east = 4, south = 8, west = 12 },
  inventory = { chest = 1 },
  target_type = { entity = 1 },
  behavior_result = { in_progress = 0, fail = 1, success = 2, deleted = 3 },
  command = { go_to_location = 1, stop = 2 },
  distraction = { none = 0 },
  -- Events are identified by name here.
  events = setmetatable(EVENTS, {
    __index = function(_, name)
      error("unknown Factorio 2.1 event: " .. name)
    end,
  }),
}, {
  __index = function(_, name)
    return setmetatable({}, {
      __index = function(_, key)
        return name .. "." .. key
      end,
    })
  end,
})
-- defines.relative_gui_type as Factorio 2.1 has it (runtime-api.json, api_version 6): a name it
-- doesn't have (storage_tank_gui was removed in 2.1) is an error here, as it is in game, rather than
-- a made-up value.
local RELATIVE_GUI_TYPES = {
  "accumulator_gui",
  "achievement_gui",
  "additional_entity_info_gui",
  "admin_gui",
  "agriculture_tower_gui",
  "alerts_config_gui",
  "arithmetic_combinator_gui",
  "armor_gui",
  "assembling_machine_gui",
  "assembling_machine_select_recipe_gui",
  "asteroid_collector_gui",
  "beacon_gui",
  "blueprint_book_gui",
  "blueprint_library_gui",
  "blueprint_setup_gui",
  "boiler_gui",
  "bonus_gui",
  "burner_equipment_gui",
  "car_gui",
  "cargo_landing_pad_gui",
  "constant_combinator_gui",
  "container_gui",
  "controller_gui",
  "decider_combinator_gui",
  "deconstruction_item_gui",
  "display_panel_gui",
  "electric_energy_interface_equipment_gui",
  "electric_energy_interface_gui",
  "electric_network_gui",
  "entity_variations_gui",
  "entity_with_energy_source_gui",
  "equipment_grid_gui",
  "furnace_gui",
  "generic_on_off_entity_gui",
  "ghost_picker_gui",
  "global_electric_network_gui",
  "heat_interface_gui",
  "heat_pipe_gui",
  "infinity_pipe_gui",
  "inserter_gui",
  "item_with_inventory_gui",
  "lab_gui",
  "lamp_gui",
  "linked_container_gui",
  "loader_gui",
  "logistic_gui",
  "market_gui",
  "mining_drill_gui",
  "other_player_gui",
  "permissions_gui",
  "pick_stop_gui",
  "pipe_gui",
  "power_switch_gui",
  "production_gui",
  "programmable_speaker_gui",
  "proxy_container_gui",
  "pump_gui",
  "radar_gui",
  "rail_signal_base_gui",
  "reactor_gui",
  "resource_entity_gui",
  "roboport_gui",
  "rocket_silo_gui",
  "script_inventory_gui",
  "selector_combinator_gui",
  "server_config_gui",
  "space_platform_hub_gui",
  "spider_vehicle_gui",
  "splitter_gui",
  "standalone_character_gui",
  "tile_variations_gui",
  "tips_and_tricks_gui",
  "train_gui",
  "train_stop_gui",
  "trains_gui",
  "transport_belt_gui",
  "turret_gui",
  "upgrade_item_gui",
  "wall_gui",
}
defines.relative_gui_type = setmetatable({}, {
  __index = function(_, key)
    error("FAILED: defines.relative_gui_type has no " .. tostring(key) .. " in Factorio 2.1", 2)
  end,
})
for _, name in ipairs(RELATIVE_GUI_TYPES) do
  rawset(defines.relative_gui_type, name, "relative_gui_type." .. name)
end
-- defines.wire_connector_id as Factorio 2.1 has it (runtime-api.json 2.1.24); others are errors.
defines.wire_connector_id = setmetatable({}, {
  __index = function(_, key)
    error("FAILED: defines.wire_connector_id has no " .. tostring(key) .. " in Factorio 2.1", 2)
  end,
})
for _, name in ipairs({
  "circuit_green",
  "circuit_red",
  "combinator_input_green",
  "combinator_input_red",
  "combinator_output_green",
  "combinator_output_red",
  "pole_copper",
  "power_switch_left_copper",
  "power_switch_right_copper",
}) do
  rawset(defines.wire_connector_id, name, "wire_connector_id." .. name)
end
-- defines.control_behavior's types and storage tank modes as Factorio 2.1 has them
-- (runtime-api.json 2.1.24); others are errors.
local function strict(what, names)
  local list = setmetatable({}, {
    __index = function(_, key)
      error("FAILED: " .. what .. " has no " .. tostring(key) .. " in Factorio 2.1", 2)
    end,
  })
  for _, name in ipairs(names) do
    rawset(list, name, what .. "." .. name)
  end
  return list
end
defines.entity_status_diode = strict("defines.entity_status_diode", { "green", "red", "yellow" })
defines.control_behavior = {
  type = strict("defines.control_behavior.type", {
    "accumulator",
    "agricultural_tower",
    "arithmetic_combinator",
    "artillery_turret",
    "assembling_machine",
    "asteroid_collector",
    "boiler",
    "cargo_landing_pad",
    "constant_combinator",
    "container",
    "decider_combinator",
    "display_panel",
    "furnace",
    "generic_on_off",
    "heat_pipe",
    "inserter",
    "lab",
    "lamp",
    "land_mine",
    "loader",
    "logistic_container",
    "mining_drill",
    "programmable_speaker",
    "proxy_container",
    "pump",
    "radar",
    "rail_chain_signal",
    "rail_signal",
    "reactor",
    "roboport",
    "rocket_silo",
    "selector_combinator",
    "single_fluid_box",
    "space_platform_hub",
    "splitter",
    "train_stop",
    "transport_belt",
    "turret",
    "wall",
  }),
  single_fluid_box = {
    exclusive_mode = strict(
      "defines.control_behavior.single_fluid_box.exclusive_mode",
      { "none", "send_contents", "send_segment_contents" }
    ),
  },
}
local nth = {}
-- The filters each event was registered with.
local filters = {}
-- control.lua's on_init and on_configuration_changed handlers.
local lifecycle = {}
script = {
  active_mods = {},
  on_event = function(event, handler, filter)
    handlers[event] = handler
    filters[event] = filter
  end,
  on_nth_tick = function(ticks, handler)
    nth[ticks] = handler
  end,
  on_init = function(handler)
    lifecycle.init = handler
  end,
  on_load = function() end,
  on_configuration_changed = function(handler)
    lifecycle.configuration_changed = handler
  end,
  register_on_object_destroyed = function() end,
}
remote = { add_interface = function() end }
local console = {}
commands = {
  add_command = function(name, _, handler)
    console[name] = handler
  end,
}
-- luacheck: globals settings
-- Settings, as Factorio gives them: an unknown name fails, as `settings.global[name].value` would
-- on nil in game, and a name of the other kind too.
local SETTINGS = { ["jatz-freighter-fuel-capacity"] = 20, ["jatz-freighter-fuel-per-tile"] = 10 }
local STARTUP = {
  ["jatz-default-item-request"] = 1,
  ["jatz-default-fluid-request"] = 1000,
  ["jatz-default-full-loads"] = false,
  ["jatz-buffer-priority-pull"] = false,
}
local function setting_kind(values, kind)
  return setmetatable({}, {
    __index = function(_, name)
      local value = values[name]
      if value == nil then
        error("FAILED: no " .. kind .. " setting " .. tostring(name), 2)
      end
      return { value = value }
    end,
  })
end
settings = { global = setting_kind(SETTINGS, "runtime-global"), startup = setting_kind(STARTUP, "startup") }
prototypes = {
  decorative = {},
  technology = {},
  item = {
    ["jatz-quinityn-freighter"] = { stack_size = 10, fuel_value = 0 },
    wood = { stack_size = 100, fuel_value = 2000000 },
    ["iron-plate"] = { stack_size = 100, fuel_value = 0 },
  },
  fluid = { water = { fuel_value = 0 } },
  -- As with one of the Mining Drones mods installed (tests/lua/logistics.lua checks without).
  entity = { ["mining-depot"] = { type = "assembling-machine" } },
  virtual_signal = {
    ["signal-A"] = {},
    ["signal-each"] = {},
    ["jatz-signal-requested"] = { localised_name = { "virtual-signal-name.jatz-signal-requested" } },
    ["jatz-signal-freighters"] = { localised_name = { "virtual-signal-name.jatz-signal-freighters" } },
    ["jatz-signal-freighters-wanted"] = { localised_name = { "virtual-signal-name.jatz-signal-freighters-wanted" } },
  },
  quality = {
    normal = { name = "normal", level = 0, default_multiplier = 1 },
    uncommon = { name = "uncommon", level = 1, default_multiplier = 1.3 },
  },
}

local tiles = {}
local function cell(x, y)
  local key = x .. "," .. y
  tiles[key] = tiles[key] or { name = "grass-1" }
  return tiles[key]
end
local surface = { index = 1 }
function surface.get_tile(x, y)
  local tile = cell(x, y)
  return {
    valid = true,
    name = tile.name,
    collides_with = function()
      return false
    end,
  }
end
function surface.set_tiles(list)
  for _, tile in ipairs(list) do
    cell(tile.position[1], tile.position[2]).name = tile.name
  end
end
function surface.get_hidden_tile(position)
  return cell(position[1], position[2]).hidden
end
function surface.set_hidden_tile(position, name)
  cell(position[1], position[2]).hidden = name
end
function surface.get_double_hidden_tile(position)
  return cell(position[1], position[2]).double
end
function surface.set_double_hidden_tile(position, name)
  cell(position[1], position[2]).double = name
end
-- The engine's flood fill: tiles named in `names` joined side by side to `position`'s.
function surface.get_connected_tiles(position, names)
  local wanted = {}
  for _, name in ipairs(names) do
    wanted[name] = true
  end
  local function road(x, y)
    local tile = tiles[x .. "," .. y]
    return tile and wanted[tile.name]
  end
  local found, seen, queue = {}, {}, { { position[1], position[2] } }
  while #queue > 0 do
    local x, y = table.unpack(table.remove(queue))
    local key = x .. "," .. y
    if not seen[key] and road(x, y) then
      seen[key] = true
      found[#found + 1] = { x = x, y = y }
      for _, step in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        queue[#queue + 1] = { x + step[1], y + step[2] }
      end
    end
  end
  return found
end
function surface.find_decoratives_filtered()
  return {}
end
function surface.find_entities_filtered()
  return {}
end
-- Entities scripts create: here, liquid depots' truck chests (ten empty stacks).
surface.created = {}
function surface.create_entity(spec)
  local stacks = {
    get_item_count_filtered = function()
      return 0
    end,
  }
  for index = 1, 10 do
    stacks[index] = { valid_for_read = false }
  end
  local grade = spec.quality
  local created = {
    valid = true,
    name = spec.name,
    position = spec.position,
    force = spec.force,
    surface = surface,
    quality = prototypes.quality[type(grade) == "table" and grade.name or grade or "normal"],
    get_inventory = function()
      return stacks
    end,
  }
  -- Called as the game's are, created.destroy() with no self.
  function created.destroy()
    created.valid = false
  end
  if spec.name == "jatz-fuel-depot-tank" then
    -- A Fuel depot's hidden tank, holding 300 water.
    created.direction = spec.direction
    created.held = { name = "water", amount = 300 }
    created.get_fluid = function(index)
      return index == 1 and created.held.amount > 0 and created.held or nil
    end
    created.get_fluid_capacity = function()
      return 25000
    end
    created.clear_fluid_inside = function()
      created.held.amount = 0
    end
  end
  surface.created[#surface.created + 1] = created
  return created
end

storage = {}
-- A one-slot script inventory, as far as the freighter slot's counts need.
local function script_inventory()
  local slot = { valid_for_read = false, count = 0 }
  -- As far as putting freighters into the slot needs: move `count` from `from` into this stack.
  function slot.transfer_stack(from, count)
    local moving = math.min(count or from.count, from.valid_for_read and from.count or 0)
    if moving <= 0 then
      return 0
    end
    slot.name = from.name
    slot.count = (slot.count or 0) + moving
    slot.valid_for_read = true
    from.count = from.count - moving
    if from.count <= 0 then
      from.count = 0
      from.valid_for_read = false
    end
    return moving
  end
  return {
    valid = true,
    [1] = slot,
    get_item_count = function()
      return slot.count
    end,
    -- An ItemFilter of any quality, as the freighter counts ask.
    get_item_count_filtered = function(filter)
      assert(type(filter) == "table" and filter.name and not filter.quality, "an item filter of any quality")
      return slot.name == filter.name and slot.count or 0
    end,
    -- Its freighters are all normal here.
    get_item_quality_counts = function(item)
      return slot.count > 0 and (item == nil or item == slot.name) and { normal = slot.count } or {}
    end,
    find_item_stack = function(item)
      local name = type(item) == "table" and item.name or item
      if slot.valid_for_read and slot.name == name then
        return slot, 1
      end
    end,
    is_empty = function()
      return slot.count == 0
    end,
    resize = function() end,
  }
end
game = { tick = 0, surfaces = { [1] = surface }, create_inventory = script_inventory }

require("control")

local next_unit = 0
local player_force = { name = "player", index = 1, technologies = {} }
-- A provider depot at (x + 0.5, 0.5): unrotated, its loading zone is the tile (x, 2).
local function depot(x)
  next_unit = next_unit + 1
  return {
    valid = true,
    name = "jatz-provider-depot",
    unit_number = next_unit,
    position = { x = x + 0.5, y = 0.5 },
    direction = defines.direction.north,
    surface = surface,
    surface_index = 1,
    force = player_force,
    force_index = 1,
    quality = prototypes.quality.normal,
    -- Its ground, where a click picks it.
    selection_box = { left_top = { x = x - 1, y = -1 }, right_bottom = { x = x + 2, y = 2 } },
    -- Marked for an upgrade only when a check sets `upgrade` ({ name, quality }).
    to_be_upgraded = function()
      return false
    end,
    -- No wires, so no control behavior either.
    get_circuit_network = function()
      return nil
    end,
    get_control_behavior = function()
      return nil
    end,
    to_be_deconstructed = function()
      return false
    end,
    get_inventory = function()
      -- An empty chest of 48 stacks.
      local chest = {
        get_item_count = function()
          return 0
        end,
        get_item_count_filtered = function()
          return 0
        end,
        get_contents = function()
          return {}
        end,
      }
      for index = 1, 48 do
        chest[index] = { valid_for_read = false }
      end
      return chest
    end,
  }
end

local function fire(event, data)
  local handler = handlers[event]
  if not handler then
    error("FAILED: control.lua handles no " .. event, 2)
  end
  data.name = event
  handler(data)
end

local function check(name, condition)
  if not condition then
    error("FAILED: " .. name, 2)
  end
  print("ok   " .. name)
end

local function removed(entity)
  entity.valid = false
  fire("on_object_destroyed", { type = defines.target_type.entity, useful_id = entity.unit_number })
end

do -- Built, then removed: road laid, then the ground back.
  cell(0, 2).name = "concrete"
  local entity = depot(0)
  fire("on_built_entity", { entity = entity })
  check("building a depot lays its road", cell(0, 2).name == "jatz-depot-road")
  removed(entity)
  check("removing it puts back the concrete", cell(0, 2).name == "concrete")
end

do -- Turned: the road follows the loading zone.
  local entity = depot(10)
  fire("on_built_entity", { entity = entity })
  entity.direction = defines.direction.east -- loading zone moves to (8, 0)
  fire("on_player_rotated_entity", { entity = entity })
  check("turning a depot lays road at its new loading zone", cell(8, 0).name == "jatz-depot-road")
  check("and puts back the ground at the old one", cell(10, 2).name == "grass-1")
  entity.direction = defines.direction.south -- loading zone moves to (10, -2)
  fire("on_player_flipped_entity", { entity = entity })
  check("flipping does the same", cell(10, -2).name == "jatz-depot-road" and cell(8, 0).name == "grass-1")
end

do -- A player places a tile over the depot's road: it stays when the depot goes.
  local entity = depot(20)
  fire("on_built_entity", { entity = entity })
  cell(20, 2).name = "stone-path"
  fire("on_player_built_tile", {
    surface_index = 1,
    tile = { name = "stone-path" },
    tiles = { { old_tile = { name = "jatz-depot-road" }, position = { x = 20, y = 2 } } },
  })
  check("the depot gives the spot up to the player", storage.depot_roads[entity.unit_number].phase == "released")
  removed(entity)
  check("a tile a player placed over depot road stays", cell(20, 2).name == "stone-path")
end

do -- A robot places one: the same.
  local entity = depot(25)
  fire("on_built_entity", { entity = entity })
  cell(25, 2).name = "concrete"
  fire("on_robot_built_tile", {
    surface_index = 1,
    tile = { name = "concrete" },
    tiles = { { old_tile = { name = "jatz-depot-road" }, position = { x = 25, y = 2 } } },
  })
  check("the depot gives the spot up to the robot's owner", storage.depot_roads[entity.unit_number].phase == "released")
  removed(entity)
  check("a tile a robot placed over depot road stays", cell(25, 2).name == "concrete")
end

do -- A player mines the depot's road: the concrete under it comes back, not just the hidden tile.
  local spot = cell(30, 2)
  spot.name, spot.hidden = "concrete", "grass-1"
  local entity = depot(30)
  fire("on_built_entity", { entity = entity })
  spot.name = "grass-1" -- mining reveals the hidden tile
  fire("on_player_mined_tile", {
    surface_index = 1,
    tiles = { { old_tile = { name = "jatz-depot-road" }, position = { x = 30, y = 2 } } },
  })
  check("mining the depot's road by hand puts back the concrete", spot.name == "concrete")
  check("and gives the spot up", storage.depot_roads[entity.unit_number].phase == "released")
  removed(entity)
  check("and removing the depot then leaves it", spot.name == "concrete")
end

do -- Another mod's script sets a tile over the depot's road: it stays when the depot goes.
  local entity = depot(40)
  fire("on_built_entity", { entity = entity })
  cell(40, 2).name = "refined-concrete"
  fire(
    "script_raised_set_tiles",
    { surface_index = 1, tiles = { { name = "refined-concrete", position = { 40, 2 } } } }
  )
  check("the depot gives the spot up to the script", storage.depot_roads[entity.unit_number].phase == "released")
  removed(entity)
  check("a tile a script set over depot road stays", cell(40, 2).name == "refined-concrete")
end

do -- A request depot mined by a player, robot or platform hands its freighters to the miner.
  for _, event in ipairs({ "on_player_mined_entity", "on_robot_mined_entity", "on_space_platform_mined_entity" }) do
    local entity = depot(50)
    entity.name = "jatz-request-depot"
    fire("on_built_entity", { entity = entity })
    local slot = { name = "jatz-quinityn-freighter", count = 4, valid_for_read = true }
    function slot.clear()
      slot.count, slot.valid_for_read = 0, false
    end
    storage.depots[entity.unit_number].trucks = { valid = true, [1] = slot, destroy = function() end }
    local received = 0
    local buffer = {
      insert = function(stack)
        received = received + stack.count
        return stack.count
      end,
    }
    fire(event, { entity = entity, buffer = buffer })
    check(event .. " hands the freighters to the miner", received == 4 and not slot.valid_for_read)
    removed(entity)
  end
end

do -- A depot replaced by itself at another quality (scripts/depot-upgrades.lua) carries on: robots
  -- or a platform carrying out an upgrade order (it is marked for an upgrade to the same depot), or
  -- a player placing it over itself from their cursor (on_pre_build there, that tick). Its record,
  -- request, freighters and robot access move to the new one; none are handed to the miner. A depot
  -- mined by a player holding one in their cursor, with no build there, is a removal.
  local logistics = require("scripts.logistics")
  local robot_access = require("scripts.robot-access")
  local saved = { get = robot_access.get, set = robot_access.set }
  local access = {}
  robot_access.get = function(entity)
    return access[entity.unit_number] or false
  end
  robot_access.set = function(entity, enabled)
    access[entity.unit_number] = enabled
  end
  local function upgraded(x, how)
    local old = depot(x)
    old.name = "jatz-request-depot"
    fire("on_built_entity", { entity = old })
    assert(logistics.set_request(old, "wood", 7))
    access[old.unit_number] = true
    local trucks = game.create_inventory(10)
    trucks[1].transfer_stack({ name = "jatz-quinityn-freighter", count = 3, valid_for_read = true })
    trucks[1].clear = function()
      trucks[1].count, trucks[1].valid_for_read = 0, false
    end
    trucks.destroy = function() end
    storage.depots[old.unit_number].trucks = trucks
    local received = 0
    local buffer = {
      insert = function(stack)
        received = received + stack.count
        return stack.count
      end,
    }
    local new = depot(x)
    new.name = "jatz-request-depot"
    new.quality = prototypes.quality.uncommon
    if how == "robot" or how == "platform" then
      old.to_be_upgraded = function()
        return true
      end
      old.get_upgrade_target = function()
        return { name = "jatz-request-depot" }, prototypes.quality.uncommon
      end
      local event = how == "robot" and "on_robot_mined_entity" or "on_space_platform_mined_entity"
      fire(event, { entity = old, buffer = buffer })
      fire(how == "robot" and "on_robot_built_entity" or "on_space_platform_built_entity", { entity = new })
    else
      local cursor = {
        valid_for_read = true,
        prototype = { place_result = { name = how == "other" and "jatz-provider-depot" or "jatz-request-depot" } },
      }
      game.get_player = function()
        -- (No buffer depot stands there to be replaced by a request depot: scripts/depot-swap.lua.)
        return {
          cursor_stack = cursor,
          surface = {
            find_entities_filtered = function()
              return {}
            end,
          },
        }
      end
      fire("on_pre_build", { player_index = 1, tick = game.tick, position = { x = x + 0.3, y = 0.7 } })
      if how == "last" then
        -- The last one in the cursor placed: it is empty when the old one is mined (0.1.8 crashed).
        cursor.valid_for_read, cursor.prototype = false, nil
      end
      fire("on_pre_player_mined_item", { entity = old, player_index = 1 })
      fire("on_player_mined_entity", { entity = old, player_index = 1, buffer = buffer })
      fire("on_built_entity", { entity = new })
    end
    removed(old)
    return old, new, received
  end
  for _, how in ipairs({ "robot", "platform", "player", "last" }) do
    local old, new, received = upgraded(700 + #how * 10, how)
    local request = logistics.get_request(new)
    check(
      how .. ": a depot upgraded to another quality keeps its request",
      request and request.item == "wood" and request.count == 7
    )
    check(how .. ": and its freighters, none handed over", received == 0 and logistics.freighter_counts(new) == 3)
    check(how .. ": and its robot access", access[new.unit_number] == true)
    check(how .. ": the old one is forgotten", storage.depots[old.unit_number] == nil)
    if how == "player" or how == "last" then
      -- The game puts the player's removal of the old one on their undo stack, as any removal by
      -- hand: its settings wait for that action like any other's (scripts/undo.lua).
      local waiting = storage.undo_pending and storage.undo_pending[1]
      local entry = waiting and waiting[#waiting]
      check(
        how .. ": the removal's undo action still gets its settings",
        entry
          and entry.unit_number == old.unit_number
          and entry.tags.jatz_request.item == "wood"
          and entry.tags.jatz_freighters == 3
      )
      storage.undo_pending = nil
    end
    -- (Its freighters taken out first: this fake surface spills nothing.)
    storage.depots[new.unit_number].trucks = nil
    removed(new)
  end
  -- A player mining by hand a depot marked for an upgrade (robots not there yet): a removal, its
  -- freighters handed to the player (Claude's review: they were left on the ground).
  do
    local marked = depot(780)
    marked.name = "jatz-request-depot"
    fire("on_built_entity", { entity = marked })
    local trucks = game.create_inventory(10)
    trucks[1].transfer_stack({ name = "jatz-quinityn-freighter", count = 2, valid_for_read = true })
    trucks[1].clear = function()
      trucks[1].count, trucks[1].valid_for_read = 0, false
    end
    trucks.destroy = function() end
    storage.depots[marked.unit_number].trucks = trucks
    marked.to_be_upgraded = function()
      return true
    end
    marked.get_upgrade_target = function()
      return { name = "jatz-request-depot" }, prototypes.quality.uncommon
    end
    game.get_player = function()
      return { cursor_stack = { valid_for_read = false } }
    end
    local handed = 0
    fire("on_player_mined_entity", {
      entity = marked,
      player_index = 1,
      buffer = {
        insert = function(stack)
          handed = handed + stack.count
          return stack.count
        end,
      },
    })
    check("a depot marked for an upgrade, mined by hand, hands its freighters over", handed == 2)
    removed(marked)
  end
  -- A player mining a depot with another depot in their cursor, building nothing there: a removal.
  local _, new, received = upgraded(760, "other")
  check("a depot mined with another in the cursor hands its freighters over", received == 3)
  check("and the depot built is a new one", logistics.get_request(new) == nil)
  removed(new)
  robot_access.get, robot_access.set = saved.get, saved.set
end

do -- A request depot marked for upgrade to a buffer depot that a script destroys, raising
  -- script_raised_destroy (scripts/depot-swap.lua). Upgraded at once (LuaEntity.apply_upgrade), the
  -- buffer depot built at its spot that tick keeps its request and freighters, those in its chest
  -- too, whether the game moved the chest before or after the old one's event, and none are left on
  -- the ground. Destroyed outright, nothing built, all its freighters are left where it stood, those
  -- in its chest too (Pullfrog's review of 2795672: those in its chest were lost).
  local logistics = require("scripts.logistics")
  local robot_access = require("scripts.robot-access")
  local saved = { set = robot_access.set, create_inventory = game.create_inventory }
  robot_access.set = function() end
  local FREIGHTER = "jatz-quinityn-freighter"
  -- An inventory of `size` stacks, as far as moving freighters about needs.
  local function stacks_of(size)
    local inventory = { valid = true }
    for index = 1, size do
      local stack = { valid_for_read = false, count = 0 }
      function stack.clear()
        stack.name, stack.count, stack.valid_for_read = nil, 0, false
      end
      function stack.transfer_stack(from)
        if stack.valid_for_read or not from.valid_for_read then
          return false
        end
        stack.name, stack.count, stack.valid_for_read = from.name, from.count, true
        from.clear()
        return true
      end
      inventory[index] = stack
    end
    function inventory.count(name)
      local total = 0
      for index = 1, size do
        if inventory[index].valid_for_read and inventory[index].name == name then
          total = total + inventory[index].count
        end
      end
      return total
    end
    function inventory.get_item_count_filtered(filter)
      return inventory.count(filter.name)
    end
    function inventory.get_item_count(item)
      return inventory.count(type(item) == "table" and item.name or item)
    end
    function inventory.insert(from)
      for index = 1, size do
        if not inventory[index].valid_for_read then
          local count = from.count
          inventory[index].transfer_stack({
            name = from.name,
            count = count,
            valid_for_read = true,
            clear = function() end,
          })
          return count
        end
      end
      return 0
    end
    function inventory.is_empty()
      for index = 1, size do
        if inventory[index].valid_for_read then
          return false
        end
      end
      return true
    end
    function inventory.destroy()
      inventory.valid = false
    end
    return inventory
  end
  -- What the game does with the old depot's chest in a replacement: everything in it to the new one.
  local function move(from, to)
    for index = 1, #from do
      if from[index].valid_for_read then
        to.insert(from[index])
        from[index].clear()
      end
    end
  end
  local spilled = 0
  surface.spill_item_stack = function(spec)
    spilled = spilled + (spec.stack.name == FREIGHTER and spec.stack.count or 0)
    return {}
  end
  local made = {}
  game.create_inventory = function(size)
    local inventory = stacks_of(size)
    made[#made + 1] = inventory
    return inventory
  end
  -- A request depot asking for 5 wood, 1 freighter in its slot, 2 in its chest with 6 iron plates,
  -- marked for upgrade to a buffer depot.
  local function marked(x)
    local old = depot(x)
    old.name = "jatz-request-depot"
    local chest = stacks_of(48)
    chest.insert({ name = FREIGHTER, count = 2 })
    chest.insert({ name = "iron-plate", count = 6 })
    old.get_inventory = function()
      return chest
    end
    fire("on_built_entity", { entity = old })
    assert(logistics.set_request(old, "wood", 5))
    local trucks = saved.create_inventory(10)
    trucks[1].transfer_stack({ name = FREIGHTER, count = 1, valid_for_read = true })
    trucks[1].clear = function()
      trucks[1].count, trucks[1].valid_for_read = 0, false
    end
    trucks.destroy = function() end
    storage.depots[old.unit_number].trucks = trucks
    old.to_be_upgraded = function()
      return true
    end
    old.get_upgrade_target = function()
      return { name = "jatz-buffer-depot" }, prototypes.quality.normal
    end
    return old, chest
  end
  for _, moved in ipairs({ "after", "before" }) do
    local old, chest = marked(moved == "after" and 800 or 820)
    local new = depot(old.position.x - 0.5)
    new.name = "jatz-buffer-depot"
    local new_chest = stacks_of(48)
    new.get_inventory = function()
      return new_chest
    end
    spilled = 0
    if moved == "before" then
      move(chest, new_chest)
    end
    fire("script_raised_destroy", { entity = old })
    if moved == "after" then
      move(chest, new_chest)
    end
    old.valid = false
    fire("script_raised_built", { entity = new })
    removed(old)
    local request = logistics.get_request(new)
    check(
      "apply_upgrade, chest moved " .. moved .. " its event: the buffer depot keeps the request and slot",
      request and request.item == "wood" and request.count == 5 and logistics.freighter_counts(new) == 1
    )
    check(
      "and its chest, freighters too, none left on the ground",
      new_chest.count(FREIGHTER) == 2 and new_chest.count("iron-plate") == 6 and spilled == 0
    )
    storage.depots[new.unit_number].trucks = nil
    removed(new)
  end
  local old = marked(840)
  spilled = 0
  fire("script_raised_destroy", { entity = old })
  removed(old)
  check(
    "a depot marked for upgrade destroyed outright by a script leaves all its freighters, its chest's too",
    spilled == 3
  )
  local kept = false
  for _, inventory in ipairs(made) do
    kept = kept or inventory.valid
  end
  check("nothing is kept for a replacement after the tick", storage.depot_swaps == nil and not kept)
  surface.spill_item_stack = nil
  robot_access.set, game.create_inventory = saved.set, saved.create_inventory
end

do -- The freighter slot's clicks: ghosts request freighters from robots; remote view moves nothing.
  local logistics = require("scripts.logistics")
  local calls = {}
  local removing = 0
  local saved = { requested_freighters = logistics.requested_freighters }
  logistics.requested_freighters = function()
    return 0, removing
  end
  for _, name in ipairs({
    "request_freighters",
    "cancel_freighter_requests",
    "put_freighters",
    "take_freighters",
    "remove_freighters",
    "cancel_freighter_removal",
  }) do
    saved[name] = logistics[name]
    logistics[name] = function(_, a, b, c)
      calls[#calls + 1] = { name = name, a = a, b = b, c = c }
      return 0
    end
  end
  local entity = depot(60)
  entity.name = "jatz-request-depot"
  local player = { index = 1 }
  game.get_player = function()
    return player
  end
  storage.request_gui = { [1] = entity }
  local inner = {}
  local element = { name = "jatz_request_freighters", parent = { parent = inner } }
  local function click(controller, ghost, held, button, grade)
    calls = {}
    player.controller_type = controller
    -- The game gives the ghost's quality as a LuaQualityPrototype.
    player.cursor_ghost = ghost and { name = { name = ghost }, quality = prototypes.quality[grade or "normal"] } or nil
    player.cursor_stack = held and { valid_for_read = true, name = held, count = 5 } or { valid_for_read = false }
    player.get_main_inventory = function()
      return {
        get_item_count_filtered = function()
          return 0
        end,
      }
    end
    fire("on_gui_click", {
      element = element,
      player_index = 1,
      button = button or defines.mouse_button_type.left,
      shift = false,
    })
    return calls[1] or {}
  end
  local remote_view, character = defines.controllers.remote, defines.controllers.character
  local freighter = "jatz-quinityn-freighter"
  local call = click(remote_view, freighter)
  check(
    "remote view: a freighter ghost asks robots to fill the slot",
    call.name == "request_freighters" and call.a == nil
  )
  call = click(remote_view, freighter, nil, defines.mouse_button_type.right)
  check("remote view: right-click asks for one more", call.name == "request_freighters" and call.a == 1)
  call = click(remote_view, freighter, nil, nil, "uncommon")
  check(
    "an uncommon freighter ghost asks for uncommon ones",
    call.name == "request_freighters" and call.b == "uncommon"
  )
  call = click(remote_view)
  check("remote view: an empty cursor cancels the requests", call.name == "cancel_freighter_requests")
  call = click(remote_view, nil, freighter)
  check("remote view: nothing is moved by hand from afar", call.name == nil)
  call = click(character, freighter)
  check("in person, a freighter ghost requests too", call.name == "request_freighters")
  call = click(character, nil, freighter)
  check("in person, freighters in hand go into the slot", call.name == "put_freighters")
  local right = defines.mouse_button_type.right
  call = click(remote_view, nil, nil, right)
  check("remote view: right-click has robots take the freighters away", call.name == "remove_freighters")
  removing = 3
  call = click(remote_view, nil, nil, right)
  check("remote view: right-click again cancels that", call.name == "cancel_freighter_removal")

  -- Pipette over the slot picks up a freighter (or its ghost); elsewhere it's the game's own.
  local picked
  player.pipette = function(id, _, allow_ghost)
    picked = { id = id, ghost = allow_ghost }
  end
  prototypes.item[freighter] = { name = freighter, stack_size = 10 }
  fire("on_gui_hover", { element = element, player_index = 1 })
  fire("jatz-pipette", { player_index = 1 })
  check(
    "pipette over the slot picks up a freighter, or its ghost",
    picked and picked.id.name == freighter and picked.ghost
  )
  picked = nil
  fire("on_gui_leave", { element = element, player_index = 1 })
  fire("jatz-pipette", { player_index = 1 })
  check("pipette elsewhere is left to the game", picked == nil)
  for name, fn in pairs(saved) do
    logistics[name] = fn
  end
end

do -- Every status the dispatcher can report has a status light, one of the game's own.
  local lights = require("scripts.request-gui").lights
  local game_lights = {
    ["utility/status_working"] = true,
    ["utility/status_yellow"] = true,
    ["utility/status_not_working"] = true,
    ["utility/status_inactive"] = true,
  }
  for _, status in pairs(require("scripts.logistics").status) do
    check("status " .. status .. " has a status light", game_lights[lights[status]])
  end
end

-- LuaGuiElement's attributes and methods as Factorio 2.1 has them (runtime-api.json 2.1.24): the
-- game refuses a child named like one ("Invalid name ... contains a property or method with the
-- same name"), so the fake does too.
local GUI_MEMBERS = {}
for name in
  ([[
  add add_item add_tab allow_decimal allow_negative allow_none_state anchor auto_center
  auto_toggle badge_text bring_to_front caption children children_names clear clear_items
  clicked_sprite close_dropdown column_count destroy direction drag_target
  draw_horizontal_line_after_headers draw_horizontal_lines draw_vertical_lines elem_filters
  elem_tooltip elem_type elem_value empty_slot_info enabled entity focus force force_auto_center
  game_controller_interaction get_index_in_parent get_item get_mod get_slider_discrete_values
  get_slider_maximum get_slider_minimum get_slider_value_step gui handle_cursor_split
  handle_cursor_transfer handle_open_item handle_open_mod_item handle_send_stack_to_trash
  handle_send_stacks_to_trash horizontal_scroll_policy hovered_sprite icon_selector
  ignored_by_interaction index inventory is_password items left_label_caption left_label_tooltip
  location locked lose_focus_on_confirm minimap_player_index mouse_button_filter name number
  numeric object_name parent player_index position quality raise_hover_events read_only
  remove_item remove_tab resize_to_sprite right_label_caption right_label_tooltip scroll_to_bottom
  scroll_to_element scroll_to_item scroll_to_left scroll_to_right scroll_to_top secondary_number
  select select_all selectable selected_index selected_tab_index set_item
  set_slider_discrete_values set_slider_minimum_maximum set_slider_value_step
  show_percent_for_small_numbers slider_value slots_per_row sprite state style surface_index
  swap_children switch_state tabs tags text toggled tooltip type valid value vertical_centering
  vertical_scroll_policy visible word_wrap zoom
]]):gmatch("%S+")
do
  GUI_MEMBERS[name] = true
end
-- A minimal GUI: elements with children by name, add and destroy.
local function element(spec, parent)
  local self = { children = {}, style = {}, parent = parent, valid = true }
  for key, value in pairs(spec or {}) do
    self[key] = value
  end
  -- As in game, an element's style reads back as a style (here, a table), even when it was added
  -- with a style's name. Enforce Factorio 2.1 LuaStyle type restrictions on spacing properties.
  if type(self.style) ~= "table" then
    self.style = { name = self.style }
  end
  setmetatable(self.style, {
    __newindex = function(tbl, key, value)
      if key == "horizontal_spacing" and self.type ~= "table" and self.type ~= "flow" then
        error("Expected Table or Flow or HorizontalFlow style type but was " .. tostring(self.type), 2)
      end
      if key == "vertical_spacing" and self.type ~= "table" and self.type ~= "flow" and self.type ~= "tabbed-pane" then
        error("Expected Table or Flow or VerticalFlow or TabbedPane style type but was " .. tostring(self.type), 2)
      end
      rawset(tbl, key, value)
    end,
  })
  if self.type == "table" then
    -- Factorio 2.1.25: column_alignments is a mutable LuaCustomTable, not a style assignment.
    self.style.column_alignments = {}
  end
  if self.type == "slider" then
    self.slider_value = self.value
    function self.get_slider_maximum()
      return self.maximum_value
    end
    function self.set_slider_minimum_maximum(minimum, maximum)
      assert(minimum < maximum)
      self.minimum_value, self.maximum_value = minimum, maximum
      self.slider_value = math.max(minimum, math.min(maximum, self.slider_value))
    end
  end
  function self.add(child_spec)
    if child_spec.name and GUI_MEMBERS[child_spec.name] then
      error(
        'Invalid name "' .. child_spec.name .. '": LuaGuiElement contains a property or method with the same name.',
        2
      )
    end
    local child = element(child_spec, self)
    self.children[#self.children + 1] = child
    if child.name then
      self[child.name] = child
    end
    return child
  end
  function self.clear()
    for _, child in ipairs(self.children) do
      child.valid = false
      if child.name then
        self[child.name] = nil
      end
    end
    self.children = {}
  end
  function self.add_tab(tab, content)
    assert(self.type == "tabbed-pane" and tab.type == "tab" and tab.parent == self and content.parent == self)
  end
  function self.destroy()
    self.valid = false
    for index, child in ipairs(parent.children) do
      if child == self then
        table.remove(parent.children, index)
      end
    end
    if self.name then
      parent[self.name] = nil
    end
  end
  return self
end

do -- With qualities (the Quality mod), an item request's quality has its own row under the item and
  -- amount: "Quality", how qualities compare ("Any quality" among them) and the quality compared with,
  -- so the comparator never sits between the item and its amount (the owner's report, November 14,
  -- 2026: "[uncommon wood] [>] [9600]" read as wood greater than 9600). A liquid depot's fluid has
  -- none, and without qualities the panel is as it was.
  local logistics = require("scripts.logistics")
  local quality = require("scripts.quality")
  local relative = element()
  local player = { index = 15, valid = true, gui = { relative = relative }, get_main_inventory = function() end }
  game.get_player = function()
    return player
  end
  local request = depot(240)
  request.name = "jatz-request-depot"
  fire("on_built_entity", { entity = request })
  assert(logistics.set_request(request, "iron-plate", 50, "uncommon", "≥"))
  fire("on_gui_opened", { player_index = 15, entity = request })
  local inner = relative.jatz_request_frame.children[1]
  local sends = inner.section_circuit.outputs_row.children
  check(
    "the panel shows what the depot also sends, each signal by its own icon and name",
    sends[1].caption[1] == "jatz-gui.circuit-outputs"
      and sends[2].sprite == "virtual-signal/jatz-signal-requested"
      and sends[2].number == 50
      and sends[2].tooltip[2] == prototypes.virtual_signal["jatz-signal-requested"].localised_name
  )
  local req = inner.section_request
  local row, graded = req.request_row, req.quality_row
  local chooser = row.jatz_request_item
  check(
    "the item and its amount stand together, with no quality between them",
    chooser.elem_type == "item"
      and chooser.item == "iron-plate"
      and row.children[2] == row.jatz_request_count
      and not row.jatz_request_quality_comparator
  )
  check("the quality row comes straight under them", graded and req.children[2] == graded)
  local comparators, levels = graded.jatz_request_quality_comparator, graded.jatz_request_quality
  check(
    "it reads 'Quality', how qualities compare, then the quality: the request's",
    graded.children[1].type == "label"
      and graded.children[1].caption[1] == "jatz-gui.request-quality"
      and graded.children[2] == comparators
      and graded.children[3] == levels
      and comparators.items[comparators.selected_index] == "≥"
      and quality.names()[levels.selected_index] == "uncommon"
      and levels.visible
  )
  check(
    "the qualities are listed lowest first, with their icons",
    quality.names()[1] == "normal" and levels.items[1][2] == "[quality=normal] " and #levels.items == #quality.names()
  )
  local any = comparators.items[#comparators.items]
  check("'Any quality' is the last", type(any) == "table" and any[1] == "jatz-gui.any-quality")
  comparators.selected_index = #comparators.items
  fire("on_gui_selection_state_changed", { player_index = 15, element = comparators })
  local got = logistics.get_request(request)
  check("choosing it asks for any quality", got.comparator == "any" and got.quality == nil and got.count == 50)
  check("with no quality to compare with shown", levels.visible == false)
  comparators.selected_index = 1
  fire("on_gui_selection_state_changed", { player_index = 15, element = comparators })
  got = logistics.get_request(request)
  check(
    "'=' again: the quality shown, and that quality only",
    levels.visible and got.quality == "uncommon" and got.comparator == nil
  )
  local function choose(name)
    for index, known in ipairs(quality.names()) do
      if known == name then
        levels.selected_index = index
      end
    end
    fire("on_gui_selection_state_changed", { player_index = 15, element = levels })
    return logistics.get_request(request)
  end
  got = choose("normal")
  check("another quality chosen: that one", got.quality == nil and got.comparator == nil and got.count == 50)
  got = choose("uncommon")
  check("and back", got.quality == "uncommon" and got.comparator == nil and got.count == 50)
  chooser.elem_value = "wood"
  fire("on_gui_elem_changed", { player_index = 15, element = chooser })
  got = logistics.get_request(request)
  check("another item keeps the quality shown", got.item == "wood" and got.quality == "uncommon")
  row.jatz_request_count.text = "70"
  fire("on_gui_text_changed", { player_index = 15, element = row.jatz_request_count, text = "70" })
  got = logistics.get_request(request)
  check("a new amount keeps the quality", got.count == 70 and got.quality == "uncommon")
  nth[30]()
  check(
    "the panel isn't rebuilt for its quality",
    relative.jatz_request_frame.children[1].section_request.quality_row == graded
  )
  -- Another player, Copy and Paste settings or the remote interface set the quality while the panel
  -- stays open: the row follows at the next refresh, as the checkboxes do, and editing another field
  -- never puts the old quality back over the request's.
  local function shown()
    return comparators.items[comparators.selected_index], quality.names()[levels.selected_index], levels.visible
  end
  assert(logistics.set_request(request, "wood", 70, nil, "≠"))
  nth[30]()
  local comparator, grade, visible = shown()
  check(
    "an open panel follows a quality set outside it",
    comparator == "≠"
      and grade == "normal"
      and visible
      and relative.jatz_request_frame.children[1].section_request.quality_row == graded
  )
  chooser.elem_value = "iron-plate"
  fire("on_gui_elem_changed", { player_index = 15, element = chooser })
  got = logistics.get_request(request)
  check(
    "another item then keeps the quality the request has now",
    got.item == "iron-plate" and got.quality == nil and got.comparator == "≠"
  )
  -- Not yet refreshed: the request's quality still wins over the one the row last showed.
  assert(logistics.set_request(request, "iron-plate", 70, "uncommon", "≤"))
  chooser.elem_value = "wood"
  fire("on_gui_elem_changed", { player_index = 15, element = chooser })
  got = logistics.get_request(request)
  check(
    "even before the refresh, another item keeps the request's quality",
    got.item == "wood" and got.quality == "uncommon" and got.comparator == "≤"
  )
  nth[30]()
  comparator, grade, visible = shown()
  check("and the row follows", comparator == "≤" and grade == "uncommon" and visible)
  assert(logistics.set_request(request, "wood", 70, nil, "any"))
  nth[30]()
  comparator = shown()
  check(
    "any quality set outside it: 'Any quality', with no quality to compare with shown",
    type(comparator) == "table" and comparator[1] == "jatz-gui.any-quality" and not levels.visible
  )
  assert(logistics.set_request(request, "wood", 70))
  nth[30]()
  comparator, grade, visible = shown()
  check("normal set outside it: '=' and normal", comparator == "=" and grade == "normal" and visible)
  assert(logistics.set_request(request, "wood", 70, "uncommon", "<"))
  nth[30]()
  chooser.elem_value = nil
  fire("on_gui_elem_changed", { player_index = 15, element = chooser })
  nth[30]()
  comparator, grade, visible = shown()
  check(
    "a cleared item leaves the row as chosen for the next one",
    comparator == "<" and grade == "uncommon" and visible
  )
  chooser.elem_value = "wood"
  fire("on_gui_elem_changed", { player_index = 15, element = chooser })
  got = logistics.get_request(request)
  check("which the item chosen next takes", got.item == "wood" and got.quality == "uncommon" and got.comparator == "<")
  local liquid = depot(250)
  liquid.name = "jatz-liquid-request-depot"
  -- (Its panel shows what the freighters hold, which reads the tank's size.)
  liquid.get_fluid_capacity = function()
    return 25000
  end
  fire("on_built_entity", { entity = liquid })
  fire("on_gui_opened", { player_index = 15, entity = liquid })
  inner = relative.jatz_request_frame.children[1]
  check(
    "a liquid depot's fluid has no quality",
    inner.section_request.request_row.jatz_request_item.elem_type == "fluid" and not inner.section_request.quality_row
  )
  local available = quality.available
  quality.available = function()
    return false
  end
  fire("on_gui_opened", { player_index = 15, entity = request })
  inner = relative.jatz_request_frame.children[1]
  check(
    "without qualities, an item alone, as before",
    inner.section_request.request_row.jatz_request_item.elem_type == "item" and not inner.section_request.quality_row
  )
  quality.available = available
  storage.request_gui = {}
end

do -- A request panel open in a save when the qualities change (a mod added, removed or reordered
  -- one: control.lua's on_configuration_changed) is built again: the game keeps a mod's GUI as it
  -- was, but the drop-down's events read its selected index in today's list, so the quality the
  -- request takes would be another than the one shown. Item request and buffer panels alike, through
  -- both ways the shown quality is read: the comparator/quality drop-downs and the item chooser.
  local logistics = require("scripts.logistics")
  local quality = require("scripts.quality")
  local research = require("scripts.research")
  local names, known = quality.names, prototypes.quality
  -- The mod change itself (control.lua's handler; research has no forces to look at here).
  local function mod_change(list, qualities)
    quality.names = function()
      return list
    end
    prototypes.quality = qualities
    local changed = research.on_configuration_changed
    research.on_configuration_changed = function() end
    lifecycle.configuration_changed()
    research.on_configuration_changed = changed
  end
  local function named(...)
    local made = {}
    for level, name in ipairs({ ... }) do
      made[name] = { name = name, level = level - 1, default_multiplier = 1 + (level - 1) * 0.3, localised_name = name }
    end
    return made
  end
  local before = named("normal", "uncommon", "rare")
  -- (The qualities each case starts from, and what the mod change makes of them.)
  local cases = {
    {
      "a quality added below the one shown",
      { "normal", "uncommon", "rare" },
      { "normal", "extra", "uncommon", "rare" },
    },
    { "a quality removed below the one shown", { "normal", "uncommon", "rare" }, { "normal", "rare" } },
  }
  local number = 600
  for _, role in ipairs({ "jatz-request-depot", "jatz-buffer-depot" }) do
    for _, case in ipairs(cases) do
      for _, via in ipairs({ "comparator", "item" }) do
        local label = role .. ", " .. case[1] .. ", read through the " .. via
        local after = named(table.unpack(case[3]))
        number = number + 10
        local relative = element()
        local player = { index = 16, valid = true, gui = { relative = relative }, get_main_inventory = function() end }
        game.get_player = function()
          return player
        end
        local entity = depot(number)
        entity.name = role
        fire("on_built_entity", { entity = entity })
        quality.names = function()
          return case[2]
        end
        prototypes.quality = before
        assert(logistics.set_request(entity, "iron-plate", 50, "rare", "≥"))
        fire("on_gui_opened", { player_index = 16, entity = entity })
        mod_change(case[3], after)
        local inner = relative.jatz_request_frame.children[1]
        local req = inner.section_request
        local graded = req.quality_row
        local levels = graded.jatz_request_quality
        check(label .. ": the drop-down is listed from today's qualities", #levels.items == #case[3])
        check(label .. ": and shows the quality the request takes", case[3][levels.selected_index] == "rare")
        if via == "comparator" then
          graded.jatz_request_quality_comparator.selected_index = 1
          fire("on_gui_selection_state_changed", {
            player_index = 16,
            element = graded.jatz_request_quality_comparator,
          })
        else
          local chooser = req.request_row.jatz_request_item
          chooser.elem_value = "wood"
          fire("on_gui_elem_changed", { player_index = 16, element = chooser })
        end
        local got = logistics.get_request(entity)
        check(label .. ": the request takes the quality shown", got.quality == "rare")
        storage.request_gui = {}
        storage.depots[entity.unit_number].trucks = nil
        removed(entity)
      end
    end
  end
  -- A request for a quality the mod change removed becomes a normal one (logistics.forget_lost_qualities):
  -- the panel shows that, and the quality the request then takes is that one.
  do
    local relative = element()
    local player = { index = 16, valid = true, gui = { relative = relative }, get_main_inventory = function() end }
    game.get_player = function()
      return player
    end
    local entity = depot(number + 10)
    entity.name = "jatz-request-depot"
    fire("on_built_entity", { entity = entity })
    quality.names = function()
      return { "normal", "uncommon", "rare" }
    end
    prototypes.quality = before
    assert(logistics.set_request(entity, "iron-plate", 50, "rare"))
    fire("on_gui_opened", { player_index = 16, entity = entity })
    mod_change({ "normal", "uncommon" }, named("normal", "uncommon"))
    local graded = relative.jatz_request_frame.children[1].section_request.quality_row
    check(
      "a removed quality: the request is normal now, and the panel shows normal",
      logistics.get_request(entity).quality == nil and graded.jatz_request_quality.selected_index == 1
    )
    fire("on_gui_selection_state_changed", { player_index = 16, element = graded.jatz_request_quality })
    check("and choosing keeps it normal", logistics.get_request(entity).quality == nil)
    storage.request_gui = {}
    storage.depots[entity.unit_number].trucks = nil
    removed(entity)
  end
  quality.names, prototypes.quality = names, known
end

do -- A panel opened before an update that changed its layout is rebuilt, with its status light.
  local entity = depot(70)
  entity.name = "jatz-request-depot"
  fire("on_built_entity", { entity = entity })
  local relative = element()
  local player = { index = 2, valid = true, gui = { relative = relative } }
  game.get_player = function()
    return player
  end
  -- The old layout: a status label, no request row.
  relative.add({ name = "jatz_request_frame" }).add({}).add({ name = "jatz_request_status", caption = "old" })
  storage.request_gui = { [2] = entity }
  nth[30]()
  local req = relative.jatz_request_frame.children[1].section_request
  local row = req and req.request_row
  local light = row and row.jatz_request_status
  check("a panel from before the update is rebuilt", light ~= nil and light.type == "sprite")
  check("with its status light lit", light.sprite == "utility/status_inactive" and light.tooltip ~= nil)
end

do -- The line beside the freighter slot: how many are out on the road, always, and a green "+N"
  -- while N more are requested.
  local caption = require("scripts.request-gui").freighter_caption
  local none, some = caption(0, 0), caption(3, 0)
  check(
    "none out still says so, and nothing else",
    #none == 2 and none[2][1] == "jatz-gui.freighters-out" and none[2][2] == 0
  )
  check("three out", #some == 2 and some[2][2] == 3)
  local coming = caption(0, 4)
  check("four requested: a green +4 after it", #coming == 3 and coming[3] == "  [color=green]+4[/color]")
end

do -- Copy and paste: settings, blueprints, and depots built from blueprint ghosts.
  local logistics = require("scripts.logistics")
  prototypes.item.wood = { name = "wood", stack_size = 100 }
  local function request_depot(x)
    local entity = depot(x)
    entity.name = "jatz-request-depot"
    fire("on_built_entity", { entity = entity })
    return entity
  end
  local source, destination = request_depot(80), request_depot(90)
  assert(logistics.set_request(source, "wood", 7))
  storage.depots[source.unit_number].trucks = script_inventory()
  storage.depots[source.unit_number].trucks[1].count = 3

  -- Copy and Paste settings: the request, and robots asked for the source's 3 freighters.
  local matched
  logistics.match_freighters = function(entity, total)
    matched = { entity = entity, total = total }
    return total
  end
  fire("on_entity_settings_pasted", { source = source, destination = destination, player_index = 1 })
  local copied = logistics.get_request(destination)
  check("pasting settings copies the request", copied and copied.item == "wood" and copied.count == 7)
  check("and asks for the source's freighters", matched and matched.entity == destination and matched.total == 3)
  -- With its quality and comparator (scripts/quality.lua).
  assert(logistics.set_request(source, "wood", 7, "uncommon", "≥"))
  fire("on_entity_settings_pasted", { source = source, destination = destination, player_index = 1 })
  copied = logistics.get_request(destination)
  check("pasting copies its quality too", copied.quality == "uncommon" and copied.comparator == "≥")
  assert(logistics.set_request(source, "wood", 7))

  -- A blueprint of the source keeps its request (tag) and freighters (insert plan).
  local saved
  local blueprint = {
    valid = true,
    object_name = "LuaItemStack",
    valid_for_read = true,
    is_blueprint = true,
    get_blueprint_entities = function()
      return { { entity_number = 1, name = "jatz-request-depot", position = { x = 0, y = 0 } } }
    end,
    set_blueprint_entities = function(entities)
      saved = entities
    end,
  }
  game.get_player = function()
    return { index = 3 }
  end
  fire("on_player_setup_blueprint", {
    player_index = 3,
    stack = blueprint,
    mapping = {
      valid = true,
      get = function()
        return { [1] = source }
      end,
    },
  })
  local planned = saved and saved[1]
  check("a blueprint keeps the request as a tag", planned and planned.tags.jatz_request.item == "wood")
  check("and the freighters as a tag", planned.tags.jatz_freighters == 3)
  check("not as an insert plan, whose item parametrising would offer to swap", planned.items == nil)

  -- A depot built from that ghost takes the request from its tags.
  local built = depot(100)
  built.name = "jatz-request-depot"
  fire("on_robot_built_entity", { entity = built, tags = planned.tags })
  local request = logistics.get_request(built)
  check(
    "a depot built from a blueprint ghost has its request",
    request and request.item == "wood" and request.count == 7
  )

  -- Blueprint parametrisation: the request and the freighters also go in as request settings, a
  -- decider combinator at the depot's centre whose conditions the game can turn into parameters:
  -- the request compares its item to its amount, the freighters are a constant with no signal, so
  -- parametrising offers their number but no item.
  local function settings_entry(entries)
    for _, entry in pairs(entries) do
      if entry.name == "jatz-depot-settings" then
        return entry
      end
    end
  end
  local function conditions_of(entry)
    return entry and entry.control_behavior.decider_conditions.conditions
  end
  -- A condition's constant is an int32: the game refuses others.
  local function strict_set(entities)
    for _, entry in pairs(entities) do
      for _, condition in pairs(entry.control_behavior and entry.control_behavior.decider_conditions.conditions or {}) do
        assert(
          condition.constant >= -2147483648 and condition.constant <= 2147483647,
          "Count out of bounds: " .. condition.constant
        )
      end
    end
    saved = entities
  end
  blueprint.set_blueprint_entities = strict_set
  local settings = settings_entry(saved)
  local planned_conditions = conditions_of(settings)
  local wanted, freighter_condition =
    planned_conditions and planned_conditions[1], planned_conditions and planned_conditions[2]
  check(
    "a blueprint holds the request as request settings at the depot",
    wanted
      and wanted.first_signal.type == "item"
      and wanted.first_signal.name == "wood"
      and wanted.comparator == "="
      and wanted.constant == 7
      and settings.position.x == planned.position.x
      and settings.position.y == planned.position.y
      and settings.entity_number == 2
      and settings.tags.jatz_settings_of == "jatz-request-depot"
  )
  check(
    "and its freighters, as a number with no signal",
    freighter_condition
      and freighter_condition.first_signal == nil
      and freighter_condition.second_signal == nil
      and freighter_condition.constant == 3
  )
  -- Set up again, the blueprint keeps one, with the request as it is now.
  assert(logistics.set_request(source, "wood", 9))
  blueprint.get_blueprint_entities = function()
    return saved
  end
  logistics.setup_blueprint(blueprint, { [1] = source })
  local count, again = 0, nil
  for _, entry in pairs(saved) do
    if entry.name == "jatz-depot-settings" then
      count = count + 1
      again = conditions_of(entry)[1].constant
    end
  end
  check("setting it up again replaces them", #saved == 2 and count == 1 and again == 9)

  -- A request above a condition's int32 constant can't be a condition: the blueprint is still
  -- made, the request in the depot's tag and the settings' tag (so pasting over a depot sets it
  -- too), the settings' condition holding the freighters. Requests stop at a full chest (48 slots
  -- here), so only an item stacking past 44 million (as a mod can make) gets there.
  prototypes.item.crate = { name = "crate", stack_size = 1000000000 }
  assert(logistics.set_request(source, "crate", 9999999999))
  local made = pcall(logistics.setup_blueprint, blueprint, { [1] = source })
  local huge = settings_entry(saved)
  local huge_conditions = conditions_of(huge)
  check(
    "a request too large for a condition still blueprints, in tags",
    made
      and saved[1].tags.jatz_request.count == 9999999999
      and huge.tags.jatz_request.item == "crate"
      and huge.tags.jatz_request.count == 9999999999
      and #huge_conditions == 1
      and huge_conditions[1].first_signal == nil
      and huge_conditions[1].constant == 3
  )
  assert(logistics.set_request(source, "wood", 9))

  -- Every requesting depot gets settings, holding the depot as it is: a depot with no request and no
  -- freighters too, so pasting over the same depot always sets both.
  local bare = request_depot(105)
  logistics.setup_blueprint(blueprint, { [1] = bare })
  local bare_settings = settings_entry(saved)
  local bare_conditions = conditions_of(bare_settings)
  check(
    "a depot with no request and no freighters gets settings holding none",
    bare_settings
      and #bare_conditions == 1
      and bare_conditions[1].first_signal == nil
      and bare_conditions[1].constant == 0
      and bare_settings.tags.jatz_settings_of == "jatz-request-depot"
      and bare_settings.tags.jatz_request == nil
  )

  -- Request settings as built: a ghost (or, at once, the combinator itself) whose decider
  -- parameters read the request and the freighters, either missing, in either order, and whose
  -- tags name the depot they were made from (`made_from`, a request depot unless given; false for
  -- settings from before, without it). Strict: only `parameters` reads them, as
  -- LuaDeciderCombinatorControlBehavior gives them, and a real one has no tags to read (only its
  -- build event's).
  prototypes.item["iron-plate"] = { name = "iron-plate", stack_size = 100 }
  local function placed_settings(x, item, count_, freighters, force, extra_tags, made_from)
    local tags = {}
    if made_from ~= false then
      tags.jatz_settings_of = made_from or "jatz-request-depot"
    end
    for name, value in pairs(extra_tags or {}) do
      tags[name] = value
    end
    local conditions = {}
    if freighters then
      conditions[#conditions + 1] = { comparator = "=", constant = freighters, compare_type = "or" }
    end
    if item then
      table.insert(conditions, 1, {
        first_signal = { type = "item", name = item },
        comparator = "=",
        constant = count_,
        compare_type = "or",
      })
    end
    local entity = {
      valid = true,
      name = "entity-ghost",
      type = "entity-ghost",
      ghost_name = "jatz-depot-settings",
      position = { x = x, y = 0.5 },
      surface = surface,
      force = force or player_force,
      tags = tags,
      get_control_behavior = function()
        return { parameters = { conditions = conditions, outputs = {}, else_outputs = {} } }
      end,
    }
    function entity.destroy()
      entity.valid = false
    end
    return entity
  end
  local function at_once(entity)
    entity.name, entity.type, entity.ghost_name = "jatz-depot-settings", "decider-combinator", nil
    entity.event_tags, entity.tags = entity.tags, nil
    return entity
  end
  -- Entities at a spot, as find_entities_filtered gives them: by position, name, ghost name and
  -- force when asked.
  local search = surface.find_entities_filtered
  local function standing(x, entities)
    surface.find_entities_filtered = function(filter)
      local found = {}
      if filter.position and filter.position.x == x + 0.5 then
        for _, entity in ipairs(entities) do
          if
            entity.valid
            and (filter.name == nil or entity.name == filter.name)
            and (filter.ghost_name == nil or entity.ghost_name == filter.ghost_name)
            and (filter.force == nil or entity.force == filter.force)
          then
            found[#found + 1] = entity
          end
        end
      end
      return found
    end
  end

  -- The settings' ghost, parametrised to 50 iron plates and 6 freighters, hands both to the
  -- depot's ghost placed with it, keeping its other tags, and goes.
  local ghost = {
    valid = true,
    name = "entity-ghost",
    type = "entity-ghost",
    ghost_name = "jatz-request-depot",
    position = { x = 120.5, y = 0.5 },
    force = player_force,
    tags = { jatz_request = { item = "wood", count = 9 }, jatz_freighters = 3, jatz_from_buffers = true },
  }
  local ghost_settings = placed_settings(120.5, "iron-plate", 50, 6)
  standing(120, { ghost, ghost_settings })
  fire("on_built_entity", { entity = ghost_settings, player_index = 3 })
  surface.find_entities_filtered = search
  check(
    "parametrised request settings hand their request and freighters to the depot's ghost",
    ghost.tags.jatz_request.item == "iron-plate"
      and ghost.tags.jatz_request.count == 50
      and ghost.tags.jatz_freighters == 6
      and ghost.tags.jatz_from_buffers == true
  )
  check("and go", not ghost_settings.valid)
  local from_ghost = depot(120)
  from_ghost.name = "jatz-request-depot"
  matched = nil
  fire("on_robot_built_entity", { entity = from_ghost, tags = ghost.tags })
  request = logistics.get_request(from_ghost)
  check("the depot built from it requests that", request and request.item == "iron-plate" and request.count == 50)
  check("and asks for that many freighters", matched and matched.entity == from_ghost and matched.total == 6)

  -- Built at once (as in the editor), the depot takes the request and freighters from its settings
  -- beside it rather than its tags, whichever event comes first.
  local function built_at_once(x, settings_first, tags)
    local entity = depot(x)
    entity.name = "jatz-request-depot"
    local real_settings = at_once(placed_settings(x + 0.5, "iron-plate", 40, 5))
    standing(x, { entity, real_settings })
    matched = nil
    if settings_first then
      fire("on_built_entity", { entity = real_settings, player_index = 3, tags = real_settings.event_tags })
    end
    fire("on_built_entity", { entity = entity, tags = tags })
    if not settings_first then
      -- The depot's build event leaves them (it can't read their tags) to their own.
      assert(real_settings.valid)
      fire("on_built_entity", { entity = real_settings, player_index = 3, tags = real_settings.event_tags })
    end
    surface.find_entities_filtered = search
    return entity, real_settings
  end
  local old_tags = { jatz_request = { item = "wood", count = 9 }, jatz_freighters = 3 }
  local first, first_settings = built_at_once(130, false, old_tags)
  request = logistics.get_request(first)
  check(
    "a depot built at once takes its settings' request and freighters",
    request and request.item == "iron-plate" and request.count == 40 and matched and matched.total == 5
  )
  check("and they go", not first_settings.valid)
  local second = built_at_once(140, true, old_tags)
  request = logistics.get_request(second)
  check(
    "and keeps them when the settings' build event comes first",
    request and request.item == "iron-plate" and request.count == 40 and matched and matched.total == 5
  )
  -- Settings' ghost placed with no build event (a script's build_blueprint without raise_built),
  -- and the depot built over its ghost without tags (a player building over a ghost passes none
  -- on): the depot still takes them, and they go.
  local untagged = depot(150)
  untagged.name = "jatz-request-depot"
  local quiet_settings = placed_settings(150.5, "iron-plate", 40, 5)
  standing(150, { untagged, quiet_settings })
  matched = nil
  fire("on_built_entity", { entity = untagged, player_index = 3 })
  surface.find_entities_filtered = search
  request = logistics.get_request(untagged)
  check(
    "a depot built without tags takes its settings' ghost's request and freighters",
    request and request.item == "iron-plate" and request.count == 40 and matched and matched.total == 5
  )
  check("and the ghost goes", not quiet_settings.valid)

  -- Another force's settings (pasted over its depot, or its ghost) change nothing of the player's.
  local guarded = depot(160)
  guarded.name = "jatz-request-depot"
  fire("on_built_entity", { entity = guarded })
  assert(logistics.set_request(guarded, "wood", 9))
  local foreign = placed_settings(160.5, "iron-plate", 50, 6, "enemy")
  standing(160, { guarded, foreign })
  matched = nil
  fire("on_built_entity", { entity = foreign, player_index = 3 })
  request = logistics.get_request(guarded)
  check(
    "another force's request settings leave a depot alone",
    request and request.item == "wood" and request.count == 9 and matched == nil
  )
  local beside = depot(170)
  beside.name = "jatz-request-depot"
  local foreign_beside = at_once(placed_settings(170.5, "iron-plate", 40, 5, "enemy"))
  standing(170, { beside, foreign_beside })
  fire("on_built_entity", { entity = beside, tags = old_tags })
  surface.find_entities_filtered = search
  request = logistics.get_request(beside)
  check(
    "and a depot built beside them doesn't take them",
    request and request.item == "wood" and request.count == 9 and foreign_beside.valid
  )

  -- Pasted over a depot already built: a blueprint with no freighters matches none (cancelling
  -- requests for more, as Copy and Paste settings does), and a request too large for a condition
  -- comes from the settings' tag.
  local pasted_over = depot(180)
  pasted_over.name = "jatz-request-depot"
  fire("on_built_entity", { entity = pasted_over })
  local none = placed_settings(180.5, "iron-plate", 20, 0)
  standing(180, { pasted_over, none })
  matched = nil
  fire("on_built_entity", { entity = none, player_index = 3 })
  request = logistics.get_request(pasted_over)
  check(
    "settings with no freighters, pasted over a depot, match none",
    request and request.item == "iron-plate" and matched and matched.entity == pasted_over and matched.total == 0
  )
  local oversized = placed_settings(180.5, nil, nil, 3, nil, { jatz_request = { item = "crate", count = 9999999999 } })
  standing(180, { pasted_over, oversized })
  matched = nil
  fire("on_built_entity", { entity = oversized, player_index = 3 })
  surface.find_entities_filtered = search
  request = logistics.get_request(pasted_over)
  check(
    "and a request too large for a condition comes from their tag",
    request and request.item == "crate" and request.count == 9999999999 and matched and matched.total == 3
  )

  -- Settings of a depot with no request clear one: pasted over a depot asking for wood, handed to a
  -- ghost tagged with one, or built at once with it (either event first, its tags still naming the
  -- old request). Copilot's and Pullfrog's review of 4a0d9b9.
  assert(logistics.set_request(pasted_over, "wood", 7))
  local empty = placed_settings(180.5, nil, nil, 0)
  standing(180, { pasted_over, empty })
  matched = nil
  fire("on_built_entity", { entity = empty, player_index = 3 })
  surface.find_entities_filtered = search
  check(
    "settings with no request, pasted over a depot, clear its request",
    logistics.get_request(pasted_over) == nil and matched and matched.total == 0
  )
  local tagged_ghost = {
    valid = true,
    name = "entity-ghost",
    type = "entity-ghost",
    ghost_name = "jatz-request-depot",
    position = { x = 190.5, y = 0.5 },
    force = player_force,
    tags = { jatz_request = { item = "wood", count = 9 }, jatz_freighters = 3 },
  }
  local empty_for_ghost = placed_settings(190.5, nil, nil, 2)
  standing(190, { tagged_ghost, empty_for_ghost })
  fire("on_built_entity", { entity = empty_for_ghost, player_index = 3 })
  surface.find_entities_filtered = search
  check(
    "and a ghost's request tag",
    tagged_ghost.tags.jatz_request == nil and tagged_ghost.tags.jatz_freighters == 2 and not empty_for_ghost.valid
  )
  for _, settings_first in ipairs({ false, true }) do
    local x = settings_first and 210 or 200
    local cleared = depot(x)
    cleared.name = "jatz-request-depot"
    local real_empty = at_once(placed_settings(x + 0.5, nil, nil, 0))
    standing(x, { cleared, real_empty })
    if settings_first then
      fire("on_built_entity", { entity = real_empty, player_index = 3, tags = real_empty.event_tags })
    end
    fire("on_built_entity", { entity = cleared, tags = old_tags })
    if not settings_first then
      fire("on_built_entity", { entity = real_empty, player_index = 3, tags = real_empty.event_tags })
    end
    surface.find_entities_filtered = search
    check(
      "and a depot built at once with them" .. (settings_first and ", their event first" or ""),
      logistics.get_request(cleared) == nil and not real_empty.valid
    )
  end

  -- Only the depot they were made from takes them: a request depot's settings left by a forced
  -- paste over a buffer depot, beside a buffer depot's ghost, or at the centre of a buffer depot
  -- built from its ghost change nothing there, and go (Copilot's and Pullfrog's review of
  -- 4a0d9b9). Settings from before, naming no depot, are ignored.
  local other_kind = depot(220)
  other_kind.name = "jatz-buffer-depot"
  fire("on_built_entity", { entity = other_kind })
  assert(logistics.set_request(other_kind, "wood", 9))
  local wrong = placed_settings(220.5, "iron-plate", 50, 6)
  standing(220, { other_kind, wrong })
  matched = nil
  fire("on_built_entity", { entity = wrong, player_index = 3 })
  request = logistics.get_request(other_kind)
  check(
    "a request depot's settings leave a buffer depot alone",
    request.item == "wood" and request.count == 9 and matched == nil and not wrong.valid
  )
  local buffer_ghost = {
    valid = true,
    name = "entity-ghost",
    type = "entity-ghost",
    ghost_name = "jatz-buffer-depot",
    position = { x = 230.5, y = 0.5 },
    force = player_force,
    tags = { jatz_request = { item = "wood", count = 9 }, jatz_freighters = 3 },
  }
  local wrong_for_ghost = placed_settings(230.5, "iron-plate", 50, 6)
  standing(230, { buffer_ghost, wrong_for_ghost })
  fire("on_built_entity", { entity = wrong_for_ghost, player_index = 3 })
  check(
    "and its ghost",
    buffer_ghost.tags.jatz_request.item == "wood"
      and buffer_ghost.tags.jatz_freighters == 3
      and not wrong_for_ghost.valid
  )
  local built_buffer = depot(240)
  built_buffer.name = "jatz-buffer-depot"
  local wrong_at_centre = placed_settings(240.5, "iron-plate", 50, 6)
  standing(240, { built_buffer, wrong_at_centre })
  matched = nil
  fire("on_robot_built_entity", { entity = built_buffer, tags = old_tags })
  surface.find_entities_filtered = search
  request = logistics.get_request(built_buffer)
  check(
    "and a buffer depot built beside their ghost",
    request.item == "wood" and request.count == 9 and matched and matched.total == 3 and not wrong_at_centre.valid
  )
  local from_before = placed_settings(220.5, "iron-plate", 50, 6, nil, nil, false)
  standing(220, { other_kind, from_before })
  matched = nil
  fire("on_built_entity", { entity = from_before, player_index = 3 })
  request = logistics.get_request(other_kind)
  check(
    "settings naming no depot are ignored, and go",
    request.item == "wood" and matched == nil and not from_before.valid
  )
  surface.find_entities_filtered = search

  -- A parametrised request the depot can't take (a fluid for an item depot) has no say: the ghost
  -- keeps the request it was blueprinted with, and still takes the freighters.
  local kept_ghost = {
    valid = true,
    name = "entity-ghost",
    type = "entity-ghost",
    ghost_name = "jatz-request-depot",
    position = { x = 250.5, y = 0.5 },
    force = player_force,
    tags = { jatz_request = { item = "wood", count = 9 }, jatz_freighters = 3 },
  }
  local fluid_for_items = placed_settings(250.5, "water", 500, 4)
  standing(250, { kept_ghost, fluid_for_items })
  fire("on_built_entity", { entity = fluid_for_items, player_index = 3 })
  surface.find_entities_filtered = search
  check(
    "a request the depot can't take leaves its ghost's",
    kept_ghost.tags.jatz_request.item == "wood" and kept_ghost.tags.jatz_freighters == 4
  )
end

do -- Freighters moved out of the player's inventory into a request depot (ctrl+ or shift+click in
  -- its window, ctrl+click on it in the world) go to its slot; unrelated inventory changes don't.
  local logistics = require("scripts.logistics")
  local taken
  logistics.take_in_freighters = function(entity, give_back, moved)
    taken = { entity = entity, give_back = give_back, moved = moved }
    return 0, 0
  end
  local entity = depot(110)
  entity.name = "jatz-request-depot"
  local pocket_count = 12
  local pockets = {}
  logistics.count_freighters = function(inventory_)
    return inventory_ == pockets and pocket_count or 0
  end
  local player = {
    index = 4,
    valid = true,
    get_main_inventory = function()
      return pockets
    end,
  }
  game.get_player = function()
    return player
  end
  local function changed(count)
    taken, pocket_count = nil, count
    fire("on_player_main_inventory_changed", { player_index = 4 })
  end
  -- The depot's window is open, and the player's 12 freighters were counted when it opened.
  storage.request_gui = { [4] = entity }
  storage.pocket_freighters = { [4] = 12 }
  changed(2)
  check(
    "ctrl+click of 10 freighters into an open depot takes those 10 in, overflow back to the player",
    taken and taken.entity == entity and taken.moved == 10 and taken.give_back == pockets
  )
  changed(5)
  check("freighters coming into the inventory take nothing in", taken == nil)
  changed(5)
  check("nor does an unrelated change", taken == nil)
  -- Ctrl+click on a depot in the world: the one the player points at.
  storage.request_gui = {}
  player.selected = entity
  fire("on_selected_entity_changed", { player_index = 4 })
  changed(1)
  check(
    "ctrl+click of 4 freighters onto a depot in the world takes those in",
    taken and taken.entity == entity and taken.moved == 4 and taken.give_back == pockets
  )
  player.selected = nil
  changed(0)
  check("with no depot open or pointed at, nothing", taken == nil)
end

do -- /jatz-freighters describes the open request depot's freighter slot.
  local logistics = require("scripts.logistics")
  local entity = depot(120)
  entity.name = "jatz-request-depot"
  fire("on_built_entity", { entity = entity })
  local printed
  local player = {
    index = 5,
    opened = entity,
    print = function(text)
      printed = text
    end,
  }
  entity.object_name = "LuaEntity"
  game.get_player = function()
    return player
  end
  logistics.describe_freighters = function(described)
    return described == entity and "described" or nil
  end
  check("the command is registered", console["jatz-freighters"] ~= nil)
  console["jatz-freighters"]({ player_index = 5 })
  check("it prints the open depot's freighter slot", printed == "described")
end

do -- A freighter placed from the cursor into an open request depot goes to its slot at once;
  -- moving freighters between inventory and cursor takes nothing in.
  local logistics = require("scripts.logistics")
  local taken
  logistics.take_in_freighters = function(entity, _, moved)
    taken = { entity = entity, moved = moved }
    return moved, 0
  end
  local entity = depot(130)
  entity.name = "jatz-request-depot"
  local pockets, in_pockets = {}, 5
  logistics.count_freighters = function(inventory_)
    return inventory_ == pockets and in_pockets or 0
  end
  local cursor = { valid_for_read = false }
  local player = {
    index = 6,
    valid = true,
    gui = { relative = {} },
    cursor_stack = cursor,
    get_main_inventory = function()
      return pockets
    end,
  }
  game.get_player = function()
    return player
  end
  storage.request_gui = { [6] = entity }
  storage.pocket_freighters = { [6] = 5 }
  -- Picked up into the cursor: still carried.
  in_pockets, taken = 0, nil
  cursor.valid_for_read, cursor.name, cursor.count = true, "jatz-quinityn-freighter", 5
  fire("on_player_main_inventory_changed", { player_index = 6 })
  fire("on_player_cursor_stack_changed", { player_index = 6 })
  check("moving freighters from inventory to cursor takes nothing in", taken == nil)
  -- One placed into the depot's chest from the cursor.
  cursor.count = 4
  fire("on_player_cursor_stack_changed", { player_index = 6 })
  check("one placed from the cursor goes to the slot at once", taken and taken.entity == entity and taken.moved == 1)
end

do -- Z drops use their actual destination before the delayed cursor notification.
  local logistics = require("scripts.logistics")
  local take_in, count = logistics.take_in_freighters, logistics.count_freighters
  local calls, pockets, held = {}, {}, 3
  logistics.take_in_freighters = function(entity, inventory, moved, dropped)
    calls[#calls + 1] = { entity = entity, inventory = inventory, moved = moved, dropped = dropped }
    return moved, 0
  end
  logistics.count_freighters = function()
    return 0
  end
  local target, other = depot(140), depot(150)
  target.name, other.name = "jatz-buffer-depot", "jatz-request-depot"
  local cursor = { valid_for_read = true, name = logistics.freighter, count = held }
  local player = {
    index = 7,
    selected = other,
    cursor_stack = cursor,
    gui = { relative = {} },
    get_main_inventory = function()
      return pockets
    end,
  }
  game.get_player = function()
    return player
  end
  storage.request_gui, storage.pocket_freighters = { [7] = other }, { [7] = held }
  cursor.count = 2
  fire("on_player_dropped_item_into_entity", { player_index = 7, entity = target })
  check(
    "Z moves one freighter into the actual destination before any cursor notification",
    #calls == 1
      and calls[1].entity == target
      and calls[1].inventory == pockets
      and calls[1].moved == 1
      and calls[1].dropped == true
  )
  fire("on_player_cursor_stack_changed", { player_index = 7 })
  check("the delayed cursor event does not handle the same freighter again", #calls == 1)
  storage.pocket_freighters[7] = 5
  cursor.count = 1
  fire("on_player_dropped_item_into_entity", { player_index = 7, entity = target })
  check("a stale carried count cannot turn one Z drop into several", #calls == 2 and calls[2].moved == 1)
  -- Dropping something else does not consume a freighter already waiting in the chest.
  cursor.name, cursor.count = "iron-plate", 2
  fire("on_player_cursor_stack_changed", { player_index = 7 })
  local before = #calls
  cursor.count = 1
  fire("on_player_dropped_item_into_entity", { player_index = 7, entity = target })
  check("an unrelated drop moves no freighters", #calls == before)
  cursor.name, cursor.count = logistics.freighter, 2
  fire("on_player_cursor_stack_changed", { player_index = 7 })
  cursor.count = 1
  target.name = "jatz-provider-depot"
  fire("on_player_dropped_item_into_entity", { player_index = 7, entity = target })
  check("a drop in a provider does not transfer to the open requesting depot", #calls == before)
  logistics.take_in_freighters, logistics.count_freighters = take_in, count
end

do -- The "request from buffer depots" checkbox, and Copy and Paste settings carrying it.
  local logistics = require("scripts.logistics")
  local function requesting(x, name)
    local entity = depot(x)
    entity.name = name
    fire("on_built_entity", { entity = entity })
    return entity
  end
  local source, destination = requesting(160, "jatz-request-depot"), requesting(170, "jatz-request-depot")
  local player = { index = 10, valid = true }
  game.get_player = function()
    return player
  end
  storage.request_gui = { [10] = source }
  fire("on_gui_checked_state_changed", {
    player_index = 10,
    element = { name = "jatz_request_from_buffers", state = true },
  })
  check("ticking the checkbox has the depot request from buffers", logistics.get_from_buffers(source))
  fire("on_entity_settings_pasted", { source = source, destination = destination, player_index = 10 })
  check("Copy and Paste settings carries it", logistics.get_from_buffers(destination))
  local buffer = requesting(180, "jatz-buffer-depot")
  check("buffer depots take requests too", logistics.set_request(buffer, "wood", 5))
  check("but not the request-from-buffers setting", not logistics.set_from_buffers(buffer, true))
end

do -- "Request from buffer depots" survives a blueprint even with no item requested.
  local logistics = require("scripts.logistics")
  local entity = depot(190)
  entity.name = "jatz-request-depot"
  fire("on_built_entity", { entity = entity })
  assert(logistics.set_from_buffers(entity, true))
  local saved
  local blueprint = {
    valid = true,
    object_name = "LuaItemStack",
    valid_for_read = true,
    is_blueprint = true,
    get_blueprint_entities = function()
      return { { entity_number = 1, name = "jatz-request-depot", position = { x = 0, y = 0 } } }
    end,
    set_blueprint_entities = function(entities)
      saved = entities
    end,
  }
  logistics.setup_blueprint(blueprint, { [1] = entity })
  check("the setting is kept with no item requested", saved[1].tags and saved[1].tags.jatz_from_buffers == true)
  local built = depot(200)
  built.name = "jatz-request-depot"
  fire("on_robot_built_entity", { entity = built, tags = saved[1].tags })
  check("and restored on the depot built from it", logistics.get_from_buffers(built))
end

do -- The "full loads only" checkbox, on buffer and request depots alike, carried by Copy and Paste
  -- settings and blueprints.
  local logistics = require("scripts.logistics")
  local function requesting(x, name)
    local entity = depot(x)
    entity.name = name
    fire("on_built_entity", { entity = entity })
    return entity
  end
  local source, destination = requesting(210, "jatz-buffer-depot"), requesting(220, "jatz-request-depot")
  check("off on a new depot", not logistics.get_full_loads(source))
  local player = { index = 11, valid = true }
  game.get_player = function()
    return player
  end
  storage.request_gui = { [11] = source }
  fire("on_gui_checked_state_changed", {
    player_index = 11,
    element = { name = "jatz_request_full_loads", state = true },
  })
  check("ticking the checkbox has a buffer depot send full loads only", logistics.get_full_loads(source))
  fire("on_gui_checked_state_changed", {
    player_index = 11,
    element = { name = "jatz_trash_unrequested", state = true },
  })
  fire("on_entity_settings_pasted", { source = source, destination = destination, player_index = 11 })
  check("Copy and Paste settings carries it to a request depot", logistics.get_full_loads(destination))
  local saved
  local blueprint = {
    valid = true,
    object_name = "LuaItemStack",
    valid_for_read = true,
    is_blueprint = true,
    get_blueprint_entities = function()
      return { { entity_number = 1, name = "jatz-request-depot", position = { x = 0, y = 0 } } }
    end,
    set_blueprint_entities = function(entities)
      saved = entities
    end,
  }
  logistics.setup_blueprint(blueprint, { [1] = destination })
  check("a blueprint keeps it", saved[1].tags and saved[1].tags.jatz_full_loads == true)
  check("trash unrequested is copied and keeps its tag with no request", saved[1].tags.jatz_trash_unrequested == true)
  local built = requesting(230, "jatz-request-depot")
  fire("on_robot_built_entity", { entity = built, tags = saved[1].tags })
  check("and the depot built from it sends full loads only", logistics.get_full_loads(built))
  check("the depot built from it offers unrequested stock", logistics.get_trash_unrequested(built))
  storage.request_gui = { [11] = built }
  fire("on_gui_checked_state_changed", {
    player_index = 11,
    element = { name = "jatz_request_full_loads", state = false },
  })
  check("unticking it turns it off", not logistics.get_full_loads(built))
  fire("on_gui_checked_state_changed", {
    player_index = 11,
    element = { name = "jatz_trash_unrequested", state = false },
  })
  fire("on_entity_settings_pasted", { source = built, destination = source, player_index = 11 })
  check("pasting the off state clears the destination's trash setting", not logistics.get_trash_unrequested(source))
  logistics.setup_blueprint(blueprint, { [1] = built })
  check("a blueprint records when trash unrequested is off", saved[1].tags.jatz_trash_unrequested == false)
  fire("on_robot_built_entity", { entity = destination, tags = saved[1].tags })
  check("building an off blueprint clears a retained trash setting", not logistics.get_trash_unrequested(destination))
  local provider = requesting(240, "jatz-provider-depot")
  check("provider depots have no such setting", not logistics.set_full_loads(provider, true))
  check("provider depots cannot offer trash", not logistics.set_trash_unrequested(provider, true))
  local function blueprinted(entity)
    logistics.setup_blueprint(blueprint, { [1] = entity })
    return saved[1].tags or {}
  end
  local function built_from(tags, x, name)
    local entity = depot(x)
    entity.name = name
    fire("on_robot_built_entity", { entity = entity, tags = tags })
    return entity
  end
  -- A blueprint, and so undo, keeps a depot's "off" too, whatever the startup setting "Full loads
  -- only by default" is: the depot built from it may start with it on (another game, or the setting
  -- changed since), and must still have it off.
  local ROLES = { "jatz-request-depot", "jatz-buffer-depot", "jatz-liquid-request-depot", "jatz-liquid-buffer-depot" }
  local made_off = {}
  local all_off = true
  for index, name in ipairs(ROLES) do
    made_off[name] = blueprinted(requesting(240 + index, name))
    all_off = all_off and made_off[name].jatz_full_loads == false
  end
  check("with it off by default, a blueprint of a depot with it off says so, item and liquid", all_off)
  check("and so does its undo snapshot", logistics.settings_tags(built).jatz_full_loads == false)

  -- The startup setting "Full loads only by default" ticks it on new request and buffer depots,
  -- item and liquid; a depot built from a blueprint still takes the blueprint's own.
  STARTUP["jatz-default-full-loads"] = true
  local on_request, on_buffer = requesting(250, "jatz-request-depot"), requesting(260, "jatz-buffer-depot")
  local on_liquid = requesting(270, "jatz-liquid-request-depot")
  local on_liquid_buffer = requesting(280, "jatz-liquid-buffer-depot")
  check(
    "set on, new request and buffer depots, item and liquid, start with full loads only",
    logistics.get_full_loads(on_request)
      and logistics.get_full_loads(on_buffer)
      and logistics.get_full_loads(on_liquid)
      and logistics.get_full_loads(on_liquid_buffer)
  )
  check(
    "a new provider depot still has no such setting",
    not logistics.get_full_loads(requesting(290, "jatz-provider-depot"))
  )
  check("a depot built before keeps its own", not logistics.get_full_loads(built))
  local off_tags = blueprinted(built)
  check("a blueprint of a depot with it off says so", off_tags.jatz_full_loads == false)
  check("a blueprint of a depot with it on says so", blueprinted(on_request).jatz_full_loads == true)
  check(
    "and a depot built from the blueprint with it off has it off",
    not logistics.get_full_loads(built_from(off_tags, 300, "jatz-request-depot"))
  )
  local kept_off = true
  for index, name in ipairs(ROLES) do
    kept_off = kept_off and not logistics.get_full_loads(built_from(made_off[name], 300 + index, name))
  end
  check("as does one built from a blueprint made while it was off by default, item and liquid", kept_off)
  STARTUP["jatz-default-full-loads"] = false
  check(
    "and one built from a blueprint with it on has it on with it off by default",
    logistics.get_full_loads(built_from(blueprinted(on_request), 305, "jatz-request-depot"))
  )
  check(
    "set off again, new depots start without it",
    not logistics.get_full_loads(requesting(310, "jatz-request-depot"))
  )

  -- Freighter storage, liquid depots only: ticked, pasted, blueprinted and built from the blueprint.
  local storing, pasted_onto = requesting(320, "jatz-liquid-request-depot"), requesting(330, "jatz-liquid-buffer-depot")
  storage.request_gui = { [11] = storing }
  fire("on_gui_checked_state_changed", {
    player_index = 11,
    element = { name = "jatz_request_freighter_storage", state = true },
  })
  check("ticking freighter storage on a liquid request depot", logistics.get_freighter_storage(storing))
  fire("on_entity_settings_pasted", { source = storing, destination = pasted_onto, player_index = 11 })
  check("Copy and Paste settings carries it to a liquid buffer depot", logistics.get_freighter_storage(pasted_onto))
  local storing_tags = blueprinted(storing)
  check("a blueprint keeps it", storing_tags.jatz_freighter_storage == true)
  check(
    "and the depot built from it has it",
    logistics.get_freighter_storage(built_from(storing_tags, 340, "jatz-liquid-request-depot"))
  )
  check("an item depot's blueprint has no such tag", blueprinted(on_request).jatz_freighter_storage == nil)

  check("the minimum load is off by default", logistics.get_minimum_load(source) == 0)
  check(
    "provider and liquid depots reject it",
    not logistics.set_minimum_load(provider, 25) and not logistics.set_minimum_load(storing, 25)
  )
  assert(logistics.set_full_loads(source, true))
  assert(logistics.set_minimum_load(source, 25))
  fire("on_entity_settings_pasted", { source = source, destination = destination, player_index = 11 })
  check(
    "pasting from a buffer copies the minimum and the full-load preference",
    logistics.get_minimum_load(destination) == 25 and logistics.get_full_loads(destination)
  )
  local minimum_tags = blueprinted(destination)
  check("a blueprint saves the minimum without an item request", minimum_tags.jatz_minimum_load == 25)
  local with_minimum = built_from(minimum_tags, 350, "jatz-request-depot")
  check(
    "the built depot takes the minimum and the full-load preference",
    logistics.get_minimum_load(with_minimum) == 25 and logistics.get_full_loads(with_minimum)
  )
  fire("on_entity_settings_pasted", { source = built, destination = with_minimum, player_index = 11 })
  check("pasting an off setting clears the minimum", logistics.get_minimum_load(with_minimum) == 0)
  check(
    "blueprints record off for item depots and omit the setting for liquid depots",
    blueprinted(with_minimum).jatz_minimum_load == 0 and storing_tags.jatz_minimum_load == nil
  )
end

do -- The priority slider: provider depots get a panel with it and their circuit condition; buffer
  -- depots have it above their request; request depots have none.
  local logistics = require("scripts.logistics")
  local relative = element()
  local player = { index = 11, valid = true, gui = { relative = relative } }
  game.get_player = function()
    return player
  end
  -- Only this player's panel: the fake has one player for every index.
  storage.request_gui = {}
  local provider = depot(210)
  fire("on_built_entity", { entity = provider })
  fire("on_gui_opened", { player_index = 11, entity = provider })
  local frame = relative.jatz_request_frame
  local inner = frame and frame.children[1]
  local row = inner and inner.section_network and inner.section_network.priority_row
  check("a provider depot's window gets a panel", frame and frame.caption[1] == "jatz-gui.provider-title")
  check(
    "with network & priority, then only its circuit control section",
    row
      and #inner.children == 4
      and inner.children[2] == inner.section_network
      and inner.children[4] == inner.section_circuit
      and inner.section_circuit.condition_row ~= nil
  )
  local slider = row.jatz_depot_priority
  check(
    "a slider from 1 to 10 in whole steps",
    slider.type == "slider"
      and slider.minimum_value == 1
      and slider.maximum_value == 10
      and slider.value_step == 1
      and slider.discrete_values
  )
  check("showing the depot's priority", slider.slider_value == 5 and row.jatz_depot_priority_value.caption == "5")
  slider.slider_value = 8
  fire("on_gui_value_changed", { player_index = 11, element = slider })
  check("moving it sets the priority", logistics.get_priority(provider) == 8)
  check("and the number beside it", row.jatz_depot_priority_value.caption == "8")
  logistics.set_priority(provider, 3)
  nth[30]()
  check("the open panel isn't rebuilt every refresh", relative.jatz_request_frame == frame)
  check("but follows a priority changed elsewhere", slider.slider_value == 3)

  player.get_main_inventory = function() end
  local buffer = depot(220)
  buffer.name = "jatz-buffer-depot"
  fire("on_built_entity", { entity = buffer })
  fire("on_gui_opened", { player_index = 11, entity = buffer })
  inner = relative.jatz_request_frame.children[1]
  check(
    "a buffer depot's panel has its request",
    inner.section_request
      and inner.section_request.request_row
      and inner.section_request.request_row.jatz_request_status
  )
  local trash = inner.section_rules.jatz_trash_unrequested
  check("the item buffer panel shows Trash unrequested, off by default", trash and trash.state == false)
  assert(logistics.set_trash_unrequested(buffer, true))
  nth[30]()
  check(
    "an open panel refreshes the trash checkbox without rebuilding",
    relative.jatz_request_frame.children[1] == inner and trash.state
  )
  trash.destroy()
  nth[30]()
  inner = relative.jatz_request_frame.children[1]
  check(
    "a panel from before Trash unrequested rebuilds with the saved setting",
    inner.section_rules.jatz_trash_unrequested.state
  )
  check(
    "and a priority slider",
    inner.section_network
      and inner.section_network.priority_row
      and inner.section_network.priority_row.jatz_depot_priority
  )
  check("the buffer also has a minimum-load slider", inner.section_rules.minimum_load_row ~= nil)
  check(
    "ordered as Request, Pickup & load rules, Network & priority, Freighters & fuel, Circuit control",
    #inner.children == 10
      and inner.children[2] == inner.section_request
      and inner.children[4] == inner.section_rules
      and inner.children[6] == inner.section_network
      and inner.children[8] == inner.section_freighters
      and inner.children[10] == inner.section_circuit
  )
  inner.section_network.priority_row.jatz_depot_priority.slider_value = 2
  fire("on_gui_value_changed", { player_index = 11, element = inner.section_network.priority_row.jatz_depot_priority })
  check("which sets the buffer depot's priority", logistics.get_priority(buffer) == 2)
  -- The map's default item request, in stacks of the item chosen.
  STARTUP["jatz-default-item-request"] = 3
  inner.section_request.request_row.jatz_request_item.elem_value = "iron-plate"
  fire("on_gui_elem_changed", { player_index = 11, element = inner.section_request.request_row.jatz_request_item })
  check(
    "an item chosen starts at the default request's stacks",
    logistics.get_request(buffer).count == 300 and inner.section_request.request_row.jatz_request_count.text == "300"
  )
  STARTUP["jatz-default-item-request"] = 1
  nth[30]()
  check("a buffer panel isn't rebuilt either", relative.jatz_request_frame.children[1] == inner)

  local request = depot(230)
  request.name = "jatz-request-depot"
  fire("on_built_entity", { entity = request })
  fire("on_gui_opened", { player_index = 11, entity = request })
  inner = relative.jatz_request_frame.children[1]
  check("a request depot's panel has no priority", inner.section_request and not inner.section_network)
  nth[30]()
  check("and isn't rebuilt for lacking one", relative.jatz_request_frame.children[1] == inner)
  local chooser = inner.section_request.request_row.jatz_request_item
  local amount = inner.section_request.request_row.jatz_request_count
  chooser.elem_value = "iron-plate"
  fire("on_gui_elem_changed", { player_index = 11, element = chooser })
  check("an item chosen starts at one stack", logistics.get_request(request).count == 100 and amount.text == "100")
  amount.text = "1000000"
  fire("on_gui_text_changed", { player_index = 11, element = amount, text = amount.text })
  check("an amount above its 48 stacks is 48 stacks", logistics.get_request(request).count == 4800)
  nth[30]()
  check("the field keeps what is being typed", amount.text == "1000000")
  fire("on_gui_confirmed", { player_index = 11, element = amount })
  check("and shows 48 stacks once confirmed", amount.text == "4800")
  amount.text = "0000"
  fire("on_gui_text_changed", { player_index = 11, element = amount, text = amount.text })
  fire("on_gui_confirmed", { player_index = 11, element = amount })
  check(
    "confirming a quantity of several zeros displays one",
    logistics.get_request(request).count == 0 and amount.text == "0"
  )
  amount.text = "0042"
  fire("on_gui_text_changed", { player_index = 11, element = amount, text = amount.text })
  nth[30]()
  check("leading zeros stay while typing", amount.text == "0042")
  game.tick = game.tick + 120
  nth[30]()
  check(
    "after typing stops the quantity has no leading zeros",
    logistics.get_request(request).count == 42 and amount.text == "42"
  )
  amount.text = ""
  fire("on_gui_text_changed", { player_index = 11, element = amount, text = amount.text })
  game.tick = game.tick + 120
  nth[30]()
  check(
    "a field emptied asks for nothing, and stays empty",
    logistics.get_request(request).count == 0 and amount.text == ""
  )
  amount.text = "1000000"
  fire("on_gui_text_changed", { player_index = 11, element = amount, text = amount.text })
  game.tick = game.tick + 120
  nth[30]()
  check("typing stopped, it shows 48 stacks too", amount.text == "4800")
  assert(logistics.set_request(request, nil))
  local rules = inner.section_rules
  local full_loads = rules.jatz_request_full_loads
  check("it has the full-loads-only checkbox, unticked", full_loads and full_loads.state == false)
  check("but no freighter storage, which is for liquid depots", rules.jatz_request_freighter_storage == nil)
  logistics.set_full_loads(request, true)
  nth[30]()
  check(
    "which follows the setting changed elsewhere (another player, a paste, a mod)",
    relative.jatz_request_frame.children[1] == inner and full_loads.state == true
  )
  local minimum_row = rules.minimum_load_row
  check("the request panel has minimum-load controls", minimum_row ~= nil)
  local minimum_slider = minimum_row.jatz_request_minimum_load_slider
  local minimum = minimum_row.jatz_request_minimum_load_count
  full_loads.state = false
  fire("on_gui_checked_state_changed", { player_index = 11, element = full_loads })
  check("the minimum starts off", minimum.text == "0" and minimum_slider.slider_value == 0 and full_loads.enabled)
  minimum_slider.slider_value = 15
  fire("on_gui_value_changed", { player_index = 11, element = minimum_slider })
  check(
    "moving the slider sets the number and disables Full loads only",
    minimum.text == "15" and logistics.get_minimum_load(request) == 15 and not full_loads.enabled
  )
  minimum.text = "00025"
  fire("on_gui_text_changed", { player_index = 11, element = minimum, text = minimum.text })
  check(
    "the input drops leading zeros immediately and moves the slider",
    minimum.text == "25" and minimum_slider.slider_value == 25 and logistics.get_minimum_load(request) == 25
  )
  assert(logistics.set_full_loads(request, true))
  nth[30]()
  minimum.text = "0000"
  fire("on_gui_text_changed", { player_index = 11, element = minimum, text = minimum.text })
  check(
    "typing zero restores the prior Full loads only choice",
    minimum.text == "0" and minimum_slider.slider_value == 0 and full_loads.enabled and full_loads.state
  )
  full_loads.state = false
  fire("on_gui_checked_state_changed", { player_index = 11, element = full_loads })
  minimum.text = ""
  fire("on_gui_text_changed", { player_index = 11, element = minimum, text = minimum.text })
  nth[30]()
  check("clearing the input leaves room to type", minimum.text == "" and minimum_slider.slider_value == 0)
  fire("on_gui_confirmed", { player_index = 11, element = minimum })
  check("confirming an empty minimum shows off as zero", minimum.text == "0")
  assert(logistics.set_minimum_load(request, 75))
  nth[30]()
  check(
    "an external setting change refreshes the whole row",
    minimum.text == "75" and minimum_slider.slider_value == 75 and not full_loads.enabled
  )
  local from_buffers = inner.section_request.jatz_request_from_buffers
  check("it has the request-from-buffers checkbox, unticked", from_buffers and from_buffers.state == false)
  logistics.set_from_buffers(request, true)
  nth[30]()
  check(
    "which follows the setting changed elsewhere too",
    relative.jatz_request_frame.children[1] == inner and from_buffers.state == true
  )
  logistics.set_from_buffers(request, false)
  nth[30]()
  check("and back off", from_buffers.state == false)
  -- A panel left open across the update that added the checkbox: rebuilt with it.
  assert(logistics.set_full_loads(request, true))
  full_loads.destroy()
  nth[30]()
  inner = relative.jatz_request_frame.children[1]
  check(
    "a panel from before the checkbox is rebuilt with it, ticked as the depot is",
    inner.section_rules.jatz_request_full_loads and inner.section_rules.jatz_request_full_loads.state == true
  )
end

do -- Both item depot panels keep the two load rules mutually exclusive.
  local logistics = require("scripts.logistics")
  local relative = element()
  local player = { index = 11, valid = true, gui = { relative = relative } }
  game.get_player = function()
    return player
  end
  player.get_main_inventory = function() end
  storage.request_gui = {}
  for index, role in ipairs({ "request", "buffer" }) do
    local entity = depot(230 + index * 10)
    entity.name = "jatz-" .. role .. "-depot"
    fire("on_built_entity", { entity = entity })
    assert(logistics.set_full_loads(entity, true))
    fire("on_gui_opened", { player_index = 11, entity = entity })
    local panel = relative.jatz_request_frame.children[1]
    local rules = panel.section_rules or panel
    local full = rules.jatz_request_full_loads
    local row = rules.minimum_load_row
    local slider, field = row.jatz_request_minimum_load_slider, row.jatz_request_minimum_load_count
    check(
      role .. " opens with the minimum disabled when Full loads only is active",
      slider.enabled == false and field.enabled == false
    )
    nth[30]()
    check(
      role .. " keeps both minimum inputs disabled after refresh",
      slider.enabled == false and field.enabled == false
    )

    full.state = false
    fire("on_gui_checked_state_changed", { player_index = 11, element = full })
    check(
      role .. " unticking Full loads only immediately enables both minimum inputs",
      slider.enabled and field.enabled
    )
    assert(logistics.set_full_loads(entity, true))
    -- The panel still shows the old state until refresh. Neither handler may trust it.
    slider.slider_value = 12
    fire("on_gui_value_changed", { player_index = 11, element = slider })
    check(
      role .. " restores the controls immediately after a stale slider event",
      logistics.get_minimum_load(entity) == 0 and slider.slider_value == 0 and full.state and not slider.enabled
    )
    assert(logistics.set_full_loads(entity, false))
    nth[30]()
    assert(logistics.set_full_loads(entity, true))
    field.text = "24"
    fire("on_gui_text_changed", { player_index = 11, element = field, text = field.text })
    check(
      role .. " restores the controls immediately after a stale text event",
      logistics.get_minimum_load(entity) == 0 and field.text == "0" and full.state and not field.enabled
    )

    full.state = false
    fire("on_gui_checked_state_changed", { player_index = 11, element = full })
    slider.slider_value = 12
    fire("on_gui_value_changed", { player_index = 11, element = slider })
    check(role .. " setting a minimum disables Full loads only", not full.enabled and field.text == "12")
    full.state = true
    fire("on_gui_checked_state_changed", { player_index = 11, element = full })
    check(
      role .. " restores the checkbox immediately after a stale click while the minimum is positive",
      not logistics.get_full_loads(entity) and not full.state and not full.enabled
    )
    assert(logistics.set_full_loads(entity, true))
    nth[30]()
    check(
      role .. " can still edit a saved minimum that overrides the full-load preference",
      slider.enabled and field.enabled
    )
    field.text = ""
    fire("on_gui_text_changed", { player_index = 11, element = field, text = field.text })
    nth[30]()
    check(
      role .. " can empty a saved minimum before typing a replacement",
      field.enabled and field.text == "" and slider.slider_value == 12 and logistics.get_minimum_load(entity) == 12
    )
    field.text = "24"
    fire("on_gui_text_changed", { player_index = 11, element = field, text = field.text })
    check(
      role .. " applies a replacement minimum",
      logistics.get_minimum_load(entity) == 24 and slider.slider_value == 24
    )
    field.text = ""
    fire("on_gui_text_changed", { player_index = 11, element = field, text = field.text })
    assert(logistics.set_minimum_load(entity, 15))
    fire("on_gui_confirmed", { player_index = 11, element = field })
    check(
      role .. " an empty confirmation preserves a newer external minimum",
      field.text == "15" and slider.slider_value == 15
    )
    assert(logistics.set_minimum_load(entity, 9))
    field.text = ""
    fire("on_gui_text_changed", { player_index = 11, element = field, text = field.text })
    fire("on_gui_confirmed", { player_index = 11, element = field })
    check(
      role .. " an empty edit cannot clear a newer minimum that has not been displayed",
      logistics.get_minimum_load(entity) == 9 and field.text == "9" and slider.slider_value == 9
    )
    field.text = ""
    fire("on_gui_text_changed", { player_index = 11, element = field, text = field.text })
    fire("on_gui_confirmed", { player_index = 11, element = field })
    check(
      role .. " confirming a blank clears the minimum and restores the saved full-load preference",
      full.enabled and full.state and slider.enabled == false and field.enabled == false
    )
  end
end

do -- Priority in blueprints: kept for provider and buffer depots, and restored when built.
  local logistics = require("scripts.logistics")
  local provider, plain, buffer = depot(240), depot(250), depot(260)
  buffer.name = "jatz-buffer-depot"
  for _, entity in ipairs({ provider, plain, buffer }) do
    fire("on_built_entity", { entity = entity })
  end
  assert(logistics.set_priority(provider, 8) and logistics.set_priority(buffer, 2))
  assert(logistics.set_request(buffer, "wood", 5))
  local saved
  local blueprint = {
    valid = true,
    object_name = "LuaItemStack",
    valid_for_read = true,
    is_blueprint = true,
    get_blueprint_entities = function()
      return {
        { entity_number = 1, name = "jatz-provider-depot", position = { x = 0, y = 0 } },
        { entity_number = 2, name = "jatz-provider-depot", position = { x = 4, y = 0 } },
        { entity_number = 3, name = "jatz-buffer-depot", position = { x = 8, y = 0 } },
      }
    end,
    set_blueprint_entities = function(entities)
      saved = entities
    end,
  }
  logistics.setup_blueprint(blueprint, { provider, plain, buffer })
  check("a provider's priority is kept", saved[1].tags and saved[1].tags.jatz_priority == 8)
  check("one left at 5 has no tags", saved[2].tags == nil)
  check(
    "a buffer depot keeps its priority and its request",
    saved[3].tags and saved[3].tags.jatz_priority == 2 and saved[3].tags.jatz_request.item == "wood"
  )
  local built, built_buffer, odd = depot(270), depot(280), depot(290)
  built_buffer.name = "jatz-buffer-depot"
  fire("on_robot_built_entity", { entity = built, tags = saved[1].tags })
  fire("on_robot_built_entity", { entity = built_buffer, tags = saved[3].tags })
  fire("on_robot_built_entity", { entity = odd, tags = { jatz_priority = "high" } })
  check("a provider built from it gets the priority", logistics.get_priority(built) == 8)
  check("so does a buffer depot", logistics.get_priority(built_buffer) == 2)
  check("a malformed priority tag is ignored", logistics.get_priority(odd) == 5)
end

do -- Liquid depots: the same panels, beside the storage tank window, choosing a fluid.
  local logistics = require("scripts.logistics")
  local relative = element()
  local player = { index = 12, valid = true, gui = { relative = relative }, get_main_inventory = function() end }
  game.get_player = function()
    return player
  end
  storage.request_gui = {}
  local function liquid(x, name)
    local entity = depot(x)
    entity.name = name
    entity.get_fluid_count = function()
      return 0
    end
    entity.get_fluid_contents = function()
      return {}
    end
    entity.get_fluid_capacity = function()
      return 25000
    end
    fire("on_built_entity", { entity = entity })
    return entity
  end
  local request = liquid(300, "jatz-liquid-request-depot")
  check("a liquid request depot gets a truck chest", surface.created[#surface.created].name == "jatz-truck-chest")
  fire("on_gui_opened", { player_index = 12, entity = request })
  local frame = relative.jatz_request_frame
  -- Factorio 2.1 has no storage_tank_gui (removed in 2.1): storage tanks open the pipe window.
  check(
    "its panel is beside the storage tank's window, a pipe window",
    frame.anchor.gui == "relative_gui_type.pipe_gui"
  )
  check("and no inventory of its own when the player has none", relative.jatz_depot_inventory == nil)
  check("titled for a liquid request depot", frame.caption[1] == "jatz-gui.liquid-request-title")
  local inner = frame.children[1]
  local chooser = inner.section_request.request_row.jatz_request_item
  check("it chooses a fluid", chooser.elem_type == "fluid")
  -- FluidPrototypeFilter's filters in the 2.1 API; anything else is an error when the panel opens.
  local fluid_filters = {
    hidden = true,
    name = true,
    subgroup = true,
    ["default-temperature"] = true,
    ["max-temperature"] = true,
    ["heat-capacity"] = true,
    ["fuel-value"] = true,
    ["emissions-multiplier"] = true,
    ["gas-temperature"] = true,
  }
  local valid, parameters_hidden = true, false
  for _, filter in ipairs(chooser.elem_filters) do
    valid = valid and fluid_filters[filter.filter] == true
    parameters_hidden = parameters_hidden
      or (filter.filter == "subgroup" and filter.subgroup == "parameters" and filter.invert)
  end
  check("with only filters fluids have", valid)
  check("leaving out blueprint parameter fluids", parameters_hidden)
  check("with the request-from-buffers checkbox", inner.section_request.jatz_request_from_buffers ~= nil)
  check("and the full-loads-only checkbox", inner.section_rules.jatz_request_full_loads ~= nil)
  check("liquid depots have no Trash unrequested checkbox", inner.section_rules.jatz_trash_unrequested == nil)
  check("and no priority", inner.section_network == nil)
  check(
    "and a freighter slot",
    inner.section_freighters
      and inner.section_freighters.freighter_row
      and inner.section_freighters.freighter_row.jatz_request_freighters
  )
  check(
    "and its freighters' fuel under it",
    inner.section_freighters.freighter_fuel
      and inner.section_freighters.freighter_fuel.visible
      and inner.section_freighters.freighter_fuel.caption[1] == "jatz-gui.freighter-fuel-none"
      and inner.section_freighters.freighter_fuel.tooltip[1] == "jatz-gui.freighter-fuel-tooltip"
  )
  -- What a full tank holds is each of its freighters' own (a better freighter's holds more,
  -- scripts/quality.lua), not a normal one's: one full rare freighter's 32 MJ isn't said to be more
  -- than a full tank (the review of 690429b).
  local freighter_fuel = logistics.freighter_fuel
  local function tanks_said(home_tanks, out_tanks)
    logistics.freighter_fuel = function()
      local home = {}
      for index, tank in ipairs(home_tanks) do
        home[index] = tank
      end
      local out = {}
      for index, tank in ipairs(out_tanks) do
        out[index] = tank
      end
      return {
        home = home,
        out = out,
        capacity = 20000000,
        home_tanks = home_tanks,
        out_tanks = out_tanks,
        used = true,
      }
    end
    fire("on_gui_opened", { player_index = 12, entity = request })
    logistics.freighter_fuel = freighter_fuel
    return relative.jatz_request_frame.children[1].section_freighters.freighter_fuel.tooltip[4]
  end
  local function caption_of(said, joules)
    local caption = logistics.energy_caption(joules)
    return type(said) == "table" and said[1] == caption[1] and said[2] == caption[2]
  end
  local said = tanks_said({}, {})
  check("no freighters: a normal tank", said[1] == "jatz-gui.freighter-fuel-tank" and caption_of(said[2], 20000000))
  said = tanks_said({ 20000000 }, { 20000000 })
  check("normal freighters: a normal tank", said[1] == "jatz-gui.freighter-fuel-tank" and caption_of(said[2], 20000000))
  said = tanks_said({ 32000000 }, {})
  check("one rare freighter: its own tank", said[1] == "jatz-gui.freighter-fuel-tank" and caption_of(said[2], 32000000))
  said = tanks_said({ 20000000 }, { 32000000, 20000000 })
  check(
    "a mixed fleet: each size, smallest first",
    said[1] == "jatz-gui.freighter-fuel-tanks"
      and caption_of(said[2][2], 20000000)
      and said[2][3] == ", "
      and caption_of(said[2][4], 32000000)
      and #said[2] == 4
  )
  fire("on_gui_opened", { player_index = 12, entity = request })
  inner = relative.jatz_request_frame.children[1]
  chooser = inner.section_request.request_row.jatz_request_item
  chooser.elem_value = "water"
  fire("on_gui_elem_changed", { player_index = 12, element = chooser })
  local request_set = logistics.get_request(request)
  check("a fluid chosen starts at 1000", request_set and request_set.item == "water" and request_set.count == 1000)
  local amount = inner.section_request.request_row.jatz_request_count
  -- Typed key by key: the field isn't rewritten under the cursor, so each key adds to what was typed.
  for length = 1, 7 do
    amount.text = string.sub("1000000", 1, length)
    fire("on_gui_text_changed", { player_index = 12, element = amount, text = amount.text })
  end
  check("an amount above the tank's size is its size", logistics.get_request(request).count == 25000)
  check("keeping the amount typed, key by key", logistics.get_request(request).asked == 1000000)
  fire("on_gui_confirmed", { player_index = 12, element = amount })
  check("in the field too, once confirmed", amount.text == "25000")
  -- Another fluid chosen keeps the amount typed, not the 25,000 the field shows: so ticking freighter
  -- storage later still raises it.
  prototypes.fluid.steam = { fuel_value = 0 }
  chooser.elem_value = "steam"
  fire("on_gui_elem_changed", { player_index = 12, element = chooser })
  request_set = logistics.get_request(request)
  check(
    "another fluid chosen keeps the amount typed",
    request_set.item == "steam" and request_set.asked == 1000000 and amount.text == "25000"
  )
  chooser.elem_value = "water"
  fire("on_gui_elem_changed", { player_index = 12, element = chooser })
  check("and so does the first again", logistics.get_request(request).asked == 1000000)
  prototypes.fluid.steam = nil
  local rules = inner.section_rules
  check("the liquid depot has no minimum-items slider", rules.minimum_load_row == nil)
  local freighter_storage = rules.jatz_request_freighter_storage
  check("it has the freighter storage checkbox, unticked", freighter_storage and freighter_storage.state == false)
  check("with what its freighters hold hidden", rules.freighter_stored and not rules.freighter_stored.visible)
  -- A force with no freighter research: they carry 750 each.
  local technologies, force = prototypes.technology, request.force
  prototypes.technology, request.force = {}, { name = "player", index = 1, technologies = {} }
  local parked = script_inventory()
  parked[1].count = 40
  storage.depots[request.unit_number].trucks = parked
  freighter_storage.state = true
  fire("on_gui_checked_state_changed", { player_index = 12, element = freighter_storage })
  check("ticking it uses the depot's freighters as storage", logistics.get_freighter_storage(request))
  check(
    "it asks for what its 40 freighters carry, in the field too",
    logistics.get_request(request).count == 30000 and amount.text == "30000"
  )
  check(
    "and shows what they hold, of the 5,000 they add",
    rules.freighter_stored.visible
      and rules.freighter_stored.caption[1] == "jatz-gui.freighter-stored"
      and rules.freighter_stored.caption[3] == 0
      and rules.freighter_stored.caption[4] == 5000
  )
  parked[1].count = 20
  -- (The depot's once-a-second check fits its request to what it can hold.)
  logistics.fit_request(storage.depots[request.unit_number])
  nth[30]()
  check("with fewer freighters the field follows", amount.text == "25000")
  amount.text = "10000000"
  fire("on_gui_text_changed", { player_index = 12, element = amount, text = amount.text })
  parked[1].count = 40
  logistics.fit_request(storage.depots[request.unit_number])
  nth[30]()
  check("but not over an amount being typed", amount.text == "10000000")
  freighter_storage.state = false
  fire("on_gui_checked_state_changed", { player_index = 12, element = freighter_storage })
  check(
    "unticking it asks for the tank's size again",
    not logistics.get_freighter_storage(request) and logistics.get_request(request).count == 25000
  )
  amount.text = "1000000"
  fire("on_gui_text_changed", { player_index = 12, element = amount, text = amount.text })
  fire("on_gui_confirmed", { player_index = 12, element = amount })
  parked[1].count = 0
  storage.depots[request.unit_number].trucks = nil
  prototypes.technology, request.force = technologies, force

  local buffer = liquid(310, "jatz-liquid-buffer-depot")
  fire("on_gui_opened", { player_index = 12, entity = buffer })
  inner = relative.jatz_request_frame.children[1]
  check(
    "a liquid buffer depot groups Request, Pickup & load rules, then Network & priority",
    inner.children[2] == inner.section_request
      and inner.children[4] == inner.section_rules
      and inner.children[6] == inner.section_network
      and inner.section_network.priority_row ~= nil
  )
  STARTUP["jatz-default-fluid-request"] = 2000
  inner.section_request.request_row.jatz_request_item.elem_value = "water"
  fire("on_gui_elem_changed", { player_index = 12, element = inner.section_request.request_row.jatz_request_item })
  check(
    "a fluid chosen starts at the default fluid request",
    logistics.get_request(buffer).count == 2000 and inner.section_request.request_row.jatz_request_count.text == "2000"
  )
  STARTUP["jatz-default-fluid-request"] = 1000000
  inner.section_request.request_row.jatz_request_count.text = ""
  fire("on_gui_elem_changed", { player_index = 12, element = inner.section_request.request_row.jatz_request_item })
  check(
    "one above the tank's size is its size, in the field too",
    logistics.get_request(buffer).count == 25000
      and inner.section_request.request_row.jatz_request_count.text == "25000"
  )
  STARTUP["jatz-default-fluid-request"] = 1000
  local provider = liquid(320, "jatz-liquid-provider-depot")
  fire("on_gui_opened", { player_index = 12, entity = provider })
  frame = relative.jatz_request_frame
  check(
    "a liquid provider depot gets the priority panel",
    frame.caption[1] == "jatz-gui.liquid-provider-title"
      and frame.children[1].section_network
      and frame.children[1].section_network.priority_row ~= nil
  )
  nth[30]()
  check("which refresh leaves alone", relative.jatz_request_frame == frame)

  -- Blueprints: the request and freighters as tags, no insert plan (a storage tank has no chest);
  -- the depot built from it asks robots for its freighters into its truck chest.
  local saved
  local blueprint = {
    valid = true,
    object_name = "LuaItemStack",
    valid_for_read = true,
    is_blueprint = true,
    get_blueprint_entities = function()
      return { { entity_number = 1, name = "jatz-liquid-request-depot", position = { x = 0, y = 0 } } }
    end,
    set_blueprint_entities = function(entities)
      saved = entities
    end,
  }
  local slot = script_inventory()
  slot[1].count = 4 -- four freighters in its slot
  storage.depots[request.unit_number].trucks = slot
  logistics.setup_blueprint(blueprint, { request })
  local tags = saved[1].tags
  check("a liquid request depot's blueprint keeps its request", tags and tags.jatz_request.item == "water")
  check("and freighter storage, off", tags.jatz_freighter_storage == false)
  local settings = saved[2] and saved[2].control_behavior.decider_conditions.conditions[1]
  -- The amount set (1,000,000 typed above), not as far as this tank holds: the depot built from it
  -- asks for that as far as it can hold, which freighter storage can make more.
  check(
    "and its request settings, as a fluid",
    saved[2].name == "jatz-depot-settings"
      and settings.first_signal.type == "fluid"
      and settings.first_signal.name == "water"
      and settings.constant == 1000000
  )
  check("and how many freighters", tags.jatz_freighters == 4)
  local freighter_settings = saved[2] and saved[2].control_behavior.decider_conditions.conditions[2]
  check(
    "in its request settings too, as a number with no signal",
    freighter_settings and freighter_settings.first_signal == nil and freighter_settings.constant == 4
  )
  check("without an insert plan", saved[1].items == nil)
  local asked
  local match = logistics.match_freighters
  logistics.match_freighters = function(entity, count)
    asked = { entity = entity, count = count }
  end
  local built = liquid(330, "jatz-liquid-request-depot")
  built.valid = true
  fire("on_robot_built_entity", { entity = built, tags = tags })
  logistics.match_freighters = match
  check("the depot built from it asks robots for them", asked and asked.entity == built and asked.count == 4)
  check("and requests the fluid", logistics.get_request(built).item == "water")
end

do -- Mining Drones' mining depot: a provider depot that lays road behind it, with a priority panel.
  local logistics = require("scripts.logistics")
  local registered = false
  for _, filter in ipairs(filters.on_built_entity) do
    registered = registered or filter.name == "mining-depot"
  end
  check("building a mining depot is handled", registered)
  -- 5 by 8 tiles, facing north: its loading zone is the tile (400, 4), behind its southern end.
  local mine = depot(400)
  mine.name, mine.type, mine.position = "mining-depot", "assembling-machine", { x = 400.5, y = 0 }
  cell(400, 4).name = "concrete"
  fire("on_built_entity", { entity = mine })
  check("it lays road behind it", cell(400, 4).name == "jatz-depot-road")
  check("and is a provider depot", logistics.get_priority(mine) == 5)
  local relative = element()
  local player = { index = 13, valid = true, gui = { relative = relative } }
  game.get_player = function()
    return player
  end
  storage.request_gui = {}
  fire("on_gui_opened", { player_index = 13, entity = mine })
  local frame = relative.jatz_request_frame
  local inner = frame and frame.children[1]
  check(
    "whose provider panel, network & priority then circuit control, is beside its assembling machine window",
    frame
      and frame.anchor.gui == "relative_gui_type.assembling_machine_gui"
      and #inner.children == 4
      and inner.children[2] == inner.section_network
      and inner.section_network.priority_row ~= nil
      and inner.children[4] == inner.section_circuit
      and inner.section_circuit.condition_row ~= nil
  )
  -- Turned east it is 8 by 5, centred on a tile edge across: its loading zone is the tile (395, 0).
  mine.direction, mine.position = defines.direction.east, { x = 400, y = 0.5 }
  fire("on_player_rotated_entity", { entity = mine })
  check("turned, its road follows", cell(395, 0).name == "jatz-depot-road" and cell(400, 4).name == "concrete")
  removed(mine)
  check("removed, the ground comes back", cell(395, 0).name == "grass-1")
end

do -- The Fuel depot's panel: its liquid fuel, which has no window of its own, and a flush button.
  local relative = element()
  local player = { index = 13, valid = true, gui = { relative = relative } }
  game.get_player = function()
    return player
  end
  storage.request_gui = {}
  local fuel = depot(400)
  fuel.name = "jatz-fuel-depot"
  fire("on_built_entity", { entity = fuel })
  local tank = surface.created[#surface.created]
  check("building a Fuel depot makes its tank, facing as it does", tank.name == "jatz-fuel-depot-tank")
  fire("on_gui_opened", { player_index = 13, entity = fuel })
  local frame = relative.jatz_request_frame
  local inner = frame and frame.children[1]
  local row = inner and inner.section_fuel and inner.section_fuel.fuel_row
  check("a Fuel depot's window gets a panel", frame and frame.caption[1] == "jatz-gui.fuel-title")
  check("anchored to its chest window", frame.anchor.gui == "relative_gui_type.container_gui")
  check("showing the fluid in its tank", row and row.jatz_fuel_fluid.sprite == "fluid/water")
  local caption = row.jatz_fuel_amount.caption
  check("how much, and that it doesn't burn", caption[2][2] == 300 and caption[4][1] == "jatz-gui.fuel-not-burnable")
  check("with no priority", inner.section_network == nil)
  fire("on_gui_click", { player_index = 13, element = row.jatz_fuel_flush })
  check("flush empties the tank", tank.held.amount == 0 and row.jatz_fuel_amount.caption[2] == 0)
  check("and the panel shows it empty", row.jatz_fuel_fluid.sprite == "")
  nth[30]()
  check("refresh leaves the panel in place", relative.jatz_request_frame == frame)
end

do -- Every delivery depot's panel ends with its enable/disable circuit condition.
  local logistics = require("scripts.logistics")
  local relative = element()
  local player = { index = 14, valid = true, gui = { relative = relative }, get_main_inventory = function() end }
  game.get_player = function()
    return player
  end
  storage.request_gui = {}
  local provider = depot(400)
  fire("on_built_entity", { entity = provider })
  fire("on_gui_opened", { player_index = 14, entity = provider })
  local inner = relative.jatz_request_frame.children[1]
  local section = inner.section_circuit
  check("a provider depot's panel has the circuit condition", section and section.circuit_row and section.condition_row)
  local light = section.circuit_row.jatz_circuit_status
  check("unticked, its light is grey", light.sprite == "utility/status_inactive")
  local box = section.circuit_row.jatz_circuit_enabled
  box.state = true
  fire("on_gui_checked_state_changed", { player_index = 14, element = box })
  local row = section.condition_row
  row.jatz_circuit_first.elem_value = { type = "virtual", name = "signal-A" }
  fire("on_gui_elem_changed", { player_index = 14, element = row.jatz_circuit_first })
  row.jatz_circuit_comparator.selected_index = 2
  fire("on_gui_selection_state_changed", { player_index = 14, element = row.jatz_circuit_comparator })
  row.jatz_circuit_constant.text = "-7"
  fire("on_gui_text_changed", { player_index = 14, element = row.jatz_circuit_constant, text = "-7" })
  local circuit = logistics.get_circuit(provider)
  check(
    "ticking it and setting the condition stores it",
    circuit.enabled
      and circuit.condition.first_signal.name == "signal-A"
      and circuit.condition.comparator == ">"
      and circuit.condition.constant == -7
  )
  check("with no wire, its light stays grey", light.sprite == "utility/status_inactive")
  row.jatz_circuit_first.elem_value = { type = "virtual", name = "signal-each" }
  fire("on_gui_elem_changed", { player_index = 14, element = row.jatz_circuit_first })
  check("each is refused and cleared", row.jatz_circuit_first.elem_value == nil)
  -- Wired, the condition decides: signal-A > -7.
  local value = 0
  provider.get_circuit_network = function(connector)
    return connector == defines.wire_connector_id.circuit_red
        and {
          get_signal = function()
            return value
          end,
        }
      or nil
  end
  row.jatz_circuit_first.elem_value = { type = "virtual", name = "signal-A" }
  fire("on_gui_elem_changed", { player_index = 14, element = row.jatz_circuit_first })
  nth[30]()
  check("wired, and holding, its light is green", light.sprite == "utility/status_working")
  value = -9
  nth[30]()
  check("not holding, red", light.sprite == "utility/status_not_working")
  -- What the condition reads: the circuit network by default, or the depot's own contents.
  local modes = section.circuit_mode_row
  check(
    "the circuit network is chosen to start with",
    modes.jatz_circuit_mode_network.state and not modes.jatz_circuit_mode_contents.state
  )
  modes.jatz_circuit_mode_contents.state = true
  fire("on_gui_checked_state_changed", { player_index = 14, element = modes.jatz_circuit_mode_contents })
  check("choosing its own contents stores it", logistics.get_circuit(provider).mode == "contents")
  check("and shows only that choice", not modes.jatz_circuit_mode_network.state)
  -- It holds no signal-A: 0 > -7.
  check("which the light follows, wire or not", light.sprite == "utility/status_working")

  local request = depot(410)
  request.name = "jatz-request-depot"
  fire("on_built_entity", { entity = request })
  fire("on_gui_opened", { player_index = 14, entity = request })
  inner = relative.jatz_request_frame.children[1]
  check(
    "so does a request depot's, with what it also sends under it",
    inner.section_circuit
      and inner.children[#inner.children] == inner.section_circuit
      and inner.section_circuit.circuit_row ~= nil
      and inner.section_circuit.children[#inner.section_circuit.children - 1] == inner.section_circuit.condition_row
      and inner.section_circuit.children[#inner.section_circuit.children] == inner.section_circuit.outputs_row
  )

  -- Copy and Paste settings, and blueprints, carry it.
  fire("on_entity_settings_pasted", { source = provider, destination = request })
  check(
    "pasting copies it",
    logistics.get_circuit(request).condition.constant == -7 and logistics.get_circuit(request).mode == "contents"
  )
  local saved
  local blueprint = {
    valid = true,
    object_name = "LuaItemStack",
    valid_for_read = true,
    is_blueprint = true,
    get_blueprint_entities = function()
      return { { entity_number = 1, name = "jatz-provider-depot", position = { x = 0, y = 0 } } }
    end,
    set_blueprint_entities = function(entities)
      saved = entities
    end,
  }
  logistics.setup_blueprint(blueprint, { provider })
  local tag = saved[1].tags and saved[1].tags.jatz_circuit
  check(
    "a blueprint keeps it as a tag",
    tag and tag.enabled and tag.condition.first_signal.name == "signal-A" and tag.mode == "contents"
  )
  local built = depot(420)
  fire("on_robot_built_entity", { entity = built, tags = saved[1].tags })
  check(
    "and a depot built from it gets it",
    logistics.get_circuit(built).enabled and logistics.get_circuit(built).mode == "contents"
  )
  -- Ticked with no condition set yet: the tick is kept.
  local ticked = depot(440)
  fire("on_built_entity", { entity = ticked })
  logistics.set_circuit(ticked, true, nil)
  logistics.setup_blueprint(blueprint, { ticked })
  local copy = depot(450)
  fire("on_robot_built_entity", { entity = copy, tags = saved[1].tags })
  check("a ticked checkbox without a condition is kept too", logistics.get_circuit(copy).enabled)
  local plain = depot(430)
  fire("on_robot_built_entity", { entity = plain, tags = { jatz_circuit = { enabled = true, condition = "x" } } })
  check("a malformed tag is ignored", not logistics.get_circuit(plain).enabled)
end

do -- The road network monitor shows what the provider and buffer depots on its road hold.
  local logistics = require("scripts.logistics")
  local road_monitor = require("scripts.road-monitor")
  check("once a second runs through control.lua", nth[60] ~= nil)
  local function holding(entity, contents)
    entity.get_inventory = function()
      return {
        get_item_count = function()
          return 0
        end,
        get_contents = function()
          return contents
        end,
      }
    end
    fire("on_built_entity", { entity = entity })
    return entity
  end
  -- P1 at x = 500 and a liquid provider at 504 joined by road; a request depot at 508 too; P3 at
  -- 520 on its own; the monitor beside P1's loading zone.
  for x = 501, 507 do
    cell(x, 2).name = "jatz-road"
  end
  local p1 = holding(depot(500), {
    { name = "iron-plate", quality = "normal", count = 10 },
    { name = "iron-plate", quality = "uncommon", count = 2 },
  })
  local storage_depot = depot(501)
  storage_depot.name = "jatz-storage-depot"
  holding(storage_depot, { { name = "steel-plate", quality = "normal", count = 43 } })
  local liquid = depot(504)
  liquid.name = "jatz-liquid-provider-depot"
  liquid.get_fluid_contents = function()
    return { water = 1500.5 }
  end
  fire("on_built_entity", { entity = liquid })
  local request = depot(508)
  request.name = "jatz-request-depot"
  holding(request, { { name = "wood", quality = "normal", count = 5 } })
  holding(depot(520), { { name = "iron-plate", quality = "normal", count = 99 } })
  -- A mining depot (Mining Drones) loading from the same road: an assembling machine, with its ore
  -- in its output inventory and no chest. Facing north, it loads from the tile behind it, (506, 2).
  local mine = depot(506)
  mine.name, mine.type, mine.position = "mining-depot", "assembling-machine", { x = 506.5, y = -2 }
  mine.get_inventory = function()
    return nil
  end
  function mine.get_output_inventory()
    return {
      get_contents = function()
        return { { name = "iron-ore", quality = "normal", count = 4 } }
      end,
    }
  end
  fire("on_built_entity", { entity = mine })
  -- Another force's provider on the same road: deliveries never use it, nor does the monitor.
  local foreign = depot(496)
  foreign.force = "enemy"
  for x = 497, 499 do
    cell(x, 2).name = "jatz-road"
  end
  holding(foreign, { { name = "copper-plate", quality = "normal", count = 7 } })
  local sections = {}
  local behavior = {
    sections_count = 0,
    get_section = function(index)
      return sections[index]
    end,
    add_section = function()
      sections[#sections + 1] = { is_manual = true, filters = {} }
      return sections[#sections]
    end,
    remove_section = function(index)
      table.remove(sections, index)
    end,
  }
  setmetatable(behavior, {
    __index = function(_, key)
      if key == "sections_count" then
        return #sections
      end
    end,
  })
  behavior.sections_count = nil
  next_unit = next_unit + 1
  local monitor = {
    valid = true,
    name = "jatz-road-monitor",
    unit_number = next_unit,
    position = { x = 500.5, y = 3.5 },
    surface = surface,
    surface_index = 1,
    force = player_force,
    operable = true,
    get_circuit_network = function()
      return nil
    end,
    get_or_create_control_behavior = function()
      return behavior
    end,
  }
  fire("on_built_entity", { entity = monitor })
  check("a monitor can be opened, to its panel", monitor.operable == true)
  road_monitor.update()
  local function shown()
    local seen = {}
    for _, section in ipairs(sections) do
      for _, filter in ipairs(section.filters) do
        seen[filter.value.type .. ":" .. filter.value.name .. ":" .. filter.value.quality] = filter.min
      end
    end
    return seen
  end
  local seen = shown()
  check(
    "it shows a provider's items, each quality its own signal",
    seen["item:iron-plate:normal"] == 10 and seen["item:iron-plate:uncommon"] == 2
  )
  check("and a liquid provider's fluid, in whole units", seen["fluid:water:normal"] == 1500)
  check("but not a request depot's items", seen["item:wood:normal"] == nil)
  check("nor another force's", seen["item:copper-plate:normal"] == nil)
  check("and a storage depot's items", seen["item:steel-plate:normal"] == 43)
  check("and a mining depot's output", seen["item:iron-ore:normal"] == 4)
  check("nor a provider on another road", #sections == 1 and #sections[1].filters == 5)
  -- What it reads is chosen in its panel, which opening it shows instead of the combinator's own
  -- window. A buffer depot holding 3 stone joins the road, and the request depot asks for 12 wood
  -- (it holds 5).
  local buffer = depot(502)
  buffer.name = "jatz-buffer-depot"
  holding(buffer, { { name = "stone", quality = "normal", count = 3 } })
  request.get_inventory = function()
    local chest = {
      get_item_count = function(id)
        return (type(id) == "table" and id.name or id) == "wood" and 5 or 0
      end,
      get_insertable_count = function()
        return 100
      end,
      get_contents = function()
        return { { name = "wood", quality = "normal", count = 5 } }
      end,
    }
    -- Its 48 slots, which #chest counts.
    for index = 1, 48 do
      chest[index] = { valid_for_read = false }
    end
    return chest
  end
  check("setup: the request depot asks for 12 wood", logistics.set_request(request, "wood", 12))
  local screen = element()
  local viewer = { index = 15, valid = true, gui = { relative = element(), screen = screen } }
  game.get_player = function()
    return viewer
  end
  monitor.localised_name = { "entity-name.jatz-road-monitor" }
  fire("on_gui_opened", { player_index = 15, entity = monitor })
  local panel = screen.jatz_monitor_frame
  check("opening a monitor shows its panel in place of the combinator's window", panel and viewer.opened == panel)
  local reading_section = panel.inner and panel.inner.section_reading
  local output_section = panel.inner and panel.inner.section_output
  check(
    "the monitor panel uses Concept C subheader sections with a titlebar close button",
    panel.tags
      and panel.tags.layout == 1
      and panel.titlebar
      and panel.titlebar.jatz_monitor_close ~= nil
      and panel.inner.style.name == "inside_shallow_frame"
      and panel.inner.section_reading_header.style.name == "subheader_frame"
      and panel.inner.section_output_header.style.name == "repeated_subheader_frame"
      and output_section ~= nil
      and output_section.signals_table ~= nil
  )
  check(
    "reading what provider and buffer depots hold to start with",
    reading_section.jatz_monitor_reading_supply.state and not reading_section.jatz_monitor_reading_providers.state
  )
  check(
    "showing live road status and output signal slots immediately",
    output_section.status_row.status_label.caption[1] == "jatz-gui.monitor-status-no-wire"
      and #output_section.signals_table.children > 0
      and output_section.signals_table.children[1].sprite == "fluid/water"
      and output_section.signals_table.children[1].number == 1500
  )
  local function choose(reading)
    local button = reading_section["jatz_monitor_reading_" .. reading]
    button.state = true
    fire("on_gui_checked_state_changed", { player_index = 15, element = button })
    road_monitor.update()
    return shown()
  end
  local function gui_signals()
    local by_name = {}
    for _, child in ipairs(output_section.signals_table.children) do
      by_name[child.name] = child
    end
    return by_name, #output_section.signals_table.children
  end
  seen = choose("supply")
  nth[30]()
  local supply_gui, supply_count = gui_signals()
  check(
    "provider, storage and buffer depots: the buffer's stone and storage's steel too",
    seen["item:stone:normal"] == 3
      and seen["item:steel-plate:normal"] == 43
      and seen["item:iron-plate:normal"] == 10
      and seen["item:wood:normal"] == nil
      and supply_count == 6
      and supply_gui["item/stone/normal"] ~= nil
      and supply_gui["item/stone/normal"].number == 3
  )
  -- Switching readings updates the combinator's published output and the GUI grid immediately in lockstep.
  local prov_button = reading_section.jatz_monitor_reading_providers
  prov_button.state = true
  fire("on_gui_checked_state_changed", { player_index = 15, element = prov_button })
  local immediate = shown()
  local prov_gui, prov_count = gui_signals()
  check(
    "switching reading updates combinator output and GUI signal grid immediately before the next 1s tick",
    immediate["item:stone:normal"] == nil
      and immediate["item:steel-plate:normal"] == 43
      and immediate["item:iron-plate:normal"] == 10
      and prov_count == 5
      and prov_gui["item/stone/normal"] == nil
      and prov_gui["fluid/water/normal"] ~= nil
      and prov_gui["fluid/water/normal"].sprite == "fluid/water"
      and prov_gui["fluid/water/normal"].number == 1500
      and prov_gui["item/steel-plate/normal"] ~= nil
      and prov_gui["item/steel-plate/normal"].sprite == "item/steel-plate"
      and prov_gui["item/steel-plate/normal"].number == 43
      and prov_gui["item/iron-plate/normal"] ~= nil
      and prov_gui["item/iron-plate/normal"].number == 10
      and prov_gui["item/iron-ore/normal"] ~= nil
      and prov_gui["item/iron-ore/normal"].number == 4
      and prov_gui["item/iron-plate/uncommon"] ~= nil
      and prov_gui["item/iron-plate/uncommon"].number == 2
  )
  -- Virtual signals map to virtual-signal/<name> and prototypes.virtual_signal, and omitted filter types default to item
  -- (equal counts exercise the type tiebreaker in road_monitor.inspect's sort comparator).
  do
    local saved_virtual = prototypes.virtual_signal["signal-A"]
    prototypes.virtual_signal["signal-A"] = { localised_name = "Signal A" }
    sections[1].filters = {
      { value = { type = "virtual", name = "signal-A" }, min = 7 },
      { value = { name = "iron-plate" }, min = 7 },
    }
    nth[30]()
    local special_gui, special_count = gui_signals()
    check(
      "virtual signal preview uses virtual-signal sprite and localized name, and omitted filter type defaults to item",
      special_count == 2
        and output_section.signals_table.children[1].sprite == "item/iron-plate"
        and output_section.signals_table.children[2].sprite == "virtual-signal/signal-A"
        and special_gui["virtual/signal-A/normal"] ~= nil
        and special_gui["virtual/signal-A/normal"].sprite == "virtual-signal/signal-A"
        and special_gui["virtual/signal-A/normal"].number == 7
        and special_gui["virtual/signal-A/normal"].tooltip[2] == "Signal A"
        and special_gui["item/iron-plate/normal"] ~= nil
        and special_gui["item/iron-plate/normal"].sprite == "item/iron-plate"
        and special_gui["item/iron-plate/normal"].number == 7
    )
    prototypes.virtual_signal["signal-A"] = saved_virtual
  end
  seen = choose("providers")
  check(
    "provider and storage depots only: no stone, keeps storage steel",
    seen["item:stone:normal"] == nil
      and seen["item:steel-plate:normal"] == 43
      and seen["item:iron-plate:normal"] == 10
      and seen["fluid:water:normal"] == 1500
  )
  check("and only that choice ticked", not reading_section.jatz_monitor_reading_supply.state)
  -- Two liquid request depots, with nothing requested, holding fluid in their parked freighters too
  -- (logistics.store_in_freighters): one 600.5 water in its tank and 400.5 in its freighters, the
  -- other 250.75 steam in its freighters only (asked for before), its tank empty. And a liquid
  -- buffer depot with 100 water in its tank and 50 in its freighters.
  local function stored(contents, reserve, name)
    local entity = depot(504)
    entity.name = name or "jatz-liquid-request-depot"
    entity.get_fluid_contents = function()
      return contents()
    end
    fire("on_built_entity", { entity = entity })
    storage.depots[entity.unit_number].reserve = reserve
    return entity
  end
  local tanked = stored(function()
    return { water = 600.5 }
  end, { name = "water", amount = 400.5, temperature = 15 })
  stored(function()
    return {}
  end, { name = "steam", amount = 250.75, temperature = 165 })
  stored(function()
    return { water = 100 }
  end, { name = "water", amount = 50, temperature = 15 }, "jatz-liquid-buffer-depot")
  seen = choose("requests")
  check(
    "request depots only: the 5 wood it holds, nothing else",
    seen["item:wood:normal"] == 5 and seen["item:iron-plate:normal"] == nil and seen["item:stone:normal"] == nil
  )
  check(
    "and fluid in liquid request depots' tanks and parked freighters, in whole units once",
    seen["fluid:water:normal"] == 1001 and seen["fluid:steam:normal"] == 250
  )
  local counts = storage.road_monitors[monitor.unit_number].counted[tanked.unit_number]
  check("counted as the depot's own, for its circuit condition", counts and counts["fluid/water/normal"] == 1001)
  seen = choose("supply")
  check(
    "and not as supply, a buffer depot's freighters' left out too",
    seen["fluid:water:normal"] == 1600 and seen["fluid:steam:normal"] == nil
  )
  seen = choose("needs")
  check(
    "what request depots still need: 12 less the 5 held",
    seen["item:wood:normal"] == 7 and #sections[1].filters == 1
  )
  check("kept on the monitor", road_monitor.get_reading(monitor) == "needs")
  -- Blueprints, Copy and Paste settings and clones carry it.
  local saved
  local blueprint = {
    valid = true,
    object_name = "LuaItemStack",
    valid_for_read = true,
    is_blueprint = true,
    get_blueprint_entities = function()
      return { { entity_number = 1, name = "jatz-road-monitor", position = { x = 0, y = 0 } } }
    end,
    set_blueprint_entities = function(entities)
      saved = entities
    end,
  }
  logistics.setup_blueprint(blueprint, { monitor })
  check("a blueprint keeps it as a tag", saved and saved[1].tags and saved[1].tags.jatz_monitor_reading == "needs")
  local function another()
    next_unit = next_unit + 1
    local copy = {}
    for key, value in pairs(monitor) do
      copy[key] = value
    end
    copy.unit_number, copy.position = next_unit, { x = 900.5, y = 3.5 }
    copy.get_or_create_control_behavior = function() end
    return copy
  end
  local built = another()
  fire("on_robot_built_entity", { entity = built, tags = saved[1].tags })
  check("a monitor built from it reads the same", road_monitor.get_reading(built) == "needs")
  local pasted = another()
  fire("on_built_entity", { entity = pasted })
  check("a new monitor reads providers and buffers", road_monitor.get_reading(pasted) == "supply")
  fire("on_entity_settings_pasted", { source = monitor, destination = pasted })
  check("pasting settings copies it", road_monitor.get_reading(pasted) == "needs")
  local cloned = another()
  fire("on_entity_cloned", { source = monitor, destination = cloned })
  check("so does cloning", road_monitor.get_reading(cloned) == "needs")
  -- A clone keeps the original's signals, which it never counted: a depot reading the wire would
  -- take them for stock elsewhere. Cleared as the clone is registered, in the tick it is made,
  -- they never reach the wire (Pullfrog's review of 99acef3).
  local inherited = {
    {
      is_manual = true,
      filters = {
        { value = { type = "item", name = "iron-plate", quality = "normal", comparator = "=" }, min = 10 },
      },
    },
  }
  local copied = another()
  local copied_behavior = {
    enabled = true,
    sections_count = 1,
    get_section = function(index)
      return inherited[index]
    end,
    add_section = function() end,
    remove_section = function() end,
  }
  copied.get_or_create_control_behavior = function()
    return copied_behavior
  end
  fire("on_entity_cloned", { source = monitor, destination = copied })
  local record = storage.road_monitors[copied.unit_number]
  check("a clone's inherited signals are cleared as it is registered", #inherited[1].filters == 0)
  check(
    "and what it counted starts empty, this tick",
    record and record.counted and next(record.counted) == nil and record.counted_tick == game.tick
  )
  check("keeping the original's reading", road_monitor.get_reading(copied) == "needs")
  check("the remote interface refuses another reading", not road_monitor.set_reading(monitor, "everything"))
  fire("on_gui_closed", { player_index = 15, element = panel })
  check("E or Esc closes the panel", screen.jatz_monitor_frame == nil)
  fire("on_gui_opened", { player_index = 15, entity = monitor })
  fire("on_gui_click", { player_index = 15, element = screen.jatz_monitor_frame.titlebar.jatz_monitor_close })
  check("the titlebar close button closes the monitor panel", screen.jatz_monitor_frame == nil)
  -- Legacy monitor panels (missing tags.layout) rebuild into the Concept C panel on refresh.
  local old_monitor = screen.add({ name = "jatz_monitor_frame" })
  old_monitor.add({ name = "inner" })
  storage.monitor_gui = { [15] = monitor }
  nth[30]()
  check(
    "a legacy monitor panel rebuilds on refresh",
    screen.jatz_monitor_frame ~= old_monitor
      and screen.jatz_monitor_frame.tags
      and screen.jatz_monitor_frame.tags.layout == 1
      and screen.jatz_monitor_frame.inner.section_output ~= nil
  )
  fire("on_gui_closed", { player_index = 15, element = screen.jatz_monitor_frame })
  -- Back to providers and buffers, without the buffer, for the rest.
  check("setup", road_monitor.set_reading(monitor, "supply"))
  removed(buffer)
  -- Copy and Paste settings from a constant combinator brings its state with it (probed on 2.1.24):
  -- its switch off, and a section switched off, multiplied by 3, and in a named group, whose filters
  -- every member shares. The monitor must take its output back without writing that group
  -- (Pullfrog's review of 5f5c385).
  road_monitor.update()
  local group = { { value = { type = "virtual", name = "signal-A", quality = "normal", comparator = "=" }, min = 123 } }
  local state = { group = "shared", active = false, multiplier = 3, own = {} }
  sections[1] = setmetatable({ is_manual = true }, {
    __index = function(_, key)
      if key == "filters" then
        return state.group ~= "" and group or state.own
      end
      return state[key]
    end,
    __newindex = function(_, key, value)
      if key == "filters" and state.group ~= "" then
        group = value
      elseif key == "filters" then
        state.own = value
      else
        state[key] = value
      end
    end,
  })
  behavior.enabled = false
  fire("on_entity_settings_pasted", {
    source = { valid = true, name = "constant-combinator", unit_number = 99999 },
    destination = monitor,
  })
  check(
    "pasting a combinator's settings leaves its shared group alone",
    #group == 1 and group[1].value.name == "signal-A" and group[1].min == 123
  )
  check("the monitor shows its own reading again at once", shown()["item:iron-plate:normal"] == 10)
  check(
    "in a section of its own, active, multiplied by 1, and switched on",
    state.group == "" and state.active and state.multiplier == 1 and behavior.enabled
  )
  road_monitor.update()
  check("nor does its next update write the group", #group == 1 and group[1].value.name == "signal-A")
  -- P1 switched off by its circuit condition: left out.
  p1.get_circuit_network = function(connector)
    return connector == defines.wire_connector_id.circuit_green
        and {
          get_signal = function()
            return 0
          end,
        }
      or nil
  end
  logistics.set_circuit(p1, true, { first_signal = { type = "virtual", name = "signal-A" }, comparator = ">" })
  road_monitor.update()
  check("a depot switched off by its condition isn't counted", shown()["item:iron-plate:normal"] == nil)
  logistics.set_circuit(p1, false, nil)
  road_monitor.update()
  -- P1 wired (green) to the monitor, reading the circuit network: of the 10 iron plates the monitor
  -- shows, all are P1's own, which its condition leaves out. A tick later the wire carries them.
  game.tick = game.tick + 1
  local green = {
    network_id = 7,
    get_signal = function(id)
      return shown()[(id.type or "item") .. ":" .. id.name .. ":" .. (id.quality or "normal")] or 0
    end,
  }
  local function on_green(connector)
    return connector == defines.wire_connector_id.circuit_green and green or nil
  end
  p1.get_circuit_network, monitor.get_circuit_network = on_green, on_green
  local plate = { type = "item", name = "iron-plate" }
  logistics.set_circuit(p1, true, { first_signal = plate, comparator = ">", constant = 5 })
  check("setup: the condition is iron plate > 5", logistics.get_circuit(p1).condition.first_signal.name == "iron-plate")
  check("setup: the wire carries the monitor's 10 plates", green.get_signal(plate) == 10)
  check("a depot reading the monitor leaves out its own plates", not logistics.get_circuit(p1).fulfilled)
  road_monitor.update()
  game.tick = game.tick + 1
  check("and stays off once the monitor no longer counts it", not logistics.get_circuit(p1).fulfilled)
  logistics.set_circuit(p1, true, nil, "contents")
  check("reading its own contents, it has its 10", logistics.get_circuit(p1).fulfilled)
  logistics.set_circuit(p1, false, nil, "network")
  -- The road between them is mined: the liquid provider is on another network now.
  cell(502, 2).name = "grass-1"
  fire(
    "on_player_mined_tile",
    { surface_index = 1, tiles = { { position = { x = 502, y = 2 }, old_tile = { name = "jatz-road" } } } }
  )
  road_monitor.update()
  seen = shown()
  check(
    "cutting the road leaves out what is beyond",
    seen["fluid:water:normal"] == nil and seen["item:iron-plate:normal"] == 10
  )
  -- Forces change without the road changing (game.merge_forces, a script setting the force): the
  -- other force's provider becomes the player's, and the next update counts its copper, with
  -- nothing marking the surface changed (Pullfrog's review of 08bed57).
  check("setup: no road change pending", next(storage.road_monitor_dirty) == nil)
  foreign.force = player_force
  road_monitor.update()
  check("a depot whose force merges into the monitor's counts at once", shown()["item:copper-plate:normal"] == 7)
  -- Removed: forgotten.
  monitor.valid = false
  fire("on_object_destroyed", { type = defines.target_type.entity, useful_id = monitor.unit_number })
  check("a removed monitor is forgotten", storage.road_monitors[monitor.unit_number] == nil)
end

do -- Research finished or undone reaches the freighters (tests/lua/logistics.lua checks what it does).
  local logistics = require("scripts.logistics")
  check("finished research is handled", handlers.on_research_finished == logistics.on_research_changed)
  check("so is research undone", handlers.on_research_reversed == logistics.on_research_changed)
  fire("on_research_finished", { research = { name = "automation", force = { index = 1 } } })
  check("other research changes nothing", true)
end

do -- The Bonuses window lists only the game's own modifiers: freighter research shows beside it, and
  -- stays current while the window is open.
  local research = require("scripts.research")
  local technologies = {}
  local force = { index = 1, technologies = technologies }
  prototypes.technology = {}
  for name, done in pairs({ [research.speed] = 2, [research.item_capacity] = 0, [research.fluid_capacity] = 1 }) do
    for level = 1, 3 do
      local key = name .. "-" .. level
      prototypes.technology[key] = {}
      technologies[key] = { name = key, force = force, researched = level <= done, level = level }
    end
  end
  local relative = element()
  local player = { index = 16, valid = true, force = force, gui = { relative = relative, screen = element() } }
  force.players = { player }
  game.get_player = function()
    return player
  end
  local function lines()
    local frame = relative.jatz_bonus_frame
    local shown = {}
    for _, child in ipairs(frame and frame.children[1].children or {}) do
      if child.type == "label" then
        shown[#shown + 1] = child.caption
      end
    end
    return shown
  end
  local function opened(gui_type)
    player.opened_gui_type = gui_type
    fire("on_gui_opened", { player_index = 16, gui_type = gui_type })
  end
  local function researched(name, done)
    technologies[name].researched = done
    fire(done and "on_research_finished" or "on_research_reversed", { research = technologies[name] })
  end
  -- With bonuses researched, so a handler that ignored which window opened would show one here.
  opened(defines.gui_type.production)
  check("other windows get none, with bonuses researched", #relative.children == 0)
  opened(defines.gui_type.bonus)
  local frame = relative.jatz_bonus_frame
  check(
    "opening the Bonuses window shows the freighter bonuses beside it",
    frame and frame.anchor.gui == "relative_gui_type.bonus_gui"
  )
  local shown = lines()
  check(
    "speed and fluid capacity, and no item capacity line with none researched",
    #shown == 2
      and shown[1][1] == "jatz-bonus.freighter-speed"
      and shown[1][2] == 40
      and shown[2][1] == "jatz-bonus.freighter-fluid-capacity"
      and shown[2][2] == research.fluid_per_level
  )
  researched(research.item_capacity .. "-1", true)
  shown = lines()
  check(
    "an item capacity level finished with the window open shows at once",
    #shown == 3 and shown[2][1] == "jatz-bonus.freighter-item-capacity" and shown[2][2] == 1
  )
  researched(research.item_capacity .. "-1", false)
  check("and undoing it takes its line away", #lines() == 2)
  for _, technology in pairs(technologies) do
    technology.researched = false
  end
  fire("on_force_reset", { force = force })
  check("a reset force's open panel goes", relative.jatz_bonus_frame == nil and #relative.children == 0)
  researched(research.fluid_capacity .. "-1", true)
  shown = lines()
  check("the first bonus researched with the window open shows it", #shown == 1 and shown[1][2] == 375)
  researched(research.fluid_capacity .. "-1", false)
  check("and undoing the last takes it away", relative.jatz_bonus_frame == nil and #relative.children == 0)
  opened(nil)
  researched(research.fluid_capacity .. "-1", true)
  check("a closed window's panel is left until it opens", relative.jatz_bonus_frame == nil)
  opened(defines.gui_type.bonus)
  check("and built when it does", #lines() == 1)
  -- Moved to another force (a script, or game.merge_forces): the open panel shows that one's.
  local other_technologies = {}
  for key in pairs(technologies) do
    other_technologies[key] = { name = key, researched = key == research.speed .. "-1", level = 1 }
  end
  player.force = { index = 2, technologies = other_technologies, players = { player } }
  fire("on_player_changed_force", { player_index = 16, force = force })
  shown = lines()
  check(
    "a player moved to another force with the window open sees its bonuses",
    #shown == 1 and shown[1][1] == "jatz-bonus.freighter-speed" and shown[1][2] == 20
  )
  player.force = force
  opened(nil)
  fire("on_player_changed_force", { player_index = 16, force = player.force })
  check("with it closed, the panel is left until it opens", #lines() == 1 and lines()[1][2] == 20)
  opened(defines.gui_type.bonus)
  check("and shows its force's when it does", #lines() == 1 and lines()[1][2] == 375)
  technologies[research.fluid_capacity .. "-1"].researched = false
  opened(defines.gui_type.bonus)
  check("with nothing researched, no panel", relative.jatz_bonus_frame == nil and #relative.children == 0)
  prototypes.technology = {}
end

do -- A save from before research keeps its recipes; a new game, or a save the mod is added to, doesn't.
  local research = require("scripts.research")
  -- Each force's unlocking technologies, unresearched, as Factorio leaves them after resetting the
  -- technology effects of a save from before research.
  local function forces()
    local list = {}
    for _, name in ipairs({ "player", "enemy" }) do
      local technologies = {}
      for _, technology in ipairs(research.unlocks) do
        technologies[technology] = { researched = false }
      end
      list[name] = { technologies = technologies }
    end
    return list
  end
  local function researched(list)
    local count = 0
    for _, force in pairs(list) do
      for _, technology in ipairs(research.unlocks) do
        count = count + (force.technologies[technology].researched and 1 or 0)
      end
    end
    return count
  end
  local before = storage
  storage = {}
  game.forces = forces()
  lifecycle.init()
  check("a new game researches nothing", researched(game.forces) == 0)
  lifecycle.configuration_changed()
  check("nor does a later mod change", researched(game.forces) == 0)
  storage = { depots = {} }
  game.forces = forces()
  lifecycle.configuration_changed()
  check("a save from before research gets every unlock, for every force", researched(game.forces) == 6)
  game.forces = forces()
  lifecycle.configuration_changed()
  check("once only", researched(game.forces) == 0)
  storage = before
end

do -- Undo: a depot a player removes keeps its settings, as they were when it went, on that
  -- removal's undo action, and the ghost undoing it brings back gets them, so the depot built from
  -- it has its request and asks for its freighters.
  local logistics = require("scripts.logistics")
  local loading_zone = require("scripts.loading-zone")
  -- Every event the undo handling listens to reaches every depot and the monitor, and nothing else.
  local expected = { ["jatz-road-monitor"] = true }
  for name in pairs(loading_zone.depots) do
    expected[name] = true
  end
  for _, event in ipairs({
    "on_marked_for_deconstruction",
    "on_cancelled_deconstruction",
    "on_robot_pre_mined",
    "on_space_platform_pre_mined",
    "on_pre_player_mined_item",
    "on_player_mined_entity",
    -- (Every depot: one being upgraded to another quality carries on, scripts/depot-upgrades.lua.)
    "on_robot_mined_entity",
    "on_space_platform_mined_entity",
  }) do
    local names, count = {}, 0
    for _, filter in ipairs(filters[event] or {}) do
      assert(filter.filter == "name", "FAILED: " .. event .. " filters by name only")
      names[filter.name] = true
      count = count + 1
    end
    local all = count == 0 and false or true
    for name in pairs(expected) do
      all = all and names[name] == true
    end
    for name in pairs(names) do
      all = all and expected[name] == true
    end
    check(event .. " reaches every depot and the monitor, and nothing else", all)
  end
  for _, name in ipairs({ "jatz-request-depot", "jatz-buffer-depot", "jatz-liquid-request-depot" }) do
    check("including " .. name, expected[name])
  end

  -- The player's undo stack (LuaUndoRedoStack, runtime-api.json 2.1.24): items most recent first,
  -- each a list of actions, whose tags (AnyBasic) set_undo_tag(item_index, action_index, tag_name,
  -- tag) keeps and get_undo_tag(item_index, action_index, tag_name) reads, within range, and the undo
  -- event then carries. `reads` counts get_undo_item: each read builds every action of the item.
  local items, reads = {}, 0
  local BASIC = { string = true, number = true, boolean = true, table = true }
  local function action_at(item, action)
    local entry = items[item] and items[item][action]
    assert(entry, "FAILED: no undo action " .. tostring(item) .. "/" .. tostring(action))
    return entry
  end
  local undo_stack = {
    get_undo_item_count = function()
      return #items
    end,
    get_undo_item = function(index)
      assert(items[index], "FAILED: no undo item " .. tostring(index))
      reads = reads + 1
      return items[index]
    end,
    get_undo_tag = function(item, action, name)
      assert(type(name) == "string", "FAILED: get_undo_tag(item, action, tag_name)")
      local entry = action_at(item, action)
      return entry.tags and entry.tags[name]
    end,
    set_undo_tag = function(item, action, name, tag)
      local entry = action_at(item, action)
      assert(type(name) == "string" and BASIC[type(tag)], "FAILED: set_undo_tag(item, action, tag_name, tag)")
      entry.tags = entry.tags or {}
      entry.tags[name] = tag
    end,
  }
  -- Factorio keeps the 100 latest undo items: one more pushes the oldest out.
  local function new_item(actions)
    table.insert(items, 1, actions)
    if #items > 100 then
      table.remove(items)
    end
  end
  local function removal(name, x, y)
    return { type = "removed-entity", surface_index = 1, target = { name = name, position = { x = x, y = y } } }
  end
  local player = { index = 20, valid = true, undo_redo_stack = undo_stack }
  game.get_player = function()
    return player
  end
  -- Only the undo part of on_tick here: deliveries have their own checks (tests/lua/logistics.lua).
  local deliveries = {}
  for _, name in ipairs({ "sample_circuits", "on_tick_share", "on_impact_share" }) do
    deliveries[name] = logistics[name]
    logistics[name] = function() end
  end
  -- `count` freighters in a depot's slot, and `in_chest` in its chest (counted as the game does).
  local function freighters_in(target, count, in_chest)
    local trucks = script_inventory()
    local slot = trucks[1]
    slot.name, slot.count, slot.valid_for_read = "jatz-quinityn-freighter", count, true
    function slot.clear()
      slot.count, slot.valid_for_read = 0, false
    end
    function trucks.destroy()
      trucks.valid = false
    end
    storage.depots[target.unit_number].trucks = trucks
    local chest = target.get_inventory()
    chest.get_item_count_filtered = function()
      return in_chest or 0
    end
    target.get_inventory = function()
      return chest
    end
    return slot, function(n)
      in_chest = n
    end
  end
  -- Ghosts the undo brings back; the search finds one only by its name and where it stands.
  local ghosts = {}
  surface.find_entities_filtered = function(filter)
    local found = {}
    for _, ghost in ipairs(ghosts) do
      local at = filter.position
      local x, y = at.x or at[1], at.y or at[2]
      -- A 3x3 depot's ghost collides with points within 1.5 tiles of its centre.
      if
        filter.ghost_name == ghost.ghost_name
        and math.abs(ghost.position.x - x) < 1.5
        and math.abs(ghost.position.y - y) < 1.5
      then
        found[#found + 1] = ghost
      end
    end
    return found
  end
  local function ghost_at(x, y)
    local ghost =
      { valid = true, ghost_name = "jatz-request-depot", position = { x = x, y = y }, tags = { other_mod = 1 } }
    ghosts[#ghosts + 1] = ghost
    return ghost
  end
  -- A bare item request depot keeps both load settings and Trash unrequested off.
  local function bare(settings)
    local count = 0
    for _ in pairs(settings) do
      count = count + 1
    end
    return count == 3
      and settings.jatz_full_loads == false
      and settings.jatz_minimum_load == 0
      and settings.jatz_trash_unrequested == false
  end
  -- A player mining it by hand: before, the mining (its freighters to the player), then gone.
  local function hand_mine(entity)
    fire("on_pre_player_mined_item", { entity = entity, player_index = 20 })
    fire("on_player_mined_entity", {
      entity = entity,
      player_index = 20,
      buffer = {
        insert = function(stack)
          return stack.count
        end,
      },
    })
    removed(entity)
  end
  local function robot_takes(entity)
    fire("on_robot_pre_mined", { entity = entity })
    local carried = 0
    fire("on_robot_mined_entity", {
      entity = entity,
      buffer = {
        insert = function(stack)
          carried = carried + stack.count
          return stack.count
        end,
      },
    })
    removed(entity)
    return carried
  end

  -- Cut: marked by the player, its undo action made just after; robots take it later. Cut with two
  -- more depots, all in one undo item.
  local entity = depot(600)
  entity.name = "jatz-request-depot"
  fire("on_built_entity", { entity = entity })
  assert(logistics.set_request(entity, "wood", 5))
  local _, chest_holds = freighters_in(entity, 3)
  local others = {}
  for index, x in ipairs({ 602, 604 }) do
    others[index] = depot(x)
    others[index].name = "jatz-request-depot"
    fire("on_built_entity", { entity = others[index] })
    freighters_in(others[index], index)
  end
  game.tick = 1000
  fire("on_marked_for_deconstruction", { entity = entity, player_index = 20 })
  for _, other in ipairs(others) do
    fire("on_marked_for_deconstruction", { entity = other, player_index = 20 })
  end
  new_item({
    removal("wooden-chest", 1.5, 1.5),
    removal("jatz-request-depot", 600.5, 0.5),
    removal("jatz-request-depot", 602.5, 0.5),
    removal("jatz-request-depot", 604.5, 0.5),
  })
  fire("on_tick", { tick = 1000 })
  check("its undo action, made just after the marking, is looked for that tick", reads == 1)
  check("the cut's undo item read once for all three depots", storage.undo_locating == nil)
  fire("on_tick", { tick = 1001 })
  check(
    "nothing is saved at marking: its settings may change before it goes",
    items[1][2].tags and items[1][2].tags.jatz_settings == nil and items[1][2].tags.jatz_removal_of ~= nil
  )
  fire("on_tick", { tick = 1002 })
  check("and not read again", reads == 1 and storage.undo_locating == nil)
  -- Before the robots come: a bigger request, and 2 more freighters put in its chest.
  assert(logistics.set_request(entity, "wood", 8))
  chest_holds(2)
  -- Something else the player did since: the removal's item is no longer the newest.
  new_item({ removal("wooden-chest", 9.5, 9.5) })
  game.tick = 1600
  local carried = robot_takes(entity)
  for _, other in ipairs(others) do
    robot_takes(other)
  end
  check("robots taking them read no undo item: each goes to its action", reads == 1)
  check(
    "the others' actions keep theirs",
    items[2][3].tags.jatz_settings.jatz_freighters == 1 and items[2][4].tags.jatz_settings.jatz_freighters == 2
  )
  local settings = items[2][2].tags and items[2][2].tags.jatz_settings
  check("robots taking it tag the marking player's removal action at once", settings ~= nil)
  check("with its settings as it went: the request then", settings.jatz_request.count == 8)
  check("and every freighter, the 2 in its chest too", settings.jatz_freighters == 5)
  check("not the chest's, nor the newer item's", items[2][1].tags == nil and items[1][1].tags == nil)
  check("robots took the slot's freighters", carried == 3)
  check("nothing is left waiting", storage.undo_pending == nil and storage.undo_marked == nil)
  -- Undo: its ghost comes back, bare; the undo event carries the action as the stack kept it.
  local ghost = ghost_at(600.5, 0.5)
  local elsewhere = ghost_at(600.5, 9.5)
  fire("on_undo_applied", { player_index = 20, actions = items[2] })
  check(
    "undo gives its ghost the settings, keeping its other tags",
    ghost.tags.jatz_request.count == 8 and ghost.tags.jatz_freighters == 5 and ghost.tags.other_mod == 1
  )
  check("and no other ghost", elsewhere.tags.jatz_request == nil)
  local built = depot(610)
  built.name = "jatz-request-depot"
  local asked
  local match = logistics.match_freighters
  logistics.match_freighters = function(entity_, count)
    asked = { entity = entity_, count = count }
  end
  fire("on_robot_built_entity", { entity = built, tags = ghost.tags })
  logistics.match_freighters = match
  check("the depot built from it has its request back", logistics.get_request(built).count == 8)
  check("and asks robots for its freighters", asked and asked.entity == built and asked.count == 5)

  -- Deconstruction cancelled: nothing waits for robots any more.
  local kept = depot(620)
  kept.name = "jatz-request-depot"
  fire("on_built_entity", { entity = kept })
  freighters_in(kept, 1)
  fire("on_marked_for_deconstruction", { entity = kept, player_index = 20 })
  fire("on_cancelled_deconstruction", { entity = kept, player_index = 20 })
  check("a cancelled deconstruction forgets who marked it", storage.undo_marked == nil)
  -- Marked, then a mining attempt that leaves it standing (by hand with a full inventory, or by a
  -- robot): it is still marked, and robots taking it later still save its settings as it goes.
  local survivor = depot(625)
  survivor.name = "jatz-request-depot"
  fire("on_built_entity", { entity = survivor })
  freighters_in(survivor, 1)
  assert(logistics.set_request(survivor, "wood", 5))
  fire("on_marked_for_deconstruction", { entity = survivor, player_index = 20 })
  new_item({ removal("jatz-request-depot", 625.5, 0.5) })
  game.tick = 1700
  fire("on_pre_player_mined_item", { entity = survivor, player_index = 20 })
  fire("on_robot_pre_mined", { entity = survivor })
  check("a mining attempt that leaves it standing keeps who marked it", storage.undo_marked ~= nil)
  -- Reconstruct the saved representation before named phases. The failed attempt must remain
  -- captured without becoming a pending removal, and its marked action must still be found.
  local survivor_mark = storage.undo_marked[survivor.unit_number]
  survivor_mark.phase = nil
  survivor_mark.unlocated = survivor_mark.action == nil or nil
  storage.undo_mining[20].entry.phase = nil
  require("scripts.undo").migrate()
  require("scripts.undo").migrate()
  check(
    "undo migration preserves the failed attempt without queuing a removal",
    storage.undo_mining[20].entry.phase == "captured" and storage.undo_pending == nil
  )
  assert(logistics.set_request(survivor, "wood", 7))
  freighters_in(survivor, 4)
  game.tick = 1800
  robot_takes(survivor)
  local survivor_settings = items[1][1].tags and items[1][1].tags.jatz_settings
  check(
    "robots taking it later save its settings as it went",
    survivor_settings and survivor_settings.jatz_request.count == 7 and survivor_settings.jatz_freighters == 4
  )
  check("its removal then forgets who marked it", storage.undo_marked == nil)
  check("the failed hand mining leaves nothing waiting", storage.undo_pending == nil)
  fire("on_tick", { tick = 1801 })
  check(
    "so nothing older overwrites what the robots saved",
    items[1][1].tags.jatz_settings.jatz_request.count == 7 and items[1][1].tags.jatz_settings.jatz_freighters == 4
  )
  -- Marked by a script, with no player: no undo action of a player's to tag.
  fire("on_marked_for_deconstruction", { entity = kept })
  robot_takes(kept)
  check("a removal no player marked waits for nothing", storage.undo_pending == nil)

  -- Mined by hand: its chest's freighters count, and its undo item comes after the mining.
  local mined = depot(630)
  mined.name = "jatz-request-depot"
  fire("on_built_entity", { entity = mined })
  local slot = freighters_in(mined, 1, 2)
  game.tick = 2000
  hand_mine(mined)
  check("mining still hands its freighters over", not slot.valid_for_read)
  check("its settings wait for its undo item, made just after the mining", #storage.undo_pending[20] == 1)
  storage.undo_pending[20][1].phase = nil
  require("scripts.undo").migrate()
  require("scripts.undo").migrate()
  check("old pending snapshots migrate idempotently", storage.undo_pending[20][1].phase == "pending")
  new_item({ removal("jatz-request-depot", 630.5, 0.5) })
  fire("on_tick", { tick = 2000 })
  check(
    "which the next tagging finds, that same tick too, with every freighter it had, the 2 in its chest too",
    items[1][1].tags and items[1][1].tags.jatz_settings.jatz_freighters == 3
  )
  check("and nothing is left waiting", storage.undo_pending == nil)

  -- Undone before its action was tagged: the undo takes the settings still waiting.
  local quick = depot(640)
  quick.name = "jatz-request-depot"
  fire("on_built_entity", { entity = quick })
  freighters_in(quick, 4)
  game.tick = 3000
  hand_mine(quick)
  local quick_ghost = ghost_at(640.5, 0.5)
  fire("on_undo_applied", { player_index = 20, actions = { removal("jatz-request-depot", 640.5, 0.5) } })
  check("an undo before the tag still brings the settings back", quick_ghost.tags.jatz_freighters == 4)
  check("and takes them off the waiting list", #storage.undo_pending[20] == 0)
  fire("on_tick", { tick = 3001 })
  check("which is then cleared", storage.undo_pending == nil)

  -- Two removals at the same spot before their actions are tagged: each gets its own.
  local first = depot(650)
  first.name = "jatz-request-depot"
  fire("on_built_entity", { entity = first })
  freighters_in(first, 1)
  game.tick = 4000
  hand_mine(first)
  new_item({ removal("jatz-request-depot", 650.5, 0.5) })
  local second = depot(650)
  second.name = "jatz-request-depot"
  fire("on_built_entity", { entity = second })
  -- The newer one bare: its own snapshot all the same, so the order holds.
  freighters_in(second, 0)
  hand_mine(second)
  new_item({ removal("jatz-request-depot", 650.5, 0.5) })
  fire("on_tick", { tick = 4001 })
  check(
    "two removals at one spot each tag their own action, the newest the newest, a bare one too",
    bare(items[1][1].tags.jatz_settings) and items[2][1].tags.jatz_settings.jatz_freighters == 1
  )

  -- Mined by hand but not removed after all: nothing waits, so no later removal at that spot is
  -- given its settings.
  local stays = depot(660)
  stays.name = "jatz-request-depot"
  fire("on_built_entity", { entity = stays })
  freighters_in(stays, 1)
  game.tick = 5000
  fire("on_pre_player_mined_item", { entity = stays, player_index = 20 })
  check("a mining attempt that removes nothing leaves nothing waiting", storage.undo_pending == nil)
  -- A removal whose undo action never turns up is given up after a second, without tagging later.
  local lost = depot(670)
  lost.name = "jatz-request-depot"
  fire("on_built_entity", { entity = lost })
  freighters_in(lost, 1)
  hand_mine(lost)
  fire("on_tick", { tick = 5030 })
  check("a removal with no undo action yet still waits for a while", #storage.undo_pending[20] == 1)
  new_item({ removal("jatz-request-depot", 670.5, 0.5) })
  fire("on_tick", { tick = 5060 })
  check("and is given up after a second", storage.undo_pending == nil)
  check("without tagging an action that turns up later", items[1][1].tags == nil)

  -- A robot attempt saves its settings, and leaves it standing; set back to as every new depot is,
  -- robots taking it then save that, replacing what the attempt saved.
  local reset = depot(680)
  reset.name = "jatz-request-depot"
  fire("on_built_entity", { entity = reset })
  freighters_in(reset, 2)
  assert(logistics.set_request(reset, "wood", 5))
  game.tick = 6000
  fire("on_marked_for_deconstruction", { entity = reset, player_index = 20 })
  new_item({ removal("jatz-request-depot", 680.5, 0.5) })
  fire("on_tick", { tick = 6001 })
  fire("on_robot_pre_mined", { entity = reset })
  check("a robot attempt saves its settings", items[1][1].tags.jatz_settings.jatz_freighters == 2)
  assert(logistics.set_request(reset, nil))
  freighters_in(reset, 0)
  robot_takes(reset)
  check("robots taking it bare save it bare, replacing that", bare(items[1][1].tags.jatz_settings))
  local bare_ghost = ghost_at(680.5, 0.5)
  fire("on_undo_applied", { player_index = 20, actions = items[1] })
  check(
    "so undo gives its ghost both load settings off, keeping its other tags",
    bare_ghost.tags.jatz_freighters == nil
      and bare_ghost.tags.jatz_request == nil
      and bare_ghost.tags.jatz_full_loads == false
      and bare_ghost.tags.jatz_minimum_load == 0
      and bare_ghost.tags.other_mod == 1
  )

  -- A space platform takes a liquid depot in the tick it was marked, before its action was looked
  -- for: the removal finds it itself.
  local platform_depot = depot(690)
  platform_depot.name = "jatz-liquid-request-depot"
  fire("on_built_entity", { entity = platform_depot })
  freighters_in(platform_depot, 2)
  game.tick = 6500
  fire("on_marked_for_deconstruction", { entity = platform_depot, player_index = 20 })
  new_item({ removal("jatz-liquid-request-depot", 690.5, 0.5) })
  local before = reads
  fire("on_space_platform_pre_mined", { entity = platform_depot })
  check("a platform taking it tags its action", items[1][1].tags.jatz_settings.jatz_freighters == 2 and reads > before)
  fire("on_space_platform_mined_entity", {
    entity = platform_depot,
    buffer = {
      insert = function(stack)
        return stack.count
      end,
    },
  })
  removed(platform_depot)
  fire("on_tick", { tick = 6501 })
  check("and nothing is left to look for", storage.undo_locating == nil and storage.undo_marked == nil)

  -- Its action located, then the stack trimmed at its oldest under it: the mark no longer matches,
  -- and the removal finds its action itself.
  local shifted = depot(700)
  shifted.name = "jatz-request-depot"
  fire("on_built_entity", { entity = shifted })
  freighters_in(shifted, 3)
  game.tick = 7000
  fire("on_marked_for_deconstruction", { entity = shifted, player_index = 20 })
  new_item({ removal("jatz-request-depot", 700.5, 0.5) })
  fire("on_tick", { tick = 7001 })
  new_item({ removal("wooden-chest", 9.5, 9.5) })
  table.remove(items)
  robot_takes(shifted)
  check("a stack that moved under it still gets its settings", items[2][1].tags.jatz_settings.jatz_freighters == 3)

  -- Mined by hand, then a bare replacement at the same spot marked for deconstruction before the
  -- mining's action is tagged: each removal keeps its own action. In the mining's tick (located
  -- before the tagging, marked as the replacement's), and in the tagging's tick (not yet located).
  for round, marked_tick in ipairs({ 8000, 8101 }) do
    local x = 710 + round * 2
    local mined_first = depot(x)
    mined_first.name = "jatz-request-depot"
    fire("on_built_entity", { entity = mined_first })
    freighters_in(mined_first, 4)
    assert(logistics.set_request(mined_first, "wood", 6))
    local start = marked_tick == 8000 and 8000 or 8100
    game.tick = start
    hand_mine(mined_first)
    new_item({ removal("jatz-request-depot", x + 0.5, 0.5) })
    local mining_item = #items
    local replacement = depot(x)
    replacement.name = "jatz-request-depot"
    fire("on_built_entity", { entity = replacement })
    freighters_in(replacement, 0)
    game.tick = marked_tick
    fire("on_marked_for_deconstruction", { entity = replacement, player_index = 20 })
    new_item({ removal("jatz-request-depot", x + 0.5, 0.5) })
    fire("on_tick", { tick = start + 1 })
    local mining_action = items[#items - mining_item + 1][1]
    check(
      "the mined depot's own action keeps its settings, the replacement marked "
        .. (round == 1 and "in its tick" or "while it is tagged"),
      ((mining_action.tags or {}).jatz_settings or {}).jatz_freighters == 4
    )
    check("and the replacement's action doesn't take them", not (items[1][1].tags and items[1][1].tags.jatz_settings))
    -- Cancelled before robots came: its action undone brings no ghost back, and leaves alone what
    -- is still waiting for others.
    fire("on_cancelled_deconstruction", { entity = replacement, player_index = 20 })
  end
  -- A removal still waiting for its action, and the deconstruction of a replacement at its spot
  -- undone before then: no ghost comes back, so the waiting settings stay for their own action.
  local waiting_depot = depot(720)
  waiting_depot.name = "jatz-request-depot"
  fire("on_built_entity", { entity = waiting_depot })
  freighters_in(waiting_depot, 2)
  game.tick = 8200
  hand_mine(waiting_depot)
  fire("on_undo_applied", { player_index = 20, actions = { removal("jatz-request-depot", 720.5, 0.5) } })
  check("an undo bringing no ghost back leaves the waiting settings", #storage.undo_pending[20] == 1)
  new_item({ removal("jatz-request-depot", 720.5, 0.5) })
  fire("on_tick", { tick = 8201 })
  check("for their own action", items[1][1].tags.jatz_settings.jatz_freighters == 2)
  -- Undoing what isn't ours, or ours with nothing to keep, searches for no ghost.
  local searches = 0
  local search = surface.find_entities_filtered
  surface.find_entities_filtered = function(filter)
    searches = searches + 1
    return search(filter)
  end
  fire("on_undo_applied", {
    player_index = 20,
    actions = {
      removal("wooden-chest", 1.5, 1.5),
      {
        type = "removed-entity",
        surface_index = 1,
        target = { name = "jatz-request-depot", position = { x = 730.5, y = 0.5 } },
        tags = { jatz_settings = {} },
      },
    },
  })
  check("undoing what isn't ours, or ours with nothing to keep, searches for no ghost", searches == 0)
  surface.find_entities_filtered = search

  -- At the history's limit (100 items), where pushing one drops the oldest, so places in the
  -- history move under every removal.
  local function fill_history()
    while #items < 100 do
      new_item({ removal("wooden-chest", 50.5, 50.5) })
    end
  end
  local function kept_at(x)
    local found = {}
    for _, actions in ipairs(items) do
      for _, action in ipairs(actions) do
        if action.target.name == "jatz-request-depot" and action.target.position.x == x then
          local saved = action.tags and action.tags.jatz_settings
          found[#found + 1] = saved and (saved.jatz_freighters or 0) or "untagged"
        end
      end
    end
    return found
  end
  -- Two hand minings at one spot in a tick, the first from 99 items (Pullfrog's repro).
  fill_history()
  table.remove(items)
  local first_mined = depot(740)
  first_mined.name = "jatz-request-depot"
  fire("on_built_entity", { entity = first_mined })
  freighters_in(first_mined, 2)
  game.tick = 9000
  hand_mine(first_mined)
  new_item({ removal("jatz-request-depot", 740.5, 0.5) })
  local bare_mined = depot(740)
  bare_mined.name = "jatz-request-depot"
  fire("on_built_entity", { entity = bare_mined })
  freighters_in(bare_mined, 0)
  hand_mine(bare_mined)
  new_item({ removal("jatz-request-depot", 740.5, 0.5) })
  fire("on_tick", { tick = 9001 })
  local both = kept_at(740.5)
  check("at the history's limit, two hand minings at one spot each keep their own", both[1] == 0 and both[2] == 2)
  -- A hand mining, then a replacement at its spot marked in the tagging's tick, at the limit.
  local at_limit = depot(750)
  at_limit.name = "jatz-request-depot"
  fire("on_built_entity", { entity = at_limit })
  freighters_in(at_limit, 3)
  game.tick = 9100
  hand_mine(at_limit)
  new_item({ removal("jatz-request-depot", 750.5, 0.5) })
  local marked_later = depot(750)
  marked_later.name = "jatz-request-depot"
  fire("on_built_entity", { entity = marked_later })
  freighters_in(marked_later, 0)
  game.tick = 9101
  fire("on_marked_for_deconstruction", { entity = marked_later, player_index = 20 })
  new_item({ removal("jatz-request-depot", 750.5, 0.5) })
  fire("on_tick", { tick = 9101 })
  local mined_and_marked = kept_at(750.5)
  check(
    "and a replacement marked at a mined depot's spot before its tagging leaves it its own",
    mined_and_marked[1] == "untagged" and mined_and_marked[2] == 3
  )
  -- Robots take the replacement after more items pushed the oldest out: its action is found by
  -- its mark, reading no undo item.
  for _ = 1, 5 do
    new_item({ removal("wooden-chest", 50.5, 50.5) })
  end
  local reads_before = reads
  robot_takes(marked_later)
  local taken = kept_at(750.5)
  check("robots taking a marked depot at the limit find its action by its mark", taken[1] == 0 and taken[2] == 3)
  check("reading no undo item", reads == reads_before)

  -- A depot with 2 freighters mined by hand at one tick, a bare one at its spot the next, before
  -- that tick's tagging: each keeps its own, not swapped.
  local earlier = depot(760)
  earlier.name = "jatz-request-depot"
  fire("on_built_entity", { entity = earlier })
  freighters_in(earlier, 2)
  game.tick = 9300
  hand_mine(earlier)
  new_item({ removal("jatz-request-depot", 760.5, 0.5) })
  local later = depot(760)
  later.name = "jatz-request-depot"
  fire("on_built_entity", { entity = later })
  freighters_in(later, 0)
  game.tick = 9301
  hand_mine(later)
  new_item({ removal("jatz-request-depot", 760.5, 0.5) })
  fire("on_tick", { tick = 9301 })
  fire("on_tick", { tick = 9302 })
  local adjacent = kept_at(760.5)
  check("two hand minings at one spot in adjacent ticks each keep their own", adjacent[1] == 0 and adjacent[2] == 2)

  for name, handler in pairs(deliveries) do
    logistics[name] = handler
  end
  surface.find_entities_filtered = function()
    return {}
  end
end

do -- Road tunnels' portals: built, turned, cloned and removed, deliveries re-plan without them.
  local tunnels = require("scripts.tunnels")
  local logistics = require("scripts.logistics")
  local registered = { on_built_entity = false, on_entity_cloned = false }
  for event in pairs(registered) do
    for _, filter in ipairs(filters[event]) do
      registered[event] = registered[event] or filter.name == tunnels.name
    end
  end
  check("building and cloning road tunnels are handled", registered.on_built_entity and registered.on_entity_cloned)
  local changes = {}
  local on_roads_changed = logistics.on_roads_changed
  logistics.on_roads_changed = function(surface_index, added, removed_road)
    changes[#changes + 1] = { surface_index, added, removed_road }
  end
  local function portal()
    local entity = depot(900)
    entity.name = tunnels.name
    return entity
  end
  local built = portal()
  fire("on_built_entity", { entity = built })
  check(
    "a built portal is a tunnel, and deliveries plan again",
    storage.tunnel_portals[built.unit_number] ~= nil and #changes == 1 and changes[1][2] and changes[1][3]
  )
  check("it lays no depot road", cell(900, 2).name ~= "jatz-depot-road")
  fire("on_player_rotated_entity", { entity = built })
  check("turned, it re-plans them too", #changes == 2)
  local cloned = portal()
  fire("on_entity_cloned", { source = built, destination = cloned })
  check("a cloned portal is a tunnel too", storage.tunnel_portals[cloned.unit_number] ~= nil and #changes == 3)
  removed(built)
  check(
    "a removed portal is forgotten, and deliveries plan without it",
    storage.tunnel_portals[built.unit_number] == nil and #changes == 4 and changes[4][3]
  )
  logistics.on_roads_changed = on_roads_changed
end

do -- Road laid and removed where road networks are known (scripts/tunnels.lua, `changed`): the
  -- tiles of each event are put on them and taken off them, and nothing is flooded again unless a
  -- removal may have cut a network in two.
  local tunnels = require("scripts.tunnels")
  -- Two roads along y 3, x 2000 to 2020 and 2030 to 2050, a tunnel between them.
  for x = 2000, 2050 do
    if x <= 2020 or x >= 2030 then
      cell(x, 3).name = "jatz-road"
    end
  end
  local function portal(x, facing)
    local entity = depot(x)
    entity.name, entity.position, entity.direction = tunnels.name, { x = x, y = 3.5 }, defines.direction[facing]
    return entity
  end
  local west, east = portal(2022, "west"), portal(2029, "east")
  west.fluidbox_neighbours, east.fluidbox_neighbours = { { east } }, { { west } }
  fire("on_built_entity", { entity = west })
  fire("on_built_entity", { entity = east })
  -- Floods of road: a tile off road, asked about, reads no tile.
  local floods, flood = 0, surface.get_connected_tiles
  function surface.get_connected_tiles(...)
    local found = flood(...)
    floods = floods + (#found > 0 and 1 or 0)
    return found
  end
  -- (No pathfinder here: the roads a way asks about are only counted.)
  local ask, asked = tunnels.ask, 0
  function tunnels.ask()
    asked = asked + 1
    return 5000 + asked
  end
  local far = { x = 2035.5, y = 3.5 }
  -- Whether there is a way from tile x, y to the east road, a second and more later.
  local function way(x, y)
    game.tick = game.tick + 61
    return tunnels.plan(1, { x = x + 0.5, y = y + 0.5 }, far, nil, "player", { id = "check", order = 0 }) ~= nil
  end
  local function net(x, y)
    return storage.tunnel_nets[1].points[(x + 2097152) * 4194304 + y + 2097152]
  end
  check("setup: a way through the tunnel, each road flooded once", way(2005, 3) and floods == 2)
  local built = { surface_index = 1, tile = { name = "jatz-road" } }
  built.tiles = { { old_tile = { name = "grass-1" }, position = { x = 2005, y = 4 } } }
  cell(2005, 4).name = "jatz-road"
  fire("on_player_built_tile", built)
  check("road a player lays beside a road joins its network", way(2005, 4) and net(2005, 4) == net(2020, 3))
  check("with no flood, even a second later", floods == 2)
  cell(2005, 4).name = "grass-1"
  fire("on_robot_mined_tile", {
    surface_index = 1,
    tiles = { { old_tile = { name = "jatz-road" }, position = { x = 2005, y = 4 } } },
  })
  check("mined by a robot, it leaves it: no way from there", not way(2005, 4) and not net(2005, 4))
  check("and the road it was beside is still whole, not flooded again", way(2006, 3) and floods == 2)
  cell(2000, 3).name = "grass-1"
  fire("on_player_mined_tile", {
    surface_index = 1,
    tiles = { { old_tile = { name = "jatz-road" }, position = { x = 2000, y = 3 } } },
  })
  check("nor when the road's end tile is mined", way(2001, 3) and not way(2000, 3) and floods == 2)
  -- A tile elsewhere, of another kind: nothing known changes.
  cell(2100, 50).name = "concrete"
  built.tile, built.tiles =
    { name = "concrete" }, { { old_tile = { name = "grass-1" }, position = { x = 2100, y = 50 } } }
  fire("on_robot_built_tile", built)
  check("a tile of another kind laid elsewhere floods nothing", way(2006, 3) and floods == 2)
  -- A depot's own road, laid as it is built and lifted as it goes: its loading zone is (2012, 2).
  local entity = depot(2012)
  fire("on_built_entity", { entity = entity })
  check(
    "a depot's road joins the road it is laid beside",
    cell(2012, 2).name == "jatz-depot-road" and way(2012, 2) and net(2012, 2) == net(2020, 3) and floods == 2
  )
  removed(entity)
  check("and leaves it when the depot goes", not way(2012, 2) and way(2012, 3) and floods == 2)
  -- Road two tiles wide from x 2014 to 2016: a tile mined from it leaves those beside it joined
  -- round it, so the network is whole.
  built.tile, built.tiles = { name = "jatz-road" }, {}
  for x = 2014, 2016 do
    cell(x, 4).name = "jatz-road"
    built.tiles[#built.tiles + 1] = { old_tile = { name = "grass-1" }, position = { x = x, y = 4 } }
  end
  fire("on_player_built_tile", built)
  cell(2015, 3).name = "grass-1"
  fire("on_player_mined_tile", {
    surface_index = 1,
    tiles = { { old_tile = { name = "jatz-road" }, position = { x = 2015, y = 3 } } },
  })
  check(
    "a tile mined from a wider road, still joined round it, floods nothing",
    way(2005, 3) and way(2015, 4) and not way(2015, 3) and floods == 2
  )
  -- Two tiles laid at once, the farther one first in the event: both join.
  cell(2018, 4).name, cell(2018, 5).name = "jatz-road", "jatz-road"
  built.tiles = {
    { old_tile = { name = "grass-1" }, position = { x = 2018, y = 5 } },
    { old_tile = { name = "grass-1" }, position = { x = 2018, y = 4 } },
  }
  fire("on_player_built_tile", built)
  check(
    "tiles laid in one event join the road through each other",
    way(2018, 5) and net(2018, 5) == net(2020, 3) and floods == 2 and not storage.tunnel_nets[1].stale
  )
  -- A script covers the road's middle: what is west of it has no way to the tunnel any more.
  cell(2010, 3).name = "concrete"
  fire("script_raised_set_tiles", { surface_index = 1, tiles = { { name = "concrete", position = { 2010, 3 } } } })
  -- (Its two ends, once each: the west end asked about, the east end for the tunnel's mouth.)
  check("a road cut in the middle is flooded again: its west end is cut off", not way(2005, 3) and floods == 4)
  check("and its east end still reaches the tunnel", way(2017, 3) and floods == 4)
  cell(2010, 3).name = "jatz-road"
  fire("script_raised_set_tiles", { surface_index = 1, tiles = { { name = "jatz-road", position = { 2010, 3 } } } })
  check(
    "mended, the two are one network again, with no flood",
    way(2005, 3) and net(2005, 3) == net(2020, 3) and floods == 4
  )
  -- (One flood holds the tiles of both: cut there again, it is two again.)
  cell(2010, 3).name = "concrete"
  fire("script_raised_set_tiles", { surface_index = 1, tiles = { { name = "concrete", position = { 2010, 3 } } } })
  check("cut again where it was mended, its west end is cut off again", not way(2005, 3) and way(2017, 3))
  cell(2010, 3).name = "jatz-road"
  fire("script_raised_set_tiles", { surface_index = 1, tiles = { { name = "jatz-road", position = { 2010, 3 } } } })
  check("and mended again, it is one", way(2005, 3) and #storage.tunnel_nets[1].floods == 2 and floods == 6)
  -- A road never asked about (x 2003 to 2010 along y 8), reached by road laid from the known one:
  -- what that road joins isn't known, so all is made afresh, a second later as for any road laid.
  for x = 2003, 2010 do
    cell(x, 8).name = "jatz-road"
  end
  built.tile = { name = "jatz-road" }
  for y = 4, 7 do
    check("road laid towards it joins the known road", not storage.tunnel_nets[1].stale)
    cell(2003, y).name = "jatz-road"
    built.tiles = { { old_tile = { name = "grass-1" }, position = { x = 2003, y = y } } }
    fire("on_player_built_tile", built)
  end
  check("until it reaches road never flooded", storage.tunnel_nets[1].stale == true)
  check(
    "road laid up to road never flooded: the networks are flooded again, once each",
    way(2009, 8) and floods == 8 and net(2009, 8) == net(2020, 3) and #storage.tunnel_nets[1].floods == 2
  )
  -- More tiles in one event than are gone through one by one: what is known is forgotten, a
  -- second later for road laid.
  cell(2006, 4).name = "jatz-road"
  built.tiles = {}
  for index = 1, 1001 do
    built.tiles[index] = { old_tile = { name = "grass-1" }, position = { x = 2006, y = 4 } }
  end
  fire("on_player_built_tile", built)
  check("more tiles at once than that: the networks are flooded again", way(2006, 4) and floods == 10)
  -- As many tiles of another kind, none of them on road: no road changed, so nothing known does.
  cell(2101, 50).name = "concrete"
  built.tile, built.tiles = { name = "concrete" }, {}
  for index = 1, 1001 do
    built.tiles[index] = { old_tile = { name = "grass-1" }, position = { x = 2101, y = 50 } }
  end
  fire("on_player_built_tile", built)
  check(
    "but as many tiles of another kind, off road, flood nothing",
    not storage.tunnel_nets[1].stale and way(2006, 4) and floods == 10
  )
  built.tile = { name = "jatz-road" }
  -- What a save from before knew (its floods could share a network) is forgotten at the first
  -- change, not followed tile by tile.
  storage.tunnel_nets[1].tiled = nil
  cell(2007, 4).name = "jatz-road"
  built.tiles = { { old_tile = { name = "grass-1" }, position = { x = 2007, y = 4 } } }
  fire("on_player_built_tile", built)
  check(
    "networks known from before are flooded again, and followed from then on",
    way(2007, 4) and floods == 12 and storage.tunnel_nets[1].tiled
  )
  -- A tile removed with the tiles of the event not given: all is forgotten at once.
  cell(2004, 8).name = "grass-1"
  require("scripts.logistics").on_roads_changed(1, false, true)
  check("road removed with its tiles not known: flooded again", not way(2009, 8) and way(2005, 3) and floods == 15)
  -- A network flooded from a point since removed (its end: the network is whole, with no point
  -- remembered on it), road laid from it to road never flooded, and that asked about within the
  -- second: one flood holds both, so the first road cut in its middle cuts its end off still.
  for x = 2060, 2066 do
    cell(x, 20).name, cell(x, 22).name = "jatz-road", "jatz-road"
  end
  local function plan(from_x, from_y, to_x, to_y)
    local from, to = { x = from_x + 0.5, y = from_y + 0.5 }, { x = to_x + 0.5, y = to_y + 0.5 }
    return tunnels.plan(1, from, to, nil, "player", { id = "check", order = 0 })
  end
  -- (All within a second of what is known being made: forgotten now, and made afresh.)
  require("scripts.logistics").on_roads_changed(1, false, true)
  plan(2060, 20, 2100, 60)
  local function mined(x, y)
    cell(x, y).name = "grass-1"
    fire("on_player_mined_tile", {
      surface_index = 1,
      tiles = { { old_tile = { name = "jatz-road" }, position = { x = x, y = y } } },
    })
  end
  mined(2060, 20)
  cell(2066, 21).name = "jatz-road"
  built.tiles = { { old_tile = { name = "grass-1" }, position = { x = 2066, y = 21 } } }
  fire("on_player_built_tile", built)
  plan(2060, 22, 2100, 60)
  mined(2063, 20)
  check(
    "a flood with no point left is replaced by the one flooded over it: cut, its end has no way",
    plan(2061, 20, 2060, 22) == nil and plan(2064, 20, 2060, 22) ~= nil
  )
  surface.get_connected_tiles, tunnels.ask = flood, ask
  removed(west)
  removed(east)
end

do -- A script's event of road and another tile (control.lua: road laid, and road maybe covered):
  -- the roads measured that its tiles can have been on are forgotten, as for any removal, and the
  -- others are measured again, as for any road laid, a road measured as none included (Pullfrog's
  -- review of 90b541c: the shorter road it laid was left out until the roads measured expired).
  local tunnels = require("scripts.tunnels")
  -- Two roads, (3000, 0) to (3004, 0) and down to (3004, 10), and (3014, 0) to (3010, 0) and down
  -- to (3010, 10), a tunnel between their south ends.
  for x = 3000, 3004 do
    cell(x, 0).name, cell(x + 10, 0).name = "jatz-road", "jatz-road"
  end
  for y = 0, 10 do
    cell(3004, y).name, cell(3010, y).name = "jatz-road", "jatz-road"
  end
  local function portal(x, facing)
    local entity = depot(x)
    entity.name, entity.position, entity.direction = tunnels.name, { x = x, y = 10.5 }, defines.direction[facing]
    return entity
  end
  local west, east = portal(3006, "west"), portal(3009, "east")
  west.fluidbox_neighbours, east.fluidbox_neighbours = { { east } }, { { west } }
  fire("on_built_entity", { entity = west })
  fire("on_built_entity", { entity = east })
  -- The pathfinder: the shortest road between two points, tile by tile, or none.
  local function road_length(a, b)
    local goal = math.floor(b.x) .. "," .. math.floor(b.y)
    local seen, queue, index = {}, { { math.floor(a.x), math.floor(a.y), 0 } }, 1
    while queue[index] do
      local x, y, steps = table.unpack(queue[index])
      local at, tile = x .. "," .. y, tiles[x .. "," .. y]
      index = index + 1
      if not seen[at] and tile and tile.name == "jatz-road" then
        if at == goal then
          return steps
        end
        seen[at] = true
        for _, step in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          queue[#queue + 1] = { x + step[1], y + step[2], steps + 1 }
        end
      end
    end
    return nil
  end
  local ask, questions, answered = tunnels.ask, {}, 0
  function tunnels.ask(_, _, from, to)
    questions[#questions + 1] = { from = from, to = to }
    return 6000 + #questions
  end
  -- The way from `from` to `to` once every road it asks about is answered (`road`: a search's own
  -- answer for the two).
  local function planned(from, to, road)
    for _ = 1, 20 do
      local hops, length = tunnels.plan(1, from, to, road, "player", { id = "mixed", order = 0 })
      road = nil
      if hops ~= false and answered == #questions then
        return hops, length
      end
      while answered < #questions do
        answered = answered + 1
        local question = questions[answered]
        tunnels.answered(6000 + answered, road_length(question.from, question.to), false)
      end
    end
    error("FAILED: the way through the tunnel never settled")
  end
  local home, provider = { x = 3000.5, y = 0.5 }, { x = 3014.5, y = 0.5 }
  game.tick = game.tick + 61
  local hops, length = planned(home, provider, false)
  check(
    "setup: no road from one to the other, the way goes through the tunnel",
    hops and #hops == 1 and length == 34 and storage.tunnel_legs[1].lengths["3000,0,3014,0"] == false
  )
  -- A script lays road between them along y 0, and sets a tile far off to concrete, in one event.
  local set = {}
  for x = 3005, 3009 do
    cell(x, 0).name = "jatz-road"
    set[#set + 1] = { name = "jatz-road", position = { x = x, y = 0 } }
  end
  cell(3100, 100).name = "concrete"
  set[#set + 1] = { name = "concrete", position = { x = 3100, y = 100 } }
  fire("script_raised_set_tiles", { surface_index = 1, tiles = set })
  game.tick = game.tick + 61
  hops, length = planned(home, provider)
  check("road a script lays with another tile is measured: the way takes it", hops and #hops == 0 and length == 14)
  hops, length = planned(provider, home)
  check("and back", hops and #hops == 0 and length == 14)
  tunnels.ask = ask
  removed(west)
  removed(east)
end

do -- A liquid depot shows the player's inventory, so a freighter can be picked from it.
  local logistics = require("scripts.logistics")
  local function stack(name, count)
    return { valid_for_read = count > 0, name = name, count = count }
  end
  local pockets = {
    stack("jatz-quinityn-freighter", 4),
    stack("iron-plate", 10),
    stack("jatz-quinityn-freighter", 6),
  }
  local relative = element()
  local player = {
    index = 21,
    valid = true,
    gui = { relative = relative },
    get_main_inventory = function()
      return pockets
    end,
  }
  game.get_player = function()
    return player
  end
  local function liquid(x, name)
    local entity = depot(x)
    entity.name = name
    entity.get_fluid_count = function()
      return 0
    end
    entity.get_fluid_contents = function()
      return {}
    end
    entity.get_fluid_capacity = function()
      return 25000
    end
    fire("on_built_entity", { entity = entity })
    return entity
  end
  local request = liquid(940, "jatz-liquid-request-depot")
  fire("on_gui_opened", { player_index = 21, entity = request })
  local shown = relative.jatz_depot_inventory
  local slots = shown and shown.children[1].jatz_depot_inventory_slots
  local names = {}
  for _, name in ipairs(shown and shown.anchor.names or {}) do
    names[name] = true
  end
  check(
    "opening a liquid depot shows the player's inventory on the left of the tank window",
    shown
      and shown.anchor.gui == "relative_gui_type.pipe_gui"
      and shown.anchor.position == "relative_gui_position.left"
      and names["jatz-liquid-request-depot"]
      and names["jatz-liquid-buffer-depot"]
      and names["jatz-liquid-provider-depot"]
      and slots
      and slots.inventory == pockets
      and slots.slots_per_row == 10
      and slots.handle_cursor_transfer == true
      and slots.handle_cursor_split == true
  )
  local function action(index, kind)
    fire("on_gui_inventory_action", {
      player_index = 21,
      element = slots,
      slot = index,
      action = defines.inventory_actions[kind],
    })
  end
  -- The game raises an inventory change while freighters leave the player's stack. Count what the
  -- player actually carries, and fail if that change is taken as a second hand-off into the chest.
  local hand_moves = 0
  logistics.count_freighters = function(inventory_)
    if inventory_ ~= pockets then
      return 0
    end
    local total = 0
    for index = 1, #pockets do
      local pocket = pockets[index]
      if pocket.valid_for_read and pocket.name == "jatz-quinityn-freighter" then
        total = total + pocket.count
      end
    end
    return total
  end
  logistics.take_in_freighters = function()
    hand_moves = hand_moves + 1
    return 0, 0
  end
  local put_freighters = logistics.put_freighters
  logistics.put_freighters = function(entity, from, limit)
    local moved = put_freighters(entity, from, limit)
    fire("on_player_main_inventory_changed", { player_index = 21 })
    return moved
  end
  fire("on_gui_opened", { player_index = 21, entity = request })
  slots = relative.jatz_depot_inventory.children[1].jatz_depot_inventory_slots
  action(2, "stack_transfer")
  check("shift-clicking another item leaves it", pockets[2].count == 10 and pockets[2].valid_for_read)
  action(1, "stack_split")
  check(
    "shift-right-clicking a freighter puts half that stack in the slot",
    logistics.freighter_counts(request) == 2 and pockets[1].count == 2
  )
  action(1, "stack_transfer")
  check(
    "shift-clicking the rest of that stack puts the whole stack in the slot",
    logistics.freighter_counts(request) == 4 and not pockets[1].valid_for_read and pockets[3].count == 6
  )
  action(3, "inventory_transfer")
  check(
    "ctrl-clicking a freighter puts every one being carried into the slot",
    logistics.freighter_counts(request) == 10 and not pockets[1].valid_for_read and not pockets[3].valid_for_read
  )
  fire("on_player_main_inventory_changed", { player_index = 21 })
  check("a slot transfer is not a second hand-off into the chest", hand_moves == 0)
  local item = depot(950)
  item.name = "jatz-request-depot"
  fire("on_built_entity", { entity = item })
  fire("on_gui_opened", { player_index = 21, entity = item })
  check("an item depot does not add a second inventory", relative.jatz_depot_inventory == nil)
  local provider = liquid(960, "jatz-liquid-provider-depot")
  pockets[1].count, pockets[1].valid_for_read = 3, true
  fire("on_gui_opened", { player_index = 21, entity = provider })
  slots = relative.jatz_depot_inventory.children[1].jatz_depot_inventory_slots
  action(1, "inventory_transfer")
  check("a liquid provider shows the inventory and takes no freighters", pockets[1].count == 3)
  player.controller_type = defines.controllers.remote
  fire("on_gui_opened", { player_index = 21, entity = request })
  check("remote view shows no inventory to take freighters from", relative.jatz_depot_inventory == nil)
end

do -- Undoing a request depot replaced by a buffer depot by hand (one undo item: the request depot
  -- removed, the buffer depot built) leaves the buffer depot marked for deconstruction under a
  -- ghost of the request depot: scripts/depot-swap.lua marks it for upgrade to the request depot
  -- instead, for robots to swap in place. Redo the same, the other way. The upgrade is to the
  -- ghost's quality and facing, the depot the undo or redo brings back, not the standing one's: an
  -- upgrade keeps the standing depot's facing, so it is turned to the ghost's first, as a player
  -- turning it (its road follows its loading zone). A removal undone alone over such a depot is
  -- left as the game made it.
  local search = surface.find_entities_filtered
  local NORTH, EAST, SOUTH = defines.direction.north, defines.direction.east, defines.direction.south
  -- The road tile of a depot at x facing each way (the tile 2 away on its loading side).
  local function loading_tile(x, facing)
    if facing == EAST then
      return cell(x - 2, 0)
    elseif facing == SOUTH then
      return cell(x, -2)
    end
    return cell(x, 2)
  end
  -- A depot standing at tile x, built, facing `standing_facing`, marked for deconstruction under a
  -- ghost of its partner.
  local function spot(x, standing_name, standing_quality, ghost_name, ghost_quality, standing_facing, ghost_facing)
    local calls = {}
    local standing = depot(x)
    standing.name = standing_name
    standing.direction = standing_facing
    standing.quality = standing_quality
    fire("on_built_entity", { entity = standing })
    local ghost = {
      valid = true,
      name = "entity-ghost",
      type = "entity-ghost",
      ghost_name = ghost_name,
      quality = ghost_quality,
      direction = ghost_facing,
    }
    function ghost.destroy()
      ghost.valid = false
      calls.destroyed = true
    end
    standing.to_be_deconstructed = function()
      return true
    end
    standing.cancel_deconstruction = function(force, player)
      calls.cancelled = force == player_force and player == nil
    end
    standing.order_upgrade = function(order)
      calls.upgrade = order.target.name == ghost_name
        and order.target.quality == ghost_quality
        and order.force == player_force
        and order.player == nil
      -- What robots' upgrade keeps: the facing the standing depot has when it is ordered.
      calls.facing_at_order = standing.direction
      return true
    end
    surface.find_entities_filtered = function(filter)
      local found = {}
      if filter.position and filter.position.x == standing.position.x and filter.position.y == 0.5 then
        for _, entity in ipairs({ standing, ghost }) do
          local names = type(filter.name) == "table" and filter.name or { filter.name }
          local named = filter.name == nil
          for _, name in ipairs(names) do
            named = named or entity.name == name
          end
          if entity.valid and named and (filter.ghost_name == nil or entity.ghost_name == filter.ghost_name) then
            found[#found + 1] = entity
          end
        end
      end
      return found
    end
    return calls, standing
  end
  local function action(x, kind, name)
    return { type = kind, surface_index = 1, target = { name = name, position = { x = x + 0.5, y = 0.5 } } }
  end
  local function swapped(x)
    return {
      player_index = 20,
      actions = { action(x, "removed-entity", "jatz-request-depot"), action(x, "built-entity", "jatz-buffer-depot") },
    }
  end
  -- An east-facing request depot replaced by a north-facing, uncommon buffer depot: undoing it.
  local calls, standing = spot(900, "jatz-buffer-depot", "uncommon", "jatz-request-depot", "normal", NORTH, EAST)
  check("the buffer depot's road is at its own loading zone", loading_tile(900, NORTH).name == "jatz-depot-road")
  fire("on_undo_applied", swapped(900))
  check(
    "undoing a swap by hand marks the depot for upgrade back, to the ghost's quality, instead of deconstruction",
    calls.cancelled and calls.destroyed and calls.upgrade
  )
  check(
    "turned to the facing it had before the order, which the robots' upgrade keeps",
    calls.facing_at_order == EAST and standing.direction == EAST
  )
  check(
    "its road and loading zone follow, as a turn: the restored side has road, the buffer's is put back",
    loading_tile(900, EAST).name == "jatz-depot-road" and loading_tile(900, NORTH).name == "grass-1"
  )
  -- Redoing it: an east-facing request depot, marked under a ghost of the south-facing buffer depot the redo brings back.
  calls, standing = spot(910, "jatz-request-depot", "normal", "jatz-buffer-depot", "uncommon", EAST, SOUTH)
  fire("on_redo_applied", swapped(910))
  check(
    "and redoing it marks it for upgrade again, to the ghost's quality",
    calls.cancelled and calls.destroyed and calls.upgrade
  )
  check(
    "at the facing the redo brings back, road following",
    calls.facing_at_order == SOUTH
      and standing.direction == SOUTH
      and loading_tile(910, SOUTH).name == "jatz-depot-road"
      and loading_tile(910, EAST).name == "grass-1"
  )
  -- Already facing as the ghost does: not turned, its road stays.
  calls, standing = spot(920, "jatz-buffer-depot", "normal", "jatz-request-depot", "normal", EAST, EAST)
  local before = storage.depot_roads[standing.unit_number]
  fire("on_undo_applied", swapped(920))
  check(
    "a depot facing as the ghost does is left as it faces",
    calls.upgrade
      and calls.facing_at_order == EAST
      and storage.depot_roads[standing.unit_number] == before
      and loading_tile(920, EAST).name == "jatz-depot-road"
  )
  calls = spot(930, "jatz-buffer-depot", "normal", "jatz-request-depot", "normal", NORTH, EAST)
  fire("on_undo_applied", { player_index = 20, actions = { action(930, "removed-entity", "jatz-request-depot") } })
  check("a removal undone alone is left as the game made it", calls.cancelled == nil and calls.upgrade == nil)
  surface.find_entities_filtered = search
end

do -- Network command center: real GUI events and production snapshots, fake engine objects.
  local network = require("scripts.network-gui")
  local logistics = require("scripts.logistics")
  local force, other = { index = 30 }, { index = 31 }
  storage.depots, storage.trips, storage.coming = {}, {}, {}
  storage.promised, storage.promise_totals = {}, {}
  surface.valid, surface.name = true, "nauvis"
  surface.planet = { name = "nauvis", prototype = { localised_name = { "space-location-name.nauvis" } } }
  game.surfaces[2] = {
    valid = true,
    index = 2,
    name = "vulcanus",
    planet = { name = "vulcanus", prototype = { localised_name = { "space-location-name.vulcanus" } } },
  }
  game.surfaces[3] = { valid = true, index = 3, name = "platform-1", platform = { name = "Platform 1" } }
  -- Where the player stands at first: a planet without depots.
  game.surfaces[4] = {
    valid = true,
    index = 4,
    name = "gleba",
    planet = { name = "gleba", prototype = { localised_name = { "space-location-name.gleba" } } },
  }
  script.active_mods = { base = "2.1.24" }
  local reads = 0
  local function placed(name, index, contents, owner)
    local entity = depot(1000 + next_unit * 4)
    entity.name, entity.force, entity.surface_index = name, owner or force, index
    prototypes.entity[name] = { localised_name = { "entity-name." .. name } }
    local inv = { valid = true }
    function inv.get_contents()
      reads = reads + 1
      return contents or {}
    end
    function inv.get_item_count(id)
      local n, grade = type(id) == "table" and id.name or id, type(id) == "table" and id.quality or "normal"
      local total = 0
      for _, item in ipairs(contents or {}) do
        if item.name == n and item.quality == grade then
          total = total + item.count
        end
      end
      return total
    end
    function inv.get_item_count_filtered(filter)
      local total = 0
      for _, item in ipairs(contents or {}) do
        if item.name == filter.name and (not filter.quality or item.quality == filter.quality) then
          total = total + item.count
        end
      end
      return total
    end
    function inv.get_insertable_count()
      return 1000
    end
    if name == "mining-depot" then
      -- An assembling machine has an output inventory and no chest.
      entity.type = "assembling-machine"
      function entity.get_inventory()
        return nil
      end
      function entity.get_output_inventory()
        return inv
      end
    else
      function entity.get_inventory()
        return inv
      end
    end
    entity.get_fluid_contents = function()
      reads = reads + 1
      return contents or {}
    end
    entity.get_fluid_count = function(n)
      return (contents or {})[n] or 0
    end
    entity.get_fluid_capacity = function()
      return 25000
    end
    logistics.add(entity)
    return entity, storage.depots[entity.unit_number]
  end
  local provider = placed("jatz-provider-depot", 1, {
    { name = "iron-plate", quality = "normal", count = 10 },
    { name = "iron-plate", quality = "uncommon", count = 2 },
  })
  storage.promise_totals[provider.unit_number] = { ["iron-plate"] = 4 }
  local request, requester = placed("jatz-request-depot", 1, { { name = "iron-plate", quality = "normal", count = 5 } })
  requester.request = { item = "iron-plate", count = 20 }
  storage.coming[request.unit_number] = { ["iron-plate"] = { [12345] = 3 } }
  local buffer_contents = { { name = "iron-plate", quality = "normal", count = 3 } }
  local _, buffer = placed("jatz-buffer-depot", 2, buffer_contents)
  buffer.request = { item = "iron-plate", count = 10 }
  placed("jatz-fuel-depot", 1, { { name = "coal", quality = "normal", count = 900 } })
  placed("jatz-liquid-provider-depot", 3, { water = 1500.5 })
  local _, liquid = placed("jatz-liquid-request-depot", 2, { water = 100 })
  liquid.reserve = { name = "water", amount = 250 }
  liquid.request = { item = "water", count = 500 }
  placed("jatz-provider-depot", 1, { { name = "copper-plate", quality = "normal", count = 7 } }, other)
  for name, label in pairs({ ["iron-plate"] = "Iron plate", ["copper-plate"] = "Copper plate", wood = "Wood" }) do
    prototypes.item[name] = prototypes.item[name] or { stack_size = 100 }
    prototypes.item[name].localised_name = label
  end
  prototypes.fluid.water.localised_name = "Water"
  local parked = script_inventory()
  parked[1].name, parked[1].count, parked[1].valid_for_read = "jatz-quinityn-freighter", 3, true
  requester.trucks = parked
  for i = 1, 2 do
    storage.trips[90000 + i] =
      { truck = {
        valid = true,
        is_empty = function()
          return false
        end,
      } }
    requester.trips[90000 + i] = true
  end
  local screen, toggled = element(), {}
  local player = {
    index = 30,
    valid = true,
    connected = true,
    force = force,
    surface = game.surfaces[4],
    gui = { screen = screen, relative = element() },
    set_shortcut_toggled = function(name, on)
      toggled[name] = on
    end,
  }
  local players = { [30] = player }
  game.get_player = function(index)
    return players[index]
  end
  local function press(name)
    fire("on_lua_shortcut", { player_index = 30, prototype_name = name or "jatz-network" })
  end
  local function advance(n)
    for _ = 1, n or 1 do
      game.tick = game.tick + 1
      network.refresh(game.tick)
    end
  end
  local function sample()
    advance(301)
    while storage.network_scan do
      advance()
    end
    advance()
  end
  local function row(kind, index)
    return screen.jatz_network_frame.inner.jatz_network_tabs[kind .. "_content"].resource_rows["row_" .. (index or 1)].cells
  end
  for name in pairs(logistics.depots) do
    prototypes.entity[name] = prototypes.entity[name] or { localised_name = { "entity-name." .. name } }
  end
  press("toggle-alt-mode")
  check("another shortcut opens nothing", screen.jatz_network_frame == nil)
  press()
  local frame = screen.jatz_network_frame
  check(
    "shortcut opens native tabs without scanning inventories",
    frame and player.opened == frame and toggled["jatz-network"] and reads == 0
  )
  frame.inner.jatz_network_tabs.selected_tab_index = 2
  fire("on_gui_selected_tab_changed", { player_index = 30, element = frame.inner.jatz_network_tabs })
  check(
    "switching tabs before the first snapshot immediately swaps the toolbar resource picker",
    not frame.inner.controls.jatz_network_item.visible and frame.inner.controls.jatz_network_fluid.visible
  )
  frame.inner.jatz_network_tabs.selected_tab_index = 1
  fire("on_gui_selected_tab_changed", { player_index = 30, element = frame.inner.jatz_network_tabs })
  sample()
  local depot_grid = frame.inner.overview.depot_summary.depots
  check(
    "network window uses Concept C flush shallow frame with subheader controls and footer",
    frame.inner.style.name == "inside_shallow_frame"
      and frame.inner.controls.style.name == "subheader_frame"
      and frame.inner.paging.style.name == "repeated_subheader_frame"
      and depot_grid.type == "flow"
  )
  for _, name in ipairs({
    "jatz-provider-depot",
    "jatz-request-depot",
    "jatz-buffer-depot",
    "jatz-storage-depot",
    "jatz-fuel-depot",
    "jatz-liquid-provider-depot",
    "jatz-liquid-request-depot",
    "jatz-liquid-buffer-depot",
    "mining-depot",
  }) do
    local slot = depot_grid["jatz_network_depot_" .. name]
    local total = storage.network_data[30].all.depots[name] or 0
    local fuel = name == "jatz-fuel-depot"
    check(
      "depot chip retains the exact count and name: " .. name,
      slot
        and slot.type == (fuel and "label" or "button")
        and (fuel or slot.toggled)
        and slot.caption == "[entity=" .. name .. "] " .. total
        and slot.tooltip[1] == (fuel and "jatz-network.depot-tooltip" or "jatz-network.depot-filter-tooltip")
        and slot.tooltip[3] == total
    )
  end
  check(
    "freighter summary retains parked and outbound counts",
    frame.inner.overview.freighters.fleet.total.caption == "5"
      and frame.inner.overview.freighters.on_road.count.caption == "2"
  )
  local iron = storage.network_data[30].all.items["item/iron-plate"]
  check(
    "contents are split by role, counting a multi-quality provider once",
    iron.provider.held == 12 and iron.provider.depots == 1 and iron.request.held == 5 and iron.buffer.held == 3
  )
  check("offerings exclude promised stock", iron.provider.offered == 8 and iron.provider.offers == 1)
  check(
    "request and buffer demand stays separate and subtracts inbound",
    iron.request.requested == 1
      and iron.request.target == 20
      and iron.request.missing == 12
      and iron.buffer.requested == 1
      and iron.buffer.missing == 7
  )
  check("quality breakdown is preserved", iron.provider.grades.normal == 10 and iron.provider.grades.uncommon == 2)
  check(
    "rendered role and demand values match actual depots",
    row("item").provider_stock.caption == "12"
      and row("item").request_stock.caption == "5"
      and row("item").needed.caption == "19"
  )
  check(
    "resource cells show icon, localized name and hover definitions",
    row("item").resource_cell.resource_icon.sprite == "item/iron-plate"
      and row("item").resource_cell.resource_name.caption == "Iron plate"
      and row("item").resource_cell.resource_icon.tooltip[2] == "Iron plate"
      and row("item").resource_cell.resource_name.tooltip[2] == "Iron plate"
      and row("item").resource_cell.resource_icon.tooltip[4][1] == "jatz-network.resource-tooltip"
  )
  check(
    "one depot count per role, with holding, offering and request details on hover",
    row("item").provider_count.caption == "1"
      and row("item").provider_count.tooltip[1] == "jatz-network.offering-tooltip"
      and row("item").provider_count.tooltip[2] == 1
      and row("item").provider_count.tooltip[3] == 1
      and row("item").request_count.caption == "1"
      and row("item").request_count.tooltip[1] == "jatz-network.requesting-tooltip"
      and row("item").buffer_count.tooltip[2][1] == "jatz-network.requesting-tooltip"
  )
  -- A window saved by an earlier build of this version has another element tree. Same-version
  -- test builds need not raise on_configuration_changed, so the cached render must rebuild it.
  for _, previous_layout in ipairs({ "untagged", "older" }) do
    local previous_frame, previous_reads = frame, reads
    frame.tags = previous_layout == "untagged" and {} or { layout = 5 }
    fire("on_gui_selected_tab_changed", { player_index = 30, element = frame.inner.jatz_network_tabs })
    frame = screen.jatz_network_frame
    check(
      "prior draft window rebuilds without scanning: " .. previous_layout,
      frame ~= previous_frame and frame.inner.overview.freighters.fleet.total.caption == "5" and reads == previous_reads
    )
  end
  -- Restored with its snapshot already drawn, the window gets no event and no new render: its next
  -- write is the age label's alone. The base build kept that label on `inner`, not in `paging`.
  do
    local previous_frame, previous_reads = frame, reads
    check(
      "the saved window already shows the current snapshot",
      storage.network_gui[30].shown == storage.network_data[30].tick and storage.network_scan == nil
    )
    frame.tags = {}
    frame.inner.paging.snapshot.destroy()
    frame.inner.add({ type = "label", name = "snapshot" })
    advance(60)
    frame = screen.jatz_network_frame
    depot_grid = frame.inner.overview.depot_summary.depots
    check(
      "prior window rebuilds on an age update alone, without scanning",
      frame ~= previous_frame
        and frame.tags.layout ~= nil
        and frame.inner.paging.snapshot.caption[1] == "jatz-network.snapshot"
        and frame.inner.overview.freighters.fleet.total.caption == "5"
        and reads == previous_reads
        and storage.network_scan == nil
    )
  end
  check(
    "other forces and fuel are absent",
    storage.network_data[30].all.items["item/copper-plate"] == nil
      and storage.network_data[30].all.items["item/coal"] == nil
  )
  local water = storage.network_data[30].all.items["fluid/water"]
  check(
    "fluid reserves count as held and reduce unmet requests",
    water.request.held == 350 and water.request.depots == 1 and water.request.missing == 150
  )
  local tabs = frame.inner.jatz_network_tabs
  local before = reads
  tabs.selected_tab_index = 2
  fire("on_gui_selected_tab_changed", { player_index = 30, element = tabs })
  check(
    "Fluids tab uses cached data only",
    reads == before
      and row("fluid").provider_stock.caption == "1500"
      and row("fluid").request_stock.caption == "350"
      and row("fluid").resource_cell.resource_icon.sprite == "fluid/water"
      and not frame.inner.controls.jatz_network_item.visible
      and frame.inner.controls.jatz_network_fluid.visible
  )
  local dropdown = frame.inner.controls.jatz_network_surface
  check("opened where the force has no depots, the window shows all surfaces", dropdown.selected_index == 1)
  check(
    "surfaces show planet icons and platform names",
    #dropdown.items == 4 and dropdown.items[2][2] == "[planet=nauvis] " and dropdown.items[4] == "Platform 1"
  )
  dropdown.selected_index = 3
  fire("on_gui_selection_state_changed", { player_index = 30, element = dropdown })
  check(
    "surface changes do not scan and show only that surface",
    reads == before
      and row("fluid").provider_stock.caption == "–"
      and depot_grid["jatz_network_depot_jatz-provider-depot"].tooltip[3] == 0
      and depot_grid["jatz_network_depot_jatz-buffer-depot"].tooltip[3] == 1
  )
  tabs.selected_tab_index = 1
  fire("on_gui_selected_tab_changed", { player_index = 30, element = tabs })
  check(
    "Vulcanus holds only its buffer iron",
    row("item").provider_stock.caption == "–" and row("item").buffer_stock.caption == "3"
  )
  buffer_contents[1].count = 8
  advance(20)
  check("quiet interval does not read inventories", reads == before and row("item").buffer_stock.caption == "3")
  sample()
  check(
    "next sample keeps surface choice and reuses rows",
    dropdown.selected_index == 3 and row("item").buffer_stock.caption == "8" and screen.jatz_network_frame == frame
  )
  game.surfaces[3].platform.name = "Platform 2"
  sample()
  check("platform names update", dropdown.items[4] == "Platform 2")
  -- Configured requests with no stock are visible, including switched-off/deconstruction targets.
  local _, empty = placed("jatz-request-depot", 1)
  empty.request = { item = "wood", count = 40 }
  empty.entity.to_be_deconstructed = function()
    return true
  end
  sample()
  local wood = storage.network_data[30].all.items["item/wood"]
  check(
    "an empty deconstructing requester still has a configured request, no active need",
    wood.request.requested == 1 and wood.request.held == 0 and wood.request.missing == 0
  )
  -- Native filters and the searchable resource picker never rescan inventories.
  dropdown.selected_index = 1
  fire("on_gui_selection_state_changed", { player_index = 30, element = dropdown })
  local filter = frame.inner.controls.jatz_network_filter
  filter.selected_index = 2
  before = reads
  fire("on_gui_selection_state_changed", { player_index = 30, element = filter })
  check(
    "shortages filter keeps active demand and removes the paused empty request",
    row("item").parent.visible and not row("item", 2).parent.visible and reads == before
  )
  filter.selected_index = 1
  fire("on_gui_selection_state_changed", { player_index = 30, element = filter })
  local picker = frame.inner.controls.jatz_network_item
  picker.elem_value = "wood"
  fire("on_gui_elem_changed", { player_index = 30, element = picker })
  check(
    "resource picker finds an empty configured request without a scan",
    row("item").request_count.caption == "1"
      and row("item").request_stock.caption == "–"
      and not row("item", 2).parent.visible
      and reads == before
  )
  picker.elem_value = nil
  fire("on_gui_elem_changed", { player_index = 30, element = picker })
  -- Fully reserved providers still hold stock but are not offering; a stopped request remains counted.
  storage.promise_totals[provider.unit_number] = { ["iron-plate"] = 10, ["iron-plate/uncommon"] = 2 }
  request.to_be_deconstructed = function()
    return true
  end
  sample()
  iron = storage.network_data[30].all.items["item/iron-plate"]
  check(
    "held and offered are distinct when every item is reserved",
    iron.provider.held == 12 and iron.provider.offers == 0 and iron.provider.offered == 0
  )
  check(
    "deconstruction suppresses need without losing the configured request",
    iron.request.requested == 1 and iron.request.missing == 0
  )
  request.to_be_deconstructed = function()
    return false
  end
  -- More resource types than fit on one page; one row per resource, seven visible at most.
  local many = {}
  for i = 1, 12 do
    local name = "test-resource-" .. i
    prototypes.item[name] = { localised_name = name, stack_size = 100 }
    many[#many + 1] = { name = name, quality = "normal", count = 1 }
  end
  placed("jatz-provider-depot", 1, many)
  sample()
  check(
    "large catalogs have a bounded first page",
    #tabs.item_content.resource_rows.children == 7 and frame.inner.paging.jatz_network_next.enabled
  )
  before = reads
  fire("on_gui_click", { player_index = 30, element = frame.inner.paging.jatz_network_next })
  check(
    "next page uses cached rows and no depot reads",
    frame.inner.paging.page_label.caption[2] == 2 and reads == before
  )
  local page_resource = row("item").resource_cell.resource_icon.sprite
  local depot_buttons = frame.inner.overview.depot_summary.depots
  local liquid_provider = depot_buttons["jatz_network_depot_jatz-liquid-provider-depot"]
  fire("on_gui_click", { player_index = 30, element = liquid_provider })
  check(
    "liquid depot filters preserve the visible item page and its rows",
    not liquid_provider.toggled
      and frame.inner.paging.page_label.caption[2] == 2
      and row("item").resource_cell.resource_icon.sprite == page_resource
      and reads == before
  )
  fire("on_gui_click", { player_index = 30, element = liquid_provider })
  local storage_filter = depot_buttons["jatz_network_depot_jatz-storage-depot"]
  fire("on_gui_click", { player_index = 30, element = storage_filter })
  check(
    "an item depot filter resets the visible item page without rescanning",
    not storage_filter.toggled and frame.inner.paging.page_label.caption[2] == 1 and reads == before
  )
  fire("on_gui_click", { player_index = 30, element = storage_filter })
  fire("on_gui_click", { player_index = 30, element = frame.inner.paging.jatz_network_next })
  filter.selected_index = 3
  fire("on_gui_selection_state_changed", { player_index = 30, element = filter })
  check(
    "stock without requests filter resets paging and excludes iron demand",
    frame.inner.paging.page_label.caption[2] == 1 and row("item").request_count.caption == "–"
  )
  filter.selected_index = 1
  fire("on_gui_selection_state_changed", { player_index = 30, element = filter })
  -- A second player shares the completed snapshot; neither opening nor controls trigger reads.
  local second = {
    index = 32,
    valid = true,
    connected = true,
    force = force,
    surface = surface,
    gui = { screen = element() },
    set_shortcut_toggled = function() end,
  }
  players[32] = second
  before = reads
  network.open(second)
  check(
    "another player reuses this force's snapshot",
    reads == before and second.gui.screen.jatz_network_frame.inner.overview.freighters.fleet.total.caption ~= "…"
  )
  -- Add enough depots to span several ticks. Deletion during a scan is safe.
  local extras = {}
  for i = 1, 24 do
    extras[i] = placed("jatz-provider-depot", 1, { { name = "wood", quality = "normal", count = 1 } })
  end
  advance(storage.network_next - game.tick - 1)
  local maximum = 0
  repeat
    before = reads
    storage.depots[extras[24].unit_number] = nil
    advance()
    maximum = math.max(maximum, reads - before)
  until not storage.network_scan
  check("inventory work is bounded across both viewers", maximum > 0 and maximum <= 16)
  -- Two different forces also share one global depot budget and never share data.
  second.force = other
  sample()
  check(
    "different forces have isolated snapshots",
    storage.network_data[31].all.items["item/copper-plate"].provider.held == 7
      and not storage.network_data[31].all.items["item/iron-plate"]
  )
  player.connected, second.connected = false, false
  before = reads
  advance(600)
  check(
    "disconnected viewers do no work and retain no snapshots",
    reads == before and storage.network_scan == nil and storage.network_data == nil
  )
  player.connected = true
  sample()
  check(
    "reconnected viewer gets a new snapshot",
    storage.network_data[30].all.items["item/iron-plate"].buffer.held == 8
  )
  player.force = other
  fire("on_player_changed_force", { player_index = 30, force = force })
  frame = screen.jatz_network_frame
  check(
    "force change clears old force's display immediately",
    not frame.inner.jatz_network_tabs.item_content.resource_rows.row_1.visible
  )
  sample()
  check(
    "force change gets only new force's stock",
    row("item").provider_stock.caption == "7" and not frame.inner.controls.jatz_network_surface.visible
  )
  script.active_mods["space-age"] = "2.1.24"
  sample()
  check("Space Age always exposes the surface selector", frame.inner.controls.jatz_network_surface.visible)
  network.on_configuration_changed()
  check(
    "configuration change rebuilds an open saved GUI",
    screen.jatz_network_frame ~= frame and storage.network_data == nil
  )
  sample()
  press()
  check("shortcut closes and unlights", screen.jatz_network_frame == nil and not toggled["jatz-network"])
  press()
  fire("on_gui_closed", { player_index = 30, element = screen.jatz_network_frame })
  check("E or Esc closes", screen.jatz_network_frame == nil and not toggled["jatz-network"])
  press()
  fire("on_gui_click", { player_index = 30, element = screen.jatz_network_frame.children[1].jatz_network_close })
  check("close button closes", screen.jatz_network_frame == nil and not toggled["jatz-network"])
  press()
  screen.jatz_network_frame.destroy()
  before = reads
  advance()
  check(
    "external GUI destruction stops counting and unlights",
    not toggled["jatz-network"] and reads == before and storage.network_scan == nil
  )
  advance(600)
  check("no open connected GUI means no data updates", reads == before and storage.network_data == nil)
  -- Opened, the window shows the surface the player looks at: in remote view, the planet viewed
  -- (LuaPlayer::surface), not the one they stand on.
  player.force = force
  player.surface = game.surfaces[2]
  press()
  sample()
  frame = screen.jatz_network_frame
  check(
    "the window opens on the surface the player views",
    frame.inner.controls.jatz_network_surface.selected_index == 3
      and row("item").buffer_stock.caption == "8"
      and row("item").provider_stock.caption == "–"
  )
  -- Pinned, the window is no longer the opened GUI: the game's close request that follows (and
  -- E or Esc's) leaves it open. A rebuild keeps it pinned; unpinned, E or Esc close it again.
  local pin = frame.children[1].jatz_network_pin
  check("the window starts unpinned", pin.type == "sprite-button" and not pin.toggled and player.opened == frame)
  fire("on_gui_click", { player_index = 30, element = pin })
  fire("on_gui_closed", { player_index = 30, element = frame })
  check(
    "pinned, the window stays open but is not the opened GUI",
    pin.toggled and player.opened == nil and screen.jatz_network_frame == frame and toggled["jatz-network"]
  )
  player.surface = surface -- Travelling must not change the window's selected Vulcanus.
  network.on_configuration_changed()
  sample()
  frame = screen.jatz_network_frame
  pin = frame.children[1].jatz_network_pin
  check(
    "a rebuilt window stays pinned and does not take the opened GUI",
    pin.toggled and player.opened == nil and row("item").buffer_stock.caption == "8"
  )
  for _, route in ipairs({ "layout event", "age refresh", "force event" }) do
    if route == "force event" then
      player.force = other
      fire("on_player_changed_force", { player_index = 30, force = force })
      sample()
      check("a force without the selected surface falls back to all", row("item").provider_stock.caption == "7")
      player.force = force
      fire("on_player_changed_force", { player_index = 30, force = other })
    else
      frame.tags = {}
      if route == "layout event" then
        fire("on_gui_selected_tab_changed", { player_index = 30, element = frame.inner.jatz_network_tabs })
      else
        advance(60)
      end
    end
    sample()
    frame = screen.jatz_network_frame
    pin = frame.children[1].jatz_network_pin
    check(
      "rebuild preserves the selected surface: " .. route,
      frame.inner.controls.jatz_network_surface.selected_index == 3
        and row("item").buffer_stock.caption == "8"
        and pin.toggled
    )
  end
  local all = frame.inner.controls.jatz_network_surface
  all.selected_index = 1
  fire("on_gui_selection_state_changed", { player_index = 30, element = all })
  network.on_configuration_changed()
  sample()
  frame = screen.jatz_network_frame
  pin = frame.children[1].jatz_network_pin
  check("rebuild preserves explicit All surfaces", frame.inner.controls.jatz_network_surface.selected_index == 1)
  fire("on_gui_click", { player_index = 30, element = pin })
  check("unpinned, the window is the opened GUI again", not pin.toggled and player.opened == frame)
  fire("on_gui_closed", { player_index = 30, element = frame })
  check("unpinned, E or Esc closes", screen.jatz_network_frame == nil and not toggled["jatz-network"])
  press()
  fire("on_gui_click", { player_index = 30, element = screen.jatz_network_frame.children[1].jatz_network_pin })
  press()
  check("the shortcut closes a pinned window", screen.jatz_network_frame == nil and not toggled["jatz-network"])
  press()
  check(
    "reopened, the window starts unpinned",
    not screen.jatz_network_frame.children[1].jatz_network_pin.toggled and player.opened == screen.jatz_network_frame
  )
  press()
  -- Another viewer holds a snapshot taken before this surface gets its first depot.
  second.force, second.connected = force, true
  network.open(second)
  sample()
  local late = placed("jatz-provider-depot", 4, { { name = "wood", quality = "normal", count = 17 } })
  player.surface = game.surfaces[4]
  before = reads
  press()
  check(
    "opening from an older shared snapshot does not scan and falls back to all",
    reads == before and screen.jatz_network_frame.inner.controls.jatz_network_surface.selected_index == 1
  )
  sample()
  check(
    "the next shared snapshot selects the originally viewed surface",
    screen.jatz_network_frame.inner.controls.jatz_network_surface.selected_index == 5
      and row("item").provider_stock.caption == "17"
      and not row("item", 2).parent.visible
  )
  press()
  storage.depots[late.unit_number] = nil
  sample()
  press()
  all = screen.jatz_network_frame.inner.controls.jatz_network_surface
  all.selected_index = 1
  fire("on_gui_selection_state_changed", { player_index = 30, element = all })
  placed("jatz-provider-depot", 4, { { name = "wood", quality = "normal", count = 17 } })
  sample()
  check("explicit All surfaces cancels the initial surface choice", all.selected_index == 1)
  press()
  second.connected = false
  -- The optional mining depot contributes to Providers only while its own filter is selected.
  placed("mining-depot", 4, { { name = "wood", quality = "normal", count = 21 } })
  press()
  sample()
  local mining_frame = screen.jatz_network_frame
  local buttons = mining_frame.inner.overview.depot_summary.depots
  local regular = buttons["jatz_network_depot_jatz-provider-depot"]
  local mining = buttons["jatz_network_depot_mining-depot"]
  before = reads
  check("provider column includes both selected provider types", row("item").provider_stock.caption == "38")
  fire("on_gui_click", { player_index = 30, element = regular })
  check(
    "mining stock can be shown independently without rescanning",
    not regular.toggled and mining.toggled and row("item").provider_stock.caption == "21" and reads == before
  )
  fire("on_gui_click", { player_index = 30, element = regular })
  fire("on_gui_click", { player_index = 30, element = mining })
  check(
    "ordinary provider stock excludes deselected mining depots",
    regular.toggled and not mining.toggled and row("item").provider_stock.caption == "17" and reads == before
  )
  local old_snapshot = storage.network_data[force.index]
  old_snapshot.layout = nil
  storage.network_scan = { ids = {}, at = 1, counts = {} }
  local old_frame = screen.jatz_network_frame
  old_frame.tags = { layout = 10 }
  fire("on_gui_selected_tab_changed", { player_index = 30, element = old_frame.inner.jatz_network_tabs })
  check("old unpartitioned data is skipped during rebuild", not row("item").parent.visible and reads == before)
  sample()
  check(
    "old partial scan is replaced and filter choice survives the new snapshot",
    reads > before and storage.network_data[force.index] ~= old_snapshot and row("item").provider_stock.caption == "17"
  )
  press()
  -- More viewers than ticks between age-label changes must all receive a snapshot.
  for i = 1, 61 do
    local viewer = {
      index = 100 + i,
      valid = true,
      connected = true,
      force = force,
      surface = surface,
      gui = { screen = element() },
      set_shortcut_toggled = function() end,
    }
    players[viewer.index] = viewer
    network.open(viewer)
  end
  advance(500)
  local served = true
  for i = 1, 61 do
    served = served and storage.network_gui[100 + i].shown ~= nil
  end
  check("61 simultaneous viewers all receive snapshots despite age-label updates", served)
  for i = 1, 61 do
    network.on_gui_closed({ player_index = 100 + i, element = players[100 + i].gui.screen.jatz_network_frame })
  end
  advance()
  check(
    "last connected viewer stops and discards shared work",
    storage.network_data == nil and storage.network_scan == nil
  )
end

do -- Every depot panel uses labeled sections in a fixed order, omitting empty sections, with
  -- consistent Factorio 2.1 subheader_frame / repeated_subheader_frame styling and spacing.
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

print("all control event checks passed")
