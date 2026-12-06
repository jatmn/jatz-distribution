-- SPDX-License-Identifier: LGPL-3.0-only
-- Depot settings in blueprints, copy and paste and undo: what a blueprint entry keeps of a depot
-- (its tags), and a depot built from a ghost taking them back. Split out of scripts/logistics.lua,
-- whose main chunk had reached Lua's limit of 200 locals (issue #69). logistics.lua keeps the entry
-- points (`logistics.setup_blueprint`, `logistics.apply_tags` and the others), and hands this
-- module the helpers it shares with it when it loads (blueprints.install).
local depot_circuit = require("scripts.depot-circuit")
local robot_requests = require("scripts.freighter-requests")
local robot_access = require("scripts.robot-access")
local collection = require("scripts.storage-depot")
local switching = require("scripts.circuit-switch")
local quality = require("scripts.quality")
local research = require("scripts.research")

local blueprints = {}

local item_name, freighter_total = robot_requests.item_name, robot_requests.freighter_total

-- scripts/logistics.lua, and its helpers, from blueprints.install.
local logistics, request_depot, fleet_depot, supplying_depot, PRIORITY_DEFAULT, FREIGHTER, LIQUID

-- Blueprints (and copy and paste) of request depots keep their request and their freighters (in
-- the slot, out and coming) as tags: the depot built from the ghost asks robots for the freighters
-- into its truck chest (apply_tags), and they move into the slot. Blueprints from before also hold
-- them as an insert plan into the chest, which the depot built asks of its truck chest instead
-- (see trim_freighter_requests).
local REQUEST_TAG = "jatz_request"
local FREIGHTERS_TAG = "jatz_freighters"
local FROM_BUFFERS_TAG = "jatz_from_buffers"
local PRIORITY_TAG = "jatz_priority"
local FULL_LOADS_TAG = "jatz_full_loads"
local MINIMUM_LOAD_TAG = "jatz_minimum_load"
local STORAGE_TAG = "jatz_freighter_storage"
local TRASH_TAG = "jatz_trash_unrequested"
-- { enabled = true or nil, condition = CircuitCondition, mode = "contents" or nil }, when any is set.
local CIRCUIT_TAG = "jatz_circuit"
blueprints.request_tag = REQUEST_TAG
blueprints.freighters_tag = FREIGHTERS_TAG

-- The depot panel edits a ghost's blueprint settings directly. No live depot, inventory or
-- freighter request is created until the normal build handler applies the tags.
local ghost = {}
blueprints.ghost = ghost

local function write_tag(entity, key, value)
  local tags = entity.tags or {}
  tags[key] = value
  entity.tags = tags
end

local function boolean_option(key, default)
  return function(entity)
    local value = (entity.tags or {})[key]
    if type(value) == "boolean" then
      return value
    end
    return default and default() or false
  end, function(entity, value)
    write_tag(entity, key, value == true)
  end
end

local function number_option(key, minimum, maximum, default)
  return function(entity)
    local value = (entity.tags or {})[key]
    if type(value) ~= "number" or value ~= value then
      return default
    end
    return math.min(maximum, math.max(minimum, math.floor(value)))
  end, function(entity, value)
    write_tag(entity, key, math.min(maximum, math.max(minimum, math.floor(value))))
  end
end

ghost.get_from_buffers, ghost.set_from_buffers = boolean_option(FROM_BUFFERS_TAG)
ghost.get_full_loads, ghost.set_full_loads = boolean_option(FULL_LOADS_TAG, function()
  return settings.startup["jatz-default-full-loads"].value
end)
ghost.get_minimum_load, ghost.set_minimum_load = number_option(MINIMUM_LOAD_TAG, 0, 2 ^ 32 - 1, 0)
ghost.get_freighter_storage, ghost.set_freighter_storage = boolean_option(STORAGE_TAG)
ghost.get_trash_unrequested, ghost.set_trash_unrequested = boolean_option(TRASH_TAG)
local get_robot_access
get_robot_access, ghost.set_robot_access = boolean_option(robot_access.tag)

function ghost.get_robot_access(entity)
  if robot_access.supports(entity.ghost_name) then
    return get_robot_access(entity)
  end
end

function ghost.get_storage_filters(entity)
  return collection.normalize_filters((entity.tags or {})[collection.filter_tag])
end

function ghost.set_storage_filters(entity, filters)
  write_tag(entity, collection.filter_tag, collection.normalize_filters(filters))
end

