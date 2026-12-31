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


def fall(family: str, path, widths, pleats: float, deep, cols: int, rows: int, phase: float = 0.0, thick: float = 0.28, root=None, ragged: float = 0.0) -> list:
    """Metal running down a rock: a curtain along the path, in soft round pleats that grow on the way. ragged = how unevenly it ends (share of its length)."""
    centre, _ = along(path, widths, 41)
    pick = lambda row, v: float(np.interp(v, np.linspace(0, 1, len(row)), row))

    def f(u, v):
        v *= 1 - ragged * (0.5 + 0.5 * math.sin(7.3 * u + 1) * math.cos(17 * u))
        t = v * 40
        k = min(int(t), 39)
        p, ahead = centre[k].lerp(centre[k + 1], t - k), (centre[min(k + 2, 40)] - centre[max(k - 1, 0)]).normalized()
        out = ahead.cross(Vector((1, 0, 0))).normalized()
        q = 2 * u - 1
        edge = 1 - abs(q) ** 4
        wave = 0.5 + 0.5 * math.cos(pleats * math.pi * q + phase + 0.9 * math.sin(2.2 * v))
        return p + Vector((1, 0, 0)) * q * pick(widths, v) + out * edge * (0.12 + pick(deep, v) * wave)
    return skin(family, f, cols, rows, thick, root)


def shards(ball: list, tones, mid, n: int, gap: float, hollow: float = 0.0, turn: float = 0.4, root=None, wild: float = 0.0) -> list:
    """A round stone burst into n pieces that still lie in their places: [(way out from the middle, piece)]. hollow = how far from the middle a piece begins, wild = how uneven the pieces are."""
    rng = np.random.default_rng(n)
    whole = [v.co.copy() for o in O.S._flat(ball) if o["layer"] == "lo" for v in o.data.vertices]
    O.M._drop(ball)
    ways, made = [], []
    for i in range(n):
        z, a = 1 - 2 * (i + 0.5) / n, i * 2.399963 + turn
        ways.append(Vector((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z)))
        ways[-1] = (ways[-1] + Vector(rng.normal(scale=wild, size=3))).normalized() if wild else ways[-1]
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
    """A tree that burned under the mountain: a hollow black trunk on its roots, torn open in front and full of shining coal; its broken length beside it."""
    bark, ring, pale, shine = "Paint#17161B~r0.6~e0.55~d0.2~g", "Paint#24252D~r0.3~e0.6~d0.2", "Paint#4A4E5A~r0.25~e0.6~d0.2", "Paint#20222C~r0.1~e1~d0.2~b0.08"
    char = lambda top, bottom: lambda co: max(0.0, (top - co.z) / (top - bottom))
    foot = Vector((-0.9, 0.5, 0))

    def trunk(start, end, seed, cols):
        """Part of the hollow stem between two angles (0 = towards you): ribbed, wide at the foot, torn into teeth above."""
        def f(u, v):
            a = math.radians(start + (end - start) * u)
            crown = 5.0 + 1.5 * math.sin(2 * a + 0.6) + 0.95 * math.sin(5 * a + 1) + 0.5 * math.cos(9 * a)
            z = -0.4 + (crown + 0.4) * v
            r = (1.42 + 1.15 * math.exp(-1.15 * max(z, 0)) + 0.13 * math.cos(9 * a)) * (1 - 0.018 * z)
            twist = a + 0.10 * z
            return foot + Vector((r * math.sin(twist) + 0.035 * z * z, -0.92 * r * math.cos(twist), z))
        return skin(bark, f, cols, 4, 0.34, char(1.0, -0.4), 0.05, seed)
    ore = {"A": [trunk(30, 150, 1, 8)], "B": [trunk(150, 326, 2, 11)], "C": []}
    for i, (x, y, z, r) in enumerate(((0.0, -0.5, 0.5, 0.95), (-0.6, -0.1, 1.5, 0.85), (0.45, 0.0, 1.7, 0.8), (0.0, -0.35, 2.5, 0.8), (0.1, 0.3, 3.4, 0.75))):
        ore["B"].append(facet(shine, foot + Vector((x, y, z)), (r, 0.85 * r, 0.9 * r), 60 + i, 11, (20 * i, 15, 40 * i), 0.95, None, squash=0.25))
    for i, (a, r) in enumerate(((-150, 2.6), (-105, 3.0), (-62, 2.7), (-28, 2.9), (28, 2.5), (155, 2.3))):
        a = math.radians(a - 90 + 90)
        way, aside = Vector((math.sin(a), -math.cos(a), 0)), Vector((math.cos(a), math.sin(a), 0))
        pts, rad = along([foot + way * 0.9 + Vector((0, 0, 1.25)), foot + way * 1.75 + Vector((0, 0, 0.55)), foot + way * r + aside * 0.35 + Vector((0, 0, 0.16)), foot + way * (r + 0.9) + aside * 0.1 + Vector((0, 0, -0.45))], [0.6, 0.5, 0.33, 0.1], 7)
        ore["B"].append(limb(bark, pts, rad, 6, seed=i, rough=0.08))
    way = Vector((0.72, -1, 0.10)).normalized()
    log = Vector((2.5, 0.3, 0.9))
    hub = way.to_track_quat("Z", "Y").to_matrix()

    def pipe(u, v):
        a = 2 * math.pi * u
        r = 1.0 + 0.07 * math.cos(8 * a) + 0.10 * (1 - v)
        tall = -1.9 + v * (3.9 + 0.22 * math.sin(3 * a))
        return log + hub @ Vector((r * math.cos(a), r * math.sin(a), tall))
    ore["C"].append(skin(bark, pipe, 12, 3, 0.2, char(0.4, -0.6), 0.03, 8))
    ore["C"] += [solid_of(tone, log + way * 1.78, way, [(-0.1, r), (0.09 * k + 0.02, 0.96 * r)], 11, 0.1 * k, 0.1) for k, (r, tone) in enumerate(((0.86, pale), (0.66, ring), (0.45, pale), (0.23, ring)))]
    pts, rad = along([log + Vector((0, 0, 0.6)), log + Vector((0.35, 0.1, 1.5)), log + Vector((1.0, 0.0, 2.1))], [0.36, 0.26, 0.10], 5)
    ore["C"].append(limb(bark, pts, rad, 5, seed=4))
    ore["C"] += [facet(shine, at, (r, 0.9 * r, 0.8 * r), 70 + i, 10, (15 * i, 25, 50 * i), 0.95, None, squash=0.25) for i, (at, r) in enumerate((((0.35, -2.5, 0.25), 0.55), ((-0.75, -2.9, 0.15), 0.4), ((1.2, -2.9, 0.1), 0.32)))]
    stone = rocks([((-3.4, 1.7, 0.3), (1.1, 1.1, 1.5), 44, (4, -18, 10), STONE("67656E")), ((1.0, 2.3, 0.4), (1.9, 0.9, 1.7), 41, (12, 10, 6), STONE("7E7A80")), ((-3.7, -1.4, -0.1), (0.7, 0.6, 0.5), 47, (0, 10, 40), STONE("8C837A"))])
    return stone, ore, [facet(LIGHT, (-0.9, 0.1, 0.9), (0.7, 0.6, 0.5), 2, 9)], []


