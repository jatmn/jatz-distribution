# SPDX-License-Identifier: LGPL-3.0-only
"""Build the Truss master with the project's Shutter lighting rig and paint channels.

blender -b assets/quinityn-freighter/source/quinityn-freighter.blend -P assets/maglev/tools/build_truss.py
"""

from math import cos, sin, tau
from pathlib import Path
from random import Random

import sys
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from geometry import clipped, casing, block, bolt, cylinder, loft, part, profile, strut, tubing, xyz

from glazing import weather_glass, visor_scuffs

scene = bpy.data.scenes["Scene"]
root = bpy.data.objects["Freighter | rotate this assembly"]
for child in list(root.children_recursive):
    bpy.data.objects.remove(child, do_unlink=True)
root.rotation_euler = (0, 0, 0)
root.location = (0, 0, 0)
root.scale = (1, 1, 1)
mats = bpy.data.materials
steel = mats["BASE | worn steel edges"]
cast = mats["BASE | dark cast steel"]
black = mats["BASE | deep recess"]
bronze = mats["BASE | brass"]
copper = mats["BASE | aged copper"]
glass = mats["BASE | smoky armored teal glass"]
lamp = mats["BASE | warm headlights"]
rear = mats["BASE | red rear lights"]
cab, orange, blue = [mats["PAINT | " + key] for key in ("cab", "trim", "cargo")]
silver = steel.copy()
silver.name = "Truss | burnished steel"
for spec, color, roughness in (
    (steel, (0.31, 0.273, 0.245), 0.38),
    (cast, (0.075, 0.081, 0.095), 0.42),
    (copper, (0.98, 0.265, 0.087), 0.29),
    (bronze, (0.61, 0.365, 0.153), 0.30),
    (silver, (0.46, 0.409, 0.371), 0.29),
    (cab, (0.228, 0.079, 0.243), 0.33),
    (orange, (1.0, 0.291, 0.075), 0.34),
    (blue, (0.109, 0.184, 0.287), 0.42),
):
    nodes = spec.node_tree.nodes
    ramp = nodes["Surface pigment"].color_ramp
    ramp.elements[0].color = (*(c * 0.38 for c in color), 1)
    ramp.elements[1].color = (*color, 1)
    nodes["Principled BSDF"].inputs["Roughness"].default_value = roughness

# Narrow turquoise sky reflection on the full-width armoured windshield.
sky = glass.node_tree.nodes["Broad subdued sky reflection"].color_ramp
for stop, colour in zip(
    sky.elements, [(0.005, 0.025, 0.036), (0.006, 0.079, 0.113), (0.026, 0.172, 0.221), (0.008, 0.049, 0.083)]
):
    stop.color = (*colour, 1)
sky.elements[1].position = 0.44
sky.elements[2].position = 0.605
sky.elements[3].position = 0.78
glass.node_tree.nodes["Mix (Legacy)"].inputs[0].default_value = 0.94
lamp.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.95
strip = bpy.data.materials.new("Truss | pale blue induction strips")
strip.use_nodes = True
bsdf = strip.node_tree.nodes["Principled BSDF"]
bsdf.inputs["Emission Color"].default_value = (0.134, 0.565, 1, 1)
bsdf.inputs["Emission Strength"].default_value = 2.85
aov = scene.view_layers[0].aovs.add()
aov.name = "strips"
aov.type = "VALUE"
output = strip.node_tree.nodes.new("ShaderNodeOutputAOV")
output.aov_name = aov.name
output.inputs["Value"].default_value = 1

# The pan turns up behind the lamps. The two headlight buckets and the
# radiator are stepped castings with actual apertures for the internal parts.
block("Floating chassis", black, 0, 551, 31, 170, 1050, 43, 6, 16)
block("Tractor sill", cast, 0, 122, 42, 212, 225, 56, 5, 15)
block("Crash beam", steel, 0, 12, 38, 216, 28, 44, 2.3, 9)
block("Front skirt", steel, 0, -5, 39, 93, 9, 23, 1.2, 2)
for x in (-40, 40):
    bolt(x, -9.4, 51, 2.1, 1, -1, cast)


def fascia(name, x, outer, inner, lip, base):
    return casing(
        name,
        steel,
        [
            [xyz(x + u, y, h) for u, h in outline]
            for outline, y in ((outer, base), (outer, lip), (inner, lip), (inner, base))
        ],
        1.15,
    )


fascia("Twin inlet", 0, clipped(-47, 47, 60, 104, 2, 2), clipped(-42, 42, 66, 98, 1, 1), -11, 9)
block("Intake shadow", black, 0, 6, 59, 96, 10, 46, 1)
block("Louvre", silver, 0, -7, 79, 86, 9, 5, 0.85)
for s in (-1, 1):
    x = 73 * s
    block("Impact pad", steel, x, 6, 38, 47, 28, 34, 1.7, 3)
    for u in (-15, 15):
        bolt(x + u, -8, 47, 2.1, 1, -1, cast)
    block("Lamp pocket", black, x, 5, 70, 47, 20, 35, 2)
    fascia("Lamp bucket", x, clipped(-23, 23, 71, 103, 3, 3), clipped(-18, 18, 76, 98, 1.6, 1.6), -9, 12)
    block("Parabolic reflector", bronze, x, -5, 75, 38, 5, 24, 1)
    # Two lens flutes split the warm reflector without obscuring the lamp.
    block("Warm headlamp", lamp, x, -7, 78, 32, 2, 17, 0.9)
    for z in (82, 91):
        block("Lens flute", bronze, x, -8.2, z, 32, 1.3, 0.75, 0.25)
    # Rolled-in shoulder, broad flat crest, and a swept relief behind the lamp.
    rings = []
    for w, toe, height, tail in (
        (96, -4, 101, 106),
        (110, -4, 101, 112),
        (115, 0, 97, 114),
        (116, 6, 96, 112),
    ):
        rings.append(
            [
                xyz(w * s, y, h)
                for y, h in [
                    (toe, 45),
                    (toe, height),
                    (63, 136),
                    (84, 136),
                    (tail, 110),
                    (tail, 59),
                    (66, 42),
                    (13, 39),
                ]
            ]
        )
    loft("Bumper wing", rings, steel, 2.1)
    bolt(s * 104, 65, 135.8, 2.6, mat=steel)


