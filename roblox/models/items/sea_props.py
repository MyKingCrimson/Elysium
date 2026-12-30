"""Small things people left on the shores of the sea below: lamps, oil, rest, trade.

Purpose: seventeen props in the painted look; tarred ship's timber, green copper, sailcloth, amber oil as the one warm colour; salt, rust and green copper on all of it.
In studs, on z = 0, front = -Y (hanging pieces hang from their ring, which stands at the top). "_Glow" meshes are neon flames, "_Pane" smoked glass.
Dependencies: painted.py. Public API: ITEMS, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import math

import numpy as np
from mathutils import Matrix, Vector

import painted as P
import sculpt as S
from painted import block, facet, low

WORKSHOP = S
S.HEAL = True
# wreck timber and rope wear the islands' own pictures; everything has stood in salt water
TAR, DRIFT, PALE = "Paint#5D554B~r0.82~e0.1~d0.3~k1~s1", "Paint#726A5E~r0.86~e0.1~d0.3~k1~s1", "Paint#7D766A~r0.88~e0.1~d0.3~k1~s1"
TAR_DRY, DRIFT_DRY, PALE_DRY = (w.replace("~s1", "") for w in (TAR, DRIFT, PALE))  # indoors, or never on the ground
HANDLED = "Paint#8A8070~r0.6~e0.4~d0.3~k1"  # where hands and backs have polished it
IRON, WORN = "Paint#34363C~r0.55~m0.4~e0.15~d0.4~o1", "Paint#6A6E76~r0.4~m0.5~e0.4~d0.4~o0.6"
BRONZE = "Paint#6E5236~r0.5~m0.45~e0.3~d0.6~v0.75"
COPPER, GREEN = "Paint#875637~r0.45~m0.45~e0.3~d0.5~v0.55", "Paint#5C5A48~r0.7~e0.15~d0.5~v1.5"
SAIL, SAIL_OLD, SAIL_DARK = "Paint#8A8476~r0.95~e0.08~d0.4~t1", "Paint#766C5C~r0.95~e0.08~d0.4~t1", "Paint#5E4A3B~r0.95~e0.08~d0.4~t1"
RIBBON, WOOL = "Paint#6E3A32~r0.95~e0.1~d0.4~t0.8", "Paint#36495A~r0.98~e0.12~d0.5~t0.8"
ROPE, HIDE, PAPER = "Paint#7A7466~r0.95~e0.08~d0.4~k2", "Paint#523828~r0.75~e0.25~d0.5~t0.6", "Paint#B8AA86~r0.95~e0.12~t0.9"
FISH, FISH_DARK, COAL = "Paint#8F8874~r0.45~e0.25~d0.7~t0.8", "Paint#646A6E~r0.4~e0.25~d0.7~t0.8", "Paint#161416~r0.9~e0.12"
CORK, STONE, WEED = "Paint#8A6440~r0.95~e0.2~d0.4~t0.6", "Paint#565B64~r0.9~e0.15~d0.6~t1~s1", "Paint#2E3A20~r0.6~e0.12~d0.4"
SOOT = "Paint#171310~r0.35~e0.06"  # glass gone black above the flame
PANE, FLAME, EMBER = "Glow#6E3410@Pane", "Glow#FFB850@Glow", "Glow#C8481A@Glow"


def FOOT(co) -> float:  # darker towards the ground, never bleached above
    return max(0.0, (1.0 - co.z) / 1.6)



def ring(z: float, r: float, n: int = 8, spin: float = 0.5) -> list[Vector]:
    return [Vector((r * math.cos(2 * math.pi * (i + spin) / n), r * math.sin(2 * math.pi * (i + spin) / n), z)) for i in range(n)]


def drum(family: str, rings, n: int = 8, at=(0, 0, 0), rot=(0, 0, 0), root=None, spin: float = 0.5) -> list:
    """A turned solid through (height, radius) rings; it has to bulge, never pinch."""
    move = Matrix.Translation(at) @ P.forge_turn(rot)
    return P._piece(P._hull([move @ p for z, r in rings for p in ring(z, r, n, spin)], 3), family, root, along=move.to_3x3() @ Vector((0, 0, 1)))


def beam(family: str, a, b, wide: float, deep: float | None = None, chip: float = 0.03, seed: int = 0, root=None) -> list:
    """A straight timber, bar or rope from a to b."""
    a, b = Vector(a), Vector(b)
    way = b - a
    turn = way.to_track_quat("Z", "X" if abs(way.normalized().y) > 0.9 else "Y").to_euler()
    return block(family, (a + b) / 2, (wide, deep or wide, way.length / 2), tuple(math.degrees(t) for t in turn), chip=chip, seed=seed, root=root)


def cord(family: str, a, b, r: float) -> list:
    """Three-sided rope: the cheapest that still reads round once baked."""
    a, b = Vector(a), Vector(b)
    turn = (b - a).to_track_quat("Z", "Y").to_matrix()
    return P._piece(P._hull([p + turn @ q for p in (a, b) for q in ring(0, r, 3)], 1), family)


def hoop(family: str, z: float, r: float, thick: float, tall: float, n: int = 8, at=(0, 0, 0), rot=(0, 0, 0)) -> list:
    return drum(family, [(z - tall / 2, r + thick), (z + tall / 2, r + thick)], n, at, rot)


# --------------------------------------------------------------------------
# Light
# --------------------------------------------------------------------------
def ship_lantern():
    """The great stern lantern of a ship: six panes under a green copper crown. 3.3 high."""
    parts = [drum(IRON, [(0, 0.5), (0.18, 0.42)], 6), drum(GREEN, [(0.16, 0.3), (0.34, 0.34), (0.62, 0.86)], 6), drum(COPPER, [(0.6, 0.92), (0.78, 0.92)], 6),
             drum(PANE, [(0.78, 0.66), (1.5, 0.745)], 6), drum(SOOT, [(1.48, 0.75), (1.92, 0.81)], 6)]
    parts += [flame((0.6 * math.cos(a), 0.6 * math.sin(a), 0.86), math.degrees(a), 0.12, 0.46) for a in (2 * math.pi * i / 3 for i in range(3))]
    for i in range(6):
        a = 2 * math.pi * (i + 0.5) / 6
        parts.append(beam(GREEN, (0.8 * math.cos(a), 0.8 * math.sin(a), 0.74), (0.95 * math.cos(a), 0.95 * math.sin(a), 1.96), 0.085, chip=0.02))
    parts += [drum(COPPER, [(1.9, 1.12), (2.04, 1.12)], 6), drum(GREEN, [(2.02, 1.04), (2.5, 0.5)], 6), drum(COPPER, [(2.48, 0.42), (2.72, 0.46)], 6), drum(GREEN, [(2.7, 0.52), (3.02, 0.14)], 6)]
    parts += [block(COPPER, (1.0 * math.cos(a), 1.0 * math.sin(a), 2.16), (0.1, 0.1, 0.2), (0, 0, math.degrees(a)), (0.3, 0.3), 0.02) for a in (2 * math.pi * (i + 0.5) / 6 for i in range(6))]
    return parts + loop(COPPER, (0, 0, 3.16), 0.2, 0.05)


def flame(at, turn: float, wide: float, tall: float) -> list:
    """A small flame seen through one pane: a drop, its broad side to `turn` degrees."""
    c, sn = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    points = [Vector((at[0] + d * c - w * wide * sn, at[1] + d * sn + w * wide * c, at[2] + h * tall)) for d, w, h in ((0, -0.95, 0.22), (0, 1, 0.24), (0.12, 0, 0.25), (0.05, -0.5, 0), (0.05, 0.5, 0), (0.07, 0.25, 1), (0, -0.55, 0.55), (0, 0.75, 0.5))]
    return P._piece(P._hull(points, 1), FLAME)


def loop(family: str, at, r: float, thick: float, flat: bool = False, n: int = 6) -> list:
    """A ring of straight links; upright in the XZ plane, or flat."""
    c = Vector(at)
    points = [c + (Vector((r * math.cos(a), r * math.sin(a), 0)) if flat else Vector((r * math.cos(a), 0, r * math.sin(a)))) for a in (2 * math.pi * i / n for i in range(n))]
    return [cord(family, p, q, thick) for p, q in zip(points, points[1:] + points[:1])]


def hanging_lamp():
    """A small oil lamp in a wire basket; its hook is the highest point. 2.1 high."""
    parts = [drum(COPPER, [(0, 0.3), (0.3, 0.46), (0.46, 0.4)], 7), drum(PANE, [(0.46, 0.3), (0.72, 0.38), (0.86, 0.33)], 7), drum(SOOT, [(0.84, 0.345), (1.1, 0.25)], 7), drum(IRON, [(1.08, 0.56), (1.16, 0.54), (1.46, 0.14)], 7)]
    parts += [flame((0.33 * math.cos(a), 0.33 * math.sin(a), 0.5), math.degrees(a), 0.09, 0.3) for a in (-math.pi / 2, math.pi / 2)]
    for i in range(4):
        a = math.pi * (i + 0.5) / 2
        parts += [cord(IRON, (0.42 * math.cos(a), 0.42 * math.sin(a), 0.4), (0.52 * math.cos(a), 0.52 * math.sin(a), 0.8), 0.04), cord(IRON, (0.52 * math.cos(a), 0.52 * math.sin(a), 0.78), (0.44 * math.cos(a), 0.44 * math.sin(a), 1.12), 0.04)]
    return parts + loop(IRON, (0, 0, 1.6), 0.17, 0.045) + [cord(IRON, (0, 0, 1.74), (0, 0, 2.0), 0.05), cord(IRON, (0, 0, 1.98), (0.2, 0, 2.1), 0.05)]


def oil_flask():
    """Lamp oil for one voyage: a squat copper flask with an amber window, hung by its ring. 1.5 high."""
    parts = [drum(COPPER, [(0, 0.34), (0.12, 0.44), (0.62, 0.42), (0.9, 0.2)], 8), drum(HIDE, [(0.26, 0.475), (0.42, 0.47)], 8), drum(GREEN, [(0.88, 0.18), (1.1, 0.16)], 7), drum(CORK, [(1.08, 0.13), (1.22, 0.15)], 6)]
    parts += [block(IRON, (0, -0.42, 0.5), (0.17, 0.06, 0.24), (-3, 0, 0), chip=0.02), block(PANE, (0, -0.46, 0.5), (0.11, 0.06, 0.17), (-3, 0, 0), chip=0.01)]
    return parts + loop(IRON, (0, 0, 1.34), 0.15, 0.04)


HOOKS = [((x, -0.42, z)) for z in (4.05, 2.3) for x in (-2.5, -1.5, -0.5, 0.5, 1.5, 2.5)]  # where the flasks' rings hang


def oil_rack():
    """Twelve hooks under a little roof: who takes a flask brings one back. 6.6 wide, 5.6 high."""
    parts = [block(TAR, (s * 3.05, 0, 2.6), (0.2, 0.24, 2.7), (0, s * 1.5, 0), chip=0.06, seed=3 + s, root=FOOT) for s in (-1, 1)]
    parts += [block(STONE, (s * 3.1, 0, 0.12), (0.55, 0.6, 0.24), chip=0.12, seed=8 + s) for s in (-1, 1)]
    parts += [block(DRIFT, (0, -0.05, z + 0.1), (3.2, 0.12, 0.2), (0, t, 0), chip=0.05, seed=int(z * 9)) for z, t in ((4.1, 0.6), (2.35, -0.8))]
    parts += [block((DRIFT, PALE, DRIFT, TAR)[i], ((-2.55 + 1.7 * i), -0.02, 5.32 + 0.03 * (i % 2)), (0.88, 0.95, 0.07), (16, 0, 1.5 * (-1) ** i), chip=0.05, seed=20 + i) for i in range(4)]
    parts.append(beam(TAR, (-3.3, 0.15, 5.18), (3.3, 0.15, 5.22), 0.14, chip=0.04, seed=6))
    for x, y, z in HOOKS:
        parts += [cord(WORN, (x, -0.14, z + 0.12), (x, y - 0.02, z + 0.02), 0.045), cord(WORN, (x, y, z + 0.02), (x, y - 0.1, z + 0.2), 0.045)]
    return parts


# --------------------------------------------------------------------------
# Stores
# --------------------------------------------------------------------------
def barrel():
    """A tarred cask, belly wide, one hoop slipped. 3.1 high."""
    parts = [drum(TAR, [(0, 0.98), (0.8, 1.2)], 10, root=FOOT), drum(TAR, [(0.8, 1.2), (1.55, 1.27), (2.3, 1.2)], 10), drum(TAR, [(2.3, 1.2), (3.05, 0.98)], 10), drum(DRIFT, [(3.0, 0.84), (3.1, 0.82)], 10)]
    parts += [hoop(IRON, 0.36, 1.08, 0.05, 0.2, 10), hoop(IRON, 1.0, 1.23, 0.05, 0.18, 10), hoop(WORN, 2.02, 1.23, 0.08, 0.18, 10, (0, 0.03, 0.02), (1.2, 0, 0)), hoop(IRON, 2.74, 1.08, 0.05, 0.2, 10)]
    return parts + [drum(CORK, [(0, 0.15), (0.16, 0.12)], 6, (0, -1.24, 1.55), (90, 0, 0))]


def crate():
    """Ship's crate: thick frame, planks between, a rope handle on each side. 2.6 wide."""
    parts = [block(DRIFT, (0, 0, 1.15), (1.12, 1.12, 1.05), chip=0.03, root=FOOT)]
    for s in (-1, 1):
        for t in (-1, 1):
            parts.append(block(TAR, (s * 1.12, t * 1.12, 1.16), (0.2, 0.2, 1.18), chip=0.06, seed=4 + s * 2 + t, root=FOOT))
        for z in (0.2, 2.12):
            parts += [block(TAR, (0, s * 1.16, z), (1.0, 0.13, 0.2), chip=0.05, seed=int(11 + z + s)), block(TAR, (s * 1.16, 0, z), (0.13, 1.0, 0.2), chip=0.05, seed=int(17 + z + s))]
        parts += [cord(ROPE, (s * 1.2, -0.4, 1.5), (s * 1.38, -0.18, 1.18), 0.07), cord(ROPE, (s * 1.38, -0.2, 1.18), (s * 1.38, 0.2, 1.18), 0.07), cord(ROPE, (s * 1.38, 0.18, 1.18), (s * 1.2, 0.4, 1.5), 0.07)]
    parts += [block((DRIFT, PALE, DRIFT)[i], (-0.74 + 0.74 * i, 0.02 * i, 2.36), (0.35, 1.26, 0.09), (0, 0, (1, -1.5, 2.5)[i]), chip=0.05, seed=30 + i) for i in range(3)]
    return parts + [beam(TAR, (-0.85, -1.2, 0.45), (0.85, -1.2, 1.9), 0.17, 0.08, 0.03, 5)]


