-- SPDX-License-Identifier: LGPL-3.0-only
-- luacheck: read_globals mods
-- Jat'z Distribution data stage. The mod root is the repository root, so the
-- sprite helpers and sprite sheets are used directly from assets/.
require("prototypes.item-groups")
require("prototypes.freighter")
require("prototypes.depots")
require("prototypes.roads")
if mods["space-age"] and settings.startup["jatz-maglev"].value then
  require("prototypes.maglev")
end
require("prototypes.freighter-drone")
require("prototypes.truck-chest")
require("prototypes.depot-settings")
require("prototypes.road-monitor")
require("prototypes.circuit-signals")
require("prototypes.road-tunnel")
require("prototypes.inputs")
require("prototypes.shortcut")
require("prototypes.technologies")
