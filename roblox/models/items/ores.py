"""Every ore as a vein a player can tell by its outline alone, whole and broken.

Purpose: one model per ore (user, Dec 30: bolder look, "more wauw"), ranked by rarity: common about 5 studs, good 7 to 9, rare up to 11, the rarest 14 to 18.
Studs, origin in the middle of the foot, front = -Y; the lowest half stud goes into the ground. Meshes of a vein: the stone (no suffix),
three pieces of ore "_A" (falls first), "_B", "_C", the light in the gap "_Glow", the cracks "_Crack" (dark, then lit) and "_Broken", what stays behind.
Dependencies: painted.py, sculpt.py, mining.py (approved shapes). Public API: VEINS, ITEMS, GLOW_COLOR, MAP_SIZE, WORKSHOP, APART.
"""
from __future__ import annotations

import json
import math
from functools import partial

import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import forge
import mining as M
import painted as P
import sculpt as S
from painted import block, blade, crystal, facet, low

WORKSHOP = S
S.HEAL = True
APART = 60.0  # "_Broken" and "_Crack" are baked this far aside, so they throw no shade on the whole vein; build_ores.py puts them back
GROUND = low(1.3, -0.5)
LIGHT = "Glow#FFFFFF"

STONE = lambda hexa, more="": f"Paint#{hexa}~r0.92~e0.4~d0.8~t1{more}"
METAL = lambda hexa, r=0.45, m=0.35, e=0.7, more="": f"Paint#{hexa}~r{r}~m{m}~e{e}~d0.8{more}"
CLEAR = lambda hexa, e=0.85: f"Paint#{hexa}~r0.14~e{e}~d0.9"


# --------------------------------------------------------------------------
# Shapes only ores need
# --------------------------------------------------------------------------
def on(parts, mesh: str) -> list:
    """Files the parts under one mesh of the vein."""
    for o in S._flat(parts):
        o["families"] = json.dumps([f.partition("@")[0] + "@" + mesh for f in json.loads(o["families"])])
    return parts


def rocks(rows, root=GROUND) -> list:
    return [facet(family, at, half, seed, 12, rot, 0.55, root if at[2] < 1.5 else low(2.6, -0.8), squash=0.3) for at, half, seed, rot, family in rows]


def lump(family: str, at, half, seed: int, rot=(0, 0, 0), planes: int = 17) -> list:
    """Grown metal: heavy and knuckled, more sides than a stone, none of them large."""
    return facet(family + "~b0.24~h0.7", at, half, seed, planes, rot, 0.82, low(at[2] - 0.05 * half[2], at[2] - 1.5 * half[2]), squash=0.42)


def tusk(family: str, at, way, bend, radius: float, tall: float, sides: int = 5, steps: int = 5, spin: float = 0.0, flat: float = 1.0, end: float = 0.0, dark: float = 0.5, fat: float = 0.25) -> list:
    """A curved horn: way = where it starts, bend = how far its tip hangs over, flat = how thin across the bend, end = how thick the broken tip is."""
    way, bend = Vector(way).normalized(), Vector(bend)
    across = way.cross(bend).normalized() if bend.length > 1e-3 else way.orthogonal().normalized()
    start, bm, rows, level = Vector(at), bmesh.new(), [], {}
    for i in range(steps + 1):
        t = i / steps
        centre = start + way * tall * (t * 1.06 - 0.06) + bend * t ** 2.2
        ahead = (way * tall + bend * 2.2 * t ** 1.2).normalized()
        out = across.cross(ahead).normalized()
        r = radius * ((0.8 + fat * math.sin(math.pi * min(1.0, 1.7 * t))) * (1 - t ** 2.2) + end * t ** 2.2)
        count = 1 if i == steps and end == 0 else sides
        ring = []
        for j in range(count):
            a = 2 * math.pi * j / sides + spin
            v = bm.verts.new(centre + (across * math.cos(a) * r + out * math.sin(a) * r * flat if count > 1 else Vector()))
            level[tuple(round(c, 3) for c in v.co)] = 1 - t / dark
            ring.append(v)
        rows.append(ring)
    for a, b in zip(rows, rows[1:]):
        for j in range(sides):
            k = (j + 1) % sides
            if len(b) == 1:
                bm.faces.new((a[j], a[k], b[0]))
            else:
                bm.faces.new((a[j], a[k], b[k], b[j]))
    bm.faces.new(rows[0][::-1])
    if end:
        bm.faces.new(rows[-1])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    return P._piece(bm, family, lambda co: level.get(tuple(round(c, 3) for c in co), 0.0))


def solid_of(family: str, at, way, rings, sides: int = 6, spin: float = 0.0, dark: float = 0.5, slant: float = 0.0, squash: float = 1.0, by_height=None, star: float = 1.0) -> list:
    """Any crystal given by its rings (height, radius); slant = the top leans over that much."""
    move, tall = Matrix.Translation(at) @ P.aim(way), rings[-1][0]
    points = []
    for k, (z, r) in enumerate(rings):
        for j in range(sides if r > 0.01 else 1):
            a = 2 * math.pi * j / sides + spin
            r = rings[k][1] * (star if j % 2 else 1.0)
            points.append((r * math.cos(a), r * squash * math.sin(a), z + (slant * r * math.cos(a) if k >= len(rings) - 2 else 0)))
    back = move.inverted()
    return P._piece(P._hull([move @ Vector(p) for p in points], 3), family, by_height or (lambda co: 1 - (back @ co).z / (tall * dark)))


def cube(family: str, at, half: float, rot, seed: int = 0, tall: float = 1.0) -> list:
    return block(family, at, (half, half, half * tall), rot, (0.97, 0.97), 0.1 * half, seed, low(at[2], at[2] - 1.9 * half))


def seams(onto, runs, wide: float = 0.11) -> list:
    """Jagged cracks laid on the pieces: (angle, sideways, height, [(sideways, up) steps]); angle 0 = seen from the front."""
    trees = [BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons]) for o in S._flat(onto) if o["layer"] == "lo"]
    bm = bmesh.new()
    for angle, u, z, path in runs:
        turn = Matrix.Rotation(math.radians(angle), 3, "Z")
        into, side = turn @ Vector((0, 1, 0)), turn @ Vector((1, 0, 0))

        def hit(u_, z_):
            found = [h for h in (t.ray_cast(side * u_ + Vector((0, 0, z_)) - into * 40, into, 80) for t in trees) if h[0]]
            return min(found, key=lambda h: h[3])[:2] if found else None
        spots = [hit(u, z)]
        for du, dz in path:
            spots += [hit(u + du * k, z + dz * k) for k in (0.5, 1.0)]
            u, z = u + du, z + dz
        total = len(spots)
        for i, (a, b) in enumerate(zip(spots, spots[1:])):
            if not a or not b or not 0.02 < (a[0] - b[0]).length < 1.6:
                continue
            run = b[0] - a[0]
            sa, sb = run.cross(a[1]).normalized(), run.cross(b[1]).normalized()
            wa, wb = (wide * (1 - q / total) ** 0.7 + 0.02 for q in (i, i + 1))
            bm.faces.new([bm.verts.new(p) for p in (a[0] + a[1] * 0.07 - sa * wa, a[0] + a[1] * 0.07 + sa * wa, b[0] + b[1] * 0.07 + sb * wb, b[0] + b[1] * 0.07 - sb * wb)])
    bmesh.ops.triangulate(bm, faces=bm.faces)
    return S.solid(forge._object("Crack", bm, LIGHT), 0.15)


