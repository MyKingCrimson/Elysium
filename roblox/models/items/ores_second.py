"""A second shape for every common and rare ore, none of them a bunch of crystals (user, Dec 31: "more variety on each of them").

Purpose: each ore is found in a way of its own: a buried tree, a poured metal, a shelled ball, a geode, frozen fire ...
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


def shards(ball: list, tones, mid, n: int, gap: float, hollow: float = 0.0, turn: float = 0.4, root=None) -> list:
    """A round stone burst into n pieces that still lie in their places: [(way out from the middle, piece)]. hollow = how far from the middle a piece begins."""
    whole = [v.co.copy() for o in O.S._flat(ball) if o["layer"] == "lo" for v in o.data.vertices]
    O.M._drop(ball)
    ways, made = [], []
    for i in range(n):
        z, a = 1 - 2 * (i + 0.5) / n, i * 2.399963 + turn
        ways.append(Vector((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z)))
    for i, w in enumerate(ways):
        bm = P._hull(whole, 3)
        for q in ways:
            if q is not w and w.dot(q) > -0.2:
                _slice(bm, mid - (q - w).normalized() * gap / 2, q - w)
        if hollow:
            _slice(bm, mid + w * hollow, -w)
        points = [v.co.copy() for v in bm.verts]
        bm.free()
        if len(points) > 3:
            made.append((w, P._piece(P._hull(points, 7), tones[i % len(tones)], root)))
    return made


def _slice(bm, at, normal) -> None:
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=normal, clear_outer=True)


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


def coal():
    """A forest that burned under the mountain: a black trunk still standing on its roots, its broken length beside it, rings in the breaks."""
    bark, ring, pale = "Paint#15151A~r0.6~e0.3~d0.2~g", "Paint#24252D~r0.3~e0.6~d0.2", "Paint#4A4E5A~r0.25~e0.6~d0.2"
    char = lambda top, bottom: lambda co: max(0.0, (top - co.z) / (top - bottom))
    lean = lambda z: Vector((-0.7 + 0.045 * z * z, 0.5 - 0.04 * z, z))
    ore = {"A": [], "B": [], "C": []}
    for i in range(11):  # long plates of burnt bark, each broken off at its own height
        t = 2 * math.pi * i / 11
        out = Vector((math.cos(t), math.sin(t), 0))
        tall = (4.4, 5.6, 5.0, 3.4, 4.7, 5.9, 3.9, 2.7, 3.3, 2.5, 3.8)[i]
        r = lambda z: 0.98 + 0.75 * math.exp(-1.5 * max(z, 0))
        path = [lean(z) + out * r(z) for z in (-0.4, 0.4, 0.5 * tall, tall)]
        ore["A" if tall > 4.6 else "B"].append(limb(bark, path, [0.52, 0.44, 0.40, 0.30], 4, 0.9, char(1.0, -0.4), t, 0.12, i))
    ore["B"].append(limb(ring, [lean(-0.3), lean(1.5), lean(3.0)], [1.2, 0.95, 0.9], 9, 1.0, char(1.0, -0.4), seed=3))
    for k, (r, tone) in enumerate(((0.74, pale), (0.52, ring), (0.32, pale))):
        ore["B"].append(solid_of(tone, lean(3.0), (0.25, -0.3, 1), [(-0.1, r), (0.10 * (k + 1), 0.95 * r)], 9, 0.1 * k, 0.1))
    ore["A"].append(limb(bark, [lean(3.2) + Vector((0.6, 0, 0)), lean(3.7) + Vector((1.5, -0.2, 0)), lean(4.7) + Vector((2.0, -0.3, 0))], [0.42, 0.33, 0.2], 5, seed=6))
    way = Vector((0.75, -1, 0.16)).normalized()
    log = Vector((1.9, 0.2, 0.8))
    ends = [solid_of(tone, log + way * 2.02, way, [(-0.1, r), (0.07 * (k + 1), 0.96 * r)], 9, 0.1 * k, 0.1) for k, (r, tone) in enumerate(((0.80, pale), (0.60, ring), (0.38, pale), (0.17, ring)))]
    roots = [limb(bark, [Vector((-0.7, 0.4, 0.7)), Vector((-0.7 + 1.5 * math.cos(a), 0.4 + 1.5 * math.sin(a), 0.5)), Vector((-0.7 + r * math.cos(a + 0.2), 0.4 + r * math.sin(a + 0.2), 0.05)), Vector((-0.7 + (r + 0.9) * math.cos(a + 0.1), 0.4 + (r + 0.9) * math.sin(a + 0.1), -0.5))], [0.6, 0.5, 0.36, 0.12], 5, seed=i, rough=0.12) for i, (a, r) in enumerate(((-2.7, 2.5), (-1.8, 2.7), (-1.0, 2.2), (2.6, 2.4)))]
    ore["B"] += roots
    ore["C"] = [limb(bark, [log - way * 1.4, log, log + way * 1.0, log + way * 2.05], [0.9, 1.0, 0.92, 0.95], 9, 1.0, char(0.4, -0.6), rough=0.12, seed=8), *ends, limb(bark, [log + way * 0.4, log + way * 0.7 + Vector((0.5, 0.2, 0.7)), log + way * 0.8 + Vector((0.7, 0.3, 1.4))], [0.34, 0.27, 0.2], 5, seed=4)]
    stone = rocks([((-2.9, 1.4, 0.3), (1.0, 1.1, 1.4), 44, (4, -18, 10), STONE("67656E")), ((1.3, 2.0, 0.4), (1.6, 0.9, 1.6), 41, (12, 10, 6), STONE("7E7A80")), ((-2.9, -1.6, -0.1), (0.7, 0.6, 0.5), 47, (0, 10, 40), STONE("8C837A"))])
    return stone, ore, [facet(LIGHT, (0.5, -0.4, 0.4), (0.7, 0.6, 0.3), 2, 9)], []


def copper():
    """Metal that once ran: it wells over a ledge in the boulder, hangs down in a heavy curtain and lies below in a pool."""
    c, d = O.COPPER + "~b0.2~h0.5", O.COPPER_DARK + "~b0.2~h0.5"
    green = STONE("847F74", "~v0.85")
    stone = rocks([((-0.9, 1.5, 1.8), (2.3, 1.5, 3.1), 4, (4, -5, 14), STONE("85807C")), ((1.7, 1.6, 1.2), (1.7, 1.5, 2.3), 19, (-4, 9, -16), green), ((-2.7, 0.2, 0.3), (1.0, 1.1, 1.3), 23, (4, -12, 0), green), ((2.8, -0.4, 0.0), (0.9, 0.8, 0.8), 12, (0, 12, 30), STONE("77726E"))])

    fall = lambda tone, pts, r, flat, seed: limb(tone, pts, r, 8, flat, None, 0.39, 0.07, seed)
    ore = {"A": [fall(c, [(-0.5, 1.7, 4.55), (-0.5, 0.6, 4.6), (-0.45, -0.25, 4.25), (-0.4, -0.7, 3.3), (-0.3, -0.85, 2.4), (-0.25, -0.98, 1.6), (-0.22, -1.0, 0.95)], [1.0, 1.45, 1.35, 0.95, 0.72, 0.5, 0.2], 0.4, 1), fall(d, [(-1.35, 1.2, 4.0), (-1.4, 0.3, 3.95), (-1.35, -0.4, 3.3), (-1.2, -0.75, 2.3), (-1.0, -0.95, 1.3), (-0.9, -1.0, 0.8)], [0.5, 0.6, 0.62, 0.5, 0.45, 0.2], 0.6, 7)],
           "B": [fall(d, [(-0.4, -0.55, 2.7), (-0.3, -0.8, 1.9), (-0.25, -1.15, 0.95), (-0.2, -1.8, 0.35), (-0.1, -2.9, 0.08), (0.0, -3.5, -0.05)], [0.9, 0.85, 1.05, 1.7, 2.1, 1.3], 0.24, 3)],
           "C": [fall(c, [(1.6, 1.6, 3.35), (1.65, 0.5, 3.35), (1.75, -0.35, 2.9), (1.85, -0.75, 1.9), (1.9, -1.0, 0.9), (2.0, -1.5, 0.25), (2.1, -2.2, -0.05)], [0.7, 0.85, 0.8, 0.6, 0.62, 1.0, 0.7], 0.4, 5), lump(c, (-2.3, -2.4, 0.05), (0.5, 0.42, 0.34), 15, (0, 0, 20), 12), lump(d, (1.5, -3.3, 0.02), (0.36, 0.3, 0.2), 14, (0, 0, 20), 10)]}
    return stone, ore, [facet(LIGHT, (0.1, 0.0, 1.3), (0.5, 0.4, 0.8), 2, 9)], []


def iron():
    """A ball the size of a man, grown shell round shell like an onion of rust. It has split: half the shell lies on the ground, the bright iron stands bare."""
    rust, dark, raw = O.RUST, O.RUST_DARK, "Paint#6F737E~r0.34~m0.6~e0.9~d0.7~b0.15~h0.7"
    mid = Vector((-0.3, 0.6, 2.2))
    ball = lambda tone, r, seed, at=mid: facet(tone, at, (r, r, 0.96 * r), seed, 24, (10, 20, 30), 1.0, low(0.9, -0.4), squash=0.1)
    slope = Vector((0.75, -1, 0.75)).normalized()
    outer = lambda: P.cut(ball(rust, 2.55, 5), mid + slope * 0.1, slope)
    left, right = snap(outer(), outer, 0.55, (0.9, 0.3))
    second = P.cut(ball(raw.replace("6F737E", "3B3A42"), 2.28, 8), mid + slope * 0.42, slope + Vector((0.25, 0, -0.1)))
    third = P.cut(ball(rust, 2.0, 9), mid + slope * 0.72, slope + Vector((-0.2, 0, 0.2)))
    core = facet(raw, mid + slope * 0.32, (1.5, 1.5, 1.5), 11, 24, (0, 0, 0), 1.0, None, squash=0.22)
    fallen, side = Vector((2.5, -1.7, 0.9)), Vector((-0.35, 0.1, 1)).normalized()
    bowl = P.cut(ball(rust, 1.7, 5, fallen), fallen - side * 0.25, side)
    lining = P.cut(ball(dark, 1.48, 8, fallen), fallen - side * 0.42, side)
    ore = {"A": [left], "B": [right, second], "C": [third, core, bowl, lining, facet(rust, (-2.2, -1.7, 0.2), (0.55, 0.55, 0.52), 33, 16, (0, 0, 0), 1.0, None, squash=0.12), block(rust, (0.4, -2.6, 0.0), (0.7, 0.4, 0.14), (8, 6, 25), chip=0.1, seed=3), block(dark, (-0.8, -2.2, 0.0), (0.45, 0.3, 0.12), (0, 10, -25), chip=0.1, seed=5)]}
    stone = rocks([((-2.7, 1.2, 0.2), (1.2, 1.3, 1.2), 4, (4, -14, 8), STONE("7B7472")), ((2.2, 1.5, 0.3), (1.3, 1.3, 1.4), 19, (-4, 18, -10), STONE("8D7C70")), ((-0.2, 2.6, 0.4), (1.8, 0.8, 1.4), 23, (6, 0, 0), STONE("6C6769"))])
    return stone, ore, [facet(LIGHT, mid + slope * 1.2, (0.3, 0.3, 0.3), 2, 9)], []


def lead():
    """So soft and so heavy that it hangs: thick grey sheets, laid over the stone like wet blankets, sagging to the ground on both sides."""
    a, b, wet = METAL("6B727F", 0.5, 0.35, 0.6, "~b0.1"), METAL("505662", 0.55, 0.35, 0.55, "~b0.1"), METAL("868D9A", 0.32, 0.5, 0.7, "~b0.1")

    def sheet(tone, y, wide, thick, pts, seed):
        """A slab over the stone from left to right; wide = half its depth."""
        n = len(pts)
        return limb(tone, [(x, y + 0.05 * i, z) for i, (x, z) in enumerate(pts)], [thick * (1.25 if i in (0, n - 1) else 1) for i in range(n)], 8, wide / thick, None, 0.39, 0.05, seed)
    ore = {"A": [sheet(wet, -0.75, 0.85, 0.27, [(-1.5, 2.55), (-1.15, 3.35), (-0.3, 4.0), (0.6, 4.05), (1.35, 3.4), (1.75, 2.3), (1.85, 1.35)], 1)],
           "B": [sheet(a, 0.3, 1.55, 0.30, [(-3.3, 0.05), (-2.75, 0.3), (-2.3, 1.2), (-1.9, 2.4), (-1.0, 3.2), (0.1, 3.55), (1.1, 3.1), (1.7, 2.1)], 2)],
           "C": [sheet(b, -0.35, 1.75, 0.32, [(-1.6, 1.5), (-1.0, 2.35), (0.1, 2.9), (1.4, 2.55), (2.1, 1.7), (2.45, 0.75), (2.9, 0.2), (3.7, 0.05)], 3), block(wet, (-1.1, -2.5, 0.05), (0.75, 0.5, 0.17), (4, 6, 20), chip=0.1, seed=4), block(b, (0.6, -2.9, 0.0), (0.45, 0.35, 0.13), (0, 8, -25), chip=0.1, seed=5)]}
    stone = rocks([((-0.1, 0.4, 0.8), (2.35, 1.85, 2.75), 4, (0, 0, 14), STONE("77716C")), ((-2.7, 1.8, 0.5), (1.2, 1.1, 1.6), 9, (4, -10, 14), STONE("67656A")), ((2.8, 1.6, 0.4), (1.2, 1.2, 1.5), 19, (-4, 14, -16), STONE("8B8177")), ((0.3, 2.4, 1.1), (1.9, 0.8, 2.6), 23, (6, 0, 0), STONE("67656A"))])
    return stone, ore, [facet(LIGHT, (0.2, -1.6, 0.9), (0.5, 0.3, 0.4), 2, 9)], []


def silver():
    """Wire silver: it squeezed out of the rock as thread and wound itself up, a nest of rams' horns."""
    pale, dull = METAL("CDD4DD", 0.2, 0.5, 0.9, "~b0.08"), METAL("98A1AD", 0.28, 0.5, 0.85, "~b0.08")

    def horn(tone, at, up, side, tall, coil, r, turns, seed):
        """Rises, then rolls in on itself towards `side`."""
        at, up, side = Vector(at), Vector(up).normalized(), Vector(side).normalized()
        side = (side - up * side.dot(up)).normalized()
        out = up.cross(side)
        n, path, radii = 11, [at, at + up * tall * 0.5], [r, 1.12 * r]
        for i in range(n + 1):
            t = i / n
            a = 2 * math.pi * turns * t
            q = coil * (1 - 0.72 * t)
            path.append(at + up * (tall + q * math.sin(a)) + side * (coil - q * math.cos(a)) + out * 0.55 * coil * t)
            radii.append(r * (1.05 - 0.78 * t))
        return limb(tone, path, radii, 5, 1.0, low(at.z + 0.35 * tall, at.z - 0.5), seed=seed)
    ore = {"A": [horn(pale, (0.0, 0.5, 0.2), (0.06, -0.05, 1), (1, -0.25, 0), 4.6, 1.55, 0.5, 1.3, 1)],
           "B": [horn(dull, (-0.8, 0.3, 0.2), (-0.35, -0.05, 1), (-1, -0.3, 0), 3.4, 1.15, 0.4, 1.25, 2), horn(pale, (-0.6, -0.8, 0.0), (-0.25, -0.45, 1), (-1, -0.2, 0), 1.7, 0.75, 0.28, 1.3, 3), horn(dull, (0.2, 1.3, 0.3), (0.1, 0.1, 1), (-1, 0.1, 0), 5.6, 1.0, 0.36, 1.2, 7)],
           "C": [horn(pale, (1.0, 0.0, 0.1), (0.5, -0.15, 1), (1, -0.2, 0), 2.5, 1.0, 0.36, 1.35, 4), horn(dull, (0.4, -1.0, 0.0), (0.2, -0.55, 1), (1, -0.4, 0), 1.3, 0.65, 0.26, 1.3, 5), horn(pale, (1.7, -0.7, 0.0), (0.7, -0.4, 1), (1, 0, 0), 0.9, 0.5, 0.22, 1.2, 6)]}
    stone = rocks([((-2.5, 1.0, 0.9), (1.5, 1.8, 2.2), 4, (4, -14, 14), STONE("54545F")), ((2.7, 1.2, 0.7), (1.5, 1.8, 1.9), 19, (-3, 18, -16), STONE("646470")), ((0.2, 2.5, 1.2), (2.2, 1.1, 2.4), 23, (6, 3, 0), STONE("4B4B57")), ((-1.9, -1.8, 0.0), (1.1, 0.8, 0.7), 12, (0, 12, 30), STONE("7B7674")), ((0.9, -2.3, -0.1), (0.8, 0.6, 0.6), 15, (0, 14, -20), STONE("54545F"))])
    return stone, ore, [facet(LIGHT, (0.0, 0.0, 0.3), (0.9, 0.7, 0.5), 2, 9)], []


