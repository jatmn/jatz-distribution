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

return road_tiles