def splits(ore, tall: float, spare: bool = False, speck: float = 0.12) -> list:
    """Cracks that climb the biggest pieces: they start wide at the foot, run round the edges and end as a hair. Two on the first piece, one on the others.
    spare = none on "A": it falls first, and a crack left behind would hang in the air."""
    trees = {}
    for k in "ABC":
        for o in S._flat(ore[k]):
            if o["layer"] == "lo":
                trees[o.name] = (k, o, BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices], [tuple(q.vertices) for q in o.data.polygons]))
    bm, wide = bmesh.new(), 0.09 + 0.011 * tall
    def middles(points):
        lo, hi = min(q.z for q in points), max(q.z for q in points)
        mean = lambda some: sum(some, Vector()) / max(1, len(some))
        return max(lo, 0.25), hi, mean([q for q in points if q.z <= (lo + hi) / 2]), mean([q for q in points if q.z > (lo + hi) / 2])
    plan = (("A", ((-0.35, 1), (0, -1))), ("B", ((0.2, 1), (-0.8, 1))), ("C", ((-0.1, -1), (0.6, -1))))
    if spare and not any(t[0] == "A" and "snapped" in t[1] for t in trees.values()):
        plan = plan[1:]
    for k, runs in plan:
        mine = sorted((t for t in trees.values() if t[0] == k and not (k == "B" and "snapped" in t[1])), key=lambda t: -t[1].dimensions.length)
        fork = 0.0
        for n, (start, way) in enumerate(runs):
            if k != "A" and n >= len(mine):
                continue
            whole = [mine[0 if k == "A" else n]]
            if "snapped" in whole[0][1]:  # the point and its foot are one crystal until it breaks
                whole = [t for t in trees.values() if "snapped" in t[1]]
            lo, hi, foot, head = middles([v.co for t in whole for v in t[1].data.vertices])
            others = [q[2] for q in trees.values() if q not in whole]
            out = Vector((math.sin(start), -math.cos(start), 0))
            for i in range(20):  # begin where the piece comes out from behind its neighbours
                z = lo + (hi - lo) * i / 20
                axis = foot + (head - foot) * ((z - foot.z) / max(0.1, head.z - foot.z))
                axis.z = z
                far = min((h[3] for h in (q[2].ray_cast(axis + out * 30, -out, 60) for q in whole) if h[0]), default=99)
                if not any(h[0] and h[3] < far - 0.05 for h in (q.ray_cast(axis + out * 30, -out, 60) for q in others)):
                    lo = z
                    break
            length, first = (hi - lo) * (0.78 if n == 0 else 0.62), 0
            rng, hits = np.random.default_rng(int(97 * tall) + n + ord(k)), []
            steps, kinks = 30, 7
            swing = np.interp(np.linspace(0, kinks, steps), range(kinks + 1), [0] + [((-1) ** j) * rng.uniform(0.10, 0.28) for j in range(kinks)])
            if k == "A" and n:  # a branch: leaves the first crack a third of the way up
                first = 11
                start = fork
            for i in range(steps):
                t = i / (steps - 1)
                z = lo + length * t
                axis = foot + (head - foot) * ((z - foot.z) / max(0.1, head.z - foot.z))
                a = -math.pi / 2 + start + way * (0.75 * t if not first else 0.12 * (i - first)) + swing[i] * (1 if not first else 0.5)
                if n == 0 and i == 11:
                    fork = a + math.pi / 2
                out = Vector((math.cos(a), math.sin(a), 0))
                axis.z = z
                reached = [h for h in (q[2].ray_cast(axis + out * 30, -out, 60) for q in whole) if h[0]]
                hit = min(reached, key=lambda h: h[3]) if reached else None
                hidden = hit and any(h[0] and h[3] < hit[3] - 0.05 for q in trees.values() if q not in whole for h in [q[2].ray_cast(axis + out * 30, -out, 60)])
                hits.append((hit[0], hit[1], t) if hit and not hidden and i >= first else None)
            keep = [h for i, h in enumerate(hits) if h and (i in (0, steps - 1) or not hits[i - 1] or not hits[min(i + 1, steps - 1)] or (h[1] - hits[i - 1][1]).length > 0.1 or (h[1] - hits[min(i + 1, steps - 1)][1]).length > 0.1 or i % 4 == 0)]
            runs_, at_ = [], 0  # a crack that shows only as a speck is left out
            for i in range(1, len(keep) + 1):
                if i == len(keep) or (keep[i][0] - keep[i - 1][0]).length >= 0.3 * (hi - lo) + 0.4:
                    runs_.append(keep[at_:i])
                    at_ = i
            for p_, q_ in (pair for some in runs_ if not spare or sum((b[0] - a[0]).length for a, b in zip(some, some[1:])) > speck * tall for pair in zip(some, some[1:])):
                run = q_[0] - p_[0]
                if run.length <= 0.02:
                    continue
                row = []
                for h in (p_, q_):
                    side = run.cross(h[1]).normalized() * (wide * (1 - 0.45 * n) * (1 - h[2]) ** 1.2 + 0.018)
                    row += [h[0] + h[1] * 0.07 - side, h[0] + h[1] * 0.07 + side]
                near = lambda t: t[2].find_nearest(sum(row, Vector()) / 4)[3]
                if spare and min(trees.values(), key=near)[0] == "A":
                    continue
                bm.faces.new([bm.verts.new(c) for c in (row[0], row[1], row[3], row[2])])
    if not bm.faces and speck:  # nothing but thin threads: then short cracks have to do
        return splits(ore, tall, spare, 0.0)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    return S.solid(forge._object("Crack", bm, LIGHT), 0.15)


def snap(piece: list, make, at: float, slant=(0.55, -0.15)) -> tuple[list, list]:
    """One crystal in two: what flies off (the point) and what stays standing. make() draws the same crystal once more."""
    points = [v.co for o in S._flat(piece) for v in o.data.vertices]
    lo, hi = min(q.z for q in points), max(q.z for q in points)
    z = lo + (hi - lo) * at
    ring = [q for q in points if q.z > z] or points
    middle = sum((q for q in points), Vector()) / len(points)
    top = sum(ring, Vector()) / len(ring)
    where = middle.lerp(top, 0.5)
    where.z = z
    plane = Vector((slant[0], slant[1], 1))
    tip, foot = P.cut(piece, where, -plane), P.cut(make(), where, plane)
    for o in S._flat([tip, foot]):
        o["snapped"] = True
    return tip, foot


def shifted(parts, by=(APART, 0, 0)) -> list:
    for o in S._flat(parts):
        o.data.transform(Matrix.Translation(by))
    return parts


# --------------------------------------------------------------------------
# The veins. Each returns stone, three pieces of ore, the light, and where it cracks
# --------------------------------------------------------------------------
def coal():
    """Black steps: a tilted seam that stands out of the wall. Heavy slabs, snapped across."""
    black, grey = "Paint#1F2027~r0.42~e0.3~d0.5", "Paint#2D2E38~r0.34~e0.42~d0.5"
    stone = rocks([((1.0, 1.3, 1.0), (1.9, 1.1, 2.4), 41, (12, 10, 6), STONE("7E7A80")), ((-1.9, 0.9, 0.3), (1.0, 1.1, 1.4), 44, (4, -18, 10), STONE("67656E")), ((2.3, -0.9, -0.1), (0.75, 0.7, 0.62), 47, (0, 10, 40), STONE("8C837A"))])
    rows = [(0.2, 0.5, [(-1.1, -0.6, 1.0, 1.2, 4), (0.95, -0.4, 0.92, 1.3, -5)], "C"), (1.12, 0.4, [(-0.7, -0.2, 1.2, 1.0, -4), (1.15, 0.0, 0.56, 0.9, 12)], "B"), (1.95, 0.42, [(-1.1, 0.3, 0.68, 0.8, 8), (0.4, 0.05, 0.76, 1.0, -7)], "A"), (2.75, 0.36, [(-0.2, 0.45, 0.92, 0.68, 10)], "A")]
    ore, n = {"A": [], "B": [], "C": []}, 0
    for z, half, chunks, mesh in rows:
        for x, y, w, d, turn in chunks:
            n += 1
            ore[mesh].append(block(black if n % 2 else grey, (x + 0.12 * z, y, z - 0.2 * x), (w, d, half), (-5, 11, turn), (0.93, 0.9), 0.24, 50 + n, lambda co: (1.0 - co.z) / 1.6))
    ore["C"] += [block(grey, (-2.0, -1.5, 0.1), (0.46, 0.4, 0.42), (14, 18, 30), (0.8, 0.85), 0.16, 61), block(black, (1.6, -1.95, 0.05), (0.5, 0.42, 0.34), (0, -14, 65), (0.8, 0.85), 0.16, 63)]
    return stone, ore, [facet(LIGHT, (0.1, -0.1, 1.55), (1.0, 0.8, 0.12), 2, 9)], [(0, -0.9, 2.5, [(0.4, -0.5), (-0.2, -0.6), (0.5, -0.6)]), (15, 0.9, 1.9, [(-0.3, -0.5), (0.3, -0.7)]), (150, 0, 3, [(0.2, -0.8), (0.3, -0.6)])]


COPPER, COPPER_DARK = METAL("B4633C", 0.46, 0.35, 0.4), METAL("96492E", 0.5, 0.35, 0.35)


RUST, RUST_DARK, RAW = "Paint#8A4A34~r0.85~e0.5~t0.5", "Paint#62352A~r0.85~e0.45~t0.5", METAL("5C5F68", 0.42, 0.5, 0.8)


def copper():
    """A split boulder, dented lumps of copper wedged in the gap; the stone beside it has gone green."""
    green = STONE("847F74", "~v0.75")
    stone = rocks([((-1.45, 0.5, 1.3), (1.35, 1.9, 2.6), 4, (6, -15, 14), STONE("85807C")), ((1.65, 0.5, 0.85), (1.25, 1.8, 1.95), 19, (-4, 20, -16), green), ((-2.1, -1.6, 0.0), (0.92, 0.78, 0.8), 12, (0, 12, 30), green), ((1.95, -1.5, -0.1), (1.0, 0.7, 0.66), 15, (0, 14, -20), STONE("948676"))])
    ore = {"A": [lump(COPPER, (0.1, 0.35, 2.55), (1.08, 1.05, 1.25), 3, (14, 16, 10), 20), lump(COPPER_DARK, (1.02, -0.2, 1.95), (0.58, 0.6, 0.66), 11, (0, 38, 0))],
           "B": [lump(COPPER_DARK, (-0.4, -0.8, 1.3), (0.92, 0.8, 0.98), 6, (24, -22, 40), 18), lump(COPPER, (-1.75, -1.1, 1.95), (0.38, 0.32, 0.62), 22, (10, -24, 0), 12)],
           "C": [lump(COPPER, (0.62, -1.1, 0.7), (0.9, 0.74, 0.88), 8, (30, 24, -10), 18), lump(COPPER_DARK, (0.1, 1.55, 1.2), (1.0, 0.8, 1.05), 5, (-18, 0, 70)), lump(COPPER, (-0.4, -1.95, 0.1), (0.78, 0.55, 0.5), 10, (0, -14, 20)), lump(COPPER, (2.45, -0.85, 0.9), (0.44, 0.32, 0.5), 21, (0, 34, 20), 12)]}
    return stone, ore, [facet(LIGHT, (0.1, -0.1, 0.9), (0.6, 0.6, 1.0), 2, 9)], [(0, 0.3, 3.4, [(-0.4, -0.5), (0.3, -0.5), (-0.6, -0.6), (0.2, -0.6)]), (0, -1.5, 3.0, [(-0.3, -0.7), (0.3, -0.6), (-0.4, -0.7)]), (20, 1.7, 2.1, [(0.2, -0.6), (-0.3, -0.6)]), (170, 0, 2.8, [(0.3, -0.7), (-0.3, -0.7), (0.3, -0.6)])]


