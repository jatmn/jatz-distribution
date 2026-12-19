-- SPDX-License-Identifier: LGPL-3.0-only
-- Verify the packaged mod's actual building, item and wreck prototypes.
do
  local name = "jatz-storage-depot"
  local depot = data.raw["logistic-container"][name]
  local provider = data.raw["logistic-container"]["jatz-provider-depot"]
  local wreck = data.raw.corpse[depot.corpse]
  local yellow = depot.picture.north.layers[3].tint
  assert(yellow[1] >= yellow[2] and yellow[2] >= 0.75 and yellow[3] < 0.25, "Storage paint should be yellow")
  local function same_paint(tint)
    return tint[1] == yellow[1] and tint[2] == yellow[2] and tint[3] == yellow[3]
  end
  for _, direction in ipairs({ "north", "east", "south", "west" }) do
    local paint, shared = depot.picture[direction].layers[3], provider.picture[direction].layers[3]
    assert(paint.filename == shared.filename and paint.x == shared.x, "Storage should share Provider geometry")
    assert(same_paint(paint.tint), "Storage paint should match in every direction")
  end
  assert(same_paint(wreck.animation.layers[3].tint), "Storage wreck should match its depot")
  assert(
    depot.icon:match("/storage%-depot%.png$") and data.raw.item[name].icon == depot.icon and wreck.icon == depot.icon,
    "Storage depot, item and wreck should use the Storage icon"
  )
end

-- The unlocks show their own vehicle. Shared upgrades and their effects show every available one.
do
  local system = data.raw.technology["jatz-freight-system"]
  local maglev = data.raw.technology["jatz-maglev"]
  local truck = data.raw["item-with-entity-data"]["jatz-quinityn-freighter"]
  assert(#system.icons == 1 and system.icons[1].icon:find("quinityn", 1, true))
  for upgrade, levels in pairs({ speed = 5, ["item-capacity"] = 10, ["fluid-capacity"] = 10 }) do
    for level = 1, levels do
      local name = "jatz-freighter-" .. upgrade .. "-" .. level
      local tech = data.raw.technology[name]
      local effect = tech.effects[1]
      local badges = upgrade == "fluid-capacity" and 2 or 1
      assert(#tech.icons == badges + (maglev and 2 or 1) and tech.icons[1].icon == system.icons[1].icon, name)
      if maglev then
        assert(tech.icons[2].icon == maglev.icon, name)
        assert(
          effect.icons[1].icon == truck.icon and effect.icons[2].icon == data.raw.item["jatz-truss-freighter"].icon,
          name
        )
      else
        assert(effect.icon == truck.icon and not effect.icons, name)
      end
    end
  end
end

-- The crushed stone must cover the concrete edge, including hazard stripes.
do
  local tiles = data.raw.tile
  local road, depot = tiles["jatz-road"], tiles["jatz-depot-road"]
  assert(depot.transition_merges_with_tile == road.name, "Loading zones should join road without a seam")
  for _, name in ipairs({
    "concrete",
    "hazard-concrete-left",
    "hazard-concrete-right",
    "refined-concrete",
    "refined-hazard-concrete-left",
    "refined-hazard-concrete-right",
  }) do
    local floor = tiles[name]
    local edge = floor.layer + (floor.transition_overlay_layer_offset or 0)
    for _, tile in ipairs({ road, depot }) do
      assert(tile.layer_group == floor.layer_group and tile.layer > edge, tile.name .. " should cover " .. name)
    end
  end
end

-- A sticker like fire, hitting every 10 ticks, mild enough not to upset the deliveries: the check
-- mod sticks it to a freighter on its way to load, and loading must leave it, and the freighter it
-- is stuck to, as they were (scripts/logistics.lua, repaint).
data:extend({
  {
    type = "sticker",
    name = "jatz-check-sticker",
    hidden = true,
    duration_in_ticks = 1200,
    damage_interval = 10,
    target_movement_modifier = 0.9,
    damage_per_tick = { amount = 0.1, type = "acid" },
  },
  -- An item stacking to 100 million, as a mod can make: a request depot's chest full of it (5.2
  -- billion in 52 slots) lets a request pass a condition's int32 constant, which no base item can.
  {
    type = "item",
    name = "jatz-check-crate",
    hidden = true,
    icon = "__base__/graphics/icons/wooden-chest.png",
    stack_size = 100000000,
  },
})
