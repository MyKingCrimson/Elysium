"""Sculpted items: a fine model with real detail, baked onto a light one.

Purpose: every part is made twice, a light "lo" mesh the game draws and a fine
"hi" mesh that only lends its maps, so wraps, engraving, rivets and painted
devices cost no triangles in play.
Dependencies: forge.py (shaders, materials), numpy, Pillow.
Public API: slab(), coons(), skin(), loop(), tube(), dish(), turned(), bar(), warp(), noise(), detail(), solid(), stud(), Mask, finish(), bake().
A module that sets WORKSHOP = sculpt is built through finish()/bake() here by
build.py and pack.py. Convention as in parts.py: +Z up the blade, flats face +-Y.
"""
from __future__ import annotations

import json
import math
from pathlib import Path
from typing import Callable

import bpy
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import forge

CAGE = 0.03  # studs the bake rays start outside the light mesh
REACH = 0.09  # studs they travel inward
CAGE_OF: dict[str, float] = {}  # item name -> its own CAGE, for soft goods whose folds and straps stand further out
SAMPLES = 4
HEAL = False  # True: repair the texels the bake rays missed or met from behind (black spots on broken stone), see heal()
SUPER = 2  # maps are baked this much larger and shrunk, which smooths engraved and painted edges
CREASES = 0.42  # softer than forge's: deep recesses (mace flanges) must stay metal, not holes
RELIEF = 0.4  # hammer dents and grain stay in the background
EDGE_WEAR, ROUNDING, GRIME = 0.014, 0.008, 0.16  # finer than forge's: here small forms are real geometry
SMOOTH_LO, SMOOTH_HI = 50, 32  # degrees between faces that still shade as one surface
BACK = 0.65  # texel density of a shield's back against its painted face
LONGEST = 2.0  # studs: longer strips are cut so the map packs tightly
MARGIN = 0.008
FITTING = "Steel#9A958E~r0.95~h0.15"  # dark clean iron for guards, caps and rivets: the Iron swatch carries rust

Region = Callable[[np.ndarray, np.ndarray], np.ndarray]


# --------------------------------------------------------------------------
# Meshes
# --------------------------------------------------------------------------
def _mesh(name: str, layer: str, verts, faces, families: list[str], index=None, uvs=None, weight: float = 1.0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    if index is not None:
        mesh.polygons.foreach_set("material_index", np.asarray(index, dtype=np.int32))
    if uvs is not None:
        layer_uv = mesh.uv_layers.new(name="UVMap")
        layer_uv.data.foreach_set("uv", np.asarray(uvs, dtype=np.float32).ravel())
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["layer"], obj["families"], obj["weight"] = layer, json.dumps(families), weight
    return obj


def _weld(obj) -> None:
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:  # a bent tube can come out inside out, and the bake rays would miss it
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def coons(bottom, top, left, right):
    """A patch between four curves, each a function of 0..1 giving (x, z)."""
    def point(s, t):
        b, tp, l, r = (np.stack(np.broadcast_arrays(*f(v))) for f, v in ((bottom, t), (top, t), (left, s), (right, s)))
        p00, p01 = (np.array(bottom(np.float64(v))).reshape(2, 1, 1) for v in (0, 1))
        p10, p11 = (np.array(top(np.float64(v))).reshape(2, 1, 1) for v in (0, 1))
        return ((1 - s) * b + s * tp + (1 - t) * l + t * r
                - ((1 - s) * (1 - t) * p00 + (1 - s) * t * p01 + s * (1 - t) * p10 + s * t * p11))
    return point


def _slab_mesh(name, layer, point, thick, ss, ts, families, region, weight, back=1.0):
    s, t = np.meshgrid(np.asarray(ss, float), np.asarray(ts, float), indexing="ij")
    x, z = point(s, t)
    h = np.maximum(np.broadcast_to(thick(s, t), s.shape), 0)
    ns, nt = s.shape
    count = ns * nt
    verts = np.concatenate([np.stack([x, -h, z], -1).reshape(-1, 3), np.stack([x, h, z], -1).reshape(-1, 3)])
    faces, uvs, index = [], [], []
    mids, midt = (s[:-1, :-1] + s[1:, 1:]) / 2, (t[:-1, :-1] + t[1:, 1:]) / 2
    kinds = region(mids, midt).astype(int) if region else np.zeros_like(mids, int)
    length = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x.mean(1)), np.diff(z.mean(1))))])
    chunks = max(1, math.ceil(length[-1] / LONGEST - 0.05))
    limit = length[-1] / chunks
    for i in range(ns - 1):
        chunk = min(int((length[i] + length[i + 1]) / 2 / limit), chunks - 1)
        for j in range(nt - 1):
            a, b, c, d = i * nt + j, i * nt + j + 1, (i + 1) * nt + j + 1, (i + 1) * nt + j
            faces.append((a, b, c, d))
            faces.append((count + a, count + d, count + c, count + b))
            index += [kinds[i, j]] * 2
            if layer == "lo":
                flat = [(x.flat[k], z.flat[k]) for k in (a, b, c, d)]
                uvs += [(u + 40 * chunk, v) for u, v in flat]
                uvs += [((-u + 40 * chunk + 20) * back, v * back) for u, v in (flat[0], flat[3], flat[2], flat[1])]
    # the rim: a strip wherever the slab has thickness at its border
    loop = ([(i, 0) for i in range(ns)], [(i, nt - 1) for i in range(ns)], [(0, j) for j in range(nt)], [(ns - 1, j) for j in range(nt)])
    for side, line in enumerate(loop):
        run = 0.0
        for (i0, j0), (i1, j1) in zip(line, line[1:]):
            p, q = i0 * nt + j0, i1 * nt + j1
            step = math.hypot(x.flat[q] - x.flat[p], z.flat[q] - z.flat[p])
            if h.flat[p] + h.flat[q] > 2e-4 and step > 1e-5:
                faces.append((p, q, count + q, count + p))
                index.append(kinds[min(i0, ns - 2), min(j0, nt - 2)])
                if layer == "lo":
                    at = 40 * int(run / LONGEST) + 500 + 100 * side
                    uvs += [(at - h.flat[p], run), (at - h.flat[q], run + step), (at + h.flat[q], run + step), (at + h.flat[p], run)]
            run += step
    obj = _mesh(name, layer, verts, faces, families, index, uvs if layer == "lo" else None, weight)
    _weld(obj)
    return obj


