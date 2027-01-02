"""The rest of the smithy and the mine in the bold painted look: benches, trough, stall, cart, props, lights, loot bag.

Purpose: stands exactly where the older models of workplaces.py stand (same footprint, table height, lamp and water spots), in big hewn pieces.
In studs, on z = 0, front = -Y (lantern and torch round their light). "_Glow" meshes are neon, "LootBag" is pale for the game's own colour.
Dependencies: painted.py, mining.py (furnace, anvil, crucible), sea_props.py (turned pieces, beams, hoops). Public API: ITEMS, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import math

import numpy as np
from mathutils import Vector

import mining as M
import painted as P
import sculpt as S
from painted import block, facet, low
from sea_props import beam, cord, drum, hoop, ring

WORKSHOP = S
S.HEAL = True
OAK, OAK_DARK, OAK_PALE = "Paint#7E5A3C~r0.85~e0.35~d0.6~g", "Paint#54402F~r0.85~e0.35~d0.6~g", "Paint#A58560~r0.85~e0.35~d0.6~g"
BARE = "Paint#BE9C70~r0.8~e0.4~d0.4"  # fresh cut ends
IRON, WORN = "Paint#3B3D46~r0.45~m0.5~e0.45~d0.6~o0.25", "Paint#8B909C~r0.32~m0.55~e0.6~d0.5"
BRASS = "Paint#A67C3E~r0.36~m0.5~e0.6~d0.6"
HIDE, HIDE_PALE = "Paint#6E4632~r0.8~e0.35~d0.6~t0.4", "Paint#97704E~r0.8~e0.35~d0.6~t0.4"
LINEN, SACK, MOSS, MOSS_DARK = "Paint#C6BBA2~r0.95~e0.25~d0.5~t0.5", "Paint#8C7758~r0.95~e0.25~d0.6~t0.8", "Paint#5F7560~r0.95~e0.25~d0.5~t0.5", "Paint#465848~r0.95~e0.25~d0.5~t0.5"
CLAY, PITCH = "Paint#9A6248~r0.85~e0.4~d0.7~t0.5", "Paint#1F1B1C~r0.7~e0.25~d0.4"
COPPER = "Paint#B4683F~r0.42~m0.35~e0.6~d0.7~h0.5"
FOOT = low(1.0, -0.7)


def rivet(at, rot=(90, 0, 0), r: float = 0.09, family: str = WORN) -> list:
    return block(family, at, (r, r, r * 0.45), rot, (0.5, 0.5), 0.01)


def coil(family: str, r: float, thick: float, tall: float, n: int = 9, at=(0, 0, 0), rot=(0, 0, 0)) -> list:
    """An open ring, square in section."""
    import bmesh
    from mathutils import Matrix
    move, bm = Matrix.Translation(at) @ P.forge_turn(rot), bmesh.new()
    rows = [[bm.verts.new(move @ Vector((q * math.cos(2 * math.pi * i / n), q * math.sin(2 * math.pi * i / n), z))) for q, z in ((r, -tall / 2), (r + thick, -tall / 2), (r + thick, tall / 2), (r, tall / 2))] for i in range(n)]
    for a, b in zip(rows, rows[1:] + rows[:1]):
        for j in range(4):
            bm.faces.new((a[j], b[j], b[(j + 1) % 4], a[(j + 1) % 4]))
    bmesh.ops.triangulate(bm, faces=bm.faces)
    return P._piece(bm, family)


def splayed(x: float, y: float, top: float, thick: float, out: float, seed: int) -> list:
    """Four heavy legs that stand wider than they start."""
    return [beam(OAK_DARK, (sx * (x + out), sy * (y + out * 0.6), -0.05), (sx * x, sy * y, top), thick, chip=0.07, seed=seed + 3 * sx + sy, root=FOOT) for sx in (-1, 1) for sy in (-1, 1)]


def quench_trough():
    """Half a tree trunk, hollowed with the adze, on two saddles; tongs lie across it. The water is the game's, at z = 1.2."""
    parts = []
    for s in (-1, 1):  # the walls: thick below, thin at the rim, as an adze leaves them
        for i, (a, b) in enumerate(((-2.0, -0.62), (-0.64, 0.7), (0.68, 2.0))):
            points = [Vector((s * (x + 0.03 * ((i + k) % 2)), y, z)) for y in (a, b) for k, (x, z) in enumerate(((0.62, 0.3), (0.98, 0.62), (1.1, 1.42 + 0.06 * i), (0.82, 1.46 + 0.06 * i), (0.74, 0.5)))]
            parts.append(P._piece(P._hull(points, 3), OAK, low(0.9, -0.1)))
        parts.append(block(OAK_DARK, (0, s * 1.86, 0.86), (0.98, 0.16, 0.6), chip=0.05, seed=5 + s, root=low(0.9, -0.1)))
        parts.append(block(BARE, (0, s * 2.0, 0.92), (0.72, 0.05, 0.42), taper=(0.9, 0.6), chip=0.03))
        parts.append(block(OAK_DARK, (0, s * 1.15, 0.1), (1.18, 0.24, 0.24), taper=(0.86, 0.9), chip=0.05, seed=12 + s, root=FOOT))
        for y in (-1.15, 1.15):  # two iron straps, thick as a thumb
            parts += [beam(IRON, (s * 0.64, y, 0.3), (s * 1.06, y, 0.64), 0.07, 0.16, 0.02), beam(IRON, (s * 1.04, y, 0.6), (s * 1.17, y, 1.5), 0.07, 0.16, 0.02), rivet((s * 1.19, y, 1.1), (0, 90 * s, 0))]
    parts.append(block(PITCH, (0, 0, 0.42), (0.8, 1.8, 0.16), chip=0.02))
    # tongs across the rim, and the haft of something left to cool
    parts += [beam(WORN, (-1.35, -0.55, 1.62), (1.0, -0.2, 1.66), 0.055, chip=0.01), beam(WORN, (-1.35, -0.2, 1.62), (1.0, -0.52, 1.7), 0.055, chip=0.01), beam(IRON, (0.98, -0.2, 1.66), (1.42, -0.36, 1.62), 0.07, chip=0.01), beam(IRON, (0.98, -0.52, 1.7), (1.42, -0.42, 1.64), 0.07, chip=0.01),
              beam(HIDE, (0.5, 0.75, 1.2), (0.78, 1.0, 2.0), 0.085, chip=0.02), block(BRASS, (0.8, 1.02, 2.06), (0.13, 0.13, 0.1), (16, 18, 0), chip=0.03)]
    return parts