# The sill, glazing and brow have different fore and aft inclinations. A single
# sheared box makes the side window rectangular and leaves too much glass.
def cross_section(w, front, back, z, clip=7):
    return [
        xyz(x, y, z)
        for x, y in [
            (-w + clip, front),
            (w - clip, front),
            (w, front + clip),
            (w, back - clip),
            (w - clip, back),
            (-w + clip, back),
            (-w, back - clip),
            (-w, front + clip),
        ]
    ]


def shell(name, material, sections, radius=1.5):
    return loft(name, [cross_section(*level) for level in sections], material, radius)


shell(
    "Cab lower armour",
    cab,
    [(97, 7, 221, 72, 11), (98, 7, 221, 122, 11), (95, 11, 218, 131, 10), (93, 32, 212, 145, 9)],
    2.1,
)
shell("Sill reveal", black, [(94, 30, 210, 144), (94, 30, 210, 146)], 0.6)
shell("Beaded door sill", cab, [(94, 30, 209, 146), (94, 30, 209, 152), (92, 32, 207, 154)], 0.9)
shell("Window gasket", black, [(91, 31, 183, 153), (90, 32, 183, 157)], 0.8)
weather_glass(glass)
visor_scuffs()
visor = shell("Tapered windshield", glass, [(90, 32, 182, 155, 7), (81, 55, 172, 213, 6)], 1.9)
side_glass = glass.copy()
side_glass.name = "Truss | shaded door glass"
side_glass.node_tree.nodes["Mix (Legacy)"].inputs[0].default_value = 0.36
visor.data.materials.append(side_glass)
corner_glass = glass.copy()
corner_glass.name = "Truss | refracted visor corner"
corner_glass.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (
    0.011,
    0.092,
    0.143,
    1,
)
corner_glass.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.57
visor.data.materials.append(corner_glass)
for face in visor.data.polygons:
    if 0.43 < abs(face.normal.x) < 0.85:
        face.material_index = 2
    if abs(face.normal.x) > 0.88:
        face.material_index = 1
shell("Rear bulkhead", cab, [(94, 181, 218, 134), (93, 181, 216, 151), (82, 170, 200, 216)], 2)
shell("Brow seal", black, [(83, 54, 182, 208), (84, 53, 182, 212)], 0.8)
shell("Rolled roof lip", cab, [(90, 49, 206, 210, 8), (89, 50, 205, 215, 8), (82, 59, 204, 231, 8)], 1.55)
shell("Raised roof", cab, [(74, 71, 200, 231), (74, 72, 200, 241)], 2.1)
block("Sunken roof seal", black, 0, 142, 241, 115, 60, 3, 1, 6)
block("Access panel", cab, 0, 142, 243, 114, 59, 10, 1.9, 5)
block("Hatch split", cast, 0, 143, 252.75, 111, 1.2, 0.7, 0.2)
for s in (-1, 1):
    # Recessed trapezoidal side window with an inset seal and slanted door posts.
    def post(name, material, lower, upper, width, thickness):
        lip = 2.25 if material == cab else 0.4
        rings = []
        for x, y, z in ((91, lower, 151), (82, upper, 211)):
            rings.append(
                [
                    xyz(s * (x + u), y + v, z)
                    for u, v in ((-thickness, -width), (lip, -width), (lip, width), (-thickness, width))
                ]
            )
        loft(name, rings, material, 1.1)

    post("A pillar gasket", black, 89, 114, 7, 6)
    post("A pillar", cab, 89, 114, 4, 3)
    post("B pillar gasket", black, 181, 170, 6, 7)
    post("B pillar", cab, 185, 174, 6, 5)
    tubing(
        "Brow panel joint",
        black,
        [(s * 90, 179, 211), (s * 89, 179, 215), (s * 82, 179, 231), (s * 74, 179, 231)],
        0.84,
    )
    tubing("Roof fold", cast, [(s * 48, 114, 252.95), (s * 48, 170, 252.95)], 0.43)
    strut("Door reveal", black, (s * 94, 189, 142), (s * 83, 177, 224), 1.2, 2, 0.3)
    strut("Window seal", black, (s * 91, 47, 155), (s * 91, 181, 155), 2, 3, 0.5)
    strut("Brow reveal", black, (s * 91, 178, 211), (s * 83, 173, 232), 2, 1.9, 0.25)
    block("Door surround", black, s * 98, 139, 73, 2, 103, 52, 1)
    block("Door armour", cab, s * 99, 139, 74, 3, 99, 50, 1)
    block("Door pull recess", black, s * 100, 171, 114, 3, 23, 7, 0.6)
    block("Door grip", cab, s * 102, 171, 116, 4, 19, 4, 0.75)
    strut("Door return", black, (s * 98, 189, 76), (s * 98, 189, 123), 1.6, 1.6, 0.35)
    bolt(s * 107, 27, 49, 2.5, 0, s, cast)
    tubing(
        "Hood split",
        black,
        [(s * 53, 6.7, 94), (s * 53, 6.7, 122), (s * 53, 10.8, 131), (s * 53, 31.4, 145.3)],
        0.71,
    )
    strut("Door seam", cast, (s * 98, 189, 121), (s * 94, 189, 148), 1.6, 1.4, 0.25)
    cylinder("Hood socket", cast, (s * 71, 17, 133), (s * 71, 15, 136), 6, 0.7, 12)
    cylinder("Hood stud", silver, (s * 71, 15, 136), (s * 71, 14, 137.4), 4.7, 0.7, 12)
