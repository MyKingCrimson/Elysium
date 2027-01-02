"""A second shape for every common and rare ore, the way the real mineral grows (user, Dec 31: "More distincitveness and true to life please").

Purpose: each ore has the habit and the host rock it has in nature: coal in beds, native copper in branches, kidney ore, galena cubes, wire silver in calcite,
iron from the sky, gold in quartz, a geode, sapphire spindles in marble, obsidian with shell-shaped breaks, emerald in mica schist, ruby tables in green zoisite.
Same contract as ores.py: every function returns stone, {"A", "B", "C"} ore, light, cracks. Names end in "B" ("VeinAmethystB").
Dependencies: ores.py (materials, helpers), painted.py. Public API: VEINS, FIRE, LIGHT_AT.
"""
from __future__ import annotations

import math
from functools import partial

import bmesh
import numpy as np
from mathutils import Matrix, Vector

import ores as O
import painted as P
from ores import CLEAR, LIGHT, METAL, STONE, lump, rocks, snap, solid_of
from painted import block, crystal, facet, low


def limb(family: str, path, radii, sides: int = 6, flat: float = 1.0, root=None, spin: float = 0.0, rough: float = 0.0, seed: int = 1) -> list:
    """A bent bar through the given points; a radius of 0 ends it in a point."""
    if root:  # no chalky tips: metal and gems keep their colour to the end
        darker = root
        root = lambda co: max(0.0, darker(co))
    rng = np.random.default_rng(seed)
    path = [Vector(p) for p in path]
    bm, rows, side = bmesh.new(), [], None
    for i, (p, r) in enumerate(zip(path, radii)):
        ahead = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = (side - ahead * side.dot(ahead)).normalized() if side else (ahead.cross(Vector((0, 1, 0.01)))).normalized()
        up = ahead.cross(side)
        if r <= 0:
            rows.append([bm.verts.new(p)])
            continue
        rows.append([bm.verts.new(p + (side * math.cos(a) + up * math.sin(a) * flat) * r * (1 + rough * rng.uniform(-1, 1))) for a in (2 * math.pi * j / sides + spin for j in range(sides))])
    for a, b in zip(rows, rows[1:]):
        for j in range(sides):
            k = (j + 1) % sides
            if len(b) == 1:
                bm.faces.new((a[j], a[k], b[0]))
            elif len(a) == 1:
                bm.faces.new((a[0], b[k], b[j]))
            else:
                bm.faces.new((a[j], a[k], b[k], b[j]))
    for ring in (rows[0], rows[-1]):
        if len(ring) > 1:
            bm.faces.new(ring)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    return P._piece(bm, family, root)


def along(points, radii, n: int) -> tuple[list, list]:
    """The same bend drawn softly: n points on a curve through the given ones, with their radii."""
    pts, out, thick = [Vector(p) for p in points], [], []
    for i in range(n):
        t = (len(pts) - 1) * i / (n - 1)
        k = min(int(t), len(pts) - 2)
        f = t - k
        a, b, c, d = pts[max(k - 1, 0)], pts[k], pts[k + 1], pts[min(k + 2, len(pts) - 1)]
        out.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
        thick.append(radii[k] + (radii[k + 1] - radii[k]) * f)
    return out, thick


def skin(family: str, f, cols: int, rows: int, thick, root=None, rough: float = 0.0, seed: int = 1) -> list:
    """A bent sheet with thickness: f(u, v) gives its outer face, u and v run from 0 to 1; thick may be a function too."""
    rng, bm, e = np.random.default_rng(seed), bmesh.new(), 1e-3
    front, back = [], []
    for i in range(rows + 1):
        for j in range(cols + 1):
            u, v = j / cols, i / rows
            p = Vector(f(u, v))
            du, dv = Vector(f(min(1, u + e), v)) - Vector(f(max(0, u - e), v)), Vector(f(u, min(1, v + e))) - Vector(f(u, max(0, v - e)))
            n = du.cross(dv)
            n = n.normalized() if n.length > 1e-12 else Vector((0, 0, 1))
            p += Vector(rng.uniform(-rough, rough, 3))
            front.append(bm.verts.new(p))
            back.append(bm.verts.new(p - n * (thick(u, v) if callable(thick) else thick)))
    at = lambda grid, i, j: grid[i * (cols + 1) + j]
    for i in range(rows):
        for j in range(cols):
            for grid in (front, back):
                bm.faces.new((at(grid, i, j), at(grid, i, j + 1), at(grid, i + 1, j + 1), at(grid, i + 1, j)))
    rim = [(0, j) for j in range(cols)] + [(i, cols) for i in range(rows)] + [(rows, j) for j in range(cols, 0, -1)] + [(i, 0) for i in range(rows, 0, -1)]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        bm.faces.new((at(front, *a), at(front, *b), at(back, *b), at(back, *a)))
    bmesh.ops.triangulate(bm, faces=bm.faces)
    return P._piece(bm, family, root)


def shell(family: str, mid, size, axis, open_at, shut_at: float, around, cols: int, rows: int, thick, root=None, rough: float = 0.0, seed: int = 1) -> list:
    """Part of a hollow egg that is open towards `axis`: open_at(a) = where its broken edge runs (degrees from the axis), around = from which to which angle."""
    turn = Vector(axis).normalized().to_track_quat("Z", "Y").to_matrix()

    def f(u, v):
        a = math.radians(around[0] + (around[1] - around[0]) * u)
        b = math.radians(open_at(a) + (shut_at - open_at(a)) * v)
        w = turn @ Vector((math.sin(b) * math.cos(a), math.sin(b) * math.sin(a), math.cos(b)))
        return Vector(mid) + Vector((w.x * size[0], w.y * size[1], w.z * size[2]))
    return skin(family, f, cols, rows, thick, root, rough, seed)


def smooth(family: str, at, r: float, tall: float, count: int, root=None) -> list:
    """A round polished stone, a little flatter from front to back."""
    points = []
    for i in range(count):
        z, a = 1 - 2 * (i + 0.5) / count, i * 2.399963
        w = math.sqrt(1 - z * z)
        points.append(Vector(at) + Vector((r * w * math.cos(a), 0.84 * r * w * math.sin(a), tall * r * z)))
    return P._piece(P._hull(points, 2), family, root)


def moved(piece: list, by, tilt=(0, 0, 0), about=None) -> list:
    about = Vector(about) if about else Vector()
    for o in O.S._flat(piece):
        o.data.transform(Matrix.Translation(about + Vector(by)) @ P.forge_turn(tilt) @ Matrix.Translation(-about))
    return piece