def slab(name: str, family: str, point, thick, ss, ts, fine_thick=None, families: list[str] | None = None,
         region: Region | None = None, fine: tuple[int, int] = (240, 40), weight: float = 1.0, back: float = 1.0) -> list:
    """A flat forging: blade, axe bit, flange. point(s, t) gives (x, z) of the
    outline grid and thick(s, t) the half thickness; ss and ts are the light
    mesh's stations. The fine mesh uses fine_thick and paints families[region]."""
    lo = _slab_mesh(name, "lo", point, thick, ss, ts, [family], None, weight, back)
    fs = np.unique(np.concatenate([np.linspace(0, 1, fine[0]), ss]))
    ft = np.unique(np.concatenate([np.linspace(0, 1, fine[1]), ts]))
    hi = _slab_mesh(name + "Hi", "hi", point, fine_thick or thick, fs, ft, families or [family], region, 1)
    return [lo, hi]


def _tube_mesh(name, layer, radius, zs, segs, squash, families, region, centre, weight, square):
    zs = np.asarray(zs, float)
    ang = 2 * np.pi * (np.arange(segs + 1) + 0.5) / segs
    a, z = np.meshgrid(ang, zs)
    r = np.broadcast_to(radius(a, z), a.shape)
    c, s = np.cos(a), np.sin(a)
    if square != 2:
        c, s = (np.sign(v) * np.abs(v) ** (2 / square) for v in (c, s))
    cx = np.broadcast_to(centre(z) if centre else 0.0, a.shape)
    verts = np.stack([cx + r * c, r * s * squash, z], -1).reshape(-1, 3)
    n = segs + 1
    faces, uvs, index = [], [], []
    kinds = region((a[:-1, :-1] + a[1:, 1:]) / 2, (z[:-1, :-1] + z[1:, 1:]) / 2).astype(int) if region else np.zeros((len(zs) - 1, segs), int)
    around = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.stack([c[0], s[0] * squash], -1), axis=0), axis=1))])
    mean = float(np.mean(r))
    total = zs[-1] - zs[0]
    chunks = max(1, math.ceil(total / LONGEST - 0.05))
    for i in range(len(zs) - 1):
        chunk = min(int(((zs[i] + zs[i + 1]) / 2 - zs[0]) / (total / chunks)), chunks - 1)
        for j in range(segs):
            faces.append((i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j))
            index.append(kinds[i, j])
            if layer == "lo":
                u0, u1 = around[j] * mean + 40 * chunk, around[j + 1] * mean + 40 * chunk
                uvs += [(u0, zs[i]), (u1, zs[i]), (u1, zs[i + 1]), (u0, zs[i + 1])]
    for ring, at in ((0, 300), (len(zs) - 1, 340)):
        if r[ring].max() > 1e-3:
            face = [ring * n + j for j in range(segs)]
            faces.append(tuple(face))
            index.append(0)
            if layer == "lo":
                uvs += [(at + verts[k][0], verts[k][1]) for k in face]
    obj = _mesh(name, layer, verts, faces, families, index, uvs if layer == "lo" else None, weight)
    _weld(obj)
    return obj


