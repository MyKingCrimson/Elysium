"""Ore veins, furnace and anvil in the painted look: every ore known by its outline alone.

Purpose: METAL splits its boulder and stands in the gap, GEM bursts out as a leaning fan, COAL lies in black steps,
GLASS rises in thin blades like a frozen wave. In studs, on z = 0, front = -Y. "_Tint" meshes are coloured by the game,
"_Glow" meshes are neon. Dependencies: painted.py. Public API: ITEMS, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import math

import numpy as np
from mathutils import Matrix, Vector

import painted as P
import sculpt as S
from painted import block, blade, crystal, facet, low

WORKSHOP = S
S.HEAL = True
ROCK, ROCK_DARK, ROCK_WARM = "Paint#8D92A2~r0.9~e0.5~d0.8~t1", "Paint#727890~r0.9~e0.5~d0.8~t1", "Paint#9E958A~r0.9~e0.5~d0.8~t1"
NUGGET = "PaintTint~r0.42~m0.25~e0.95~d0.55"
GEM = "PaintTint~r0.16~e0.95~d0.9"
GLASS = "PaintTint~r0.1~e1~d0.88"
COAL, COAL_LIGHT = "Paint#23242C~r0.3~e0.38~d0.5", "Paint#30323D~r0.26~e0.45~d0.5"
ICE = "Paint#0A2152~r0.07~e1~d0.97~i1"  # Glacial Obsidian carries its own colours: black-blue with icy edges
GLOW = "Glow#FFFFFF@Glow"
GROUND = low(1.3, -0.5)


# --------------------------------------------------------------------------
# Veins: about 4.6 wide; the lowest half stud goes into the ground
# --------------------------------------------------------------------------
def rock_split():
    """A tall boulder broken in two: the halves lean apart."""
    return [facet(ROCK, (-1.3, 0.45, 1.15), (1.25, 1.75, 2.35), 4, 12, (6, -15, 14), 0.5, GROUND, squash=0.25),
            facet(ROCK_DARK, (1.5, 0.45, 0.75), (1.15, 1.65, 1.75), 19, 12, (-4, 20, -16), 0.55, GROUND, squash=0.25),
            facet(ROCK_WARM, (-1.9, -1.45, -0.02), (0.85, 0.7, 0.72), 12, 9, (0, 12, 30), 0.6, GROUND),
            facet(ROCK, (1.75, -1.35, -0.1), (0.95, 0.65, 0.6), 15, 9, (0, 14, -20), 0.6, GROUND)]


def ore_metal():
    """Native metal pressed up through the split: long knuckled lumps, wedged together, the largest on top."""
    lumps = [((0.1, 0.3, 2.2), (0.98, 0.95, 1.12), 3, (14, 16, 10)), ((-0.35, -0.72, 1.12), (0.82, 0.7, 0.86), 6, (24, -22, 40)), ((0.55, -1.0, 0.62), (0.8, 0.66, 0.78), 8, (30, 24, -10)),
             ((0.1, 1.45, 1.1), (0.95, 0.75, 1.0), 5, (-18, 0, 70)), ((-0.35, -1.72, 0.08), (0.72, 0.5, 0.46), 10, (0, -14, 20)), ((0.92, -0.25, 1.7), (0.52, 0.55, 0.6), 11, (0, 38, 0))]
    parts = [facet(NUGGET, at, half, seed, 14, rot, 0.8, low(at[2] + 0.1, at[2] - 1.5 * half[2]), squash=0.34) for at, half, seed, rot in lumps]
    # the same metal shows where it runs on through the stone
    return parts + [facet(NUGGET, (2.25, -0.72, 0.8), (0.42, 0.3, 0.5), 21, 10, (0, 34, 20), 0.6), facet(NUGGET, (-1.62, -0.98, 1.75), (0.36, 0.3, 0.62), 22, 10, (10, -24, 0), 0.6), facet(NUGGET, (-2.2, 0.4, 0.9), (0.3, 0.42, 0.5), 23, 10, (0, -20, 0), 0.6)]


def rock_burst():
    """A broken ring of stone, thrown outward by what grew through it."""
    return [facet(ROCK, (1.45, 0.8, 0.55), (1.15, 1.35, 1.65), 24, 12, (8, 24, 20), 0.5, GROUND),
            facet(ROCK_DARK, (-1.55, 0.85, 0.35), (1.15, 1.25, 1.35), 27, 12, (6, -26, -15), 0.5, GROUND),
            facet(ROCK_WARM, (0.95, -1.4, 0.0), (1.2, 0.72, 0.85), 31, 10, (-20, 8, 12), 0.55, GROUND),
            facet(ROCK, (-1.25, -1.3, -0.05), (0.95, 0.68, 0.75), 33, 10, (-18, -14, -30), 0.55, GROUND)]


def ore_gem():
    """One giant crystal leaning out, the rest fanned round it."""
    c = lambda at, way, r, tall, spin, **k: crystal(GEM, at, way, r, tall, 6, spin, **k)
    return [c((0.0, 0.2, 0.2), (-0.30, -0.12, 1), 0.8, 4.9, 0.2), c((0.6, 0.15, 0.2), (0.42, -0.1, 1), 0.56, 3.5, 0.7), c((-0.55, -0.35, 0.15), (-0.95, -0.5, 1), 0.48, 2.8, 0.1),
            c((0.12, -0.6, 0.15), (0.12, -0.8, 1), 0.5, 2.3, 0.5), c((0.1, 0.8, 0.2), (0.25, 0.75, 1), 0.5, 2.9, 0.4), c((0.95, -0.5, 0.1), (1.05, -0.7, 0.9), 0.34, 1.9, 0.2),
            facet(GLOW, (0.02, -0.12, 0.22), (1.0, 0.85, 0.34), 2, 9)]


def rock_ledge():
    return [facet(ROCK, (0.75, 1.15, 1.0), (1.75, 1.05, 2.15), 41, 12, (12, 10, 6), 0.55, GROUND, squash=0.25),
            facet(ROCK_DARK, (-1.75, 0.8, 0.3), (0.95, 1.05, 1.25), 44, 11, (4, -18, 10), 0.55, GROUND),
            facet(ROCK_WARM, (2.05, -0.75, -0.1), (0.72, 0.66, 0.6), 47, 9, (0, 10, 40), 0.6, GROUND)]


def ore_coal():
    """A tilted seam of thick black slabs, snapped across, each layer stepping back."""
    layers = [(0.18, 0.46, [(-1.0, -0.55, 0.92, 1.1, 4), (0.85, -0.35, 0.86, 1.25, -5)]), (1.02, 0.36, [(-0.62, -0.2, 1.12, 0.95, -4), (1.05, 0.0, 0.52, 0.85, 12)]),
              (1.75, 0.38, [(-1.0, 0.25, 0.62, 0.75, 8), (0.35, 0.05, 0.7, 0.9, -7)]), (2.46, 0.32, [(-0.2, 0.4, 0.85, 0.62, 10)])]
    parts, n = [], 0
    for z, half, chunks in layers:
        for x, y, w, d, turn in chunks:
            n += 1  # the whole seam dips to the right
            parts.append(block(COAL if n % 2 else COAL_LIGHT, (x + 0.12 * z, y, z - 0.2 * x), (w, d, half), (-5, 11, turn), (0.93, 0.9), 0.24, 50 + n, lambda co: max(0.0, (1.0 - co.z) / 1.6)))
    return parts + [block(COAL_LIGHT, (-1.9, -1.35, 0.1), (0.42, 0.36, 0.4), (14, 18, 30), (0.8, 0.85), 0.16, 61), block(COAL, (1.45, -1.75, 0.05), (0.46, 0.38, 0.32), (0, -14, 65), (0.8, 0.85), 0.16, 63)]


def ore_glass():
    """Broad shards of glass in a row, each taller and bent further over: a wave that froze."""
    parts = []
    for x, y, tall, wide, over, thick in [(-1.2, 0.0, 2.1, 0.62, 0.3, 0.3), (-0.62, 0.35, 3.5, 0.85, 0.6, 0.42), (0.12, 0.3, 4.7, 1.0, 1.0, 0.5), (0.85, 0.35, 3.5, 0.78, 0.95, 0.4), (1.35, 0.1, 2.2, 0.56, 0.7, 0.3)]:
        parts.append(blade(GLASS, (x, y, 0.0), (0.14 + 0.1 * x, 0.06, 1), (0.95 * over, -0.42 * over, -0.12 * over), wide * 0.92, thick * 0.8, tall, 4))
    for x, y, tall, wide, over in [(-0.55, -0.7, 1.6, 0.48, 0.3), (0.42, -0.75, 2.1, 0.58, 0.45), (0.35, 1.05, 2.6, 0.6, 0.4)]:
        parts.append(blade(GLASS, (x, y, 0.0), (0.2 * x, 0.35 * y, 1), (0.25 * over, -1.1 * over if y < 0 else 1.1 * over, 0), wide, 0.28, tall, 3))
    return parts + [facet(GLOW, (0.05, -0.2, 0.2), (1.2, 0.75, 0.3), 2, 9)]


# --------------------------------------------------------------------------
# Smithy
# --------------------------------------------------------------------------
STONES = ("Paint#A08F7C~r0.92~e0.5~t0.8", "Paint#85786E~r0.92~e0.5~t0.8", "Paint#B29C80~r0.92~e0.5~t0.8", "Paint#746E72~r0.92~e0.5~t0.8")
SOOT = "Paint#2C2523~r0.95~e0.15"
BAND, BRIGHT = "Paint#3B3D46~r0.42~m0.55~e0.5", "Paint#8B909C~r0.3~m0.6~e0.65"
WOOD, WOOD_DARK, HIDE = "Paint#8A5E3A~r0.8~e0.4~g", "Paint#5E3E28~r0.8~e0.4~g", "Paint#6E3F2A~r0.75~e0.35"
EMBER, MOLTEN = "Glow#FF7A1E@Glow", "Glow#FFC24A@Glow"
HEARTH = ("Paint#8A5A42~r0.95~e0.4~t1", "Paint#7A4A36~r0.95~e0.4~t1", "Paint#6A3E2E~r0.95~e0.4~t1")


def _course(z: float, tall: float, half, count, seed: int, gap: tuple | None = None, lean: float = 0.0, top: float = 1.0) -> list:
    """A square ring of big stones; gap = (x half, front only) leaves the mouth open."""
    rng = np.random.default_rng(seed)
    x, y = half
    parts = []
    for side, (run, deep, turn) in enumerate(((x, y, 0), (y, x, 90), (x, y, 180), (y, x, 270))):
        marks = np.linspace(-run, run, count + 1)
        marks[1:-1] += rng.uniform(-0.18, 0.18, count - 1) * run / count
        for a, b in zip(marks, marks[1:]):
            if side == 0 and gap and min(b, gap[0]) > max(a, -gap[0]):
                if a < -gap[0] - 0.3:
                    b = -gap[0]
                elif b > gap[0] + 0.3:
                    a = gap[0]
                else:
                    continue
            r = math.radians(turn)
            along, out = (a + b) / 2, -(deep - 0.42 + rng.uniform(-0.06, 0.1))
            at = (along * math.cos(r) - out * math.sin(r), along * math.sin(r) + out * math.cos(r), z)
            parts.append(block(STONES[rng.integers(4)], at, ((b - a) / 2 - 0.02, 0.46, tall / 2 - 0.02), (0, 0, turn), chip=0.13, seed=int(rng.integers(1, 9999)), root=low(1.2, -0.8)))
    return parts


def furnace():
    """A broad-shouldered furnace: three arches going inward to a white-hot heart, iron girdle, a stack that leans a little,
    and bellows. The "_Glow" mesh is neon; flames and sparks are the game's."""
    parts = [block(STONES[3], (0, 0, 0.32), (3.5, 3.4, 0.36), chip=0.2, seed=3, taper=(0.95, 0.95), root=low(0.9, -0.6))]
    parts += _course(1.25, 1.15, (3.15, 3.05), 3, 11, (2.3,)) + _course(2.45, 1.2, (3.2, 3.1), 4, 12, (2.3,)) + _course(3.65, 1.15, (3.15, 3.05), 3, 13, (2.2,)) + _course(4.95, 1.4, (3.1, 3.0), 3, 14)
    parts += [block(STONES[1], (0, 0.05, 6.1), (2.95, 2.88, 0.48), taper=(0.8, 0.8), chip=0.12, seed=15), block(STONES[0], (0, 0.15, 6.95), (2.3, 2.25, 0.44), (0, 0, 3), (0.86, 0.86), 0.18, 16)]

    def arch(r0, r1, y0, y1, count, families, z=1.95, key=0.0, foot=0.9):
        made = []
        for i in range(count):
            crown = key if i == count // 2 else 0
            a, b = math.radians(180 * i / count + 0.8), math.radians(180 * (i + 1) / count - 0.8)
            points = [Vector((r * math.cos(q), y, z + 1.12 * r * math.sin(q))) for q in (a, b) for r in (r0 - 0.2 * crown, r1 + crown) for y in (y0 - 0.5 * crown, y1)]
            made.append(P._piece(P._hull(points, 3), families[i % len(families)]))
        for s in (-1, 1):
            made.append(block(families[0], (s * (r0 + r1) / 2, (y0 + y1) / 2, (z + foot) / 2 - 0.05), ((r1 - r0) / 2, (y1 - y0) / 2, (z - foot) / 2 + 0.05), chip=0.04, seed=70 + s))
        return made
    # three arches, each darker stone lit by what burns behind it
    parts += arch(2.08, 3.02, -3.5, -2.2, 7, (STONES[0], STONES[2]), key=0.36) + arch(1.76, 2.3, -2.75, -1.6, 7, (HEARTH[0], HEARTH[1])) + arch(1.44, 1.96, -2.0, -0.9, 7, (HEARTH[1], HEARTH[2]))
    parts += [block(SOOT, (s * 2.3, -0.9, 2.3), (0.4, 1.9, 1.7)) for s in (-1, 1)] + [block(SOOT, (0, 0.7, 3.2), (2.4, 0.9, 2.9)), block(SOOT, (0, -1.4, 4.75), (2.3, 1.4, 0.45))]
    parts += [facet("Glow#7A1E08@Glow", (0, -0.35, 2.35), (1.7, 0.1, 1.95), 3, 12, top=0.8), facet("Glow#E8581A@Glow", (0, -0.5, 1.95), (1.25, 0.1, 1.45), 4, 12, top=0.7), facet("Glow#FFC060@Glow", (0, -0.65, 1.6), (0.72, 0.1, 0.9), 5, 12, top=0.6)]
    for y in (-1, 1):  # the iron girdle, as thick as a fist
        parts += [block(BAND, (0, y * 2.94, 5.62), (3.16, 0.2, 0.26), chip=0.03), block(BAND, (y * 3.0, 0, 5.62), (0.2, 3.08, 0.26), chip=0.03)]
        parts += [block(BRIGHT, (x, y * 3.16, 5.62), (0.17, 0.17, 0.07), (90 * y, 0, 0), (0.5, 0.5), 0.01) for x in (-2.4, -0.8, 0.8, 2.4)]
    for z, half, off, turn, seed in ((8.1, 1.56, (0.0, 0.3), 4, 21), (9.55, 1.36, (0.06, 0.32), -5, 22), (10.95, 1.18, (0.15, 0.34), 6, 23)):  # every block rests on the one below
        parts.append(block(STONES[seed % 4], (off[0], off[1], z), (half, half, 0.78), (0, 2, turn), (0.9, 0.9), 0.1, seed))
    parts += [block(BAND, (0.1, 0.33, 10.28), (1.24, 1.24, 0.13), (0, 2, 0), chip=0.03), block(STONES[2], (0.2, 0.35, 11.95), (1.36, 1.36, 0.27), (0, 2, 5), chip=0.16, seed=26), block("Glow#F0501A@Glow", (0.21, 0.35, 12.2), (0.7, 0.7, 0.04), (0, 2, 5))]
    rng = np.random.default_rng(3)
    for i in range(14):  # coals, black in front, glowing behind
        y = rng.uniform(-2.7, -0.8)
        parts.append(facet(COAL if y < -1.7 or i % 3 == 0 else "Glow#FF6A1E@Glow", (rng.uniform(-1.5, 1.5), y, 0.98), (0.38, 0.36, 0.3), 80 + i, 8))
    parts.append(facet("Glow#FF7A1E@Glow", (0, -1.6, 0.8), (1.75, 1.3, 0.3), 7, 9))
    # the bellows on the right
    parts += [block(WOOD, (4.3, 0.2, 2.5), (0.13, 1.0, 1.15), (0, 14, 0), (0.6, 0.5), 0.05, 41), block(WOOD, (3.5, 0.2, 2.4), (0.13, 1.0, 1.15), (0, -6, 0), (0.6, 0.5), 0.05, 42)]
    parts += [block(HIDE, (3.87, 0.2, 1.75 + 0.42 * i), (0.36 + 0.05 * i, 0.9 - 0.12 * i, 0.19), (0, 4, 0), (0.86, 0.9), 0.03) for i in range(4)]
    parts += [block(BAND, (3.7, 0.2, 1.15), (0.5, 0.26, 0.2), chip=0.03), block(WOOD_DARK, (4.6, 0.2, 4.1), (0.12, 0.12, 0.75), (0, 14, 0), chip=0.02)]
    return parts