def sack():
    """A full sack, tied, slumped to one side. 2.2 high."""
    parts = [facet(SAIL, (0, 0, 0.72), (1.05, 0.85, 0.85), 14, 15, (0, 6, 20), 0.75, FOOT, squash=0.22), facet(SAIL, (0.16, 0.02, 1.42), (0.62, 0.55, 0.42), 15, 11, (0, 16, 0), 0.7)]
    return parts + [hoop(ROPE, 0, 0.27, 0.05, 0.14, 7, (0.28, 0, 1.78), (0, 16, 0)), block(SAIL, (0.4, 0, 2.05), (0.2, 0.16, 0.22), (0, 16, 25), (1.9, 1.7), 0.07, 9)]


# --------------------------------------------------------------------------
# The day's work
# --------------------------------------------------------------------------
def net_frame():
    """A net hung to dry over two leaning spars, corks along its hem. 7.6 wide, 6.3 high."""
    parts = []
    for s in (-1, 1):
        parts += [beam(DRIFT, (s * 3.5, -1.2, 0), (s * 3.2, 0.12, 6.1), 0.16, chip=0.05, seed=5 + s, root=FOOT), beam(TAR, (s * 3.45, 1.4, 0), (s * 3.22, -0.1, 5.9), 0.15, chip=0.05, seed=8 + s, root=FOOT), hoop(ROPE, 0, 0.27, 0.05, 0.3, 6, (s * 3.22, 0.0, 5.6))]
    parts.append(beam(TAR, (-3.9, -0.02, 5.62), (3.9, 0.02, 5.78), 0.15, chip=0.05, seed=7))
    rng = np.random.default_rng(4)
    cols, rows = 11, 6
    grid = [[Vector((-2.9 + 5.8 * (i / (cols - 1)) * (1 - 0.03 * j) + 0.1 * j, -0.28 - 0.34 * math.sin(j / rows * 2.4) - 0.1 * math.cos(i * 1.6), 5.62 - 0.8 * j - (0.5 * math.sin(math.pi * i / (cols - 1)) * (j / rows) ** 2) + rng.uniform(-0.05, 0.05))) for i in range(cols)] for j in range(rows + 1)]
    for j in range(rows):  # a diamond mesh: each knot runs down to both neighbours
        for i in range(cols):
            if (i + j) % 2 == 0:
                parts += [cord(ROPE, grid[j][i], grid[j + 1][k], 0.036) for k in (i - 1, i + 1) if 0 <= k < cols]
    for n, (i, j, tall) in enumerate(((2, 2, 1.5), (5, 5, 1.2), (6, 3, 1.9), (8, 4, 1.4), (9, 6, 0.8))):  # weed still hangs in it
        p = grid[j][i]
        for k in range(3):
            x, h = p.x + 0.16 * (k - 1), tall * (1, 0.7, 0.85)[(k + n) % 3]
            parts.append(P._piece(P._hull([Vector((x + a, p.y - 0.07 + b, p.z + 0.08 - c * h)) for a, b, c in ((-0.05, 0, 0), (0.06, 0, 0), (0, 0.04, 0), (-0.09, -0.02, 0.55), (0.08, 0.02, 0.5), (0.05 * (k - 1), 0, 1))], 1), WEED))
    hem = [p for i, p in enumerate(grid[rows]) if (i + rows) % 2 == 0]
    parts += [cord(ROPE, a, b, 0.06) for a, b in zip(hem, hem[1:])]
    return parts + [block(CORK, p, (0.2, 0.2, 0.15), (0, 0, 30 * i), chip=0.05, seed=40 + i) for i, p in enumerate(hem) if i % 2 == 0]


