# SPDX-License-Identifier: LGPL-3.0-only
"""Light the actual Truss master on its deck, seen from the concept camera."""

from math import asin, radians, sin, tan
from pathlib import Path
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from geometry import block, cylinder, xyz
from deck import W, H, black, floor, steel, cast, panel, caution, oxide, zinc, scrap, steel_skin

from dimensions import LIGHTS, NIGHT_SPAN, ELEVATION

scene = bpy.context.scene
root = bpy.data.objects["Freighter | rotate this assembly"]
night = "--night" in sys.argv
scene.cycles.samples = 32 if night else 48
scene.cycles.use_denoising = True
scene.cycles.filter_width = 0.85
scene.render.resolution_x = 1536
scene.render.resolution_y = 1024
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_depth = "8"
scene.render.image_settings.color_mode = "RGBA"
scene.render.film_transparent = True
scene.view_settings.look = "Medium High Contrast"
scene.camera.data.ortho_scale = 15.5
scene.camera.location = (0, -22, 15)
scene.camera.rotation_euler = (
    (Vector((0, 0, 1.19)) - scene.camera.location).to_track_quat("-Z", "Y").to_euler()
)
root.rotation_euler.z = radians(-226.6)
if night:
    scene.camera.data.ortho_scale = NIGHT_SPAN
    # Match the slope of the two long strips without changing their projected lengths.
    slope = 0.59
    heading = asin(((1 + sin(ELEVATION) ** 2) / (2 * (1 + slope**2))) ** 0.5)
    elevation = asin(slope * tan(heading))
    aim = Vector((-9.11, -11.70, 0))
    scene.camera.location = aim + Vector((0, -22, 22 * tan(elevation)))
    scene.camera.rotation_euler = (aim - scene.camera.location).to_track_quat("-Z", "Y").to_euler()
    root.rotation_euler.z = -radians(180) - heading
for obj in list(scene.objects):
    if obj.type == "LIGHT" and night:
        obj.data.energy *= 0.328
        obj.data.color = (0.434, 0.665, 1)