# These are the lit spans in the approved 535 px projection. The same emitters
# supply the sprite light pass and the reflection sources in the studio.
from dimensions import LIGHTS


def runner(s, tractor):
    # Closed stepped casting. The front shoe has an arched shoulder and a
    # return below the door. The rear one forms a sill under the Warren frame.
    if tractor:
        front, back, foot, crown = 27, 243, 38, 112
        a, b, pitch, lip, inner = 60, 215, 24, 157, 123
        lower, upper = 61, 100
        outline = clipped(front, back, foot, crown, 6, pitch)
        section = clipped(front - 4, back + 3, foot, crown, 5, pitch)
    else:
        front, back, foot, crown = 362, 1137, 6, 69
        a, b, pitch, lip, inner = 414, 1115, 7, 166, 126
        lower, upper = 26, 58
        outline = clipped(front + 17, back, foot, crown, 5, pitch)
        section = clipped(front, back + 2, foot, crown, 6, pitch)
    opening = clipped(a, b, lower, upper, 6, 7)
    bevel = clipped(a - 2, b + 2, lower - 1.5, upper + 1.5, 7, 8)

    def loop(depth, yz):
        return [xyz(s * depth, y, h) for y, h in yz]

    casing(
        "Swept front nacelle" if tractor else "Longitudinal guide shoe",
        steel,
        [
            loop(inner, section),
            loop(lip - 8, section),
            loop(lip, outline),
            loop(lip, bevel),
            loop(lip - 2, opening),
            loop(inner, opening),
        ],
        1.15,
    )
    block(
        "Flux shield",
        cast,
        s * (inner - 14),
        (front + back) / 2,
        foot + 2,
        33,
        back - front - 7,
        crown - foot - 5,
        3,
        9,
    )
    profile(
        "Channel liner", black, s * (lip - 21), 13, clipped(a - 3, b + 3, lower - 2, upper + 2, 6, 6), 1.7
    )
    for z in (lower + 8, upper - 8):
        # Routed back into the casting at both ends, with swept elbows.
        def elbow(end, d):
            return [
                (s * (lip - 17 + 12 * sin(t)), end + d * (16 - 12 * cos(t)), z)
                for t in (n * tau / 40 for n in range(11))
            ]

        tubing("Recirculating copper rail", copper, elbow(a, 1) + elbow(b, -1)[::-1], 5.7)
    for y in (49, 226) if tractor else (391, 1127):
        bolt(s * lip, y, foot + 11, 3.5, 0, s, steel)
    if tractor:
        # Overlapping flange and concealed support beneath the cab step.
        profile(
            "Boarding step",
            cast,
            s * 114,
            36,
            [(53, 58), (69, 105), (204, 105), (220, 91), (208, 53), (72, 53)],
            2,
        )
        for y in (79, 201):
            block("Step break", cast, s * 138, y, crown - 0.15, 35, 1.3, 0.4, 0.15)
            bolt(s * 133, y + (-9 if y < 120 else 9), crown, 2.4, mat=steel)
        for z in (foot, foot + 1.4):
            block("Threshold", cast, s * 135, 137, z, 33, 133, 1.6, 0.4)
    else:
        # The front of the long shoe wraps out and under the first diagonal.
        # Both octagons follow the inside of the rail. No open end cap.
        rings = []
        for z, w, tip in [(8, 164, 344), (13, 170, 338), (55, 170, 344), (64, 167, 350)]:
            rings.append(
                [
                    xyz(s * u, y, z)
                    for u, y in [
                        (101, tip + 9),
                        (120, tip),
                        (138, tip),
                        (w, tip + 23),
                        (w, 391),
                        (158, 396),
                        (95, 396),
                        (86, 386),
                    ]
                ]
            )
        loft("Forged leading knuckle", rings, steel, 2.1)
        for y in (661, 858, 1047):
            path = [
                (146, 65),
                (160, 65),
                (170, 63),
                (175, 57),
                (175, 23),
                (166, 23),
                (166, 54),
                (161, 58),
                (141, 58),
            ]
            loft(
                "Formed rail strap",
                [[xyz(s * x, y + offset, z) for x, z in path] for offset in (-9, 9)],
                steel,
                1.7,
            )
            bolt(s * 175, y, 32, 2.7, 0, s)
    for start, length in LIGHTS[:1] if tractor else LIGHTS[1:]:
        z = foot + 8.6
        block("Emitter socket", cast, s * lip, start + length / 2, z - 6, 2.8, length + 10, 12, 1)
        block("Induction strip", strip, s * (lip + 1.7), start + length / 2, z - 1.85, 1.5, length, 3.7, 0.54)


for s in (-1, 1):
    runner(s, True)
    runner(s, False)

