# SPDX-License-Identifier: LGPL-3.0-only
"""Shoe emitter dimensions in the model and the approved night projection."""

from math import atan, sin, sqrt

NIGHT_SPAN = 40.15
ELEVATION = atan(16.62 / 22)
# One unit along the vehicle's longitudinal axis projects to this length
# at 45 degrees about Z in the 1536 px study. All other angles use this mesh.
PIXELS_PER_UNIT = 1536 / NIGHT_SPAN / 74 * sqrt((1 + sin(ELEVATION) ** 2) / 2)
LIGHTS = [(start, length / PIXELS_PER_UNIT) for start, length in ((84, 47.51), (399, 104.96), (753, 118.34))]
