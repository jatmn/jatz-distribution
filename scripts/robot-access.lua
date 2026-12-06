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

robot_access.tag = "jatz_robot_access"

-- The entity's logistic points, if it is a depot robots can be let into, else nil.
local function points(entity)
  if not (entity and entity.valid and entity.type == "logistic-container") then
    return nil
  end
  if
    entity.name ~= "jatz-provider-depot"
    and entity.name ~= "jatz-buffer-depot"
    and entity.name ~= "jatz-storage-depot"
  then
    return nil
  end
  return entity.get_logistic_point()
end

-- Whether the depot's own circuit condition (the game's logistic container "Enable/disable", in its
-- circuit settings) is switching it: then that decides, every update, overriding the setting
-- (probed on 2.1.24), and the panel's checkbox only shows it.
function robot_access.circuit_controlled(entity)
  if not points(entity) then
    return false
  end
  local behavior = entity.get_control_behavior()
  return behavior and behavior.circuit_condition_enabled or false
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
local function sync_storage(depot, enabled)
  local intakes = depot.robot_intakes
  if not (enabled or intakes) then
    return
  end
  local entity = depot.entity
  local destination = entity.get_inventory(defines.inventory.chest)
  local wanted = {}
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
  intakes = intakes or {}
  for key, intake in pairs(intakes) do
    if not intake.valid then
      intakes[key] = nil
    else
      local staged = intake.get_inventory(defines.inventory.chest)
      cargo.unload(staged, destination)
      if not wanted[key] and staged.is_empty() then
        intake.destroy()
        intakes[key] = nil
      else
        if intake.force_index ~= entity.force_index then
          intake.force = entity.force
        end
        local point = intake.get_logistic_point(defines.logistic_member_index.logistic_container)
        local filter = wanted[key]
        local next_enabled = filter ~= nil and staged.is_empty() and has_room(destination, filter)
        if point.enabled ~= next_enabled then
          point.enabled = next_enabled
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
        intakes[key] = intake
      end
    end
  end
  depot.robot_intakes = next(intakes) and intakes or nil
end

function robot_access.sync_storage(depot)
  sync_storage(depot, robot_access.get(depot.entity))
end

function robot_access.remove_storage(depot, buffer)
  for _, intake in pairs(depot.robot_intakes or {}) do
    if intake.valid then
      local staged = intake.get_inventory(defines.inventory.chest)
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
  -- A buffer depot has two: its requests and what it provides.
  for _, point in pairs(list) do
    point.enabled = enabled
  end
  if entity.name == "jatz-storage-depot" then
    local depot = storage.depots and storage.depots[entity.unit_number]
    if depot then
      sync_storage(depot, enabled)
    end
  end
  return true
end

return robot_access
