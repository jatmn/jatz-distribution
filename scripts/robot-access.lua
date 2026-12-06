-- SPDX-License-Identifier: LGPL-3.0-only
-- Whether robots may use an item provider, storage or buffer depot.
-- The depots are logistic containers
-- (prototypes/depots.lua), and the setting is their logistic points' `enabled`
-- (LuaLogisticPoint::enabled, read and write in 2.1), which the game saves: a disabled point is
-- out of the logistic network, so robots neither take from it nor bring it anything (probed on
-- 2.1.24). Off on every new depot (scripts/logistics.lua's `add`); the depot's panel, Copy and
-- Paste settings, clones, blueprints and undo (the `jatz_robot_access` tag) and the remote
-- interface set it.
local cargo = require("scripts.cargo")
local quality = require("scripts.quality")
local constants = require("prototypes.constants")

local robot_access = {}
local UNFILTERED = ""
local CHEST = defines.inventory.chest
local NO_INTAKES = {}
local wanted = {}
local staging = setmetatable({}, { __mode = "k" })

robot_access.tag = "jatz_robot_access"

function robot_access.supports(name)
  return name == "jatz-provider-depot" or name == "jatz-buffer-depot" or name == "jatz-storage-depot"
end

-- The entity's logistic points, if it is a depot robots can be let into, else nil.
local function points(entity)
  if not (entity and entity.valid and entity.type == "logistic-container" and robot_access.supports(entity.name)) then
    return nil
  end
  return entity.get_logistic_point()
end

-- Whether the depot's own circuit condition (the game's logistic container "Enable/disable", in its
-- circuit settings) is switching it: then that decides, every update, overriding the setting
-- (probed on 2.1.24), and the panel's checkbox only shows it.
local function circuit_controlled(entity)
  local behavior = entity.get_control_behavior()
  return behavior and behavior.circuit_condition_enabled or false
end

function robot_access.circuit_controlled(entity)
  return points(entity) and circuit_controlled(entity) or false
end

-- Whether robots may use the depot, or nil for anything else.
function robot_access.get(entity)
  local list = points(entity)
  local point = list and select(2, next(list))
  if not point then
    return nil
  end
  return point.enabled
end

local function has_room(destination, filter)
  if filter == true then
    return destination.count_empty_stacks(false, false) > 0
  end
  return destination.can_insert(filter)
end

-- The real depot provides stock. Invisible storage chests accept bot deliveries at the same
-- position. Factorio gives each intake one filter and the depot absorbs its staging stack.
local function reconcile_intakes(depot, enabled)
  local entity = depot.entity
  local destination = depot.stock_inventory
  if not (destination and destination.valid) then
    destination = entity.get_inventory(CHEST)
    depot.stock_inventory = destination
  end
  if enabled and not entity.to_be_deconstructed() then
    if depot.storage_filters then
      for _, filter in pairs(depot.storage_filters) do
        wanted[quality.key(filter.name, filter.quality)] = filter
      end
    elseif has_room(destination, true) then
      wanted[UNFILTERED] = true
    elseif not destination.is_full() then
      -- With only partial stacks, advertise their items individually. An incompatible stack
      -- already in the general intake can wait for an empty slot without blocking these deliveries.
      for _, item in ipairs(destination.get_contents()) do
        wanted[quality.key(item.name, item.quality)] = { name = item.name, quality = item.quality }
      end
    end
  end
  local intakes = depot.robot_intakes
  for key, intake in pairs(intakes or NO_INTAKES) do
    if not intake.valid then
      intakes[key] = nil
    else
      if intake.force_index ~= entity.force_index then
        intake.force = entity.force
      end
      local staged = staging[intake]
      if not (staged and staged.valid) then
        staged = intake.get_inventory(CHEST)
        staging[intake] = staged
      end
      cargo.unload(staged, destination)
      if not wanted[key] and staged.is_empty() then
        intake.destroy()
        intakes[key] = nil
      else
        local intake_point = intake.get_logistic_point(defines.logistic_member_index.logistic_container)
        local filter = wanted[key]
        local next_enabled = filter ~= nil and staged.is_empty() and has_room(destination, filter)
        if intake_point.enabled ~= next_enabled then
          intake_point.enabled = next_enabled
        end
        wanted[key] = nil
      end
    end
  end
  for key, filter in pairs(wanted) do
    if has_room(destination, filter) then
      local intake = entity.surface.create_entity({
        name = constants.storage_intake,
        position = entity.position,
        force = entity.force,
        create_build_effect_smoke = false,
      })
      if intake then
        intake.destructible = false
        if key ~= UNFILTERED then
          intake.storage_filter = filter
        end
        intakes = intakes or {}
        intakes[key] = intake
      end
    end
    wanted[key] = nil
  end
  depot.robot_intakes = intakes and next(intakes) and intakes or nil