def fish_rack():
    """Split fish drying in two rows, pale and dark. 6.4 wide, 5 high."""
    parts = []
    for s in (-1, 1):
        parts += [beam(DRIFT, (s * 2.8, -1.0, 0), (s * 2.7, 0.5, 5.0), 0.14, chip=0.05, seed=3 + s, root=FOOT), beam(DRIFT, (s * 2.8, 1.0, 0), (s * 2.7, -0.5, 5.0), 0.14, chip=0.05, seed=6 + s, root=FOOT), beam(TAR, (s * 2.92, -0.75, 1.0), (s * 2.92, 0.75, 1.0), 0.09)]
    parts += [beam(PALE, (-3.2, 0.0, 4.62), (3.2, 0, 4.7), 0.11, seed=9), beam(PALE, (-3.1, -0.42, 2.98), (3.1, -0.42, 2.94), 0.1, seed=10)]
    for row, (y, z) in enumerate(((0, 4.5), (-0.42, 2.82))):
        for i in range(6):
            x, turn, tall = -2.2 + 0.88 * i + 0.1 * row, (12, -8, 20, -16, 6, -22)[(i + row) % 6], (1.35, 1.15, 1.42, 1.25, 1.5, 1.1)[(i * 2 + row) % 6]
            if (row, i) == (1, 3):  # one is gone: somebody was hungry
                continue
            c, sn = math.cos(math.radians(turn)), math.sin(math.radians(turn))
            shape = [(0.09, 0, 0.02), (-0.09, 0, 0.02), (0, 0.05, 0), (0.34, 0, -tall * 0.6), (-0.34, 0, -tall * 0.6), (0.3, 0, -tall * 0.4), (-0.3, 0, -tall * 0.4), (0, -0.13, -tall * 0.6), (0, 0.1, -tall * 0.6), (0.13, 0, -tall), (-0.13, 0, -tall), (0, -0.07, -tall * 0.98)]
            tail = [(0.3, 0, 0.26), (-0.3, 0, 0.26), (0, 0.04, 0.02), (0, -0.04, 0.02), (0, 0, -0.1)]
            for points, family in ((shape, (FISH, FISH_DARK)[(i + row) % 2]), (tail, FISH_DARK)):
                parts.append(P._piece(P._hull([Vector((x + a * c - b * sn, y - 0.16 + a * sn + b * c, z - 0.1 + h)) for a, b, h in points], 2), family, low(z - 0.4, z - 2.4)))
    return parts


