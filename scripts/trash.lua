-- SPDX-License-Identifier: LGPL-3.0-only
-- Item request and buffer depots offer unrequested stock to storage depots.
local ledger = require("scripts.promises")
local quality = require("scripts.quality")

local trash = {}
local inventory

function trash.install(logistics, request_depot, item_inventory)
  inventory = item_inventory

  function logistics.get_trash_unrequested(entity)
    local depot = request_depot(entity)
    return depot ~= nil and depot.trash_unrequested == true
  end

  function logistics.set_trash_unrequested(entity, enabled)
    local depot = request_depot(entity)
    if not depot or depot.fluid then
      return false
    end
    depot.trash_unrequested = enabled == true or nil
    return true
  end

  function logistics.get_trash_contents(entity)
    return trash.contents(request_depot(entity))
  end
end

-- Recheck before pickup: a depot can change its setting or request while the freighter is out.
-- A positive request keeps every matching item, even the stock above its target.
function trash.is_unrequested(depot, name, grade)
  if not (depot and depot.trash_unrequested and depot.entity.valid) then
    return false
  end
  local request = depot.request
  return not (request and request.count > 0 and request.item == name and quality.takes(request, grade))
end

-- Build an offer only when asked. Normal buffer pickups and trash pickups share promises.
function trash.contents(depot)
  if not (depot and depot.trash_unrequested and depot.entity.valid) then
    return nil
  end
  local offered = {}
  for _, item in ipairs(inventory(depot.entity).get_contents()) do
    if trash.is_unrequested(depot, item.name, item.quality) then
      local count = ledger.available(depot, quality.key(item.name, item.quality))
      if count > 0 then
        item.count = count
        offered[#offered + 1] = item
      end
    end
  end
  return offered
end

return trash
