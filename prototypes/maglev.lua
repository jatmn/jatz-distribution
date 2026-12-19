-- SPDX-License-Identifier: LGPL-3.0-only
-- Space Age only. Keep the platform identity separate from gravity and pressure, which
-- mods can also set to zero on planets. The planet switch never changes this recipe gate.
local constants = require("prototypes.constants")
local art = constants.maglev_art

-- The startup menu still needs both icons when the player has disabled the items.
for name, icon in pairs({ ["jatz-vortizer-icon"] = "truss", ["jatz-magnetic-road-icon"] = "road" }) do
  data:extend({
    {
      type = "sprite",
      name = name,
      filename = art .. icon .. ".png",
      size = constants.icon_size,
      flags = { "gui-icon" },
      mipmap_count = 4,
    },
  })
end
if not settings.startup["jatz-maglev"].value then
  return
end

local deck = "jatz_platform_deck"
local platform = "jatz-space-platform"
local road, truck = constants.magnetic_road, constants.truss
local planets = settings.startup["jatz-maglev-on-planets"].value

data.raw.surface["space-platform"].surface_properties[platform] = 1
local tile = table.deepcopy(data.raw.tile[constants.road])
tile.name = road
tile.minable.result = road
tile.layer = 63
tile.map_color = { 66, 161, 199 }
tile.order = "d[road]-c[magnetic]"
tile.max_health = 100
tile.allows_being_covered = false
local layout = {}
for _, shape in ipairs({ "inner_corner", "outer_corner", "side", "u_transition", "o_transition" }) do
  layout[shape] = { spritesheet = art .. shape .. ".png", count = 8, scale = 0.5 }
end
tile.variants = {
  material_texture_width_in_tiles = 8,
  material_texture_height_in_tiles = 8,
  material_background = { picture = art .. "deck.png", count = 1, scale = 0.25 },
  transition = { overlay_layout = layout },
}

local function item(name, icon, order, size, weight)
  return {
    type = "item",
    name = name,
    icon = art .. icon .. ".png",
    icon_size = 64,
    subgroup = constants.subgroup,
    order = order,
    stack_size = size,
    weight = weight,
  }
end
local pavement = item(road, "road", tile.order, data.raw.item[constants.road].stack_size, 10000)
pavement.place_as_tile = {
  result = road,
  condition_size = 1,
  condition = { layers = planets and { water_tile = true } or { [deck] = true } },
  invert = not planets,
}

local function recipe(name, seconds, amount, parts)
  local ingredients = {}
  for _, part in ipairs(parts) do
    ingredients[#ingredients + 1] = { type = "item", name = part[1], amount = part[2] }
  end
  return {
    type = "recipe",
    localised_description = name == truck and { "item-description." .. truck } or nil,
    name = name,
    enabled = false,
    energy_required = seconds,
    ingredients = ingredients,
    results = { { type = "item", name = name, amount = amount } },
    surface_conditions = { { property = platform, min = 1 } },
    hide_from_player_crafting = true,
  }
end

data:extend({
  { type = "surface-property", name = platform, default_value = 0 },
  { type = "collision-layer", name = deck },
  { type = "collision-layer", name = constants.off_maglev_layer },
  tile,
  pavement,
  item(truck, "truss", "c[freighter]-c[truss]", 10, 100000),
  recipe(road, 10, 10, {
    { "steel-plate", 20 },
    { "copper-cable", 60 },
    { "advanced-circuit", 5 },
    { "battery", 5 },
  }),
  recipe(truck, 30, 1, {
    { "low-density-structure", 20 },
    { "electric-engine-unit", 10 },
    { "processing-unit", 10 },
    { "battery", 20 },
    { "copper-cable", 50 },
    { "carbon", 10 },
  }),
  {
    type = "technology",
    name = "jatz-maglev",
    icon = art .. "technology.png",
    icon_size = 256,
    prerequisites = { "jatz-freight-system", "space-platform", "electric-engine", "space-science-pack" },
    effects = {
      { type = "unlock-recipe", recipe = road },
      { type = "unlock-recipe", recipe = truck },
    },
    unit = {
      count = 200,
      time = 30,
      ingredients = {
        { "automation-science-pack", 1 },
        { "logistic-science-pack", 1 },
        { "chemical-science-pack", 1 },
        { "space-science-pack", 1 },
      },
    },
    order = "j[jatz]-m",
  },
})