def stall():
    """The wreckers' stall: a boat's side for a counter, a patched grey sail over a broken yard. 10 wide, 8.4 high."""
    parts = [block((TAR, DRIFT, TAR)[i], (0, -2.05 - 0.13 * i, 0.55 + 0.85 * i), (4.5 + 0.16 * i, 0.12, 0.46), (-7, 0.6 * (-1) ** i, 0), chip=0.07, seed=12 + i, root=FOOT) for i in range(3)]
    parts += [block(TAR, (x, -1.75, 1.4), (0.2, 0.22, 1.45), (-6, 0, 0), chip=0.06, seed=int(20 + x)) for x in (-3.6, 0, 3.6)]
    parts += [block((PALE, DRIFT, PALE)[i], (0, -2.35 + 0.72 * i, 2.98), (4.85, 0.35, 0.1), (0, 0, 0.8 * (-1) ** i), chip=0.06, seed=25 + i) for i in range(3)]
    posts = [((-4.5, -2.2, 0), (-4.75, -3.12, 6.6)), ((4.6, -2.2, 0), (4.75, -3.12, 6.36)), ((-4.4, 2.2, 0), (-4.55, 2.5, 8.1)), ((4.5, 2.2, 0), (4.45, 2.5, 7.95))]
    parts += [beam(DRIFT if i else PALE, a, b, 0.17, chip=0.05, seed=30 + i, root=FOOT) for i, (a, b) in enumerate(posts)]
    # a broken yard carries the front edge: the two halves lashed side by side, the split end sticking out
    parts += [beam(DRIFT, (-5.6, -3.2, 6.72), (2.0, -3.28, 6.5), 0.17, chip=0.03, seed=34), beam(TAR, (0.6, -3.55, 6.42), (6.1, -3.3, 6.66), 0.14, chip=0.03, seed=35), beam(DRIFT, (2.0, -3.28, 6.56), (2.75, -3.2, 6.76), 0.07), beam(DRIFT, (1.9, -3.2, 6.42), (2.45, -3.2, 6.34), 0.05)]
    parts += [hoop(ROPE, 0, 0.36, 0.03, 0.34, 6, (x, -3.42, 6.5), (0, 90, 0)) for x in (0.95, 1.6)] + [hoop(ROPE, 0, 0.26, 0.04, 0.3, 6, (x, -3.24, 6.62 + 0.02 * x), (0, 90, 0)) for x in (-4.7, 4.75)]
    parts.append(beam(TAR, (-5.1, 2.62, 8.16), (5.0, 2.62, 7.98), 0.12, chip=0.03, seed=36))
    # the sail: grey canvas, sagging between the poles, one corner torn away, patched twice, its hem in rags
    cloth, rows = (SAIL, SAIL_OLD, SAIL, SAIL_DARK, SAIL_OLD), []
    for v in (0.0, 0.34, 0.68, 1.0):
        rows.append([Vector((-5.0 + 10.0 * u + 0.2 * math.sin(9 * u + 5 * v), -3.28 + 5.88 * v, 6.86 + 1.4 * v - 0.2 * u - (0.75 + 0.35 * math.sin(math.pi * u)) * math.sin(math.pi * v) - 0.12 * math.cos(i * math.pi) * math.sin(math.pi * v))) for i, u in enumerate(np.linspace(0, 1, 6))])
    thick = Vector((0, 0, 0.09))
    for j in range(3):
        for i in range(5):
            quad = [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]]
            for tri in ((0, 1, 2), (0, 2, 3)):
                if (j, i, tri) == (2, 4, (0, 1, 2)):  # torn off in some storm
                    continue
                parts.append(P._piece(P._hull([quad[k] + h for k in tri for h in (Vector(), thick)], 0.5), cloth[i]))
    for i in range(5):  # rags
        a, b = rows[0][i], rows[0][i + 1]
        lengths = ((0.5, 0.95, 0.3), (0.85, 0.35, 0.7), (0.3, 0.6, 1.1), (0.9, 0.55, 0.25), (0.45, 0.8, 0.5))[i]
        for k in range(3):
            p, q = a.lerp(b, k / 3 + 0.01), a.lerp(b, (k + 1) / 3 - 0.01)
            low_ = p.lerp(q, 0.35 + 0.15 * k) + Vector((0, -0.1, -lengths[k]))
            parts.append(P._piece(P._hull([p + thick, q + thick, p + Vector((0, 0.07, 0)), q + Vector((0, 0.07, 0)), low_, low_.lerp(q, 0.35)], 1), cloth[i]))
    for (i, j, u, v, w, h, turn, family) in ((1, 1, 0.55, 0.3, 0.62, 0.5, 14, SAIL_DARK), (3, 0, 0.35, 0.65, 0.7, 0.45, -9, SAIL)):  # patches lie on the flat of one triangle
        o, e1, e2 = rows[j][i], rows[j][i + 1] - rows[j][i], rows[j + 1][i + 1] - rows[j][i + 1]
        n = e1.cross(e2).normalized()
        x_ = (Matrix.Rotation(math.radians(turn), 3, n) @ e1.normalized())
        y_, c = n.cross(x_), o + e1 * 0.72 + e2 * 0.32 + n * 0.06
        parts.append(P._piece(P._hull([c + x_ * sx * w * 0.8 + y_ * sy * h * 0.8 + n * d for sx in (-1, 1) for sy in (-1, 1) for d in (0, 0.06)], 1), family))
    return parts