# Split yoke. The bellows terminate in ports on the two bulkheads.
block("Engine cradle", cast, 0, 342, 46, 160, 205, 46, 5, 13)
block("Windings base", black, 0, 343, 88, 142, 138, 52, 5, 26)
for y in (220, 486):
    block("Hose manifold", cast, 0, y, 86, 151, 26, 99, 4, 9)


def bellows(s, control):
    def point(t):
        a, b, c, d = control
        weights = ((1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t**3)
        x, y, z = [sum(w * v for w, v in zip(weights, values)) for values in zip(a, b, c, d)]
        return s * x, y, z

    def along(t):
        return xyz(*point(t))

    n = int(sum((along(t / 20) - along((t - 1) / 20)).length for t in range(1, 21)) * 10)
    tubing("Coolant line", black, [point(j / 24) for j in range(25)], 9)
    for k in range(n):
        t = (k + 0.5) / n
        cylinder("Flexible sleeve", cast, point(t - 0.36 / n), point(t + 0.36 / n), 10.6, 1.55, 16)
    for t, u in ((0, 0.105), (0.91, 1)):
        cylinder("Crimped hose end", steel, point(t), point(u), 12.5, 1.6, 8)


for s in (-1, 1):
    x = 99 * s
    cylinder("Articulation axle", cast, (0, 338, 94), (x, 338, 94), 32, 3)
    cylinder("Yoke pin", steel, (s * 94, 338, 94), (s * 119, 338, 94), 25, 2.4)
    cylinder("Recessed keeper", black, (s * 118, 338, 94), (s * 121, 338, 94), 15, 1)
    cylinder("Pivot cap", steel, (s * 120, 338, 94), (s * 123, 338, 94), 12.5, 1.1)
    cylinder("Grease port", cast, (s * 123, 338, 94), (s * 123.5, 338, 94), 2.5, 0.1, 6)
    # Each half is a single forging with wide, curved shoulders at the bearing.
    for d in (-1, 1):
        rings = []
        for width, y, z, h in [
            (25, 328, 94, 17),
            (24, 316, 100, 17),
            (21, 295, 128, 17),
            (20, 263, 164, 16),
            (20, 254, 170, 13),
            (20, 240, 172, 12),
        ]:
            f = (328 - y) / 88
            rings.append(
                [
                    xyz(s * (101 - 21 * f + u * width / 2), 338 + d * (338 - y + v * 8), z - v * h)
                    for u, v in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
                ]
            )
        loft("Drop-forged yoke arm", rings, steel, 1.9)
        y = 338 + 98 * d
        strut("Top tie", steel, (s * 82, y, 173), (s * 25, y, 173), 19, 19, 1.7)
        block("Pivot ear", steel, s * 81, y, 160, 26, 31, 28, 3, 5)
        bolt(s * 94, y, 174, 4.4, 0, s)
        bolt(s * 81, y, 188, 3.0, mat=steel)
    strut("Upper return", steel, (s * 83, 436, 174), (s * 91, 490, 209), 21, 20, 2)
    block("Pivot clamp", steel, s * 89, 486, 194, 23, 25, 30, 3.5, 4)
    bolt(s * 100, 486, 210, 4.7, 0, s)
    bolt(s * 89, 486, 224, 3.6, mat=steel)
    strut("Lower clevis", cast, (s * 91, 332, 88), (s * 80, 399, 68), 20, 22, 2)
    strut("Chassis tie rod", cast, (s * 67, 214, 83), (s * 78, 302, 73), 17, 15, 2)
    for controls in (
        [(76, 217, 100), (127, 248, 121), (99, 283, 108), (81, 323, 86)],
        [(56, 217, 135), (65, 246, 152), (62, 269, 131), (53, 310, 119)],
        [(48, 201, 178), (60, 225, 189), (48, 243, 191), (50, 284, 174)],
        [(53, 397, 175), (49, 421, 184), (54, 455, 180), (56, 481, 182)],
        [(66, 372, 112), (87, 408, 154), (89, 446, 134), (66, 472, 119)],
    ):
        bellows(s, controls)
    for y in (285, 401):
        strut("Copper shoe bracket", bronze, (s * 65, y, 83), (s * 52, y, 176), 14, 15, 1.7)
        block("Insulator foot", cast, s * 65, y, 79, 27, 23, 14, 2, 4)

# Recess the winding into two heavy collars, leaving the sides visible.
for d in (-1, 1):
    rings = []
    for j in range(-24, 25):
        t = j * tau / 164
        rings.append(
            [
                xyz(0.92 * r * sin(t), 343 + d * r * cos(t), h)
                for r, h in ((70, 146), (85, 146), (85, 195), (70, 195))
            ]
        )
    loft("Retaining arc", rings, bronze, 1.2)
    for s in (-1, 1):
        y = 343 + d * 58
        block("Tabbed collar", bronze, s * 51, y, 159, 29, 31, 36, 3, 7)
        cylinder("Boss", bronze, (s * 51, y, 191), (s * 51, y, 197), 12.3, 1.4)
        bolt(s * 51, y, 197, 7.2, mat=bronze)
turns = 44
coil = []
for i in range(turns * 32 + 1):
    t = i * tau / 32
    radius = 49.5 + 14 * cos(t)
    coil.append((radius * 0.92 * cos(t / turns), 343 + radius * sin(t / turns), 164 + 33 * sin(t)))
tubing("Induction winding", copper, coil, 3.48)


# Box sections, sealed pods and recessed fasteners. All diagonal braces are
# physical beams, so lit edges and occlusion follow the vehicle through turns.
block("Cargo bed", cast, 0, 796, 53, 239, 686, 31, 4, 12)
for i in range(3):
    y = 607.5 + 205 * i
    block("Pod floor", black, 0, y, 78, 185, 197, 17, 3, 6)
    block("Sealed cargo pod", blue, 0, y, 93, 175, 187, 106, 5, 7)
    block("Lid gasket", black, 0, y, 194, 172, 193, 9, 2, 5)
    block("Rim", steel, 0, y, 199, 167, 192, 12, 1.75, 5)
    block("Door seal", black, 0, y, 210, 161, 184, 1.5, 0.5, 3)
    block("Recessed pressure door", blue, 0, y, 210, 151, 173, 2.1, 0.85, 4)
    for sign in (-1, 1):
        block("Steel lid return", steel, sign * 80, y, 208, 5, 174, 7.2, 0.8)
        block("Steel lid end", steel, 0, y + sign * 91, 208, 161, 5, 7.2, 0.8)
    for s in (-1, 1):
        block("Side recess", black, 88 * s, y, 152, 4, 43, 13, 1)
        block("Handle", silver, 91 * s, y, 154, 6, 36, 9, 1.4)
        block("Rebated side seam", black, 87.6 * s, y, 180, 1.1, 178, 1.7, 0.3)
        block("Lower rebate", cast, 87.6 * s, y, 103, 1.1, 178, 1.7, 0.3)
        for d in (-1, 1):
            block("Crate corner", cast, 84 * s, y + d * 88, 90, 12, 13, 105, 2)
            block("Reinforced toe", cast, 86 * s, y + d * 88, 84, 21, 24, 17, 2)
            bolt(96 * s, y + d * 88, 94, 2.5, 0, s)
            bolt(75 * s, y + d * 84, 212, 2.5, mat=cast)
        block("Steel rim", steel, 0, y + 93 * s, 209, 165, 6, 4, 0.6)
    block("Latch base", black, 0, y, 212, 35, 33, 4, 1.3, 3)
    block("Brass lock", bronze, 0, y, 214, 34, 32, 9, 1.6, 3)
    block("Catch", bronze, 0, y, 223, 18, 18, 7, 1.4, 3)
    block("Key slot", black, 0, y, 229.7, 4, 9, 1, 0.4)


# The upper joints are two pressed saddles shaped around the chord, with a
# deep side cheek over the pivot line. The lower socket encloses both feet.
def joint(s, y, upper):
    if upper:
        levels = [
            (192, 94, 16, 16, 4),
            (197, 94, 19, 19, 4),
            (224, 94, 19, 19, 4),
            (232, 94, 16, 19, 3),
            (233, 94, 15, 18, 3),
        ]
    else:
        # A cranked cheek overlaps the ledge, and the two pin centres line up
        # with the flared ends of the diagonals. Leave the rail channel clear.
        levels = [
            (63, 146, 20, 22, 2.5),
            (68, 146, 21, 23, 2.5),
            (76, 146, 21, 23, 3),
            (94, 138, 12, 21, 3),
            (96, 137, 11, 18, 3),
        ]
    rings = []
    for z, x, w, h, c in levels:
        rings.append([xyz(s * (x + u), y + v, z) for u, v in clipped(-w, w, -h, h, c, c)])
    loft("Formed saddle" if upper else "Truss foot", rings, orange, 1.35)
    if upper:
        bolt(s * 94, y, 233, 8.3, mat=silver)
        for d in (-1, 1):
            block("Bend inside shoulder", orange, s * 76, y + 8 * d, 196, 9, 15.5, 21, 1)
            bolt(s * 72, y + 9 * d, 207, 4.8, 0, -s)
        block("Gusset seam", cast, s * 112.5, y, 221.5, 1.1, 29, 1, 0.25)
    else:
        block("Socket parting line", cast, s * 146, y, 68, 43, 44, 1.3, 0.3, 2)
    for direction in (-1, 1):
        if upper:
            bolt(s * 113, y + 10 * direction, 208, 5.25, 0, s, silver)
        else:
            # Lower pivot axis follows the normal of the sloping socket.
            def axis(t):
                return (s * (158.5 + 0.72 * t), y + 10 * direction, 85 + 0.83 * t)

            cylinder("Seat", cast, axis(-1.5), axis(0.8), 6.6, 0.45)
            cylinder("Foot pin", silver, axis(0.7), axis(4), 5.45, 0.65, 16)


def diagonal(s, foot, apex):
    # Orient the web relative to the cargo side. The foot flares over the
    # lower pin and the head tucks under the saddle's vertical cheek.
    dy = apex - foot
    sign = 1 if dy >= 0 else -1
    lower = foot + (0 if abs(dy) < 12 else 10 * sign)
    upper = apex - (0 if abs(dy) < 12 else 10 * sign)
    rings = []
    for t, half_depth, half_width in (
        (0, 10, 12),
        (0.075, 10, 12),
        (0.2, 9.2, 10.8),
        (0.80, 9.2, 10.8),
        (0.94, 10, 11.8),
        (1, 10, 11.8),
    ):
        y = lower * (1 - t) + upper * t
        x = 145 * (1 - t) + 97 * t
        z = 81 + 127 * t
        # The broad face is parallel to the side of the canted frame.
        angle = (upper - lower) / 127
        depth = half_width / (1 + angle**2) ** 0.5
        rings.append(
            [
                xyz(s * (x + i * half_depth + j * depth * angle * 0.38), y + j * depth, z - j * depth * angle)
                for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))
            ]
        )
    loft("Raked box section", rings, silver, 1.85)


