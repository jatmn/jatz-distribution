-- SPDX-License-Identifier: LGPL-3.0-only
-- Jat'z Distribution runtime: loading zones (scripts/loading-zone.lua), the road each depot lays
-- under its loading zone (scripts/depot-road.lua), deliveries between provider and request depots
-- (scripts/logistics.lua), the request panel (scripts/request-gui.lua), the road network
-- monitor (scripts/road-monitor.lua), road tunnels (scripts/tunnels.lua) and the freighter network
-- window (scripts/network-gui.lua).
local loading_zone = require("scripts.loading-zone")
local depot_road = require("scripts.depot-road")
local logistics = require("scripts.logistics")
local depot_settings = require("scripts.depot-settings")
local request_gui = require("scripts.request-gui")
local research = require("scripts.research")
local road_monitor = require("scripts.road-monitor")
local circuit_output = require("scripts.circuit-output")
local tunnels = require("scripts.tunnels")
local undo = require("scripts.undo")
local legacy_depots = require("scripts.legacy-depots")
local depot_upgrades = require("scripts.depot-upgrades")
local depot_swap = require("scripts.depot-swap")
local network_gui = require("scripts.network-gui")
local road_tiles = require("scripts.road-tiles")
local asphalt_obstacles = require("scripts.asphalt-obstacles")

-- Road laid (`added`) or removed or covered (`removed`) on a surface: deliveries re-plan, and road
-- network monitors there work out their networks again. `tiles`: the tiles that changed (each with
-- its `position`), where they are known, so the road networks known follow them, not flooded
-- again (scripts/tunnels.lua, `changed`).
local function roads_changed(surface_index, added, removed, tiles)
  logistics.on_roads_changed(surface_index, added, removed, tiles)
  if added or removed then
    road_monitor.changed(surface_index)
  end
end

-- A depot built, turned or flipped.
local function depot_changed(entity)
  logistics.on_depot_changed(entity)
  road_monitor.changed(entity.surface_index)
end

-- Lay road under a depot's loading zone (lifting the road of its old one, if turned), clear the
-- zone's decoratives, and let deliveries know the roads changed.
local function settle(entity)
  local laid, removed, laid_on, removed_from = depot_road.lay(entity)
  loading_zone.clear(entity)
  if removed then
    roads_changed(removed, false, true, { { position = removed_from } })
  end
  if laid then
    roads_changed(laid, true, false, { { position = laid_on } })
  end
end

-- A road tunnel's portal built, turned or removed: which road networks tunnels join changed.
local function tunnels_changed(surface_index)
  tunnels.changed(surface_index, true)
  roads_changed(surface_index, true, true)
end

local function on_built(event)
  local entity = event.entity or event.destination
  local settings = depot_settings.name
  if entity and entity.valid and entity.name == tunnels.name then
    tunnels.add(entity)
    tunnels_changed(entity.surface_index)
  elseif
    entity
    and entity.valid
    and (entity.name == settings or (entity.type == "entity-ghost" and entity.ghost_name == settings))
  then
    -- A blueprint's depot request settings: the request and freighters, which parametrisation may
    -- have changed, go to the depot.
    depot_settings.built(entity, event.tags)
  elseif entity and entity.valid then
    -- An item provider or buffer depot from before they were logistic containers (a blueprint from
    -- before), or its ghost: replaced at once by the depot (scripts/legacy-depots.lua).
    entity = legacy_depots.built(entity)
    if not entity then
      return
    end
    -- A depot replacing itself at another quality takes over all the old one had
    -- (scripts/depot-upgrades.lua), before anything looks at it; so does a request depot replacing a
    -- buffer depot, or a buffer depot a request depot, as that depot (scripts/depot-swap.lua).
    depot_upgrades.built(entity)
    depot_swap.built(entity)
    if loading_zone.depots[entity.name] then
      settle(entity)
    end
    logistics.add(entity)
    -- Built from a blueprint ghost: the request it was blueprinted with.
    logistics.apply_tags(entity, event.tags)
    if entity.name == road_monitor.name then
      -- With the reading it was blueprinted with.
      road_monitor.add(entity, event.tags)
    else
      depot_changed(entity)
    end
  end
end

-- Turning or flipping a depot moves its loading zone.
local function on_turned(event)
  local entity = event.entity
  if entity and entity.valid and entity.name == tunnels.name then
    tunnels_changed(entity.surface_index)
  elseif entity and entity.valid and loading_zone.depots[entity.name] then
    settle(entity)
    depot_changed(entity)
  end
