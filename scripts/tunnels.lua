-- SPDX-License-Identifier: LGPL-3.0-only
-- Road tunnels: pairs of portals, like underground belts, that join road networks under whatever
-- stands between them (the owner's request, November 8, 2026: freighters can't drive over the
-- factory, so they go under it).
--
-- A portal (prototypes/road-tunnel.lua) is a pipe-to-ground whose one underground connection is in
-- its own connection category, so the game pairs the two ends (and shows how far they reach while
-- placing) and no pipe ever connects to them. Its mouth is the tile in front of it, its `entry`,
-- which must be road: a freighter drives there, goes under, and comes out at the other end's
-- entry (scripts/logistics.lua: drive, into_tunnel, out_of_tunnel).
--
-- The engine's pathfinder knows nothing of tunnels, so routing through them is worked out here:
-- which road network a point is on (`net_of`: flooded with LuaSurface.get_connected_tiles over
-- road tiles, remembered only for the points the routes start, end or tunnel from), and the
-- shortest way by road, through any number of tunnels or none (`plan`), weighing every road leg by
-- the length the pathfinder measured for it. Freighters still drive every leg on road with the
-- pathfinder.
local tunnels = {}

tunnels.name = "jatz-road-tunnel"
local road_tiles = require("scripts.road-tiles")
local ROADS, ROAD_TILES = road_tiles.names, road_tiles.by_name
-- Road laid comes in bursts (robots laying road a tile at a time). Where the tiles laid aren't
-- known (`changed`), what is known of a surface's networks is forgotten at most once a second for
-- it, and the routes in between are worked out from what it was; road removed is then forgotten at
-- once. The roads measured (`legs_of`) are measured again at most that often too.
local FORGET_TICKS = 60
-- Unit vectors of the four directions a portal can face (its mouth is that way).
local FACING = {
  [defines.direction.north] = { 0, -1 },
  [defines.direction.east] = { 1, 0 },
  [defines.direction.south] = { 0, 1 },
  [defines.direction.west] = { -1, 0 },
}

-- Depot loading zone tiles on a surface, as { x, y } tile centres: set by scripts/logistics.lua,
-- which knows its depots. A flood notes every one it reaches, so a depot's network is known
-- without a flood of its own.
tunnels.zones = nil

local function init_storage()
  -- Portals by unit number.
  storage.tunnel_portals = storage.tunnel_portals or {}
  -- How many portals each surface has: no surface without one pays for any of this.
  storage.tunnel_surfaces = storage.tunnel_surfaces or {}
  -- What is known of each surface's road networks: { made = tick, stale = bool, count = networks,
  -- points = { [tile key] = network, or false off road }, portals = list (see `portals_of`),
  -- floods = the networks flooded so far, every tile of each (see `net_of`), tiled = true (its
  -- floods are one a network, kept so tile by tile: see `apply`) }.
  storage.tunnel_nets = storage.tunnel_nets or {}
end

-- A tile's key: a number (a text key for each of a network's thousands of tiles was most of what
-- flooding one cost). Maps reach a million tiles each way from the centre.
local function key(x, y)
  return (x + 2097152) * 4194304 + y + 2097152
end

-- The centre of the tile in front of a portal (one tile wide and two deep, its centre between its
-- two tiles): where freighters drive in and come out.
function tunnels.entry(entity)
  local facing = FACING[entity.direction] or FACING[defines.direction.north]
  local position = entity.position
  return {
    x = math.floor(position.x + facing[1] * 1.5) + 0.5,
    y = math.floor(position.y + facing[2] * 1.5) + 0.5,
  }
end

-- The portal at the other end of `entity`'s tunnel, if it has one.
local function partner(entity)
  local neighbours = entity.fluidbox_neighbours
  for _, entities in pairs(neighbours or {}) do
    for _, other in pairs(entities) do
      if other.valid and other.name == tunnels.name then
        return other
      end
    end
  end
  return nil
end
tunnels.partner = partner

-- Whether the road beside tile x, y of a flooded network (`tiles`, the tile itself taken out) is
-- still in one piece without it: its road neighbours all reach each other round it, through the
-- eight tiles about it. Then no way led through it that doesn't lead round it, and the network is
-- whole.
local function joined(tiles, x, y)
  local north, east = tiles[key(x, y - 1)], tiles[key(x + 1, y)]
  local south, west = tiles[key(x, y + 1)], tiles[key(x - 1, y)]
  local beside = (north and 1 or 0) + (east and 1 or 0) + (south and 1 or 0) + (west and 1 or 0)
  if beside < 2 then
    return true
  end
  -- Two neighbours next to each other reach each other through the corner tile between them.
  local links = (north and east and tiles[key(x + 1, y - 1)] and 1 or 0)
    + (east and south and tiles[key(x + 1, y + 1)] and 1 or 0)
    + (south and west and tiles[key(x - 1, y + 1)] and 1 or 0)
    + (west and north and tiles[key(x - 1, y - 1)] and 1 or 0)
  return links >= beside - 1
end

-- More tiles changed at once than this are not gone through one by one: what is known is forgotten.
local TILES_AT_ONCE = 1000