def cold_iron():
    """It pulls: a black heart wedged between two stones, and every nail of iron in the rock has turned to stand on it."""
    nail, deep = "Paint#3E5468~r0.4~m0.4~e0.9~d0.8~i0.55", "Paint#2E4055~r0.45~m0.4~e0.8~d0.8~i0.55"
    mid = Vector((0.0, 0.0, 3.3))
    ore = {"A": [], "B": [], "C": []}
    for i in range(30):
        z = 1 - 2 * (i + 0.5) / 30
        a = i * 2.399963
        way = Vector((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z))
        if way.y > 0.65 or z < -0.72:
            continue
        rng = np.random.default_rng(i)
        tall, r = rng.uniform(2.2, 3.6) * (1.15 if z > 0.3 else 0.85), rng.uniform(0.24, 0.36)
        mesh = "A" if z > 0.45 else "B" if way.x < 0 else "C"
        ore[mesh].append(solid_of(nail if i % 2 else deep, mid + way * 0.5, way, [(0, 0.9 * r), (0.35 * tall, r), (tall, 0.0)], 4, a, 0.5))
    ore["B"].append(facet(deep, mid, (1.25, 1.2, 1.25), 7, 16, (0, 0, 0), 1.0, None, squash=0.15))
    for i, (x, y, z, s) in enumerate(((-2.7, -0.5, 1.6, -1), (2.6, -0.6, 1.3, 1), (-1.4, -2.2, 0.5, -1), (1.7, -2.2, 0.4, 1))):
        way = mid - Vector((x, y, z))
        ore["B" if s < 0 else "C"].append(solid_of(nail, (x, y, z), way, [(-0.4, 0.22), (0.9, 0.2), (1.6, 0.0)], 4, 0.4 * i, 0.6))
    stone = rocks([((-2.3, 0.9, 1.0), (1.4, 1.7, 2.3), 4, (4, 8, 14), STONE("5A6474")), ((2.3, 1.0, 0.8), (1.4, 1.7, 2.1), 19, (-4, -8, -16), STONE("6B7585")), ((0.1, 2.0, 1.1), (1.9, 1.0, 2.3), 23, (6, 0, 0), STONE("4D5666")), ((-1.5, -1.9, -0.1), (1.1, 0.8, 0.8), 12, (-10, 8, 20), STONE("6B7585")), ((1.6, -2.0, -0.1), (1.1, 0.8, 0.7), 15, (-10, -8, -20), STONE("5A6474"))])
    return stone, ore, [facet(LIGHT, mid + Vector((0.2, -1.0, -1.2)), (0.6, 0.4, 0.5), 2, 9)], []


