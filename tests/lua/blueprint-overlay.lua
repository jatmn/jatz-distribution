-- SPDX-License-Identifier: LGPL-3.0-only
-- A blueprint placed over a standing depot does not rebuild it. The hidden settings entity has to
-- carry every blueprint tag except the parametrised request and freighters. Run by
-- tests/lua/control-events.lua.
return function(h)
  local depot, fire, check, surface = h.depot, h.fire, h.check, h.surface
  local logistics = require("scripts.logistics")

  local function blueprint_of(entity)
    local saved
    local blueprint = {
      valid = true,
      object_name = "LuaItemStack",
      valid_for_read = true,
      is_blueprint = true,
      get_blueprint_entities = function()
        return { { entity_number = 1, name = entity.name, position = { x = 0, y = 0 } } }
      end,
      set_blueprint_entities = function(entities)
        saved = entities
      end,
    }
    logistics.setup_blueprint(blueprint, { [1] = entity })
    for _, entry in pairs(saved) do
      if entry.name == "jatz-depot-settings" then
        return entry
      end
    end
  end

  local source = depot(1500)
  source.name = "jatz-request-depot"
  fire("on_built_entity", { entity = source })
  assert(logistics.set_from_buffers(source, true))
  assert(logistics.set_full_loads(source, false))
  local settings = blueprint_of(source)
  check(
    "hidden settings keep request-from-buffers and full loads, including off",
    settings and settings.tags.jatz_from_buffers == true and settings.tags.jatz_full_loads == false
  )

  local liquid = depot(1510)
  liquid.name = "jatz-liquid-request-depot"
  fire("on_built_entity", { entity = liquid })
  assert(logistics.set_freighter_storage(liquid, true))
  assert(logistics.set_full_loads(liquid, true))
  local liquid_settings = blueprint_of(liquid)
  check(
    "hidden settings keep freighter storage and full loads for a liquid depot",
    liquid_settings
      and liquid_settings.tags.jatz_freighter_storage == true
      and liquid_settings.tags.jatz_full_loads == true
  )

  local standing = depot(1520)
  standing.name = "jatz-request-depot"
  fire("on_built_entity", { entity = standing })
  assert(not logistics.get_from_buffers(standing))
  assert(logistics.set_full_loads(standing, true))
  local search = surface.find_entities_filtered
  local overlay = {
    valid = true,
    name = "jatz-depot-settings",
    type = "decider-combinator",
    position = standing.position,
    surface = surface,
    force = standing.force,
    get_control_behavior = function()
      return { parameters = { conditions = { { comparator = "=", constant = 0 } }, outputs = {} } }
    end,
  }
  function overlay.destroy()
    overlay.valid = false
  end
  surface.find_entities_filtered = function(filter)
    if filter.position and filter.position.x == standing.position.x then
      local found = {}
      for _, entity in ipairs({ standing, overlay }) do
        local named = not filter.name or entity.name == filter.name
        local ghost = not filter.ghost_name or entity.ghost_name == filter.ghost_name
        if entity.valid and named and ghost and (not filter.force or entity.force == filter.force) then
          found[#found + 1] = entity
        end
      end
      return found
    end
    return search(filter)
  end
  fire("on_built_entity", { entity = overlay, tags = settings.tags })
  surface.find_entities_filtered = search
  check("a paste over a standing depot applies request-from-buffers", logistics.get_from_buffers(standing))
  check("and turns full loads off", not logistics.get_full_loads(standing))
  check("the settings entity goes", not overlay.valid)
end