def crucible():
    """A cast pot in an iron yoke, tipped over a mould: a stream of metal fills the shape of a sword. The mould lies along X."""
    tip = Matrix.Translation((0, 0, 3.1)) @ Matrix.Rotation(math.radians(58), 4, "Y")
    ring = lambda z, r: [tip @ Vector((r * math.cos(k * math.pi / 4 + 0.39), r * math.sin(k * math.pi / 4 + 0.39), z)) for k in range(8)]
    parts = [P._piece(P._hull(ring(-0.95, 0.62) + ring(-0.2, 1.02), 3), BAND), P._piece(P._hull(ring(-0.2, 1.02) + ring(0.75, 0.95), 3), BAND), P._piece(P._hull(ring(0.62, 1.04) + ring(0.86, 1.04), 3), BRIGHT), P._piece(P._hull(ring(0.8, 0.8) + ring(0.9, 0.8), 3), MOLTEN)]
    parts += [block(BAND, (0, s * 1.35, 1.6), (0.17, 0.15, 1.7), (0, 0, 0), (0.8, 0.8), 0.03) for s in (-1, 1)] + [block(BAND, (0, s * 1.35, 0.1), (0.75, 0.24, 0.14), chip=0.03) for s in (-1, 1)] + [block(BRIGHT, (0, s * 1.24, 3.1), (0.22, 0.26, 0.22), (45, 0, 0), chip=0.02) for s in (-1, 1)]
    path = [Vector((x, 0, z)) for x, z in ((1.35, 2.72), (1.72, 2.4), (1.9, 1.8), (1.98, 0.62))]
    for i, (a, b) in enumerate(zip(path, path[1:])):  # the stream thins as it falls
        r0, r1 = 0.2 - 0.035 * i, 0.165 - 0.035 * i
        parts.append(P._piece(P._hull([p + Vector((r * u, r * w, 0)) for p, r in ((a, r0), (b, r1)) for u, w in ((1, 0), (0, 1), (-1, 0), (0, -1))], 1), MOLTEN))
    parts += [block(STONES[3], (3.2, 0, 0.28), (2.5, 0.85, 0.32), chip=0.12, seed=77), block(MOLTEN, (3.3, 0, 0.6), (1.75, 0.17, 0.03), (0, 0, 0), chip=0.01), block(MOLTEN, (1.75, 0, 0.6), (0.12, 0.5, 0.03), chip=0.01), block(MOLTEN, (1.25, 0, 0.6), (0.4, 0.12, 0.03), chip=0.01)]
    return parts