def gold():
    """A boulder that burst long ago and was mended by gold: every piece back in its place, the metal standing in all the seams and welling out at the top."""
    g, d = METAL("C8932E", 0.3, 0.5, 0.5), METAL("A87324", 0.36, 0.5, 0.45)
    mid = Vector((0.0, 0.6, 3.0))
    tones = [STONE(t) for t in ("6E6C78", "5F5D6B", "857B72", "585666")]
    ball = facet(tones[0], mid, (3.3, 2.8, 3.5), 21, 26, (0, 0, 20), 0.92, None, squash=0.1)
    stone = [moved(piece, w * 0.12, (4 * w.y, 4 * w.x, 0), mid + w * 2.4) for w, piece in shards(ball, tones, mid, 14, 0.34, root=low(1.3, -0.5)) if w.z < 0.86]
    stone += rocks([((-3.7, -1.3, 0.0), (0.9, 0.8, 0.7), 12, (0, 12, 30), STONE("857B72")), ((3.6, -1.0, 0.0), (1.0, 0.8, 0.8), 15, (0, 14, -20), STONE("6E6C78"))])
    core = lambda: facet(g + "~b0.2~h0.6", mid, (3.12, 2.62, 3.3), 21, 26, (0, 0, 20), 0.92, None, squash=0.1)
    top, rest = snap(core(), core, 0.62, (0.2, -0.3))
    ore = {"A": [lump(g, (0.1, 0.4, 6.3), (1.25, 1.1, 0.95), 33, (10, 14, 8), 18), lump(d, (-1.0, 0.2, 5.9), (0.6, 0.55, 0.6), 11, (0, -22, 0), 12)], "B": [top, rest],
           "C": [lump(d, (1.05, 0.0, 5.8), (0.6, 0.55, 0.55), 8, (0, 26, 0), 12), limb(g, [(0.55, -1.9, 2.3), (0.62, -2.35, 1.4), (0.7, -2.6, 0.5), (0.9, -3.1, 0.0)], [0.28, 0.34, 0.4, 0.75], 6, 0.6, seed=3), lump(g, (1.0, -3.2, 0.05), (0.75, 0.5, 0.25), 10, (0, 0, 20), 12), lump(d, (-1.2, -3.2, 0.05), (0.38, 0.32, 0.28), 14, (0, 0, 40), 10)]}
    return stone, ore, [facet(LIGHT, mid + Vector((0.3, -2.0, 0.2)), (0.4, 0.3, 0.4), 2, 9)], []