def leading_fork(s):
    # Narrow two-piece leading brace bolted either side of the coupling.
    for d in (-1, 1):
        rings = []
        for t, half_width in ((0, 7.3), (0.08, 7.3), (0.18, 6.5), (0.85, 6.5), (1, 7)):
            x, y, z = 147 - t * 53, 393 + t * 102, 82 + t * 127
            rings.append(
                [
                    xyz(s * (x + d * 9.5 + i * half_width + j * 2.7), y + j * 8, z - j * 6.2)
                    for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))
                ]
            )
        loft("Draw fork", rings, silver, 1.5)
        for z in (104, 204):
            t = (z - 82 - 6.2) / 127
            x = 147 - t * 53 + d * 9.5 - 2.7
            y = 393 + t * 102 - 8
            bolt(s * x, y, z, 3.85, 1, -1, silver)


for s in (-1, 1):
    block("Top chord", steel, 96 * s, 814, 195, 22, 642, 29, 1.65)
    block("Inset facing", cast, 85 * s, 814, 196, 2.6, 614, 17, 1)
    block("Bottom chord", steel, 134 * s, 756, 57, 40, 752, 19, 2.1, 6)
    ankles = [393, 598, 803, 1008, 1119]
    for ankle in ankles:
        joint(s, ankle, False)
    for i in range(4):
        y = 505 + 205 * i
        joint(s, y, True)
        if i == 0:
            leading_fork(s)
        else:
            diagonal(s, ankles[i], y)
        diagonal(s, ankles[i + 1], y)
    # Form the tail around two recessed marker lamps and a towing socket.
    # The corners of the impact bar sit under the ends of both runners.
    hull = [(89, 74), (120, 80), (149, 66), (158, 54), (158, 22), (146, 15), (93, 17), (81, 29)]
    lens = [(101, 61), (109, 64), (134, 60), (141, 55), (141, 43), (138, 41), (105, 41), (101, 45)]
    casing(
        "Tail lamp bezel",
        steel,
        [
            [xyz(s * u, v, z) for u, z in path]
            for path, v in ((hull, 1136), (hull, 1150), (lens, 1150), (lens, 1136))
        ],
        1.45,
    )
    block("Tail lamp well", black, s * 121, 1140, 38, 46, 8, 31, 1.2)
    block("Tail light", rear, s * 121, 1145, 45, 32, 5, 12, 1.65)
    for stop in (-8, 8):
        block("Lens guard", cast, s * (121 + stop), 1148, 41, 1.8, 6, 22, 0.45)
    for x in (104, 144):
        bolt(s * x, 1150, 28, 2.8, 1, 1, cast)
    block("Rear sill", steel, s * 63, 1141, 49, 79, 22, 24, 1.9, 6)
    block("Recessed striker", cast, s * 80, 1118, 120, 13, 19, 62, 1.9, 3)
    for z in (127, 172):
        bolt(s * 80, 1127, z, 3, 1, 1, silver)
    # High-wear tapered step, bolted through the crossmember.
    profile(
        "Rear rub rail",
        steel,
        s * 68,
        89,
        [(1125, 39), (1137, 45), (1153, 43), (1158, 39), (1158, 29), (1153, 24), (1131, 24)],
        1.4,
    )
    for x in (35, 98):
        bolt(s * x, 1158, 34, 2.8, 1, 1, cast)
    for x in (40, 57, 74, 91):
        strut("Tread", cast, (s * (x - 4), 1139, 73), (s * (x + 3), 1149, 73), 2.8, 1.3, 0.4)