def copper():
    """Metal that once ran: it wells over a ledge in the boulder, comes down in a pleated curtain and spreads out below in a pool."""
    c, d = O.COPPER + "~b0.2~h0.35", O.COPPER_DARK + "~b0.2~h0.35"
    green, old = STONE("847F74", "~v0.85"), O.COPPER + "~b0.2~h0.35~v0.45"
    stone = rocks([((-0.9, 1.7, 2.2), (2.7, 1.5, 3.5), 4, (4, -5, 14), STONE("85807C")), ((2.3, 1.6, 1.3), (1.9, 1.5, 2.6), 19, (-4, 9, -16), green), ((-3.3, 0.4, 0.4), (1.2, 1.2, 1.7), 23, (4, -12, 0), green), ((3.7, -0.6, 0.0), (0.9, 0.8, 0.9), 12, (0, 12, 30), STONE("77726E"))])
    ore = {"A": [fall(c, [(-0.75, 2.0, 5.35), (-0.75, 0.9, 5.5), (-0.7, 0.0, 5.0), (-0.65, -0.4, 3.8), (-0.6, -0.7, 2.6), (-0.55, -0.95, 1.5)], [1.1, 1.75, 1.8, 1.6, 1.35, 1.1], 5.0, [0.1, 0.25, 0.4, 0.45, 0.4, 0.2], 14, 7, 0.4, ragged=0.42)],
           "B": [fall(d, [(-0.6, 0.0, 3.6), (-0.55, -0.4, 2.7), (-0.5, -0.75, 1.7), (-0.4, -1.3, 0.75), (-0.3, -2.4, 0.22), (-0.2, -3.7, -0.12)], [1.2, 1.25, 1.4, 1.9, 2.5, 1.7], 5.0, [0.0, 0.1, 0.3, 0.32, 0.16, 0.0], 14, 7, 0.4),
                 fall(old, [(-2.35, 1.0, 4.0), (-2.4, 0.2, 3.9), (-2.4, -0.35, 3.0), (-2.35, -0.6, 1.9), (-2.3, -0.9, 0.9), (-2.4, -1.7, 0.1)], [0.35, 0.5, 0.45, 0.38, 0.5, 0.7], 3.0, [0.1, 0.2, 0.2, 0.2, 0.15, 0.0], 6, 6, 0.0)],
           "C": [fall(old, [(1.9, 1.7, 3.95), (1.95, 0.6, 4.0), (2.05, -0.2, 3.3), (2.15, -0.5, 2.1), (2.2, -0.8, 1.1), (2.3, -1.5, 0.3), (2.4, -2.5, -0.1)], [0.6, 0.85, 0.8, 0.62, 0.7, 1.1, 0.8], 3.0, [0.1, 0.25, 0.3, 0.25, 0.2, 0.12, 0.0], 9, 7, 0.7),
                 lump(c, (-2.9, -2.5, 0.05), (0.5, 0.42, 0.34), 15, (0, 0, 20), 12), lump(d, (2.0, -3.6, 0.02), (0.4, 0.33, 0.22), 14, (0, 0, 20), 10)]}
    return stone, ore, [facet(LIGHT, (0.9, -0.5, 1.0), (0.5, 0.4, 0.8), 2, 9)], []