def amethyst():
    """A geode taller than a man, broken open towards you: plain grey egg outside, a hollow full of violet teeth of glass inside, all pointing at its middle."""
    a, b = CLEAR("7A48B0"), CLEAR("6236A0")
    mid = Vector((0.0, 1.2, 4.2))
    stone = []
    for i in range(12):
        t = 2 * math.pi * (i + 0.5) / 12
        at = mid + Vector((3.55 * math.cos(t), 0.2 + 0.5 * math.sin(3 * t), 4.05 * math.sin(t)))
        stone.append(facet(STONE(("6E6A7C", "5B5769", "857B78")[i % 3]), at, (1.25, 1.75, 1.05), 24 + i, 11, (0, -math.degrees(t) + 90, 0), 0.95, low(1.0, -0.6), squash=0.22))
    stone += [facet(STONE("4C485A"), mid + Vector((x, 2.0, z)), (2.2, 0.9, 2.2), 60 + k, 12, (0, 0, 40 * k), 0.95, None) for k, (x, z) in enumerate(((-1.5, 1.7), (1.5, 1.6), (-1.5, -1.6), (1.5, -1.7)))]
    stone += rocks([((-3.1, -1.4, -0.1), (1.1, 0.8, 0.8), 31, (-10, 6, 12), STONE("857B78")), ((2.9, -1.3, -0.1), (1.2, 0.9, 0.9), 33, (-10, -10, -30), STONE("6E6A7C"))])
    ore = {"A": [], "B": [], "C": []}
    rng = np.random.default_rng(4)
    for i in range(22):
        t = 2 * math.pi * i / 13 + (0.24 if i >= 13 else 0)
        deep = i >= 13
        k = 0.98 if not deep else 0.62
        at = mid + Vector((2.75 * k * math.cos(t), 0.5 if not deep else 1.25, 3.25 * k * math.sin(t)))
        aim_ = mid + Vector((0, -1.3 if not deep else -2.6, 0)) - at
        size = rng.uniform(0.75, 1.15) * (1.35 if math.sin(t) < -0.45 and not deep else 1.0) * (0.85 if deep else 1)
        mesh = "A" if (math.sin(t) < -0.3 and math.cos(t) < 0.2) else "B" if math.cos(t) < 0 else "C"
        ore[mesh].append(crystal(a if i % 2 else b, at, aim_, 0.52 * size, 2.15 * size, 5, 0.4 * i, dark=0.5))
    ore["C"] += [crystal(a, (1.2, -1.6, 0.25), (0.8, -0.5, 0.25), 0.36, 1.4, 5, 0.3, dark=0.3), crystal(b, (-0.9, -2.1, 0.2), (-0.9, -0.2, 0.3), 0.28, 1.1, 5, 0.1, dark=0.3)]
    return stone, ore, [facet(LIGHT, mid + Vector((0, 1.35, -0.2)), (1.4, 0.4, 1.7), 2, 11)], []