block("Rear grab recess", black, 0, 1111, 149, 60, 5, 17, 1.6, 2)
block("Grab bar", silver, 0, 1116, 152, 51, 7, 10, 1.1)
block("Box receiver", cast, 0, 1141, 24, 49, 29, 47, 3.2, 5)
block("Hitch slot", black, 0, 1157, 37, 37, 5, 24, 1.5)
for z in (32, 63):
    block("Tow hook plate", steel, 0, 1152, z, 44, 28, 6, 1.1, 6)
cylinder("Draw pin", silver, (0, 1159, 27), (0, 1159, 71), 5.8, 0.8)
bolt(0, 1159, 71, 7, mat=steel)

for i in range(4):
    y = 505 + 205 * i
    block("Crossbeam", steel, 0, y, 183, 185, 18, 31, 1.7)
    for s in (-1, 1):
        if 0 < i < 3:
            # A single line of interleaved knuckles, two hinges per lid.
            x = 39 * s
            cylinder("Hinge shaft", cast, (x - 24, y, 217), (x + 24, y, 217), 5.2, 0.55)
            for offset in (-15, 0, 15):
                u = x + offset
                d = 1 if offset == 0 else -1
                block("Hinge leaf", cast, u, y + 5 * d, 208, 13, 15, 8, 0.85)
                cylinder("Knuckle", steel, (u - 6.6, y, 217), (u + 6.6, y, 217), 7.1, 0.8)


# The same fixed pivot, orthographic 45-degree camera and shadow camera at every heading.
for view in bpy.data.scenes:
    if view.camera:
        view.camera.data.ortho_scale = 19.0
root["shadow_sun"] = next(o for o in scene.objects if o.type == "LIGHT" and o.data.type == "SUN")
# A thin reflection in the polished upper edges and windscreen.
for position, strength, length in [
    ((6, -8, 3.6), 540, 8),
    ((-7, 4, 6), 365, 5),
    ((-2, -5, 8), 270, 3),
    ((8, 2, 4), 405, 5),
]:
    data = bpy.data.lights.new("Strip softbox", "AREA")
    data.shape = "RECTANGLE"
    data.size = length
    data.size_y = 0.7
    data.energy = strength
    data.color = (1, 0.859, 0.755)
    ob = bpy.data.objects.new("Strip softbox", data)
    scene.collection.objects.link(ob)
    ob.location = position
    ob.rotation_euler = (-Vector(position)).to_track_quat("-Z", "Y").to_euler()