def anvil():
    """Heavy, narrow in the waist, on a flared stump with one thick hoop. Face at 3.8, long horn towards -Y."""
    def ring(z, r, n=9):
        return [Vector((r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), z)) for i in range(n)]

    def drum(rings, family, root=None):
        return P._piece(P._hull([p for z, r in rings for p in ring(z, r)], 3), family, root)
    parts = [drum([(-0.1, 1.85), (0.55, 1.5)], WOOD_DARK, low(0.9, -0.5)), drum([(0.55, 1.5), (1.78, 1.4)], WOOD, low(1.0, -0.4)), drum([(1.74, 1.36), (1.88, 1.24)], "Paint#C39866~r0.85~e0.5"), drum([(0.88, 1.6), (1.42, 1.57)], BAND)]
    parts += [block(WOOD_DARK, (1.55 * math.cos(a), 1.55 * math.sin(a), 0.12), (0.55, 0.3, 0.42), (0, 0, math.degrees(a)), (0.35, 0.6), 0.06, 9 + i) for i, a in enumerate((0.5, 1.9, 3.3, 4.4, 5.6))]
    parts += [block(BRIGHT, (1.5 * math.cos(a), 1.5 * math.sin(a), 1.15), (0.14, 0.14, 0.08), (0, 90, math.degrees(a)), (0.5, 0.5), 0.01) for a in np.arange(9) * 2 * math.pi / 9 + math.pi / 9]

    def slab(sections, family):  # (z, half x, front y, back y)
        return P._piece(P._hull([Vector((sx * x, y, z)) for z, x, f, b in sections for sx in (-1, 1) for y in (f, b)], 2), family, low(2.6, 0.9))
    parts += [slab([(1.86, 1.12, -1.3, 1.45), (2.2, 1.06, -1.18, 1.32)], BAND), slab([(2.18, 0.94, -1.02, 1.12), (2.62, 0.42, -0.48, 0.62)], BAND), slab([(2.6, 0.42, -0.48, 0.62), (3.12, 0.8, -1.2, 1.7)], BAND),
              slab([(3.1, 0.84, -1.3, 1.85), (3.56, 0.88, -1.38, 2.15)], BAND), slab([(3.54, 0.94, -1.34, 2.25), (3.8, 0.9, -1.28, 2.2)], BRIGHT)]
    rings = ((-1.25, 0.72, 2.95, 3.6), (-2.1, 0.55, 3.08, 3.7), (-2.95, 0.3, 3.4, 3.9), (-3.6, 0.03, 3.92, 4.02))  # the horn lifts towards its point
    for a, b in zip(rings, rings[1:]):
        points = [Vector((x, y, z)) for y, w, lo, hi in (a, b) for x, z in ((-w, lo + (hi - lo) * 0.62), (w, lo + (hi - lo) * 0.62), (-w * 0.5, hi), (w * 0.5, hi), (0, lo))]
        parts.append(P._piece(P._hull(points, 3), BRIGHT))
    parts.append(block("Paint#15161A~r0.8~e0", (0.25, 1.8, 3.8), (0.14, 0.14, 0.02)))
    parts += [facet(BRIGHT, (x, y, 3.79), (0.2, 0.26, 0.05), 40 + i, 9) for i, (x, y) in enumerate(((-0.62, -0.9), (0.55, 0.3), (-0.4, 1.7)))]  # dents of many years
    # the hammer, leaning on the stump
    parts += [block(WOOD, (-1.75, -0.75, 1.2), (0.12, 0.12, 1.3), (-8, 22, 0), chip=0.02), block(BAND, (-2.22, -0.92, 0.3), (0.34, 0.66, 0.34), (-8, 22, 12), chip=0.1, seed=17)]
    return parts