def iron():
    """A ball as high as a man, grown skin round skin like an onion of rust. It has burst: every skin is torn back a little less than the last, and in the middle the bright iron stands bare."""
    rust, dark, raw = O.RUST, "Paint#2E2D35~r0.5~m0.4~e0.8~d0.6~b0.1", "Paint#C2C6CE~r0.24~m0.3~e1~d0.2~b0.15~h0.7"
    mid, foot = Vector((-0.3, 0.7, 2.75)), low(0.9, -0.4)

    def torn(at, deep, off):
        """The edge runs in big teeth, far on one side and short on the other."""
        return lambda a: at + 1.7 * deep * math.cos(a - off) + deep * (abs(((a * 5 / math.pi + off) % 2) - 1) * 2 - 1) + 0.4 * deep * math.sin(7 * a + off)
    first, second, third = (0.75, -1, 0.75), (0.55, -1, 0.5), (0.5, -1, 0.45)
    outer = torn(88, 13, 0.9)
    ore = {"A": [shell(rust, mid, (3.05, 3.05, 2.95), first, outer, 150, (20, 160), 11, 3, 0.34, foot, 0.05, 1)],
           "B": [shell(rust, mid, (3.05, 3.05, 2.95), first, outer, 150, (160, 380), 16, 3, 0.34, foot, 0.05, 2), shell(dark, mid, (2.62, 2.62, 2.55), second, torn(66, 10, 3.6), 130, (0, 360), 20, 2, 0.28, foot, 0.03, 3)],
           "C": [shell(rust, mid, (2.24, 2.24, 2.2), third, torn(46, 8, 1.8), 105, (0, 360), 18, 2, 0.28, foot, 0.03, 4), *[facet(raw, mid + Vector(at), (q, q, 0.95 * q), 11 + i, 17, (30 * i, 20, 0), 1.0, None, squash=0.2) for i, (at, q) in enumerate((((0.2, -0.5, 0.2), 1.7), ((0.95, -1.35, 0.95), 0.95), ((0.0, -1.7, -0.1), 0.85), ((1.35, -1.35, -0.15), 0.7)))]]}
    for tone, at, size, way, wide, seed in ((rust, (2.7, -1.9, 1.35), 1.9, (-0.3, 0.25, 1), 58, 5), (dark, (-2.3, -2.2, 0.75), 1.25, (0.35, 0.1, 1), 62, 6), (rust, (0.6, -3.2, -0.55), 1.1, (0.1, 0.3, -1), 0, 7)):
        edge = torn(180 - wide if wide else 8, 7, seed)
        ore["C"].append(shell(tone, at, (size, size, size), way, edge if wide else (lambda a: 4), 176 if wide else 52, (0, 360), 10, 2, 0.2, None, 0.05, seed))
    stone = rocks([((-3.1, 1.6, 0.2), (1.3, 1.3, 1.5), 4, (4, -14, 8), STONE("7B7472")), ((2.7, 1.7, 0.3), (1.4, 1.3, 1.7), 19, (-4, 18, -10), STONE("8D7C70")), ((-0.2, 2.9, 0.4), (2.1, 0.8, 1.7), 23, (6, 0, 0), STONE("6C6769"))])
    return stone, ore, [facet(LIGHT, mid + Vector((0.3, -0.6, 0.2)), (0.3, 0.3, 0.3), 2, 9)], []