def _wall_stone(rows) -> list:
    """Rough lips of rock; every piece runs 1.5 studs and more into the wall, each a different depth, so an uneven wall shows no gap."""
    return [facet(f, (x, 0.75 + 0.13 * (seed % 4), z), (w, 1.35 + 0.1 * (seed % 5), h), seed, 12, (0, turn, 0), 0.8, None, squash=0.3) for x, z, w, h, seed, turn, f in rows]


def copper_wall():
    """Copper running along a wall: the origin lies on the wall's face, everything stands out towards -Y."""
    green, brown, grey = STONE("847F74", "~v0.8"), STONE("948676"), STONE("85807C")
    stone = _wall_stone([(-3.4, 0.35, 1.9, 1.5, 4, 14, grey), (-1.2, 1.75, 2.3, 1.0, 9, 14, green), (2.9, 0.75, 2.2, 1.2, 19, 16, brown), (-0.6, -1.15, 2.6, 0.95, 23, 14, green), (3.6, -1.75, 1.5, 0.75, 31, 10, grey)])
    row = [("A", (-2.75, -0.42, 0.95), (0.95, 0.85, 0.66), 3, (0, 20, 8)), ("A", (-3.9, -0.3, 1.35), (0.6, 0.55, 0.44), 11, (0, 30, 0)), ("B", (-1.2, -0.6, 0.45), (1.05, 0.95, 0.86), 6, (10, 24, -8)), ("B", (0.35, -0.5, -0.1), (0.9, 0.85, 0.74), 8, (0, 14, 6)), ("C", (1.75, -0.5, -0.45), (0.98, 0.82, 0.66), 10, (0, 22, -6)), ("C", (3.0, -0.35, -0.95), (0.74, 0.62, 0.5), 5, (0, 30, 0)), ("C", (3.95, -0.2, -1.35), (0.46, 0.45, 0.34), 14, (0, 34, 0)), ("B", (-0.45, -0.4, 1.15), (0.48, 0.5, 0.45), 21, (0, 0, 0))]
    ore = {k: [lump(COPPER if s % 2 else COPPER_DARK, at, half, s, rot) for m, at, half, s, rot in row if m == k] for k in "ABC"}
    return stone, ore, [facet(LIGHT, (-0.4, 0.1, 0.1), (2.8, 0.3, 0.4), 2, 9, (0, 18, 0))], [(0, -3.6, 1.7, [(0.6, -0.5), (0.4, -0.5), (0.7, -0.1), (0.5, -0.6)]), (0, 0.2, 0.7, [(0.4, -0.6), (0.6, -0.2), (0.4, -0.6)]), (0, 2.4, 0.3, [(0.4, -0.6), (0.5, -0.4)])]


def copper_wall_short():
    """The shorter seam, steeper and thicker, for places where several stand close together."""
    green, brown, grey = STONE("847F74", "~v0.8"), STONE("948676"), STONE("85807C")
    stone = _wall_stone([(-1.5, -0.35, 1.2, 1.5, 7, -14, grey), (1.4, 0.55, 1.3, 1.4, 12, -16, green), (0.4, -1.5, 1.3, 0.7, 26, 0, brown)])
    row = [("A", (0.45, -0.5, 1.45), (0.75, 0.8, 0.8), 3, (0, -30, 8)), ("A", (1.05, -0.3, 2.1), (0.42, 0.5, 0.45), 11, (0, -30, 0)), ("B", (-0.15, -0.65, 0.4), (0.92, 0.95, 0.85), 6, (10, -24, -8)), ("C", (-0.75, -0.5, -0.65), (0.82, 0.82, 0.75), 8, (0, -14, 6)), ("C", (-1.35, -0.3, -1.4), (0.5, 0.55, 0.45), 5, (0, -30, 0)), ("B", (0.75, -0.4, 0.05), (0.42, 0.5, 0.4), 21, (0, 0, 0))]
    ore = {k: [lump(COPPER if s % 2 else COPPER_DARK, at, half, s, rot) for m, at, half, s, rot in row if m == k] for k in "ABC"}
    return stone, ore, [facet(LIGHT, (-0.1, 0.1, 0.2), (0.6, 0.3, 1.5), 2, 9, (0, 28, 0))], [(0, 0.6, 2.0, [(-0.5, -0.6), (0.1, -0.5), (-0.6, -0.6), (-0.1, -0.6)]), (0, -0.4, 0.1, [(-0.5, -0.6), (0.2, -0.6)])]


def iron_wall():
    """Red plates standing out of a wall on edge, dark iron at their broken ends."""
    grey, brown = STONE("7B7472"), STONE("8D7C70")
    stone = _wall_stone([(-3.0, 0.2, 1.6, 1.6, 4, -8, grey), (2.9, 0.1, 1.7, 1.5, 19, 12, brown), (0.2, 2.0, 2.3, 0.8, 9, 6, brown), (0.0, -1.95, 2.4, 0.75, 23, -4, grey)])
    ore = {"A": [], "B": [], "C": []}
    for i, (mesh, x, z, thick, out, tall, lean, tone) in enumerate([("A", -0.55, 0.55, 0.50, 1.35, 1.75, 16, RUST), ("A", 0.25, -0.35, 0.26, 0.75, 1.0, 4, RUST_DARK), ("B", -1.45, -0.30, 0.30, 0.95, 1.25, -9, RUST_DARK), ("B", -2.15, 0.65, 0.42, 0.45, 0.70, 24, RUST), ("C", 1.05, 0.45, 0.24, 0.90, 1.30, 33, RUST_DARK), ("C", 1.75, -0.55, 0.46, 0.60, 0.95, 12, RUST), ("C", 0.55, -1.15, 0.30, 0.95, 0.55, 62, RUST)]):
        ore[mesh] += [block(tone, (x, 0.55 - out / 2, z), (thick, 0.55 + out / 2, tall), (4 - 3 * (i % 3), lean, 5 * (i % 3) - 5), (0.86, 0.9), 0.2, 10 + i, lambda co: 1 + co.y / 0.7), block(RAW, (x, 0.45 - out / 2, z + 0.03), (0.55 * thick, 0.6 + out / 2, tall * 0.88), (4 - 3 * (i % 3), lean, 5 * (i % 3) - 5), (0.86, 0.9), 0.12, 30 + i, None)]
    ore["B"].append(lump(RAW, (-1.0, -0.55, -1.2), (0.42, 0.4, 0.36), 5, (0, 20, 0), 12))
    return stone, ore, [facet(LIGHT, (0.0, 0.05, 0.1), (1.9, 0.3, 0.9), 2, 9)], [(0, -0.2, 1.9, [(-0.2, -0.6), (0.4, -0.6), (-0.3, -0.7), (0.3, -0.6)]), (0, -1.5, 0.9, [(0.3, -0.5), (-0.3, -0.6)]), (0, 1.3, 0.9, [(0.2, -0.5), (0.3, -0.6)])]


def iron():
    """Red plates standing on edge like books in a stone shelf, dark iron where they have snapped."""
    rust, dark, raw = RUST, RUST_DARK, RAW
    stone = rocks([((-2.2, 0.6, 0.8), (1.2, 1.7, 1.9), 4, (4, -14, 8), STONE("7B7472")), ((2.3, 0.7, 0.5), (1.15, 1.6, 1.4), 19, (-4, 18, -10), STONE("8D7C70")), ((-0.9, -1.9, -0.1), (1.1, 0.6, 0.6), 12, (0, 6, 12), STONE("8D7C70")), ((1.5, -1.7, -0.1), (0.9, 0.62, 0.62), 15, (0, 10, -20), STONE("6C6769"))])
    ore = {"A": [], "B": [], "C": []}
    for mesh, x, y, thick, deep, tall, lean, turn, tone, seed in (("A", -0.05, 0.25, 0.42, 1.45, 4.3, 10, 3, rust, 1), ("A", 0.8, 0.45, 0.34, 1.2, 3.2, 14, -5, dark, 2), ("B", -0.92, 0.05, 0.37, 1.5, 3.2, 6, -4, dark, 3), ("B", -1.65, 0.3, 0.3, 1.15, 2.0, 0, 6, rust, 4), ("C", 1.6, 0.2, 0.36, 1.25, 2.2, 19, 4, rust, 5), ("C", 0.35, -1.25, 0.33, 0.7, 1.5, 16, 10, dark, 6)):
        spot = lambda z: (x + math.sin(math.radians(lean)) * z, y, z)
        root = low(1.4, -0.4)
        ore[mesh].append(block(tone, spot(tall * 0.5 - 0.3), (thick, deep, tall * 0.5 + 0.1), (0, lean, turn), (0.95, 0.9), 0.16, 10 + seed, root))
        ore[mesh].append(block(raw, spot(tall * 0.5 - 0.22), (thick * 0.6, deep * 0.9, tall * 0.5 + 0.22), (0, lean, turn), (0.92, 0.86), 0.12, 30 + seed, root))
    ore["C"] += [block(rust, (-0.5, -2.5, 0.05), (0.5, 0.3, 0.22), (10, 12, 30), chip=0.12, seed=3), block(raw, (2.3, -2.2, 0.0), (0.36, 0.28, 0.24), (0, 20, -30), chip=0.1, seed=7)]
    return stone, ore, [facet(LIGHT, (0.1, 0.0, 0.7), (1.3, 0.9, 0.9), 2, 9)], [(0, 0.5, 4.0, [(-0.35, -0.6), (0.2, -0.6), (-0.4, -0.7), (0.2, -0.6)]), (0, -0.9, 2.6, [(0.2, -0.5), (-0.3, -0.6)]), (55, 0.3, 2.4, [(-0.4, -0.6), (0.6, -0.4), (0.2, -0.7)]), (-60, -0.2, 2.0, [(0.4, -0.5), (-0.4, -0.7)]), (175, -0.3, 2.4, [(0.3, -0.7), (-0.4, -0.7)])]