def tube(name: str, family: str, radius, zs, segs: int = 8, squash: float = 1.0, fine_radius=None,
         families: list[str] | None = None, region: Region | None = None, fine: tuple[int, int] = (200, 48),
         centre=None, weight: float = 1.0, square: float = 2.0) -> list:
    """A grip or shaft along +Z. radius(angle, z) shapes the light mesh at the
    stations zs; fine_radius and region(angle, z) add the wrap to the fine one."""
    lo = _tube_mesh(name, "lo", radius, zs, segs, squash, [family], None, centre, weight, square)
    fz = np.unique(np.concatenate([np.linspace(zs[0], zs[-1], fine[0]), zs]))
    hi = _tube_mesh(name + "Hi", "hi", fine_radius or radius, fz, fine[1], squash, families or [family], region, centre, 1, square)
    return [lo, hi]


def _disc_mesh(name, layer, radius, rs, segs, front, back, families, region, weight, hole):
    """A round board in the XZ plane: front(x, z) and back(x, z) give y of its faces."""
    rs = np.asarray(rs, float) * radius
    ang = 2 * np.pi * np.arange(segs) / segs
    r, a = np.meshgrid(rs, ang, indexing="ij")
    x, z = r * np.sin(a), r * np.cos(a)
    count = x.size
    verts = np.concatenate([np.stack([x, front(x, z), z], -1).reshape(-1, 3), np.stack([x, back(x, z), z], -1).reshape(-1, 3)])
    mx, mz = (x + np.roll(x, -1, 1)) / 2, (z + np.roll(z, -1, 1)) / 2
    mx, mz = (mx[:-1] + mx[1:]) / 2, (mz[:-1] + mz[1:]) / 2
    kinds = [region(mx, mz, side).astype(int) if region else np.zeros_like(mx, int) for side in (0, 1)]
    faces, uvs, index = [], [], []
    X, Z = x.ravel(), z.ravel()
    for i in range(len(rs) - 1):
        for j in range(segs):
            k = (j + 1) % segs
            q = (i * segs + j, i * segs + k, (i + 1) * segs + k, (i + 1) * segs + j)
            faces.append(q)
            faces.append(tuple(count + v for v in reversed(q)))
            index += [kinds[0][i, j], kinds[1][i, j]]
            if layer == "lo":
                uvs += [(X[v], Z[v]) for v in q] + [((-X[v] + 60) * BACK, Z[v] * BACK) for v in reversed(q)]
    if hole != "none":  # the rim's thickness
        i, run = len(rs) - 1, 2 * math.pi * radius / segs
        for j in range(segs):
            k = (j + 1) % segs
            p, q = i * segs + j, i * segs + k
            faces.append((p, q, count + q, count + p))
            index.append(kinds[0][-1, j])
            if layer == "lo":
                t, at = abs(verts[count + p][1] - verts[p][1]), 200 + 10 * (j * 4 // segs)
                uvs += [(at, run * j), (at, run * (j + 1)), (at + t, run * (j + 1)), (at + t, run * j)]
    obj = _mesh(name, layer, verts, faces, families, index, uvs if layer == "lo" else None, weight)
    _weld(obj)
    return obj


def dish(name: str, family: str, radius: float, front, back, rs, segs: int = 24, fine_front=None, fine_back=None,
         families: list[str] | None = None, region=None, fine: tuple[int, int] = (190, 1000), weight: float = 1.0) -> list:
    """A round shield. region(x, z, side) paints it; side 0 = face, 1 = back."""
    grow = 1 / math.cos(math.pi / segs) ** 0.5
    lo = _disc_mesh(name, "lo", radius * grow, rs, segs, front, back, [family], None, weight, "rim")
    fr = np.unique(np.concatenate([np.linspace(0, 1, fine[0]), rs]))
    hi = _disc_mesh(name + "Hi", "hi", radius, fr, fine[1], fine_front or front, fine_back or back, families or [family], region, 1, "rim")
    return [lo, hi]


def _skin_mesh(name, layer, surf, us, vs, thick, relief, families, region, weight):
    u, v = np.meshgrid(np.asarray(us, float), np.asarray(vs, float), indexing="ij")
    at = lambda a, b: np.stack(np.broadcast_arrays(*surf(a, b), a)[:3], -1).astype(float)
    e = 1e-4
    p, normal = at(u, v), np.cross(at(u + e, v) - at(u - e, v), at(u, v + e) - at(u, v - e))
    size = np.linalg.norm(normal, axis=-1, keepdims=True)
    normal /= np.maximum(size, 1e-12)
    for row, inner in ((0, 1), (-1, -2)):  # the middle of a disc or crown is one point without a direction: take its neighbours'
        if u.shape[0] > 2 and size[row].max() < 1e-6 * max(size.max(), 1e-12):
            mean = normal[inner].mean(0)
            normal[row] = mean / max(np.linalg.norm(mean), 1e-12)
    out = p + normal * np.broadcast_to(relief(u, v), u.shape)[..., None] if relief else p
    nu, nv = u.shape
    count = nu * nv
    mids = (u[:-1, :-1] + u[1:, 1:]) / 2, (v[:-1, :-1] + v[1:, 1:]) / 2
    kinds = region(*mids).astype(int) if region else np.zeros(mids[0].shape, int)
    run = lambda d, axis: np.concatenate([[0], np.cumsum(np.linalg.norm(d, axis=-1).mean(axis))])
    U, V = run(np.diff(p, axis=0), 1), run(np.diff(p, axis=1), 0)
    faces, index, uvs = [], [], []
    chunk = np.minimum((U[:-1] / LONGEST).astype(int), 20)
    for i in range(nu - 1):
        for j in range(nv - 1):
            a, b, c, d = i * nv + j, (i + 1) * nv + j, (i + 1) * nv + j + 1, i * nv + j + 1
            faces.append((a, b, c, d))
            index.append(kinds[i, j])
            u0, u1 = U[i] + 40 * chunk[i], U[i + 1] + 40 * chunk[i]
            uvs += [(u0, V[j]), (u1, V[j]), (u1, V[j + 1]), (u0, V[j + 1])]
            if thick:
                faces.append((count + a, count + d, count + c, count + b))
                index.append(kinds[i, j])
                uvs += [(-u0 - 2000, V[j]), (-u0 - 2000, V[j + 1]), (-u1 - 2000, V[j + 1]), (-u1 - 2000, V[j])]
    verts = out.reshape(-1, 3)
    if thick:
        verts = np.concatenate([verts, (p - normal * thick).reshape(-1, 3)])
        lines = [[(i, 0) for i in range(nu)], [(i, nv - 1) for i in range(nu)][::-1], [(0, j) for j in range(nv)][::-1], [(nu - 1, j) for j in range(nv)]]
        closed = np.allclose(p[:, 0], p[:, -1], atol=1e-5)  # a skirt or cuff that meets itself needs no wall along the seam
        for side, line in enumerate(lines):
            if closed and side in (1, 2):
                continue
            for step, ((i0, j0), (i1, j1)) in enumerate(zip(line, line[1:])):
                a, b = i0 * nv + j0, i1 * nv + j1
                faces.append((a, count + a, count + b, b))
                index.append(kinds[min(i0, i1, nu - 2), min(j0, j1, nv - 2)])
                long, base = float(np.linalg.norm(p[i1, j1] - p[i0, j0])), 4000 + 100 * side + 10 * (step // 6) + 0.0
                start = sum(float(np.linalg.norm(p[line[k + 1]] - p[line[k]])) for k in range(step - step % 6, step))
                uvs += [(base, start), (base + thick, start), (base + thick, start + long), (base, start + long)]
    obj = _mesh(name, layer, verts, faces, families, index, uvs if layer == "lo" else None, weight)
    _weld(obj)
    return obj


def skin(name: str, family: str, surf, us, vs, thick: float = 0.0, relief=None, families: list[str] | None = None, region=None,
         fine: tuple[int, int] = (160, 120), weight: float = 1.0) -> list:
    """Any bent sheet: surf(u, v) gives (x, y, z) and its outside is du x dv.
    thick closes it with a back and rims; 0 is for shapes that close on themselves.
    relief(u, v) lifts and region(u, v) paints the fine mesh only."""
    lo = _skin_mesh(name, "lo", surf, us, vs, thick, None, [family], None, weight)
    fu, fv = (np.unique(np.concatenate([np.linspace(s[0], s[-1], n), s])) for s, n in ((us, fine[0]), (vs, fine[1])))
    return [lo, _skin_mesh(name + "Hi", "hi", surf, fu, fv, thick, relief, families or [family], region, 1)]


def loop(name: str, family: str, centre, half: tuple[float, float], turns: int = 12, segs: int = 5, side=(0, 1, 0), square: float = 2.0,
         relief=None, families: list[str] | None = None, region=None, weight: float = 1.0) -> list:
    """A closed band: centre(u) gives (x, y, z) round 0..1; half = half width along
    `side` and half thickness outward. relief and region take (u, v), v round the band."""
    side = np.array(side, float)

    def surf(u, v):
        point = lambda w: np.stack(np.broadcast_arrays(*centre(w % 1.0), w)[:3], -1).astype(float)
        ahead = point(u + 1e-3) - point(u - 1e-3)
        away = np.cross(ahead, side)
        away /= np.maximum(np.linalg.norm(away, axis=-1, keepdims=True), 1e-9)
        c, s = np.cos(2 * np.pi * v), np.sin(2 * np.pi * v)
        c, s = (np.sign(k) * np.abs(k) ** (2 / square) for k in (c, s))
        q = point(u) + away * (half[1] * c)[..., None] - side * (half[0] * s)[..., None]
        return q[..., 0], q[..., 1], q[..., 2]
    return skin(name, family, surf, np.linspace(0, 1, turns + 1), np.linspace(0, 1, segs + 1), 0.0, relief, families, region, fine=(max(8 * turns, 96), 32), weight=weight)


def warp(parts: list, move) -> list:
    """Bends finished parts: move(xyz array) returns the new positions."""
    for obj in parts:
        co = np.empty(len(obj.data.vertices) * 3, np.float32)
        obj.data.vertices.foreach_get("co", co)
        obj.data.vertices.foreach_set("co", move(co.reshape(-1, 3)).astype(np.float32).ravel())
        obj.data.update()
    return parts


def noise(x, z, scale: float, seed: int = 0):
    """Smooth value noise in 0..1, for chipped paint and uneven edges."""
    grid = np.random.default_rng(seed).random((64, 64))
    u, v = np.asarray(x) * scale + 31.7, np.asarray(z) * scale + 17.3
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    fu, fv = u - i, v - j
    fu, fv = fu * fu * (3 - 2 * fu), fv * fv * (3 - 2 * fv)
    g = lambda a, b: grid[a % 64, b % 64]
    return (g(i, j) * (1 - fu) + g(i + 1, j) * fu) * (1 - fv) + (g(i, j + 1) * (1 - fu) + g(i + 1, j + 1) * fu) * fv


def _tag(obj, layer: str, weight: float = 1.0):
    obj["layer"], obj["families"], obj["weight"] = layer, json.dumps([obj["family"]]), weight
    return obj


def lathe(name: str, family: str, profile, segments: int = 16, squash: float = 1.0):
    """forge.lathe for profiles that turn back on themselves (rolled rims): every
    ring keeps one frame, where a sweep would mirror it and fold the surface."""
    import bmesh
    from mathutils import Vector
    bm = bmesh.new()
    turns = [2 * math.pi * (i + 0.5) / segments for i in range(segments)]
    rings = [[bm.verts.new(Vector((0, 0, z)))] if r == 0 else [bm.verts.new(Vector((r * math.cos(a), r * math.sin(a) * squash, z))) for a in turns] for r, z in profile]
    for a, b in zip(rings, rings[1:]):
        for i in range(segments):
            j = (i + 1) % segments
            face = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
            face = [v for k, v in enumerate(face) if v not in face[:k]]
            if len(face) > 2:
                bm.faces.new(face)
    for ring in (rings[0], rings[-1]):
        if len(ring) > 2:
            bm.faces.new(ring)
    return forge._object(name, bm, family)


def turned(name: str, family: str, profile, segs: int = 10, squash: float = 1.0, at=(0, 0, 0), rot=(0, 0, 0),
           fine_family: str | None = None, fine_profile=None, weight: float = 1.0) -> list:
    """A lathe-turned part (pommel, collar, boss), round in the fine mesh."""
    grow = 1 / math.cos(math.pi / segs) ** 0.5  # the polygon straddles the true circle
    lo = lathe(name, family, [(r * grow, z) for r, z in profile], segs, squash)
    hi = lathe(name + "Hi", fine_family or family, fine_profile or profile, 48, squash)
    return [forge.place(_tag(o, layer, weight), at, rot) for o, layer in ((lo, "lo"), (hi, "hi"))]


def _spline(points: np.ndarray, per: int) -> np.ndarray:
    padded = np.vstack([2 * points[0] - points[1], points, 2 * points[-1] - points[-2]])
    out = []
    for i in range(1, len(padded) - 2):
        p0, p1, p2, p3 = padded[i - 1:i + 3]
        for u in np.arange(per) / per:
            out.append(0.5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (3 * p1 - p0 - 3 * p2 + p3) * u ** 3))
    return np.array(out + [points[-1]])


def bar(name: str, family: str, path, sizes, side=(0, 1, 0), segs: int = 4, square: float = 4.0, twist: float = 0.0,
        fine_family: str | None = None, weight: float = 1.0, smooth: int = 1, follow: bool = False) -> list:
    """A forged bar along a path (guard, knuckle bow, hook); sizes[i] = half
    width across `side` and half width the other way at point i. twist = turns
    of rope twist, shown on the fine mesh only. smooth = light steps per path
    point, for bends that show in the outline. follow = the fine one keeps to
    the light one's straight runs (straps over a shoulder: a rounder fine path bakes black at the bends)."""
    pts, sz = np.array(path, float), np.array(sizes, float)
    if smooth > 1:
        rounded = _spline(np.hstack([pts, sz]), smooth)
        pts, sz = rounded[:, :3], np.maximum(rounded[:, 3:], 1e-3)
    if segs == 4:
        ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    else:
        ring = [(math.cos(2 * math.pi * (i + 0.5) / segs), math.sin(2 * math.pi * (i + 0.5) / segs)) for i in range(segs)]
    lo = _tag(forge.sweep(name, family, ring, [tuple(p) for p in pts], [tuple(s) for s in sz], side), "lo", weight)

    def corner(v):
        return math.copysign(abs(v) ** (2 / square), v)
    around = [(corner(math.cos(a)), corner(math.sin(a))) for a in np.linspace(0, 2 * math.pi, 28, endpoint=False)]
    if segs != 4:
        around = [(math.cos(a), math.sin(a)) for a in np.linspace(0, 2 * math.pi, 28, endpoint=False)]
    if twist:
        around = [(x * (1 + 0.16 * math.cos(4 * a)), y * (1 + 0.16 * math.cos(4 * a))) for (x, y), a in zip(around, np.linspace(0, 2 * math.pi, 28, endpoint=False))]
    fine = _spline(np.hstack([pts, sz]), 10)
    if follow:
        run = np.hstack([pts, sz])
        fine = np.array([a + (b - a) * t for a, b in zip(run, run[1:]) for t in np.linspace(0, 1, 6)[:-1]] + [run[-1]])
    hi = _tag(forge.sweep(name + "Hi", fine_family or family, around, [tuple(p) for p in fine[:, :3]],
                          [tuple(np.maximum(s, 1e-3)) for s in fine[:, 3:]], side), "hi")
    if twist:  # turn each ring about the path's own direction
        n = len(around)
        for i in range(len(fine)):
            centre = np.mean([hi.data.vertices[i * n + k].co[:] for k in range(n)], axis=0)
            ahead, behind = fine[min(i + 1, len(fine) - 1), :3], fine[max(i - 1, 0), :3]
            axis = forge.Vector(ahead - behind).normalized()
            spin = forge.Matrix.Rotation(2 * math.pi * twist * i / len(fine), 3, axis)
            for k in range(n):
                v = hi.data.vertices[i * n + k]
                v.co = forge.Vector(centre) + spin @ (v.co - forge.Vector(centre))
    return [lo, hi]


def detail(obj):
    """Marks a plain forge object as fine detail only: seen in the maps, not drawn."""
    return _tag(obj, "hi")


def solid(obj, weight: float = 1.0) -> list:
    """A plain forge object used as it is in both layers."""
    copy = obj.copy()
    copy.data = obj.data.copy()
    bpy.context.scene.collection.objects.link(copy)
    return [_tag(obj, "lo", weight), _tag(copy, "hi")]


def stud(at, radius: float, family: str = FITTING, facing: float = 0.0):
    """A domed rivet on a +-Y face (facing 0 = -Y, 180 = +Y, 90 = +X, -90 = -X)."""
    profile = [(0, 0.55 * radius), (radius * 0.5, 0.45 * radius), (radius * 0.85, 0.22 * radius), (radius, 0), (radius, -0.3 * radius), (0, -0.3 * radius)]
    return detail(forge.place(lathe("Stud", family, profile, 14), at=at, rot=(90, 0, facing)))


class Mask:
    """A drawing over (u, v) in 0..1 (v up) sampled by the fine mesh: engraving,
    inlay or paint. Values are small integers, the region numbers."""

    def __init__(self, width: int, height: int):
        self.w, self.h = width, height
        self.image = Image.new("L", (width, height), 0)
        self.pen = ImageDraw.Draw(self.image)

    def _px(self, points):
        return [(u * self.w, (1 - v) * self.h) for u, v in points]

    def polygon(self, points, value=1):
        self.pen.polygon(self._px(points), fill=value)

    def line(self, points, width: float, value=1):
        self.pen.line(self._px(points), fill=value, width=max(1, round(width * self.w)), joint="curve")

    def disc(self, centre, radius, value=1, aspect: float = 1.0):
        """aspect = real width of the drawing over its real height."""
        (x, y), = self._px([centre])
        rx, ry = radius * self.w, radius * self.h * aspect
        self.pen.ellipse([x - rx, y - ry, x + rx, y + ry], fill=value)

    def wedge(self, u, v, length, width, angle: float = 0, value=1, aspect: float = 1.0):
        """One cuneiform stroke: a broad head and a long tail, the mark of the design system."""
        a = math.radians(angle)
        shape = [(-width / 2, 0), (width / 2, 0), (width * 0.12, -length * 0.35), (0, -length), (-width * 0.12, -length * 0.35)]
        self.polygon([(u + x * math.cos(a) - y * math.sin(a), v + (x * math.sin(a) + y * math.cos(a)) * aspect) for x, y in shape], value)

    def at(self, u, v):
        if not hasattr(self, "_grid"):
            self._grid = np.asarray(self.image)
        i = np.clip(((1 - v) * self.h).astype(int), 0, self.h - 1)
        j = np.clip((u * self.w).astype(int), 0, self.w - 1)
        return self._grid[i, j].astype(int)

    def soft(self, u, v, blur: float = 1.5):
        """0..1 depth of the drawing, its sides sloped over `blur` pixels, so cuts have smooth walls."""
        if not hasattr(self, "_soft"):
            field = self.image.point(lambda p: 255 if p else 0).filter(ImageFilter.GaussianBlur(blur))
            self._soft = np.asarray(field, np.float32) / 255
        x = np.clip(np.asarray(u) * self.w - 0.5, 0, self.w - 1.001)
        y = np.clip((1 - np.asarray(v)) * self.h - 0.5, 0, self.h - 1.001)
        i, j = y.astype(int), x.astype(int)
        fy, fx = y - i, x - j
        g = self._soft
        return (g[i, j] * (1 - fx) + g[i, j + 1] * fx) * (1 - fy) + (g[i + 1, j] * (1 - fx) + g[i + 1, j + 1] * fx) * fy


# --------------------------------------------------------------------------
# Finish and bake
# --------------------------------------------------------------------------
def _flat(parts) -> list:
    return [o for p in parts for o in (_flat(p) if isinstance(p, (list, tuple)) else [p])]


def _select(objects) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]