# --------------------------------------------------------------------------
# The bigger ranks: Good stands over a player's head, Rare bursts out of the wall
# --------------------------------------------------------------------------
def gold_good_rock():
    """A wall of stone torn open from the floor to twice a player's height."""
    return [facet(ROCK, (-3.3, 1.4, 3.0), (2.5, 2.9, 5.6), 4, 13, (4, -11, 14), 0.55, low(3, -1)), facet(ROCK_DARK, (3.4, 1.5, 2.2), (2.3, 2.8, 4.4), 19, 13, (-3, 15, -16), 0.55, low(3, -1)),
            facet(ROCK_DARK, (0.4, 3.2, 3.2), (3.2, 1.6, 5.2), 23, 12, (6, 3, 0), 0.6, low(3, -1)), facet(ROCK_WARM, (-3.9, -2.2, 0.2), (1.5, 1.2, 1.25), 12, 10, (0, 12, 30), 0.6, GROUND),
            facet(ROCK, (3.9, -2.0, 0.0), (1.8, 1.2, 1.1), 15, 10, (0, 14, -20), 0.6, GROUND), facet(ROCK_WARM, (1.9, -4.4, 0.0), (0.8, 0.6, 0.5), 17, 9, (0, 20, 50), 0.6, GROUND), facet(ROCK, (-2.3, -4.0, -0.1), (0.55, 0.6, 0.45), 18, 9, (0, 0, 10), 0.6, GROUND)]