def lead():
    """So soft and so heavy that it hangs: the metal lies over its boulder like a wet cloth, falls in thick folds and spreads on the ground."""
    a, b, wet = METAL("6B727F", 0.5, 0.35, 0.6, "~b0.12"), METAL("585E6B", 0.55, 0.35, 0.55, "~b0.12"), METAL("868D9A", 0.32, 0.5, 0.7, "~b0.12")
    mid = Vector((0.0, 0.5, 0.0))

    def cloth(tone, start, end, high, wide, begin, hem, folds, deep, cols, rows, seed):
        """From `begin` down to `hem`(angle), both as shares of the way from the top (0) to the ground (1); 0 degrees = towards you."""
        def f(u, v):
            t = math.radians(start + (end - start) * u)
            w = begin + (hem(t) - begin) * v
            over, on_floor = min(w, 0.8) / 0.8, max(0.0, w - 0.8) / 0.2
            b = math.radians(1 + 87 * over)
            lift = over ** 0.9 * deep * (0.5 + 0.5 * math.cos(folds * t + 1.1 * math.sin(3 * t + seed)))
            r = wide * math.sin(b) ** 0.8 + lift + 1.25 * on_floor * (1 + 0.25 * math.sin(4 * t + seed))
            z = (high + 0.55 * math.sin(2 * t + 0.4) * math.sin(b)) * math.cos(b) ** 0.8 * (1 - on_floor) + 0.30 * (1 - 0.7 * on_floor) + 0.10 * lift
            return mid + Vector((1.12 * r * math.sin(t) - 0.75 * (z / high) ** 2, -0.9 * r * math.cos(t), z + 0.25 * r * math.sin(t) * (1 - over)))
        return skin(tone, f, cols, rows, 0.24, lambda co: max(0.0, (0.9 - co.z) / 1.6), 0.0, seed)
    ore = {"A": [cloth(wet, -170, 165, 4.7, 2.3, 0.0, lambda t: 0.50 + 0.20 * math.cos(t - 0.9) + 0.13 * math.cos(9 * t + 1.1 * math.sin(3 * t + 1)), 9, 0.8, 30, 5, 1)],
           "B": [cloth(a, -178, 4, 3.9, 2.1, 0.3, lambda t: 0.97 - 0.06 * math.cos(9 * t + 1.1 * math.sin(3 * t + 2)), 9, 0.85, 17, 5, 2)],
           "C": [cloth(b, 14, 172, 3.8, 2.05, 0.3, lambda t: 0.96 + 0.05 * math.cos(9 * t), 9, 0.85, 14, 5, 3), smooth(wet, (0.25, -3.1, 0.1), 0.62, 0.42, 22), smooth(b, (1.2, -3.7, 0.05), 0.36, 0.45, 18)]}
    stone = rocks([((0.0, 0.6, 1.0), (2.35, 1.9, 2.75), 4, (0, 0, 14), STONE("77716C")), ((-3.5, 1.9, 0.3), (1.2, 1.1, 1.7), 9, (4, -10, 14), STONE("67656A")), ((3.4, 1.9, 0.3), (1.2, 1.2, 1.5), 19, (-4, 14, -16), STONE("8B8177")), ((0.3, 2.8, 0.8), (1.9, 0.8, 2.3), 23, (6, 0, 0), STONE("67656A"))])
    return stone, ore, [facet(LIGHT, (0.1, -1.6, 0.8), (0.4, 0.3, 0.4), 2, 9)], []


def silver():
    """Wire silver: it squeezed out of the rock as thread and wound itself up, a nest of rams' horns."""
    pale, dull = METAL("CDD4DD", 0.18, 0.5, 0.9, "~b0.1"), METAL("98A1AD", 0.26, 0.5, 0.85, "~b0.1")

    def horn(tone, at, up, side, tall, coil, r, turns, seed):
        """Rises, then rolls in on itself towards `side`."""
        at, up, side = Vector(at), Vector(up).normalized(), Vector(side).normalized()
        side = (side - up * side.dot(up)).normalized()
        out = up.cross(side)
        n, path, radii = 15, [at, at + up * tall * 0.35 - side * 0.12 * tall, at + up * tall * 0.7 - side * 0.08 * tall], [1.25 * r, 1.2 * r, 1.12 * r]
        for i in range(n + 1):
            t = i / n
            a = 2 * math.pi * turns * t
            q = coil * (1 - 0.74 * t)
            path.append(at + up * (tall + q * math.sin(a)) + side * (coil - q * math.cos(a)) + out * 0.6 * coil * t)
            radii.append(r * (1.08 - 0.88 * t))
        return limb(tone, path, radii, 6, 1.0, low(at.z + 0.35 * tall, at.z - 0.5), seed=seed)
    main = lambda: horn(pale, (0.0, 0.4, 0.2), (0.06, -0.05, 1), (1, -0.25, 0), 5.4, 1.7, 0.62, 1.55, 1)
    tip, foot = snap(main(), main, 0.40, (0.2, -0.1))
    ore = {"A": [tip],
           "B": [foot, horn(dull, (-0.8, 0.3, 0.2), (-0.38, -0.05, 1), (-1, -0.3, 0), 3.7, 1.25, 0.46, 1.5, 2), horn(pale, (-0.6, -0.8, 0.0), (-0.3, -0.45, 1), (-1, -0.2, 0), 1.8, 0.8, 0.32, 1.45, 3), horn(dull, (0.0, 1.3, 0.3), (-0.02, 0.1, 1), (-1, 0.1, 0), 6.6, 1.15, 0.42, 1.45, 7)],
           "C": [horn(pale, (1.0, 0.0, 0.1), (0.55, -0.15, 1), (1, -0.2, 0), 2.7, 1.1, 0.42, 1.5, 4), horn(dull, (0.5, -1.0, 0.0), (0.25, -0.55, 1), (1, -0.4, 0), 1.4, 0.7, 0.29, 1.45, 5)]}
    stone = rocks([((-2.5, 1.0, 0.9), (1.5, 1.8, 2.4), 4, (4, -14, 14), STONE("54545F")), ((2.7, 1.2, 0.7), (1.5, 1.8, 2.0), 19, (-3, 18, -16), STONE("646470")), ((0.2, 2.5, 1.2), (2.2, 1.1, 2.7), 23, (6, 3, 0), STONE("4B4B57")), ((-1.9, -1.8, 0.0), (1.1, 0.8, 0.7), 12, (0, 12, 30), STONE("7B7674")), ((1.7, -2.1, -0.1), (0.9, 0.7, 0.6), 15, (0, 14, -20), STONE("54545F"))])
    return stone, ore, [facet(LIGHT, (0.0, 0.0, 0.3), (0.9, 0.7, 0.5), 2, 9)], []