def sapphire():
    """Star sapphire: one great smooth round stone in a cup of broken rock, and in its depth a star with six rays that follows you."""
    a, b = "Paint#1E46A6~r0.06~e0.25~d0.75~b0.5~x1", "Paint#18378A~r0.06~e0.25~d0.75~b0.4"
    mid = Vector((0.0, 0.2, 3.9))

    shade = lambda z, r: lambda co: max(0.0, (z - 0.35 * r - co.z) / (0.8 * r))
    drop = lambda at, r, n: smooth(b, at, r, 1.0, n, shade(at[2], r))
    ore = {"A": [smooth(a, mid, 3.3, 1.1, 90, shade(mid.z, 3.3))], "B": [drop((-3.1, -1.7, 0.75), 0.95, 34), drop((-1.2, -3.0, 0.25), 0.42, 18)], "C": [drop((3.0, -1.7, 0.95), 1.15, 38), drop((1.3, -3.0, 0.3), 0.55, 20)]}
    stone = []
    for i in range(9):  # the cup: pieces of rock that lean away from the stone
        t = 2 * math.pi * (i + 0.3) / 9
        tall = 2.6 + 1.4 * math.sin(t) + (0.7 if i % 2 else 0)
        stone.append(facet(STONE(("66707F", "535C6C", "7F7C7A")[i % 3]), (3.05 * math.cos(t), 0.5 + 2.75 * math.sin(t), 0.35 * tall - 0.4), (1.25, 0.8, max(0.9, tall)), 24 + i, 11, (0, 0, math.degrees(t) + 90), 0.55, O.GROUND, squash=0.25))
        moved(stone[-1], (0, 0, 0), (-14 * math.sin(t), 14 * math.cos(t), 0), (3.05 * math.cos(t), 0.5 + 2.75 * math.sin(t), 0))
    return stone, ore, [facet(LIGHT, (0.0, -2.1, 0.5), (0.8, 0.4, 0.4), 2, 9)], []