def _join(objects, name: str, angle: float):
    for obj in objects:
        index = np.empty(len(obj.data.polygons), np.int32)
        obj.data.polygons.foreach_get("material_index", index)
        obj.data.materials.clear()  # also zeroes the faces' indices, so they are put back
        for family in json.loads(obj["families"]):
            obj.data.materials.append(forge.family_material(family))
        obj.data.polygons.foreach_set("material_index", index)
    _select(objects)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    item = bpy.context.view_layer.objects.active
    item.name = name
    bpy.ops.object.shade_auto_smooth(angle=math.radians(angle))
    return item


def _unwrap(obj) -> None:
    """Gives a part islands at one texel density (times its weight)."""
    mesh = obj.data
    if not mesh.uv_layers:
        _select([obj])
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")
    layer = mesh.uv_layers.active
    layer.name = "UVMap"
    uv = np.empty(len(mesh.loops) * 2, np.float32)
    layer.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    area = 0.0
    for poly in mesh.polygons:
        p = uv[list(poly.loop_indices)]
        q = np.roll(p, -1, 0)
        area += abs(np.sum(p[:, 0] * q[:, 1] - q[:, 0] * p[:, 1])) / 2
    scale = math.sqrt(sum(p.area for p in mesh.polygons) / max(area, 1e-9)) * obj["weight"]
    layer.data.foreach_set("uv", (uv * scale).ravel())


