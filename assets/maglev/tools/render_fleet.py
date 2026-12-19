# SPDX-License-Identifier: LGPL-3.0-only
"""Render both freighters for the README and Mod Portal using the Vortizer studio lighting."""

from math import radians
from pathlib import Path

import bpy
from mathutils import Vector

root = Path.cwd()
scene = bpy.data.scenes["Scene"]
assembly = "Freighter | rotate this assembly"
vortizer = scene.objects[assembly]

# Append the complete truck hierarchy, leaving its cameras and lights in the source scene.
with bpy.data.libraries.load(str(root / "assets/quinityn-freighter/source/quinityn-freighter.blend")) as (_, data):
    data.scenes = ["Scene"]
quinityn = next(obj for obj in data.scenes[0].objects if obj.name.startswith(assembly))
for obj in [quinityn, *quinityn.children_recursive]:
    scene.collection.objects.link(obj)

for vehicle in (quinityn, vortizer):
    vehicle.rotation_euler.z = radians(-225)
quinityn.location = (-4.07, 0.4, 0)
vortizer.location = (3.24, -0.35, 0.3)
vortizer.scale = (0.8,) * 3

scene.camera.data.ortho_scale = 20
scene.camera.location = (0, -22, 18.3)
scene.camera.rotation_euler = (Vector((0, 0, 1.8)) - scene.camera.location).to_track_quat("-Z", "Y").to_euler()
scene.view_settings.look = "Medium High Contrast"
scene.cycles.samples = 96
scene.cycles.use_denoising = True
scene.cycles.filter_width = 1.1
scene.render.resolution_x = 1280
scene.render.resolution_y = 656
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_depth = "8"
scene.render.image_settings.color_mode = "RGBA"
scene.render.image_settings.compression = 100
scene.render.filepath = str(root / ".local/freighters.png")
bpy.ops.render.render(write_still=True, scene=scene.name)
