-- SPDX-License-Identifier: LGPL-3.0-only
-- The depot panel's fleet, fuel and liquid-depot inventory controls (scripts/request-gui.lua):
-- freighter slot, ghost freighter count, parked fuel readout, liquid freighter storage readout,
-- Fuel depot tank controls, pipette/hover handling, and liquid-depot left-hand player inventory.
local fleet_gui = {}

local SECTION_FUEL = "section_fuel"
local SECTION_RULES = "section_rules"
local SECTION_FREIGHTERS = "section_freighters"
local SLOT = "jatz_request_freighters"
local SLOT_LABEL = "jatz_request_freighters_label"
local GHOST_FREIGHTERS = "jatz_ghost_freighters"
local FUEL_FLUID = "jatz_fuel_fluid"
local FUEL_AMOUNT = "jatz_fuel_amount"
local FLUSH = "jatz_fuel_flush"
-- A liquid depot is a storage tank, so its window does not show the character inventory the way
-- an item depot's chest does. Show the player's inventory on the left of that window. Nothing in
-- remote view, where items are not moved by hand, and nothing when the player has no inventory.
local INVENTORY_FRAME = "jatz_depot_inventory"
local INVENTORY = "jatz_depot_inventory_slots"
-- A character's inventory is ten slots wide.
local INVENTORY_COLUMNS = 10

local logistics, ghost_settings, quality, ROLES, LIQUID, LIQUID_NAMES, STATUS, TYPING_TICKS
local frame_of, section_of, show_status, edited_depot, opened_depot, account_carried