def cold_iron():
    """It pulls: a black ball of metal, and all over it the iron has stood up in even thorns, long where the pull is strong. The rock below answers with thorns of its own."""
    skin_, thorn = "Paint#1F2935~r0.16~m0.5~e0.9~d0.5~b0.12", "Paint#2F4153~r0.22~m0.5~e1~d0.75"
    mid, pole = Vector((0.0, 0.0, 3.7)), Vector((0.25, -0.35, 1)).normalized()
    ore = {"A": [], "B": [smooth(skin_, mid, 1.75, 1.0, 40)], "C": []}
    count = 62
    for i in range(count):
        z = 1 - 2 * (i + 0.5) / count
        a = i * 2.399963
        way = Vector((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z))
        if way.y > 0.6 or z < -0.5:
            continue
        pull = abs(way.dot(pole))
        tall, r = 1.15 + 2.5 * pull ** 2.2, 0.36 + 0.08 * pull
        bent = (way + pole * (0.45 if way.dot(pole) > 0 else -0.45) * (1 - pull)).normalized()  # thorns lean along the pull, never straight out at its waist
        base = mid + Vector((way.x * 1.6, way.y * 1.36, way.z * 1.6))
        mesh = "A" if way.dot(pole) > 0.62 else "B" if way.x < 0 else "C"
        ore[mesh].append(limb(thorn, [base - way * 0.3, base + way * 0.25 * tall, base + way * 0.45 * tall + bent * 0.55 * tall], [1.25 * r, 0.62 * r, 0], 5, 1.0, lambda co, m=mid: max(0.0, 1 - ((co - m).length - 1.5) / 1.1), a))
    for i, (x, y, tall) in enumerate(((-2.2, -1.2, 2.0), (-1.3, -1.7, 1.5), (-0.4, -2.0, 1.7), (0.6, -1.9, 1.4), (1.5, -1.6, 1.8), (2.3, -1.0, 2.1), (-0.8, -2.8, 0.9), (1.1, -2.7, 0.8))):
        at = Vector((x, y, 0.1))
        way = (mid - at).normalized()
        ore["B" if x < 0 else "C"].append(limb(thorn, [at - way * 0.3, at + Vector((0, 0, 0.45 * tall)) + way * 0.1, at + Vector((0, 0, 0.3)) + way * tall], [0.42, 0.2, 0], 5, 1.0, lambda co: max(0.0, 1 - co.z / 0.9), i))
    stone = rocks([((-2.9, 1.2, 0.9), (1.4, 1.7, 2.6), 4, (4, 10, 14), STONE("5A6474")), ((2.9, 1.3, 0.7), (1.4, 1.7, 2.3), 19, (-4, -10, -16), STONE("6B7585")), ((0.1, 2.3, 1.1), (2.1, 1.0, 2.9), 23, (6, 0, 0), STONE("4D5666")), ((-1.8, -1.6, -0.2), (1.5, 1.1, 0.7), 12, (-6, 6, 20), STONE("6B7585")), ((1.7, -1.7, -0.2), (1.5, 1.1, 0.65), 15, (-6, -6, -20), STONE("5A6474")), ((0.0, -0.6, 0.0), (1.3, 1.0, 0.9), 16, (0, 0, 0), STONE("4D5666"))])
    return stone, ore, [facet(LIGHT, mid + Vector((0.1, -0.8, -2.1)), (0.6, 0.4, 0.5), 2, 9)], []


