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
        local tiles = entity.surface.find_tiles_filtered({ area = entity.bounding_box, name = road_tiles.asphalt })
        if #tiles > 0 then
          roads_changed(entity.surface_index, not built, built, tiles)
        end
      end
      if entities[name] or (entity.type == "entity-ghost" and ghosts[entity.ghost_name]) then
        handler(event)
      end
    end
  end,
    expanded
end

return asphalt_obstacles