# --------------------------------------------------------------------------
# Rock: every ore lies in the kind it is found in
# --------------------------------------------------------------------------
ROCK = lambda hexa, more="": f"Paint#{hexa}~r0.95~e0.16~d0.6~t0.5~N1~U1{more}"
SHALE, SAND = ROCK("4B4A50", "~L1"), ROCK("8A7458", "~L0.9~I0.5")
BASALT, CALCITE = ROCK("4A4F49", "~J0.4"), "Paint#D9D2C4~r0.45~e0.4~d0.6~N0.4~J0.5~I0.35~U0.8~t0.2"
OCHRE = ROCK("7C4632", "~L0.8~I0.7")
LIME = ROCK("A39C8C", "~J0.6~I0.3")
QUARTZ = "Paint#E4DED6~r0.28~e0.45~d0.55~N0.35~J0.8~I0.7~U0.7~t0.1"
MARBLE = ROCK("C9C6C0", "~L0.45~P0.35").replace("~N1", "~N0.6")
SCHIST = "Paint#3E4147~r0.42~e0.35~d0.6~t0.4~N0.8~L1~P0.9~U0.7"
ZOISITE = ROCK("4F8A45", "~P1~J0.3").replace("~r0.95", "~r0.7")
PUMICE = ROCK("8E8781", "~P0.6")


def crag(family: str, at, half, seed: int, rot=(0, 0, 0), top: float = 0.7, planes: int = 24) -> list:
    """A weathered rock: many uneven planes instead of a few clean ones."""
    return facet(family, at, half, seed, planes, rot, top, low(0.7, -0.9), squash=0.42)


def slab(family: str, half, seed: int, sides: int = 9) -> list:
    """One layer of rock: flat above and below, its rim broken off upright."""
    rng, points = np.random.default_rng(seed), []
    for j in range(sides):
        a = 2 * math.pi * (j + rng.uniform(-0.3, 0.3)) / sides
        c, d = math.cos(a), math.sin(a)
        k = rng.uniform(0.88, 1.06) / (abs(c) ** 5 + abs(d) ** 5) ** 0.2
        for z in (-1, 1):
            q = k * rng.uniform(0.95, 1.0)
            points.append(Vector((q * c * half[0], q * d * half[1], z * half[2] * rng.uniform(0.82, 1.0))))
    return P._piece(P._hull(points, 5), family, None)


def beds(family: str, at, half, count: int, seed: int, rot=(0, 0, 0), jag: float = 0.12, tones=None) -> list:
    """Rock in layers: flat slabs on each other, each broken off a little further in or out."""
    rng, made, turn = np.random.default_rng(seed), [], P.forge_turn(rot)
    thick = rng.uniform(0.6, 1.4, count)
    thick *= 2 * half[2] / thick.sum()
    z = -half[2]
    for i, t in enumerate(thick):
        k = 1 - 0.10 * i / count
        c = Vector((rng.uniform(-jag, jag) * half[0], rng.uniform(-jag, jag) * half[1], z + t / 2))
        piece = slab(tones[i % len(tones)] if tones else family, (half[0] * k * rng.uniform(0.9, 1.05), half[1] * k * rng.uniform(0.9, 1.05), 0.53 * t), seed + 7 * i)
        for o in O.S._flat(piece):
            o.data.transform(Matrix.Translation(at) @ turn @ Matrix.Translation(c))
        made.append(piece)
        z += t
    return made