def gold():
    """A boulder that burst long ago and was mended by gold: every piece back in its place, the metal standing in all the seams and welling out at the top."""
    g, d = METAL("C8932E", 0.3, 0.5, 0.5), METAL("A87324", 0.36, 0.5, 0.45)
    mid = Vector((0.0, 0.6, 3.0))
    tones = [STONE(t) for t in ("6E6C78", "5F5D6B", "857B72", "585666")]
    ball = facet(tones[0], mid, (3.9, 3.0, 3.6), 23, 17, (0, 8, 20), 0.72, None, squash=0.24)
    stone, hole = [], Vector((0.12, -0.8, 0.55)).normalized()
    for w, piece in shards(ball, tones, mid, 15, 0.36, root=low(1.3, -0.5), wild=0.3):
        if w.z > 0.84 or w.dot(hole) > 0.86:  # the crown is open, and one piece in front is gone: there it runs out
            O.M._drop(piece)
            continue
        k = 0.12 + 0.34 * max(0.0, w.z)
        stone.append(moved(piece, w * k, (7 * w.y, 7 * w.x, 0), mid + w * 2.4))
    stone += rocks([((-3.9, -1.3, 0.0), (0.9, 0.8, 0.7), 12, (0, 12, 30), STONE("857B72")), ((3.7, -1.3, 0.0), (1.0, 0.8, 0.8), 15, (0, 14, -20), STONE("6E6C78")), ((2.0, -3.4, -0.1), (0.8, 0.6, 0.5), 17, (0, 14, 50), tones[0])])
    core = lambda: facet(g + "~b0.2~h0.6", mid, (3.6, 2.72, 3.35), 23, 17, (0, 8, 20), 0.72, None, squash=0.24)
    top, rest = snap(core(), core, 0.62, (0.2, -0.3))
    pour = g + "~b0.2~h0.3"
    ore = {"A": [lump(g, (0.0, 0.5, 6.35), (1.5, 1.35, 1.1), 33, (10, 14, 8), 20), lump(d, (-1.25, 0.2, 6.0), (0.75, 0.7, 0.75), 11, (0, -22, 0), 14), lump(d, (1.2, 0.2, 5.95), (0.7, 0.65, 0.7), 8, (0, 26, 0), 14)], "B": [top, rest],
           "C": [fall(pour, [(0.45, -1.0, 5.0), (0.45, -1.9, 4.75), (0.45, -2.45, 3.9), (0.42, -2.7, 2.7), (0.4, -2.75, 1.5), (0.4, -3.0, 0.6), (0.4, -3.7, 0.15), (0.4, -4.5, -0.12)], [0.7, 1.05, 1.0, 0.72, 0.65, 1.0, 1.6, 1.1], 4.0, [0.1, 0.2, 0.3, 0.3, 0.28, 0.22, 0.12, 0.0], 11, 10, 0.6),
                 lump(d, (-1.6, -3.5, 0.05), (0.42, 0.35, 0.3), 14, (0, 0, 40), 10)]}
    return stone, ore, [facet(LIGHT, mid + Vector((0.3, -2.0, 0.2)), (0.4, 0.3, 0.4), 2, 9)], []


def amethyst():
    """A geode taller than a man, broken open towards you: plain grey egg outside, a hollow full of violet teeth of glass inside, all pointing at its middle."""
    a, b = CLEAR("7A48B0"), CLEAR("6236A0")
    mid = Vector((0.0, 1.2, 4.2))
    edge = lambda at, deep, off: lambda a: at + deep * math.sin(2 * a + off) + deep * (abs(((a * 4.5 / math.pi + off) % 2) - 1) * 2 - 1)
    stone, face = [], (0.12, -1, 0.06)
    for i, (start, end, tone) in enumerate(((-62, 28, "6E6A7C"), (32, 118, "5F5B6E"), (122, 205, "7A7280"), (209, 294, "66627A"))):  # the shell: four big pieces, burst apart a little
        stone.append(shell(STONE(tone), mid + Vector((0, 0.3, 0)), (4.1, 3.4, 5.0), face, edge(74, 9, 0.5), 172, (start, end), 7, 3, 0.75, low(1.0, -0.6), 0.16, 20 + i))
    stone.append(shell("Paint#B9AEC6~r0.4~e0.7~d0.6~b0.1", mid + Vector((0, 0.15, 0)), (3.6, 2.9, 4.1), face, edge(71, 5, 0.5), 160, (0, 360), 22, 2, 0.3, low(1.2, -0.6), 0.05, 31))  # the pale band between rock and crystal
    stone += rocks([((-3.1, -1.4, -0.1), (1.1, 0.8, 0.8), 31, (-10, 6, 12), STONE("857B78")), ((2.9, -1.3, -0.1), (1.2, 0.9, 0.9), 33, (-10, -10, -30), STONE("6E6A7C"))])
    ore = {"A": [], "B": [], "C": []}
    rng = np.random.default_rng(4)
    for row, (count, k, y, fat, tall) in enumerate(((15, 1.0, -0.15, 0.52, 1.9), (13, 0.84, 0.95, 0.56, 2.0), (8, 0.52, 1.9, 0.6, 1.9))):  # three rings of teeth, the deepest nearly hidden
        for i in range(count):
            t = 2 * math.pi * (i + 0.5 * row) / count
            at = mid + Vector((3.25 * k * math.cos(t), y, 3.75 * k * math.sin(t)))
            aim_ = mid + Vector((0, y - 1.6 - 1.4 * row, 0)) - at
            size = rng.uniform(0.7, 1.2) * (1.4 if row == 0 and math.sin(t) < -0.5 and i % 2 else 1.0)
            mesh = "A" if (math.sin(t) > 0.35 and row < 2 and math.cos(t) > -0.3) else "B" if math.cos(t) < 0 else "C"
            ore[mesh].append(crystal(a if (i + row) % 2 else b, at, aim_, fat * size, tall * size, 5, 0.4 * i, dark=0.5))
    ore["C"] += [crystal(a, (1.2, -1.6, 0.25), (0.8, -0.5, 0.25), 0.36, 1.4, 5, 0.3, dark=0.3), crystal(b, (-0.9, -2.1, 0.2), (-0.9, -0.2, 0.3), 0.28, 1.1, 5, 0.1, dark=0.3)]
    return stone, ore, [facet(LIGHT, mid + Vector((0, 2.2, -0.4)), (0.7, 0.3, 0.8), 2, 11)], []