def workbench():
    """A slab of one great oak on splayed legs: hide over the edge, a bolt of cloth, coil, shears, mallet, and a screw vice. Top at 3.25."""
    parts = [block(OAK, (-1.36, 0, 3.05), (1.33, 1.42, 0.2), chip=0.12, seed=3), block(OAK_PALE, (0.03, 0.02, 3.03), (0.045, 1.3, 0.16)), block(OAK, (1.37, 0, 3.05), (1.3, 1.36, 0.2), chip=0.12, seed=8)]
    parts += [block(OAK_DARK, (x, 0, 2.72), (0.2, 1.15, 0.16), chip=0.04, seed=20 + i) for i, x in enumerate((-2.0, 2.0))]
    parts += splayed(2.0, 0.95, 2.7, 0.25, 0.3, 30) + [beam(OAK_DARK, (-2.15, s * 1.05, 0.95), (2.15, s * 1.05, 0.95), 0.13, 0.17, 0.04, 40 + s) for s in (-1, 1)]
    parts += [block(OAK, (0.1, 0, 1.16), (2.0, 0.98, 0.08), chip=0.04, seed=44)]
    # below: a box of offcuts and two rolled hides
    parts += [block(OAK_DARK, (1.05, -0.1, 1.68), (0.75, 0.7, 0.44), (0, 0, 6), chip=0.05, seed=46), block(PITCH, (1.05, -0.1, 2.1), (0.62, 0.57, 0.03), (0, 0, 6), chip=0.01), facet(HIDE_PALE, (0.8, -0.2, 2.13), (0.34, 0.3, 0.2), 6, 9), facet(LINEN, (1.35, 0.1, 2.12), (0.3, 0.36, 0.18), 7, 9)]
    parts += [drum(f, [(-0.8, 0.29), (0.8, 0.29)], 7, (-0.85, y, z), (90, 0, 4)) for f, y, z in ((HIDE, 0.05, 1.53), (HIDE_PALE, -0.05, 2.02))]
    # the hide hangs over the front edge, stiff, with a leg left on it
    parts += [block(HIDE_PALE, (-1.25, -0.72, 3.27), (0.95, 0.72, 0.035), (0, 0, -4), chip=0.03), P._piece(P._hull([Vector(p) for p in ((-2.2, -1.44, 3.3), (-0.3, -1.5, 3.3), (-0.55, -1.56, 2.35), (-1.05, -1.6, 1.75), (-1.5, -1.58, 2.2), (-2.05, -1.54, 2.15), (-2.2, -1.36, 3.24), (-0.3, -1.42, 3.24), (-1.05, -1.52, 1.78))], 3), HIDE_PALE, lambda co: max(0, (2.6 - co.z) / 1.4))]
    parts += [drum(LINEN, [(-1.0, 0.36), (0, 0.42), (1.0, 0.36)], 9, (-1.35, 0.72, 3.62), (0, 90, 3)), drum(BARE, [(-1.12, 0.12), (1.12, 0.12)], 6, (-1.35, 0.72, 3.62), (0, 90, 3))]
    parts += [coil(HIDE, 0.24, 0.24, 0.17, 10, (0.55, 0.62, 3.33)), coil(HIDE_PALE, 0.18, 0.2, 0.15, 9, (0.58, 0.6, 3.48)), block(HIDE, (1.0, 0.25, 3.28), (0.5, 0.1, 0.03), (0, 0, -34), chip=0.02)]
    for s in (-1, 1):  # shears as long as a forearm
        parts += [beam(WORN, (1.55 + s * 0.05, -0.5, 3.33), (1.85 - s * 0.16, -1.18, 3.31), 0.07, 0.03, 0.01), beam(IRON, (1.55 + s * 0.05, -0.5, 3.33), (1.3 + s * 0.24, 0.02, 3.33), 0.055, chip=0.01)]
    parts += [beam(OAK_PALE, (0.42, -0.75, 3.42), (1.28, -0.22, 3.36), 0.07, chip=0.02), block(OAK_DARK, (0.32, -0.82, 3.52), (0.2, 0.36, 0.24), (0, 0, 32), chip=0.07, seed=60)]
    # the leg vice, big enough to hold a shield
    parts += [block(OAK_DARK, (2.3, -1.72, 1.95), (0.3, 0.16, 1.42), (2, 0, 0), (1.15, 1.0), 0.06, 62, FOOT), drum(OAK_PALE, [(-0.55, 0.14), (0.5, 0.14)], 7, (2.3, -1.9, 2.55), (90, 0, 0)), drum(IRON, [(-0.1, 0.24), (0.1, 0.24)], 7, (2.3, -2.16, 2.55), (90, 0, 0)), beam(WORN, (1.75, -2.42, 2.38), (2.85, -2.42, 2.72), 0.055, chip=0.01)]
    return parts


