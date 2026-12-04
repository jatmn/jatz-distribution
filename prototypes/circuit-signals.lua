-- SPDX-License-Identifier: LGPL-3.0-only
-- What depots send on their wires besides their contents (scripts/circuit-output.lua): three
-- virtual signals of our own, in their own row of the signal list, and the hidden constant
-- combinator that puts them, with a Fuel depot's liquid fuel and a liquid depot's parked fluid, on
-- the depot's own connector. It can't be seen, selected, mined, built or
-- blueprinted, collides with nothing, and goes with its depot.
local util = require("util")
local constants = require("prototypes.constants")

local subgroup = "jatz-circuit-signals"
local base_signals = data.raw["virtual-signal"]

-- The depot or freighter icon, with a base game signal's mark in its corner.
local function signal(name, icon, mark, order)
  local corner = base_signals[mark]
  return {
    type = "virtual-signal",
    name = name,
    subgroup = subgroup,
    order = order,
    icons = {
      { icon = icon, icon_size = constants.icon_size },
      { icon = corner.icon, icon_size = corner.icon_size or 64, scale = 0.25, shift = { 8, 8 } },
    },
  }
end

local publisher = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
publisher.name = "jatz-depot-circuit-output"
publisher.hidden = true
publisher.flags = {
  "placeable-off-grid",
  "not-on-map",
  "not-blueprintable",
  "not-deconstructable",
  "not-repairable",
  "not-flammable",
  "hide-alt-info",
  "no-copy-paste",
}
publisher.selectable_in_game = false
publisher.allow_copy_paste = false
publisher.draw_circuit_wires = false
publisher.minable = nil
publisher.fast_replaceable_group = nil
publisher.next_upgrade = nil
publisher.corpse = nil
publisher.dying_explosion = nil
publisher.damaged_trigger_effect = nil
publisher.water_reflection = nil
publisher.collision_box = { { -0.1, -0.1 }, { 0.1, 0.1 } }
publisher.collision_mask = { layers = {} }
publisher.selection_box = nil
publisher.sprites = util.empty_sprite()
publisher.activity_led_sprites = util.empty_sprite()
publisher.activity_led_light = nil

data:extend({
  -- Right under the special signals (Everything, Anything, Each), above the numbers, so they're
  -- easy to find.
  { type = "item-subgroup", name = subgroup, group = "signals", order = "a[jatz-depots]" },
  signal("jatz-signal-requested", string.format(constants.depot_icon, "request"), "signal-info", "a"),
  signal("jatz-signal-freighters", constants.freighter_icon, "signal-check", "b"),
  signal("jatz-signal-freighters-wanted", constants.freighter_icon, "signal-plus", "c"),
  publisher,
})