def lead():
    """Fat dull cubes grown into one another, low and broad, sinking into the stone by their own weight."""
    grey, dark, cut = METAL("6B727F", 0.6, 0.3, 0.55), METAL("565C69", 0.65, 0.3, 0.45), METAL("8B929E", 0.4, 0.45, 0.7)
    stone = rocks([((-2.4, 0.7, 0.4), (1.2, 1.5, 1.5), 4, (4, -10, 14), STONE("77716C")), ((2.5, 0.8, 0.3), (1.2, 1.5, 1.2), 19, (-4, 14, -16), STONE("8B8177")), ((0.2, 1.9, 0.9), (2.0, 0.8, 1.8), 23, (6, 0, 0), STONE("67656A")), ((-1.9, -1.8, -0.1), (0.8, 0.6, 0.5), 12, (0, 12, 30), STONE("8B8177"))])
    ore = {"A": [cube(grey, (0.25, 0.35, 2.15), 1.12, (10, 14, 24), 3, 0.95), cube(cut, (1.35, 0.55, 2.95), 0.6, (10, 14, 24), 0), cube(dark, (-0.45, 0.6, 3.25), 0.55, (4, -10, 50), 2)],
           "B": [cube(dark, (-0.95, -0.55, 0.95), 1.0, (-6, 12, 52), 5, 0.9), cube(grey, (-2.05, -0.75, 1.35), 0.55, (8, 0, 10), 0)],
           "C": [cube(grey, (1.15, -0.75, 0.75), 0.92, (8, -14, 8), 7, 0.92), cube(dark, (0.05, -1.65, 0.25), 0.6, (0, 8, 38), 9), cube(cut, (1.95, -1.65, 0.12), 0.36, (12, 0, 60), 0), cube(cut, (2.1, -0.1, 1.45), 0.5, (0, 24, 20), 0)]}
    return stone, ore, [facet(LIGHT, (0.1, -0.2, 0.9), (0.9, 0.8, 0.7), 2, 9)], [(0, 0.2, 3.1, [(-0.3, -0.6), (0.4, -0.6), (-0.4, -0.5), (0.2, -0.6)]), (-20, -0.8, 1.7, [(0.2, -0.6), (-0.4, -0.5), (0.2, -0.5)]), (30, 1.1, 1.4, [(0.2, -0.5), (-0.3, -0.6)]), (170, 0, 2.8, [(0.3, -0.6), (-0.3, -0.7)])]


def silver():
    """Native silver as it truly grows: curling horns that twist out of a black split."""
    pale, dull = METAL("C6CDD6", 0.26, 0.45, 0.9, "~b0.12"), METAL("98A1AD", 0.34, 0.45, 0.85, "~b0.12")
    stone = rocks([((-2.3, 0.9, 1.6), (1.6, 2.0, 3.0), 4, (4, -12, 14), STONE("54545F")), ((2.4, 1.0, 1.2), (1.5, 2.0, 2.5), 19, (-3, 16, -16), STONE("646470")), ((0.2, 2.3, 1.8), (2.2, 1.2, 2.9), 23, (6, 3, 0), STONE("4B4B57")), ((-2.2, -1.6, 0.0), (1.1, 0.8, 0.8), 12, (0, 12, 30), STONE("7B7674")), ((2.3, -1.7, 0.0), (1.2, 0.8, 0.8), 15, (0, 14, -20), STONE("54545F"))])
    t = lambda tone, at, way, bend, r, tall, spin=0.0: tusk(tone, at, way, bend, r, tall, 5, 6, spin, 0.8, dark=0.6)
    ore = {"A": [t(pale, (0.1, 0.4, 0.2), (-0.12, 0, 1), (4.4, -0.9, -3.2), 1.25, 8.8, 0.3), t(dull, (0.6, 1.0, 0.4), (0.2, 0.1, 1), (-2.6, 0.2, -1.6), 0.75, 6.8)],
           "B": [t(pale, (-0.7, 0.1, 0.1), (-0.3, -0.1, 1), (-3.0, -0.7, -2.9), 1.0, 6.0, 0.8), t(dull, (-0.3, -0.7, 0.0), (-0.1, -0.5, 1), (1.9, -1.2, -1.9), 0.6, 4.0)],
           "C": [t(pale, (0.95, -0.2, 0.0), (0.5, -0.2, 1), (2.3, -0.7, -2.5), 0.8, 4.4, 0.2), t(dull, (-1.0, -0.8, 0.0), (-0.7, -0.5, 1), (-1.0, -0.6, -1.7), 0.5, 2.7), t(pale, (0.5, -1.2, -0.1), (0.4, -0.9, 1), (0.8, -1.0, -1.4), 0.48, 2.4), lump(dull, (0.0, -0.2, 0.3), (1.3, 1.1, 0.6), 9)]}
    return stone, ore, [facet(LIGHT, (0.1, 0.6, 1.4), (1.0, 0.5, 1.5), 2, 9)], [(0, 0.1, 4.8, [(0.15, -0.8), (-0.3, -0.8), (0.3, -0.8), (-0.2, -0.8)]), (0, -2.4, 3.6, [(0.4, -0.8), (-0.4, -0.8), (0.3, -0.7)]), (0, 2.5, 2.8, [(-0.3, -0.7), (0.4, -0.7)]), (165, 0.3, 4.0, [(0.4, -0.9), (-0.4, -0.9), (0.3, -0.7)])]


def cold_iron():
    """A crown of square nails, blue-black, driven up through frozen stone from below; frost sits on the points."""
    nail, deep = "Paint#3E5468~r0.4~m0.4~e0.9~d0.8~i0.55", "Paint#2E4055~r0.45~m0.4~e0.8~d0.8~i0.55"
    stone = rocks([((-2.2, 0.8, 0.8), (1.6, 1.8, 2.2), 4, (6, -20, 14), STONE("5A6474")), ((2.3, 0.9, 0.6), (1.5, 1.8, 1.8), 19, (-4, 22, -16), STONE("6B7585")), ((0.1, 2.2, 0.9), (2.2, 1.2, 2.2), 23, (16, 0, 0), STONE("4D5666")), ((-1.4, -2.0, 0.0), (1.2, 0.8, 0.8), 12, (-14, 8, 20), STONE("6B7585")), ((1.5, -2.1, 0.0), (1.2, 0.8, 0.8), 15, (-14, -8, -20), STONE("5A6474"))])
    n = lambda tone, x, y, lx, ly, r, tall, spin: solid_of(tone, (x, y, 0.0), (lx, ly, 1), [(-0.3, 0.75 * r), (tall * 0.72, r), (tall, 0.0)], 4, spin, 0.62, 0.35)
    ore = {"A": [n(nail, 0.1, 0.2, -0.06, -0.02, 0.62, 8.2, 0.5), n(deep, 0.75, 0.5, 0.2, 0.08, 0.5, 6.6, 0.9)],
           "B": [n(deep, -0.6, 0.2, -0.32, 0.02, 0.52, 6.0, 0.2), n(nail, -0.2, -0.6, -0.14, -0.3, 0.44, 4.4, 1.1), n(nail, -1.2, -0.2, -0.75, -0.16, 0.4, 3.9, 0.6), n(deep, 0.0, 1.0, -0.1, 0.35, 0.45, 5.2, 0.1)],
           "C": [n(nail, 1.25, 0.0, 0.55, -0.1, 0.46, 4.9, 0.4), n(deep, 0.6, -0.8, 0.25, -0.55, 0.38, 3.1, 0.7), n(nail, 1.6, -0.6, 1.05, -0.5, 0.34, 3.0, 1.0), n(deep, -0.9, -1.0, -0.6, -0.8, 0.32, 2.5, 0.3)]}
    return stone, ore, [facet(LIGHT, (0.1, -0.1, 0.4), (1.5, 1.2, 0.6), 2, 9)], [(0, 0.0, 5.6, [(-0.15, -0.8), (0.25, -0.7), (-0.2, -0.9), (0.2, -0.9)]), (0, -1.1, 3.6, [(0.2, -0.7), (-0.1, -0.7), (0.3, -0.7)]), (0, 1.8, 3.0, [(-0.3, -0.7), (0.1, -0.7)]), (175, -0.5, 4.4, [(0.2, -0.9), (-0.2, -0.9), (0.1, -0.8)])]


