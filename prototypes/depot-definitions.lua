-- SPDX-License-Identifier: LGPL-3.0-only
-- assets/depots/factorio/depot-pictures.lua loads its data as "prototypes.depot-definitions".
-- Storage and provider depots share the same geometry and artwork.
local definitions = require("assets.depots.factorio.depot-definitions")
definitions.storage = definitions.provider

return definitions