end

function robot_access.sync_storage(depot)
  local entity = depot.entity
  local watches = storage.storage_robot_access
  local watch = watches and watches[depot]
  local point = watch and watch.point
  if not (point and point.valid and watch.entity == entity) then
    point = entity.type == "logistic-container"
        and entity.get_logistic_point(defines.logistic_member_index.logistic_container)
      or nil
  end
  local enabled = point and point.enabled
  if enabled or depot.robot_intakes then
    reconcile_intakes(depot, enabled)
  end
  -- The spread check discovers a native condition even while it holds the point off.
  -- Watch it now so a short pulse between spread checks can open the intake.
  if point and (enabled or depot.robot_intakes or circuit_controlled(entity)) then
    storage.storage_robot_access = watches or {}
    watch = watch or {}
    watch.entity, watch.point = entity, point
    watch.enabled, watch.force_index = enabled, entity.force_index
    storage.storage_robot_access[depot] = watch
  elseif watch then
    watches[depot] = nil
  end
end

-- Factorio updates the depot's native point and allows scripts to change its force without a
-- notification. Observe those changes before the next simulation update. Capacity and cargo
-- still use the spread depot pass when access and force are unchanged.
function robot_access.refresh_storage_access()
  local watches = storage.storage_robot_access
  if not watches then
    return
  end
  for depot, watch in pairs(watches) do
    local entity = depot.entity
    local point = watch.point
    local valid = point.valid
    if
      (valid and (point.enabled ~= watch.enabled or entity.force_index ~= watch.force_index))
      or (not valid and entity.valid)
    then
      robot_access.sync_storage(depot)
    end
  end
end

function robot_access.remove_storage(depot, buffer)
  local watches = storage.storage_robot_access
  if watches then
    watches[depot] = nil
  end
  local intakes = depot.robot_intakes
  if not intakes then
    return
  end
  for _, intake in pairs(intakes) do
    if intake.valid then
      local staged = intake.get_inventory(CHEST)
      if buffer then
        cargo.unload(staged, buffer)
      end
      cargo.spill({ cargo = staged, drone = intake })
      intake.destroy()
    end
  end
  depot.robot_intakes = nil
end

-- Let robots use the depot, or not. Returns false, changing nothing, for anything else.
function robot_access.set(entity, enabled)
  local list = points(entity)
  if not list or type(enabled) ~= "boolean" then
    return false
  end
  local storage_depot = entity.name == "jatz-storage-depot"
  -- The native condition owns the storage depot's robot access while it is in effect. Preserve
  -- its current decision when a blueprint tag, settings paste or remote call tries to enable it.
  if not (storage_depot and enabled and circuit_controlled(entity)) then
    -- A buffer depot has two: its requests and what it provides.
    for _, point in pairs(list) do
      point.enabled = enabled
    end
  end
  if storage_depot then
    local depot = storage.depots and storage.depots[entity.unit_number]
    if depot then
      robot_access.sync_storage(depot)
    end
  end
  return true
end

return robot_access