local function normalize_request(entity, item, count, grade, comparator)
  local liquid = LIQUID[entity.ghost_name]
  local kinds = liquid and prototypes.fluid or prototypes.item
  local valid, normalized_grade, normalized_comparator = quality.normalize(grade, comparator)
  if
    not valid
    or (liquid and (normalized_grade or normalized_comparator))
    or type(item) ~= "string"
    or not kinds[item]
    or type(count) ~= "number"
    or count ~= count
  then
    return nil
  end
  count = math.max(0, math.floor(count))
  if not liquid then
    count = math.min(count, logistics.item_request_limit(entity, item))
  elseif count == math.huge then
    count = logistics.request_fill
  end
  return {
    item = item,
    count = count,
    quality = normalized_grade,
    comparator = normalized_comparator,
  }
end

function ghost.get_request(entity)
  local request = (entity.tags or {})[REQUEST_TAG]
  if type(request) == "table" then
    return normalize_request(entity, request.item, request.count, request.quality, request.comparator)
  end
end

function ghost.set_request(entity, item, count, grade, comparator)
  local request = item and normalize_request(entity, item, count, grade, comparator)
  if request or item == nil then
    write_tag(entity, REQUEST_TAG, request or false)
  end
end

function ghost.item_load_capacity(entity)
  local request = ghost.get_request(entity)
  return research.cargo_stacks(entity.force) * (request and prototypes.item[request.item].stack_size or 100)
end

function ghost.get_circuit(entity)
  local circuit = (entity.tags or {})[CIRCUIT_TAG]
  circuit = type(circuit) == "table" and circuit or {}
  return {
    enabled = circuit.enabled == true,
    condition = depot_circuit.condition(circuit.condition) or depot_circuit.condition({}),
    mode = depot_circuit.mode(circuit.mode) or depot_circuit.network,
  }
end

function ghost.set_circuit(entity, enabled, condition, mode)
  local circuit = ghost.get_circuit(entity)
  circuit.enabled = enabled == true
  circuit.condition = condition and depot_circuit.condition(condition) or circuit.condition
  circuit.mode = mode or circuit.mode
  write_tag(entity, CIRCUIT_TAG, circuit)
end

function ghost.get_freighters(entity)
  local count = (entity.tags or {})[FREIGHTERS_TAG]
  local name = entity.ghost_name
  if type(count) ~= "number" or count ~= count then
    count = 0
    -- Construction moves old item request and buffer depots' freighter plans into the fleet.
    if logistics.requesting[name] and not LIQUID[name] then
      for _, plan in pairs(entity.insert_plan) do
        if item_name(plan.id.name) == FREIGHTER then
          for _, position in pairs(plan.items.in_inventory or {}) do
            count = count + (position.count or 1)
          end
        end
      end
    end
  end
  return math.min(logistics.freighter_capacity, math.max(0, math.floor(count)))
end

function blueprints.install(owner, shared)
  logistics = owner
  request_depot, fleet_depot, supplying_depot = shared.request_depot, shared.fleet_depot, shared.supplying_depot
  PRIORITY_DEFAULT, FREIGHTER, LIQUID = shared.priority_default, shared.freighter, shared.liquid
  local priority = logistics.priority
  ghost.get_priority, ghost.set_priority = number_option(PRIORITY_TAG, priority.min, priority.max, priority.default)
end

function ghost.set_freighters(entity, count)
  write_tag(entity, FREIGHTERS_TAG, math.min(logistics.freighter_capacity, math.max(0, math.floor(count))))
end

-- A standing request or buffer depot also needs the tag when there is no circuit configured.
local function circuit_tag(depot, include_defaults)
  local condition = depot.circuit_condition
  if
    not (include_defaults or depot.circuit_enabled or (condition and condition.first_signal) or depot.circuit_mode)
  then
    return nil
  end
  -- Always with a condition, so a ticked checkbox without one yet is kept too.
  return {
    enabled = depot.circuit_enabled or nil,
    condition = depot_circuit.condition(condition or {}),
    mode = depot.circuit_mode,
  }
end

