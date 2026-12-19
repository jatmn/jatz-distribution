-- SPDX-License-Identifier: LGPL-3.0-only
-- Share the road set between tile events, depot loading zones, tunnels and monitors.
local constants = require("prototypes.constants")

local names = { constants.road, constants.depot_road }
local by_name = { [constants.road] = true, [constants.depot_road] = true }
local road_tiles = { names = names, by_name = by_name, asphalt = {} }

if script.active_mods.AsphaltRoadsPatched then
  -- Use the same collision layer as the engine's pathfinder. The optional mod's startup
  -- settings can omit whole groups of markings, so only include tiles that actually exist.
  local drivable = prototypes.get_tile_filtered({
    { filter = "collision-mask", mask = constants.off_road_layer, mask_mode = "contains-any", invert = true },
  })
  for name in pairs(drivable) do
    if not by_name[name] then
      names[#names + 1] = name
      road_tiles.asphalt[#road_tiles.asphalt + 1] = name
      by_name[name] = true
    end
  end
  table.sort(names)
  table.sort(road_tiles.asphalt)
end

-- Tunnels only connect ordinary roads. Monitors flood either kind separately.
road_tiles.all = by_name
road_tiles.truss = constants.truss
road_tiles.magnetic = constants.magnetic_road
road_tiles.enabled = script.active_mods["space-age"] and settings.startup["jatz-maglev"].value
if road_tiles.enabled then
  road_tiles.planets = settings.startup["jatz-maglev-on-planets"].value
  road_tiles.all = { [constants.magnetic_road] = true }
  for name in pairs(by_name) do
    road_tiles.all[name] = true
  end
  road_tiles.magnetic_names = { constants.magnetic_road }
end

-- Blueprint Sandboxes creates personal and force labs as plain surfaces. A lab
-- can contain a simulated platform and a ground network side by side.
local sandboxes = road_tiles.enabled and script.active_mods["blueprint-sandboxes"]
function road_tiles.is_lab(surface)
  return sandboxes and not surface.planet and surface.name:find("^bpsb%-lab%-[pf]%-") ~= nil
end

function road_tiles.lab_deck(surface, tile)
  return tile.name == "space-platform-foundation" and road_tiles.is_lab(surface)
end

function road_tiles.allowed(surface)
  return road_tiles.enabled
    and (surface.platform ~= nil or (road_tiles.planets and surface.planet ~= nil) or road_tiles.is_lab(surface))
end

-- Factorio replaces a removed tile prototype with grass-1 before configuration
-- change runs. A hidden platform foundation identifies its former paving. On a
-- planet keep the exact positions so we never reclaim another mod's terrain.
function road_tiles.track(surface_index, position, paved)
  local all = storage.magnetic_paving
  local rows = all and all[surface_index]
  if not rows then
    if not paved then
      return
    end
    local surface = game.surfaces[surface_index]
    if not surface.planet and not road_tiles.is_lab(surface) then
      return
    end
    rows = {}
    storage.magnetic_paving = all or {}
    storage.magnetic_paving[surface_index] = rows
  end
  local x, y = position.x or position[1], position.y or position[2]
  if paved then
    rows[y] = rows[y] or {}
    rows[y][x] = true
  elseif rows[y] then
    local replaced = rows[y][x]
    rows[y][x] = nil
    if not next(rows[y]) then
      rows[y] = nil
    end
    return replaced
  end
end

function road_tiles.restore_paving(event)
  local migrations = event and event.migrations and event.migrations.tile
  if not migrations or migrations[road_tiles.magnetic] ~= "" then
    return
  end
  for _, surface in pairs(game.surfaces) do
    local index = surface.index
    local restore, below = {}, {}
    local function uncover(tile)
      if tile.name == "grass-1" and tile.hidden_tile then
        restore[#restore + 1] = { name = tile.hidden_tile, position = tile.position }
        below[#restore] = tile.double_hidden_tile
      end
    end
    if surface.platform then
      for _, tile in pairs(surface.find_tiles_filtered({ name = "grass-1", has_hidden_tile = true })) do
        if tile.hidden_tile == "space-platform-foundation" then
          uncover(tile)
        end
      end
    elseif storage.magnetic_paving and storage.magnetic_paving[index] then
      for y, row in pairs(storage.magnetic_paving[index]) do
        for x in pairs(row) do
          uncover(surface.get_tile(x, y))
        end
      end
    end
    if #restore > 0 then
      surface.set_tiles(restore, true, false, false, false)
      for i, tile in ipairs(restore) do
        surface.set_hidden_tile(tile.position, below[i])
      end
    end
  end
  storage.magnetic_paving = nil
end

return road_tiles
