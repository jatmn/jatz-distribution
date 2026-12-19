# SPDX-License-Identifier: LGPL-3.0-only
"""Weather the swept glass in local space so scuffs stay put through a turn."""

from math import cos, sin, tau
from random import Random

import bpy
from geometry import part, xyz


def weather_glass(material):
    tree = material.node_tree
    nodes = tree.nodes
    link = tree.links.new
    glass = nodes["Principled BSDF"]
    coords = nodes["Texture Coordinate"].outputs["Object"]

    def grain(label, scale, stretch):
        skew = nodes.new("ShaderNodeVectorMath")
        skew.operation = "MULTIPLY"
        skew.inputs[1].default_value = stretch
        link(coords, skew.inputs[0])
        n = nodes.new("ShaderNodeTexNoise")
        n.name = label
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = 4
        n.inputs["Roughness"].default_value = 0.68
        link(skew.outputs[0], n.inputs[0])
        return n.outputs["Fac"]

    def remap(label, signal, low, high, start, end):
        node = nodes.new("ShaderNodeMapRange")
        node.name = label
        for i, v in enumerate((low, high, start, end), 1):
            node.inputs[i].default_value = v
        link(signal, node.inputs[0])
        return node.outputs[0]

    def combine(operation, a, b):
        node = nodes.new("ShaderNodeMath")
        node.operation = operation
        node.use_clamp = True
        link(a, node.inputs[0])
        link(b, node.inputs[1])
        return node.outputs[0]

    # Dirt in the shelter of the brow, side pillars and lower rubber seal.
    contact = nodes.new("ShaderNodeAmbientOcclusion")
    contact.inputs["Distance"].default_value = 0.26
    contact.samples = 8
    edging = remap("Dust trapped at seals", contact.outputs["AO"], 0.48, 0.995, 0.92, 0)
    dry = grain("Silicate dust", 62, (1, 1, 1))
    drift = grain("Settled grit", 8, (1.5, 1.5, 0.63))
    fine = remap("Pitted laminate", dry, 0.34, 0.69, 0.03, 0.86)
    dabs = remap("Uneven deposits", drift, 0.36, 0.72, 0.005, 0.39)
    dirt = combine("MULTIPLY", fine, combine("ADD", edging, dabs))
    haze = nodes.new("ShaderNodeMixRGB")
    haze.name = "Weathered outer pane"
    haze.inputs[2].default_value = (0.235, 0.18, 0.14, 1)
    link(dirt, haze.inputs[0])
    link(nodes["Mix (Legacy)"].outputs[0], haze.inputs[1])
    link(haze.outputs[0], glass.inputs["Base Color"])
    link(remap("Scattered highlights", dirt, 0, 0.45, 0.14, 0.67), glass.inputs["Roughness"])
    link(remap("Worn coating", dirt, 0, 0.46, 0.046, 0.51), glass.inputs["Coat Roughness"])
    link(remap("Clearcoat loss", dirt, 0, 0.39, 0.65, 0.08), glass.inputs["Coat Weight"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.29
    bump.inputs["Distance"].default_value = 0.009
    link(dirt, bump.inputs["Height"])
    link(bump.outputs[0], glass.inputs["Normal"])


def visor_scuffs():
    # Two tapered scratches can share a tiny impact. Scatter a few strokes
    # across the glass and concentrate short ones near the lower corners.
    rng = Random(208)
    finish = bpy.data.materials.new("Truss | abraded glass")
    finish.use_nodes = True
    surface = finish.node_tree.nodes["Principled BSDF"]
    surface.inputs["Base Color"].default_value = (0.22, 0.285, 0.29, 1)
    surface.inputs["Roughness"].default_value = 0.52
    vertices, faces = [], []

    def on_windshield(x, h):
        return xyz(x, 31.89 + 23 * h / 58, 155 + h)

    def nick(x, z, dx, dz, width):
        if abs(x + dx) > 74 or not 1 < z + dz < 53:
            return
        i = len(vertices)
        vertices.extend(
            on_windshield(a, b)
            for a, b in [(x - width, z), (x, z - width), (x + dx, z + dz), (x + width, z + width)]
        )
        faces.append((i, i + 1, i + 2, i + 3))

    for i in range(97):
        x = rng.uniform(-73, 73)
        z = rng.uniform(2, 51)
        if i < 57:
            z = rng.uniform(2, 8)
        nick(x, z, rng.uniform(-1, 1), rng.uniform(-0.6, 0.8), rng.uniform(0.1, 0.41))
    for x, z in [(-56, 13), (-33, 39), (25, 14), (67, 35)]:
        for i in range(4):
            t = rng.uniform(0, tau)
            r = rng.uniform(0.7, 3.1)
            nick(x, z, r * cos(t), r * sin(t), 0.28)
    for x, z, dx, dz in [
        (-65, 22, 14, 7),
        (-63, 22, 7, 3),
        (35, 16, 26, 8),
        (40, 19, 8, 3),
        (-4, 35, 10, 4),
        (-24, 5, 18, 1),
    ]:
        nick(x, z, dx, dz, 0.24)
    part("Visor stone chips and scuffs", vertices, faces, finish)