def sapphire():
    """Star sapphire: one great smooth round stone in a cup of broken rock, and in its depth a star with six rays that follows you."""
    a, b = "Paint#1A3F9E~r0.06~e0.25~d0.85~b0.5~x1", "Paint#18378A~r0.06~e0.25~d0.75~b0.4"
    mid = Vector((0.0, 0.2, 3.9))

    shade = lambda z, r: lambda co: max(0.0, (z - 0.35 * r - co.z) / (0.8 * r))
    drop = lambda at, r, n: smooth(b, at, r, 1.0, n, shade(at[2], r))
    ball = lambda: smooth(a, mid, 3.3, 1.1, 90, shade(mid.z, 3.3))
    chip, rest = snap(ball(), ball, 0.80, (0.75, 0.1))
    ore = {"A": [chip], "B": [rest, drop((-3.3, -2.2, 0.75), 0.95, 30), drop((-1.5, -3.5, 0.25), 0.45, 16)], "C": [drop((3.3, -2.2, 0.95), 1.15, 34), drop((1.5, -3.6, 0.3), 0.6, 18)]}
    # it was shut in a rock like a chick in an egg: the shell has burst and stands round it in big teeth
    teeth = lambda a: 98 + 21 * (abs(((a * 4.5 / math.pi + 0.3) % 2) - 1) * 2 - 1) + 14 * math.sin(a + 0.4)
    size, up = (3.95, 3.45, 4.35), (0.05, -0.75, 1)
    stone = [shell(STONE(tone), mid + Vector((0.27 * math.cos(math.radians(m)), 0.1, -0.1)), size, up, teeth, 168, (m - 58, m + 58), 7, 3, 0.5, O.GROUND, 0.08, 40 + m) for m, tone in ((0, "66707F"), (120, "535C6C"), (240, "747684"))]
    stone += rocks([((-4.2, 1.2, 0.0), (1.1, 1.2, 1.3), 27, (6, -18, -15), STONE("7F7C7A")), ((4.2, 1.0, 0.0), (1.2, 1.2, 1.1), 24, (8, 18, 20), STONE("535C6C")), ((0.2, -3.6, -0.2), (0.9, 0.6, 0.5), 33, (-10, 0, 30), STONE("66707F"))])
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
    def f(tone, pts, r, n, seed):
        path, radii = along(pts, r, n)
        return limb(tone, path, [q * (1 + 0.10 * math.sin(2.3 * k + seed)) for k, q in enumerate(radii)], 7, 0.9, lambda co: max(0.0, (1.2 - co.z) / 1.7), 0.2 * seed, 0.07, seed)
    stone = [f(wood, [(-3.4, 3.0, -0.5), (-2.9, 3.4, 2.6), (-2.2, 3.5, 5.6), (-1.3, 3.0, 7.9), (0.1, 1.9, 9.3), (1.3, 0.2, 9.2), (1.9, -1.5, 7.9), (1.5, -2.5, 6.4), (0.7, -2.75, 5.5)], [1.9, 1.45, 1.35, 1.35, 1.15, 0.9, 0.66, 0.42, 0.06], 15, 1)]
    for i, (pts, r, tone) in enumerate((([(-1.6, 3.1, 7.2), (-1.9, 1.5, 8.5), (-2.5, -0.3, 7.7), (-2.4, -1.9, 6.1), (-1.5, -2.6, 4.7), (-0.4, -2.6, 3.9)], [1.0, 0.9, 0.74, 0.58, 0.40, 0.05], bark),
                                         ([(-2.3, 3.3, 4.6), (-3.0, 1.4, 5.0), (-3.0, -0.7, 3.8), (-2.2, -2.2, 2.4), (-0.9, -2.8, 1.6), (0.3, -2.75, 1.5)], [0.95, 0.8, 0.66, 0.5, 0.36, 0.05], wood),
                                         ([(-1.4, 3.2, 6.6), (1.0, 3.0, 7.0), (2.8, 1.6, 6.2), (3.1, -0.4, 4.8), (2.5, -1.9, 3.5), (1.4, -2.6, 2.9)], [1.0, 0.9, 0.74, 0.58, 0.40, 0.05], bark),
                                         ([(2.8, 1.8, 5.9), (3.5, 1.2, 3.6), (3.6, -0.2, 1.6), (3.2, -1.7, 0.4), (3.5, -3.0, -0.4)], [0.6, 0.55, 0.5, 0.42, 0.2], wood),
                                         ([(-3.0, 3.3, 1.8), (-3.9, 1.4, 0.7), (-3.9, -0.8, 0.35), (-3.1, -2.6, -0.3)], [0.9, 0.7, 0.5, 0.25], bark))):
        stone.append(f(tone, pts, r, 10 if len(pts) > 4 else 6, 2 + i))
    stone += rocks([((-3.1, 1.6, 0.4), (1.5, 1.6, 1.6), 27, (6, -22, -15), STONE("5B6258")), ((3.6, 1.6, 0.2), (1.4, 1.6, 1.4), 24, (8, 20, 20), STONE("6E7568")), ((-1.8, -3.0, -0.1), (1.0, 0.7, 0.7), 33, (-10, -10, -30), STONE("85806F"))])
    return stone, ore, [facet(LIGHT, (0.0, -1.4, 0.5), (1.4, 0.8, 0.6), 2, 9)], []