# Keep colour in the illuminated lid surfaces and catch the machined bevels.
for light in scene.objects:
    if light.type == "LIGHT":
        light.data.energy *= 0.51 if light.name.startswith("Strip") else 0.56
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.15
for material in (silver, steel, copper, bronze):
    nodes = material.node_tree.nodes
    nodes["Map Range"].inputs[3].default_value = 0.277
    nodes["Map Range"].inputs[4].default_value = 0.457
    nodes["Bump"].inputs["Strength"].default_value = 0.15
# The long brushed webs scatter the key light across the grain.
silver.node_tree.nodes["Map Range"].inputs[3].default_value = 0.43
silver.node_tree.nodes["Map Range"].inputs[4].default_value = 0.55
for material in (cab, blue, orange):
    nodes = material.node_tree.nodes
    nodes["Math"].inputs[1].default_value = 0.613
    nodes["Map Range"].inputs[3].default_value = 0.26
    nodes["Map Range"].inputs[4].default_value = 0.43
# Short chips along exposed ridges. One mesh for each material to keep evaluation cheap.
rng = Random(973)
for worn in (mats["BASE | old oxide and seam deposits"], cast, steel):
    vertices, faces = [], []
    for cx, cy, z, width, length, count in [
        (0, 129, 241, 131, 105, 72),
        (0, 143, 253, 101, 47, 34),
        *[(0, 607.5 + 205 * i, 212.1, 149, 171, 46) for i in range(3)],
        *[(s * 96, 816, 224, 15, 625, 74) for s in (-1, 1)],
    ]:
        for _ in range(count):
            x = cx + rng.uniform(-width / 2, width / 2)
            y = cy + rng.uniform(-length / 2, length / 2)
            a, b = rng.uniform(0.17, 1.15), rng.uniform(0.4, 3.1)
            start = len(vertices)
            vertices.extend(
                [
                    xyz(x + u, y + v, z + 0.035)
                    for u, v in ((-a, -b), (0.8 * a, -b * 0.45), (a, b), (-0.1 * a, b * 0.6))
                ]
            )
            faces.append(tuple(range(start, start + 4)))
    part("Scattered fine wear", vertices, faces, worn)


# Directional grain and short scrapes in the metal under the coating.
def scour(material):
    tree = material.node_tree
    nodes = tree.nodes
    nodes["Dirt trapped in seams"].inputs["Distance"].default_value = 0.345
    nodes["Mix (Legacy)"].inputs[0].default_value = 0.91
    coord = nodes["Texture Coordinate"].outputs["Object"]
    scale = nodes.new("ShaderNodeVectorMath")
    scale.operation = "MULTIPLY"
    scale.inputs[1].default_value = (1.4, 0.16, 1.1)
    tree.links.new(coord, scale.inputs[0])
    wear = nodes.new("ShaderNodeTexNoise")
    wear.inputs["Scale"].default_value = 31
    wear.inputs["Detail"].default_value = 2
    tree.links.new(scale.outputs[0], wear.inputs[0])
    wear.name = "Brush marks"
    abrasion = nodes.new("ShaderNodeValToRGB")
    stops = abrasion.color_ramp.elements
    stops[0].position = 0.32
    stops[0].color = (0.42, 0.38, 0.36, 1)
    stops[1].position = 0.68
    stops[1].color = (1.55, 1.42, 1.32, 1)
    stops.new(0.52).color = (1, 1, 1, 1)
    tree.links.new(wear.outputs[0], abrasion.inputs[0])
    surface = nodes["Principled BSDF"]
    mix = nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 0.45
    tree.links.new(surface.inputs["Base Color"].links[0].from_socket, mix.inputs[1])
    tree.links.new(abrasion.outputs[0], mix.inputs[2])
    tree.links.new(mix.outputs[0], surface.inputs["Base Color"])
    tree.links.new(wear.outputs[0], nodes["Bump"].inputs["Height"])


for material in (steel, silver, cast, bronze, cab, blue, orange):
    scour(material)
for material in (cab, blue, orange):
    material.node_tree.nodes["Scattered flaked paint"].inputs["Scale"].default_value = 16