function fleet_gui.install(helpers)
  logistics = helpers.logistics
  ghost_settings = helpers.ghost_settings
  quality = helpers.quality
  ROLES = logistics.depots
  LIQUID = logistics.liquid
  STATUS = helpers.STATUS
  frame_of = helpers.frame_of
  section_of = helpers.section_of
  show_status = helpers.show_status
  edited_depot = helpers.edited_depot
  opened_depot = helpers.opened_depot
  account_carried = helpers.account_carried
  TYPING_TICKS = helpers.typing_ticks
  LIQUID_NAMES = {}
  for name in pairs(LIQUID) do
    LIQUID_NAMES[#LIQUID_NAMES + 1] = name
  end
  table.sort(LIQUID_NAMES)
end

-- The line beside the freighter slot, whose own number is the freighters at home: how many are
-- out on the road, always, so home and out read at a glance, and a green "+N" while N more are
-- requested (from robots, or by a pasted depot). Those requests are on the depot's hidden truck
-- chest, so its window draws no requested-item ghosts for them: this is where they show. Everything
-- else (freighters being taken away, the slot's limit) is in the tooltip.
function fleet_gui.freighter_caption(out, coming)
  local caption = { "", { "jatz-gui.freighters-out", out } }
  if coming and coming > 0 then
    caption[#caption + 1] = "  [color=green]+" .. coming .. "[/color]"
  end
  return caption
end

-- Show the slot's freighters: the count on the slot, what's happening beside it, and the full
-- breakdown when hovering either.
function fleet_gui.show_freighters(inner, entity)
  local in_slot, out, capacity = logistics.freighter_counts(entity)
  local section = section_of(inner, SECTION_FREIGHTERS)
  local row = section and section.freighter_row
  -- Zero in the slot is a count (Lua treats 0 as present). Only a missing count skips the line.
  if not row or in_slot == nil then
    return
  end
  local item = logistics.freighter_for(entity)
  if row[SLOT].sprite ~= "item/" .. item then
    row[SLOT].sprite = "item/" .. item
    row[SLOT].elem_tooltip = { type = "item", name = item }
  end
  local coming, leaving = logistics.requested_freighters(entity)
  local breakdown = { "jatz-gui.freighters", in_slot, out, coming, leaving, capacity, "[item=" .. item .. "]" }
  -- Which qualities are in the slot, best first, when there are others than normal.
  local by_quality = quality.available() and logistics.freighters_by_quality(entity)
  if by_quality and #by_quality > 0 then
    local list = { "" }
    for index, entry in ipairs(by_quality) do
      list[#list + 1] = (index > 1 and "  " or "") .. quality.icon(entry.quality) .. " " .. entry.count
    end
    breakdown = { "", breakdown, "\n", { "jatz-gui.freighters-by-quality", list } }
  end
  row[SLOT].number = in_slot > 0 and in_slot or nil
  row[SLOT].tooltip = { "", breakdown, "\n\n", { "jatz-gui.freighter-slot-tooltip" } }
  row[SLOT_LABEL].caption = fleet_gui.freighter_caption(out, coming)
  row[SLOT_LABEL].tooltip = breakdown
end

-- Fuel amounts, as "a, b, c", nested so that any number of them fits in one localised string.
local function energy_list(energies)
  local list = { "" }
  for index, energy in ipairs(energies) do
    if #list > 17 then
      list = { "", list }
    end
    if index > 1 then
      list[#list + 1] = ", "
    end
    list[#list + 1] = logistics.energy_caption(energy)
  end
  return list
end

-- Under the slot: the fuel of the freighters in it (how many are full, and the lowest), with
-- every freighter's fuel, here and out, when hovered. Nothing while fuel is turned off.
function fleet_gui.show_freighter_fuel(inner, entity)
  local section = section_of(inner, SECTION_FREIGHTERS)
  local label = section and section.freighter_fuel
  local fuel = logistics.freighter_fuel(entity)
  if not (label and fuel) then
    return
  end
  label.visible = fuel.used
  if not fuel.used then
    return
  end
  local home, full = fuel.home, 0
  for index, energy in ipairs(home) do
    -- (Each against its own tank: a better freighter's holds more.)
    if energy >= (fuel.home_tanks and fuel.home_tanks[index] or fuel.capacity) then
      full = full + 1
    end
  end
  label.caption = #home > 0 and { "jatz-gui.freighter-fuel-home", full, #home, logistics.energy_caption(home[#home]) }
    or { "jatz-gui.freighter-fuel-none" }
  -- What a full tank holds: each size these freighters have, smallest first (a better freighter's
  -- holds more), or a normal one's when there are none.
  local tanks, seen = {}, {}
  for _, list in ipairs({ fuel.home_tanks or {}, fuel.out_tanks or {} }) do
    for _, tank in ipairs(list) do
      if not seen[tank] then
        seen[tank], tanks[#tanks + 1] = true, tank
      end
    end
  end
  table.sort(tanks)
  label.tooltip = {
    "jatz-gui.freighter-fuel-tooltip",
    #home > 0 and energy_list(home) or "-",
    #fuel.out > 0 and energy_list(fuel.out) or "-",
    #tanks > 1 and { "jatz-gui.freighter-fuel-tanks", energy_list(tanks) }
      or { "jatz-gui.freighter-fuel-tank", logistics.energy_caption(tanks[1] or fuel.capacity) },
  }
end

-- A liquid request or buffer depot's freighter storage: what its parked freighters hold for the
-- tank, of how much they have room for. Shown while it is ticked, or they still hold some.
function fleet_gui.show_freighter_stored(inner, entity)
  local section = section_of(inner, SECTION_RULES)
  local label = section and section.freighter_stored
  local stored = label and logistics.freighter_stored(entity)
  if not stored then
    return
  end
  label.visible = logistics.get_freighter_storage(entity) or stored.amount > 0
  label.caption = {
    "jatz-gui.freighter-stored",
    stored.fluid and ("[fluid=" .. stored.fluid .. "]") or "",
    math.floor(stored.amount + 0.5),
    math.max(0, stored.room),
  }
end

-- The Fuel depot's liquid fuel: the fluid in its tank and how much, a warning if it doesn't burn.
function fleet_gui.show_fuel(inner, entity)
  local section = section_of(inner, SECTION_FUEL)
  local row = section and section.fuel_row
  local contents = row and logistics.fuel_contents(entity)
  if not contents then
    return
  end
  row[FUEL_FLUID].sprite = contents.fluid and ("fluid/" .. contents.fluid) or ""
  local amount = { "jatz-gui.fuel-amount", math.floor(contents.amount + 0.5), contents.capacity }
  if contents.fluid and not contents.burnable then
    amount = { "", amount, " [color=yellow]", { "jatz-gui.fuel-not-burnable" }, "[/color]" }
  end
  row[FUEL_AMOUNT].caption = amount
end

function fleet_gui.add_fuel(inner, entity)
  local row = inner.add({ type = "flow", name = "fuel_row", direction = "horizontal" })
  row.style.vertical_align = "center"
  row.add({ type = "label", caption = { "jatz-gui.fuel-liquid" }, tooltip = { "jatz-gui.fuel-tooltip" } })
  row.add({ type = "sprite", name = FUEL_FLUID, tooltip = { "jatz-gui.fuel-tooltip" } })
  row.add({ type = "label", name = FUEL_AMOUNT, tooltip = { "jatz-gui.fuel-tooltip" } })
  row.add({
    type = "sprite-button",
    name = FLUSH,
    style = "tool_button_red",
    sprite = "utility/trash",
    tooltip = { "jatz-gui.fuel-flush" },
  })
  fleet_gui.show_fuel(inner, entity)
end

function fleet_gui.add_freighter_slot(inner, entity)
  local freighters = inner.add({ type = "flow", name = "freighter_row", direction = "horizontal" })
  freighters.style.vertical_align = "center"
  freighters.add({
    type = "sprite-button",
    name = SLOT,
    style = "inventory_slot",
    sprite = "item/" .. logistics.freighter_for(entity),
    tooltip = { "jatz-gui.freighter-slot-tooltip" },
    -- The freighter's own tooltip, and hover events so pipette works over the slot.
    elem_tooltip = { type = "item", name = logistics.freighter_for(entity) },
    raise_hover_events = true,
  })
  freighters.add({ type = "label", name = SLOT_LABEL })
  fleet_gui.show_freighters(inner, entity)
  inner.add({ type = "label", name = "freighter_fuel" })
  fleet_gui.show_freighter_fuel(inner, entity)
  if ROLES[entity.name] == "storage" then
    show_status(freighters.add({ type = "sprite", name = STATUS, style = "status_image" }), entity)
  end
end

function fleet_gui.add_ghost_freighters(section, entity)
  local row = section.add({ type = "flow", name = "freighter_row", direction = "horizontal" })
  row.style.vertical_align = "center"
  local tooltip = { "jatz-gui.ghost-freighters-tooltip", logistics.freighter_capacity }
  row.add({ type = "label", caption = { "jatz-gui.ghost-freighters" }, tooltip = tooltip })
  local field = row.add({
    type = "textfield",
    name = GHOST_FREIGHTERS,
    text = tostring(ghost_settings.get_freighters(entity)),
    numeric = true,
    allow_decimal = false,
    allow_negative = false,
    lose_focus_on_confirm = true,
    tooltip = tooltip,
  })
  field.style.width = 80
end

function fleet_gui.show_ghost_freighters(inner, entity)
  local section = section_of(inner, SECTION_FREIGHTERS)
  local field = section and section.freighter_row and section.freighter_row[GHOST_FREIGHTERS]
  if not field then
    return
  end
  local typed_at = field.tags and field.tags.typed_at
  if typed_at and game.tick - typed_at < TYPING_TICKS then
    return
  end
  local text = tostring(ghost_settings.get_freighters(entity))
  if field.text ~= text then
    field.text = text
  end
  if typed_at then
    field.tags = {}
  end
end

local function inventory_frame_of(player)
  return player.gui.relative[INVENTORY_FRAME]
end

function fleet_gui.show_player_inventory(player, liquid)
  local old = inventory_frame_of(player)
  if old then
    old.destroy()
  end
  if not liquid or player.controller_type == defines.controllers.remote then
    return
  end
  local pockets = player.get_main_inventory()
  if not pockets then
    return
  end
  local frame = player.gui.relative.add({
    type = "frame",
    name = INVENTORY_FRAME,
    caption = { "jatz-gui.inventory" },
    tooltip = { "jatz-gui.inventory-tooltip" },
    direction = "vertical",
    anchor = {
      gui = defines.relative_gui_type.pipe_gui,
      position = defines.relative_gui_position.left,
      -- Only these depots: a vanilla storage tank must not gain this inventory.
      names = LIQUID_NAMES,
    },
  })
  local slots = frame.add({ type = "frame", style = "inside_shallow_frame", direction = "vertical" }).add({
    type = "inventory",
    name = INVENTORY,
    slots_per_row = INVENTORY_COLUMNS,
    -- A click picks the stack up or puts it down, a right-click half of it, as in a chest
    -- (LuaGuiElement inventory, Factorio 2.1.7). Shift-click and ctrl-click are handled below.
    handle_cursor_transfer = true,
    handle_cursor_split = true,
  })
  slots.inventory = pockets
end

function fleet_gui.on_text_changed(event)
  if event.element.name ~= GHOST_FREIGHTERS then
    return false
  end
  local entity = edited_depot(game.get_player(event.player_index))
  if entity and entity.type == "entity-ghost" then
    ghost_settings.set_freighters(entity, tonumber(event.text) or 0)
    event.element.tags = { typed_at = game.tick }
  end
  return true
end

function fleet_gui.on_confirmed(event)
  if event.element.name ~= GHOST_FREIGHTERS then
    return false
  end
  local entity = edited_depot(game.get_player(event.player_index))
  if entity and entity.type == "entity-ghost" then
    event.element.text = tostring(ghost_settings.get_freighters(entity))
  end
  return true
end

-- The freighter slot clicked: put freighters in from the cursor, or take them out.
function fleet_gui.on_click(event)
  if event.element.name == FLUSH then
    local entity = opened_depot(game.get_player(event.player_index))
    if entity and logistics.flush_fuel(entity) then
      fleet_gui.show_fuel(event.element.parent.parent, entity)
    end
    return true
  end
  if event.element.name ~= SLOT then
    return false
  end
  local player = game.get_player(event.player_index)
  local entity = opened_depot(player)
  local cursor = player.cursor_stack
  if not (entity and cursor) then
    return true
  end
  local right = event.button == defines.mouse_button_type.right
  local ghost = player.cursor_ghost
  local ghost_name = ghost and (type(ghost.name) == "string" and ghost.name or ghost.name.name)
  if ghost_name == logistics.freighter_for(entity) then
    -- A freighter ghost in the cursor: robots bring them, of its quality.
    local grade = ghost.quality and (type(ghost.quality) == "string" and ghost.quality or ghost.quality.name) or nil
    logistics.request_freighters(entity, right and 1 or nil, grade)
  elseif player.controller_type == defines.controllers.remote then
    -- Remote view: no items move by hand from afar. Robots do it: right-click has them take the
    -- slot's freighters away (or cancels that), a click cancels freighters requested.
    if cursor.valid_for_read then
      return true
    elseif right then
      local _, removing = logistics.requested_freighters(entity)
      if removing > 0 then
        logistics.cancel_freighter_removal(entity)
      else
        logistics.remove_freighters(entity)
      end
    else
      logistics.cancel_freighter_requests(entity)
    end
  elseif event.shift then
    logistics.take_freighters(entity, nil, nil, player.get_main_inventory())
  elseif cursor.valid_for_read then
    account_carried(player, function()
      logistics.put_freighters(entity, cursor, right and 1 or nil)
    end)
  else
    local in_slot = logistics.freighter_counts(entity)
    logistics.take_freighters(entity, cursor, right and math.ceil(in_slot / 2) or nil)
  end
  fleet_gui.show_freighters(event.element.parent.parent, entity)
  return true
end

-- Which players have the pointer over the freighter slot, for pipette.
function fleet_gui.on_hover(event)
  if event.element.name == SLOT then
    storage.slot_hovered = storage.slot_hovered or {}
    storage.slot_hovered[event.player_index] = true
  end
end

function fleet_gui.on_leave(event)
  if event.element.name == SLOT and storage.slot_hovered then
    storage.slot_hovered[event.player_index] = nil
  end
end

-- Pipette over the freighter slot: a freighter from the inventory, or its ghost if there is none
-- (as in remote view), like pipette over any inventory slot.
function fleet_gui.on_pipette(event)
  local player = game.get_player(event.player_index)
  local entity = storage.slot_hovered and storage.slot_hovered[event.player_index] and opened_depot(player)
  if entity then
    player.pipette(prototypes.item[logistics.freighter_for(entity)], nil, true)
  end
end

-- Freighters shift-clicked or ctrl-clicked in the inventory beside a liquid depot go into its
-- slot. Other items stay: a liquid depot has no chest to put them in. A click that picks a stack
-- up is done by the inventory widget (handle_cursor_transfer / handle_cursor_split).
function fleet_gui.on_inventory_action(event)
  local element = event.element
  if not (element and element.valid and element.name == INVENTORY) then
    return
  end
  local mode
  if event.action == defines.inventory_actions.stack_transfer then
    mode = "stack"
  elseif event.action == defines.inventory_actions.stack_split then
    mode = "half-stack"
  elseif event.action == defines.inventory_actions.inventory_transfer then
    mode = "all"
  elseif event.action == defines.inventory_actions.inventory_split then
    mode = "half"
  else
    return
  end
  local player = game.get_player(event.player_index)
  local entity = player and opened_depot(player, true)
  if not (entity and LIQUID[entity.name]) then
    return
  end
  local pockets = element.inventory
  local clicked = pockets and pockets[event.slot]
  if not (clicked and clicked.valid_for_read and clicked.name == logistics.freighter_for(entity)) then
    return
  end
  local function give(stack, limit)
    return logistics.put_freighters(entity, stack, limit)
  end
  account_carried(player, function()
    if mode == "stack" then
      give(clicked)
    elseif mode == "half-stack" then
      give(clicked, math.ceil(clicked.count / 2))
    else
      local total = 0
      for index = 1, #pockets do
        local stack = pockets[index]
        if stack.valid_for_read and stack.name == logistics.freighter_for(entity) then
          total = total + stack.count
        end
      end
      local left = mode == "half" and math.ceil(total / 2) or total
      for index = 1, #pockets do
        if left <= 0 then
          break
        end
        local stack = pockets[index]
        if stack.valid_for_read and stack.name == logistics.freighter_for(entity) then
          left = left - give(stack, left)
        end
      end
    end
  end)
  local frame = frame_of(player)
  if frame then
    fleet_gui.show_freighters(frame.children[1], entity)
  end
end

return fleet_gui