def gold_good_ore():
    """One huge torn lump, a second half its size, then crumbs; a thin vein runs on into the stone."""
    lumps = [((0.2, 0.2, 4.6), (1.95, 1.7, 2.5), 33, (10, 14, 8), 12), ((-0.75, -1.05, 1.9), (1.45, 1.15, 1.45), 6, (24, -24, 40), 11), ((1.35, -1.0, 1.2), (0.95, 0.9, 1.25), 8, (26, 22, -10), 11),
             ((-0.1, -2.5, 0.35), (1.05, 0.7, 0.6), 10, (0, -14, 20), 10), ((1.75, 0.0, 3.3), (0.6, 0.6, 0.95), 11, (0, 32, 0), 10), ((-1.5, -0.3, 3.4), (0.5, 0.55, 0.8), 13, (0, -28, 0), 10), ((1.4, -3.3, 0.1), (0.42, 0.36, 0.3), 14, (0, 0, 40), 9), ((-1.7, -3.1, 0.05), (0.34, 0.3, 0.26), 16, (0, 10, 0), 9)]
    parts = [facet(NUGGET, at, half, seed, n, rot, 0.72, low(at[2] - 0.1, at[2] - 1.5 * half[2]), squash=0.5) for at, half, seed, rot, n in lumps]
    rock = gold_good_rock()
    parts += [P.crack(NUGGET.replace("~d0.55", "~d0"), rock, start, path, 0.26) for start, path in (((-1.7, -12, 3.2), [(-0.6, 0.9), (-0.5, 0.5), (-0.4, 1.2), (-0.7, 0.6)]), ((1.7, -12, 1.9), [(0.7, 0.8), (0.6, 0.3), (0.4, 1.1), (0.6, 0.5)]))]
    _drop(rock)
    return parts + [facet(GLOW, (0.2, 0.6, 2.4), (1.25, 0.9, 1.6), 2, 9), facet(GLOW, (0.2, -0.9, 0.35), (1.0, 1.0, 0.4), 5, 9)]


