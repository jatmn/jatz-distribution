-- SPDX-License-Identifier: LGPL-3.0-only
-- Keep every strip and reflection registered to the chassis, including on turns.
local constants = require("prototypes.constants")
return function(cargo)
  local function sheet(name, tint)
    return {
      filename = constants.maglev_art .. name .. ".png",
      width = 512,
      height = 512,
      line_length = 8,
      direction_count = 64,
      frame_count = 1,
      scale = constants.truss_scale,
      apply_projection = false,
      apply_runtime_tint = false,
      tint = tint,
    }
  end
  local shadow = sheet("shadow")
  shadow.draw_as_shadow = true
  shadow.scale = shadow.scale * 1.125 -- Wider field of view in render_truss.py.
  local light = sheet("light")
  light.draw_as_glow = true
  light.blend_mode = "additive"
  return {
    layers = {
      shadow,
      sheet("base"),
      sheet("cab", { 0.51, 0.29, 0.55 }),
      sheet("trim", { 0.86, 0.44, 0.19 }),
      sheet("cargo", cargo or { 0.34, 0.46, 0.59 }),
      light,
    },
  }
end
