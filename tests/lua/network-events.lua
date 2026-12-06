-- SPDX-License-Identifier: LGPL-3.0-only
-- Network command center events and production snapshots. Run by control-events.lua.
return function(h)
  local check, depot, element, fire = h.check, h.depot, h.element, h.fire
  local script_inventory, surface = h.script_inventory, h.surface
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
  local place_depot = require("tests.lua.network-depot-fixture")
  local function record_read()
    reads = reads + 1
  end
  local function placed(name, index, contents, owner)
    return place_depot(depot(), name, index, contents, owner or force, record_read)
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
