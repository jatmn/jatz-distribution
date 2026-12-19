-- SPDX-License-Identifier: LGPL-3.0-only
-- A sampled command center, shared by connected viewers. Inventory work is spread across ticks;
-- only one bounded page is rendered per tick. No snapshots survive the last connected viewer.
local logistics = require("scripts.logistics")
local roads = require("scripts.road-tiles")
local ledger = require("scripts.promises")
local mining_depot = require("scripts.loading-zone").mining_depot
local quality = require("scripts.quality")
local network_gui = {}
local SHORTCUT, FRAME = "jatz-network", "jatz_network_frame"
local CLOSE, PIN, SURFACE = "jatz_network_close", "jatz_network_pin", "jatz_network_surface"
local TABS, FILTER = "jatz_network_tabs", "jatz_network_filter"
local PREVIOUS, NEXT = "jatz_network_previous", "jatz_network_next"
local DEPOT_PREFIX = "jatz_network_depot_"
-- Seven single-line rows fit the window without scrolling at the default UI scale.
local INTERVAL, PER_TICK, PAGE_SIZE = 300, 8, 7
local ROLES = {
  item = { "provider", "request", "buffer", "storage" },
  fluid = { "provider", "request", "buffer" },
}
local CONTENT_WIDTH, ROW_WIDTH, CHIP_ICON_SIZE, NEED_WIDTH = 868, 852, 20, 92
-- Each role spans a stock column and a depot-count column; every number has its own fixed,
-- right-aligned column so values line up from row to row whatever their width.
local RESOURCE_COL_WIDTH, RESOURCE_SIZE, HEADER_DEPOT_SIZE, STOCK_WIDTH, COUNT_WIDTH, GAP = 176, 24, 18, 68, 56, 8
local ROLE_WIDTH = STOCK_WIDTH + COUNT_WIDTH + GAP
-- Bumped whenever the window's element tree changes, so a window saved by an older build rebuilds.
local LAYOUT = 11
network_gui.shortcut = SHORTCUT
-- Compact summary chip order: item depots (with storage), fuel, liquid depots, then optional mods.
local KINDS = {
  "jatz-provider-depot",
  "jatz-request-depot",
  "jatz-buffer-depot",
  "jatz-storage-depot",
  "jatz-fuel-depot",
  "jatz-liquid-provider-depot",
  "jatz-liquid-request-depot",
  "jatz-liquid-buffer-depot",
}
do
  local listed, others = {}, {}
  for _, name in ipairs(KINDS) do
    listed[name] = true
  end
  for name in pairs(logistics.depots) do
    if not listed[name] then
      others[#others + 1] = name
    end
  end
  table.sort(others)
  for _, name in ipairs(others) do
    KINDS[#KINDS + 1] = name
  end
end

local function new_counts()
  return { freighters = 0, active = 0, depots = {}, items = {} }
end

local function role_counts()
  return { held = 0, depots = 0, offered = 0, offers = 0, requested = 0, target = 0, missing = 0, grades = {} }
end

local EMPTY_COUNTS = role_counts()
local COUNT_FIELDS = { "held", "depots", "offered", "offers", "requested", "target", "missing" }

local function merge_counts(target, source)
  for _, field in ipairs(COUNT_FIELDS) do
    target[field] = target[field] + source[field]
  end
  for grade, amount in pairs(source.grades) do
    target.grades[grade] = (target.grades[grade] or 0) + amount
  end
end

local function depot_bucket(name)
  return name == mining_depot and "mining" or logistics.depots[name]
end

local function selected_depots(excluded)
  local selected = { item = {}, fluid = {} }
  for _, name in ipairs(KINDS) do
    local bucket = depot_bucket(name)
    if bucket ~= "fuel" and not excluded[name] then
      selected[logistics.liquid[name] and "fluid" or "item"][bucket] = true
    end
  end
  return selected
end

local function show_role(selected, role)
  return selected[role] == true or (role == "provider" and selected.mining == true)
end

local function shown_role(item, selected, role)
  local regular = selected[role] and item[role]
  local mining = role == "provider" and selected.mining and item.mining
  if regular and mining then
    local combined = role_counts()
    merge_counts(combined, regular)
    merge_counts(combined, mining)
    return combined
  end
  return regular or mining or EMPTY_COUNTS
end

-- Read each depot once. Stored fluid in parked freighters is held, but cannot be offered to
-- another depot. Configured requests count even when paused; missing counts active demand only.
local function count_depot(counts, depot)
  local entity = depot.entity
  local role = depot.role
  local surface = counts.surfaces[entity.surface_index]
  if not surface then
    surface = new_counts()
    counts.surfaces[entity.surface_index] = surface
  end
  local home, out = 0, 0
  if logistics.fleet[entity.name] then
    home, out = logistics.freighter_counts(entity)
  end
  local resources = {}
  local function resource(name)
    if not resources[name] then
      resources[name] = role_counts()
    end
    return resources[name]
  end
  if role ~= "fuel" then
    local on = not entity.to_be_deconstructed() and logistics.enabled(depot)
    local offers = role ~= "request" and on and logistics.enabled(depot, true)
    if depot.fluid then
      for name, amount in pairs(entity.get_fluid_contents()) do
        local r = resource(name)
        r.held = r.held + amount
        if offers then
          r.offered = math.max(0, ledger.available(depot, name))
        end
      end
      local reserve = depot.reserve
      if reserve and reserve.amount > 0 then
        local r = resource(reserve.name)
        r.held = r.held + reserve.amount
      end
    else
      for _, item in ipairs(logistics.inventory(entity).get_contents()) do
        local r, grade = resource(item.name), item.quality or "normal"
        r.held = r.held + item.count
        r.grades[grade] = (r.grades[grade] or 0) + item.count
        if offers then
          r.offered = r.offered + math.max(0, ledger.available(depot, quality.key(item.name, grade)))
        end
      end
    end
    local request = depot.request
    if (role == "request" or role == "buffer") and request and request.count > 0 then
      local r = resource(request.item)
      r.requested, r.target = 1, request.count
      r.missing = on and logistics.missing(depot) or 0
    end
  end
  local bucket = depot_bucket(entity.name)
  local kind = depot.fluid and "fluid" or "item"
  for _, r in pairs(resources) do
    r.depots = r.held > 0 and 1 or 0
    r.offers = r.offered >= 1 and 1 or 0
  end
  for _, total in ipairs({ counts.all, surface }) do
    total.depots[entity.name] = (total.depots[entity.name] or 0) + 1
    total.freighters, total.active = total.freighters + home + out, total.active + out
    if depot.maglev then
      total.trusses = (total.trusses or 0) + home + out
    end
    for name, r in pairs(resources) do
      local key = kind .. "/" .. name
      local item = total.items[key]
      if not item then
        item = { type = kind, name = name, provider = role_counts(), request = role_counts(), buffer = role_counts() }
        total.items[key] = item
      end
      if not item[bucket] then
        item[bucket] = role_counts()
      end
      merge_counts(item[bucket], r)
    end
  end
end
-- A surface's name as players know it: its planet's, or its space platform's.
local function surface_caption(surface)
  local platform = surface.platform
  if platform then
    return platform.name
  end
  local planet = surface.planet
  if planet then
    return { "", "[planet=" .. planet.name .. "] ", planet.prototype.localised_name }
  end
  return surface.localised_name or surface.name
end

local function frame_of(player)
  return player.gui.screen[FRAME]
end

local function close(player)
  local frame = frame_of(player)
  if frame then
    frame.destroy()
  end
  if storage.network_gui then
    storage.network_gui[player.index] = nil
  end
  player.set_shortcut_toggled(SHORTCUT, false)
  if not (storage.network_gui and next(storage.network_gui)) then
    storage.network_scan, storage.network_data, storage.network_next, storage.network_viewer = nil, nil, nil, nil
  end
end

local function amount(number)
  return tostring(math.floor(number))
end

-- Short like the game's own slot counts (63.8k, 190k, 1.2M); the exact amount is in the tooltip.
-- Zero is a dash, so the numbers that matter stand out.
local function short(number)
  number = math.floor(number)
  if number == 0 then
    return "–"
  elseif number < 10000 then
    return tostring(number)
  end
  for _, unit in ipairs({ { 1e9, "G" }, { 1e6, "M" }, { 1e3, "k" } }) do
    if number >= unit[1] then
      local value = number / unit[1]
      if value < 100 then
        value = math.floor(value * 10) / 10
        return (value % 1 == 0 and string.format("%d", value) or string.format("%.1f", value)) .. unit[2]
      end
      return string.format("%d", math.floor(value)) .. unit[2]
    end
  end
end

local function held_tooltip(r)
  local tip = { "", { "jatz-network.held-tooltip", amount(r.held), r.depots } }
  local grades = {}
  for grade in pairs(r.grades) do
    grades[#grades + 1] = grade
  end
  table.sort(grades)
  for _, grade in ipairs(grades) do
    -- Nest instead of exceeding LocalisedString's parameter limit with modded qualities.
    tip = { "", tip, "\n", quality.icon(grade), " ", amount(r.grades[grade]) }
  end
  return tip
end

-- A window saved by an earlier build of the same version can still have another hierarchy.
-- Rebuilds it, which draws the cached snapshot; every write to the window's elements checks first.
local function rebuilt(player, frame)
  if frame.tags.layout ~= LAYOUT then
    network_gui.open(player)
    return true
  end
  return false
end

local function sync_picker(inner)
  local tabs = inner and inner[TABS]
  local controls = inner and inner.controls
  if not (tabs and controls and controls.jatz_network_item and controls.jatz_network_fluid) then
    return
  end
  local kind = tabs.selected_tab_index == 2 and "fluid" or "item"
  controls.jatz_network_item.visible = kind == "item"
  controls.jatz_network_fluid.visible = kind == "fluid"
end

local function update_columns(inner, excluded)
  local selected = selected_depots(excluded)
  for kind, roles in pairs(ROLES) do
    local content = inner[TABS][kind .. "_content"]
    local headers, columns = content.header_frame.headers, content.header_frame.columns
    for _, role in ipairs(roles) do
      local visible = show_role(selected[kind], role)
      headers[role].visible = visible
      columns[role .. "_stock"].visible, columns[role .. "_count"].visible = visible, visible
      for _, group in ipairs(content.resource_rows.children) do
        group.cells[role .. "_stock"].visible, group.cells[role .. "_count"].visible = visible, visible
      end
    end
    local demand = selected[kind].request == true or selected[kind].buffer == true
    headers.needed.visible, columns.needed.visible = demand, demand
    for _, group in ipairs(content.resource_rows.children) do
      group.cells.needed.visible = demand
    end
  end
end

local function depot_caption(name, count)
  return "[entity=" .. name .. "] " .. count
end

local function show(player, frame, counts)
  if rebuilt(player, frame) then
    return
  end
  local state, inner = storage.network_gui[player.index], frame.inner
  -- Surfaces in the drop-down: those where the force has depots, in the order they were made.
  local listed = {}
  for index in pairs(counts.surfaces) do
    local surface = game.surfaces[index]
    if surface and surface.valid then
      listed[#listed + 1] = index
    end
  end
  table.sort(listed)
  local selected
  local items = { { "jatz-network.all-surfaces" } }
  -- The surfaces and platform names listed, to tell when the drop-down's items change.
  local keys = {}
  for position, index in ipairs(listed) do
    local surface = game.surfaces[index]
    items[#items + 1] = surface_caption(surface)
    keys[position] = index .. ":" .. (surface.platform and surface.platform.name or "")
    if index == state.surface then
      selected = position + 1
    end
  end
  local key = table.concat(keys, ",")
  -- Keep the choice if a shared snapshot predates this surface's first depot. Render all
  -- surfaces until it appears; choosing All surfaces explicitly still clears state.surface.
  local dropdown = inner.controls[SURFACE]
  dropdown.visible = #listed > 1 or script.active_mods["space-age"] ~= nil
  -- Set again only when the surfaces change, so a list a player has open stays open.
  if state.key ~= key then
    dropdown.items = items
    state.key = key
  end
  state.listed = listed
  dropdown.selected_index = selected or 1
  local shown = state.surface and counts.surfaces[state.surface] or counts.all

  local overview = inner.overview
  local freighters = overview.freighters
  local fleet = freighters.fleet
  local magnetic = roads.enabled and shown.trusses and shown.trusses > 0 and shown.trusses == shown.freighters
  fleet.freighter_icon.sprite = "item/" .. (magnetic and roads.truss or logistics.freighter)
  fleet.total.caption = tostring(shown.freighters)
  freighters.on_road.count.caption = tostring(shown.active)
  local depots = overview.depot_summary.depots
  for _, name in ipairs(KINDS) do
    local summary = depots[DEPOT_PREFIX .. name]
    if summary then
      local total = shown.depots[name] or 0
      local caption = depot_caption(name, total)
      if summary.caption ~= caption then
        local tooltip_key = depot_bucket(name) == "fuel" and "depot-tooltip" or "depot-filter-tooltip"
        summary.caption = caption
        summary.tooltip = { "jatz-network." .. tooltip_key, prototypes.entity[name].localised_name, total }
      end
    end
  end

  local paging, tabs = inner.paging, inner[TABS]
  paging.snapshot.caption = { "jatz-network.snapshot", math.floor((game.tick - counts.tick) / 60) }
  local kind = tabs.selected_tab_index == 2 and "fluid" or "item"
  sync_picker(inner)
  local content = tabs[kind .. "_content"]
  local rows = {}
  local totals = { item = 0, fluid = 0 }
  local depot_types = selected_depots(state.excluded)
  for _, item in pairs(shown.items) do
    local held, requests, missing = 0, 0, 0
    for bucket in pairs(depot_types[item.type]) do
      local r = item[bucket]
      if r then
        held, requests, missing = held + r.held, requests + r.requested, missing + r.missing
      end
    end
    if held >= 1 or requests > 0 then
      totals[item.type] = totals[item.type] + 1
      if
        item.type == kind
        and (not state[kind] or item.name == state[kind])
        and (
          state.filter == 1
          or (state.filter == 2 and missing >= 1)
          or (state.filter == 3 and requests == 0 and held >= 1)
        )
      then
        rows[#rows + 1] = { item = item, missing = missing }
      end
    end
  end
  for _, t in ipairs({ "item", "fluid" }) do
    tabs[t .. "_tab"].badge_text = tostring(totals[t])
  end
  table.sort(rows, function(a, b)
    if a.missing ~= b.missing then
      return a.missing > b.missing
    end
    return a.item.name < b.item.name
  end)
  local pages = math.max(1, math.ceil(#rows / PAGE_SIZE))
  state.page = math.min(state.page or 1, pages)
  paging.page_label.caption = { "jatz-network.page", state.page, pages }
  paging[PREVIOUS].enabled, paging[NEXT].enabled = state.page > 1, state.page < pages
  content.no_items.visible = #rows == 0
  local resource_rows = content.resource_rows
  for index = 1, PAGE_SIZE do
    local group = resource_rows["row_" .. index]
    local entry = rows[(state.page - 1) * PAGE_SIZE + index]
    group.visible = entry ~= nil
    if entry then
      local item, row = entry.item, group.cells
      local prototype = prototypes[item.type][item.name]
      local cell = row.resource_cell
      local resource, name_label = cell.resource_icon, cell.resource_name
      local resource_tip = { "", prototype.localised_name or item.name, "\n", { "jatz-network.resource-tooltip" } }
      resource.sprite, resource.tooltip = item.type .. "/" .. item.name, resource_tip
      name_label.caption, name_label.tooltip = prototype.localised_name or item.name, resource_tip
      local roles = depot_types[kind]
      for _, role in ipairs(ROLES[kind]) do
        local stock = row[role .. "_stock"]
        if stock.visible then
          local r = shown_role(item, roles, role)
          stock.caption, stock.tooltip = short(r.held), held_tooltip(r)
          local count = row[role .. "_count"]
          if role == "provider" or role == "storage" then
            count.caption = short(r.depots)
            count.tooltip = { "jatz-network.offering-tooltip", r.depots, r.offers, amount(r.offered) }
          else
            count.caption = short(r.requested)
            local tip =
              { "jatz-network.requesting-tooltip", r.requested, amount(r.target), amount(r.missing), r.depots }
            count.tooltip = role == "buffer"
                and { "jatz-network.buffer-requesting-tooltip", tip, r.offers, amount(r.offered) }
              or tip
          end
        end
      end
      local needed, missing = row.needed, entry.missing
      if needed.visible then
        needed.caption = short(missing)
        needed.style.font_color = missing >= 1 and { 1, 0.75, 0.3 } or { 0.7, 0.7, 0.7 }
        needed.tooltip = {
          "",
          roles.request and { "jatz-network.needed-requesters", amount(item.request.missing) } or "",
          roles.buffer and { "jatz-network.needed-buffers", amount(item.buffer.missing) } or "",
          "\n",
          { "jatz-network.needed-tooltip" },
        }
      end
    end
  end
  state.shown = counts.tick
  state.age = math.floor((game.tick - counts.tick) / 60)
end

local function show_cached(player)
  local counts = storage.network_data and storage.network_data[player.force.index]
  local frame = frame_of(player)
  if counts and counts.layout == LAYOUT and frame then
    show(player, frame, counts)
  end
end

local function label(parent, caption, width)
  local e = parent.add({ type = "label", caption = caption })
  e.style.width = width
  return e
end

-- Headers and rows share exactly the same columns, insets and spacing. Reserve the remaining
-- 16 px of the content width for the scrollbar instead of letting it shift the numbers.
local function resource_grid(parent, name)
  local grid = parent.add({ type = "flow", name = name, direction = "horizontal" })
  grid.style.width, grid.style.padding = ROW_WIDTH, { 4, 8 }
  grid.style.horizontal_spacing, grid.style.vertical_align = GAP, "center"
  return grid
end

-- A fixed-width, right-aligned number column: values line up whatever their width.
local function number(parent, name, width, font)
  local e = parent.add({ type = "label", name = name })
  e.style.width, e.style.horizontal_align = width, "right"
  e.style.font = font
  return e
end

-- Opens on the surface the player looks at: where they stand, or the planet or platform they view
-- in remote view (LuaPlayer::surface; physical_surface is where they stand). "All surfaces" when
-- the force has no depots there. A rebuild keeps the window's surface choice and pin.
function network_gui.open(player)
  local old = frame_of(player)
  local previous = storage.network_gui and storage.network_gui[player.index]
  local pinned = old and previous and previous.pinned or nil
  local surface = player.surface.index
  if old and previous then
    surface = previous.surface -- nil is an explicit All surfaces choice.
  end
  if old then
    old.destroy()
  end
  storage.network_gui = storage.network_gui or {}
  local excluded = old and previous and previous.excluded or {}
  storage.network_gui[player.index] =
    { filter = 1, page = 1, force = player.force.index, surface = surface, pinned = pinned, excluded = excluded }
  local frame =
    player.gui.screen.add({ type = "frame", name = FRAME, direction = "vertical", tags = { layout = LAYOUT } })
  frame.auto_center = true
  local titlebar = frame.add({ type = "flow", direction = "horizontal" })
  titlebar.drag_target = frame
  titlebar.add({
    type = "label",
    caption = { "jatz-network.title" },
    style = "frame_title",
    ignored_by_interaction = true,
  })
  local handle =
    titlebar.add({ type = "empty-widget", style = "draggable_space_header", ignored_by_interaction = true })
  handle.style.height = 24
  handle.style.horizontally_stretchable = true
  -- Pinned, the window is not the player's opened GUI, so E, Esc and opening another GUI leave it.
  titlebar.add({
    type = "sprite-button",
    name = PIN,
    style = "frame_action_button",
    sprite = "utility/track_button_white",
    tooltip = { "jatz-network.pin-tooltip" },
    toggled = pinned == true,
  })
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

  local controls = inner.add({
    type = "frame",
    name = "controls",
    style = "subheader_frame",
    direction = "horizontal",
  })
  controls.style.horizontally_stretchable = true
  controls.style.width = CONTENT_WIDTH
  local surface_drop = controls.add({ type = "drop-down", name = SURFACE })
  surface_drop.style.width = 180
  surface_drop.style.right_margin = 6
  local filter_drop = controls.add({
    type = "drop-down",
    name = FILTER,
    items = {
      { "jatz-network.filter-all" },
      { "jatz-network.filter-needs" },
      { "jatz-network.filter-idle" },
    },
    selected_index = 1,
  })
  filter_drop.style.horizontally_stretchable = true
  filter_drop.style.right_margin = 6
  for _, kind in ipairs({ "item", "fluid" }) do
    local chooser = controls.add({
      type = "choose-elem-button",
      name = "jatz_network_" .. kind,
      elem_type = kind,
      tooltip = { "jatz-network.find-resource-tooltip" },
      visible = kind == "item",
    })
    chooser.style.size = 28
  end

  local overview = inner.add({
    type = "flow",
    name = "overview",
    direction = "horizontal",
  })
  overview.style.width = CONTENT_WIDTH
  overview.style.padding = { 6, 10 }
  overview.style.horizontal_spacing = 6
  overview.style.vertical_align = "center"
  local freighters = overview.add({
    type = "frame",
    name = "freighters",
    style = "inside_deep_frame",
    direction = "horizontal",
  })
  freighters.style.padding = { 3, 8 }
  freighters.style.vertical_align = "center"
  local fleet = freighters.add({ type = "flow", name = "fleet", direction = "horizontal" })
  fleet.style.vertical_align = "center"
  fleet.style.horizontal_spacing = 5
  fleet.style.right_margin = 6
  fleet.add({
    type = "sprite",
    name = "freighter_icon",
    sprite = "item/jatz-quinityn-freighter",
    resize_to_sprite = false,
    tooltip = { "jatz-network.freighters-tooltip" },
  }).style.size =
    CHIP_ICON_SIZE
  local total_label =
    fleet.add({ type = "label", name = "total", caption = "…", tooltip = { "jatz-network.freighters-tooltip" } })
  total_label.style.font = "default-semibold"
  total_label.style.font_color = { 1, 0.9, 0.75 }
  local sep = freighters.add({ type = "label", caption = "·" })
  sep.style.font_color = { 0.6, 0.6, 0.6 }
  sep.style.right_margin = 6
  local active = freighters.add({ type = "flow", name = "on_road", direction = "horizontal" })
  active.style.vertical_align = "center"
  active.style.horizontal_spacing = 4
  local marker = active.add({ type = "flow", name = "marker", direction = "horizontal" })
  marker.style.size = 12
  marker.style.horizontal_align, marker.style.vertical_align = "center", "center"
  marker.add({
    type = "sprite",
    sprite = "utility/status_working",
    resize_to_sprite = false,
    tooltip = { "jatz-network.active-tooltip" },
  }).style.size =
    8
  local active_count =
    active.add({ type = "label", name = "count", caption = "…", tooltip = { "jatz-network.active-tooltip" } })
  active_count.style.font = "default-semibold"
  active.add({ type = "label", caption = { "jatz-network.active" }, tooltip = { "jatz-network.active-tooltip" } })

  local overview_spacer = overview.add({ type = "empty-widget" })
  overview_spacer.style.horizontally_stretchable = true

  local depot_summary = overview.add({
    type = "flow",
    name = "depot_summary",
    direction = "horizontal",
  })
  depot_summary.style.vertical_align = "center"
  local depots = depot_summary.add({ type = "flow", name = "depots", direction = "horizontal" })
  depots.style.horizontal_spacing = 4
  depots.style.vertical_align = "center"
  for _, name in ipairs(KINDS) do
    local prototype = prototypes.entity[name]
    if prototype then
      local spec = {
        type = "label",
        name = DEPOT_PREFIX .. name,
        caption = depot_caption(name, "…"),
        tooltip = prototype.localised_name,
      }
      if depot_bucket(name) ~= "fuel" then
        spec.type, spec.toggled = "button", not excluded[name]
      end
      local summary = depots.add(spec)
      summary.style.minimal_width, summary.style.height, summary.style.padding = 0, 28, { 2, 5 }
      summary.style.font = "default-semibold"
    end
  end

  local overview_line = inner.add({ type = "line", direction = "horizontal" })
  overview_line.style.width = CONTENT_WIDTH

  local tabs = inner.add({ type = "tabbed-pane", name = TABS, style = "tabbed_pane_with_no_side_padding" })
  tabs.style.top_margin = 6
  for _, kind in ipairs({ "item", "fluid" }) do
    local tab = tabs.add({ type = "tab", name = kind .. "_tab", caption = { "jatz-network." .. kind .. "s" } })
    local content = tabs.add({ type = "flow", name = kind .. "_content", direction = "vertical" })
    content.style.width = CONTENT_WIDTH
    content.style.vertical_spacing = 0
    local header_frame = content.add({
      type = "frame",
      name = "header_frame",
      style = "inside_deep_frame",
      direction = "vertical",
    })
    header_frame.style.width = CONTENT_WIDTH
    -- Two header lines: each role's depot icon and name over its pair of columns, then what each
    -- column counts. Rows below hold resource icon + name and aligned numbers in these exact columns.
    local picker = resource_grid(header_frame, "headers")
    picker.style.bottom_padding = 1
    local res_heading = label(picker, { "jatz-network.resource" }, RESOURCE_COL_WIDTH)
    res_heading.style.font = "default-semibold"
    res_heading.style.font_color = { 1, 0.9, 0.75 }
    for _, role in ipairs(ROLES[kind]) do
      local heading = picker.add({ type = "flow", name = role, direction = "horizontal" })
      heading.style.width, heading.style.horizontal_align = ROLE_WIDTH, "center"
      heading.style.vertical_align, heading.style.horizontal_spacing = "center", 4
      heading.add({
        type = "sprite",
        resize_to_sprite = false,
        sprite = "entity/jatz-" .. (kind == "fluid" and "liquid-" or "") .. role .. "-depot",
        tooltip = { "jatz-network." .. role },
      }).style.size =
        HEADER_DEPOT_SIZE
      heading.add({ type = "label", caption = { "jatz-network." .. role } }).style.font = "default-semibold"
    end
    local needed_heading = number(picker, "needed", NEED_WIDTH, "default-semibold")
    needed_heading.caption, needed_heading.tooltip =
      { "jatz-network.needed" }, { "jatz-network.needed-heading-tooltip" }
    needed_heading.style.font_color = { 1, 0.9, 0.75 }

    local columns = resource_grid(header_frame, "columns")
    columns.style.top_padding = 0
    columns.add({ type = "empty-widget" }).style.width = RESOURCE_COL_WIDTH
    for _, role in ipairs(ROLES[kind]) do
      local stock = number(columns, role .. "_stock", STOCK_WIDTH, "default-semibold")
      stock.caption, stock.tooltip = { "jatz-network.stock" }, { "jatz-network.stock-tooltip" }
      stock.style.font_color = { 0.8, 0.8, 0.8 }
      local count = number(columns, role .. "_count", COUNT_WIDTH, "default-semibold")
      local caption = (role == "provider" or role == "storage") and "depots" or "requests"
      count.caption, count.tooltip = { "jatz-network." .. caption }, { "jatz-network." .. caption .. "-tooltip" }
      count.style.font_color = { 0.8, 0.8, 0.8 }
    end
    columns.add({ type = "empty-widget", name = "needed" }).style.width = NEED_WIDTH

    local empty_label = content.add({ type = "label", name = "no_items", caption = { "jatz-network.no-items" } })
    empty_label.style.padding = { 8, 12 }
    local pane = content.add({ type = "scroll-pane", name = "resource_rows", style = "naked_scroll_pane" })
    -- No height cap: the pane fits a whole page, so no row is ever cut off behind a scrollbar.
    pane.style.width, pane.style.padding = CONTENT_WIDTH, 0
    for index = 1, PAGE_SIZE do
      local group = pane.add({ type = "flow", name = "row_" .. index, direction = "vertical", visible = false })
      group.style.vertical_spacing = 0
      local row = resource_grid(group, "cells")
      local cell = row.add({ type = "flow", name = "resource_cell", direction = "horizontal" })
      cell.style.width = RESOURCE_COL_WIDTH
      cell.style.vertical_align = "center"
      cell.style.horizontal_spacing = 6
      cell.add({ type = "sprite", name = "resource_icon", resize_to_sprite = false }).style.size = RESOURCE_SIZE
      local name_label = cell.add({ type = "label", name = "resource_name" })
      name_label.style.font = "default-semibold"
      name_label.style.maximal_width = RESOURCE_COL_WIDTH - RESOURCE_SIZE - 8
      for _, role in ipairs(ROLES[kind]) do
        number(row, role .. "_stock", STOCK_WIDTH, "default-semibold")
        local cnt = number(row, role .. "_count", COUNT_WIDTH, "default")
        cnt.style.font_color = { 0.78, 0.78, 0.78 }
      end
      number(row, "needed", NEED_WIDTH, "default-semibold")
      local separator = group.add({ type = "line", name = "separator", direction = "horizontal" })
      separator.style.width = ROW_WIDTH
      separator.style.top_margin, separator.style.bottom_margin = 1, 1
    end
    tabs.add_tab(tab, content)
  end
  tabs.selected_tab_index = 1
  update_columns(inner, excluded)

  local paging = inner.add({
    type = "frame",
    name = "paging",
    style = "repeated_subheader_frame",
    direction = "horizontal",
  })
  paging.style.horizontally_stretchable = true
  paging.style.width = CONTENT_WIDTH
  paging.style.vertical_align = "center"
  local prev_button = paging.add({
    type = "sprite-button",
    name = PREVIOUS,
    style = "tool_button",
    sprite = "utility/backward_arrow",
    tooltip = { "jatz-network.previous" },
    enabled = false,
  })
  prev_button.style.size = 24
  prev_button.style.right_margin = 8
  local page_label = paging.add({ type = "label", name = "page_label", caption = { "jatz-network.page", 1, 1 } })
  page_label.style.right_margin = 8
  paging.add({
    type = "sprite-button",
    name = NEXT,
    style = "tool_button",
    sprite = "utility/forward_arrow",
    tooltip = { "jatz-network.next" },
    enabled = false,
  }).style.size =
    24
  local paging_spacer = paging.add({ type = "empty-widget" })
  paging_spacer.style.horizontally_stretchable = true
  paging.add({
    type = "label",
    name = "snapshot",
    style = "subheader_right_aligned_label",
    caption = { "jatz-network.loading" },
    tooltip = { "jatz-network.snapshot-tooltip" },
  })
  show_cached(player)
  if not pinned then
    player.opened = frame
  end
  player.set_shortcut_toggled(SHORTCUT, true)
end
-- The shortcut: opens the window, or closes it if open. Returns whether it was ours.
function network_gui.on_lua_shortcut(event)
  if event.prototype_name ~= SHORTCUT then
    return false
  end
  local player = game.get_player(event.player_index)
  if player then
    if frame_of(player) then
      close(player)
    else
      network_gui.open(player)
    end
  end
  return true
end

-- The window closed (E, Esc or opening something else). Returns whether it was ours. Pinning
-- raises this too, as the window stops being the opened GUI; a pinned window stays.
function network_gui.on_gui_closed(event)
  local element = event.element
  if not (element and element.valid and element.name == FRAME) then
    return false
  end
  local player = game.get_player(event.player_index)
  local state = storage.network_gui and storage.network_gui[event.player_index]
  if player and not (state and state.pinned) then
    close(player)
  end
  return true
end

-- Pinned: no longer the opened GUI. Unpinned: the opened GUI again, so E and Esc close it.
local function toggle_pin(player, button)
  local state, frame = storage.network_gui and storage.network_gui[player.index], frame_of(player)
  if not (state and frame) then
    return
  end
  state.pinned = not state.pinned or nil
  button.toggled = state.pinned == true
  if not state.pinned then
    player.opened = frame
  elseif player.opened == frame then
    player.opened = nil
  end
end

function network_gui.on_gui_click(event)
  local name = event.element.name
  local depot = name:sub(1, #DEPOT_PREFIX) == DEPOT_PREFIX and name:sub(#DEPOT_PREFIX + 1)
  local bucket = depot and depot_bucket(depot)
  local depot_filter = bucket and bucket ~= "fuel"
  if not depot_filter and name ~= CLOSE and name ~= PIN and name ~= PREVIOUS and name ~= NEXT then
    return false
  end
  local player = game.get_player(event.player_index)
  if player then
    if name == CLOSE then
      close(player)
    elseif name == PIN then
      toggle_pin(player, event.element)
    else
      local state = storage.network_gui and storage.network_gui[player.index]
      local frame = frame_of(player)
      if state and frame and not rebuilt(player, frame) then
        if depot_filter then
          local excluded = state.excluded
          excluded[depot] = not excluded[depot] or nil
          event.element.toggled = not excluded[depot]
          local viewing_fluids = frame.inner[TABS].selected_tab_index == 2
          if viewing_fluids == (logistics.liquid[depot] == true) then
            state.page = 1
          end
          update_columns(frame.inner, excluded)
        else
          state.page = math.max(1, state.page + (name == NEXT and 1 or -1))
        end
        show_cached(player)
      end
    end
  end
  return true
end

function network_gui.on_gui_selection_state_changed(event)
  local element = event.element
  if element.name ~= SURFACE and element.name ~= FILTER and element.name ~= TABS then
    return false
  end
  local player = game.get_player(event.player_index)
  local state = storage.network_gui and storage.network_gui[event.player_index]
  if player and state then
    state.page = 1
    if element.name == SURFACE then
      state.surface = state.listed and state.listed[element.selected_index - 1]
    elseif element.name == FILTER then
      state.filter = element.selected_index
    elseif element.name == TABS then
      local frame = frame_of(player)
      if frame and not rebuilt(player, frame) then
        sync_picker(frame.inner)
      end
    end
    show_cached(player)
  end
  return true
end

function network_gui.on_gui_elem_changed(event)
  local name = event.element.name
  local kind = name == "jatz_network_item" and "item" or name == "jatz_network_fluid" and "fluid"
  if not kind then
    return false
  end
  local player = game.get_player(event.player_index)
  local state = storage.network_gui and storage.network_gui[event.player_index]
  if player and state then
    state[kind], state.page = event.element.elem_value, 1
    show_cached(player)
  end
  return true
end

function network_gui.on_player_changed_force(event)
  local player = game.get_player(event.player_index)
  if player and frame_of(player) then
    network_gui.open(player)
  end
end

function network_gui.on_configuration_changed()
  storage.network_scan, storage.network_data, storage.network_next, storage.network_viewer = nil, nil, nil, nil
  for index in pairs(storage.network_gui or {}) do
    local player = game.get_player(index)
    if player and player.valid and frame_of(player) then
      network_gui.open(player)
    end
  end
end

-- A snapshot ID list is cheap Lua work; expensive inventory/condition/demand reads are capped
-- across ALL forces, not per player. IDs tolerate deletion/replacement during collection. The
-- stored cursor and partial sums survive save/load and multiplayer joins deterministically.
function network_gui.refresh(tick)
  if not (storage.network_gui and next(storage.network_gui)) then
    return
  end
  tick = tick or game.tick
  local forces, viewers = {}, {}
  for index, state in pairs(storage.network_gui) do
    local player = game.get_player(index)
    if not (player and player.valid) then
      storage.network_gui[index] = nil
    elseif not frame_of(player) then
      close(player)
    elseif player.connected then
      forces[player.force.index] = true
      viewers[#viewers + 1] = player
      if state.force ~= player.force.index then
        network_gui.open(player)
      end
    end
  end
  if #viewers == 0 then
    storage.network_scan, storage.network_data, storage.network_next, storage.network_viewer = nil, nil, nil, nil
    return
  end
  local data = storage.network_data or {}
  storage.network_data = data
  local missing = false
  for force in pairs(forces) do
    if not data[force] or data[force].layout ~= LAYOUT then
      data[force] = nil
      missing = true
    end
  end
  for force in pairs(data) do
    if not forces[force] then
      data[force] = nil
    end
  end
  local scan = storage.network_scan
  -- Same-version test builds can load a save without on_configuration_changed. Older
  -- snapshots and partial scans folded Storage into Providers, so collect them again.
  if scan and scan.layout ~= LAYOUT then
    scan, storage.network_scan, storage.network_next = nil, nil, nil
  end
  if not scan and (missing or tick >= (storage.network_next or 0)) then
    scan = { ids = {}, at = 1, counts = {}, layout = LAYOUT }
    for id in pairs(storage.depots or {}) do
      scan.ids[#scan.ids + 1] = id
    end
    table.sort(scan.ids)
    for force in pairs(forces) do
      scan.counts[force] = { all = new_counts(), surfaces = {} }
    end
    storage.network_scan = scan
  end
  if scan then
    for _ = 1, PER_TICK do
      local id = scan.ids[scan.at]
      if not id then
        for force, counts in pairs(scan.counts) do
          if forces[force] then
            counts.tick, counts.layout = tick, LAYOUT
            data[force] = counts
          end
        end
        storage.network_scan, storage.network_next = nil, tick + INTERVAL
        break
      end
      scan.at = scan.at + 1
      local depot = storage.depots[id]
      if depot and depot.entity.valid then
        local force = depot.entity.force.index
        if forces[force] and scan.counts[force] then
          count_depot(scan.counts[force], depot)
        end
      end
    end
  end
  -- Stagger GUI writes too: many viewers share counts but have separate engine GUI elements.
  table.sort(viewers, function(a, b)
    return a.index < b.index
  end)
  local start = 1
  for index, player in ipairs(viewers) do
    if player.index > (storage.network_viewer or 0) then
      start = index
      break
    end
  end
  for offset = 0, #viewers - 1 do
    local player = viewers[(start + offset - 1) % #viewers + 1]
    local counts = data[player.force.index]
    if counts and storage.network_gui[player.index].shown ~= counts.tick then
      show(player, frame_of(player), counts)
      storage.network_viewer = player.index
      break
    elseif counts then
      local age = math.floor((tick - counts.tick) / 60)
      local state = storage.network_gui[player.index]
      if state.age ~= age then
        local frame = frame_of(player)
        if not rebuilt(player, frame) then
          frame.inner.paging.snapshot.caption = { "jatz-network.snapshot", age }
          state.age = age
        end
        storage.network_viewer = player.index
        break
      end
    end
  end
end

function network_gui.on_player_removed(player_index)
  if storage.network_gui then
    storage.network_gui[player_index] = nil
    if next(storage.network_gui) == nil then
      storage.network_scan, storage.network_data, storage.network_next, storage.network_viewer = nil, nil, nil, nil
    end
  end
end

return network_gui