def scales():
    """Brass scales with one stone on the heavy side; stands on a table. 2.2 high."""
    parts = [block(TAR_DRY, (0, 0, 0.1), (0.7, 0.36, 0.1), chip=0.04, seed=3), drum(COPPER, [(0.18, 0.2), (0.34, 0.1)], 6), beam(COPPER, (0, 0, 0.3), (0, 0, 2.05), 0.06), beam(COPPER, (-0.98, 0, 1.78), (0.98, 0, 2.02), 0.05, 0.05), facet(COPPER, (0, 0, 2.1), (0.12, 0.12, 0.14), 3, 9)]
    for x, z, drop in ((-0.95, 1.78, 1.08), (0.95, 2.02, 1.08)):
        parts += [cord(IRON, (x, 0, z), (x + 0.33 * math.cos(a), 0.33 * math.sin(a), z - drop), 0.022) for a in (0.5, 2.6, 4.7)]
        parts.append(drum(COPPER, [(z - drop - 0.12, 0.2), (z - drop, 0.42)], 8, (x, 0, 0)))
    return parts + [facet(STONE, (-0.95, 0, 0.82), (0.2, 0.18, 0.18), 7, 9), facet(CORK, (0.9, 0.05, 1.02), (0.12, 0.14, 0.09), 8, 8)]