def gold():
    """The approved torn lump: one huge nugget, a second half its size, then crumbs; the vein runs on into the stone."""
    g, d = METAL("C8932E", 0.34, 0.5, 0.5), METAL("A87324", 0.4, 0.5, 0.45)
    stone = rocks([((-3.0, 1.2, 2.5), (2.2, 2.6, 4.8), 4, (4, -11, 14), STONE("6E6C78")), ((3.1, 1.3, 1.8), (2.1, 2.5, 3.8), 19, (-3, 15, -16), STONE("5F5D6B")), ((0.4, 2.9, 2.7), (2.9, 1.4, 4.4), 23, (6, 3, 0), STONE("585666")), ((-3.5, -2.0, 0.1), (1.3, 1.1, 1.1), 12, (0, 12, 30), STONE("857B72")), ((3.5, -1.8, 0.0), (1.6, 1.1, 1.0), 15, (0, 14, -20), STONE("6E6C78")), ((-2.1, -3.6, -0.1), (0.5, 0.55, 0.4), 18, (0, 0, 10), STONE("857B72"))])
    ore = {"A": [lump(g, (0.2, 0.2, 4.1), (1.75, 1.55, 2.3), 33, (10, 14, 8), 19), lump(d, (1.6, 0.0, 3.0), (0.55, 0.55, 0.85), 11, (0, 32, 0), 12)],
           "B": [lump(d, (-0.7, -0.95, 1.7), (1.3, 1.05, 1.3), 6, (24, -24, 40), 17), lump(g, (-1.4, -0.3, 3.1), (0.46, 0.5, 0.72), 13, (0, -28, 0), 11)],
           "C": [lump(g, (1.25, -0.9, 1.05), (0.88, 0.82, 1.12), 8, (26, 22, -10), 15), lump(d, (-0.1, -2.2, 0.3), (0.95, 0.65, 0.55), 10, (0, -14, 20), 14), lump(g, (1.3, -2.9, 0.1), (0.4, 0.34, 0.28), 14, (0, 0, 40), 10), lump(g, (-1.6, -2.7, 0.05), (0.32, 0.28, 0.24), 16, (0, 10, 0), 10)]}
    gold_run = seams(stone, [(0, -1.7, 3.0, [(-0.6, 0.9), (-0.5, 0.5), (-0.4, 1.1), (-0.6, 0.5)]), (0, 1.7, 1.8, [(0.7, 0.8), (0.6, 0.3), (0.4, 1.0), (0.5, 0.5)])], 0.24)
    for o in S._flat(gold_run):
        o["families"] = json.dumps([g.replace("~d0.8", "~d0")])
    ore["B"].append(gold_run)
    return stone, ore, [facet(LIGHT, (0.2, 0.9, 1.5), (0.8, 0.6, 0.9), 2, 9)], [(0, 0.5, 5.6, [(-0.4, -0.7), (0.4, -0.8), (-0.5, -0.8), (0.3, -0.8)]), (0, -0.6, 2.4, [(-0.3, -0.6), (0.4, -0.7)]), (0, 2.8, 4.0, [(0.3, -0.9), (-0.4, -0.8), (0.4, -0.8)]), (180, 0, 5.0, [(0.4, -1.0), (-0.4, -1.0), (0.3, -1.0)])]


def _gem_ring(tones, big: float = 1.0):
    return rocks([((2.6 * big, 1.3, 1.0), (2.0, 2.2, 2.9), 24, (8, 20, 20), STONE(tones[0])), ((-2.7 * big, 1.4, 0.8), (2.0, 2.1, 2.5), 27, (6, -22, -15), STONE(tones[1])), ((1.5 * big, -2.3, 0.2), (1.7, 1.1, 1.3), 31, (-16, 6, 12), STONE(tones[2])), ((-1.7 * big, -2.1, 0.15), (1.6, 1.05, 1.25), 33, (-16, -10, -30), STONE(tones[0])), ((0.1, 2.9, 1.3), (2.6, 1.3, 3.0), 36, (10, 0, 0), STONE(tones[1]))])


def amethyst():
    """The approved fan: one giant crystal leaning out, the rest round it."""
    a, b = CLEAR("7A48B0"), CLEAR("6236A0")
    c = [crystal(a if i % 2 == 0 else b, at, way, r, tall, 6, spin, dark=0.72) for i, (at, way, r, tall, spin) in enumerate(M.GEMS)]
    at, way, r, tall, spin = M.GEMS[0]
    tip, foot = snap(c[0], lambda: crystal(a, at, way, r, tall, 6, spin, dark=0.72), 0.56)
    return _gem_ring(("6E6A7C", "5B5769", "857B78")), {"A": [tip], "B": [foot, c[1], c[4], c[5]], "C": [c[2], c[3], c[6]]}, [facet(LIGHT, (0.2, -0.3, 0.35), (1.9, 1.4, 0.5), 2, 9)], [(0, -0.6, 6.9, [(0.3, -0.9), (-0.35, -0.9), (0.4, -1.0), (-0.2, -1.0), (0.2, -0.9)]), (0, 2.4, 4.6, [(-0.4, -0.8), (0.0, -0.8), (-0.4, -0.7)]), (0, -2.6, 3.0, [(0.4, -0.6), (0.2, -0.6)]), (175, 0.4, 5.6, [(-0.3, -1.0), (0.3, -1.0), (-0.2, -1.0)])]


def sapphire():
    """Spindles: pointed at both ends and fattest in the middle, balancing on their tips in the stone."""
    a, b = CLEAR("234EA8", 1), CLEAR("18378A", 1)
    s = lambda tone, at, way, r, tall, spin: solid_of(tone, at, way, [(-0.25 * tall, 0.0), (0.16 * tall, 0.72 * r), (0.42 * tall, r), (0.7 * tall, 0.74 * r), (tall, 0.0)], 6, spin, 0.8)
    big = lambda: s(a, (0.0, 0.3, 1.6), (0.14, -0.05, 1), 1.75, 8.0, 0.2)
    tip, foot = snap(big(), big, 0.60)
    ore = {"A": [tip], "B": [foot, s(b, (-1.7, 0.3, 1.0), (-0.42, 0.0, 1), 1.15, 5.3, 0.5), s(a, (-1.0, -1.2, 0.5), (-0.2, -0.45, 1), 0.72, 3.1, 0.1)],
           "C": [s(b, (1.8, 0.0, 0.9), (0.62, -0.15, 1), 1.0, 4.6, 0.7), s(a, (0.9, -1.4, 0.4), (0.3, -0.6, 1), 0.62, 2.6, 0.4), s(b, (0.3, 1.8, 1.2), (0.1, 0.4, 1), 1.0, 4.6, 0.0)]}
    return _gem_ring(("66707F", "535C6C", "7F7C7A")), ore, [facet(LIGHT, (0.0, -0.3, 0.6), (1.8, 1.4, 0.6), 2, 9)], [(0, 0.5, 7.4, [(-0.4, -0.9), (0.5, -0.9), (-0.6, -1.0), (0.4, -1.0), (-0.3, -0.9)]), (0, -2.9, 4.6, [(0.4, -0.8), (-0.1, -0.8), (0.5, -0.8)]), (0, 3.2, 3.6, [(-0.5, -0.7), (0.0, -0.8)]), (180, 0, 6.8, [(0.4, -1.0), (-0.5, -1.0), (0.4, -1.0)])]


def emerald():
    """Leaning columns, six-sided and cut off flat at a slant, thick as trees; each stands a step lower than the last."""
    a, b = "Paint#1F7A48~r0.12~e1~d0.95", "Paint#14603A~r0.12~e1~d0.95"
    ore = {"A": [], "B": [], "C": []}
    for i, (mesh, x, y, lx, ly, r, tall, slant) in enumerate([("A", -0.1, 0.9, 0.06, 0.0, 1.55, 9.2, 0.5), ("B", -1.9, 0.4, -0.26, 0.0, 1.15, 6.6, -0.55), ("B", -1.3, -1.2, -0.2, -0.24, 0.85, 4.2, -0.5), ("C", 1.8, 0.4, 0.3, 0.02, 1.2, 6.9, 0.55), ("C", 1.2, -1.3, 0.24, -0.26, 0.9, 4.6, 0.5), ("C", 2.7, -0.7, 0.75, -0.2, 0.65, 3.4, 0.5), ("B", -2.7, -0.6, -0.8, -0.2, 0.6, 3.0, -0.5)]):
        make = partial(solid_of, a if i % 2 == 0 else b, (x, y, 0.0), (lx, ly, 1), [(-0.4, 0.86 * r), (tall - 0.5 * r, r), (tall - 0.25 * r, 0.84 * r)], 6, 0.52 + 0.17 * i, 0.95, slant)
        if mesh == "A":
            tip, foot = snap(make(), make, 0.58, (0.75, -0.3))
            ore["A"].append(tip)
            ore["B"].append(foot)
        else:
            ore[mesh].append(make())
    return _gem_ring(("6E7568", "5B6258", "85806F"), 1.1), ore, [facet(LIGHT, (0.0, -0.6, 0.35), (2.2, 1.6, 0.5), 2, 9)], [(0, 0.2, 7.6, [(-0.3, -0.9), (0.4, -0.9), (-0.5, -0.9), (0.3, -0.9)]), (0, -2.8, 5.0, [(0.5, -0.8), (-0.1, -0.8), (0.5, -0.8)]), (0, 3.0, 5.4, [(-0.5, -0.8), (0.1, -0.8), (-0.4, -0.8)]), (180, -0.2, 7.4, [(0.4, -1.0), (-0.4, -1.0), (0.3, -1.0)])]