def finish(name: str, parts: list):
    """Joins the light parts into the item and the fine parts into its hidden source."""
    before = forge.EDGE_WEAR_RADIUS, forge.BEVEL_RADIUS, forge.GRIME, forge.RELIEF, forge.CREASE_DARKEN
    forge.EDGE_WEAR_RADIUS, forge.BEVEL_RADIUS, forge.GRIME, forge.RELIEF, forge.CREASE_DARKEN = EDGE_WEAR, ROUNDING, GRIME, RELIEF, CREASES
    parts = _flat(parts)
    for obj in parts:
        if "layer" not in obj:
            raise ValueError(f"{name}: {obj.name} has no layer; wrap it in solid() or detail()")
    lo, hi = ([o for o in parts if o["layer"] == layer] for layer in ("lo", "hi"))
    for obj in lo:
        _select([obj])
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        _unwrap(obj)
    item, source = _join(lo, name, SMOOTH_LO), _join(hi, name + "Source", SMOOTH_HI)
    forge.EDGE_WEAR_RADIUS, forge.BEVEL_RADIUS, forge.GRIME, forge.RELIEF, forge.CREASE_DARKEN = before  # a pack may hold plain forge items too
    for family in {f for obj in (item, source) for f in (m.name for m in obj.data.materials)}:
        bpy.data.materials[family].name = family + "+fine"  # so forge.py never reuses these finer shaders
    _select([item])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="CARDINAL", scale=True, margin_method="FRACTION", margin=MARGIN, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    item["source"] = source.name
    return item


