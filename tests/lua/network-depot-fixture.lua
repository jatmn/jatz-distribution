-- SPDX-License-Identifier: LGPL-3.0-only
-- Inventories for the network window event tests.
local logistics = require("scripts.logistics")

return function(entity, name, index, contents, owner, record_read)
  entity.name, entity.force, entity.surface_index = name, owner, index
  prototypes.entity[name] = { localised_name = { "entity-name." .. name } }
  local inv = { valid = true }
  function inv.get_contents()
    record_read()
    return contents or {}
  end
  function inv.get_item_count(id)
    local n, grade = type(id) == "table" and id.name or id, type(id) == "table" and id.quality or "normal"
    local total = 0
    for _, item in ipairs(contents or {}) do
      if item.name == n and item.quality == grade then
        total = total + item.count
      end
    end
    return total
  end
  function inv.get_item_count_filtered(filter)
    local total = 0
    for _, item in ipairs(contents or {}) do
      if item.name == filter.name and (not filter.quality or item.quality == filter.quality) then
        total = total + item.count
      end
    end
    return total
  end
  function inv.get_insertable_count()
    return 1000
  end
  if name == "mining-depot" then
    -- An assembling machine has an output inventory and no chest.
    entity.type = "assembling-machine"
    function entity.get_inventory()
      return nil
    end
    function entity.get_output_inventory()
      return inv
    end
  else
    function entity.get_inventory()
      return inv
    end
  end
  entity.get_fluid_contents = function()
    record_read()
    return contents or {}
  end
  entity.get_fluid_count = function(n)
    return (contents or {})[n] or 0
  end
  entity.get_fluid_capacity = function()
    return 25000
  end
  logistics.add(entity)
  return entity, storage.depots[entity.unit_number]
end