-- Put an entity's settings on its blueprint entry (`planned`), as tags: a delivery depot's, or a
-- road network monitor's. Include defaults for depots that can paste over a standing depot.
-- Returns whether it has any to keep.
local function plan_settings(planned, entity, include_defaults)
  local depot = entity and entity.valid and request_depot(entity)
  local supplying = entity and entity.valid and supplying_depot(entity)
  local changed = false
  -- A road network monitor (scripts/road-monitor.lua): its reading.
  local tag, value
  if entity and entity.valid and not (depot or supplying) and logistics.monitor_tag then
    tag, value = logistics.monitor_tag(entity)
  end
  if tag then
    planned.tags = planned.tags or {}
    planned.tags[tag] = value
    if next(planned.tags) == nil then
      planned.tags = nil
    end
    changed = true
  end
  if supplying and not depot then
    -- A provider or storage depot: keep its priority when it differs from the default.
    planned.tags = planned.tags or {}
    planned.tags[PRIORITY_TAG] = supplying.priority ~= PRIORITY_DEFAULT and supplying.priority or nil
    planned.tags[robot_access.tag] = robot_access.get(entity) or nil
    if fleet_depot(entity) then
      local freighters = freighter_total(entity)
      planned.tags[FREIGHTERS_TAG] = freighters > 0 and freighters or nil
    end
    planned.tags[collection.filter_tag] = collection.get_filters(entity)
    planned.tags[CIRCUIT_TAG] = circuit_tag(supplying)
    if next(planned.tags) == nil then
      planned.tags = nil
    end
    changed = true
  end
  if depot then
    -- The depot's settings as they are now, replacing any from setting this blueprint up
    -- before; other tags and other items' insert plans are kept.
    planned.tags = planned.tags or {}
    -- Save defaults too. Missing tags in a blueprint leave a standing depot's settings alone.
    local priority = supplying and (supplying.priority or PRIORITY_DEFAULT)
    planned.tags[PRIORITY_TAG] = (include_defaults or priority ~= PRIORITY_DEFAULT) and priority or nil
    local access = robot_access.get(entity)
    if access == false and not include_defaults then
      access = nil
    end
    planned.tags[robot_access.tag] = access
    -- With its quality and comparator when not normal "=" (scripts/quality.lua), so a normal
    -- request's tag is as it always was. The amount set (a liquid depot's request is that as far as
    -- it can hold, which can change).
    local request = depot.request
    planned.tags[REQUEST_TAG] = request
        and {
          item = request.item,
          count = request.asked or request.count,
          quality = request.quality,
          comparator = request.comparator,
        }
      or nil
    -- Its own tag, so it's kept even with no item requested.
    planned.tags[FROM_BUFFERS_TAG] = depot.from_buffers or nil
    if include_defaults and depot.role == "request" then
      planned.tags[FROM_BUFFERS_TAG] = depot.from_buffers == true
    end
    -- Kept off too: the depot built from it starts as the startup setting says where it is built
    -- (logistics.add), which needn't be what it was here.
    planned.tags[FULL_LOADS_TAG] = depot.full_loads == true
    planned.tags[MINIMUM_LOAD_TAG] = not depot.fluid and (depot.minimum_load or 0) or nil
    -- Liquid depots only, kept off too, as full loads are.
    planned.tags[STORAGE_TAG] = nil
    if depot.fluid then
      planned.tags[STORAGE_TAG] = depot.freighter_storage == true
    end
    planned.tags[TRASH_TAG] = nil
    if not depot.fluid then
      -- A blueprint can replace a depot that already has this setting on.
      planned.tags[TRASH_TAG] = depot.trash_unrequested == true
    end
    local freighters = freighter_total(entity)
    planned.tags[FREIGHTERS_TAG] = freighters > 0 and freighters or nil
    planned.tags[CIRCUIT_TAG] = circuit_tag(depot, include_defaults)
    if next(planned.tags) == nil then
      planned.tags = nil
    end
    -- Its freighters go by their tag (and the blueprint's request settings,
    -- scripts/depot-settings.lua), which the depot built asks robots for (apply_tags), never as
    -- an insert plan: blueprint parametrisation offers an insert plan's item to swap, and robots
    -- would then bring the item chosen as cargo, which trimming can't tell from anything else
    -- (Copilot's review of db40d7c). A freighter plan from before goes; other items' are kept.
    local items = {}
    for _, plan in pairs(planned.items or {}) do
      if item_name(plan.id.name) ~= FREIGHTER then
        items[#items + 1] = plan
      end
    end
    planned.items = #items > 0 and items or nil
    changed = true
  end
  return changed
end

-- An entity's settings as a blueprint keeps them in its tags, or nil if it has none to keep: for
-- its undo action when a player removes it (scripts/undo.lua). Its freighters are the
-- `jatz_freighters` tag, which a depot built from a ghost asks robots for (apply_tags).
function blueprints.settings_tags(entity)
  local planned = {}
  plan_settings(planned, entity)
  return planned.tags
end

function blueprints.setup_blueprint(blueprint, mapping)
  local entities = blueprint and mapping and blueprint.get_blueprint_entities()
  if not entities then
    return 0
  end
  local changed = 0
  -- Request depots' requests and freighters by blueprint entry, as their tags now hold them, for
  -- parametrisation (scripts/depot-settings.lua).
  local requests = {}
  for _, planned in pairs(entities) do
    local entity = mapping[planned.entity_number]
    if plan_settings(planned, entity, true) then
      changed = changed + 1
      local depot = request_depot(entity)
      if depot then
        local tags = planned.tags or {}
        requests[planned] = { request = tags[REQUEST_TAG], fluid = depot.fluid, freighters = tags[FREIGHTERS_TAG] or 0 }
      end
    end
  end
  if changed > 0 then
    -- (logistics.plan_request_settings is scripts/depot-settings.lua's, set when it loads.)
    blueprint.set_blueprint_entities(
      logistics.plan_request_settings and logistics.plan_request_settings(entities, requests) or entities
    )
  end
  return changed
end

-- The blueprint being set up: a library record, the stack the event names, the one being set up,
-- or the cursor (copy and paste), whichever holds the blueprint's entities.
local function blueprint_of(candidate)
  if not (candidate and candidate.valid) then
    return nil
  end
  if candidate.object_name == "LuaItemStack" then
    if not (candidate.valid_for_read and candidate.is_blueprint) then
      return nil
    end
  elseif candidate.type ~= "blueprint" then
    return nil
  end
  local entities = candidate.get_blueprint_entities()
  return entities and #entities > 0 and candidate or nil
end

function blueprints.on_player_setup_blueprint(event)
  local player = game.get_player(event.player_index)
  local mapping = event.mapping and event.mapping.valid and event.mapping.get()
  if not (player and mapping) then
    return
  end
  -- Any of these may be nil, so not ipairs (it stops at the first nil).
  local sources = { event.record, event.stack, player.blueprint_to_setup, player.cursor_stack }
  for index = 1, 4 do
    local blueprint = blueprint_of(sources[index])
    if blueprint then
      return logistics.setup_blueprint(blueprint, mapping)
    end
  end
end

local function restore_freighters(entity, count)
  if type(count) == "number" and count >= 0 then
    -- A depot's ghost from a blueprint from before asked for them by its insert plan too:
    -- trimming above made that its target, so they aren't asked for twice.
    logistics.match_freighters(entity, count)
  end
end

-- Apply blueprint tags to a depot that is already registered. Paste over a standing depot
-- (scripts/depot-settings.lua) calls this with the hidden settings entity's tags: that paste has
-- no depot build event, so a tag read only in apply_tags' build path is lost. Tags can come from
-- anywhere (other mods, edited blueprint strings): use them only if well formed.
function blueprints.apply_tag_table(entity, tags)
  tags = tags or {}
  if type(tags[PRIORITY_TAG]) == "number" then
    logistics.set_priority(entity, tags[PRIORITY_TAG])
  end
  if type(tags[collection.filter_tag]) == "table" then
    collection.set_filters(entity, tags[collection.filter_tag])
  end
  if type(tags[robot_access.tag]) == "boolean" then
    robot_access.set(entity, tags[robot_access.tag])
  end
  local circuit = tags[CIRCUIT_TAG]
  if type(circuit) == "table" and type(circuit.condition) == "table" then
    logistics.set_circuit(
      entity,
      circuit.enabled == true,
      circuit.condition,
      depot_circuit.mode(circuit.mode) or depot_circuit.network
    )
  end
  local depot = request_depot(entity)
  if not depot then
    if fleet_depot(entity) then
      restore_freighters(entity, tags[FREIGHTERS_TAG])
    end
    return
  end
  local request = tags[REQUEST_TAG]
  if request == false then
    logistics.set_request(entity, nil)
  elseif type(request) == "table" and type(request.item) == "string" and type(request.count) == "number" then
    -- (A quality or comparator that isn't well formed, or a quality the game no longer has, makes
    -- set_request refuse it, leaving the depot's request as it is.)
    logistics.set_request(entity, request.item, request.count, request.quality, request.comparator)
  end
  if type(tags[FROM_BUFFERS_TAG]) == "boolean" then
    logistics.set_from_buffers(entity, tags[FROM_BUFFERS_TAG])
  end
  if type(tags[FULL_LOADS_TAG]) == "boolean" then
    logistics.set_full_loads(entity, tags[FULL_LOADS_TAG])
  end
  if type(tags[MINIMUM_LOAD_TAG]) == "number" then
    logistics.set_minimum_load(entity, tags[MINIMUM_LOAD_TAG])
  end
  if type(tags[STORAGE_TAG]) == "boolean" then
    logistics.set_freighter_storage(entity, tags[STORAGE_TAG])
  end
  if type(tags[TRASH_TAG]) == "boolean" then
    logistics.set_trash_unrequested(entity, tags[TRASH_TAG])
  end
  restore_freighters(entity, tags[FREIGHTERS_TAG])
end

-- A depot built from a blueprint ghost takes its settings from the ghost's tags: any delivery
-- depot its circuit condition, a provider or buffer depot its priority, a request or buffer depot
-- its request and freighters. Called for every depot built, tags or not.
function blueprints.apply_tags(entity, tags)
  local request, freighters
  local fleet = fleet_depot(entity)
  if fleet then
    -- The ghost's insert plan for freighters, into an item depot's own chest: asked of its truck
    -- chest instead at once, before robots bring any (a ghost built without its tags too).
    logistics.trim_freighter_requests(entity)
    -- Built from a blueprint with its request settings (scripts/depot-settings.lua): what they
    -- hold, which parametrisation may have changed, comes before the tags' (a request of false:
    -- the blueprint's depot had none). Taken with or without tags, so they never stay.
    if request_depot(entity) and logistics.take_request_settings then
      request, freighters = logistics.take_request_settings(entity)
    end
  end
  if not (tags or request ~= nil or freighters) then
    return
  end
  local applied = {}
  if type(tags) == "table" then
    for key, value in pairs(tags) do
      applied[key] = value
    end
  end
  if request ~= nil then
    applied[REQUEST_TAG] = request
  end
  if freighters then
    applied[FREIGHTERS_TAG] = freighters
  end
  blueprints.apply_tag_table(entity, applied)
end

-- Copy one depot's settings onto another (Copy and Paste settings, and clones): any delivery
-- depot's circuit condition, a request depot's request, and a provider or buffer depot's priority.
local function copy_request(source, destination)
  local from = switching.delivery_depot(source)
  if from and switching.delivery_depot(destination) then
    logistics.set_circuit(
      destination,
      from.circuit_enabled,
      from.circuit_condition or {},
      from.circuit_mode or depot_circuit.network
    )
  end
  -- Items and fluids don't mix: nothing else is copied between an item depot and a liquid depot.
  if (LIQUID[source.name] or false) ~= (LIQUID[destination.name] or false) then
    return
  end
  if request_depot(source) and request_depot(destination) then
    local request = logistics.get_request(source)
    if request then
      -- The amount set, as for a blueprint.
      logistics.set_request(
        destination,
        request.item,
        request.asked or request.count,
        request.quality,
        request.comparator
      )
    else
      logistics.set_request(destination, nil)
    end
    logistics.set_from_buffers(destination, logistics.get_from_buffers(source))
    logistics.set_full_loads(destination, logistics.get_full_loads(source))
    logistics.set_minimum_load(destination, logistics.get_minimum_load(source))
    logistics.set_freighter_storage(destination, logistics.get_freighter_storage(source))
    logistics.set_trash_unrequested(destination, logistics.get_trash_unrequested(source))
  end
  if supplying_depot(source) and supplying_depot(destination) then
    logistics.set_priority(destination, logistics.get_priority(source))
    if source.name == "jatz-storage-depot" and destination.name == source.name then
      collection.set_filters(destination, collection.get_filters(source))
    end
    local access = robot_access.get(source)
    if access ~= nil then
      robot_access.set(destination, access)
    end
  end
end

-- Copy and Paste settings: the request, and the freighters. The destination asks robots for as
-- many more freighters as it takes to match the source's (in its slot, out and coming); a player
-- can fill them in by hand instead.
function blueprints.on_entity_settings_pasted(event)
  copy_request(event.source, event.destination)
  if
    fleet_depot(event.source)
    and fleet_depot(event.destination)
    and (LIQUID[event.source.name] or false) == (LIQUID[event.destination.name] or false)
  then
    -- All the source has or will have: slot, out, chest (not leaving) and coming.
    logistics.match_freighters(event.destination, logistics.freighter_total(event.source))
  end
end

blueprints.copy_request = copy_request

return blueprints
