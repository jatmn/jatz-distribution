-- SPDX-License-Identifier: LGPL-3.0-only
-- Asphalt allows buildings. Invalidate freighter routes when obstacles on it change.
local constants = require("prototypes.constants")
local road_tiles = require("scripts.road-tiles")
local asphalt_obstacles = {}

local names, obstacles = {}, {}
if #road_tiles.asphalt > 0 then
  for name in
    pairs(prototypes.get_entity_filtered({
      { filter = "collision-mask", mask = constants.road_obstacle_layer, mask_mode = "contains-any" },
      {
        filter = "collision-mask",
        mask = constants.off_road_layer,
        mask_mode = "contains-any",
        mode = "and",
        invert = true,
      },
    }))
  do
    names[#names + 1] = name
    obstacles[name] = true
  end
  table.sort(names)
end

local asphalt = {}
for _, name in ipairs(road_tiles.asphalt) do
  asphalt[name] = true
end

local function watch(entity)
  local registration = script.register_on_object_destroyed(entity)
  storage.asphalt_obstacles = storage.asphalt_obstacles or {}
  storage.asphalt_obstacles[registration] = { surface_index = entity.surface_index, area = entity.bounding_box }
end

local function asphalt_under(surface, area)
  return surface.find_tiles_filtered({ area = area, name = road_tiles.asphalt })
end

-- Paving can bring an existing structure onto the road. Search only the newly laid asphalt.
function asphalt_obstacles.tiles_built(surface_index, tiles, name)
  if #names == 0 or (name and not asphalt[name]) then
    return
  end
  local surface = game.surfaces[surface_index]
  for _, tile in ipairs(tiles) do
    if name or asphalt[tile.name] then
      local x, y = tile.position.x, tile.position.y
      for _, entity in ipairs(surface.find_entities_filtered({ area = { { x, y }, { x + 1, y + 1 } }, name = names })) do
        watch(entity)
      end
    end
  end
end

-- A save can already contain occupied asphalt when compatibility is first loaded.
function asphalt_obstacles.add_all()
  storage.asphalt_obstacles = nil
  if #names == 0 then
    return
  end
  for _, surface in pairs(game.surfaces) do
    if #surface.find_tiles_filtered({ name = road_tiles.asphalt, limit = 1 }) > 0 then
      for _, entity in ipairs(surface.find_entities_filtered({ name = names })) do
        if #asphalt_under(surface, entity.bounding_box) > 0 then
          watch(entity)
        end
      end
    end
  end
end

-- Factorio reports one destruction per registration, including silent script removals. The
-- entity is already gone, so use its saved footprint and the asphalt still under it.
function asphalt_obstacles.on_object_destroyed(event, roads_changed)
  local watched = storage.asphalt_obstacles
  local obstacle = watched and watched[event.registration_number]
  if not obstacle then
    return
  end
  watched[event.registration_number] = nil
  local surface = game.surfaces[obstacle.surface_index]
  if surface then
    local tiles = asphalt_under(surface, obstacle.area)
    if #tiles > 0 then
      roads_changed(obstacle.surface_index, true, false, tiles)
    end
  end
end

-- Keep the original handler limited to its name and ghost-name filters. The additional names
-- only run the asphalt check, and that check keeps the existing road caches on other surfaces.
function asphalt_obstacles.handle(handler, filters, roads_changed, built)
  if #names == 0 then
    return handler, filters
  end
  local expanded, entities, ghosts = {}, {}, {}
  for _, filter in ipairs(filters) do
    expanded[#expanded + 1] = filter
    if filter.filter == "ghost_name" then
      ghosts[filter.name] = true
    else
      entities[filter.name] = true
    end
  end
  for _, name in ipairs(names) do
    if not entities[name] then
      expanded[#expanded + 1] = { filter = "name", name = name }
    end
  end
  return function(event)
    local entity = event.destination or event.entity
    if entity and entity.valid then
      local name = entity.name
      if obstacles[name] then
        local tiles = asphalt_under(entity.surface, entity.bounding_box)
        if #tiles > 0 then
          -- Also watch entities first seen at an explicit removal event. Route recovery runs
          -- once, after the obstacle is gone, regardless of which removal events were raised.
          watch(entity)
          if built then
            roads_changed(entity.surface_index, false, true, tiles)
          end
        end
      end
      if entities[name] or (entity.type == "entity-ghost" and ghosts[entity.ghost_name]) then
        handler(event)
      end
    end
  end,
    expanded
end

function asphalt_obstacles.on_surface_removed(surface_index)
  local watched = storage.asphalt_obstacles
  if not watched then
    return
  end
  for id, obstacle in pairs(watched) do
    if obstacle.surface_index == surface_index then
      watched[id] = nil
    end
  end
end

return asphalt_obstacles