# --------------------------------------------------------------------------
# The keeper's room
# --------------------------------------------------------------------------
def chart_table():
    """A heavy table with one great chart, weighed down, and three rolled ones in a slot. 6.4 wide, 3.3 high."""
    parts = [block((HANDLED, PALE_DRY, DRIFT_DRY)[i], (0, -1.15 + 1.15 * i, 2.75), (3.1, 0.55, 0.14), (0, 0, 0.5 * (-1) ** i), chip=0.06, seed=5 + i) for i in range(3)]
    parts += [block(TAR_DRY, (sx * 2.6, sy * 1.2, 1.3), (0.22, 0.22, 1.32), (0, 0, 0), chip=0.05, seed=9 + sx * 2 + sy, root=FOOT) for sx in (-1, 1) for sy in (-1, 1)]
    parts += [block(TAR_DRY, (0, sy * 1.2, 2.42), (2.5, 0.12, 0.2), chip=0.04) for sy in (-1, 1)] + [block(TAR_DRY, (0, 0.1, 0.75), (2.7, 1.2, 0.08), chip=0.04, seed=15)]
    parts += [block(PAPER, (-0.25, -0.1, 2.95), (1.95, 1.15, 0.07), (0, 0, 4), chip=0.04, seed=16), drum(PAPER, [(-1.15, 0.13), (1.15, 0.13)], 6, (1.75, 0.05, 3.03), (90, 0, 4))]
    land = "Paint#8E7B55~r0.95~e0.3"
    parts += [facet(land, (x, y, 3.03), (a, b, 0.07), 50 + i, 10, (0, 0, t), 0.6) for i, (x, y, a, b, t) in enumerate(((-1.4, 0.4, 0.5, 0.3, 20), (0.3, -0.3, 0.36, 0.42, 0), (0.95, 0.5, 0.3, 0.2, 40), (-0.7, -0.75, 0.3, 0.18, -10)))]
    parts += [facet(STONE, (-1.95, -1.0, 3.12), (0.2, 0.17, 0.14), 60, 10), drum(COPPER, [(0, 0.2), (0.16, 0.2), (0.24, 0.12)], 8, (1.2, -0.95, 3.0)), beam(COPPER, (0.0, 0.55, 3.08), (0.42, 0.1, 3.08), 0.04), beam(COPPER, (0.0, 0.55, 3.08), (-0.18, 0.05, 3.08), 0.04)]
    return parts + [drum(p, [(-1.0, 0.17), (1.0, 0.17)], 6, (x, 0.1, 1.0), (90, 0, t)) for x, t, p in ((-1.6, 5, PAPER), (-1.15, -4, PAPER), (-0.6, 9, HIDE))]


def lectern():
    """The Halfway Rock's book: open on a sloping desk, one ribbon, one candle lamp. 4.4 high."""
    parts = [block(STONE, (0, 0, 0.14), (0.95, 0.85, 0.18), chip=0.1, seed=4), block(TAR_DRY, (0, 0.05, 1.6), (0.24, 0.24, 1.4), chip=0.05, seed=5, root=low(1.6, 0))]
    parts += [beam(DRIFT_DRY, (s * 0.72, 0.05, 0.3), (s * 0.12, 0.05, 1.3), 0.1, 0.12) for s in (-1, 1)] + [beam(DRIFT_DRY, (s * 0.12, 0.05, 2.2), (s * 0.85, 0.05, 3.05), 0.1, 0.12) for s in (-1, 1)]
    parts += [block(DRIFT_DRY, (0, 0, 3.22), (1.45, 0.95, 0.1), (22, 0, 0), chip=0.06, seed=7), block(HANDLED, (0, -0.93, 2.98), (1.45, 0.1, 0.16), (22, 0, 0), chip=0.03)]
    for s in (-1, 1):  # each half of the book bulges towards the fold
        parts += [block(HIDE, (s * 0.58, 0.02, 3.38), (0.6, 0.76, 0.05), (22, s * -4, 0), chip=0.03), block(PAPER, (s * 0.54, 0.02, 3.5), (0.52, 0.68, 0.1), (22, s * 7, 0), (0.94, 0.95), chip=0.03, seed=9)]
    parts += [block(RIBBON, (0.12, -0.78, 3.27), (0.06, 0.32, 0.04), (30, 0, 6), chip=0.01), block(RIBBON, (0.14, -1.09, 2.86), (0.06, 0.04, 0.26), chip=0.01)]
    return parts + [drum(COPPER, [(0, 0.16), (0.12, 0.2)], 6, (1.18, 0.55, 3.52)), drum(PAPER, [(0.1, 0.09), (0.55, 0.08)], 6, (1.18, 0.55, 3.52)), P._piece(P._hull([Vector((1.18 + x, 0.55 + y, 4.05 + z)) for x, y, z in ((0.06, 0, 0.06), (-0.06, 0, 0.06), (0, 0.06, 0.06), (0, -0.06, 0.06), (0, 0, 0.34), (0, 0, 0))], 1), FLAME)]


def bench():
    """One thick plank from a hull, still curved, on two chocks. 5.6 long, 1.75 high."""
    parts = [block(HANDLED, (s * 1.42, 0, 1.56 + 0.06), (1.44, 0.62, 0.13), (0, s * -4, 0), chip=0.07, seed=4 + s) for s in (-1, 1)]
    parts += [block(TAR, (s * 1.9, 0, 0.75), (0.26, 0.5, 0.78), (0, s * 5, 0), (0.85, 1.0), 0.07, 8 + s, FOOT) for s in (-1, 1)]
    return parts + [block(TAR, (0, 0, 0.7), (1.8, 0.1, 0.14), chip=0.04, seed=3)]