if night:
    for material in bpy.data.materials:
        if material.use_nodes and "Edge glint" in material.node_tree.nodes:
            material.node_tree.nodes["Edge glint"].inputs[1].default_value *= 0.12
    strip = bpy.data.materials["Truss | pale blue induction strips"]
    strip.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.95
    strip.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (0.186, 0.55, 1, 1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.106
    for material in bpy.data.materials:
        if material.name.startswith("Deck |") and "conductor" not in material.name:
            shade = material.node_tree.nodes["Principled BSDF"]
            material.node_tree.links.new(
                material.node_tree.nodes["Surface pigment"].outputs[0], shade.inputs["Emission Color"]
            )
            shade.inputs["Emission Strength"].default_value = 0.104
    surface = floor.node_tree.nodes["Surface pigment"].color_ramp
    for stop in surface.elements:
        stop.color = (*(v * k for v, k in zip(stop.color, (0.25, 0.43, 0.63))), 1)
# Space beyond the kerb is an emissive field visible only to the camera.
from random import Random
from geometry import part


space = bpy.data.materials.new("Black sky")
space.use_nodes = True
sky = space.node_tree.nodes["Principled BSDF"]
sky.inputs["Base Color"].default_value = (0, 0, 0, 1)
sky.inputs["Specular IOR Level"].default_value = 0
width = int(sys.argv[sys.argv.index("--width") + 1]) if "--width" in sys.argv else (3 if night else 1)
finish_mat = steel_skin(night)
rail = -width - 1.25 if night else -2.38
# Keep the junction at the original position without moving the model.
if night:
    factor = 1536 / NIGHT_SPAN
    tx = aim.x + (624 - 768) / factor
    ty = aim.y - (549 - 512) / (factor * sin(elevation))
    junction = root.rotation_euler.to_matrix() @ xyz(0, 558 - 5 * H, 0)
    align = root.rotation_euler.to_matrix().inverted() @ (Vector((tx, ty, 0)) - junction)
else:
    align = Vector((0, 0, 0))
before = set(root.children)

block("Void", space, W * (rail - 4), 558, -44, W * 8.4, H * 34, 2)
rng = Random(101)
for color in ((0.18, 0.32, 0.7, 1), (0.4, 0.7, 1, 1), (0.8, 0.9, 1, 1)):
    points, faces = [], []
    material = space.copy()
    node = material.node_tree.nodes["Principled BSDF"]
    node.inputs["Emission Color"].default_value = color
    node.inputs["Emission Strength"].default_value = 2
    for _ in range(1800):
        x, y = rng.uniform(W * (rail - 3), W * rail), rng.uniform(-H * 4, H * 10)
        radius = rng.uniform(0.14, 0.65)
        start = len(points)
        points.extend(
            xyz(x + u * radius, y + v * radius, -41.9) for u, v in ((-1, 0), (0, -2), (1, 0), (0, 2))
        )
        faces.append(tuple(range(start, start + 4)))
    part("Stars", points, faces, material)
for j in range(-13, 7) if night else range(-6, 7):
    for i in range(-width - 1, 10) if night else range(-2, 6):
        x, y = i * W, 558 + j * H
        block("Deck girder", black, x, y, -32, W + 0.25, H + 0.25, 20)
        if 1 - width <= i <= 0 or (night and j == -5 and i > 0):
            panel(i, j, finish_mat)
            if i == 1 - width:
                caution(i - 0.54, j, finish_mat)
            if i == 0 and not (night and j == -5):
                caution(i + 0.54, j, finish_mat)
            if i > 0:
                for direction in (-1, 1):
                    caution(i, j + direction * 0.54, finish_mat, branch=True)
        else:
            block("Weathered floor", floor, x, y, -13, W - 1.5, H - 1.5, 12, 2, 4)
            for _ in range(0 if night else 147):
                a, b = x + rng.uniform(-110, 110), y + rng.uniform(-128, 128)
                length = rng.uniform(1, 12)
                scrap(
                    "Scuff",
                    rng.choice([cast, oxide, zinc]),
                    a,
                    b,
                    -0.9,
                    [(-1, 0), (length * 0.3, 0.9), (length, -0.2), (2, -0.16)],
                    0.03,
                    0,
                )
            for u in (-1, 1):
                for v in (-1, 1):
                    a, b = x + u * (W / 2 - 14), y + v * (H / 2 - 14)
                    cylinder("Socket", black, (a, b, -2), (a, b, -0.5), 6)
                    cylinder("Fastener", cast, (a, b, -1), (a, b, 0.2), 5)
    block("Raised space curb", zinc, W * rail, 558 + j * H, -10, 29, H - 2, 41, 4)
    block("Lower trim", cast, W * (rail + 0.06), 558 + j * H, -7, 5, H - 1, 17, 1.6)
    for v in (0, 21):
        block("Curb bracket", oxide, W * rail, 558 + j * H + v, -11, 37, 20, 47, 2.7)
        cylinder("Joint bolt", steel, (W * rail, 558 + j * H + v, 36), (W * rail, 558 + j * H + v, 38), 3.7)
    block("Fence joint", cast, W * rail, 558 + j * H - 66, -10, 34, 21, 44, 3)
for obj in set(root.children) - before:
    obj.location += align
for sign in (-1, 1):
    source = bpy.data.lights.new("Headlights", "POINT")
    source.energy = 21 if night else 0.82
    source.color = (1, 0.49, 0.22)
    source.shadow_soft_size = 0.145
    obj = bpy.data.objects.new("Headlight illumination", source)
    scene.collection.objects.link(obj)
    obj.parent = root
    obj.location = xyz(73 * sign, -23, 86)
    for start, length in LIGHTS:
        data = bpy.data.lights.new("Shoe spill", "AREA")
        data.shape = "RECTANGLE"
        data.size = 0.88 if night else 0.37
        data.size_y = length / 74
        data.energy = length * (0.104 if night else 0.059)
        data.color = (0.041, 0.714, 1) if not night else (0.116, 0.55, 1)
        obj = bpy.data.objects.new("Induction light", data)
        scene.collection.objects.link(obj)
        obj.parent = root
        cab = start == LIGHTS[0][0]
        offset = (157 if cab else 196) if night else 170
        height = (36 if cab else 40) if night else (37 if cab else 26)
        obj.location = xyz(sign * offset, start + length / 2, height)
# Diffraction from the emitter cores, with no whole-frame exposure boost.
scene.use_nodes = True
tree = scene.node_tree
tree.nodes.clear()
source = tree.nodes.new("CompositorNodeRLayers")
bloom = tree.nodes.new("CompositorNodeGlare")
bloom.glare_type = "FOG_GLOW"
bloom.quality = "HIGH"
bloom.threshold = 0.88
bloom.size = 6
output = tree.nodes.new("CompositorNodeComposite")
tree.links.new(source.outputs["Image"], bloom.inputs["Image"])
tree.links.new(bloom.outputs["Image"], output.inputs["Image"])
filename = "night.png" if night else "day.png"
if night and width != 3:
    filename = f"night-{width}.png"
scene.render.filepath = str(ROOT / "masters" / filename)
bpy.ops.render.render(write_still=True)