def obsidian():
    """A black glass egg as high as a house door, cracked all over: something bright was shut in it, and the pieces at the top have begun to lift."""
    g, h = "Paint#16111F~r0.07~e0.9~d0.2", "Paint#241A34~r0.07~e0.9~d0.2"
    mid = Vector((0.0, 0.6, 4.1))
    ball = facet(g, mid, (3.4, 3.0, 4.5), 21, 28, (0, 0, 20), 0.86, None, squash=0.08)
    ore = {"A": [], "B": [], "C": []}
    for w, piece in shards(ball, (g, h), mid, 16, 0.30, 1.6, 0.9):
        if w.z > 0.35:  # lifted, the higher the further
            k = (w.z - 0.3) * (1.9 if w.x > -0.2 else 1.1)
            moved(piece, w * k + Vector((0, 0, 0.55 * k)), (18 * k * w.y, 18 * k * w.x, 12 * k), mid + w * 2.6)
        ore["A" if w.z > 0.35 else "B" if w.x < 0 else "C"].append(piece)
    stone = rocks([((-3.6, 1.6, 0.4), (1.6, 1.7, 1.8), 24, (6, -20, 10), STONE("4A444C")), ((3.6, 1.7, 0.3), (1.6, 1.7, 1.6), 27, (6, 22, -10), STONE("5B5358")), ((-2.1, -2.7, 0.0), (1.3, 0.9, 0.9), 31, (-16, -6, 12), STONE("5B5358")), ((2.2, -2.7, 0.0), (1.3, 0.9, 0.8), 33, (-16, 10, -20), STONE("423D46"))])
    return stone, ore, [facet(LIGHT, mid + Vector((0, 0, 0.3)), (2.5, 2.1, 2.9), 2, 14)], []