def ruby():
    """A rose of thick six-sided plates, each growing from the one before and opening further."""
    a, b = "Paint#8E1428~r0.12~e0.9~d0.95", "Paint#6B0E20~r0.12~e0.9~d0.95"
    ore = {"A": [], "B": [], "C": []}
    for i, (mesh, at, way, r, thick) in enumerate([("A", (0.0, 0.5, 5.2), (0.10, -1, 0.30), 3.0, 0.62), ("A", (0.25, -0.5, 4.3), (-0.22, -1, 0.42), 2.1, 0.55), ("B", (-2.6, 0.7, 3.4), (-0.7, -1, 0.35), 2.1, 0.55), ("B", (-1.7, -1.4, 2.1), (-0.5, -1, 0.8), 1.6, 0.5), ("C", (2.6, 0.6, 3.2), (0.6, -1, 0.4), 2.0, 0.55), ("C", (1.5, -1.5, 2.0), (0.6, -1, 0.75), 1.6, 0.5), ("C", (0.0, -2.3, 1.2), (0.05, -0.8, 1.3), 1.35, 0.45), ("B", (-0.2, 1.7, 4.0), (0.0, 1, 0.3), 2.4, 0.6)]):
        back = Vector(way).normalized() * -thick / 2
        ore[mesh].append(solid_of(a if i % 2 == 0 else b, Vector(at) + back, way, [(0.0, 0.88 * r), (0.3 * thick, r), (0.7 * thick, r), (thick, 0.84 * r)], 6, 0.52 + 0.1 * i, by_height=low(at[2] + 0.6 * r, at[2] - 1.1 * r)))
    ore["C"].append(facet(b, (0.0, 0.2, 1.8), (1.5, 1.2, 2.2), 5, 13))
    return _gem_ring(("77686A", "62565B", "8A7B72"), 1.1), ore, [facet(LIGHT, (0.0, -0.9, 0.7), (2.0, 1.2, 0.6), 2, 9)], [(0, 0.3, 7.6, [(-0.4, -0.8), (0.4, -0.8), (-0.5, -0.9), (0.4, -0.9), (-0.3, -0.8)]), (0, -2.4, 4.8, [(0.3, -0.8), (-0.3, -0.8), (0.5, -0.7)]), (0, 2.6, 4.4, [(-0.3, -0.8), (0.3, -0.8), (-0.4, -0.7)]), (180, 0, 5.8, [(0.4, -0.9), (-0.4, -0.9)])]


def obsidian():
    """Broken panes of black glass, keen as knives, violet where the light goes through the edge."""
    g, h = "Paint#16111F~r0.08~e0.8~d0.2", "Paint#281D3A~r0.08~e0.8~d0.2"
    stone = rocks([((-3.0, 1.2, 1.0), (1.9, 2.0, 2.8), 24, (6, -20, 10), STONE("4A444C")), ((3.1, 1.3, 0.8), (1.9, 2.0, 2.3), 27, (6, 22, -10), STONE("5B5358")), ((-1.8, -2.1, 0.1), (1.6, 0.9, 1.1), 31, (-16, -6, 12), STONE("5B5358")), ((1.7, -2.3, 0.0), (1.5, 0.9, 1.0), 33, (-16, 10, -20), STONE("423D46"))])
    p = lambda tone, at, lean, wide, tall, thick, seed, turn, cut_: P.cut(P.sheet(tone, at, lean, 12, wide, tall, thick, seed, turn, 0.0, 0.75), Vector(at) + Vector((math.sin(math.radians(lean + 5)), 0, math.cos(math.radians(lean + 5)))) * tall * 0.8, (cut_ * 2.4, -0.25, 1))
    ore = {"A": [p(g, (0.2, 0.9, -0.3), 6, 1.6, 9.4, 0.7, 7, 8, 0.36), p(h, (1.5, 0.2, -0.3), 18, 1.1, 6.6, 0.55, 8, -16, 0.5)], "B": [p(h, (-1.4, 0.5, -0.3), -14, 1.35, 7.4, 0.6, 9, -10, -0.42), p(g, (-0.6, -0.8, -0.3), -5, 0.95, 4.4, 0.5, 11, 14, 0.5), p(g, (-2.5, -0.3, -0.3), -32, 0.8, 4.0, 0.45, 15, 6, -0.4)],
           "C": [p(g, (2.4, 0.6, -0.3), 34, 0.95, 4.6, 0.5, 12, 6, 0.45), p(h, (0.9, -1.2, -0.3), 16, 0.8, 3.0, 0.45, 13, -20, 0.5), p(g, (-0.2, 1.8, -0.3), 0, 1.3, 6.0, 0.6, 14, 0, -0.3)]}
    return stone, ore, [facet(LIGHT, (0.0, -0.2, 0.3), (2.0, 1.1, 0.5), 2, 9)], [(0, 0.6, 7.2, [(-0.4, -0.9), (0.5, -0.8), (-0.6, -0.9), (0.3, -0.9)]), (0, -1.9, 4.8, [(0.4, -0.8), (-0.2, -0.8), (0.5, -0.8)]), (0, 2.6, 4.2, [(-0.5, -0.8), (0.2, -0.8)]), (180, 0, 6.6, [(0.4, -1.0), (-0.4, -1.0), (0.3, -1.0)])]


