"""Ore veins, furnace and anvil in the painted look: every ore known by its outline alone.

Purpose: METAL splits its boulder and stands in the gap, GEM bursts out as a leaning fan, COAL lies in black steps,
GLASS rises in thin blades like a frozen wave. In studs, on z = 0, front = -Y. "_Tint" meshes are coloured by the game,
"_Glow" meshes are neon. Dependencies: painted.py. Public API: ITEMS, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import math

import numpy as np
from mathutils import Vector

import painted as P
import sculpt as S
from painted import block, blade, crystal, facet, low

WORKSHOP = S
S.HEAL = True
ROCK, ROCK_DARK, ROCK_WARM = "Paint#8D92A2~r0.9~e0.62~d0.75", "Paint#727890~r0.9~e0.62~d0.75", "Paint#9E958A~r0.9~e0.62~d0.75"
NUGGET = "PaintTint~r0.42~m0.25~e0.95~d0.55"
GEM = "PaintTint~r0.16~e0.95~d0.9"
GLASS = "PaintTint~r0.1~e1~d0.88"
COAL, COAL_LIGHT = "Paint#23242C~r0.3~e0.38~d0.5", "Paint#30323D~r0.26~e0.45~d0.5"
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
STONES = ("Paint#A08F7C~r0.92~e0.62", "Paint#85786E~r0.92~e0.62", "Paint#B29C80~r0.92~e0.62", "Paint#746E72~r0.92~e0.62")
SOOT = "Paint#2C2523~r0.95~e0.15"
BAND, BRIGHT = "Paint#3B3D46~r0.42~m0.55~e0.5", "Paint#8B909C~r0.3~m0.6~e0.65"
WOOD, WOOD_DARK, HIDE = "Paint#8A5E3A~r0.8~e0.4~g", "Paint#5E3E28~r0.8~e0.4~g", "Paint#6E3F2A~r0.75~e0.35"
EMBER = "Glow#FF7A1E@Glow"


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


def _wedge(at, size: float, turn: float, family: str) -> list:
    """One stroke of the old writing: a triangle head and a tail, pressed in and glowing."""
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    spot = lambda u, w, d: Vector((at[0] + size * (u * c - w * s), at[1] + d, at[2] + size * (u * s + w * c)))
    points = [spot(u, w, d) for d in (0.0, 0.08) for u, w in ((-0.32, 0.5), (0.32, 0.5), (0.0, -0.7))]
    return P._piece(P._hull(points, 3), family)


def furnace():
    """A squat, broad-shouldered furnace: deep arched hearth, iron girdle, crooked stack, bellows and a pouring lip."""
    parts = [block(STONES[3], (0, 0, 0.32), (3.35, 3.3, 0.36), chip=0.2, seed=3, taper=(0.95, 0.95), root=low(0.9, -0.6))]
    parts += _course(1.25, 1.15, (3.05, 3.0), 3, 11, (1.75,)) + _course(2.45, 1.2, (3.1, 3.05), 4, 12, (1.75,)) + _course(3.6, 1.05, (3.05, 3.0), 3, 13, (1.4,))
    parts += _course(4.8, 1.25, (3.0, 2.95), 3, 14)
    parts += [block(STONES[1], (0, 0.05, 5.95), (2.85, 2.8, 0.45), (0, 0, 0), (0.8, 0.8), 0.12, 15), block(STONES[0], (0, 0.15, 6.7), (2.2, 2.15, 0.42), (0, 0, 3), (0.86, 0.86), 0.18, 16)]
    parts.append(block(SOOT, (0, 0.9, 3.3), (2.35, 1.6, 3.0)))
    parts += [block(SOOT, (s * 2.1, -1.4, 2.2), (0.25, 1.1, 1.7)) for s in (-1, 1)] + [block(SOOT, (0, -1.4, 4.5), (2.2, 1.2, 0.35))]
    for i in range(7):  # the arch: seven heavy wedges, the keystone standing proud
        key, gap = i == 3, 1.1
        a, b = math.radians(180 * i / 7 + gap), math.radians(180 * (i + 1) / 7 - gap)
        front, outer = -3.42 - 0.24 * key, 2.55 + 0.42 * key + 0.1 * (i % 2)
        points = [Vector((r * math.cos(q), y, 1.85 + r * math.sin(q))) for q in (a, b) for r in (1.52 - 0.12 * key, outer) for y in (front, -2.3)]
        parts.append(P._piece(P._hull(points, 3), STONES[2] if key else STONES[i % 2]))
    parts += [block(STONES[i], (s * 2.03, -2.9, 1.27), (0.52, 0.5, 0.57), chip=0.1, seed=71 + s) for i, s in ((0, -1), (1, 1))]
    parts.append(_wedge((0.0, -3.7, 3.88), 0.62, 0, EMBER))
    for y in (-1, 1):  # the iron girdle, as thick as a fist
        parts += [block(BAND, (0, y * 2.86, 5.42), (3.06, 0.2, 0.25), chip=0.03), block(BAND, (y * 2.9, 0, 5.42), (0.2, 3.0, 0.25), chip=0.03)]
        parts += [block(BRIGHT, (x, y * 3.08, 5.42), (0.16, 0.16, 0.07), (90 * y, 0, 0), (0.5, 0.5), 0.01) for x in (-2.3, -0.8, 0.8, 2.3)]
    for z, half, off, turn, seed in ((7.35, 1.5, (0.0, 0.3), 4, 21), (8.75, 1.28, (0.12, 0.36), -7, 22), (10.1, 1.1, (0.34, 0.4), 9, 23), (11.4, 0.98, (0.62, 0.42), -4, 24)):
        parts.append(block(STONES[seed % 4], (off[0], off[1], z), (half, half, 0.78), (0, 4, turn), (0.88, 0.88), 0.2, seed))
    parts += [block(BAND, (0.24, 0.38, 9.42), (1.24, 1.24, 0.13), (0, 4, 0), chip=0.03), block(STONES[2], (0.82, 0.42, 12.3), (1.28, 1.28, 0.24), (0, 5, 8), chip=0.16, seed=26), block(EMBER, (0.85, 0.42, 12.56), (0.68, 0.68, 0.04), (0, 5, 8))]
    rng = np.random.default_rng(3)
    for i in range(8):
        parts.append(facet(COAL, (rng.uniform(-1.3, 1.3), rng.uniform(-2.5, -1.2), 0.98), (0.42, 0.38, 0.32), 80 + i, 8))
    parts.append(facet(EMBER, (0, -1.5, 0.88), (1.5, 1.2, 0.34), 7, 9))
    parts.append(block("Paint#FF5A14~r1~e0~d1", (0, -0.75, 2.5), (1.9, 0.1, 1.7), root=lambda co: (co.z - 1.1) / 2.2))  # the back wall, lit from below
    # the pouring lip: a stone gutter with metal in it
    parts += [block(STONES[1], (s * 0.52, -3.75, 0.92), (0.2, 0.75, 0.3), (-8, 0, 0), chip=0.08, seed=33 + s) for s in (-1, 1)] + [block(STONES[3], (0, -3.7, 0.72), (0.5, 0.75, 0.2), (-8, 0, 0)), block(EMBER, (0, -3.72, 0.95), (0.34, 0.78, 0.05), (-8, 0, 0))]
    # the bellows on the right
    parts += [block(WOOD, (4.15, 0.2, 2.5), (0.13, 1.0, 1.15), (0, 14, 0), (0.6, 0.5), 0.05, 41), block(WOOD, (3.35, 0.2, 2.4), (0.13, 1.0, 1.15), (0, -6, 0), (0.6, 0.5), 0.05, 42)]
    parts += [block(HIDE, (3.72, 0.2, 1.75 + 0.42 * i), (0.36 + 0.05 * i, 0.9 - 0.12 * i, 0.19), (0, 4, 0), (0.86, 0.9), 0.03) for i in range(4)]
    parts += [block(BAND, (3.55, 0.2, 1.15), (0.5, 0.26, 0.2), chip=0.03), block(WOOD_DARK, (4.45, 0.2, 4.1), (0.12, 0.12, 0.75), (0, 14, 0), chip=0.02)]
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
    # the hammer, leaning on the stump
    parts += [block(WOOD, (-1.75, -0.75, 1.2), (0.12, 0.12, 1.3), (-8, 22, 0), chip=0.02), block(BAND, (-2.22, -0.92, 0.3), (0.34, 0.66, 0.34), (-8, 22, 12), chip=0.1, seed=17)]
    return parts


ITEMS = {"RockSplit": rock_split, "RockBurst": rock_burst, "RockLedge": rock_ledge, "NewOreMetal": ore_metal, "NewOreGem": ore_gem, "NewOreCoal": ore_coal, "NewOreGlass": ore_glass, "NewFurnace": furnace, "NewAnvil": anvil}
MAP_SIZE = {name: 512 for name in ITEMS} | {"NewFurnace": 1024}
for _name in ITEMS:
    S.CAGE_OF[_name] = 0.02