end

local filters = { { filter = "name", name = road_monitor.name } }
for name in pairs(loading_zone.depots) do
  filters[#filters + 1] = { filter = "name", name = name }
end
-- And a blueprint's depot request settings, or their ghost (scripts/depot-settings.lua).
-- And road tunnels' portals.
local built_filters = {
  { filter = "name", name = depot_settings.name },
  { filter = "ghost_name", name = depot_settings.name },
  { filter = "name", name = tunnels.name },
}
for _, filter in ipairs(filters) do
  built_filters[#built_filters + 1] = filter
end
for _, name in ipairs(legacy_depots.names) do
  built_filters[#built_filters + 1] = { filter = "name", name = name }
  built_filters[#built_filters + 1] = { filter = "ghost_name", name = name }
end
-- Every way a depot or a road network monitor can be built: by hand, robots, other mods' scripts, revived ghosts, platforms.
for _, event in ipairs({
  defines.events.on_built_entity,
  defines.events.on_robot_built_entity,
  defines.events.script_raised_built,
  defines.events.script_raised_revive,
  defines.events.on_space_platform_built_entity,
}) do
  script.on_event(event, asphalt_obstacles.handle(on_built, built_filters, logistics.on_roads_changed, true))
end
-- Freighters, request and buffer depots' truck chests and depots' circuit output combinators cloned
-- along with an area are removed: they belong to the original's trips and depots, and a cloned
-- depot makes its own. A Fuel depot's tank cloned with its depot stays with the clone, fluid and
-- all; one cloned without its depot is removed.
local clone_filters = {
  { filter = "name", name = logistics.truck_chest },
  { filter = "name", name = logistics.storage_intake },
  { filter = "name", name = circuit_output.name },
  { filter = "name", name = logistics.fuel_tank },
  { filter = "name", name = tunnels.name },
}
for _, name in ipairs(logistics.drones) do
  clone_filters[#clone_filters + 1] = { filter = "name", name = name }
end
for _, filter in ipairs(filters) do
  clone_filters[#clone_filters + 1] = filter
end
-- Another mod cloning a depot (or a whole area): the clone is a new depot with the original's
-- request, and a cloned Fuel depot keeps the original's liquid fuel. A cloned freighter has no
-- trip, and a cloned truck chest no depot, so they are removed (logistics.on_cloned).
local function on_cloned(event)
  local entity = event.destination
  if entity.valid and entity.name == tunnels.name then
    -- A cloned portal is a portal like any built one.
    tunnels.add(entity)
    tunnels_changed(entity.surface_index)
  elseif entity.valid then
    if loading_zone.depots[entity.name] then
      settle(entity)
    end
    logistics.on_cloned(event.source, entity)
    if entity.valid and entity.name == road_monitor.name then
      road_monitor.add(entity, nil, event.source)
    elseif entity.valid then
      depot_changed(entity)
    end
  end
end
script.on_event(
  defines.events.on_entity_cloned,
  asphalt_obstacles.handle(on_cloned, clone_filters, logistics.on_roads_changed, true)
)
-- Request and buffer depots: the depots that hold freighters.
local requesting_filters = {}
for name in pairs(logistics.fleet) do
  requesting_filters[#requesting_filters + 1] = { filter = "name", name = name }
end
-- A request depot mined by a player, robot or platform hands its parked freighters
-- to the miner; the mining buffer goes to their inventory. Not one being replaced by
-- itself at another quality: that one carries on as the new one (scripts/depot-upgrades.lua). Nor
-- when it is mined to be replaced by a buffer depot, or a buffer depot by a request depot: the new
-- one keeps them (scripts/depot-swap.lua).
for _, event in ipairs({
  defines.events.on_robot_mined_entity,
  defines.events.on_space_platform_mined_entity,
}) do
  local function on_mined(mined)
    if not depot_upgrades.mined(mined.entity) and not depot_swap.replacing(mined.entity) then
      logistics.on_depot_mined(mined)
    end
  end
  script.on_event(event, asphalt_obstacles.handle(on_mined, filters, logistics.on_roads_changed, false))
end
-- Mined by a player: also the removal undo.player_removing's settings were read for (below). A
-- player replacing a depot by itself at another quality removes it too: the game puts that
-- removal on their undo stack, so its settings go on it like any other's, though its freighters
-- stay with the new one.
local function on_player_mined(event)
  undo.player_removed(event.entity, event.player_index)
  if
    depot_upgrades.mined(event.entity, event.player_index) or depot_swap.replacing(event.entity, event.player_index)
  then
    return
  end
  logistics.on_depot_mined(event)
end
script.on_event(
  defines.events.on_player_mined_entity,
  asphalt_obstacles.handle(on_player_mined, filters, logistics.on_roads_changed, false)
)
-- A player's builds, for telling a depot placed over itself at another quality, or over the other
-- of a request and buffer depot, from one mined.
script.on_event(defines.events.on_pre_build, function(event)
  depot_upgrades.pre_build(event)
  depot_swap.on_pre_build(event)
end)
-- A depot or road network monitor a player removes keeps its settings on the removal's undo action
-- (scripts/undo.lua), read just before it goes, freighters in its chest still counted: marked for
-- deconstruction (as cutting does) by a player, then taken by robots or a space platform; or mined
-- by hand.
script.on_event(defines.events.on_marked_for_deconstruction, function(event)
  undo.marked(event.entity, event.player_index)
end, filters)
script.on_event(defines.events.on_cancelled_deconstruction, function(event)
  undo.forget(event.entity.unit_number)
end, filters)
-- Taken by robots, or by a space platform (liquid depots and the monitor can stand on one).
for _, event in ipairs({ defines.events.on_robot_pre_mined, defines.events.on_space_platform_pre_mined }) do
  script.on_event(event, function(removing)
    undo.removing_marked(removing.entity)
  end, filters)
end
script.on_event(defines.events.on_pre_player_mined_item, function(event)
  undo.player_removing(event.entity, event.player_index)
end, filters)
-- Undoing a request or buffer depot replaced by hand swaps it back in place (scripts/depot-swap.lua),
-- once its removal's settings went on any ghost undo brought back; redoing it swaps it again.
local function swap_turned(depot)
  on_turned({ entity = depot })
end
script.on_event(defines.events.on_undo_applied, function(event)
  undo.on_undo_applied(event)
  depot_swap.on_undo_applied(event, swap_turned)
end)
script.on_event(defines.events.on_redo_applied, function(event)
  depot_swap.on_undo_applied(event, swap_turned)
end)
-- One about to be destroyed (died, or removed by a script that says so) leaves its parked freighters,
-- including any still in its chest, where it stands. Not a request or buffer depot a script
-- upgrades in place to the other (LuaEntity.apply_upgrade, as Blueprint Sandboxes does in its labs:
-- probed on 2.1.24, it raises script_raised_destroy for the old depot, still marked for that
-- upgrade, then script_raised_built for the new one, in one tick): the new one keeps them
-- (scripts/depot-swap.lua), as when robots carry out the upgrade. One destroyed outright while so
-- marked leaves them when it is gone (depot_swap.gone, below).
script.on_event(
  defines.events.on_entity_died,
  asphalt_obstacles.handle(logistics.on_depot_destroyed, requesting_filters, logistics.on_roads_changed, false)
)
local function on_script_destroyed(event)
  if not depot_swap.destroying(event.entity) then
    logistics.on_depot_destroyed(event)
  end
end
script.on_event(
  defines.events.script_raised_destroy,
  asphalt_obstacles.handle(on_script_destroyed, requesting_filters, logistics.on_roads_changed, false)
)
script.on_event(defines.events.on_player_rotated_entity, on_turned)
script.on_event(defines.events.on_player_flipped_entity, on_turned)
script.on_event(defines.events.on_entity_settings_pasted, function(event)
  logistics.on_entity_settings_pasted(event)
  road_monitor.on_settings_pasted(event)
end)
-- Blueprints and copy and paste of request depots keep their request and freighters.
script.on_event(defines.events.on_player_setup_blueprint, logistics.on_player_setup_blueprint)

-- A depot removed by any means takes the road it laid with it.
script.on_event(defines.events.on_object_destroyed, function(event)
  -- First, while deliveries still know where the depot stood.
  road_monitor.on_object_destroyed(event)
  logistics.on_object_destroyed(event)
  if event.type == defines.target_type.entity and event.useful_id then
    -- A road tunnel's portal removed by any means: freighters re-plan without its tunnel.
    local tunnel_surface = tunnels.removed(event.useful_id)
    if tunnel_surface then
      roads_changed(tunnel_surface, false, true)
    end
    -- Gone some other way while marked for deconstruction (destroyed, say): no robot removal.
    undo.forget(event.useful_id)
    -- A request or buffer depot a script destroyed while it was marked for upgrade to the other,
    -- with no replacement built: the freighters kept aside from its chest are left where it stood.
    depot_swap.gone(event.useful_id)
    local surface_index, lifted = depot_road.lift(event.useful_id)
    if surface_index then
      roads_changed(surface_index, false, true, { { position = lifted } })
    end
  end
  asphalt_obstacles.on_object_destroyed(event, logistics.on_roads_changed)
end)

-- Road laid or removed, by anyone: freighters re-plan, and waiting requests try again at once.
-- A tile placed over a depot's road makes that spot the player's; a depot's road mined by hand
-- puts back the ground it covered.
local ROADS = road_tiles.all
local function on_tiles_built(event)
  local removed, changed_kind = false, false
  for _, tile in pairs(event.tiles) do
    if event.tile.name == road_tiles.magnetic or tile.old_tile.name == road_tiles.magnetic then
      road_tiles.track(event.surface_index, tile.position, event.tile.name == road_tiles.magnetic)
    end
    if
      ROADS[tile.old_tile.name]
      and (tile.old_tile.name == road_tiles.magnetic) ~= (event.tile.name == road_tiles.magnetic)
    then
      changed_kind = true
    end
    removed = removed or ROADS[tile.old_tile.name] or false
    if tile.old_tile.name == depot_road.name then
      depot_road.covered(event.surface_index, tile.position)
    end
  end
  local added = ROADS[event.tile.name] or false
  asphalt_obstacles.tiles_built(event.surface_index, event.tiles, event.tile.name)
  roads_changed(event.surface_index, added, changed_kind or (removed and not added), event.tiles)
end
local function on_tiles_mined(event)
  local removed = false
  for _, tile in pairs(event.tiles) do
    removed = removed or ROADS[tile.old_tile.name] or false
    if tile.old_tile.name == road_tiles.magnetic then
      road_tiles.track(event.surface_index, tile.position, false)
    end
    if tile.old_tile.name == depot_road.name then
      depot_road.mined(event.surface_index, tile.position)
    end
  end
  if removed then
    roads_changed(event.surface_index, false, true, event.tiles)
  end
end
for _, event in ipairs({
  defines.events.on_player_built_tile,
  defines.events.on_robot_built_tile,
  defines.events.on_space_platform_built_tile,
}) do
  script.on_event(event, on_tiles_built)
end
for _, event in ipairs({
  defines.events.on_player_mined_tile,
  defines.events.on_robot_mined_tile,
  defines.events.on_space_platform_mined_tile,
}) do
  script.on_event(event, on_tiles_mined)
end
-- Scripts report only the new tiles: road among them was laid; anything else may have covered road.
-- Another tile set over a depot's road by a script is that script's: the depot won't restore it.
script.on_event(defines.events.script_raised_set_tiles, function(event)
  local added, other = false, false
  local tracked = storage.magnetic_paving and storage.magnetic_paving[event.surface_index]
  local platform = road_tiles.enabled and game.surfaces[event.surface_index].platform ~= nil or false
  for _, tile in pairs(event.tiles) do
    local magnetic = tile.name == road_tiles.magnetic
    if magnetic or tracked then
      -- A script gives no old tile. Either kind can replace the other, cutting its route.
      local replaced = road_tiles.track(event.surface_index, tile.position, magnetic)
      other = other or magnetic or replaced or false
    end
    if ROADS[tile.name] then
      added = true
      other = other or platform
    else
      other = true
    end
    if tile.name ~= depot_road.name then
      depot_road.covered(event.surface_index, tile.position)
    end
  end
  asphalt_obstacles.tiles_built(event.surface_index, event.tiles)
  roads_changed(event.surface_index, added, other, event.tiles)
end)
logistics.register()
request_gui.register()
-- Every tick, first: what depots whose condition reads the circuit network hold, as the wires carry
-- it this tick (logistics.sample_circuits). Then the share of the once-a-second work whose turn it
-- is (request depots sending freighters, freighters burning fuel: logistics.on_tick_share), and of
-- the freighters looking for enemies to run over every 20 ticks (logistics.on_impact_share), so
-- none of it lands all on the same tick. Once a second: road network monitors show their
-- networks. The game raises on_tick before on_nth_tick. Before all that, the commands freighters
-- failed since the last tick (logistics.failed_commands).
script.on_event(defines.events.on_tick, function(event)
  if storage.failed_trips then
    logistics.failed_commands()
  end
  logistics.sample_circuits()
  logistics.on_tick_share(event.tick)
  logistics.on_impact_share(event.tick)
  network_gui.refresh(event.tick)
  if storage.undo_pending or storage.undo_locating then
    undo.tag_pending(event.tick)
  end
end)
-- Once a second: road network monitors show their networks. Network GUI snapshots are spread
-- across ticks above (scripts/network-gui.lua).
script.on_nth_tick(logistics.dispatch_interval, function()
  road_monitor.update()
end)
-- Freighters ctrl+ or shift+clicked from a player's inventory into a request depot fill its
-- freighter slot (scripts/request-gui.lua).
script.on_event(defines.events.on_player_main_inventory_changed, request_gui.on_player_main_inventory_changed)
script.on_event(defines.events.on_selected_entity_changed, request_gui.on_selected_entity_changed)
script.on_event(defines.events.on_player_cursor_stack_changed, request_gui.on_player_cursor_stack_changed)
-- Z drops have their own immediate event; the cursor notification is delayed within the tick.
script.on_event(defines.events.on_player_dropped_item_into_entity, request_gui.on_player_main_inventory_changed)
-- Clean up per-surface and per-player storage entries so deleted planets, space platforms and
-- removed multiplayer players do not leak state over long saves.
local function on_surface_removed(event)
  local surface_index = event.surface_index
  if not surface_index then
    return
  end
  logistics.on_surface_removed(surface_index)
  tunnels.on_surface_removed(surface_index)
  road_monitor.on_surface_removed(surface_index)
  depot_road.on_surface_removed(surface_index)
  if storage.magnetic_paving then
    storage.magnetic_paving[surface_index] = nil
  end
  asphalt_obstacles.on_surface_removed(surface_index)
end
script.on_event(defines.events.on_surface_deleted, on_surface_removed)
script.on_event(defines.events.on_surface_cleared, on_surface_removed)
script.on_event(defines.events.on_player_removed, function(event)
  local player_index = event.player_index
  if not player_index then
    return
  end
  depot_upgrades.on_player_removed(player_index)
  depot_swap.on_player_removed(player_index)
  undo.on_player_removed(player_index)
  request_gui.on_player_removed(player_index)
end)

local function setup()
  -- Item provider and buffer depots from before they were logistic containers become the depots
  -- they were first, so deliveries find them as they were (scripts/legacy-depots.lua).
  legacy_depots.replace_all()
  undo.migrate()
  logistics.init()
  -- Depots that were in the game before this mod laid road under them (it was added to a save,
  -- or updated) get theirs now.
  local names = {}
  for name in pairs(loading_zone.depots) do
    names[#names + 1] = name
  end
  for surface_index in pairs(depot_road.lay_all(names)) do
    roads_changed(surface_index, true, false)
  end
  loading_zone.clear_all()
  road_monitor.add_all()
  tunnels.add_all()
  asphalt_obstacles.add_all()
end
script.on_init(function()
  research.init()
  setup()
end)
script.on_configuration_changed(function(event)
  road_tiles.restore_paving(event)
  research.on_configuration_changed()
  setup()
  -- Panels open in the save show today's qualities (after setup: removed ones are forgotten there).
  request_gui.on_configuration_changed()
  network_gui.on_configuration_changed()
end)

-- Milestones (optional) calls every remote interface with this function, on a new game and when
-- mods change, and adds the milestones of each addon whose required mods are all active to the
-- preset in use. It drops names that aren't prototypes, so keep these our real item names.
remote.add_interface("jatz-distribution-milestones", {
  milestones_preset_addons = function()
    return {
      ["Jat'z Distribution"] = {
        required_mods = { "jatz-distribution" },
        milestones = {
          { type = "group", name = "Progress" },
          { type = "item", name = "jatz-quinityn-freighter", quantity = 1 },
          { type = "item", name = "jatz-quinityn-freighter", quantity = 100, next = "x10" },
          { type = "item", name = "jatz-road", quantity = 1000, next = "x10" },
        },
      },
    }
  end,
})

-- /jatz-freighters: what the freighter slot's requests are worked out from, for the request depot
-- the player has open or points at.
commands.add_command("jatz-freighters", { "jatz-gui.freighters-command-help" }, function(command)
  local player = command.player_index and game.get_player(command.player_index)
  if not player then
    return
  end
  local opened = player.opened
  local entity = (opened and opened.object_name == "LuaEntity" and opened) or player.selected
  local description = entity and entity.valid and logistics.describe_freighters(entity)
  player.print(description or { "jatz-gui.freighters-command-none" })
end)
