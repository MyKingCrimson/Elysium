"""What a player carries: a lump of every ore, a bar of every metal in its own casting, and the five cut gems.

Purpose: small models that look like the vein they came from. All of them share ONE set of pictures, so a full pack costs one texture.
Drawn four times too large (the painted edges need room); build_ores.py shrinks them by SMALL and brings each from its place on the grid back to 0.
Dependencies: ores.py (shapes and colours), painted.py. Public API: GOODS, ITEMS, MAP_SIZE, WORKSHOP, SMALL, spot.
"""
from __future__ import annotations

import math

from mathutils import Vector

import mining as M
import ores as O
import painted as P
import sculpt as S
from ores import CLEAR, METAL, STONE, cube, lump, solid_of, tusk
from painted import block, crystal, facet, low

WORKSHOP = S
S.HEAL = True
SMALL, STEP = 0.25, 24.0
MID = lambda co: -0.35 * co.z  # paler above, darker below


def spot(index: int) -> Vector:
    return Vector((STEP * (index % 6), STEP * (index // 6), 0))


def _chip(tone, at=(-1.2, 0.6, -0.7), half=(1.5, 1.2, 1.1), seed=5):
    return facet(STONE(tone), at, half, seed, 10, (10, 20, 30), 0.7, low(0, -2))


# --- lumps: about 1.2 studs in the hand -----------------------------------
def lumps() -> dict[str, list]:
    pale, dull = METAL("C6CDD6", 0.26, 0.45, 0.9, "~b0.12"), METAL("98A1AD", 0.34, 0.45, 0.85, "~b0.12")
    nail = "Paint#3E5468~r0.4~m0.4~e0.9~d0.8~i0.55"
    spike = lambda tone, x, way, r, tall, sides=4: solid_of(tone, (x, 0, -1.4), way, [(-0.2, 0.7 * r), (0.72 * tall, r), (tall, 0)], sides, 0.4, 0.7, 0.3)
    return {
        "Coal": [block("Paint#1F2027~r0.42~e0.3~d0.5", (0, 0, -0.8), (2.0, 1.5, 0.6), (4, 6, 8), (0.9, 0.9), 0.16, 3), block("Paint#2D2E38~r0.34~e0.42~d0.5", (0.2, 0.1, 0.3), (1.5, 1.2, 0.5), (4, 6, -14), (0.9, 0.9), 0.16, 5), block("Paint#1F2027~r0.42~e0.3~d0.5", (-0.4, 0.2, 1.2), (0.9, 0.8, 0.4), (4, 6, 20), (0.85, 0.85), 0.14, 8)],
        "Copper": [_chip("847F74"), lump(O.COPPER, (0.5, -0.2, 0.2), (1.4, 1.25, 1.5), 3, (14, 30, 10), 18), lump(O.COPPER_DARK, (-0.7, -0.9, -0.5), (0.9, 0.8, 0.8), 6, (0, 20, 0), 14)],
        "Iron": [_chip("7B7472"), *[block(t, (x, -0.1, h - 1.7), (0.36, 1.3, h), (0, 9, 4 * i), (0.95, 0.9), 0.14, 4 + i) for i, (t, x, h) in enumerate(((O.RUST_DARK, -0.6, 1.3), (O.RUST, 0.15, 1.75), (O.RAW, 0.62, 1.5), (O.RUST_DARK, 1.1, 1.1)))]],
        "Lead": [cube(METAL("6B727F", 0.6, 0.3, 0.55), (0, 0, 0), 1.35, (12, 14, 24), 3), cube(METAL("565C69", 0.65, 0.3, 0.45), (-1.2, -0.6, -0.8), 0.85, (-6, 12, 52), 5), cube(METAL("8B929E", 0.4, 0.45, 0.7), (1.1, -0.5, 1.0), 0.65, (12, 14, 24))],
        "Silver": [_chip("4B4B57", (0, 0.3, -1.0), (1.6, 1.2, 0.9)), tusk(pale, (0.2, 0, -1.2), (0, 0, 1), (2.4, -0.3, -1.4), 0.75, 4.0, 5, 5, 0.3, 0.8), tusk(dull, (-0.3, -0.3, -1.2), (-0.3, 0, 1), (-1.8, -0.3, -1.2), 0.6, 3.0, 5, 5, 0.6, 0.8), tusk(pale, (0.3, -0.6, -1.1), (0.4, -0.5, 1), (0.9, -0.6, -0.8), 0.42, 2.0, 5, 4)],
        "ColdIron": [_chip("5A6474", (0, 0.4, -1.1), (1.7, 1.2, 0.9)), spike(nail, 0.1, (0.05, 0, 1), 0.62, 4.0), spike(nail, -0.6, (-0.5, -0.1, 1), 0.5, 3.0), spike(nail, 0.8, (0.6, -0.2, 1), 0.48, 2.8), spike(nail, 0.2, (0.1, -0.8, 1), 0.4, 2.0)],
        "Gold": [lump(METAL("C8932E", 0.34, 0.5, 0.5), (0.1, 0, 0.1), (1.5, 1.2, 1.75), 33, (10, 34, 8), 19), lump(METAL("A87324", 0.4, 0.5, 0.45), (-0.9, -0.6, -0.8), (0.9, 0.75, 0.75), 6, (0, 20, 0), 14)],
        "Amethyst": [_chip("5B5769", (0, 0.4, -1.1), (1.7, 1.2, 0.9)), crystal(CLEAR("7A48B0"), (0, 0, -1.2), (-0.15, 0, 1), 0.8, 3.8, 6, 0.2, dark=0.7), crystal(CLEAR("6236A0"), (0.5, -0.2, -1.2), (0.6, -0.2, 1), 0.55, 2.7, 6, 0.6, dark=0.7), crystal(CLEAR("7A48B0"), (-0.5, -0.3, -1.2), (-0.8, -0.4, 1), 0.48, 2.2, 6, 0.1, dark=0.7)],
        "Sapphire": [solid_of(CLEAR("234EA8", 1), (-0.3, 0, -2.1), (0.25, 0, 1), [(0, 0), (1.5, 1.0), (2.5, 1.25), (3.3, 0.95), (4.6, 0)], 6, 0.3, 0.8), solid_of(CLEAR("18378A", 1), (0.7, -0.5, -1.6), (0.7, -0.3, 1), [(0, 0), (0.8, 0.6), (1.3, 0.75), (1.8, 0.55), (2.6, 0)], 6, 0.6, 0.8)],
        "Obsidian": [P.cut(facet(t, at, half, seed, 9, rot, 0.6, MID), Vector(at) + Vector((0, 0, 0.55 * half[2])), (0.7, -0.2, 1)) for t, at, half, seed, rot in (("Paint#16111F~r0.08~e0.8~d0.2", (0, 0, 0.2), (1.3, 0.7, 2.6), 5, (0, 14, 10)), ("Paint#281D3A~r0.08~e0.8~d0.2", (0.9, -0.4, -0.7), (0.8, 0.5, 1.6), 8, (0, 34, 30)))],
        "Emerald": [_chip("5B6258", (0, 0.4, -1.2), (1.7, 1.2, 0.8)), *[solid_of(f"Paint#{t}~r0.12~e1~d0.95", (x, 0, -1.4), (lx, ly, 1), [(-0.2, 0.86 * r), (h - 0.5 * r, r), (h - 0.25 * r, 0.84 * r)], 6, 0.5, 0.95, sl) for t, x, lx, ly, r, h, sl in (("1F7A48", 0, 0.05, 0, 0.95, 3.7, 0.5), ("14603A", 0.9, 0.5, -0.2, 0.62, 2.6, 0.5), ("14603A", -0.8, -0.45, -0.2, 0.62, 2.4, -0.5))]],
        "Ruby": [solid_of(f"Paint#{t}~r0.12~e0.9~d0.95", at, way, [(0, 0.88 * r), (0.2, r), (0.45, r), (0.62, 0.84 * r)], 6, 0.5, by_height=low(1.6, -2.6)) for t, at, way, r in (("8E1428", (0, 0.2, 0.4), (0.1, -1, 0.35), 1.75), ("6B0E20", (-0.9, -0.4, -0.5), (-0.6, -1, 0.6), 1.2), ("8E1428", (0.9, -0.5, -0.7), (0.5, -1, 0.6), 1.15))],
        "Platinum": [block(METAL(t, 0.26, 0.45, 1), (x, y, h / 2 - 1.6), (0.72, 0.72, h / 2), (0, 6, 20), (0.97, 0.97), 0.06, 0, low(0, -1.8)) for t, x, y, h in (("D2D3CE", 0, 0, 3.8), ("B3B5B3", 1.25, 0.46, 2.9), ("8C9092", 0.8, -0.9, 2.1), ("D2D3CE", -0.5, -1.35, 1.5), ("B3B5B3", -1.25, -0.46, 2.5))],
        "Diamond": [solid_of("Paint#8FB9CB~r0.05~e1~d0.85~i0.6", (-0.2, 0, -2.0), (0.2, -0.1, 1), [(0, 0.2), (1.85, 1.75), (2.2, 1.7), (3.9, 0.2)], 8, 0.55, 0.85, star=0.8), solid_of("Paint#6C9CB4~r0.05~e1~d0.85~i0.6", (1.5, -0.9, -1.9), (0.3, 0, 1), [(0, 0.1), (0.75, 0.75), (0.9, 0.72), (1.6, 0.1)], 8, 0.2, 0.85, star=0.8)],
        "Mithral": [_chip("4D5666", (-0.4, 0.4, -1.2), (1.6, 1.1, 0.8)), *[P.blade(f"Paint#{t}~r0.18~m0.4~e1~d0.8~i0.35", (x, y, -1.5), (lx, 0, 1), (1.5, -0.3, -0.5), w, 0.3, h, 5, 0.8) for t, x, y, lx, w, h in (("BBDCE8", 0, 0.1, -0.15, 0.75, 4.0), ("97C2D6", -0.7, 0, -0.4, 0.62, 3.2), ("97C2D6", 0.7, -0.3, 0.1, 0.55, 2.5))]],
        "Adamante": [facet("Paint#3E6B4E~r0.28~m0.45~e1~d0.8", (0, 0, -0.5), (1.6, 1.4, 1.3), 4, 10, (0, 10, 0), 0.8, low(0.3, -2)), facet("Paint#2F5640~r0.32~m0.45~e1~d0.8", (0.35, 0, 0.8), (1.1, 1.0, 1.0), 9, 9, (0, 24, 20), 0.7, low(1.2, -0.4)), tusk("Paint#3E6B4E~r0.28~m0.45~e1~d0.8", (0.55, 0, 1.2), (0.3, 0, 1), (0.9, 0, -0.2), 0.62, 1.7, 5, 3)],
        "GlacialObsidian": [P.sheet(M.ICE, (x, y, -1.9), ln, 80, w, h, 0.5, 100 + i, 0, 0.15, 0.7) for i, (x, y, ln, w, h) in enumerate(((-0.7, 0.4, -10, 0.95, 4.4), (0.3, -0.2, 4, 0.8, 3.2), (1.1, -0.8, 14, 0.6, 2.2)))],
    }


# --- bars: 1.5 long, each metal cast or forged its own way ----------------
def bars() -> dict[str, list]:
    slab = lambda tone, half, taper=(0.8, 0.88), at=(0, 0, 0), rot=(0, 0, 0), chip=0.05, seed=0: block(tone, at, half, rot, taper, chip, seed, MID)
    bar_of = lambda tone, rings, sides, spin=0.0, squash=1.0: solid_of(tone, (0, 0, 0), (0, 1, 0), rings, sides, spin, squash=squash, by_height=MID)
    wedge = lambda tone, x, y, z, turn=0: P._piece(P._hull([Vector((x + a * math.cos(turn) - b * math.sin(turn), y + a * math.sin(turn) + b * math.cos(turn), z + c)) for a, b, c in ((-0.2, 0.3, 0), (0.2, 0.3, 0), (0, -0.6, 0), (0, 0.14, 0.07))], 1), tone)
    gold, dark = METAL("C8932E", 0.3, 0.5, 0.8), METAL("7C5215", 0.5, 0.4, 0)
    steel, steel2 = METAL("868D95", 0.3, 0.55, 0.9), METAL("6C727B", 0.34, 0.55, 0.9)
    crimson, crimson2 = METAL("7A2228", 0.32, 0.5, 0.9), METAL("3E1A20", 0.4, 0.5, 0.7)
    green = METAL("4F8A66", 0.26, 0.5, 1)
    hide = [Vector((sx * x, sy * y, z)) for sx in (-1, 1) for sy in (-1, 1) for x, y in ((1.0, 2.0),) for z in (-0.3, 0.3)]
    return {
        "Copper": [P._piece(P._hull(hide, 1), O.COPPER, MID)] + [P._piece(P._hull([Vector((sx * a, sy * b, z)) for a, b in ((0.7, 1.4), (0.85, 2.0), (1.0, 1.2), (1.75, 2.75), (1.3, 2.95)) for z in (-0.28, 0.28)], 1), O.COPPER_DARK, MID) for sx in (-1, 1) for sy in (-1, 1)],  # an ox hide, as copper was once traded
        "Lead": [bar_of(METAL("6B727F", 0.6, 0.3, 0.55), [(-2.7, 0.9), (-2.2, 1.35), (2.2, 1.35), (2.7, 0.9)], 8, 0.39, 0.62)],  # a fat pig, poured into sand
        "Iron": [slab(O.RAW, (0.55, 2.8, 0.42), (0.9, 0.96), (-0.6, 0, 0), (0, 0, 2), 0.16, 3), slab(METAL("4A4C55", 0.5, 0.5, 0.7), (0.55, 2.7, 0.42), (0.9, 0.96), (0.62, 0.05, 0.02), (0, 4, -3), 0.16, 7)],  # two hammered billets
        "Silver": [solid_of(METAL("C6CDD6", 0.24, 0.45, 0.9), (0, 0, 0), (0, 0, 1), [(-0.5, 1.9), (0.1, 2.1), (0.45, 1.7)], 10, by_height=MID), solid_of(METAL("98A1AD", 0.3, 0.45, 0.8), (0, 0, 0.42), (0, 0, 1), [(0, 1.2), (0.16, 1.05)], 10, by_height=MID)],  # a round cake, cooled in the crucible
        "Steel": [slab(steel2, (1.35, 2.7, 0.24), (0.95, 0.97), (0, 0, -0.3)), slab(steel, (1.25, 2.5, 0.24), (0.95, 0.97), (0, 0, 0.18)), slab(METAL("3B3D46", 0.42, 0.55, 0.5), (1.42, 0.26, 0.6), (0.94, 1), (0, 0, -0.05))],  # folded and strapped
        "ColdIron": [bar_of("Paint#3E5468~r0.4~m0.4~e0.9~d0.8~i0.55", [(-3.0, 0), (-1.9, 0.9), (1.9, 0.9), (3.0, 0)], 4, 0, 0.75)],
        "Gold": [slab(gold, (1.4, 2.8, 0.55), (0.74, 0.86))] + [wedge(dark, x, 0, 0.56) for x in (-0.55, 0, 0.55)],
        "Electrum": [slab(METAL("D3BC62", 0.26, 0.5, 0.9), (1.4, 1.4, 0.5), (0.76, 0.96), (0, -1.38, 0)), slab(METAL("BFC0B4", 0.26, 0.5, 0.9), (1.4, 1.4, 0.5), (0.76, 0.96), (0, 1.38, 0))],
        "CrimsonSteel": [slab(crimson if i % 2 == 0 else crimson2, (1.3 - 0.12 * i, 2.7 - 0.1 * i, 0.17), (0.97, 0.98), (0, 0, -0.5 + 0.32 * i), (0, 0, 3 * (i % 2))) for i in range(4)],  # layer on layer
        "Platinum": [slab(METAL("B3B5B3", 0.28, 0.45, 1), (1.45, 2.7, 0.22), (0.98, 0.99), (0, 0, -0.32)), slab(METAL("D2D3CE", 0.24, 0.45, 1), (1.1, 2.1, 0.22), (0.98, 0.99), (0, 0, 0.08)), slab(METAL("B3B5B3", 0.28, 0.45, 1), (0.7, 1.4, 0.2), (0.98, 0.99), (0, 0, 0.46))],
        "Mithral": [bar_of("Paint#BBDCE8~r0.18~m0.4~e1~d0.8~i0.35", [(-3.2, 0), (-1.2, 0.95), (0.6, 1.15), (3.2, 0)], 6, 0, 0.42)],  # drawn out like a leaf, it needs no weight
        "Adamante": [bar_of("Paint#3E6B4E~r0.28~m0.45~e1~d0.8", [(-2.6, 0.95), (-2.3, 1.15), (2.3, 1.15), (2.6, 0.95)], 6, 0, 0.8)],
        "Adamantine": [bar_of(green, [(-2.7, 0.55), (-2.0, 1.15), (2.0, 1.15), (2.7, 0.55)], 6, 0, 0.8)] + [solid_of(METAL("C6CDD6", 0.24, 0.45, 0.9), (0, y, 0), (0, 1, 0), [(-0.16, 1.24), (0.16, 1.24)], 6, 0, squash=0.8, by_height=MID) for y in (-1.3, 1.3)],
        "GlacialObsidian": [facet(M.ICE, (0, 0, 0), (1.3, 2.9, 0.62), 12, 13, (0, 0, 0), 0.8, MID, squash=0.3)],
    }


def gems() -> dict[str, list]:
    """Cut stones, table up; every one cut to suit its colour."""
    def cut(tone, outline, depth=1.5, table=0.58, crown=0.55):
        points = [Vector((x * k, y * k, z)) for k, z in ((1, 0), (1, 0.12), (table, crown)) for x, y in outline] + [Vector((0.12 * x, 0.12 * y, -depth)) for x, y in outline]
        return [P._piece(P._hull(points, 2), f"Paint#{tone}~r0.05~e1~d0.7", lambda co: -co.z * 0.55)]
    ring = lambda n, a=1.0, b=1.0, spin=0.0: [(1.3 * a * math.cos(2 * math.pi * i / n + spin), 1.3 * b * math.sin(2 * math.pi * i / n + spin)) for i in range(n)]
    pear = [(x * (1 - 0.30 * (y > 0) * y), y * 1.25) for x, y in ring(10, 1, 1, math.pi / 2)]
    return {"Amethyst": cut("7A48B0", pear), "Sapphire": cut("234EA8", ring(10, 1.0, 1.25)), "Emerald": cut("1F7A48", [(sx * x, sy * y) for sx in (-1, 1) for sy in (-1, 1) for x, y in ((1.05, 1.0), (0.7, 1.45))], 1.2, 0.66), "Ruby": cut("8E1428", ring(6, 1.05, 1.05, 0.52), 1.4, 0.6), "Diamond": cut("8FB9CB", ring(12), 1.6, 0.55, 0.6)}


def GOODS() -> dict[str, list]:
    return {"Lump" + k: v for k, v in lumps().items()} | {"Bar" + k: v for k, v in bars().items()} | {"Cut" + k: v for k, v in gems().items()}


def every() -> list:
    return [O.shifted(O.on(parts, name), spot(i)) for i, (name, parts) in enumerate(GOODS().items())]


ITEMS = {"OreGoods": every}
MAP_SIZE = {"OreGoods": 1024}
S.CAGE_OF["OreGoods"] = 0.02
