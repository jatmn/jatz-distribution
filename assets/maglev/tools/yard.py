# SPDX-License-Identifier: LGPL-3.0-only
"""UV registration of the approved road material. All coordinates are on the steel."""

# Coordinates are in pixels on the 1536 × 1024 night painting. Each row traces
# a panel seam, starting at the given longitudinal grid index. The fork is at
# (0,0). Only the unobstructed stretch ahead of the truck supplies texture.
CORNERS = {
    -2: (-3, [(52, 617), (147, 559), (242, 503), (341, 445), (440, 390), (537, 332), (636, 274), (734, 218)]),
    -1: (
        -4,
        [
            (36, 725),
            (138, 667),
            (235, 609),
            (333, 552),
            (431, 493),
            (540, 431),
            (634, 375),
            (732, 316),
            (833, 257),
        ],
    ),
    0: (
        -5,
        [
            (24, 850),
            (125, 787),
            (225, 725),
            (328, 666),
            (424, 611),
            (524, 552),
            (626, 491),
            (725, 433),
            (825, 373),
        ],
    ),
    1: (
        -5,
        [
            (110, 911),
            (213, 847),
            (321, 786),
            (420, 722),
            (522, 662),
            (622, 610),
            (722, 550),
            (819, 486),
            (915, 428),
        ],
    ),
    2: (0, [(719, 678), (813, 617)]),
    3: (0, [(812, 740), (907, 680)]),
    4: (0, [(907, 803), (1004, 747)]),
    5: (0, [(1004, 867), (1102, 810)]),
    6: (0, [(1100, 934), (1198, 876)]),
    7: (0, [(1197, 996), (1291, 941)]),
}


def joint(i, j):
    offset, row = CORNERS[i]
    return row[j - offset]


# Edges are shared by the two adjacent plates. Choose the sample by the seam,
# never by the plate, so a bolt or patch crossing a seam is still one piece.
# Leave out perimeter paint, shadows cast by the cab and lit floor under the shoes.
def edge(i, j, across, sign):
    i, j = (i + 2) % 8 - 2, (j + 5) % 8 - 5
    if across:
        candidates = {-2: (-2, 2), -1: (-3, 2), 0: (-4, 2)}
        lookup = [
            (-1, -3),
            (-2, -1),
            (-1, 1),
            (0, -1),
            (-2, 0),
            (-1, -3),
            (-1, -1),
            (-2, 1),
            (0, -4),
            (-2, -1),
        ]
    else:
        candidates = {-1: (-3, 2), 0: (-4, 1), 1: (0, 0), 2: (0, 0), 3: (0, 0), 4: (0, 0), 5: (0, 0)}
        lookup = [(0, -4), (0, -3), (-1, 1), (0, -5), (-1, 0), (0, -4), (0, -3), (0, -5), (0, -2), (-1, -3)]
    # The two sides of the single-width branch have their own little
    # backing straps. Stay just inside the stripe on the exposed bank.
    margin = (
        (1 <= i <= 5 and ((j == 0 and sign < 0) or (j == 1 and sign > 0)))
        if across
        else ((i == -2 and sign < 0 and -3 <= j <= 2) or (i == 1 and sign > 0 and -4 <= j <= -1))
    )
    if not margin and (i not in candidates or not candidates[i][0] <= j <= candidates[i][1]):
        i, j = lookup[(i * 23 + j * 47 + i * j * 9) % len(lookup)]
    a, b = joint(i, j), joint(i + int(across), j + int(not across))

    # UVs on the opposite corner follow the measured spacing at that joint.
    def opposite(x, y, at):
        ii = x - sign * int(not across)
        jj = y - sign * int(across)
        first, row = CORNERS.get(ii, (0, ()))
        if first <= jj < first + len(row):
            return joint(ii, jj)
        du, dv = (100, -60) if across else (96, 64)
        return at[0] - sign * du, at[1] - sign * dv

    c, d = opposite(i, j, a), opposite(i + int(across), j + int(not across), b)
    if margin:
        # Stop before the separate perimeter paint. The two shoulders at
        # this sample become the inside of a wider road in other layouts.
        def inside(p, q):
            return tuple(x + (y - x) * 0.045 for x, y in zip(p, q))

        a, b = inside(a, c), inside(b, d)
    return a, b, c, d


def rail(section):
    # Measured along the sloping outer kerb. Each fragment ends in black paint.
    x, end = [(34, 132), (165, 263), (264, 358), (397, 488), (528, 625), (625, 724), (757, 855), (916, 1010)][
        section % 8
    ]

    def uv(t, width):
        return (x + t + width * 0.85, 635.4 - 0.584 * x - 0.584 * t + width * 0.52)

    return [uv(0, -6), uv(end - x, -6), uv(end - x, 6), uv(0, 6)]