def _drop(parts):
    for o in S._flat(parts):
        S.bpy.data.objects.remove(o)


GEMS = [((0.0, 0.5, 0.3), (-0.22, -0.10, 1), 1.35, 9.2, 0.2), ((1.1, 0.5, 0.3), (0.42, -0.05, 1), 0.92, 6.4, 0.7), ((-1.0, -0.4, 0.2), (-0.85, -0.45, 1), 0.72, 4.6, 0.1), ((0.6, -1.1, 0.2), (0.28, -0.75, 1), 0.66, 3.3, 0.5), ((0.1, 1.4, 0.4), (0.3, 0.7, 1), 0.8, 5.2, 0.4), ((1.9, -0.6, 0.1), (1.15, -0.6, 0.9), 0.48, 3.0, 0.2), ((-1.7, 0.7, 0.2), (-1.1, 0.4, 1), 0.5, 3.1, 0.3)]
GEM_SIDES = (5, 5, 5)
GEM_ROCKS = [((2.6, 1.3, 1.0), (2.0, 2.2, 2.9), 24, (8, 20, 20), ROCK), ((-2.7, 1.4, 0.8), (2.0, 2.1, 2.5), 27, (6, -22, -15), ROCK_DARK), ((1.5, -2.2, 0.2), (1.7, 1.1, 1.3), 31, (-16, 6, 12), ROCK_WARM), ((-1.7, -2.0, 0.15), (1.6, 1.05, 1.25), 33, (-16, -10, -30), ROCK), ((0.1, 2.9, 1.3), (2.6, 1.3, 3.0), 36, (10, 0, 0), ROCK_DARK)]