def ruby():
    """Fire that turned to stone between one moment and the next: tongues of red glass twisting up into a single point."""
    a, b = "Paint#8A0A1E~r0.06~e0.9~d0.75~f0.35", "Paint#5E0716~r0.06~e0.9~d0.75~f0.3"

    def tongue(tone, x, y, tall, r, sway, spin, seed):
        path, radii = [], []
        for i in range(12):
            t = i / 11
            s = math.sin(t * 6.4 + spin) - math.sin(spin)
            path.append((x * (1 - 0.55 * t) + sway * s * t ** 0.6, y * (1 - 0.6 * t) + 0.35 * sway * math.cos(t * 4 + spin) * t, -0.4 + (tall + 0.4) * t))
            radii.append(r * (0.72 + 0.75 * math.sin(math.pi * min(1, 1.5 * t))) * (1 - t) ** 0.75 if i < 11 else 0)
        return limb(tone, path, radii, 5, 0.62, lambda co: max(0.0, (0.35 * tall - co.z) / (0.35 * tall + 0.4)), 0.5 * seed, 0.05, seed)
    big = lambda: tongue(a, 0.2, 0.7, 11.4, 1.8, 1.15, 0.3, 1)
    tip, foot = snap(big(), big, 0.52, (0.4, -0.3))
    ore = {"A": [tip],
           "B": [foot, tongue(b, -1.7, 0.6, 7.4, 1.25, 0.8, 2.2, 2), tongue(a, -1.3, -1.0, 4.9, 0.95, 0.6, 0.9, 3), tongue(b, -3.0, -0.2, 3.9, 0.75, 0.55, 3.0, 4)],
           "C": [tongue(b, 1.9, 0.5, 8.1, 1.3, -0.8, 1.2, 5), tongue(a, 1.2, -1.2, 5.6, 1.0, -0.6, 2.4, 6), tongue(b, 3.1, -0.4, 4.4, 0.8, -0.5, 0.2, 7), tongue(b, 0.0, -2.0, 3.0, 0.7, 0.4, 1.6, 8)]}
    return O._gem_ring(("77686A", "62565B", "8A7B72"), 1.15), ore, [facet(LIGHT, (0.0, -0.9, 0.6), (1.8, 1.1, 0.7), 2, 9)], []


VEINS = {"CoalB": coal, "CopperB": copper, "IronB": iron, "LeadB": lead, "SilverB": silver, "ColdIronB": cold_iron, "GoldB": gold, "AmethystB": amethyst, "SapphireB": sapphire, "ObsidianB": obsidian, "EmeraldB": emerald, "RubyB": ruby}
FIRE = {name: O.FIRE[name[:-1]] for name in VEINS if name[:-1] in O.FIRE} | {"GoldB": (0.95, 0.35, 0.7), "AmethystB": (0.7, 1, 0.8), "ColdIronB": (0.26, 0.45, 0.9), "SapphireB": (0.5, 1, 0.7), "RubyB": (0.34, 0.85, 0.85), "ObsidianB": (1.3, 1, 0.8)}
FACING = {"ObsidianB"}  # here the light falls only on what is turned to it: black outside, burning in the cracks
LIGHT_AT = {"AmethystB": (0.0, 2.2, 2.6), "GoldB": (0.0, -1.4, 0.4), "ObsidianB": (0.0, 0.6, 3.0), "ColdIronB": (0.0, -0.8, 0.9)}  # elsewhere the light stands in the foot
