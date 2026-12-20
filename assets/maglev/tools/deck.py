# SPDX-License-Identifier: LGPL-3.0-only
"""The magnetic plate, individual windings and low-profile field repairs, in Blender 4.3."""

import bpy
from geometry import loft, part, xyz
from pathlib import Path
from yard import edge, rail

mats = bpy.data.materials
black = mats["BASE | deep recess"]
cast = mats["BASE | dark cast steel"]
steel = mats["BASE | worn steel edges"]


def finish(name, color, rough=0.44, metal=0.56, noise=5):
    mat = steel.copy()
    mat.name = name
    nodes = mat.node_tree.nodes
    ramp = nodes["Surface pigment"].color_ramp
    ramp.elements[0].color = (*(c * 0.5 for c in color), 1)
    ramp.elements[1].color = (*color, 1)
    nodes["Uneven coating and oxidation"].inputs["Scale"].default_value = noise
    nodes["Principled BSDF"].inputs["Metallic"].default_value = metal
    nodes["Map Range"].inputs[3].default_value = rough - 0.12
    nodes["Map Range"].inputs[4].default_value = rough + 0.12
    nodes["Bump"].inputs["Strength"].default_value = 0.22
    nodes["Mix (Legacy)"].inputs[0].default_value = 0.74
    nodes["Fine abrasion"].inputs["Scale"].default_value = 31
    return mat


oxide = finish("Deck | oxidation", (0.225, 0.093, 0.033), 0.6, 0.1, 20)
zinc = finish("Deck | scoured patch", (0.462, 0.447, 0.44), 0.37, 0.75, 13)
floor = finish("Station | blackened steel", (0.213, 0.19, 0.18), 0.56, 0.52, 9.2)

# 1 tile at the concept camera spans about (100, -60) or (96, 64) pixels.
PITCH = 3.661
W, H = PITCH * 68, PITCH * 74
source = bpy.data.images.load(str(Path(__file__).resolve().parents[1] / "source/yard.png"))


def steel_skin(night, export=False):
    """One material for the game atlas, the deck and its external hazard band."""
    mat = bpy.data.materials.new("Yard | scuffed induction plate")
    mat.use_nodes = True
    tree = mat.node_tree
    nodes = tree.nodes
    link = tree.links.new
    bsdf = nodes["Principled BSDF"]
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = source
    tex.extension = "CLIP"
    tex.interpolation = "Cubic"
    coord = nodes.new("ShaderNodeTexCoord")
    link(coord.outputs["UV"], tex.inputs["Vector"])
    # Restore the steel and copper albedo from the low-key source. Keep the
    # diffuse response to the headlamps and the three induction strips.
    tone = nodes.new("ShaderNodeGamma")
    tone.inputs[1].default_value = 0.68 if not night else 1.005
    link(tex.outputs[0], tone.inputs[0])
    if export:
        emit = nodes.new("ShaderNodeEmission")
        link(tone.outputs[0], emit.inputs[0])
        link(emit.outputs[0], nodes["Material Output"].inputs[0])
        return mat
    link(tone.outputs[0], bsdf.inputs["Base Color"])
    link(tone.outputs[0], bsdf.inputs["Emission Color"])
    # Only compensate for the painted-in illumination on camera rays.
    # The copper traces never cast light on adjacent parts of the scene.
    reflect = nodes.new("ShaderNodeMath")
    reflect.operation = "MULTIPLY"
    reflect.inputs[1].default_value = 1.07 if night else 0.48
    link(nodes.new("ShaderNodeLightPath").outputs["Is Camera Ray"], reflect.inputs[0])
    link(reflect.outputs[0], bsdf.inputs["Emission Strength"])
    bsdf.inputs["Roughness"].default_value = 0.44
    bsdf.inputs["Metallic"].default_value = 0.43
    bsdf.inputs["Specular IOR Level"].default_value = 0.23
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = 0.022
    bump.inputs["Strength"].default_value = 0.72
    link(tex.outputs[0], bump.inputs["Height"])
    link(bump.outputs[0], bsdf.inputs["Normal"])
    return mat


def textured(name, mat, points, faces, uv):
    obj = part(name, points, faces, mat)
    mesh = obj.data
    layer = mesh.uv_layers.new(name="Approved yard")
    for loop in mesh.loops:
        u, v = uv[loop.vertex_index]
        layer.data[loop.index].uv = (u / 1536, 1 - v / 1024)
    return obj


def panel(i, j, material):
    # Recess the winding between four scarf joints. The narrow lip slopes
    # down into the cassette. All other relief comes from the sampled finish.
    x, y = i * W, 558 + j * H
    points, faces, uv = [], [], []
    j += 5  # The junction is five panels ahead of the model pivot.

    def piece(vertices, coords):
        start = len(points)
        points.extend([xyz(x + u * W, y + v * H, z) for u, v, z in vertices])
        uv.extend(coords)
        faces.append(tuple(range(start, len(points))))

    def mix(a, b, t):
        return (a[0] * (1 - t) + b[0] * t, a[1] * (1 - t) + b[1] * t)

    for sign in (-1, 1):
        for across in (True, False):
            a, b, c, d = (
                edge(i, j + (sign > 0), True, sign) if across else edge(i + (sign > 0), j, False, sign)
            )

            def point(t, w, z):
                u, v = t - 0.5, sign * (0.5 - w)
                return (u, v, z) if across else (v, u, z)

            def sample(t, w):
                near = mix(a, b, t)
                far = mix(c, d, t)
                return mix(near, far, w)

            for lo, hi, base, top in [(0, 0.162, 0, 0), (0.162, 0.174, 0, -1.6)]:
                data = [(lo, lo, base), (1 - lo, lo, base), (1 - hi, hi, top), (hi, hi, top)]
                piece([point(t, w, z) for t, w, z in data], [sample(t, w) for t, w, _ in data])
    # Use the unobstructed original cassette as the common die.
    # The winding has exactly three thin, rounded-square, unlit traces.
    corners = [(-0.326, -0.326), (0.326, -0.326), (0.326, 0.326), (-0.326, 0.326)]
    piece(
        [(u, v, -1.6) for u, v in corners],
        [(321 + 97 * u + 102 * v, 732 + 62 * u - 60 * v) for u, v in corners],
    )
    return textured("Magnetic road", material, points, faces, uv)


def caution(i, j, material, branch=False):
    x, y = i * W, 558 + j * H
    quad = [(-0.045, -0.5), (-0.045, 0.5), (0.045, 0.5), (0.045, -0.5)]
    if branch:
        quad = [(v, u) for u, v in quad]
    return textured(
        "Perimeter paint",
        material,
        [xyz(x + u * W, y + v * H, 1) for u, v in quad],
        [(0, 1, 2, 3)],
        rail(round(i if branch else j)),
    )


def scrap(name, mat, x, y, z, coords, thickness, bevel=0.65):
    return loft(name, [[xyz(x + a, y + b, h) for a, b in coords] for h in (z, z + thickness)], mat, bevel)