def carved(family: str, at, half, scoops, level: int = 3, rot=(0, 0, 0), root=None) -> list:
    """A lump with hollows struck out of it: scoops = (way, how deep, how wide). Where two hollows meet stands a sharp ridge."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=level, radius=1.0)
    half = Vector(half)
    for v in bm.verts:
        v.co = Vector((v.co.x * half.x, v.co.y * half.y, v.co.z * half.z))
    for way, deep, r in scoops:
        way = Vector(way).normalized()
        skin_ = 1 / math.sqrt(sum((way[k] / half[k]) ** 2 for k in range(3)))
        c = way * (skin_ - deep + r)
        for v in bm.verts:
            d = v.co - c
            if d.length < r:
                v.co = c + d.normalized() * r
    bm.transform(Matrix.Translation(at) @ P.forge_turn(rot))
    return P._piece(bm, family, root)


def spread(count: int, seed: int, deep, wide) -> list:
    """Hollows all over a lump."""
    rng, made = np.random.default_rng(seed), []
    for i in range(count):
        z, a = 1 - 2 * (i + 0.5) / count, i * 2.399963 + rng.uniform(-0.5, 0.5)
        made.append(((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z), rng.uniform(*deep), rng.uniform(*wide)))
    return made


def prism(family: str, at, way, rings, sides: int = 6, spin: float = 0.0, dark: float = 0.5) -> list:
    """A crystal given by its rings (height, radius), steps and all: nothing is smoothed away."""
    at, way, tall = Vector(at), Vector(way).normalized(), rings[-1][0]
    return limb(family, [at + way * z for z, _ in rings], [q for _, q in rings], sides, 1.0, lambda co: 1 - (co - at).dot(way) / (tall * dark), spin)


# --------------------------------------------------------------------------
# The twelve
# --------------------------------------------------------------------------
def coal():
    """A seam in the hillside: black shining coal, cracked into blocks, between beds of grey shale and a roof of brown sandstone."""
    bright, dull = "Paint#141419~r0.12~e0.6~d0.1~R0.6~N0.25~L0.4", "Paint#26242A~r0.7~e0.12~d0.1~N0.8~L0.8"
    tilt, turn = (0, -7, 6), P.forge_turn((0, -7, 6))
    here = lambda x, y, z: turn @ Vector((x, y, z))
    ore, rng = {"A": [], "B": [], "C": []}, np.random.default_rng(5)
    z = 0.95
    for row, tall in enumerate((0.52, 0.17, 0.68, 0.13, 0.40, 0.62, 0.15, 0.36)):  # thick and thin bands, each split upright at its own places
        x, thin = -4.0 + rng.uniform(-0.15, 0.4), tall < 0.2
        while x < 3.8:
            w = min(2.05 - 0.5 * x, rng.uniform(1.0, 1.9) if thin else rng.uniform(0.32, 1.05))
            out = rng.uniform(-0.28, 0.28) + (0.0 if row < 5 else 0.35) - (0.25 if row < 2 else 0)
            mesh = "A" if row >= 5 and x < 0.3 else "B" if x < 0 else "C"
            ore[mesh].append(block(dull if thin or rng.random() < 0.2 else bright, here(x + w, -0.75 + out, z + tall / 2), (0.98 * w, 1.15, 0.5 * tall), (rng.uniform(-3, 3), -7 + rng.uniform(-2, 2), 6 + rng.uniform(-8, 8)), chip=0.03 if thin else 0.12, seed=int(10 * x) + 90 * row + 60))
            x += 2 * w + 0.03
        z += tall
    for i, (x, y, q) in enumerate(((-2.4, -3.0, 0.62), (-1.1, -3.4, 0.42), (0.3, -3.1, 0.7), (1.5, -3.6, 0.38), (2.6, -2.9, 0.55), (-3.4, -2.6, 0.34), (0.9, -2.5, 0.4))):
        ore["B" if x < 0 else "C"].append(facet(bright, (x, y, 0.55 * q), (q, 0.85 * q, 0.75 * q), 40 + i, 9, (20 * i, 12, 47 * i), 0.95, None, squash=0.3))
    stone = beds(SHALE, here(0, 0.3, 0.35), (4.6, 2.6, 0.65), 2, 3, tilt)
    stone += beds(SHALE, here(0.1, 1.5, 2.6), (4.3, 1.5, 1.7), 2, 8, tilt)
    stone += beds(SAND, here(0.35, 0.65, 5.05), (4.4, 2.3, 1.15), 4, 12, tilt, 0.09, (SHALE, SAND, SHALE, SAND))
    stone += [crag(SAND, (-4.3, -1.5, 0.1), (0.9, 0.8, 0.7), 5, (0, 10, 30)), crag(SHALE, (4.3, -1.6, 0.0), (1.0, 0.8, 0.6), 6, (0, -12, 10))]
    return stone, ore, [facet(LIGHT, here(0.3, -0.6, 2.0), (0.5, 0.4, 0.4), 2, 9)], []


def copper():
    """Native copper: it grew like a tree, branch on branch of knobbly metal, green where air and water have got at it."""
    raw_, green = "Paint#C8642C~r0.26~m0.4~e0.8~d0.6~b0.1~N0.4~H0.3~v0.2", "Paint#A0552F~r0.45~m0.3~e0.5~d0.6~b0.1~N0.6~H0.4~v0.95"
    ore, rng = {"A": [], "B": [], "C": []}, np.random.default_rng(11)

    def branch(mesh, at, way, tall, r, depth):
        """A bent, flattened twig with buds of metal along it; it splits like a fern."""
        way = way.normalized()
        aside = way.cross(Vector((0, 1, 0))).normalized()
        pts, rad = along([at, at + way * 0.5 * tall + aside * rng.uniform(-0.12, 0.12) * tall, at + way * tall + Vector((0, rng.uniform(-0.2, 0.1) * tall, 0))], [r, 1.05 * r, 0 if depth else 0.5 * r], 4 if depth else 5)
        ore[mesh].append(limb(green if at.z < 1.0 or rng.random() < 0.2 else raw_, pts, rad, 5 if depth < 2 else 4, 0.5, low(1.2, -0.4), rng.uniform(0, 6), 0.26, int(rng.integers(1, 9999))))
        if depth == 2 or tall < 1.2:
            return
        if depth < 2:
            for k in range(5 if depth == 0 else 4):
                t = 0.24 + (0.16 if depth == 0 else 0.18) * k
                p = pts[0].lerp(pts[-1], t)
                turn_ = math.radians((46 + rng.uniform(-10, 14)) * (1 if k % 2 else -1))
                branch(mesh, p, way * math.cos(turn_) + aside * math.sin(turn_) + Vector((0, rng.uniform(-0.45, 0.15), 0)), tall * (0.62 - 0.42 * t) * rng.uniform(0.85, 1.15), (0.62 if depth == 0 else 0.7) * r, depth + 1)
    for mesh, x, y, lean, tall, r in (("A", 0.1, 0.3, 0.05, 5.2, 0.52), ("B", -1.3, 0.1, -0.55, 4.0, 0.44), ("B", -1.9, -0.9, -0.9, 2.6, 0.36), ("C", 1.4, 0.2, 0.55, 4.2, 0.44), ("C", 2.0, -0.8, 1.0, 2.7, 0.36), ("C", 0.3, -1.4, 0.15, 2.0, 0.34)):
        branch(mesh, Vector((x, y, 0.5)), Vector((lean, -0.12, 1)), tall, r, 0 if tall > 2.5 else 1)
    for mesh, at, half, seed in (("B", (-1.2, -0.4, 0.75), (1.35, 1.1, 0.75), 3), ("C", (1.2, -0.5, 0.7), (1.4, 1.1, 0.7), 5)):
        ore[mesh].append(lump(green, at, half, seed, (0, 0, 20), 18))
    stone = [crag(BASALT, (-2.6, 0.9, 0.5), (1.7, 1.6, 1.5), 4, (4, -10, 14)), crag(BASALT, (2.6, 1.1, 0.4), (1.7, 1.6, 1.3), 19, (-4, 12, -16)), crag(BASALT, (0.0, 1.7, 0.8), (2.0, 1.1, 1.7), 23, (6, 0, 0)), crag(CALCITE, (-2.6, -1.6, 0.0), (1.2, 0.9, 0.8), 12, (0, 12, 30)), crag(BASALT, (2.7, -1.7, 0.0), (1.2, 0.9, 0.7), 15, (0, 14, -20)), crag(CALCITE, (0.6, -2.4, -0.1), (0.9, 0.6, 0.5), 16)]
    return stone, ore, [facet(LIGHT, (0.0, 0.5, 0.8), (0.4, 0.4, 0.4), 2, 9)], []


def iron():
    """Kidney ore: haematite in swelling domes, one over the other like a boiling pot, polished red-black. One has broken and shows its fibres, all running out from the middle."""
    kidney, worn, fibre = "Paint#4A2A2A~r0.16~m0.45~e0.55~d0.75~b0.12~H0.25~N0.10", "Paint#6B3830~r0.34~m0.25~e0.5~d0.8~b0.12~N0.35~U0.4", "Paint#8A4A3C~r0.45~m0.3~e0.6~d0.3~g~N0.4"
    ore, rng = {"A": [], "B": [], "C": []}, np.random.default_rng(3)
    mid = Vector((0.0, 0.9, 1.3))
    for i in range(27):
        z = 1 - 1.15 * (i + 0.5) / 27
        a = i * 2.399963
        w = math.sqrt(max(0.0, 1 - z * z))
        way = Vector((w * math.cos(a), w * math.sin(a), z))
        if way.y > 0.55:
            continue
        q = rng.uniform(0.62, 1.35) * (1.15 if z > 0.3 else 0.95)
        at = mid + Vector((way.x * 2.65, way.y * 1.7, way.z * 2.25))
        mesh = "A" if way.z > 0.55 and way.x < 0.35 else "B" if way.x < 0 else "C"
        ore[mesh].append(smooth(kidney if i % 4 else worn, at, q, 1.0, 26 if q < 0.9 else 34, low(0.8, -0.6)))
    ore["B"].append(crag(OCHRE, mid, (2.5, 1.7, 2.1), 9))
    hub, face = Vector((1.55, -1.75, 0.35)), Vector((-0.25, -1, 0.5)).normalized()  # the broken one
    ore["C"].append(P.cut(smooth(worn, hub, 1.55, 1.0, 60), hub + face * 0.25, face))
    for i in range(11):  # its fibres
        t = 2 * math.pi * i / 11
        side = face.orthogonal().normalized()
        out = side * math.cos(t) + face.cross(side) * math.sin(t)
        ore["C"].append(limb(fibre, [hub + face * 0.42, hub + face * 0.34 + out * 0.75, hub + face * 0.22 + out * 1.36], [0.10, 0.27, 0.36], 4, 0.45, None, 0.8, 0.1, i))
    ore["B"] += [P.cut(smooth(kidney, (-2.2, -2.2, 0.15), 0.85, 0.8, 34), (-2.2, -2.2, 0.0), (0, 0, -1)), smooth(kidney, (-0.6, -2.5, 0.1), 0.5, 0.8, 24)]
    stone = beds(OCHRE, (0.0, 0.8, 0.15), (3.9, 2.5, 0.7), 3, 3, (3, 4, 0)) + [crag(OCHRE, (-3.2, 1.7, 0.7), (1.3, 1.3, 1.9), 4, (4, -14, 8)), crag(OCHRE, (3.2, 1.8, 0.6), (1.3, 1.3, 1.7), 19, (-4, 16, -10)), crag(OCHRE, (0.0, 2.9, 1.0), (2.4, 0.9, 2.2), 23)]
    return stone, ore, [facet(LIGHT, mid + Vector((0.2, -1.2, 0.3)), (0.3, 0.3, 0.3), 2, 9)], []


def lead():
    """Galena: lead ore grows in heavy cubes, one pushed through the other, with stairs broken into their corners. On pale limestone."""
    a, b, c = ("Paint#8A8E9A~r0.24~m0.6~e0.95~d0.55~N0.22~H0.2", "Paint#6E727E~r0.34~m0.55~e0.85~d0.6~N0.3~H0.4", "Paint#A4A9B4~r0.18~m0.6~e1~d0.5~N0.15")
    ore, rng = {"A": [], "B": [], "C": []}, np.random.default_rng(6)

    def cubes(mesh, at, half, rot, tone, stairs):
        """One crystal, with steps where layers have split away."""
        ore[mesh].append(block(tone, at, (half, half, half), rot, (1, 1), 0.035 * half, int(rng.integers(1, 999)), low(at[2] - 0.2 * half, at[2] - 1.7 * half)))
        turn_ = P.forge_turn(rot)
        for sx, sy, sz, q, tall in stairs:
            c_ = Vector(at) + turn_ @ Vector((sx * half * (1 - q + 0.10), sy * half * (1 - q + 0.10), sz * half * (1 - tall + 0.16)))
            ore[mesh].append(block(c if tone != c else a, c_, (half * q, half * q, half * tall), rot, (1, 1), 0.03 * half, int(rng.integers(1, 999))))
    cubes("A", (-0.35, 0.2, 3.7), 1.45, (24, 28, 18), c, ((1, -1, 1, 0.55, 0.4), (-1, -1, -1, 0.4, 0.5)))
    cubes("B", (-1.9, -0.2, 1.7), 1.35, (8, -12, 34), a, ((1, -1, 1, 0.5, 0.45), (-1, -1, 1, 0.35, 0.3)))
    cubes("C", (1.5, -0.1, 1.9), 1.6, (-10, 14, -22), b, ((-1, -1, 1, 0.6, 0.35), (-1, -1, 1, 0.32, 0.62)))
    cubes("C", (0.1, -1.6, 1.0), 0.95, (12, 6, 12), a, ((1, -1, 1, 0.5, 0.4),))
    for mesh, at, half, rot in (("B", (-3.1, -1.4, 0.6), 0.6, (20, 30, 8)), ("C", (3.0, -1.2, 0.75), 0.72, (-16, 24, 40)), ("B", (-1.3, -2.3, 0.35), 0.42, (6, 10, 55)), ("C", (1.7, -2.4, 0.4), 0.5, (14, -8, 20)), ("C", (2.75, 0.5, 2.7), 0.62, (30, 10, 5)), ("B", (-2.9, 0.7, 2.7), 0.55, (12, 40, 0)), ("A", (0.95, -0.55, 3.85), 0.6, (40, 12, 8))):
        cubes(mesh, at, half, rot, (a, b, c)[int(rng.integers(3))], ())
    stone = [crag(LIME, (-2.6, 1.3, 0.6), (1.8, 1.5, 1.9), 9, (4, -10, 14)), crag(LIME, (2.9, 1.5, 0.5), (1.7, 1.5, 1.7), 19, (-4, 14, -16)), crag(LIME, (0.2, 2.1, 1.1), (2.3, 1.0, 2.5), 23, (6, 0, 0)), crag(LIME, (0.0, -0.5, 0.0), (3.6, 2.4, 0.75), 31, (0, 0, 10), 0.85), crag(CALCITE, (-3.3, -2.0, -0.05), (0.9, 0.7, 0.6), 33, (0, 8, 25))]
    return stone, ore, [facet(LIGHT, (0.1, -0.9, 2.2), (0.4, 0.3, 0.4), 2, 9)], []


def silver():
    """Wire silver: thin and thick threads pushed out of white calcite, bent and tangled, bright at the tips and tarnished black below."""
    pale, dark = "Paint#D5D9DE~r0.16~m0.55~e0.9~d0.85~b0.08~H0.25~N0.12", "Paint#8E9096~r0.3~m0.5~e0.7~d0.95~b0.08~H0.8~N0.2"
    ore, rng = {"A": [], "B": [], "C": []}, np.random.default_rng(21)

    def wire(mesh, at, way, tall, r, coil, turns, side):
        """Rises in a lazy bow, then rolls over; ribbed, thinner all the way."""
        at, way = Vector(at), Vector(way).normalized()
        out = Vector(side)
        out = (out - way * out.dot(way)).normalized()
        depth = way.cross(out)
        n = max(5, int(7 * turns) + 3)
        pts, rad = [at, at + way * 0.45 * tall - out * rng.uniform(0.02, 0.12) * tall + depth * rng.uniform(-0.08, 0.08) * tall], [r, 0.92 * r]
        for i in range(n + 1):
            t = i / n
            a = 2 * math.pi * turns * t
            q = coil * (1 - 0.62 * t)
            pts.append(at + way * (tall + q * math.sin(a)) + out * (coil - q * math.cos(a)) + depth * 0.9 * coil * t * (1 if r > 0.2 else -1))
            rad.append(max(0.035, r * (0.9 - 0.72 * t)))
        ore[mesh].append(limb(pale if rng.random() < 0.7 else dark, pts, rad, 5 if r > 0.2 else 4, 0.8, low(at.z + 0.5 * tall, at.z - 0.2), rng.uniform(0, 6), 0.12, int(rng.integers(1, 9999))))
    for mesh, at, way, tall, r, coil, turns, side in (("A", (0.0, 0.2, 0.9), (0.08, -0.1, 1), 4.4, 0.46, 1.35, 0.85, (1, -0.3, 0)), ("B", (-0.7, 0.3, 0.9), (-0.42, 0.0, 1), 3.6, 0.38, 1.1, 0.8, (-1, -0.2, 0)), ("C", (0.8, 0.1, 0.9), (0.62, -0.1, 1), 2.9, 0.36, 1.0, 0.9, (1, 0.1, 0)), ("B", (-0.9, -0.5, 0.7), (-0.75, -0.4, 1), 1.9, 0.30, 0.8, 1.0, (-1, 0, 0)), ("C", (0.2, 0.9, 1.0), (0.25, 0.2, 1), 5.0, 0.30, 0.9, 0.75, (-1, 0.1, 0))):
        wire(mesh, at, way, tall, r, coil, turns, side)
    for i in range(20):  # the fine ones, a tangle round the thick
        a = rng.uniform(-math.pi, math.pi)
        way = Vector((0.85 * math.cos(a), -0.40 * abs(math.sin(a)), rng.uniform(0.9, 1.8)))
        mesh = "A" if i in (2, 9) else "B" if way.x < 0 else "C"
        wire(mesh, (0.9 * math.cos(a), -0.2 - 0.7 * abs(math.sin(a)), 0.75), way, rng.uniform(1.5, 4.4), rng.uniform(0.08, 0.17), rng.uniform(0.3, 1.0), rng.uniform(0.35, 0.8), (rng.choice([-1, 1]), rng.uniform(-0.5, 0.3), 0))
    slate = ROCK("3A3B42", "~L0.5")
    stone = [block(CALCITE, at, half, rot, (0.9, 0.9), 0.06, 7 + i, low(0.6, -1), shear=(0.22, 0.0)) for i, (at, half, rot) in enumerate((((-0.9, 0.4, 0.55), (1.2, 1.1, 0.85), (6, -14, 24)), ((0.9, 0.3, 0.5), (1.25, 1.1, 0.8), (-4, 12, -18)), ((0.0, -0.9, 0.2), (1.0, 0.8, 0.6), (8, 4, 8)), ((-2.0, -0.8, 0.15), (0.75, 0.7, 0.5), (0, 16, 40)), ((2.1, -0.9, 0.15), (0.7, 0.65, 0.55), (0, -12, 10))))]
    stone += [crag(slate, (-2.6, 1.3, 0.6), (1.6, 1.5, 2.0), 4, (4, -14, 14)), crag(slate, (2.7, 1.4, 0.5), (1.6, 1.5, 1.7), 19, (-3, 16, -16)), crag(slate, (0.1, 2.2, 0.9), (2.2, 1.0, 2.2), 23, (6, 3, 0)), crag(slate, (-1.6, -2.1, -0.1), (1.0, 0.7, 0.5), 12, (0, 12, 30)), crag(slate, (1.2, -2.3, -0.1), (0.9, 0.6, 0.45), 15)]
    return stone, ore, [facet(LIGHT, (0.0, -0.3, 1.0), (0.6, 0.5, 0.4), 2, 9)], []


def cold_iron():
    """Iron that fell from the sky: a black, thumb-marked lump half sunk in the rock it shattered, split on one side, where the metal shows its crossed pattern under frost."""
    crust, cut_ = "Paint#2B2D33~r0.42~m0.45~e0.7~d0.6~b0.1~N0.35~I0.35", "Paint#7F95AB~r0.16~m0.6~e0.8~d0.1~W1~i0.4"
    mid, half, rot = Vector((-0.1, 0.4, 2.35)), (3.5, 2.4, 2.7), (0, 24, 10)
    whole = lambda tone: carved(tone, mid, half, spread(34, 4, (0.42, 0.75), (0.7, 1.2)), 4, rot, low(1.0, -0.4))
    face = Vector((0.42, -1, 0.30)).normalized()
    spot = mid + face * 1.25
    body = P.cut(whole(crust), spot, face)
    for o in O.S._flat(body):  # the fresh break: its faces take the other surface
        points = [v.co.copy() for v in o.data.vertices if abs((v.co - spot).dot(face)) < 0.02]
    plate = P._piece(P._hull([p + face * s for p in points for s in (0.07, -0.2)], 2), cut_, None)
    across = lambda parts, k: P.cut(parts, mid + Vector((0.5, 0, 0.45)), Vector((0.75, 0.1, 0.8)) * k)
    twin = P.cut(whole(crust), spot, face)
    plate2 = P._piece(P._hull([p + face * s for p in points for s in (0.07, -0.2)], 2), cut_, None)
    ore = {"A": [across(body, -1), across(plate, -1)], "B": [across(twin, 1), across(plate2, 1)],
           "C": [carved(crust, (2.9, -2.0, 0.45), (0.85, 0.7, 0.65), spread(9, 8, (0.12, 0.2), (0.3, 0.5)), 2), carved(crust, (-2.7, -2.4, 0.3), (0.6, 0.5, 0.45), spread(8, 9, (0.1, 0.15), (0.25, 0.4)), 2), facet(cut_, (0.9, -3.1, 0.15), (0.5, 0.42, 0.3), 5, 9)]}
    ice = ROCK("5C6672", "~J0.7")
    stone = []
    for i in range(9):  # slabs thrown up round the blow, leaning away from it
        t = 2 * math.pi * (i + 0.2) / 9
        tall = 1.7 + 1.1 * math.sin(t) + 0.6 * (i % 2)
        at = Vector((3.5 * math.cos(t), 0.4 + 2.9 * math.sin(t), 0.25 * tall))
        stone.append(moved(crag(ice, at, (1.25, 0.5, tall), 24 + i, (0, 0, math.degrees(t) + 90), 0.6, 16), (0, 0, 0), (-30 * math.sin(t), 30 * math.cos(t), 0), at))
    return stone, ore, [facet(LIGHT, mid + Vector((0.4, -1.2, -1.0)), (0.5, 0.4, 0.4), 2, 9)], []


def gold():
    """Gold in quartz: a white vein stands between two walls of dark rock, and the metal fills its cracks in sheets, leaves and nuggets."""
    leaf, nugget = "Paint#D79A26~r0.22~m0.55~e0.9~d0.6~b0.14~N0.5", "Paint#C4861E~r0.26~m0.55~e0.85~d0.65~b0.16~N0.4~h0.5"
    ore, rng, quartz = {"A": [], "B": [], "C": []}, np.random.default_rng(8), []
    cells = (((-0.95, 0.3, 1.3), (1.35, 1.35, 1.6), 3), ((1.0, 0.2, 1.2), (1.3, 1.4, 1.5), 5), ((0.0, 0.5, 3.3), (1.5, 1.3, 1.45), 7), ((-1.05, 0.7, 4.7), (1.0, 1.0, 1.3), 9), ((0.85, 0.6, 5.0), (1.0, 1.05, 1.45), 11), ((1.45, 0.6, 3.3), (0.85, 1.1, 1.0), 13), ((-1.5, 0.6, 3.2), (0.8, 1.1, 1.0), 15), ((0.0, 0.8, 6.1), (0.8, 0.8, 1.0), 17))
    for z, q in ((1.5, 1.5), (3.6, 1.6), (5.0, 1.0)):
        ore["B" if z < 3 else "C" if z < 5 else "A"].append(facet(leaf, (0.0, 0.62 if z < 5 else 0.75, z), (q, 1.05, 1.35), int(10 * z), 18, (0, 0, 10 * z), 0.95, None, squash=0.2))
    for at, half, seed in cells:
        half = tuple(0.90 * h for h in half)
        quartz.append(facet(QUARTZ, at, half, seed, 16, (8 * (seed % 3), 6 * (seed % 5) - 12, 30 * seed), 0.85, low(0.6, -1), squash=0.3))
    seams_ = ((("A"), [(-0.4, -0.55, 6.0), (-0.1, -0.75, 5.0), (-0.15, -0.85, 4.35), (0.2, -0.95, 3.9)], 0.24), ("B", [(-1.9, -0.45, 4.0), (-1.1, -0.85, 3.85), (-0.35, -1.05, 3.0), (-0.65, -1.15, 2.3), (-0.05, -1.25, 1.5), (0.05, -1.35, 0.4)], 0.28), ("C", [(2.1, -0.4, 4.3), (1.15, -0.75, 4.05), (0.95, -0.9, 3.2), (0.75, -1.15, 2.6), (1.5, -1.05, 2.0)], 0.26), ("C", [(0.1, -1.25, 2.1), (0.9, -1.3, 2.45)], 0.2))
    for k, (mesh, way, r) in enumerate(seams_):  # metal in the joints: a broad rough band with leaves standing off it
        pts, rad = along(way, [0.6 * r, *[r] * (len(way) - 2), 0.5 * r], 4 * len(way) - 3)
        ore[mesh].append(limb(leaf, pts, [0.62 * q for q in rad], 5, 0.8, None, 0.3, 0.45, 30 + k))
        for i, p in enumerate(pts[1:-1:2]):
            q = r * rng.uniform(1.1, 2.3)  # a leaf: thin, ragged, lying against the quartz
            ore[mesh].append(facet(leaf, p + Vector((rng.uniform(-0.4, 0.4), -0.10, rng.uniform(-0.25, 0.25))), (q, 0.05, q * rng.uniform(0.35, 0.7)), int(rng.integers(1, 999)), 8, (rng.uniform(-22, 22), rng.uniform(-80, 80), rng.uniform(-25, 25)), 0.8, None, squash=0.6))
    ore["A"].append(lump(nugget, (0.05, -0.75, 5.35), (0.42, 0.36, 0.5), 4, (0, 14, 0), 14))
    ore["B"].append(lump(nugget, (-0.55, -1.35, 2.9), (0.52, 0.42, 0.45), 5, (0, 24, 0), 14))
    ore["C"] += [lump(nugget, (1.05, -1.25, 2.75), (0.4, 0.34, 0.44), 6, (0, -20, 0), 14), lump(nugget, (0.7, -2.7, 0.12), (0.5, 0.42, 0.32), 9, (0, 0, 30), 13), lump(nugget, (-0.8, -3.0, 0.08), (0.34, 0.28, 0.24), 10, (0, 0, 30), 11)]
    wall = ROCK("4C4A50", "~L0.6~J0.6")
    stone = quartz + [crag(wall, (-2.9, 0.9, 1.5), (1.35, 1.7, 3.0), 4, (3, 9, 8), 0.7), crag(wall, (2.95, 0.9, 1.3), (1.35, 1.7, 2.7), 19, (-3, -10, -8), 0.7), crag(wall, (0.0, 2.0, 1.8), (2.4, 0.9, 3.0), 23), crag(wall, (-2.9, -1.5, 0.0), (1.0, 0.8, 0.8), 12, (0, 12, 30)), crag(QUARTZ, (2.3, -1.8, 0.0), (0.8, 0.65, 0.6), 15, (0, 14, -20)), crag(QUARTZ, (-1.7, -2.5, -0.05), (0.5, 0.4, 0.4), 16)]
    return stone, ore, [facet(LIGHT, (0.1, -0.7, 2.6), (0.4, 0.3, 0.4), 2, 9)], []


def amethyst():
    """A geode taller than a man: a warty brown crust of old lava, a ring of banded agate, and inside a carpet of short points, milky at the foot and violet at the tip."""
    a, b, c = ("Paint#6A2FB0~r0.08~e0.7~d0.15~Q0.8", "Paint#4E1F92~r0.08~e0.7~d0.15~Q0.8", "Paint#8347C4~r0.08~e0.7~d0.15~Q0.8")
    mid, face = Vector((0.0, 1.2, 4.3)), (0.12, -1, 0.06)
    wild = lambda at, deep, off: lambda t: at + deep * math.sin(2 * t + off) + 0.7 * deep * math.sin(5 * t + 2 * off) + 0.4 * deep * math.sin(11 * t)
    crust = ROCK("5B4B3E", "~J0.35~I0.4")
    stone = [shell(crust, mid + Vector((0, 0.3, 0)), (3.95, 3.4, 5.0), face, wild(75, 7, 0.5), 172, span, 9, 4, 0.6, low(1.0, -0.6), 0.24, 20 + i) for i, span in enumerate(((-62, 28), (31, 118), (121, 205), (208, 295)))]
    stone.append(shell("Paint#8C9AA6~r0.25~e0.5~d0.6~b0.1", mid + Vector((0, 0.16, 0)), (3.55, 2.95, 4.55), face, wild(72, 6, 0.5), 104, (0, 360), 24, 1, 0.25, low(1.2, -0.6), 0.05, 31))
    stone.append(shell("Paint#D8D3DA~r0.25~e0.5~d0.6~b0.1", mid + Vector((0, 0.10, 0)), (3.3, 2.75, 4.28), face, wild(69, 6, 0.5), 158, (0, 360), 20, 4, 0.25, low(1.2, -0.6), 0.03, 32))
    stone += [crag(crust, (-3.1, -1.2, -0.1), (1.2, 0.9, 0.8), 31, (-10, 6, 12)), crag(crust, (3.0, -1.1, -0.1), (1.3, 1.0, 0.9), 33, (-10, -10, -30))]
    ore, rng = {"A": [], "B": [], "C": []}, np.random.default_rng(4)
    for i in range(70):  # points shoulder to shoulder over the whole hollow
        k = math.sqrt((i + 0.5) / 70)
        t = i * 2.399963
        at = mid + Vector((3.05 * k * math.cos(t), 2.3 * math.sqrt(max(0.0, 1.02 - k * k)) + 0.05, 3.9 * k * math.sin(t)))
        to = mid + Vector((0, -2.2, 0)) - at
        size = rng.uniform(0.65, 1.25) * (1.0 if k > 0.45 else 0.9)
        mesh = "A" if (math.sin(t) > 0.3 and k > 0.4 and math.cos(t) > -0.35) else "B" if math.cos(t) < 0 else "C"
        ore[mesh].append(crystal((a, b, c)[int(rng.integers(3))], at, to + Vector(rng.normal(scale=0.35, size=3)), 0.50 * size, 1.15 * size, 6, rng.uniform(0, 1), tip=0.6, chisel=0.12, flare=0.95, dark=0.75))
    ore["C"] += [crystal(a, (1.2, -1.9, 0.2), (0.8, -0.5, 0.35), 0.4, 1.1, 6, 0.3, tip=0.5, chisel=0.1, dark=0.7), crystal(b, (-1.0, -2.2, 0.15), (-0.9, -0.2, 0.35), 0.32, 0.9, 6, 0.1, tip=0.5, chisel=0.1, dark=0.7)]
    return stone, ore, [facet(LIGHT, mid + Vector((0, 2.3, -0.4)), (0.5, 0.3, 0.5), 2, 11)], []


def sapphire():
    """Sapphire as it is dug from marble: six-sided spindles, fat in the middle, stepped like stacked plates, broken off flat at the end."""
    a, b = "Paint#123187~r0.09~e0.75~d0.35~N0.14~L0.5", "Paint#1D47A6~r0.11~e0.75~d0.35~N0.18~L0.5"

    def spindle(tone, at, way, r, tall, spin, seed):
        """Thin, fat, thin again; every step is a ledge you could lay a coin on."""
        rng, rings, n = np.random.default_rng(seed), [], 6
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            q = lambda t: r * (0.36 + 0.70 * math.sin(math.pi * (0.10 + 0.80 * t)) ** 1.2) * (1 - 0.16 * t)
            step = 1 + 0.035 * rng.uniform(0.3, 1) * (1 if i % 2 else -1)
            rings += [(tall * t0 + (0.02 if i else 0), q(t0) * step), (tall * t1 - 0.02, q(t1) * step)]
        return prism(tone, at, way, rings, 6, spin, 0.45)
    big = lambda: spindle(a, (0.1, 0.4, -0.3), (0.20, -0.16, 1), 2.05, 9.6, 0.35, 1)
    tip, foot = snap(big(), big, 0.60, (0.35, -0.2))
    ore = {"A": [tip], "B": [foot, spindle(b, (-1.5, 0.3, 0.0), (-0.62, -0.2, 1), 1.15, 6.0, 0.1, 2), spindle(a, (-1.5, -1.3, 0.1), (-0.8, -0.65, 0.8), 0.72, 3.1, 0.6, 3)],
           "C": [spindle(b, (1.7, 0.2, 0.0), (0.85, -0.25, 1), 1.0, 5.0, 0.5, 4), spindle(a, (1.0, -1.6, 0.0), (0.45, -0.9, 0.75), 0.66, 2.7, 0.2, 5), spindle(b, (-0.5, -3.1, 0.22), (1, -0.15, 0.06), 0.36, 1.5, 0.2, 6)]}
    stone = [crag(MARBLE, (-2.8, 1.2, 0.5), (1.9, 1.7, 1.7), 27, (6, -14, -15)), crag(MARBLE, (2.9, 1.2, 0.4), (1.9, 1.7, 1.5), 24, (8, 14, 20)), crag(MARBLE, (0.0, 2.0, 0.8), (2.4, 1.1, 2.3), 23), crag(MARBLE, (0.0, -0.9, 0.0), (2.6, 1.6, 0.85), 29, (0, 0, 15), 0.8), crag(MARBLE, (-3.0, -1.9, -0.1), (1.1, 0.8, 0.7), 33, (-10, -10, -30)), crag(MARBLE, (2.9, -1.9, -0.1), (1.2, 0.8, 0.6), 34, (-6, 10, 10))]
    return stone, ore, [facet(LIGHT, (0.0, -1.5, 0.7), (0.6, 0.4, 0.4), 2, 9)], []


def obsidian():
    """Volcanic glass: a black block with shell-shaped hollows struck out of it, ripples running over them and edges like razors, in the grey froth it cooled from."""
    glass, brown = "Paint#0D0B10~r0.03~e0.42~d0~R1", "Paint#1C100E~r0.04~e0.42~d0~R1~L0.6"
    half, at, rot = (2.9, 2.2, 4.3), Vector((0.0, 0.5, 3.6)), (4, 10, 14)
    hollows = [((-0.7, -1, 0.5), 0.85, 2.6), ((0.8, -1, -0.1), 0.95, 2.4), ((0.1, -1, 1.5), 0.9, 2.2), ((-0.5, -1, -0.7), 0.7, 1.9), ((1, 0.1, 0.9), 0.9, 2.4), ((-1, 0.0, -0.1), 0.8, 2.6), ((-0.7, 0.4, 1.3), 1.0, 2.6), ((0.5, -0.9, 0.62), 0.55, 1.2), ((-0.12, -1, 0.05), 0.35, 1.1), ((0.9, -0.5, -0.9), 0.5, 1.5), ((0.4, 0.3, 1.0), 0.7, 1.8)]
    whole = lambda: carved(glass, at, half, hollows, 4, rot)
    tip, rest = snap(whole(), whole, 0.62, (0.5, -0.25))
    ore = {"A": [tip], "B": [rest, carved(brown, (-2.6, -1.3, 1.0), (1.15, 0.9, 1.5), [((-0.4, -1, 0.5), 0.4, 1.0), ((0.8, -1, 0.1), 0.4, 1.0), ((0.1, -0.6, 1), 0.35, 0.9), ((-1, 0, 0), 0.3, 1.0)], 2, (0, -16, 0))],
           "C": [carved(brown, (2.6, -1.4, 0.8), (1.25, 0.9, 1.25), [((0.4, -1, 0.5), 0.4, 1.1), ((-0.8, -1, 0.1), 0.4, 1.0), ((0.1, -0.6, 1), 0.35, 0.9), ((1, 0, 0), 0.3, 1.0)], 2, (0, 18, 0)), carved(glass, (0.4, -2.9, 0.2), (0.85, 0.6, 0.35), [((0, -0.6, 1), 0.2, 0.7), ((0.8, 0, 0.7), 0.15, 0.5)], 2, (0, 12, 20)), facet(glass, (-1.3, -3.1, 0.1), (0.5, 0.3, 0.16), 3, 7, (0, 15, 40))]}
    stone = [crag(PUMICE, (-3.3, 1.5, 0.4), (1.7, 1.7, 1.8), 24, (6, -14, 10)), crag(PUMICE, (3.3, 1.6, 0.3), (1.7, 1.7, 1.6), 27, (6, 14, -10)), crag(PUMICE, (0.0, 2.6, 0.7), (2.4, 1.1, 2.3), 23), crag(PUMICE, (0.0, -0.4, -0.1), (3.6, 2.3, 0.75), 31, (0, 0, 12), 0.85), crag(PUMICE, (-3.1, -2.4, 0.0), (0.9, 0.7, 0.6), 33)]
    return stone, ore, [facet(LIGHT, at + Vector((0, 0.2, -2.0)), (0.4, 0.4, 0.4), 2, 12)], []


def emerald():
    """Emerald in mica schist: long six-sided columns with flat ends, grooved down their length and cloudy inside, crossing each other through glittering dark slabs and white quartz."""
    a, b = "Paint#0E7F45~r0.10~e0.75~d0.5~g~N0.3", "Paint#0A6236~r0.12~e0.75~d0.5~g~N0.35"

    def column(tone, at, way, r, tall, spin):
        return prism(tone, at, way, [(-0.4, 0.95 * r), (0.55 * tall, r), (0.57 * tall, 0.965 * r), (tall - 0.05 * r, 0.965 * r), (tall, 0.88 * r)], 6, spin, 0.4)
    big = lambda: column(a, (0.2, 0.3, 0.0), (0.13, -0.12, 1), 1.5, 9.0, 0.35)
    tip, foot = snap(big(), big, 0.58, (0.5, -0.4))
    ore = {"A": [tip], "B": [foot, column(b, (-0.7, 0.2, 0.3), (-0.62, -0.18, 1), 0.98, 7.0, 0.1), column(a, (-1.5, -1.0, 0.1), (-0.95, -0.55, 0.7), 0.62, 3.9, 0.6), column(b, (-0.6, 1.1, 0.5), (-0.22, 0.1, 1), 0.7, 8.2, 0.2)],
           "C": [column(a, (1.2, 0.1, 0.2), (0.72, -0.22, 1), 0.88, 5.9, 0.5), column(b, (0.9, -1.4, 0.0), (0.3, -0.8, 1), 0.55, 3.0, 0.2), column(a, (2.4, -0.7, 0.0), (1.0, -0.2, 0.42), 0.5, 3.0, 0.3), column(b, (-1.2, -3.0, 0.3), (1, -0.1, 0.03), 0.3, 1.7, 0.5)]}
    stone = []
    for i, (at, half, rot) in enumerate((((-3.4, 0.2, 1.0), (2.3, 2.0, 1.15), (0, 58, 10)), ((3.5, 0.3, 0.8), (2.1, 2.0, 1.1), (0, -52, -8)), ((0.2, 2.4, 1.6), (3.0, 2.4, 1.0), (72, 0, 0)))):  # the slabs stand on edge and lean outwards
        stone += beds(SCHIST, at, half, 4, 10 + 5 * i, rot, 0.14)
    stone += [crag(QUARTZ, (-0.2, -0.7, 0.15), (2.2, 1.5, 0.95), 29, (0, 0, 15), 0.75), crag(SCHIST, (-3.0, -1.9, -0.05), (1.1, 0.8, 0.45), 33, (0, -10, -30)), crag(SCHIST, (2.7, -2.1, -0.05), (1.2, 0.8, 0.45), 34, (0, 10, 10)), crag(QUARTZ, (1.3, -2.8, -0.05), (0.5, 0.4, 0.35), 35)]
    return stone, ore, [facet(LIGHT, (0.0, -1.4, 0.8), (0.6, 0.4, 0.4), 2, 9)], []


def ruby():
    """Ruby in zoisite: short, broad six-sided tables of deep red, stacked and half buried in a boulder of bright green rock flecked with black."""
    a, b = "Paint#A00C3A~r0.16~e0.8~d0.3~N0.3~L0.3", "Paint#7C0830~r0.2~e0.75~d0.3~N0.35~L0.35"

    def table(tone, at, way, r, tall, spin, seed):
        """Flat and broad, with smaller plates grown on its face."""
        rng = np.random.default_rng(seed)
        q = [1.0, rng.uniform(0.74, 0.84), rng.uniform(0.45, 0.56)]
        rings = [(-0.6 * r, 0.96 * r), (0.45 * tall, r), (0.47 * tall, 0.95 * r), (0.80 * tall, 0.95 * r), (0.81 * tall, q[1] * r), (0.91 * tall, q[1] * r), (0.92 * tall, q[2] * r), (tall, q[2] * r)]
        return prism(tone, at, way, rings, 6, spin, 0.2)
    mid = Vector((0.0, 1.0, 3.6))
    body = carved(ZOISITE, mid, (4.0, 2.5, 4.2), spread(16, 7, (0.3, 0.8), (1.5, 2.6)), 3, (0, 12, 0), low(1.0, -0.8))
    ore = {"A": [table(a, (0.55, -0.75, 5.7), (0.32, -1, 0.55), 1.75, 1.25, 0.3, 1)],
           "B": [table(a, (-1.35, -1.0, 3.1), (-0.45, -1, 0.22), 2.05, 1.35, 0.1, 2), table(b, (-2.7, 0.0, 5.3), (-0.8, -0.8, 0.6), 1.05, 0.95, 0.4, 3), table(b, (-0.5, -1.0, 0.9), (-0.1, -1, 0.35), 0.95, 0.9, 0.6, 4)],
           "C": [table(b, (1.9, -0.75, 2.7), (0.55, -1, 0.15), 1.5, 1.25, 0.5, 5), table(a, (3.05, 0.3, 4.6), (1, -0.7, 0.4), 0.95, 0.9, 0.2, 6), table(a, (1.3, -3.0, 0.2), (0.25, -0.5, 1), 0.8, 0.55, 0.2, 7), table(b, (-1.6, -3.0, 0.15), (-0.3, -0.3, 1), 0.55, 0.4, 0.5, 8)]}
    stone = [body, crag(ZOISITE, (-3.5, -0.9, 0.1), (1.3, 1.1, 1.0), 31, (-6, 6, 12)), crag(ZOISITE, (3.5, -0.8, 0.0), (1.4, 1.1, 0.9), 33, (-6, -10, -30)), crag(ZOISITE, (0.2, -2.4, -0.1), (0.9, 0.6, 0.45), 35)]
    return stone, ore, [facet(LIGHT, (0.0, -1.2, 1.7), (0.4, 0.4, 0.4), 2, 9)], []


VEINS = {"CoalB": coal, "CopperB": copper, "IronB": iron, "LeadB": lead, "SilverB": silver, "ColdIronB": cold_iron, "GoldB": gold, "AmethystB": amethyst, "SapphireB": sapphire, "ObsidianB": obsidian, "EmeraldB": emerald, "RubyB": ruby}
FIRE = {"AmethystB": (0.7, 0.55, 0.3), "SapphireB": (0.45, 0.6, 0.25), "EmeraldB": (0.45, 0.65, 0.25), "RubyB": (0.8, 0.45, 0.0)}  # only what light can pass through; see ores.LIT
FACING = set()
IN_ROCK = {"SilverB", "CopperB"}  # threads and twigs are too thin for a crack: it runs through the rock they stand in
LIGHT_AT = {"AmethystB": (0.0, 2.6, 2.8), "RubyB": (0.0, -1.2, 1.4)}  # elsewhere the light stands in the foot