def gem_rock(spread: float = 0.0, only=None):
    """spread pushes the pieces apart: 0 whole, about 0.35 split."""
    parts = []
    for i, (at, half, seed, rot, family) in enumerate(GEM_ROCKS):
        if only is None or i in only:
            out = Vector((at[0], at[1], 0)) * spread
            parts.append(facet(family, Vector(at) + out, half, seed, 12, (rot[0] * (1 + 1.2 * spread), rot[1] * (1 + 1.6 * spread), rot[2]), 0.52, low(1.8, -0.8)))
    return parts + [facet(ROCK, (3.6 * math.cos(a) * r, -3.0 * r * abs(math.sin(a)) - 1.2, 0.0), (0.4 * q, 0.36 * q, 0.32 * q), 60 + i, 9, (0, 10 * i, 40 * i), 0.6, GROUND) for i, (a, r, q) in enumerate(((0.3, 1.1, 1.2), (0.9, 0.9, 0.8), (2.2, 1.0, 1.0), (2.8, 1.15, 1.3)))]


def gem_good():
    parts = [crystal(GEM, at, way, r, tall, 6, spin, dark=0.72) for at, way, r, tall, spin in GEMS]
    parts += [P.kernel(GLOW, at, way, r, tall, 0.12, 0.6, spin, side) for (at, way, r, tall, spin), side in zip(GEMS[:3], GEM_SIDES)]
    return parts + [facet(GLOW, (0.2, -0.3, 0.35), (1.9, 1.4, 0.5), 2, 9)]


