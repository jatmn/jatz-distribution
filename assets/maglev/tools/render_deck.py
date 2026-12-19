# SPDX-License-Identifier: LGPL-3.0-only
"""Render an eight-tile periodic material, including repairs spanning the wrap seam."""

from pathlib import Path
import sys

import bpy

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from deck import PITCH, W, H, panel, steel_skin, caution
from geometry import xyz

scene = bpy.context.scene
root = bpy.data.objects["Freighter | rotate this assembly"]
for child in list(root.children_recursive):
    bpy.data.objects.remove(child, do_unlink=True)
root.rotation_euler = (0, 0, 0)
root.location = -xyz(3.5 * W, 558 + 3.5 * H, 0)
scene.camera.location = (0, 0, 32)
scene.camera.rotation_euler = (0, 0, 0)
scene.camera.data.ortho_scale = 8 * PITCH
scene.render.resolution_x = scene.render.resolution_y = 1024
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
scene.cycles.samples = 16
scene.cycles.filter_width = 0.92
scene.cycles.use_denoising = False
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"
scene.render.image_settings.color_depth = "8"
(ROOT / "masters" / "layers").mkdir(parents=True, exist_ok=True)
material = steel_skin(False, export=True)
for i in range(8):
    for j in range(8):
        panel(i, j, material)
scene.render.filepath = str(ROOT / "deck.png")
bpy.ops.render.render(write_still=True)
for obj in list(root.children):
    bpy.data.objects.remove(obj, do_unlink=True)
for k in range(8):
    caution(k, 0, material, branch=True)
root.location = -xyz(3.5 * W, 558, 0)
scene.render.resolution_y = 12
scene.render.filepath = str(ROOT / "masters" / "layers" / "edge.png")
bpy.ops.render.render(write_still=True)