def emerald():
    """An old root came down through the mountain, found the stone first and closed its fist round it."""
    a, b = "Paint#1F7A48~r0.12~e1~d0.95", "Paint#14603A~r0.12~e1~d0.95"
    wood, bark = "Paint#4A392B~r0.9~e0.3~d0.5~g~t0.5~y1", "Paint#3A2E25~r0.9~e0.3~d0.5~g~t0.5~y1"
    big = partial(solid_of, a, (0.35, 0.2, 0.2), (0.16, -0.10, 1), [(-0.5, 1.75), (5.6, 2.05), (7.0, 1.35)], 6, 0.35, 0.8)
    tip, foot = snap(big(), big, 0.60, (0.5, -0.5))
    ore = {"A": [tip], "B": [foot, solid_of(b, (-2.7, -1.4, 0.0), (-0.45, -0.25, 1), [(-0.3, 0.55), (2.0, 0.62), (2.5, 0.42)], 6, 0.6, 0.9)], "C": [solid_of(b, (2.9, -1.2, 0.0), (0.4, -0.3, 1), [(-0.3, 0.66), (2.6, 0.72), (3.1, 0.5)], 6, 0.2, 0.9), solid_of(a, (1.5, -2.5, 0.0), (0.2, -0.5, 1), [(-0.3, 0.42), (1.4, 0.46), (1.8, 0.3)], 6, 0.9, 0.9)]}
    f = lambda tone, pts, r, seed: limb(tone, pts, r, 6, 0.9, lambda co: max(0.0, (1.2 - co.z) / 1.7), 0.2 * seed, 0.1, seed)
    fist = Vector((-0.6, 2.4, 8.2))
    stone = [f(wood, [(-2.9, 3.6, 11.4), (-1.9, 3.2, 10.0), fist, (0.4, 2.6, 6.0), (0.9, 2.7, 3.0), (1.2, 3.0, -0.4)], [1.0, 1.2, 1.55, 1.3, 1.15, 1.5], 1)]
    for i, (pts, r, tone) in enumerate((([fist, (-2.0, 0.9, 7.6), (-2.5, -0.9, 6.0), (-1.9, -2.2, 4.6), (-0.7, -2.6, 3.7), (0.4, -2.55, 3.3)], [0.95, 0.85, 0.72, 0.58, 0.42, 0.12], wood),
                                         ([fist, (1.5, 1.4, 8.1), (2.7, 0.0, 6.7), (2.7, -1.6, 5.4), (1.7, -2.5, 4.7), (0.9, -2.7, 4.4)], [0.9, 0.8, 0.66, 0.5, 0.34, 0.1], bark),
                                         ([(-0.4, 2.6, 6.6), (-2.4, 1.2, 4.6), (-2.5, -0.8, 2.9), (-1.6, -2.1, 1.5), (-0.5, -2.7, 0.5), (0.2, -3.6, -0.3)], [0.9, 0.78, 0.66, 0.55, 0.45, 0.3], bark),
                                         ([(0.6, 2.7, 5.2), (2.7, 1.4, 3.6), (3.0, -0.4, 2.0), (2.6, -2.0, 0.7), (3.0, -3.3, -0.3)], [0.85, 0.75, 0.62, 0.48, 0.3], wood))):
        stone.append(f(tone, pts, r, 2 + i))
    stone += rocks([((-3.1, 1.6, 0.4), (1.5, 1.6, 1.6), 27, (6, -22, -15), STONE("5B6258")), ((3.6, 1.6, 0.2), (1.4, 1.6, 1.4), 24, (8, 20, 20), STONE("6E7568")), ((-1.8, -3.0, -0.1), (1.0, 0.7, 0.7), 33, (-10, -10, -30), STONE("85806F"))])
    return stone, ore, [facet(LIGHT, (0.0, -1.4, 0.5), (1.4, 0.8, 0.6), 2, 9)], []