def jeweller_bench():
    """The jeweller's: a bay cut out for the sitter, drawers with brass pulls, a great lens on an arm, stones in a tray, scales. Lamp light at (-1.8, 0.6, 3.95)."""
    parts = [block(OAK, (0, 0.42, 3.03), (2.52, 0.88, 0.17), chip=0.08, seed=3)] + [block(OAK, (s * 1.72, -0.86, 3.03), (0.8, 0.5, 0.17), chip=0.08, seed=5 + s) for s in (-1, 1)]
    parts += [P._piece(P._hull([Vector((s * x, y, z)) for x, y in ((0.94, -0.42), (0.3, -0.42), (0.94, -1.0)) for z in (2.87, 3.19)], 3), OAK) for s in (-1, 1)]  # the bay is rounded
    parts += [block(HIDE, (0, 0.05, 3.215), (0.85, 0.42, 0.03), chip=0.03)]
    parts += [block(OAK_DARK, (1.7, 0.02, 1.62), (0.72, 1.05, 1.26), chip=0.06, seed=12, root=FOOT)] + [block(OAK, (1.7, -1.05, z), (0.6, 0.07, h), chip=0.03, seed=14 + i) for i, (z, h) in enumerate(((2.46, 0.24), (1.84, 0.3), (1.08, 0.38)))]
    parts += [block(BRASS, (1.7, -1.17, z), (0.15, 0.09, 0.09), chip=0.03) for z in (2.46, 1.84, 1.08)] + [block(OAK_DARK, (1.7, 0.02, 0.18), (0.82, 1.14, 0.22), chip=0.06, seed=18, root=FOOT)]
    parts += [beam(OAK_DARK, (-2.3, sy * 1.0, -0.05), (-2.05, sy * 0.85, 2.9), 0.21, chip=0.06, seed=20 + sy, root=FOOT) for sy in (-1, 1)] + [beam(OAK_DARK, (-2.2, -0.9, 0.9), (-2.2, 0.9, 0.9), 0.12, 0.15, 0.03), beam(OAK_DARK, (-2.2, 0.75, 0.9), (1.2, 0.75, 0.9), 0.12, 0.15, 0.03), block(OAK_DARK, (-0.5, 0.95, 2.62), (1.7, 0.1, 0.24), chip=0.03)]
    # the bench pin, sawn to a notch, and a ring half made on its stake
    parts += [block(OAK_PALE, (s * 0.17, -0.72, 3.1), (0.12, 0.36, 0.08), (0, 0, s * 8), chip=0.02) for s in (-1, 1)]
    parts += [drum(OAK_DARK, [(3.19, 0.3), (3.5, 0.24)], 7, (0.62, 0.72, 0)), drum(WORN, [(0, 0.12), (0.75, 0.03)], 6, (0.62, 0.72, 3.48)), hoop(BRASS, 3.72, 0.1, 0.05, 0.08, 7, (0.62, 0.72, 0))]
    # lens on its jointed arm: the outline that tells this bench from the others
    parts += [drum(BRASS, [(3.2, 0.26), (3.34, 0.2)], 7, (-0.75, 0.85, 0)), beam(BRASS, (-0.75, 0.85, 3.3), (-0.82, 0.9, 4.5), 0.055, chip=0.01), beam(BRASS, (-0.82, 0.9, 4.46), (-0.2, 0.05, 4.62), 0.05, chip=0.01), facet(BRASS, (-0.82, 0.9, 4.48), (0.12, 0.12, 0.12), 3, 9),
              coil(BRASS, 0.4, 0.1, 0.14, 11, (-0.05, -0.2, 4.36), (52, 0, -10)), drum("Paint#A9C6D2~r0.06~e0.3~d0.1", [(-0.05, 0.42), (0.05, 0.42)], 10, (-0.05, -0.2, 4.36), (52, 0, -10))]
    # a tray of cut stones
    parts += [block(PITCH, (1.55, -0.72, 3.24), (0.62, 0.36, 0.05), chip=0.02)]
    for i, hexa in enumerate(("7A3FC4", "2F62D8", "1FA868", "C4283E", "D8E6F0", "D98A2C")):
        parts.append(facet(f"Paint#{hexa}~r0.12~e0.9~d0.4", (1.13 + 0.42 * (i % 3), -0.87 + 0.3 * (i // 3), 3.36), (0.13, 0.12, 0.13), 70 + i, 10))
    # scales
    parts += [drum(BRASS, [(3.19, 0.24), (3.3, 0.14)], 7, (1.7, 0.6, 0)), beam(BRASS, (1.7, 0.6, 3.25), (1.7, 0.6, 4.2), 0.05, chip=0.01), beam(BRASS, (1.18, 0.6, 4.22), (2.22, 0.6, 4.08), 0.045, chip=0.01)]
    for x, z in ((1.18, 3.62), (2.22, 3.46)):
        parts += [drum(BRASS, [(z, 0.12), (z + 0.1, 0.25)], 8, (x, 0.6, 0))] + [cord(BRASS, (x + 0.2 * c, 0.6 + 0.2 * s, z + 0.1), (x, 0.6, z + 0.62), 0.018) for c, s in ((1, 0), (-0.5, 0.86), (-0.5, -0.86))]
    # the lamp's foot and hat; the flame is the game's
    x, y = -1.8, 0.6
    parts += [drum(BRASS, [(3.19, 0.3), (3.32, 0.24)], 7, (x, y, 0)), drum(BRASS, [(3.32, 0.09), (3.6, 0.09)], 6, (x, y, 0)), drum(BRASS, [(3.6, 0.2), (3.72, 0.27)], 7, (x, y, 0)), drum(IRON, [(4.2, 0.3), (4.46, 0.08)], 7, (x, y, 0))]
    return parts + [beam(IRON, (x + 0.24 * c, y + 0.24 * s, 3.7), (x + 0.24 * c, y + 0.24 * s, 4.24), 0.025, chip=0.005) for c, s in ((0.7, 0.7), (-0.7, 0.7), (-0.7, -0.7), (0.7, -0.7))]


def supply_stall():
    """The supplier's stall: a heavy counter under a sagging patched awning; charcoal, handles, clay jars, a strongbox. 5.6 x 3.4, 6.4 tall."""
    parts = [block(OAK, (0, -0.35, 2.98), (2.75, 1.0, 0.17), chip=0.12, seed=2)]
    for i, x in enumerate(np.linspace(-2.05, 2.05, 5)):  # upright boards, no two the same height
        parts.append(block((OAK_DARK, OAK)[i % 2], (x, -0.98 + 0.03 * (i % 2), 1.42 - 0.03 * (i % 3)), (0.485, 0.1, 1.4 - 0.03 * (i % 3)), (0, (i % 3 - 1) * 0.8, 0), chip=0.06, seed=10 + i, root=FOOT))
    parts += [block(OAK_DARK, (s * 2.45, -0.35, 1.4), (0.12, 0.62, 1.42), chip=0.05, seed=20 + s, root=FOOT) for s in (-1, 1)] + [block(IRON, (0, -1.12, 2.3), (2.6, 0.05, 0.13), chip=0.02)] + [rivet((x, -1.19, 2.3)) for x in np.linspace(-2.05, 2.05, 5)]
    posts = ((-1.5, 5.3), (1.5, 6.15))
    parts += [beam(OAK_DARK, (s * 2.92, y, -0.05), (s * 2.78, y, z), 0.17, chip=0.06, seed=30 + s + k, root=FOOT) for s in (-1, 1) for k, (y, z) in enumerate(posts)]
    parts += [beam(OAK_DARK, (-3.05, y, z), (3.05, y, z + 0.05), 0.12, chip=0.04, seed=36 + k) for k, (y, z) in enumerate(posts)]
    # the awning: six heavy bands that sag between their ropes, each ending in its own torn flap
    marks = np.linspace(-3.15, 3.15, 7)
    for i, (a, b) in enumerate(zip(marks, marks[1:])):
        family = (MOSS, MOSS_DARK)[i % 2]
        sag = 0.12 + 0.05 * ((i * 7) % 3)
        rows = [(1.72, 6.42), (0.1, 5.84 - sag), (-1.66, 5.56)]
        for (y0, z0), (y1, z1) in zip(rows, rows[1:]):
            parts.append(P._piece(P._hull([Vector((x, y, z + d)) for x in (a - 0.02, b + 0.02) for y, z in ((y0, z0), (y1, z1)) for d in (0, 0.1)], 1), family))
        drop = 0.62 + 0.16 * ((i * 5) % 3)
        parts.append(P._piece(P._hull([Vector(p) for y in (0, 0.09) for p in ((a, -1.72 + y, 5.66), (b, -1.72 + y, 5.66), (a + 0.05, -1.86 + y, 5.66 - drop * 0.72), ((a + b) / 2, -1.9 + y, 5.66 - drop), (b - 0.05, -1.86 + y, 5.66 - drop * 0.78))], 1), family, lambda co: max(0, (5.3 - co.z) / 0.9)))
    parts += [block(LINEN, (-1.0, -0.72, 5.76), (0.5, 0.42, 0.03), (10, 0, 8), chip=0.03), block(HIDE_PALE, (1.6, -1.93, 5.32), (0.2, 0.03, 0.18), (-8, 6, 0), chip=0.02)]
    # goods
    parts += [facet(SACK, (-1.95, -0.2, 3.62), (0.58, 0.52, 0.55), 3, 13, top=0.75), facet(M.COAL, (-1.95, -0.22, 4.1), (0.4, 0.36, 0.16), 5, 10), facet(M.COAL_LIGHT, (-1.75, -0.42, 4.2), (0.16, 0.16, 0.14), 6, 9)]
    parts += [drum(CLAY, [(3.14, 0.26), (3.45, 0.4), (3.72, 0.34)], 8, (-0.88, 0.1, 0)), drum(CLAY, [(3.7, 0.2), (3.86, 0.24)], 8, (-0.88, 0.1, 0)), drum(LINEN, [(3.85, 0.27), (3.95, 0.22)], 7, (-0.88, 0.1, 0)), drum(CLAY, [(3.14, 0.2), (3.36, 0.29), (3.55, 0.2)], 7, (-0.3, -0.5, 0)), drum(BARE, [(3.54, 0.12), (3.64, 0.1)], 6, (-0.3, -0.5, 0))]
    parts += [drum(OAK_PALE, [(-0.85, 0.11), (0.85, 0.11)], 5, (0.62 + dx, 0.02, 3.26 + dz), (90, 0, 14)) for dx, dz in ((0, 0), (0.24, 0), (0.12, 0.2))] + [block(HIDE, (0.74, 0.0, 3.36), (0.3, 0.1, 0.26), (0, 0, 14), chip=0.03)]
    parts += [block(OAK_DARK, (1.85, -0.2, 3.42), (0.55, 0.4, 0.28), (0, 0, -9), chip=0.05, seed=50), block(OAK, (1.85, -0.2, 3.78), (0.58, 0.43, 0.1), (0, 0, -9), (0.92, 0.8), 0.04, 51), block(IRON, (1.85 - 0.08, -0.62, 3.56), (0.14, 0.05, 0.2), (0, 0, -9), chip=0.02)] + [block(IRON, (1.85 + 0.36 * s, -0.2 - 0.05 * s, 3.52), (0.07, 0.44, 0.4), (0, 0, -9), chip=0.02) for s in (-1, 1)]
    # a lantern hook with a coil of rope, and a sack on the ground
    parts += [facet(SACK, (3.0, -0.35, 0.45), (0.55, 0.6, 0.6), 9, 12, top=0.7, root=FOOT), coil(HIDE_PALE, 0.24, 0.17, 0.18, 9, (2.85, -1.76, 4.35), (90, 0, 0)), rivet((2.85, -1.72, 4.68), (90, 0, 0), 0.08, IRON)]
    return parts


def mine_cart():
    """A tub of thick planks held by iron, wider above than below, heaped with stone and copper. Rails 3 studs apart."""
    parts = []
    for s in (-1, 1):
        for k, (z, x, y, tall) in enumerate(((1.32, 1.22, 1.78, 0.4), (2.08, 1.42, 1.98, 0.4))):
            parts += [block((OAK, OAK_DARK)[(k + (s > 0)) % 2], (s * x, 0, z), (0.13, y + 0.18, tall), (0, s * 14, 0), chip=0.06, seed=3 + k + s, root=low(1.5, 0.6)), block((OAK_DARK, OAK)[(k + (s > 0)) % 2], (0, s * y, z), (x + 0.06, 0.13, tall), (-s * 14, 0, 0), chip=0.06, seed=8 + k + s, root=low(1.5, 0.6))]
        parts += [beam(IRON, (s * 1.24, t * 1.76, 0.88), (s * 1.66, t * 2.2, 2.52), 0.17, chip=0.04, seed=14) for t in (-1, 1)]  # iron corners
        parts += [block(IRON, (s * 1.62, 0, 2.52), (0.13, 2.3, 0.13), chip=0.03, seed=20), block(IRON, (0, s * 2.18, 2.52), (1.7, 0.13, 0.13), chip=0.03, seed=21)] + [rivet((s * 1.77, y, 2.52), (0, 90 * s, 0), 0.11) for y in (-1.3, 0, 1.3)] + [rivet((x, s * 2.33, 2.52), (-90 * s, 0, 0), 0.11) for x in (-0.8, 0.8)]
        parts.append(beam(OAK_DARK, (s * 0.92, -2.5, 0.8), (s * 0.92, 2.5, 0.8), 0.17, 0.16, 0.05, 24 + s))
        for y in (-1.15, 1.15):  # wheels with five fat spokes would vanish: one dished disc, a thick rim, a square hub
            parts += [drum(IRON, [(-0.1, 0.6), (0.1, 0.6)], 11, (s * 1.5, y, 0.6), (0, 90, 0)), drum(IRON, [(-0.05, 0.72), (0.05, 0.7)], 11, (s * 1.36, y, 0.62), (0, 90, 0)), drum(WORN, [(0, 0.34), (0.1, 0.24)], 8, (s * 1.6, y, 0.6), (0, 90 * s, 0)), block(IRON, (s * 1.74, y, 0.6), (0.1, 0.1, 0.1), (45, 0, 0), chip=0.02)]
    parts += [beam(IRON, (-1.4, y, 0.6), (1.4, y, 0.6), 0.1, chip=0.02) for y in (-1.15, 1.15)] + [block(OAK_DARK, (0, 0, 0.98), (1.2, 1.75, 0.1), chip=0.02)]
    parts += [coil(IRON, 0.16, 0.12, 0.13, 8, (0, -2.68, 0.8)), beam(IRON, (0, -2.45, 0.8), (0, -2.2, 0.8), 0.1, chip=0.02)]
    heap = [((-0.75, -1.25, 2.45), (0.72, 0.7, 0.5), 91), ((0.7, -1.2, 2.5), (0.78, 0.72, 0.55), 92), ((0.0, -0.2, 2.75), (0.85, 0.8, 0.6), 93), ((-0.85, 0.55, 2.5), (0.7, 0.8, 0.52), 94), ((0.85, 0.7, 2.48), (0.7, 0.75, 0.5), 95), ((0.0, 1.35, 2.52), (0.85, 0.7, 0.5), 96)]
    parts += [facet(COPPER if i in (1, 3) else (M.ROCK_WARM, M.ROCK_DARK)[i % 2], at, half, seed, 12, (0, 0, 40 * i), 0.7) for i, (at, half, seed) in enumerate(heap)]
    return parts + [facet(COPPER, (0.15, -0.75, 3.1), (0.42, 0.4, 0.36), 97, 11), facet(COPPER, (0.45, 0.25, 3.15), (0.3, 0.32, 0.28), 98, 10)]


def mine_frame():
    """Pit props that have carried the mountain for a hundred years: bowed posts, a cracked cap, wedges, iron, one new brace. Opening 8 wide, 9.6 tall."""
    parts = []
    for s in (-1, 1):
        parts += [block(OAK + "~t0.9~y1", (s * 4.92, 0, 1.9), (0.62, 0.62, 2.55), (0, -s * 1.5, 0), (0.94, 0.94), 0.12, 3 + s, low(1.6, -1)), block(OAK + "~t0.9~y1", (s * 4.78, 0.03, 6.9), (0.58, 0.58, 2.95), (0, -s * 2.2, 0), (0.95, 0.95), 0.12, 7 + s)]
        parts += [block(IRON, (s * 4.86, 0, 4.25), (0.7, 0.7, 0.24), (0, -s * 2, 0), chip=0.05, seed=9)] + [rivet((s * 4.86 + q, -0.73, 4.25), r=0.13) for q in (-0.36, 0.36)]
        parts += [block(OAK_DARK + "~t0.9~y1", (s * 4.9, 0, -0.1), (0.95, 0.9, 0.4), chip=0.1, seed=12 + s, root=FOOT), beam(OAK_PALE if s > 0 else OAK_DARK + "~t0.9~y1", (s * 4.55, -0.02, 7.7), (s * 3.0, -0.02, 10.0), 0.27, 0.32, 0.06, 16 + s)]
        parts += [block(BARE, (s * 4.72, -0.12, 10.0), (0.5, 0.42, 0.11), (0, s * 7, 0), chip=0.04, seed=20 + s)]
        parts += [block(OAK_DARK + "~t0.9~y2", (s * 2.75, 0, 10.62 - 0.02), (3.2, 0.66, 0.56), (0, s * 1.3, 0), (0.98, 0.94), 0.14, 24 + s)]
    parts += [block(IRON, (0.25, 0, 10.66), (0.42, 0.76, 0.66), chip=0.06, seed=30)] + [rivet((0.25 + x, -0.79, 10.66 + z), r=0.13) for x in (-0.24, 0.24) for z in (-0.38, 0.38)]
    parts += [coil("Paint#8E7C5E~r0.95~e0.25~d0.5~t0.6", 0.34, 0.22, 0.24, 10, (4.75, -0.76, 6.6), (90, 0, 0)), beam(IRON, (4.75, -0.5, 7.0), (4.75, -0.95, 7.08), 0.07, chip=0.02)]  # a coil of line on its nail
    return parts


def crate():
    """A powder-dry box: thick boards, iron corners, rope handles. 2.4 a side."""
    parts = [block(OAK_DARK, (0, 0, 1.15), (1.0, 1.0, 1.05), chip=0.02)]
    for s in (-1, 1):
        for k, z in enumerate((0.42, 1.18, 1.93)):
            parts += [block((OAK, OAK_PALE)[(k + (s > 0)) % 2], (0, s * 1.06, z), (0.98, 0.1, 0.345), chip=0.05, seed=3 + k + s, root=low(0.7, -0.4)), block((OAK_PALE, OAK)[(k + (s > 0)) % 2], (s * 1.06, 0, z), (0.1, 0.98, 0.345), chip=0.05, seed=9 + k + s, root=low(0.7, -0.4))]
        parts += [block(OAK_DARK, (s * 1.03, t * 1.03, 1.16), (0.2, 0.2, 1.18), chip=0.05, seed=20 + s + 2 * t, root=low(0.7, -0.4)) for t in (-1, 1)]
        parts += [block(OAK, (0.0 + s * 0.6, 0, 2.31), (0.585, 1.22, 0.1), chip=0.05, seed=30 + s)]
        parts += [block(IRON, (s * 1.08, t * 1.08, z), (0.21, 0.21, 0.2), chip=0.03) for t in (-1, 1) for z in (0.18, 2.22)]
        parts += [beam("Paint#8E7C5E~r0.95~e0.25~d0.5~t0.6", (s * 1.24, -0.42, 1.62), (s * 1.34, 0, 1.38), 0.07, chip=0.01), beam("Paint#8E7C5E~r0.95~e0.25~d0.5~t0.6", (s * 1.34, 0, 1.38), (s * 1.24, 0.42, 1.62), 0.07, chip=0.01)]
    return parts


def mine_lantern():
    """A squat iron lamp with a broad hat. The glass is the game's: 0.42 wide, 0.62 tall round (0, 0, 0)."""
    parts = [drum(IRON, [(-0.56, 0.36), (-0.34, 0.44)], 6), drum(IRON, [(0.33, 0.52), (0.62, 0.2)], 6), drum(WORN, [(0.6, 0.22), (0.76, 0.16)], 6)]
    parts += [beam(IRON, (0.33 * math.cos(a), 0.33 * math.sin(a), -0.36), (0.36 * math.cos(a), 0.36 * math.sin(a), 0.36), 0.045, chip=0.01) for a in np.arange(4) * math.pi / 2 + math.pi / 4]
    parts += [beam(WORN, (-0.13, 0, 0.74), (-0.17, 0, 1.0), 0.035, chip=0.005), beam(WORN, (0.13, 0, 0.74), (0.17, 0, 1.0), 0.035, chip=0.005), beam(WORN, (-0.18, 0, 1.0), (0.18, 0, 1.0), 0.04, chip=0.005), beam(IRON, (0, 0, 1.0), (0, 0, 1.55), 0.04, chip=0.005)]
    return parts


def mine_torch():
    """A brand in an iron fist: pitch cloth knotted round an ash shaft, three claws. The flame sits at z = 1."""
    parts = [drum(OAK, [(-0.9, 0.09), (0.3, 0.14)], 6), drum(PITCH, [(0.2, 0.17), (0.5, 0.3), (0.84, 0.2)], 7), drum(HIDE_PALE, [(0.42, 0.31), (0.58, 0.32)], 7, rot=(8, 6, 0)), drum(IRON, [(-0.14, 0.2), (0.1, 0.2)], 6), block(IRON, (0, 0.3, -0.02), (0.1, 0.24, 0.1), chip=0.02), block(IRON, (0, 0.52, -0.02), (0.2, 0.05, 0.3), chip=0.03)]
    return parts + [part for a in (0.6, 2.7, 4.8) for part in (beam(IRON, (0.17 * math.cos(a), 0.17 * math.sin(a), 0.06), (0.36 * math.cos(a), 0.36 * math.sin(a), 0.42), 0.04, chip=0.01), beam(IRON, (0.36 * math.cos(a), 0.36 * math.sin(a), 0.4), (0.3 * math.cos(a), 0.3 * math.sin(a), 0.82), 0.035, chip=0.01))]


def loot_bag():
    """A full sack slumped to one side, drawn shut. 1.8 across, 1.9 tall; pale, the game gives the colour."""
    cloth = "Paint#EDE7DA~r0.92~e0.35~d0.6~t0.35"
    parts = [facet(cloth, (0, 0, 0.56), (0.92, 0.86, 0.68), 11, 15, (0, 4, 10), 0.72, low(0.8, -0.35), squash=0.18), facet(cloth, (0.4, -0.42, 0.34), (0.5, 0.42, 0.42), 14, 12, (0, 12, 0), 0.7, low(0.7, -0.3), squash=0.2)]
    parts += [P._piece(P._hull(ring(1.0, 0.56, 9) + [p + Vector((0.08, 0, 0)) for p in ring(1.42, 0.2, 9)], 3), cloth)]
    for i in range(6):  # the mouth of the sack stands up in stiff folds
        a = i * math.pi / 3 + 0.2
        parts.append(P._piece(P._hull([Vector((0.08 + r * math.cos(a + d), r * math.sin(a + d), z)) for r, d, z in ((0.05, -0.5, 1.4), (0.18, -0.5, 1.4), (0.18, 0.5, 1.4), (0.05, 0.5, 1.4), (0.46, -0.3, 1.82 + 0.05 * (i % 3)), (0.46, 0.34, 1.76 + 0.05 * (i % 2)), (0.3, 0, 1.78))], 1), cloth, lambda co: 0.6 - (co.z - 1.4) * 1.6))
    line = "Paint#6E3A32~r0.9~e0.3~d0.4@Cord"
    return parts + [hoop(line, 1.42, 0.2, 0.09, 0.15, 8, (0.08, 0, 0), (4, 6, 0)), beam(line, (0.08, -0.26, 1.42), (-0.12, -0.56, 1.12), 0.045, chip=0.01), beam(line, (-0.12, -0.56, 1.14), (-0.16, -0.86, 0.72), 0.045, chip=0.01), beam(line, (0.12, -0.26, 1.42), (0.34, -0.5, 1.2), 0.045, chip=0.01), facet(line, (-0.16, -0.87, 0.68), (0.09, 0.08, 0.1), 3, 8), facet(line, (0.35, -0.52, 1.17), (0.09, 0.08, 0.1), 4, 8)]


def tool_rack():
    """What a smith reaches for without looking: a standing board with hammers, tongs, files and a blank blade. 5 wide, 5.6 tall."""
    parts = [beam(OAK_DARK, (s * 2.35, 0, -0.05), (s * 2.25, 0, 5.4), 0.2, chip=0.06, seed=3 + s, root=FOOT) for s in (-1, 1)] + [block(OAK_DARK, (s * 2.35, 0, 0.12), (0.26, 0.95, 0.2), chip=0.05, seed=6 + s, root=FOOT) for s in (-1, 1)]
    parts += [block(OAK, (0, 0.02, 4.75), (2.75, 0.13, 0.32), chip=0.08, seed=9), block(OAK_DARK, (0, 0.02, 1.35), (2.35, 0.12, 0.2), chip=0.05, seed=10)]
    for i, x in enumerate((-1.95, -1.05, -0.2, 0.6, 1.25, 1.95)):
        parts.append(beam(IRON, (x, -0.1, 4.7), (x, -0.36, 4.78), 0.05, chip=0.01))
    y = -0.3
    parts += [beam(OAK_PALE, (-1.95, y, 4.9), (-1.93, y, 2.5), 0.1, chip=0.02), block(IRON, (-1.93, y, 2.35), (0.52, 0.24, 0.27), (0, 2, 0), chip=0.08, seed=13), beam(OAK_PALE, (0.6, y, 4.9), (0.6, y, 3.1), 0.08, chip=0.02), block(WORN, (0.62, y, 2.98), (0.36, 0.16, 0.19), (0, -3, 0), chip=0.05, seed=14)]
    parts += [beam(IRON, (-1.05 + s * 0.26, y, 2.1), (-1.05 - s * 0.07, y - 0.03 * s, 4.1), 0.05, chip=0.01) for s in (-1, 1)] + [beam(IRON, (-1.05 - s * 0.07, y, 4.08), (-1.05 - s * 0.2, y, 4.9), 0.06, chip=0.01) for s in (-1, 1)] + [facet(WORN, (-1.05, y - 0.02, 4.1), (0.11, 0.1, 0.11), 3, 8)]
    parts += [beam(HIDE, (-0.2, y, 4.95), (-0.2, y, 4.4), 0.09, chip=0.02), block(WORN, (-0.2, y, 4.32), (0.32, 0.09, 0.08), chip=0.02), P._piece(P._hull([Vector(p) for p in ((-0.4, y, 4.26), (0.0, y, 4.26), (-0.2, y - 0.06, 4.26), (-0.2, y + 0.06, 4.26), (-0.37, y, 2.1), (-0.03, y, 2.1), (-0.2, y - 0.05, 2.1), (-0.2, y + 0.05, 2.1), (-0.2, y, 1.62))], 1), WORN)]
    parts += [beam(OAK_PALE, (1.25, y, 4.92), (1.25, y, 4.3), 0.08, chip=0.02), block(IRON, (1.25, y, 3.45), (0.12, 0.05, 0.88), chip=0.02)] + [coil(IRON, 0.27, 0.1, 0.1, 10, (1.95, y, 4.4), (90, 0, 0)), coil(WORN, 0.17, 0.08, 0.1, 8, (2.0, y - 0.11, 4.5), (90, 0, 0))]
    return parts + [block(HIDE_PALE, (1.9, -0.18, 1.55), (0.42, 0.1, 0.75), (0, 3, 0), (0.6, 1.0), 0.06, 20)]  # the apron over the lower rail


ITEMS = {"QuenchTrough": quench_trough, "Workbench": workbench, "JewellerBench": jeweller_bench, "SupplyStall": supply_stall, "MineCart": mine_cart, "MineFrame": mine_frame, "MineCrate": crate,
         "MineLantern": mine_lantern, "MineTorch": mine_torch, "LootBag": loot_bag, "ToolRack": tool_rack, "Furnace": M.furnace, "SmithAnvil": M.anvil, "Crucible": M.crucible}
MAP_SIZE = {name: 512 for name in ITEMS} | {"MineLantern": 256, "MineTorch": 256, "LootBag": 256, "Furnace": 1024}
for _name in ITEMS:
    S.CAGE_OF[_name] = 0.02