def cot():
    """The keeper's bed: ship's timber, a straw mattress, a blue blanket thrown back. 7 long, 2.9 high."""
    parts = [block(TAR_DRY, (sx * 3.35, sy * 1.42, (1.3, 0.95)[sx > 0]), (0.19, 0.19, (1.42, 1.0)[sx > 0]), chip=0.06, seed=6 + sx * 2 + sy, root=FOOT) for sx in (-1, 1) for sy in (-1, 1)]
    parts += [block(DRIFT_DRY, (0, s * 1.45, 0.95), (3.2, 0.13, 0.28), chip=0.06, seed=11 + s) for s in (-1, 1)] + [block(DRIFT_DRY, (-3.37, 0, 1.55 + 0.55 * i), (0.12, 1.3, 0.24), chip=0.05, seed=14 + i) for i in range(2)] + [block(DRIFT_DRY, (3.37, 0, 1.2), (0.12, 1.3, 0.3), chip=0.05, seed=17)]
    parts += [block(SAIL, (0, 0, 1.36), (3.18, 1.3, 0.27), chip=0.12, seed=19), facet(SAIL, (-2.45, 0.05, 1.8), (0.6, 0.95, 0.27), 21, 13, (0, -8, 3), 0.7, squash=0.2)]
    parts += [block(WOOL, (1.15, 0, 1.66), (2.12, 1.42, 0.13), chip=0.1, seed=22), block(WOOL, (1.3, -1.52, 1.22), (1.9, 0.1, 0.5), (4, 0, 0), (1.0, 1.0), 0.1, 23), block(WOOL, (-0.85, 0.05, 1.86), (0.36, 1.38, 0.13), (0, -8, 3), chip=0.1, seed=24)]
    return parts + [block(SAIL, (-0.5, 0.02, 1.86), (0.09, 1.36, 0.115), (0, -8, 3), chip=0.03), block(HIDE, (2.3, -1.15, 0.2), (0.62, 0.42, 0.22), chip=0.05, seed=26)]


def stove():
    """A round iron stove on three feet: fire behind the grate, a kettle on top, a pipe with a knee. 7.4 high."""
    parts = [drum(IRON, [(0.62, 0.78), (0.95, 1.12), (1.7, 1.18)], 9), drum(IRON, [(1.7, 1.18), (2.4, 0.98), (2.66, 0.86)], 9), drum(WORN, [(2.64, 1.06), (2.8, 1.06)], 9), drum(WORN, [(1.62, 1.24), (1.8, 1.24)], 9)]
    parts += [block(IRON, (0.86 * math.cos(a), 0.86 * math.sin(a), 0.4), (0.15, 0.12, 0.46), (0, 0, math.degrees(a)), (1.25, 1.1), 0.04) for a in (math.radians(d) for d in (90, 210, 330))]
    parts += [block(WORN, (0, -1.16, 1.24), (0.56, 0.1, 0.44), (-4, 0, 0), chip=0.05, seed=5), block(EMBER, (0, -1.24, 1.24), (0.42, 0.08, 0.3), (-4, 0, 0), chip=0.03)] + [block(IRON, (x, -1.35, 1.24), (0.045, 0.05, 0.36), (-4, 0, 0), chip=0.01) for x in (-0.27, -0.09, 0.09, 0.27)]
    parts += [block(IRON, (0, -1.32, 0.68), (0.72, 0.34, 0.06), chip=0.03), drum(COPPER, [(0, 0.15), (0.12, 0.13)], 6, (0.62, -1.18, 1.24), (90, 0, 0))]
    parts += [drum(IRON, [(2.78, 0.3), (5.9, 0.28)], 7, (0.2, 0.42, 0)), hoop(WORN, 3.2, 0.3, 0.06, 0.16, 7, (0.2, 0.42, 0)), hoop(WORN, 5.7, 0.28, 0.06, 0.16, 7, (0.2, 0.42, 0)), beam(IRON, (0.2, 0.3, 5.95), (0.2, 1.9, 7.1), 0.25, 0.25, 0.05)]
    k = (-0.42, -0.3, 2.8)
    return parts + [drum(COPPER, [(0, 0.36), (0.12, 0.42), (0.36, 0.38), (0.5, 0.2)], 8, k), beam(COPPER, (k[0] - 0.32, k[1], 3.0), (k[0] - 0.66, k[1], 3.28), 0.07), cord(IRON, (k[0] - 0.3, k[1], 3.2), (k[0] - 0.12, k[1], 3.6), 0.04), cord(IRON, (k[0] - 0.14, k[1], 3.6), (k[0] + 0.2, k[1], 3.6), 0.04), cord(IRON, (k[0] + 0.18, k[1], 3.6), (k[0] + 0.32, k[1], 3.2), 0.04)]