def patina(material):
    # Abrasion and dust follow the individual component in model space.
    # Keep oxide in recesses and leave the working edges brighter.
    tree = material.node_tree
    nodes = tree.nodes
    link = tree.links.new
    bsdf = nodes["Principled BSDF"]
    colour = bsdf.inputs["Base Color"]
    grain = nodes.new("ShaderNodeTexNoise")
    grain.name = "Wear islands"
    grain.inputs["Scale"].default_value = 18.5
    grain.inputs["Detail"].default_value = 4.0
    grain.inputs["Roughness"].default_value = 0.73
    link(nodes["Texture Coordinate"].outputs["Object"], grain.inputs[0])
    creases = nodes.new("ShaderNodeMath")
    creases.operation = "SUBTRACT"
    creases.inputs[0].default_value = 1
    link(nodes["Dirt trapped in seams"].outputs["AO"], creases.inputs[1])
    islands = nodes.new("ShaderNodeMath")
    islands.operation = "MULTIPLY_ADD"
    islands.inputs[1].default_value = 0.34
    link(creases.outputs[0], islands.inputs[0])
    link(grain.outputs[0], islands.inputs[2])
    soil = nodes.new("ShaderNodeValToRGB")
    soil.name = "Oxide trapped around fasteners"
    ramp = soil.color_ramp.elements
    ramp[0].position = 0.39
    ramp[0].color = (1, 1, 1, 1)
    ramp[1].position = 0.71
    ramp[1].color = (0.095, 0.075, 0.058, 1)
    ramp.new(0.58).color = (0.87, 0.82, 0.78, 1)
    link(islands.outputs[0], soil.inputs[0])
    dull = nodes.new("ShaderNodeMixRGB")
    dull.blend_type = "MULTIPLY"
    dull.inputs[0].default_value = 0.52 if material == copper else 0.9
    link(colour.links[0].from_socket, dull.inputs[1])
    link(soil.outputs[0], dull.inputs[2])
    link(dull.outputs[0], colour)
    rough = nodes.new("ShaderNodeMapRange")
    rough.name = "Scuffed metal"
    dullness = 0.135 if material == copper else 0.31
    for i, v in enumerate((0.40, 0.72, 0, dullness), 1):
        rough.inputs[i].default_value = v
    link(islands.outputs[0], rough.inputs[0])
    add = nodes.new("ShaderNodeMath")
    add.operation = "ADD"
    link(rough.outputs[0], add.inputs[0])
    link(nodes["Map Range"].outputs[0], add.inputs[1])
    link(add.outputs[0], bsdf.inputs["Roughness"])


for target in (steel, silver, bronze, copper, blue, cab, orange):
    patina(target)


# Angular glints on the narrow roll of the upper lip. This is restricted to
# the bevel material and camera rays so the enclosed parts remain in shadow.
def edge_glint(material, power):
    tree = material.node_tree
    nodes = tree.nodes
    face = nodes.new("ShaderNodeNewGeometry")
    incidence = nodes.new("ShaderNodeVectorMath")
    incidence.operation = "DOT_PRODUCT"
    incidence.inputs[1].default_value = (-0.35, -0.32, 0.88)
    tree.links.new(face.outputs["Normal"], incidence.inputs[0])
    ramp = nodes.new("ShaderNodeValToRGB")
    stops = ramp.color_ramp.elements
    stops[0].position = 0.28
    stops[0].color = (0.014, 0.018, 0.016, 1)
    stops[1].position = 0.975
    stops[1].color = (1, 0.91, 0.84, 1)
    stops.new(0.72).color = (0.22, 0.16, 0.15, 1)
    tree.links.new(incidence.outputs["Value"], ramp.inputs[0])
    contact = nodes.new("ShaderNodeMixRGB")
    contact.blend_type = "MULTIPLY"
    contact.inputs[0].default_value = 1
    tree.links.new(ramp.outputs[0], contact.inputs[1])
    tree.links.new(nodes["Dirt trapped in seams"].outputs[0], contact.inputs[2])
    bsdf = nodes["Principled BSDF"]
    # Scuffs interrupt exposed glints. Rust and occlusion break up the inside edges.
    fade = nodes.new("ShaderNodeMixRGB")
    fade.blend_type = "MULTIPLY"
    fade.inputs[0].default_value = 1
    tree.links.new(contact.outputs[0], fade.inputs[1])
    mask = nodes.get("Oxide trapped around fasteners") or nodes["Dirt trapped in seams"]
    tree.links.new(mask.outputs[0], fade.inputs[2])
    tree.links.new(fade.outputs[0], bsdf.inputs["Emission Color"])
    strength = nodes.new("ShaderNodeMath")
    strength.name = "Edge glint"
    strength.operation = "MULTIPLY"
    strength.inputs[1].default_value = power
    tree.links.new(nodes.new("ShaderNodeLightPath").outputs["Is Camera Ray"], strength.inputs[0])
    tree.links.new(strength.outputs[0], bsdf.inputs["Emission Strength"])


# The lips of the machined and painted panels catch thin specular highlights.
polished = {}
for source in (steel, silver, cast, orange, cab, bronze, blue):
    edge = source.copy()
    edge.name = "Burnished | " + source.name
    nodes = edge.node_tree.nodes
    nodes["Map Range"].inputs[3].default_value = 0.12
    nodes["Map Range"].inputs[4].default_value = 0.26
    nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.57
    nodes["Principled BSDF"].inputs["Coat Weight"].default_value = 0.45
    ramp = nodes["Surface pigment"].color_ramp
    for stop in ramp.elements:
        stop.color = (*(min(1, c * 1.36) for c in stop.color[:3]), 1)
    edge_glint(edge, 0.03 if source == cast else 0.31 if source in (orange, cab) else 0.46)
    polished[source] = edge
for obj in root.children:
    bevel = obj.modifiers.get("Rolled edge")
    if bevel and obj.active_material in polished:
        obj.data.materials.append(polished[obj.active_material])
        bevel.material = 1
        bevel.width *= 0.76 if obj.active_material in (orange, cab) else 0.92
# A broad, low bounce on the front perimeter casting.
data = bpy.data.lights.new("Front fill", "AREA")
data.shape = "DISK"
data.size = 7
data.energy = 260
data.color = (1, 0.79, 0.64)
light = bpy.data.objects.new("Front fill", data)
scene.collection.objects.link(light)
light.location = (-8, -10, 4)
light.rotation_euler = (-light.location).to_track_quat("-Z", "Y").to_euler()
scene.render.use_persistent_data = True
bpy.ops.outliner.orphans_purge(do_recursive=True)
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "source" / "truss.blend"), compress=False)