-- The flood a tile is on (its place in `floods`), if any.
local function flood_at(floods, at)
  for place = 1, #floods do
    if floods[place].tiles[at] then
      return place
    end
  end
  return nil
end

-- The four tiles beside one.
local BESIDE = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

-- The tiles of an event (`tiles`: each with its `position`), as the surface has them now, applied
-- to the networks flooded so far (`nets.floods`, see `net_of`), so a tile laid or removed doesn't
-- cost a flood of the whole network (one of 14,000 tiles takes 20 ms and more: a player's report,
-- November 15, 2026, of road laid and removed a tile at a time). Each flood holds every tile of
-- its network, one flood a network, and stays so:
-- * Road removed leaves its network. One it may have cut in two (`joined`) is forgotten with its
--   points, and flooded again when next asked about; any other is still whole. In turn, so each
--   is judged with the tiles removed before it gone.
-- * Road laid beside a flooded network joins it, with the tiles laid beside it in the same event,
--   and makes one of two it lies between, under the lower of their numbers. Where it also lies
--   beside road on no flooded network, what that road reaches isn't known: all that is known is
--   stale, and made afresh as for road laid with its tiles not given (`changed`).
-- Tiles on no flooded network change nothing known: their road is flooded when asked about.
local function apply(nets, surface, tiles)
  local points, floods = nets.points, nets.floods or {}
  -- The tiles that are road now, on no flooded network: by key, and their keys in turn.
  local laid, queue = {}, {}
  for index = 1, #tiles do
    local position = tiles[index].position
    local x, y = position.x or position[1], position.y or position[2]
    local at = key(x, y)
    local tile = surface.get_tile(x, y)
    local on = flood_at(floods, at)
    if tile.valid and ROAD_TILES[tile.name] then
      if not (on or laid[at]) then
        -- Not known as off road any more.
        points[at] = nil
        laid[at] = { x, y }
        queue[#queue + 1] = at
      end
    else
      if points[at] then
        points[at] = nil
      end
      if on then
        local flood = floods[on]
        flood.tiles[at] = nil
        if not joined(flood.tiles, x, y) then
          table.remove(floods, on)
          for point, id in pairs(points) do
            if id == flood.net then
              points[point] = nil
            end
          end
        end
      end
    end
  end
  -- Each tile laid, and again when a tile beside it has joined a network.
  local place = 1
  while place <= #queue do
    local at = queue[place]
    local tile = laid[at]
    place = place + 1
    local into
    for _, step in ipairs(tile and BESIDE or {}) do
      local found = flood_at(floods, key(tile[1] + step[1], tile[2] + step[2]))
      local other = found and floods[found]
      if other and not into then
        into = other
        into.tiles[at] = true
      elseif other and other ~= into then
        -- Two networks known apart, now one, under the lower of their numbers: one flood holds
        -- the tiles of both.
        if other.net < into.net then
          into, other = other, into
        end
        for joining in pairs(other.tiles) do
          into.tiles[joining] = true
        end
        for point, id in pairs(points) do
          if id == other.net then
            points[point] = into.net
          end
        end
        for index = #floods, 1, -1 do
          if floods[index] == other then
            table.remove(floods, index)
          end
        end
      end
    end
    if into then
      laid[at] = nil
      for _, step in ipairs(BESIDE) do
        local x, y = tile[1] + step[1], tile[2] + step[2]
        local beside = key(x, y)
        if laid[beside] then
          queue[#queue + 1] = beside
        elseif not flood_at(floods, beside) then
          local other = surface.get_tile(x, y)
          if other.valid and ROAD_TILES[other.name] then
            nets.stale = true
          end
        end
      end
    end
  end
end

-- Road changed on a surface: what is known of its networks follows. With the event's `tiles`
-- (their positions), each is applied to it (`apply`) and nothing is forgotten. Without them (a
-- portal built, removed or turned, a configuration change), with more of them than
-- TILES_AT_ONCE, or for what a save from before `apply` knows (not `tiled`: its floods could
-- share a network), it is forgotten: at once (`now`: road removed can split a network), or, for
-- road laid, once a second has passed since it was last worked out (laying only joins networks:
-- until then a freighter may go through a tunnel where road now joins the two, which still gets it
-- there).
function tunnels.changed(surface_index, now, tiles)
  init_storage()
  local nets = storage.tunnel_nets[surface_index]
  if not nets then
    return
  end
  local surface = tiles and nets.tiled and #tiles <= TILES_AT_ONCE and game.surfaces[surface_index]
  if surface then
    return apply(nets, surface, tiles)
  end
  if now then
    storage.tunnel_nets[surface_index] = nil
  else
    nets.stale = true
  end
end

-- A portal built (by anyone) or cloned.
function tunnels.add(entity)
  if not (entity and entity.valid and entity.name == tunnels.name) then
    return false
  end
  init_storage()
  local id = entity.unit_number
  if not storage.tunnel_portals[id] then
    -- Its surface is noted now: once it is gone, an entity answers only `valid`.
    storage.tunnel_portals[id] = { entity = entity, surface_index = entity.surface_index }
    local surfaces = storage.tunnel_surfaces
    surfaces[entity.surface_index] = (surfaces[entity.surface_index] or 0) + 1
    script.register_on_object_destroyed(entity)
  end
  tunnels.changed(entity.surface_index, true)
  return true
end

-- A portal gone, by its unit number: returns its surface index, or nil if it wasn't one.
function tunnels.removed(unit_number)
  local portals = storage.tunnel_portals
  local portal = portals and portals[unit_number]
  if not portal then
    return nil
  end
  portals[unit_number] = nil
  local surface_index = portal.surface_index
  local surfaces = storage.tunnel_surfaces
  surfaces[surface_index] = (surfaces[surface_index] or 1) - 1
  if surfaces[surface_index] <= 0 then
    surfaces[surface_index] = nil
  end
  storage.tunnel_nets[surface_index] = nil
  return surface_index
end

-- Every portal in the game, after a configuration change (or for a save from before tunnels).
function tunnels.add_all()
  init_storage()
  storage.tunnel_portals, storage.tunnel_surfaces, storage.tunnel_nets = {}, {}, {}
  -- Roads measured, and questions and waits about them, start afresh too: the searches waiting do
  -- (logistics, on_configuration_changed), and a freighter waiting for its plan plans again once
  -- its wait has lasted SEARCH_TIMEOUT (check_trip).
  storage.tunnel_legs, storage.tunnel_leg_asks, storage.tunnel_waiters = nil, nil, nil
  if not prototypes.entity[tunnels.name] then
    return
  end
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({ name = tunnels.name })) do
      tunnels.add(entity)
    end
  end
end

-- Whether a surface has any portal at all.
local function has_tunnels(surface_index)
  local surfaces = storage.tunnel_surfaces
  return surfaces ~= nil and surfaces[surface_index] ~= nil
end
tunnels.on = has_tunnels

-- What is known of a surface's networks, made afresh when forgotten, or when stale and a second
-- old. Each paired portal is listed once per end: { id, entity, entry, other (its partner's place
-- in the list), length (entry to entry) }.
local function nets_of(surface_index)
  local nets = storage.tunnel_nets[surface_index]
  if nets and nets.stale and game.tick - nets.made >= FORGET_TICKS then
    nets = nil
  end
  if nets then
    return nets
  end
  nets = { made = game.tick, count = 0, points = {}, portals = {}, tiled = true }
  storage.tunnel_nets[surface_index] = nets
  local places = {}
  for id, registered in pairs(storage.tunnel_portals) do
    local entity = registered.entity
    if entity.valid and registered.surface_index == surface_index then
      local other = partner(entity)
      if other then
        local list = nets.portals
        local entry = tunnels.entry(entity)
        list[#list + 1] = {
          id = id,
          entity = entity,
          entry = entry,
          at = key(math.floor(entry.x), math.floor(entry.y)),
          partner = other.unit_number,
        }
        places[id] = #list
      end
    end
  end
  for _, portal in ipairs(nets.portals) do
    portal.other = places[portal.partner]
    local other = portal.other and nets.portals[portal.other]
    if other then
      local dx, dy = other.entry.x - portal.entry.x, other.entry.y - portal.entry.y
      portal.length = math.sqrt(dx * dx + dy * dy)
    end
  end
  return nets
end

-- The road network `position` is on (a number), or false if it isn't on road. Unknown, its
-- network is flooded once, noting every portal entry and depot loading zone it reaches, and kept
-- with what is known of the surface (`nets.floods`: { tiles = { [tile key] = true }, net } for
-- each, in storage, so every player's game agrees), so points asked about later, where a freighter
-- stands, say, need no flood of their own. Tiles laid and removed since are put on it and taken
-- off it (`apply`), so it lasts until a removal may have cut it in two, or all that is known is
-- forgotten (`changed`, nets_of). A flood reads every tile of the network, 10 ms and more for one
-- of 14,000 tiles: kept only for the tick, each tick in which a freighter planned its way from
-- where it stood flooded it again (a player's report, November 15, 2026).
-- A network keeps its number while what is known of the surface lasts: one flooded again (from a
-- point on road that joined it to road never flooded, or laid with its tiles not known) takes the
-- number of any point already remembered on it, so points remembered on it before still agree (a
-- new number left them on a network with no portals, and routes from them found no tunnel:
-- Pullfrog's review of 4d4f64a), and it replaces every flood it holds a tile of: those kept under
-- that number, and one left with no point on it. It can have joined networks remembered apart:
-- they become one, under the lowest of their numbers.
local function net_of(nets, surface, position)
  local x, y = math.floor(position.x), math.floor(position.y)
  local wanted = key(x, y)
  local points = nets.points
  local known = points[wanted]
  if known ~= nil then
    return known
  end
  local floods = nets.floods
  if floods then
    for _, flood in ipairs(floods) do
      if flood.tiles[wanted] then
        points[wanted] = flood.net
        return flood.net
      end
    end
  end
  local tiles = surface.get_connected_tiles({ x, y }, ROADS)
  if #tiles == 0 then
    points[wanted] = false
    return false
  end
  -- (`key`, written out: this runs for every tile of the network.)
  local set = {}
  for index = 1, #tiles do
    local tile = tiles[index]
    set[(tile.x + 2097152) * 4194304 + tile.y + 2097152] = true
  end
  -- The number of any point remembered on it.
  local seen, net = {}, nil
  for point, id in pairs(points) do
    if id and set[point] then
      seen[id] = true
      net = net and math.min(net, id) or id
    end
  end
  if not net then
    nets.count = nets.count + 1
    net = nets.count
  elseif next(seen, next(seen)) then
    -- Networks remembered apart, joined since: every point on any of them takes the one number.
    for point, id in pairs(points) do
      if id and seen[id] then
        points[point] = net
      end
    end
  end
  -- It holds every tile of the floods kept under those numbers, and of any other with a tile on it
  -- (a flood whose points were all removed, joined since to road never flooded): this one stands
  -- for them, so no two floods share a tile, and a tile removed leaves the one flood it is on.
  -- A flood's tiles are road joined to each other, so one tile tells.
  for place = #(floods or {}), 1, -1 do
    local flood = floods[place]
    if seen[flood.net] or set[next(flood.tiles)] then
      table.remove(floods, place)
    end
  end
  -- The points worth remembering: where a route can start, end or go under.
  for _, portal in ipairs(nets.portals) do
    local entry = key(math.floor(portal.entry.x), math.floor(portal.entry.y))
    if set[entry] then
      points[entry] = net
    end
  end
  for _, zone in ipairs(tunnels.zones and tunnels.zones(surface.index) or {}) do
    local at = key(math.floor(zone.x), math.floor(zone.y))
    if set[at] then
      points[at] = net
    end
  end
  points[wanted] = net
  floods = floods or {}
  nets.floods = floods
  floods[#floods + 1] = { tiles = set, net = net }
  return net
end

-- Road lengths the pathfinder measured between points (a tunnel's entry, a depot's loading zone,
-- where a freighter stood), so that a way through tunnels is weighed by the road it really takes,
-- as the road round it is (the owner, November 14, 2026: "There should never be a penalty for
-- underground road path even multiple in series"). Per surface: { cut = how many times road was
-- removed there, made = tick, lengths = { [leg] = tiles, or false for no road }, measured = { [leg]
-- = tick of its answer }, fresh = tick, stale = road laid since `fresh`, asked = { [leg] = { tick,
-- id } of the question to the pathfinder } }. Forgotten at once when road is removed there, with
-- every question asked before: their answers are of the road as it was, so they are dropped and
-- nobody waits for them any more. Road laid can only make a road shorter, so a road measured before
-- still counts, no longer than that, while it is measured again: at most once a second
-- (FORGET_TICKS), as the networks are forgotten, the lengths measured until then stop being
-- `fresh`. A way is then worked out first as if they weren't known (their straight line), and those
-- on it asked again, then with them, so a plan waits only for roads never measured. Robots lay road
-- a tile at a time, and forgetting what was measured kept a freighter whose plan takes a few
-- answers waiting for as long as they worked, every answer slower than a second forgotten as it
-- came (the reviews of 0633faa and 3569498). An answer to a question asked before road was only
-- laid is taken. All are forgotten after LEG_MEMORY_TICKS in any case (another mod may change tiles
-- without an event), with the questions unanswered for ASK_TICKS by then and whoever waited for
-- them. A question unanswered after ASK_TICKS (lost with a save loaded meanwhile, say) is asked
-- again, as a search's is.
local LEG_MEMORY_TICKS = 5 * 60 * 60
local ASK_TICKS = 10 * 60

-- Asks the pathfinder for a leg's road (set by scripts/routes.lua): returns the request's id.
tunnels.ask = nil
-- Called with each owner waiting for a leg once it is measured (set by scripts/logistics.lua):
-- `busy` when the pathfinder couldn't answer this time.
tunnels.resume = nil

-- A surface's questions (`asked`) whose answers won't count, and every owner waiting for them:
-- all of them, or (`overdue`) those unanswered for ASK_TICKS.
local function retire(surface_index, asked, overdue)
  local asks = storage.tunnel_leg_asks or {}
  local waiting = storage.tunnel_waiters and storage.tunnel_waiters[surface_index] or {}
  for leg, question in pairs(asked) do
    if not overdue or game.tick - question.tick >= ASK_TICKS then
      asks[question.id], waiting[leg], asked[leg] = nil, nil, nil
    end
  end
end

local function legs_of(surface_index)
  storage.tunnel_legs = storage.tunnel_legs or {}
  local legs = storage.tunnel_legs[surface_index]
  -- (A table without `fresh` or `spans` is from before them: made afresh.)
  if not (legs and legs.fresh and legs.spans) or game.tick - legs.made >= LEG_MEMORY_TICKS then
    local asked = legs and legs.asked or {}
    retire(surface_index, asked, true)
    legs = {
      cut = legs and legs.cut or 0,
      made = game.tick,
      fresh = game.tick,
      lengths = {},
      measured = {},
      spans = {},
      asked = asked,
    }
    storage.tunnel_legs[surface_index] = legs
  elseif legs.stale and game.tick - legs.fresh >= FORGET_TICKS then
    legs.fresh, legs.stale = game.tick, nil
  end
  return legs
end

-- How near tiles that changed a road counts as passing them, in tiles: a freighter's width, how
-- far short of its goal a route may end (the arrival radius), and the rounding of both.
local NEAR = 2

-- Whether tiles removed within x1..x2, y1..y2 (tile positions) can have been on the road of
-- `length` between two points. Every point of a road that long lies within that sum of distances
-- from its two ends, so tiles farther off than that were never on it: it is still there, as long
-- as it was, and removing road makes no other shorter. The tiles' box stands for each of them:
-- none is nearer either end than it is.
local function passes(ax, ay, bx, by, length, x1, y1, x2, y2)
  local reach = length + NEAR
  x2, y2 = x2 + 1, y2 + 1
  local dx = ax < x1 and x1 - ax or ax > x2 and ax - x2 or 0
  local dy = ay < y1 and y1 - ay or ay > y2 and ay - y2 or 0
  if dx > reach or dy > reach then
    return false
  end
  local ex = bx < x1 and x1 - bx or bx > x2 and bx - x2 or 0
  local ey = by < y1 and y1 - by or by > y2 and by - y2 or 0
  return math.sqrt(dx * dx + dy * dy) + math.sqrt(ex * ex + ey * ey) <= reach
end

-- The box of an event's tiles (each with its `position`): the least and greatest x and y. Nil
-- with no tiles, or more than are gone through one by one (TILES_AT_ONCE).
function tunnels.box(tiles)
  if not tiles or #tiles == 0 or #tiles > TILES_AT_ONCE then
    return nil
  end
  local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
  for index = 1, #tiles do
    local position = tiles[index].position
    local x, y = position.x or position[1], position.y or position[2]
    x1, y1, x2, y2 = math.min(x1, x), math.min(y1, y), math.max(x2, x), math.max(y2, y)
  end
  return x1, y1, x2, y2
end

-- Road laid (`added`) or removed (`removed`) on a surface, or both in one event (a script's, of
-- road and another tile: control.lua) (scripts/logistics.lua, on_roads_changed). Laid: the roads
-- measured there are measured again, those measured as none too, as laid road can make a road
-- shorter, or one where there was none. Removed: those the tiles removed (within x1..x2, y1..y2:
-- tunnels.box) can have been on (`passes`) are forgotten, and the others stand; with the tiles not
-- known (no box), all are forgotten. Before, all were whatever was removed: after one tile gone
-- anywhere on a map of 500 freighters and 30 tunnels, every plan asked the pathfinder about its
-- roads again, thousands of questions over ten seconds and more. Road removed leaves a road
-- measured as none as none. Questions asked before a removal are dropped whatever they asked, with
-- whoever waited for them: their answers may be of the road as it was.
function tunnels.forget(surface_index, added, removed, x1, y1, x2, y2)
  local legs = storage.tunnel_legs and storage.tunnel_legs[surface_index]
  if not legs then
    return
  end
  if added then
    legs.stale = true
  end
  if not removed then
    return
  end
  retire(surface_index, legs.asked)
  if not (x1 and legs.spans) then
    storage.tunnel_legs[surface_index] = {
      cut = legs.cut + 1,
      made = game.tick,
      fresh = game.tick,
      lengths = {},
      measured = {},
      spans = {},
      asked = {},
    }
    return
  end
  legs.cut = legs.cut + 1
  local lengths, measured, spans = legs.lengths, legs.measured, legs.spans
  local far_x, far_y = x2 + 1, y2 + 1
  for leg, length in pairs(lengths) do
    if length then
      local span = spans[leg]
      -- (One with no span was measured for a save from before them.)
      local gone = not span
      if span then
        -- (Most are far off: one end farther from the tiles than the road is long, told
        -- without `passes`.)
        local reach = length + NEAR
        local ax, ay = span[1], span[2]
        gone = ax >= x1 - reach
          and ax <= far_x + reach
          and ay >= y1 - reach
          and ay <= far_y + reach
          and passes(ax, ay, span[3], span[4], length, x1, y1, x2, y2)
      end
      if gone then
        lengths[leg], measured[leg], spans[leg] = nil, nil, nil
      end
    end
  end
end

-- Whether the rest of a freighter's way is clear of tiles changed within x1..x2, y1..y2: no road
-- it has yet to drive can have been changed by them (`passes`), so its way is still there, and
-- still the shortest (road removed makes no other shorter). `plan`: its plan as scripts/logistics.lua's
-- drive keeps it ({ to, hops, step }, the hops as tunnels.plan returned them, with where they start
-- and the length of each road between them), or nil for one standing at `origin`, where it last
-- arrived.
function tunnels.untouched(plan, origin, x1, y1, x2, y2)
  if not plan then
    return origin ~= nil and not passes(origin.x, origin.y, origin.x, origin.y, 0, x1, y1, x2, y2)
  end
  local hops = plan.hops
  local roads, from = hops.roads, hops.from
  if not (roads and from and #roads == #hops + 1) then
    -- A plan from before they were kept.
    return false
  end
  for index = plan.step, #roads do
    local a = index == 1 and from or hops[index - 1].exit
    local b = hops[index] and hops[index].entry or plan.to
    if passes(a.x, a.y, b.x, b.y, roads[index], x1, y1, x2, y2) then
      return false
    end
  end
  return true
end

-- A leg's key, the same either way along it, by the tiles of its ends.
local function leg_key(a, b)
  local ax, ay, bx, by = math.floor(a.x), math.floor(a.y), math.floor(b.x), math.floor(b.y)
  if ax > bx or (ax == bx and ay > by) then
    ax, ay, bx, by = bx, by, ax, ay
  end
  return ax .. "," .. ay .. "," .. bx .. "," .. by
end

local function distance(a, b)
  local dx, dy = a.x - b.x, a.y - b.y
  return math.sqrt(dx * dx + dy * dy)
end

-- Leg keys made so far, by the tile keys of the leg's two ends: a plan weighs the road from each
-- tunnel's way out to every other mouth, and making the text of each key anew was most of what a
-- plan cost (about 1 ms with 30 tunnels on one network). Lua only, and never read for anything
-- else: a key is the same whenever it is made, so it doesn't matter that players who joined later
-- remember fewer. Started afresh when it holds LEG_KEYS of them (freighters plan from wherever
-- they stand).
local LEG_KEYS = 20000
local leg_keys, leg_keys_made = {}, 0
local function leg_between(from_tile, to_tile, a, b)
  local row = leg_keys[from_tile]
  local leg = row and row[to_tile]
  if not leg then
    if leg_keys_made >= LEG_KEYS then
      leg_keys, leg_keys_made, row = {}, 0, nil
    end
    if not row then
      row = {}
      leg_keys[from_tile] = row
    end
    leg = leg_key(a, b)
    row[to_tile] = leg
    leg_keys_made = leg_keys_made + 1
  end
  return leg
end

-- A road's length, measured just now, between `a` and `b` (`length`: false for no road), and
-- where it runs (`spans`: its two ends, for tunnels.forget).
local function measured_now(legs, leg, a, b, length)
  legs.lengths[leg], legs.measured[leg] = length, game.tick
  local span = legs.spans[leg]
  if not (span and span[1] == a.x and span[2] == a.y and span[3] == b.x and span[4] == b.y) then
    legs.spans[leg] = { a.x, a.y, b.x, b.y }
  end
end

-- The shortest way for tunnels.plan, a Dijkstra over its `points` (`on`: their networks, `tiles`:
-- their tiles' keys; see there), road legs weighed by `legs`: measured since road was last laid
-- there, or (`stale`) before that too; any other as its straight line. Returns the tunnels to go
-- through in turn (with `from`, where the way starts, and `roads`, the length of each road of it
-- in turn: one more than its tunnels), the way's length and its road legs counted as their
-- straight line ({ leg, from, to } each), or nil for no way at all.
local function shortest(legs, portals, points, on, tiles, road, stale)
  local count = #portals
  local lengths, measured, fresh = legs.lengths, legs.measured, legs.fresh
  -- `by[state]`: how it was reached from previous[state]: by the road with that leg key (`sure`:
  -- measured, `far`: its length as counted), or through the tunnel of that portal.
  local best, previous, by, done, sure, far = { [1] = 0 }, {}, {}, {}, {}, {}
  while true do
    local current, shortest_cost = nil, math.huge
    for state, cost in pairs(best) do
      if not done[state] and cost < shortest_cost then
        current, shortest_cost = state, cost
      end
    end
    if not current or current == 2 then
      break
    end
    done[current] = true
    -- On road to `to` and every portal of its network (a mouth off road is on none), and from
    -- `from` to `to` wherever the pathfinder found a road (just laid, it may join networks still
    -- known apart).
    local net = (current == 1 or current > 2 + count) and on[current]
    if net or current == 1 then
      local a, from_tile = points[current], tiles[current]
      for state = 2, count + 2 do
        local direct = current == 1 and state == 2 and road
        if (net and state ~= current and not done[state] and on[state] == net) or direct then
          local b, to_tile = points[state], tiles[state]
          local leg = leg_between(from_tile, to_tile, a, b)
          local length = lengths[leg]
          if length ~= nil and not stale and measured[leg] < fresh then
            length = nil
          end
          -- Within one tile (a freighter just out of a tunnel, at its mouth), the straight line is
          -- the road.
          local known = length ~= nil or from_tile == to_tile
          if length == nil then
            length = distance(a, b)
          end
          if length then
            local cost = shortest_cost + length
            if not best[state] or cost < best[state] then
              best[state], previous[state], by[state], sure[state], far[state] = cost, current, leg, known, length
            end
          end
        end
      end
    end
    -- Through this portal's tunnel, to a mouth on road.
    local portal = current > 2 and portals[(current - 3) % count + 1]
    local other = portal and portal.other and portal.length and 2 + count + portal.other
    if other and on[other] and not done[other] then
      local cost = shortest_cost + portal.length
      if not best[other] or cost < best[other] then
        best[other], previous[other], by[other] = cost, current, portal
      end
    end
  end
  if not best[2] then
    return nil
  end
  -- The way back from `to`: its tunnels, its roads, and those of them not yet measured.
  local hops, roads, unknown, state = {}, {}, {}, 2
  while state ~= 1 do
    local how, before = by[state], previous[state]
    if type(how) == "string" then
      if not sure[state] then
        unknown[#unknown + 1] = { leg = how, from = points[before], to = points[state] }
      end
      table.insert(roads, 1, far[state])
    else
      table.insert(hops, 1, {
        entry = how.entry,
        exit = portals[how.other].entry,
        length = how.length,
        from = how.id,
        to = portals[how.other].id,
      })
    end
    state = before
  end
  hops.roads, hops.from = roads, { x = points[1].x, y = points[1].y }
  return hops, best[2], unknown
end

-- Asks the pathfinder about the road legs `unknown` (from shortest), unless asked within ASK_TICKS.
local function measure(surface, surface_index, force, legs, unknown)
  storage.tunnel_leg_asks = storage.tunnel_leg_asks or {}
  for _, leg in ipairs(unknown) do
    local asked = legs.asked[leg.leg]
    if not asked or game.tick - asked.tick >= ASK_TICKS then
      if asked then
        -- Its answer won't count now: the question is asked again.
        storage.tunnel_leg_asks[asked.id] = nil
      end
      local id = tunnels.ask(surface, force, leg.from, leg.to)
      legs.asked[leg.leg] = { tick = game.tick, id = id }
      storage.tunnel_leg_asks[id] =
        { surface_index = surface_index, leg = leg.leg, from = leg.from, to = leg.to, cut = legs.cut }
    end
  end
end

-- The way from `from` to `to` on a surface, through any number of tunnels or none, as the shortest
-- by road the pathfinder measured: a Dijkstra over the two ends and every tunnel entry, its road
-- legs measured, or counted as the straight line (a road is never shorter) until they are. Once
-- every road leg of the shortest way is measured, no other can be shorter; until then, those legs
-- are asked of the pathfinder (`tunnels.ask`) and `waiter` (see tunnels.resume) waits for them,
-- unless they were only measured before road was last laid there: the way is then the shortest
-- with those, while they are measured again.
-- `road`: the road from `from` to `to` if just measured (a search's answer: false for none).
-- Returns the tunnels to go through in turn ({ entry, exit, length, from, to } each: where to drive
-- in, where it comes out, how far apart, and the two portals' unit numbers; none for the road) and
-- the way's length; false while waiting; nil when there is nothing to weigh (no tunnel on the
-- surface, an end off road, no way at all): the road, if any, as the pathfinder finds it. The
-- tunnels come with where the way starts (`from`) and the length of each road of it (`roads`),
-- for tunnels.untouched.
-- Few portals are expected, so every one is looked at for each step.
function tunnels.plan(surface_index, from, to, road, force, waiter)
  if not (has_tunnels(surface_index) and from and to) then
    return nil
  end
  local nets = nets_of(surface_index)
  local portals = nets.portals
  local surface = game.surfaces[surface_index]
  local start, goal = net_of(nets, surface, from), net_of(nets, surface, to)
  if not (start and goal) then
    return nil
  end
  local legs = legs_of(surface_index)
  if road ~= nil then
    measured_now(legs, leg_key(from, to), from, to, road)
  end
  -- States: 1 is at `from`, 2 at `to`; 2 + i at portal i's entry, come by road, and 2 + count + i
  -- there, come out of its partner's tunnel. Only `from` and a tunnel's way out go on by road: two
  -- roads one after the other are never shorter than the road from one end to the other, so asking
  -- about them would only cost the pathfinder's time.
  local count = #portals
  local points, on = { from, to }, { start, goal }
  local tiles = { key(math.floor(from.x), math.floor(from.y)), key(math.floor(to.x), math.floor(to.y)) }
  local known = nets.points
  for index, portal in ipairs(portals) do
    local entry = portal.entry
    -- (What is known from a save before `at`.)
    local at = portal.at or key(math.floor(entry.x), math.floor(entry.y))
    local net = known[at]
    if net == nil then
      net = net_of(nets, surface, entry)
    end
    points[2 + index], points[2 + count + index] = entry, entry
    tiles[2 + index], tiles[2 + count + index] = at, at
    on[2 + index], on[2 + count + index] = net, net
  end
  local hops, length, unknown = shortest(legs, portals, points, on, tiles, road, false)
  if not hops then
    return nil
  end
  if #unknown == 0 then
    return hops, length
  end
  measure(surface, surface_index, force, legs, unknown)
  -- Roads measured before road was laid, asked again just now: meanwhile, the way with them.
  for _, leg in ipairs(unknown) do
    if legs.lengths[leg.leg] ~= nil then
      local stale_hops, stale_length, missing = shortest(legs, portals, points, on, tiles, road, true)
      if stale_hops and #missing == 0 then
        return stale_hops, stale_length
      elseif stale_hops then
        measure(surface, surface_index, force, legs, missing)
        unknown = missing
      end
      break
    end
  end
  storage.tunnel_waiters = storage.tunnel_waiters or {}
  local waiting = storage.tunnel_waiters[surface_index] or {}
  storage.tunnel_waiters[surface_index] = waiting
  for _, leg in ipairs(unknown) do
    waiting[leg.leg] = waiting[leg.leg] or {}
    waiting[leg.leg][waiter.id] = waiter
  end
  return false
end

-- A pathfinder answer, if it was a leg's (`length`: the road's, nil for none): remembered for the
-- road it was asked about, and every owner waiting for the leg resumes. Returns whether it was.
-- Only a leg's current question is kept (`storage.tunnel_leg_asks`): one asked again, asked before
-- road was removed, or still unanswered when the roads measured expired is no longer there, so its
-- answer changes nothing and resumes nobody (Pullfrog's review of 3569498: an old busy answer
-- cancelled the search waiting for the question asked after the removal).
function tunnels.answered(id, length, busy)
  local asks = storage.tunnel_leg_asks
  local ask = asks and asks[id]
  if not ask then
    return false
  end
  asks[id] = nil
  local legs = storage.tunnel_legs and storage.tunnel_legs[ask.surface_index]
  if not (legs and legs.fresh and legs.cut == ask.cut) then
    return true
  end
  legs.asked[ask.leg] = nil
  if not busy and ask.to and legs.spans then
    measured_now(legs, ask.leg, ask.from, ask.to, length or false)
  elseif not busy then
    -- (Asked by a save from before a question kept where it leads: no span, so any tile changed
    -- counts as changing it.)
    legs.lengths[ask.leg], legs.measured[ask.leg] = length or false, game.tick
  end
  local waiting = storage.tunnel_waiters and storage.tunnel_waiters[ask.surface_index]
  local waiters = waiting and waiting[ask.leg]
  if waiters then
    waiting[ask.leg] = nil
    -- In the order they began waiting, the same in every player's game.
    local list = {}
    for _, waiter in pairs(waiters) do
      list[#list + 1] = waiter
    end
    table.sort(list, function(a, b)
      return a.order < b.order
    end)
    for _, waiter in ipairs(list) do
      tunnels.resume(waiter, busy)
    end
  end
  return true
end

-- The way out of a portal's mouth, as an orientation (0 north, 0.25 east...), if it is still there.
function tunnels.facing(unit_number)
  local portal = storage.tunnel_portals and storage.tunnel_portals[unit_number]
  local entity = portal and portal.entity
  return entity and entity.valid and entity.direction / 16 or nil
end

-- How a freighter comes out of portal `unit_number`, whose entry tile's centre is `exit`: where it
-- appears (just inside the mouth's edge, on the entry tile), the first point it drives to (straight
-- out: a tile on, if that is road too, else the entry tile's centre) and the way it faces (out of
-- the mouth). The game turns a unit to the first point of its route the moment it is given one, and
-- the route on from the entry tile often starts across the road, so without this first stretch
-- straight out it was never seen to leave the mouth (the owner's video, November 8, 2026). Nil if
-- the portal is gone.
-- It appears 0.25 from the entry tile's centre, so its collision box (0.2 each way) ends 0.05 short
-- of the portal's tile. At 0.3 the box ended on that edge, and the game, which rounds positions to
-- 1/256 tile towards zero, put it on the edge itself out of a mouth facing west or north at negative
-- coordinates: touching the portal's tile, which is off road, so no route led on from there, and a
-- loaded freighter took its load back to the provider (the owner's save, November 8, 2026).
local WAY_OUT_INSET = 0.25
function tunnels.way_out(unit_number, exit)
  local portal = storage.tunnel_portals and storage.tunnel_portals[unit_number]
  local entity = portal and portal.entity
  if not (entity and entity.valid) then
    return nil
  end
  local facing = FACING[entity.direction] or FACING[defines.direction.north]
  local start = { x = exit.x - facing[1] * WAY_OUT_INSET, y = exit.y - facing[2] * WAY_OUT_INSET }
  local beyond = { x = exit.x + facing[1], y = exit.y + facing[2] }
  local tile = entity.surface.get_tile(math.floor(beyond.x), math.floor(beyond.y))
  local out = tile.valid and ROAD_TILES[tile.name] and beyond or { x = exit.x, y = exit.y }
  return start, out, entity.direction / 16
end

-- Whether a tunnel planned by `route` is still there, its two portals still paired.
function tunnels.open(hop)
  local portals = storage.tunnel_portals or {}
  local entrance, exit = portals[hop.from], portals[hop.to]
  entrance, exit = entrance and entrance.entity, exit and exit.entity
  if not (entrance and exit and entrance.valid and exit.valid) then
    return false
  end
  local other = partner(entrance)
  return other ~= nil and other.unit_number == hop.to
end

function tunnels.on_surface_removed(surface_index)
  if storage.tunnel_portals then
    for id, portal in pairs(storage.tunnel_portals) do
      if portal.surface_index == surface_index then
        storage.tunnel_portals[id] = nil
      end
    end
  end
  if storage.tunnel_surfaces then
    storage.tunnel_surfaces[surface_index] = nil
  end
  if storage.tunnel_nets then
    storage.tunnel_nets[surface_index] = nil
  end
  if storage.tunnel_legs then
    storage.tunnel_legs[surface_index] = nil
  end
  if storage.tunnel_waiters then
    storage.tunnel_waiters[surface_index] = nil
  end
  if storage.tunnel_leg_asks then
    for id, ask in pairs(storage.tunnel_leg_asks) do
      if ask.surface_index == surface_index then
        storage.tunnel_leg_asks[id] = nil
      end
    end
  end
end

return tunnels