def platinum():
    """Stepped towers: square terraces climbing over one another, the way slow metal grows in the dark."""
    pale, mid, deep = METAL("DADCDA", 0.13, 0.55, 1, "~b0.02~f0.5"), METAL("8D949B", 0.14, 0.55, 1, "~b0.02~f0.5"), METAL("545B63", 0.16, 0.55, 1, "~b0.02~f0.5")
    stone = rocks([((-3.6, 1.4, 1.8), (2.2, 2.5, 4.0), 4, (4, -14, 14), STONE("5C6068")), ((3.7, 1.5, 1.3), (2.1, 2.4, 3.2), 19, (-3, 18, -16), STONE("6D7078")), ((0.3, 3.2, 2.4), (3.2, 1.5, 4.4), 23, (6, 3, 0), STONE("4F525C")), ((-2.6, -2.6, 0.1), (1.6, 1.0, 1.1), 12, (-10, 8, 20), STONE("6D7078")), ((2.7, -2.7, 0.0), (1.6, 1.0, 1.0), 15, (-10, -8, -20), STONE("7F7A76"))])

    def stair(at, half, heights, rot):
        """Square pillars set round a middle one, each a step higher: a winding stair of metal."""
        mv, made = Matrix.Translation(at) @ P.forge_turn(rot), []
        spots = [(0, 0), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
        for i, tall in enumerate(heights):
            x, y = spots[i]
            made.append(block((pale + ("~w1" if heights[0] > 9 else ""), mid, deep)[i % 3], mv @ Vector((1.86 * half * x, 1.86 * half * y, tall / 2 - 0.4)), (half, half, tall / 2 + 0.4), rot, (0.97, 0.97), 0.07 * half, 0, low(0.35 * tall, -0.6)))
        return made
    first = stair((0.1, 1.0, 0.0), 1.0, [10.6, 9.4, 8.4, 7.4, 6.4, 5.6, 4.6, 3.6, 2.6], (-4, 5, 24))
    ore = {"A": first[:5], "B": first[5:7] + stair((-3.3, -0.6, 0.0), 0.62, [5.0, 4.2, 3.5, 2.9, 2.3, 1.8], (6, -20, 200)), "C": first[7:] + stair((3.5, -0.7, 0.0), 0.56, [4.2, 3.5, 2.9, 2.3, 1.8], (6, 22, 290)) + stair((0.6, -3.2, -0.1), 0.42, [2.2, 1.7, 1.3], (18, 4, 60))}
    return stone, ore, [facet(LIGHT, (0.0, -0.9, 0.5), (2.2, 1.0, 0.6), 2, 9)], [(0, 0.8, 8.0, [(-0.4, -0.8), (0.5, -0.9), (-0.6, -1.0), (0.4, -1.0), (-0.4, -1.0), (0.3, -0.9)]), (0, -2.9, 4.0, [(0.4, -0.8), (-0.3, -0.8), (0.4, -0.8)]), (0, 3.0, 3.8, [(-0.4, -0.8), (0.3, -0.8)]), (180, 0.3, 7.6, [(0.4, -1.0), (-0.4, -1.0), (0.4, -1.0)])]


def diamond():
    """Eight-sided stones grown through one another, standing on their points: clean cut faces, white fire, colour in the edges."""
    a, b = "Paint#6FAECB~r0.04~e1~d0.6~i0.6~b0.01~c1", "Paint#4C89AB~r0.04~e1~d0.6~i0.6~b0.01~c1"
    stone = rocks([((-4.3, 1.4, 1.3), (1.7, 2.2, 3.2), 4, (0, -12, 14), STONE("3F4350")), ((4.4, 1.5, 1.1), (1.7, 2.2, 2.8), 19, (0, 14, -16), STONE("4B4F5C")), ((0.2, 3.6, 2.0), (3.6, 1.4, 3.8), 23, (-6, 0, 0), STONE("383B48")), ((-1.9, -2.9, 0.2), (1.6, 1.0, 1.3), 12, (12, 8, 20), STONE("4B4F5C")), ((2.0, -2.9, 0.1), (1.6, 1.0, 1.2), 15, (12, -8, -20), STONE("3F4350"))])

    def stone_of(tone, at, way, r, tall, spin):
        """An octahedron with its twelve edges cut to narrow faces and its points to a keen tip."""
        move, points = Matrix.Translation(at) @ P.aim(way) @ Matrix.Rotation(spin, 4, "Z"), []
        k = 0.10
        for axis in range(3):
            for sign in (-1, 1):
                for u, v in ((k, 0), (-k, 0), (0, k), (0, -k)):
                    q = [u, v]
                    q.insert(axis, sign * (1 - k if axis < 2 else 1 - 0.35 * k))
                    points.append(move @ Vector((q[0] * r, q[1] * r, q[2] * tall)))
        return P._piece(P._hull(points, 2), tone, low(at[2] - 0.35 * tall, at[2] - 1.05 * tall))
    ore = {"A": [stone_of(a, (0.1, 0.4, 5.9), (0.10, -0.10, 1), 3.3, 5.9, 0.5)], "B": [stone_of(b, (-2.7, -0.4, 3.7), (-0.42, -0.12, 1), 1.9, 3.6, 0.2), stone_of(a, (-1.2, -2.0, 1.5), (-0.25, -0.5, 1), 0.85, 1.6, 0.8)],
           "C": [stone_of(b, (2.8, -0.2, 3.2), (0.48, -0.14, 1), 1.7, 3.3, 0.9), stone_of(a, (3.9, -1.5, 1.4), (0.9, -0.4, 1), 0.85, 1.7, 0.3), stone_of(b, (0.9, -2.2, 1.3), (0.2, -0.6, 1), 0.7, 1.4, 0.5)]}
    return stone, ore, [facet(LIGHT, (0.0, 0.2, 0.7), (2.0, 1.4, 0.9), 2, 9)], []


def mithral():
    """A wing of light metal: long ribbons rise side by side out of the wall and bend over together, thin as leaves."""
    a, b = "Paint#D3E2EC~r0.12~m0.55~e1~d0.85~i0.6~b0.02~f1", "Paint#8FAFC6~r0.14~m0.55~e1~d0.85~i0.6~b0.02~f1"
    stone = rocks([((-5.0, 1.6, 1.8), (2.4, 2.6, 4.4), 41, (4, -18, 10), STONE("5A6474")), ((5.2, 1.6, 1.3), (2.5, 2.5, 3.4), 42, (4, 20, -10), STONE("6B7585")), ((0.0, 3.3, 2.6), (4.2, 1.6, 4.8), 23, (8, 0, 0), STONE("4D5666")), ((-3.0, -2.6, 0.1), (1.8, 1.2, 1.4), 43, (-14, -12, 20), STONE("6B7585")), ((1.0, -3.2, 0.0), (1.8, 1.0, 1.1), 44, (-20, 4, 8), STONE("7F7A7A")), ((4.2, -2.4, 0.0), (1.5, 1.1, 1.2), 45, (-16, 12, -24), STONE("5A6474"))])
    r = lambda tone, x, y, lean, over, wide, tall: blade(tone, (x, y, -0.2), (lean, 0.06, 1), (over, -0.24 * over, -0.42 * over), 1.4 * wide, 0.5, tall, 7, 0.8)
    ore = {"A": [r(a, -0.4, 1.0, -0.16, 6.4, 1.25, 14.5), r(b, 0.9, 0.7, -0.05, 6.0, 1.1, 11.6)], "B": [r(b, -1.9, 0.9, -0.3, 5.4, 1.15, 12.4), r(a, -3.1, 0.4, -0.45, 4.0, 0.95, 9.0), r(b, -2.2, -1.0, -0.4, 2.6, 0.7, 5.6)],
           "C": [r(a, 2.1, 0.2, 0.08, 5.0, 1.0, 8.6), r(b, 3.1, -0.4, 0.2, 3.8, 0.85, 6.0), r(a, 0.4, -1.2, 0.0, 2.8, 0.7, 5.2), r(b, 1.9, -1.7, 0.15, 2.0, 0.55, 3.4)]}
    return stone, ore, [facet(LIGHT, (0.0, -0.2, 0.5), (3.2, 1.3, 0.8), 2, 10)], [(0, -1.2, 9.6, [(0.2, -1.0), (-0.4, -1.0), (0.4, -1.1), (-0.2, -1.1), (0.3, -1.1)]), (0, -3.4, 6.4, [(0.3, -0.9), (-0.1, -0.9), (0.5, -0.9)]), (0, 2.4, 6.0, [(-0.3, -1.0), (0.2, -1.0), (-0.3, -0.9)]), (180, 0.6, 9.0, [(0.4, -1.1), (-0.3, -1.1), (0.4, -1.1)])]


def adamante():
    """Three claws of dark green metal, each as thick as a cart, closing over a light nobody has reached."""
    a, b, rib = "Paint#3E6B4E~r0.28~m0.45~e1~d0.8", "Paint#2F5640~r0.32~m0.45~e1~d0.8", "Paint#4F7D5E~r0.26~m0.55~e0.9~d0.8"
    stone = rocks([((-6.0, 1.4, 1.4), (2.6, 2.8, 3.8), 41, (4, -20, 10), STONE("4C5450")), ((6.2, 1.4, 1.1), (2.6, 2.7, 3.2), 42, (4, 22, -10), STONE("5C645E")), ((0.0, 4.2, 2.2), (4.6, 1.7, 4.4), 23, (10, 0, 0), STONE("404844")), ((-3.2, -3.4, 0.1), (1.9, 1.3, 1.5), 43, (-16, -10, 20), STONE("5C645E")), ((3.3, -3.5, 0.1), (1.9, 1.3, 1.4), 45, (-16, 12, -24), STONE("4C5450")), ((0.0, -4.4, -0.1), (1.1, 0.8, 0.7), 46, (0, 12, 0), STONE("6E6C66"))])

    def claw(at, way, bend, radius, tall, spin):
        """Five plates, each sprung from the mouth of the one below, the last a hook."""
        way_, bend_, at_, made = Vector(way).normalized(), Vector(bend), Vector(at), []
        across = way_.cross(bend_).normalized()
        spot = lambda t: at_ + way_ * tall * t + bend_ * t ** 2.2
        marks = [0.0, 0.26, 0.48, 0.67, 0.83, 1.0]
        for i, (t0, t1) in enumerate(zip(marks, marks[1:])):
            points = []
            for t, k in ((max(0.0, t0 - 0.07), 0.66), (t0 + 0.72 * (t1 - t0), 1.12), (t1, 0.94)):
                ahead = (way_ * tall + bend_ * 2.2 * t ** 1.2).normalized()
                out, r = across.cross(ahead).normalized(), radius * k * (1 - 0.80 * t ** 1.5)
                if i == 4 and t == t1:
                    points.append(spot(t))
                    continue
                points += [spot(t) + across * math.cos(math.pi * j / 3 + spin) * r + out * math.sin(math.pi * j / 3 + spin) * r * 0.8 for j in range(6)]
            lo_, hi_ = t0, t1
            made.append(P._piece(P._hull(points, 4), a if i % 2 == 0 else b, lambda co, lo_=lo_, hi_=hi_: 0.9 - 1.3 * ((co - at_).dot(way_) / tall - lo_) / (hi_ - lo_)))
        return made
    ore = {"A": claw((-2.7, 1.5, -0.3), (-0.34, 0.12, 1), (6.6, -1.5, -1.8), 2.5, 15.8, 0.2), "B": claw((3.3, 1.2, -0.3), (0.5, 0.1, 1), (-5.6, -1.6, -1.6), 2.1, 12.4, 0.5), "C": claw((0.2, -1.9, -0.3), (0.42, -0.5, 1), (-3.4, -0.9, -1.4), 1.45, 7.2, 0.1) + [lump(b, (-4.4, -1.2, 0.7), (1.0, 0.9, 1.3), 9, (0, -20, 0)), lump(b, (4.5, -1.4, 0.5), (0.9, 0.9, 1.1), 11, (0, 22, 0)), lump(rib, (1.7, -2.9, 0.3), (0.55, 0.5, 0.6), 13)]}
    return stone, ore, [facet(LIGHT, (0.2, 0.2, 0.3), (2.0, 1.3, 0.5), 2, 11)], [(0, -3.4, 8.2, [(0.3, -1.0), (-0.4, -1.0), (0.4, -1.0), (-0.3, -1.1), (0.4, -1.1)]), (0, 4.6, 6.4, [(-0.4, -1.0), (0.3, -1.0), (-0.4, -1.0), (0.2, -1.0)]), (0, -0.5, 4.6, [(0.3, -0.8), (-0.3, -0.8), (0.2, -0.8)]), (180, 2.6, 8.4, [(0.4, -1.0), (-0.4, -1.0), (0.4, -1.0)]), (180, -4.0, 6.0, [(0.3, -1.0), (-0.3, -1.0)])]


def glacial():
    """The approved frozen wave, in three pieces: the great sheet, the middle pair, the hollow."""
    tone, seven = M.ICE, M.SHEETS
    s = [P.sheet(tone, at, lean, curl, wide, tall, thick, 100 + i, turn, c, 0.8) for i, (at, lean, curl, wide, tall, thick, turn, c) in enumerate(seven)]
    light = [P.sheet(LIGHT, (at[0], at[1] + thick * 0.42, at[2]), lean, curl, wide * 0.97, tall, 0.12, 100 + i, turn, 0, 0.6, 0.55, -0.1) for i, (at, lean, curl, wide, tall, thick, turn, c) in enumerate(seven)]
    small = [P.sheet(tone, at, lean, curl, wide, tall, 0.6, 130 + i, turn, 0.3, 0.85) for i, (at, lean, curl, wide, tall, turn) in enumerate([((-5.6, -0.6, -0.2), -26, 40, 1.3, 5.6, -14), ((-3.6, -2.0, -0.2), -14, 72, 1.2, 4.6, -30)])]
    fallen = [P.sheet(tone, (5.4, -4.4, 0.25), 78, 14, 1.3, 3.6, 0.6, 141, -24, 0.4, 0.3), P.sheet(tone, (-7.6, -4.6, 0.2), 80, 10, 0.9, 2.4, 0.5, 143, 30, 0.4, 0.3)]
    return M.glass_rare_rock(), {"A": [s[0], small[0]], "B": [s[1], s[2], small[1]], "C": [s[3], s[4]] + fallen}, light + [facet(LIGHT, (0.2, -0.6, 0.3), (3.6, 1.3, 0.7), 2, 10)], [(0, -4.6, 12.5, [(0.6, -1.1), (-0.5, -1.1), (0.7, -1.2), (-0.4, -1.2), (0.5, -1.2)]), (0, 1.2, 8.4, [(-0.5, -1.0), (0.6, -1.0), (-0.6, -1.0), (0.4, -1.0)]), (0, 3.4, 4.4, [(-0.4, -0.8), (0.4, -0.8)]), (180, 3.6, 10.6, [(0.5, -1.2), (-0.5, -1.2), (0.5, -1.2)])]


VEINS = {"Coal": coal, "Copper": copper, "CopperWall": copper_wall, "CopperWallShort": copper_wall_short, "Iron": iron, "IronWall": iron_wall, "Lead": lead, "Silver": silver, "ColdIron": cold_iron, "Gold": gold, "Amethyst": amethyst, "Sapphire": sapphire, "Obsidian": obsidian,
         "Emerald": emerald, "Ruby": ruby, "Platinum": platinum, "Diamond": diamond, "Mithral": mithral, "Adamante": adamante, "GlacialObsidian": glacial}
GLOW_COLOR = {"Coal": "C2562A", "Copper": "FF9A54", "CopperWall": "FF9A54", "CopperWallShort": "FF9A54", "Iron": "FF6A3C", "IronWall": "FF6A3C", "Lead": "9FB4D8", "Silver": "DCE8FF", "ColdIron": "7FC8FF", "Gold": "FFC24A", "Amethyst": "B070FF", "Sapphire": "4E8CFF", "Obsidian": "9A5CFF",
              "Emerald": "4DFFA0", "Ruby": "FF4A62", "Platinum": "E6F2FF", "Diamond": "D8F6FF", "Mithral": "A6E8FF", "Adamante": "58F09A", "GlacialObsidian": "5AC8FF"}


def _grounded(o) -> None:
    """Takes away what a cut has left hanging above the floor."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    left = set(bm.verts)
    while left:
        part, todo = set(), [next(iter(left))]
        while todo:
            v = todo.pop()
            if v not in part:
                part.add(v)
                todo += [e.other_vert(v) for e in v.link_edges]
        left -= part
        if min(v.co.z for v in part) > 0.95:
            bmesh.ops.delete(bm, geom=list(part), context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


def broken(make, flat: bool = False, level: bool = False) -> list:
    """What stays until the vein grows back: the stone broken off low, the roots of the ore still in it, crumbs around.
    level = everything ends at about the same height, and what stood higher is gone (stones that lean on each other)."""
    stone, ore, light, _ = make()
    M._drop(light)
    left, tones, first_tone = [], [], json.loads(S._flat(stone)[0]["families"])[0]
    if level:
        high = 0.16 * max(v.co.z for k in "ABC" for piece in ore[k] for o in S._flat(piece) for v in o.data.vertices) + 0.5
        for i, piece in enumerate(stone):
            a = 2.4 * i
            for o in S._flat(piece):
                if min(v.co.z for v in o.data.vertices) < 0.7:
                    P.cut([o], (0, 0, high + 0.35 * math.sin(2.1 * i)), (0.16 * math.cos(a), 0.16 * math.sin(a), 1))
                    if max(v.co.z for v in o.data.vertices) < high + 0.95:
                        left.append(o)
                    else:  # a thin rim that did not close at the cut
                        S.bpy.data.objects.remove(o)
                else:
                    S.bpy.data.objects.remove(o)
        stone = []
    for i, piece in enumerate(stone):
        z = [v.co.z for o in S._flat(piece) for v in o.data.vertices]
        y = [v.co.y for o in S._flat(piece) for v in o.data.vertices]
        a = 2.4 * i
        if flat:
            left.append(piece)
        else:
            left.append(P.cut(piece, (sum(v.co.x for o in S._flat(piece) for v in o.data.vertices) / len(z), sum(y) / len(y), max(0.55, min(z) + 0.52 * (max(z) - min(z)))), (0.32 * math.cos(a), 0.32 * math.sin(a), 1)))
    everything = [o for k in "ABC" for piece in ore[k] for o in S._flat(piece)]
    top = max(v.co.z for o in everything for v in o.data.vertices)
    for i, o in enumerate(everything):
        a = 1.7 * (i // 2)
        if flat:
            P.cut([o], (0, -0.12, 0), (0.1 * math.cos(a), -1, 0.1 * math.sin(a)))
        else:
            P.cut([o], (0, 0, 0.55 + 0.055 * top + 0.12 * math.sin(3.1 * a)), (0.28 * math.cos(a), 0.28 * math.sin(a), 1))
        if level:
            _grounded(o)
        if o.data.polygons:
            tones.append(json.loads(o["families"])[0])
            left.append(o)
        else:
            S.bpy.data.objects.remove(o)
    rng, wide = np.random.default_rng(len(tones)), 0.75 + 0.05 * top
    if not flat:
        for i in range(5):
            a, d, q = rng.uniform(0, 6.3), wide * rng.uniform(1.0, 2.6), (0.16 + 0.02 * top) * rng.uniform(0.7, 1.4)
            left.append(facet(tones[i % len(tones)] if tones and i % 3 else first_tone, (d * math.cos(a), d * math.sin(a), 0.5 * q), (q, 0.85 * q, 0.8 * q), 90 + i, 5, (0, 20 * i, 50 * i)))
    return left


# How far the light climbs (share of the vein's height), how strongly it stands in the ore and on the stone. Coal, iron and lead have none.
FIRE = {"Copper": (0.24, 0.45, 0.5), "CopperWall": (0, 0, 0), "CopperWallShort": (0, 0, 0), "Silver": (0.26, 0.5, 0.6), "ColdIron": (0.34, 0.8, 0.7), "Gold": (0.34, 0.6, 0.85), "Amethyst": (0.44, 1, 0.85), "Sapphire": (0.44, 1, 0.85), "Obsidian": (0.48, 1, 0.85),
        "Emerald": (0.46, 1, 0.85), "Ruby": (0.48, 1, 0.85), "Platinum": (0.42, 0.7, 0.95), "Diamond": (0.52, 1, 1), "Mithral": (0.52, 0.95, 1), "Adamante": (0.55, 1, 1), "GlacialObsidian": (0.5, 1, 1)}
FIRE = {k: v for k, v in FIRE.items() if v[0]}


def vein(name: str) -> list:
    import ores_second as second
    first = name in VEINS
    make, fires = (VEINS if first else second.VEINS)[name], FIRE if first else second.FIRE
    P.FIRE = None
    P.GLEAM = (1.0, 1.0, 8.1, 0.36)  # platinum: across the head of the tallest tower
    stone, ore, light, cracks = make()
    seen = [v.co for k in "ABC" for o in S._flat(ore[k]) for v in o.data.vertices]
    top = max(c.z for c in seen)
    for o in S._flat(light[-1:]):  # a small coal of light deep between the stones, never a plate
        c = sum((v.co for v in o.data.vertices), Vector()) / len(o.data.vertices)
        o.data.transform(Matrix.Translation(c + Vector((0, 0.25, -0.05))) @ Matrix.Diagonal((0.42, 0.42, 0.8, 1)) @ Matrix.Translation(-c))
    if name in fires:
        reach, in_ore, on_stone = fires[name]
        P.FIRE = {"at": second.LIGHT_AT.get(name, (0.0, -0.4, 0.15)), "reach": reach * top, "wide": 1.6 + 0.30 * top, "hex": GLOW_COLOR.get(name) or GLOW_COLOR[name[:-1]], "ore": in_ore, "stone": on_stone, "period": APART, "facing": name in second.FACING}
    lines = seams(list(stone) + [p for k in "ABC" for p in ore[k]], cracks, 0.075 + 0.003 * top) if "Wall" in name else splits({"A": [], "B": stone[:2], "C": stone[2:5]}, 0.7 * top, True) if name in second.IN_ROCK else splits(ore, top, not first)
    return list(stone) + [p for k in "ABC" for p in on(ore[k], k)] + on(light, "Glow") + [shifted(on(lines, "Crack"), (2 * APART, 0, 0))] + shifted(on(broken(make, "Wall" in name, not first), "Broken"))


SECOND = ("Coal", "Copper", "Iron", "Lead", "Silver", "ColdIron", "Gold", "Amethyst", "Sapphire", "Obsidian", "Emerald", "Ruby")  # ores_second.py has one more shape for these
LIT = ("Amethyst", "Sapphire", "Emerald", "Ruby")  # the second shapes with light inside, the same as ores_second.FIRE
ITEMS = {"Vein" + name: partial(vein, name) for name in (*VEINS, *(n + "B" for n in SECOND))}
MAP_SIZE = {name: 512 for name in ITEMS} | {f"Vein{n}": 1024 for n in ("Mithral", "Adamante", "GlacialObsidian", "Diamond", "Platinum", *(n + "B" for n in SECOND))}
S.EMISSIVE.update({"Vein" + _name for _name in FIRE} | {f"Vein{_name}B" for _name in LIT})
for _name in ITEMS:
    S.CAGE_OF[_name] = 0.02