def ruby():
    """Fire that turned to stone between one moment and the next: tongues of red glass twisting up into a single point."""
    a, b = "Paint#8E1428~r0.12~e0.9~d0.9", "Paint#6B0E20~r0.12~e0.9~d0.9"

    def tongue(tone, x, y, tall, r, sway, spin, seed):
        path, radii = [], []
        for i in range(8):
            t = i / 7
            s = math.sin(t * 5.2 + spin) - math.sin(spin)
            path.append((x * (1 - 0.55 * t) + sway * s * t ** 0.6, y * (1 - 0.6 * t) + 0.35 * sway * math.cos(t * 4 + spin) * t, -0.4 + (tall + 0.4) * t))
            radii.append(r * (0.72 + 0.75 * math.sin(math.pi * min(1, 1.5 * t))) * (1 - t) ** 0.75 if i < 7 else 0)
        return limb(tone, path, radii, 5, 0.66, lambda co: max(-0.3, (0.35 * tall - co.z) / (0.35 * tall + 0.4)), 0.5 * seed, 0.05, seed)
    ore = {"A": [tongue(a, 0.2, 0.7, 10.4, 1.7, 0.95, 0.3, 1)],
           "B": [tongue(b, -1.7, 0.6, 7.4, 1.25, 0.8, 2.2, 2), tongue(a, -1.3, -1.0, 4.9, 0.95, 0.6, 0.9, 3), tongue(b, -3.0, -0.2, 3.9, 0.75, 0.55, 3.0, 4)],
           "C": [tongue(b, 1.9, 0.5, 8.1, 1.3, -0.8, 1.2, 5), tongue(a, 1.2, -1.2, 5.6, 1.0, -0.6, 2.4, 6), tongue(b, 3.1, -0.4, 4.4, 0.8, -0.5, 0.2, 7), tongue(b, 0.0, -2.0, 3.0, 0.7, 0.4, 1.6, 8)]}
    return O._gem_ring(("77686A", "62565B", "8A7B72"), 1.15), ore, [facet(LIGHT, (0.0, -0.9, 0.6), (1.8, 1.1, 0.7), 2, 9)], []


VEINS = {"CoalB": coal, "CopperB": copper, "IronB": iron, "LeadB": lead, "SilverB": silver, "ColdIronB": cold_iron, "GoldB": gold, "AmethystB": amethyst, "SapphireB": sapphire, "ObsidianB": obsidian, "EmeraldB": emerald, "RubyB": ruby}
FIRE = {name: O.FIRE[name[:-1]] for name in VEINS if name[:-1] in O.FIRE} | {"GoldB": (0.95, 0.35, 0.7), "AmethystB": (0.7, 1, 0.8), "ColdIronB": (0.5, 0.8, 0.7), "SapphireB": (0.5, 1, 0.7), "RubyB": (0.6, 1, 0.8), "ObsidianB": (1.3, 1, 0.8)}
FACING = {"ObsidianB"}  # here the light falls only on what is turned to it: black outside, burning in the cracks
LIGHT_AT = {"AmethystB": (0.0, 2.2, 2.6), "GoldB": (0.0, -1.4, 0.4), "ObsidianB": (0.0, 0.6, 3.0), "ColdIronB": (0.0, -0.6, 1.4)}  # elsewhere the light stands in the foot