EMISSIVE: set[str] = set()  # items that also get a grey picture of what shines by itself (painted.py)


def heal(paths: dict[str, Path]) -> None:
    """Repairs what the bake rays got wrong. No swatch is perfectly glossy, so roughness 0 marks texels no ray reached;
    a normal pointing into the surface (blue below the middle) comes from a ray that met a back side, and renders black."""
    from scipy.ndimage import distance_transform_edt
    missed = np.asarray(Image.open(paths["Roughness"]).convert("L")) < 6
    for channel, path in paths.items():
        if channel == "Emissive":  # half the size; a missed texel there is only dark
            continue
        pixels = np.asarray(Image.open(path).convert("RGB")).copy()
        if channel == "Normal":
            wrong = pixels[..., 2] < 136
            pixels[missed | wrong] = (128, 128, 255)
        elif missed.any() and not missed.all():
            pixels = pixels[tuple(distance_transform_edt(missed, return_distances=False, return_indices=True))]
        else:
            continue
        Image.fromarray(pixels).save(path)


def bake(item, out: Path, size: int = forge.MAP_SIZE) -> dict[str, Path]:
    """Carries the fine mesh's Color, Roughness, Metalness and Normal onto the item."""
    out.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    source = bpy.data.objects[item["source"]]
    settings = scene.render.bake
    before = scene.cycles.samples, settings.margin
    scene.cycles.samples = SAMPLES
    settings.use_selected_to_active, settings.use_cage = True, True
    cage = CAGE_OF.get(item.name, CAGE)
    settings.cage_extrusion, settings.max_ray_distance = cage, cage + REACH - CAGE
    settings.margin = 8 * SUPER
    bpy.ops.object.select_all(action="DESELECT")
    source.select_set(True)
    item.select_set(True)
    bpy.context.view_layer.objects.active = item
    paths = {}
    for channel in ("Color", "Roughness", "Metalness", "Normal") + (("Emissive",) if item.name in EMISSIVE else ()):
        image = bpy.data.images.new(f"{item.name}_{channel}", size * SUPER, size * SUPER, alpha=False)
        image.colorspace_settings.name = "sRGB" if channel == "Color" else "Non-Color"
        for slot in item.material_slots:
            nt = slot.material.node_tree
            nt.nodes["BakeTarget"].image = image
            nt.nodes.active = nt.nodes["BakeTarget"]
        for slot in source.material_slots:
            nt = slot.material.node_tree
            surface = nt.nodes["Material Output"].inputs["Surface"]
            if channel == "Normal":
                nt.links.new(nt.nodes["Principled BSDF"].outputs["BSDF"], surface)
            else:
                emit = nt.nodes["ChannelEmit"]
                nt.links.new(nt.nodes["Channel" + channel].outputs[0], emit.inputs["Color"])
                nt.links.new(emit.outputs["Emission"], surface)
        bpy.ops.object.bake(type="NORMAL" if channel == "Normal" else "EMIT")
        path = out / f"{item.name}_{channel}.png"
        image.filepath_raw, image.file_format = str(path), "PNG"
        image.save()
        with Image.open(path) as large:
            small = large.convert("RGB").resize((size, size), Image.BOX) if channel != "Emissive" else large.convert("L").resize((size // 2, size // 2), Image.BOX)
        small.save(path)
        paths[channel] = path
    if HEAL:
        heal(paths)
    settings.use_selected_to_active, settings.use_cage = False, False
    settings.cage_extrusion, settings.max_ray_distance = 0, 0
    scene.cycles.samples, settings.margin = before
    data = source.data
    bpy.data.objects.remove(source)
    bpy.data.meshes.remove(data)
    del item["source"]
    return paths
