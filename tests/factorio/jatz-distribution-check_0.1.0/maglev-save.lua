-- SPDX-License-Identifier: LGPL-3.0-only
-- luacheck: globals storage
-- luacheck: read globals game script remote helpers
-- A short-lived save opened with each startup setting switched off in turn.
local ROAD = "jatz-magnetic-road"
local FOUNDATION = "space-platform-foundation"

local function route(surface, base)
  local paving, ground = {}, {}
  for x = 7, 21 do
    for y = -4, 1 do
      ground[#ground + 1] = { name = base, position = { x, y } }
    end
    paving[#paving + 1] = { name = ROAD, position = { x, 0 } }
  end
  surface.set_tiles(ground)
  surface.set_tiles(paving, true, false, true, true)
  assert(surface.get_tile(14, 0).hidden_tile == base)
  local function depot(name, x)
    return assert(surface.create_entity({
      name = name,
      force = "player",
      position = { x, -1.5 },
      raise_built = true,
    }))
  end
  local provider = depot("jatz-provider-depot", 8.5)
  local request = depot("jatz-request-depot", 20.5)
  assert(provider.insert({ name = "iron-plate", count = 25 }) == 25)
  assert(remote.call("jatz-distribution", "set_request", request, "iron-plate", 25))
  assert(remote.call("jatz-distribution", "add_freighters", request, 1) == 1)
  return request
end

script.on_init(function()
  assert(settings.startup["jatz-maglev-on-planets"].value)
  local platform = game.forces.player.create_space_platform({
    name = "Reload",
    planet = "nauvis",
    starter_pack = "space-platform-starter-pack",
  })
  platform.apply_starter_pack()
  storage.space = route(platform.surface, FOUNDATION)
  storage.planet = route(game.surfaces.nauvis, "sand-2")
end)

script.on_event(defines.events.on_tick, function(event)
  if event.tick ~= 800 then
    return
  end
  local enabled = settings.startup["jatz-maglev"].value
  local planets = settings.startup["jatz-maglev-on-planets"].value
  local space, planet = storage.space, storage.planet
  assert(space.surface.get_tile(14, 0).name == (enabled and ROAD or FOUNDATION))
  assert(planet.surface.get_tile(14, 0).name == (enabled and ROAD or "sand-2"))
  assert(space.get_item_count("iron-plate") == (enabled and 25 or 0))
  assert(planet.get_item_count("iron-plate") == (enabled and planets and 25 or 0))
  for _, request in pairs({ space, planet }) do
    assert(remote.call("jatz-distribution", "freighter_counts", request) == (enabled and 1 or 0))
  end
  helpers.write_file("maglev-save.json", helpers.table_to_json({ enabled = enabled, planets = planets }))
end)