# --------------------------------------------------------------------------
# For everyone on the shore
# --------------------------------------------------------------------------
def bell_frame():
    """A ship's bell under a crooked yoke; its rope ends within reach. 7.4 high."""
    parts = [beam(TAR, (s * 1.9, 0, 0), (s * 1.5, 0, 6.6), 0.26, 0.28, 0.07, 5 + s, FOOT) for s in (-1, 1)] + [beam(DRIFT, (s * 1.8, sy * 1.3, 0), (s * 1.66, 0, 2.9), 0.15, chip=0.05, seed=9 + s + sy, root=FOOT) for s in (-1, 1) for sy in (-1, 1)]
    parts += [block(DRIFT, (0, 0, 6.72), (2.35, 0.34, 0.3), (0, 2.5, 0), (0.92, 0.9), 0.08, 13), block(PALE, (0, 0, 7.08), (2.6, 0.62, 0.08), (0, 2.5, 0), chip=0.05, seed=14)]
    parts += [drum(BRONZE, [(6.42, 0.18), (6.1, 0.42)], 9), drum(BRONZE, [(6.12, 0.44), (5.5, 0.62), (5.0, 0.72)], 9), drum(BRONZE, [(5.02, 0.76), (4.62, 1.0)], 9), drum(GREEN, [(4.66, 1.0), (4.48, 1.04)], 9), hoop(GREEN, 5.72, 0.6, 0.03, 0.12, 9)]
    parts += [cord(IRON, (0, 0, 4.7), (0, 0, 4.25), 0.07), facet(IRON, (0, 0, 4.2), (0.2, 0.2, 0.22), 3, 10), cord(ROPE, (0, 0, 4.1), (0.05, -0.1, 2.75), 0.055), facet(ROPE, (0.05, -0.1, 2.62), (0.13, 0.13, 0.24), 5, 10)]
    return parts


TAGS = [(x, z) for z in (4.62, 3.72, 2.82) for x in (-2.0, -1.2, -0.4, 0.4, 1.2, 2.0)]
OUT = {(0, 1), (0, 4), (1, 0), (1, 3), (2, 2)}  # hooks whose tag is still at sea


def overdue_board():
    """One tag for every ship that went out; the empty hooks are the ones still waited for. 5.8 wide, 6.8 high."""
    parts = [block(TAR, (s * 2.75, 0.1, 3.1), (0.22, 0.22, 3.2), (0, s * 0.8, 0), chip=0.06, seed=4 + s, root=FOOT) for s in (-1, 1)]
    parts += [block((DRIFT, PALE, DRIFT, DRIFT)[i], (0, 0, 2.2 + 0.96 * i), (2.62, 0.12, 0.46), (0, 0.5 * (-1) ** i, 0), chip=0.06, seed=8 + i) for i in range(4)]
    parts += [block((TAR, DRIFT, TAR)[i], (-1.9 + 1.9 * i, -0.12, 6.32 + 0.04 * (i % 2)), (1.0, 0.85, 0.08), (14, 0, 1.5 * (-1) ** i), chip=0.06, seed=15 + i) for i in range(3)]
    for i, (x, z) in enumerate(TAGS):
        parts.append(cord(WORN, (x, -0.1, z + 0.1), (x, -0.34, z + 0.16), 0.04))
        if (i // 6, i % 6) not in OUT:
            parts.append(block((RIBBON, PALE, WOOL, PALE, HIDE)[i % 5], (x, -0.27, z - 0.2), (0.23, 0.055, 0.32), (0, (5, -7, 3, -4)[i % 4], 0), (0.72, 1), 0.03, 30 + i))
    return parts


def fire_basket():
    """Iron basket on three legs, driftwood and coals; flames come from the game. 3.7 high."""
    parts = [beam(IRON, (1.05 * math.cos(a), 1.05 * math.sin(a), 0), (0.55 * math.cos(a), 0.55 * math.sin(a), 2.2), 0.1, chip=0.02) for a in (math.radians(d) for d in (30, 150, 270))]
    parts += [drum(IRON, [(1.9, 0.62), (2.1, 0.74)], 9), hoop(WORN, 1.2, 0.72, 0.05, 0.1, 6), drum(EMBER, [(2.08, 0.66), (2.45, 0.8)], 8)]
    for i in range(9):
        a = 2 * math.pi * i / 9
        parts.append(beam(IRON, (0.74 * math.cos(a), 0.74 * math.sin(a), 2.0), (1.12 * math.cos(a), 1.12 * math.sin(a), 3.1), 0.06, chip=0.01))
    pts = [Vector((1.06 * math.cos(2 * math.pi * i / 9), 1.06 * math.sin(2 * math.pi * i / 9), 2.92)) for i in range(9)]
    parts += [beam(WORN, a, b, 0.05, 0.09, 0.01) for a, b in zip(pts, pts[1:] + pts[:1])]
    parts += [facet(COAL, (0.45 * math.cos(i * 2.4) * (i % 3) / 1.4, 0.45 * math.sin(i * 2.4) * (i % 3) / 1.4, 2.56 + 0.05 * (i % 2)), (0.33, 0.3, 0.22), 70 + i, 9, (0, 0, 40 * i)) for i in range(7)]
    return parts + [beam(DRIFT, (-0.6, -0.3, 2.5), (0.5, 0.25, 3.7), 0.13, chip=0.05, seed=3), beam(TAR, (0.65, -0.15, 2.5), (-0.35, 0.35, 3.45), 0.12, chip=0.05, seed=4)]


ITEMS = {"ShipLantern": ship_lantern, "OilFlask": oil_flask, "OilRack": oil_rack, "Lectern": lectern, "IronStove": stove, "KeeperCot": cot, "SeaBarrel": barrel, "SeaCrate": crate,
         "HangingLamp": hanging_lamp, "SeaSack": sack, "NetFrame": net_frame, "FishRack": fish_rack, "WreckStall": stall, "BrassScales": scales, "ChartTable": chart_table, "HullBench": bench, "BellFrame": bell_frame, "OverdueBoard": overdue_board, "ShoreFire": fire_basket}
MAP_SIZE = {name: 512 for name in ITEMS} | {"OilFlask": 256, "HangingLamp": 256, "BrassScales": 256, "SeaSack": 256, "WreckStall": 1024}
for _name in ITEMS:
    S.CAGE_OF[_name] = 0.02