# (foot, lean, curl, half width, length, thickness, turn, slant of the break): from the back of the wave to its hollow
SHEETS = [((-4.4, 2.0, -0.3), -9, 128, 2.6, 20.5, 1.2, 10, 0.1), ((-2.3, 1.1, -0.3), -5, 92, 2.3, 13.6, 1.1, -4, 0.52), ((-0.2, 0.2, -0.3), 1, 126, 2.1, 13.4, 1.0, 6, 0.12), ((1.8, -0.7, -0.3), 8, 84, 1.8, 7.6, 0.9, -8, 0.6), ((3.4, -1.6, -0.3), 14, 118, 1.5, 7.0, 0.8, 4, 0.14)]


def glass_rare():
    """The rarest: sheets of black-blue glass break out of the wall and curl over the hall like one frozen wave; two are snapped."""
    parts = []
    for i, (at, lean, curl, wide, tall, thick, turn, cut) in enumerate(SHEETS):
        parts.append(P.sheet(ICE, at, lean, curl, wide, tall, thick, 100 + i, turn, cut, 0.8))
        parts.append(P.sheet(GLOW, (at[0], at[1] + thick * 0.42, at[2]), lean, curl, wide * 0.97, tall, 0.12, 100 + i, turn, 0, 0.6, 0.55, -0.1))
    for i, (at, lean, curl, wide, tall, turn) in enumerate([((-5.6, -0.6, -0.2), -26, 40, 1.3, 5.6, -14), ((-3.6, -2.0, -0.2), -14, 72, 1.2, 4.6, -30)]):
        parts.append(P.sheet(ICE, at, lean, curl, wide, tall, 0.6, 130 + i, turn, 0.3, 0.85))
    parts += [P.sheet(ICE, (5.4, -4.4, 0.25), 78, 14, 1.3, 3.6, 0.6, 141, -24, 0.4, 0.3), P.sheet(ICE, (-7.6, -4.6, 0.2), 80, 10, 0.9, 2.4, 0.5, 143, 30, 0.4, 0.3)]  # the snapped tops, on the floor
    return parts + [facet(GLOW, (0.2, -0.6, 0.3), (3.6, 1.3, 0.7), 2, 10)]


def glass_rare_rock():
    ring = [((-6.6, 1.8, 1.6), (2.6, 2.8, 4.6), 41, (4, -18, 10), ROCK), ((7.0, 1.6, 1.2), (2.7, 2.6, 3.6), 42, (4, 22, -10), ROCK_DARK), ((-4.9, -2.8, 0.2), (1.9, 1.4, 1.6), 43, (-14, -14, 20), ROCK_DARK), ((0.8, -4.0, 0.0), (2.0, 1.1, 1.15), 44, (-20, 4, 8), ROCK_WARM), ((4.7, -3.3, 0.1), (1.8, 1.3, 1.4), 45, (-16, 12, -24), ROCK), ((-1.8, -4.6, -0.1), (0.9, 0.7, 0.7), 46, (0, 12, 0), ROCK), ((7.6, -4.2, -0.1), (1.0, 0.9, 0.8), 47, (0, 0, 40), ROCK_WARM)]
    return [facet(f, at, half, seed, 12, rot, 0.55, low(2.4, -1)) for at, half, seed, rot, f in ring]


ITEMS = {"RockSplit": rock_split, "RockBurst": rock_burst, "RockLedge": rock_ledge, "NewOreMetal": ore_metal, "NewOreGem": ore_gem, "NewOreCoal": ore_coal, "NewOreGlass": ore_glass, "NewFurnace": furnace, "NewAnvil": anvil, "Crucible": crucible,
         "RockGoldGood": gold_good_rock, "OreGoldGood": gold_good_ore, "RockGemGood": gem_rock, "OreGemGood": gem_good, "RockGlassRare": glass_rare_rock, "OreGlassRare": glass_rare}
MAP_SIZE = {name: 512 for name in ITEMS} | {"NewFurnace": 1024}
for _name in ITEMS:
    S.CAGE_OF[_name] = 0.02
