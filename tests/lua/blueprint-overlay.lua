-- SPDX-License-Identifier: LGPL-3.0-only
-- A blueprint placed over a standing depot does not rebuild it. Run by control-events.lua.
return function(h)
  local depot, fire, check, surface = h.depot, h.fire, h.check, h.surface
  local logistics = require("scripts.logistics")

  local function build(name, x)
    local entity = depot(x)
    entity.name = "jatz-" .. name .. "-depot"
    fire("on_built_entity", { entity = entity })
    return entity
  end

  local function blueprint_of(entity, tags)
    local saved
    local entry = { entity_number = 1, name = entity.name, position = { x = 0, y = 0 }, tags = tags }
    local blueprint = {
      get_blueprint_entities = function()
        return { entry }
      end,
      set_blueprint_entities = function(entities)
        saved = entities
      end,
    }
    logistics.setup_blueprint(blueprint, { [1] = entity })
    for _, settings in pairs(saved) do
      if settings.name == "jatz-depot-settings" then
        for tag, value in pairs(entry.tags) do
          if tag ~= logistics.request_tag and tag ~= logistics.freighters_tag and tag ~= "jatz_settings_of" then
            check("hidden settings carry " .. tag .. " for " .. entity.name, settings.tags[tag] == value)
          end
        end
        return settings
      end
    end
    error("no hidden settings for " .. entity.name)
  end

  local function paste(settings, standing)
    local overlay = {
      valid = true,
      name = settings.name,
      type = "decider-combinator",
      position = standing.position,
      surface = surface,
      force = standing.force,
      get_control_behavior = function()
        return { parameters = settings.control_behavior.decider_conditions }
      end,
    }
    function overlay.destroy()
      overlay.valid = false
    end
    local search = surface.find_entities_filtered
    surface.find_entities_filtered = function(filter)
      if filter.position == standing.position and filter.force == standing.force then
        return { standing }
      end
      return search(filter)
    end
    fire("on_built_entity", { entity = overlay, tags = settings.tags })
    surface.find_entities_filtered = search
    check("the settings entity goes", not overlay.valid)
  end

  local source, standing = build("request", 1500), build("request", 1520)
  assert(logistics.set_from_buffers(source, true))
  assert(logistics.set_full_loads(source, false))
  assert(logistics.set_full_loads(standing, true))
  local settings = blueprint_of(source)
  paste(settings, standing)
  check("a paste over a standing depot applies request-from-buffers", logistics.get_from_buffers(standing))
  check("and turns full loads off", not logistics.get_full_loads(standing))

  assert(logistics.set_from_buffers(source, false))
  local off = blueprint_of(source)
  paste(off, standing)
  check("a new blueprint turns request-from-buffers off", not logistics.get_from_buffers(standing))
  assert(logistics.set_from_buffers(standing, true))
  off.tags.jatz_from_buffers = nil
  paste(off, standing)
  check("an old blueprint missing request-from-buffers leaves it alone", logistics.get_from_buffers(standing))

  local foreign_identity = blueprint_of(source, { jatz_settings_of = "jatz-liquid-request-depot" })
  check("the source depot name is authoritative", foreign_identity.tags.jatz_settings_of == source.name)
  paste(foreign_identity, standing)
  check("a depot entry's identity tag cannot derail its overlay", not logistics.get_from_buffers(standing))

  local buffer, standing_buffer = build("buffer", 1540), build("buffer", 1550)
  assert(logistics.set_priority(standing_buffer, logistics.priority.max))
  paste(blueprint_of(buffer), standing_buffer)
  check(
    "a new blueprint restores default buffer priority",
    logistics.get_priority(standing_buffer) == logistics.priority.default
  )

  local liquid, standing_liquid = build("liquid-request", 1510), build("liquid-request", 1530)
  assert(logistics.set_freighter_storage(liquid, true))
  assert(logistics.set_full_loads(liquid, true))
  paste(blueprint_of(liquid), standing_liquid)
  check(
    "a liquid overlay enables freighter storage on the standing depot",
    logistics.get_freighter_storage(standing_liquid)
  )
  check("a liquid overlay enables full loads", logistics.get_full_loads(standing_liquid))
  assert(logistics.set_freighter_storage(liquid, false))
  paste(blueprint_of(liquid), standing_liquid)
  check("a liquid overlay can also turn freighter storage off", not logistics.get_freighter_storage(standing_liquid))
end
