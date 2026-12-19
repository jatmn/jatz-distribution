# SPDX-License-Identifier: LGPL-3.0-only
"""Common solid modelling primitives for the maglev fleet and its studio scene."""

from math import cos, sin, tau, radians

import bmesh
import bpy
from mathutils import Vector


# Design dimensions taken across the track and along its centreline in the
# approved three-quarter view. Local +Y points through the radiator.
def xyz(x, y, z):
    return Vector((-x / 68, (558 - y) / 74, z / 84))


def part(name, points, faces, material, radius=0):
    mesh = bpy.data.meshes.new(name)
    origin = sum(points, Vector()) / len(points)
    mesh.from_pydata([p - origin for p in points], [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = origin
    obj.parent = bpy.data.objects["Freighter | rotate this assembly"]
    mesh.materials.append(material)
    if radius:
        bevel = obj.modifiers.new("Rolled edge", "BEVEL")
        bevel.width = radius / 74
        bevel.segments = 3
        bevel.harden_normals = True
        bevel.limit_method = "ANGLE"
        bevel.angle_limit = radians(22)
        normals = obj.modifiers.new("Machined faces", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
    return obj


def loft(name, rings, mat, radius):
    n = len(rings[0])
    last = len(rings) - 1
    faces = [tuple(range(n)), tuple(range(n * last, n * (last + 1)))]
    for i in range(last):
        for j in range(n):
            a, b = i * n + j, i * n + (j + 1) % n
            faces.append((a, b, b + n, a + n))
    return part(name, [v for ring in rings for v in ring], faces, mat, radius)


def block(name, mat, x, y, z, width, length, h, radius=1.5, clip=0, rake=0, taper=0):
    rings = []
    for upper in (0, 1):
        w, d = width * 0.5 - taper * upper, length * 0.5
        q = clip
        outline = [(-w, -d), (w, -d), (w, d), (-w, d)]
        if q:
            outline = [
                (-w + q, -d),
                (w - q, -d),
                (w, -d + q),
                (w, d - q),
                (w - q, d),
                (-w + q, d),
                (-w, d - q),
                (-w, -d + q),
            ]
        rings.append([xyz(x + u, y + v + upper * rake, z + upper * h) for u, v in outline])
    return loft(name, rings, mat, radius)


def profile(name, mat, x, thickness, outline, radius=2):
    return loft(name, [[xyz(x + i * thickness / 2, y, z) for y, z in outline] for i in (-1, 1)], mat, radius)


def basis(a, b):
    axis = (b - a).normalized()
    perp = Vector((0, 0, 1)) if abs(axis.z) < 0.98 else Vector((1, 0, 0))
    u = axis.cross(perp).normalized()
    return u, u.cross(axis)


def strut(name, mat, start, end, width, depth, radius=2):
    a, b = xyz(*start), xyz(*end)
    u, v = basis(a, b)
    return loft(
        name,
        [
            [
                p + u * (i * width / 148) + v * (j * depth / 148)
                for i, j in ((1, 1), (-1, 1), (-1, -1), (1, -1))
            ]
            for p in (a, b)
        ],
        mat,
        radius,
    )


def cylinder(name, mat, p, q, radius, bevel=1, count=24):
    a, b = xyz(*p), xyz(*q)
    u, v = basis(a, b)
    angles = [i * tau / count for i in range(count)]
    obj = loft(
        name,
        [[vtx + (cos(t) * u + sin(t) * v) * (radius / 74) for t in angles] for vtx in (a, b)],
        mat,
        bevel,
    )
    for f in obj.data.polygons[2:]:
        f.use_smooth = count > 10
    return obj


def bolt(x, y, z, radius=4, axis=2, sign=1, mat=None):
    def point(distance):
        coords = [x, y, z]
        coords[axis] += sign * distance
        return coords

    cylinder(
        "Recessed washer",
        bpy.data.materials["BASE | deep recess"],
        point(-1),
        point(0.8),
        radius * 1.25,
        0.35,
        16,
    )
    cylinder(
        "Bolt", mat or bpy.data.materials["BASE | worn steel edges"], point(0.7), point(3.8), radius, 0.6, 12
    )


def tubing(name, mat, coords, radius):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius / 74
    curve.bevel_resolution = 3
    spline = curve.splines.new("POLY")
    spline.points.add(len(coords) - 1)
    for p, co in zip(spline.points, coords):
        p.co = (*xyz(*co), 1)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = bpy.data.objects["Freighter | rotate this assembly"]
    curve.materials.append(mat)


def casing(name, mat, sections, radius):
    """Continuous skin around a through opening. Each station describes the
    outline or bore seen from the side, in the same order around its perimeter.
    """
    count = len(sections[0])
    faces = []
    for i in range(len(sections)):
        a = count * i
        b = count * ((i + 1) % len(sections))
        for j in range(count):
            k = (j + 1) % count
            faces.append((a + j, a + k, b + k, b + j))
    return part(name, [p for section in sections for p in section], faces, mat, radius)


def clipped(a, b, bottom, top, low, high):
    return [
        (a + low, bottom),
        (b - low, bottom),
        (b, bottom + low),
        (b, top - high),
        (b - high, top),
        (a + high, top),
        (a, top - high),
        (a, bottom + low),
    ]
