-- SPDX-License-Identifier: LGPL-3.0-only
-- What depots send on their wires besides their contents (scripts/circuit-output.lua): three
-- virtual signals of our own, in their own row of the signal list, and the hidden constant
-- combinator that puts them, with a Fuel depot's liquid fuel, a liquid depot's parked fluid and a
-- mining depot's output, on the depot's own connector. It can't be seen, selected, mined, built or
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

-- Mining Drones' mining depot (an item provider depot, docs/design/compatibility.md) has no
-- connector of its own in some versions: it gets an assembling machine's.
local mining_depot = data.raw["assembling-machine"]["mining-depot"]
if mining_depot and not mining_depot.circuit_connector then
  mining_depot.circuit_connector =
    table.deepcopy(data.raw["assembling-machine"]["assembling-machine-1"].circuit_connector)
  mining_depot.circuit_wire_max_distance = default_circuit_wire_max_distance
end

data:extend({
  { type = "item-subgroup", name = subgroup, group = "signals", order = "z[jatz-depots]" },
  signal("jatz-signal-requested", string.format(constants.depot_icon, "request"), "signal-info", "a"),
  signal("jatz-signal-freighters", constants.freighter_icon, "signal-check", "b"),
  signal("jatz-signal-freighters-wanted", constants.freighter_icon, "signal-plus", "c"),
  publisher,
})
