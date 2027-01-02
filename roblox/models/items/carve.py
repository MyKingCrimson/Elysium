"""Carved weapons: solid shapes as distance fields, worn and weathered by what the shape itself tells.

Purpose: a part is one field (real thickness, real joints). Its fine mesh comes from marching cubes, its colours from how
         exposed or sunken every spot is; a light mesh for the game receives both as 1024 maps.
Dependencies: numpy, scipy, scikit-image, bpy. Public API: Part, Sheet, build, and the field and paint helpers below.
Axes as in weapon_kit.py: blade +Z, edge +X, studs. Fields are negative inside.
"""
from __future__ import annotations

import math
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, replace, field
from multiprocessing import get_context
from pathlib import Path
from typing import Callable

import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

BAND = 0.11  # studs: only this close to the surface is detail worked out
_LATTICE = np.random.default_rng(7).random((4, 64, 64, 64)).astype(np.float32)


# ---------------------------------------------------------------- numbers and noise
def curve(*points):
    z, v = zip(*points)
    f = PchipInterpolator(z, v)
    return lambda q: f(np.clip(q, z[0], z[-1])).astype(np.float32)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def noise(p, freq, seed: int = 0, stretch=(1, 1, 1)):
    """Smooth value noise, 0 to 1."""
    q = p * (np.asarray(stretch, np.float32) * freq) + seed * 11.37
    i = np.floor(q).astype(np.int32)
    f = q - i
    f = f * f * (3 - 2 * f)
    vol = _LATTICE[seed % 4]
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + w * vol[(i[:, 0] + dx) & 63, (i[:, 1] + dy) & 63, (i[:, 2] + dz) & 63]
    return out


def fbm(p, freq, octaves: int = 4, seed: int = 0, stretch=(1, 1, 1)):
    """Layered noise round 0, about -0.5 to 0.5."""
    out, amp, total = 0, 1.0, 0.0
    for k in range(octaves):
        out = out + amp * (noise(p, freq * 2.03 ** k, seed + k, stretch) - 0.5)
        total += amp
        amp *= 0.5
    return out / total * 1.6


def cells(p, size: float, seed: int = 0, stretch=(1, 1, 1)):
    """Distances to the nearest and second nearest scattered point, in cell sizes."""
    s = np.asarray(stretch, np.float32)
    q = p * s / size
    lo, hi = np.floor(q.min(0)) - 1, np.ceil(q.max(0)) + 1
    grid = np.stack(np.meshgrid(*[np.arange(a, b + 1) for a, b in zip(lo, hi)], indexing="ij"), -1).reshape(-1, 3)
    h = np.sin(grid @ np.array([[127.1, 269.5, 113.5], [311.7, 183.3, 271.9], [74.7, 246.1, 124.6]]) + seed * 3.1) * 43758.5453
    dist, _ = cKDTree(grid + (h - np.floor(h)) * 0.9).query(q, k=2)
    return dist.astype(np.float32).T


def hammered(p, size: float, depth: float, seed: int = 0, stretch=(1, 1, 1)):
    """Shallow round hammer dents, some deep, some hardly there, without a net of ridges between them; add it to a field."""
    near, second = cells(p, size, seed, stretch)
    bowl = (1 - step(0.0, 0.95, near)) * step(0.0, 0.5, second - near)
    return depth * bowl * (0.35 + 1.1 * noise(p, 1.3 / size, seed + 9))


# ---------------------------------------------------------------- fields
def smooth_min(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return mix(b, a, h) - k * h * (1 - h)


def smooth_max(a, b, k):
    return -smooth_min(-a, -b, k)


def ellipsoid(p, at, r):
    q = (p - np.asarray(at, np.float32)) / np.asarray(r, np.float32)
    k0 = np.sqrt((q * q).sum(1))
    g = np.sqrt(((q / np.asarray(r, np.float32)) ** 2).sum(1))
    return k0 * (k0 - 1) / np.maximum(g, 1e-6)


def box(p, at, half, round_: float):
    q = np.abs(p - np.asarray(at, np.float32)) - np.asarray(half, np.float32) + round_
    return np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - round_


def section(a, b, ra, rb, n: float = 2.0):
    """A rounded (n = 2) or boxier cross section with half sizes ra, rb, as a true distance close to its rim."""
    u, v = np.abs(a) / ra, np.abs(b) / rb
    g = np.maximum((u ** n + v ** n) ** (1 / n), 1e-5)
    grad = np.sqrt((np.maximum(u / g, 1e-6) ** (n - 1) / ra) ** 2 + (np.maximum(v / g, 1e-6) ** (n - 1) / rb) ** 2)
    return (g - 1) / grad


def rod(p, path, radii, squash: float = 1.0):
    """A round bar through the points, each with its own radius. Returns distance and place along it (0 to 1)."""
    path, radii = np.asarray(path, np.float32), np.asarray(radii, np.float32)
    lengths = np.linalg.norm(np.diff(path, axis=0), axis=1)
    start = np.concatenate([[0], np.cumsum(lengths)]) / lengths.sum()
    best, along = np.full(len(p), 9, np.float32), np.zeros(len(p), np.float32)
    for i, (a, b) in enumerate(zip(path, path[1:])):
        ab = b - a
        t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
        off = p - a - t[:, None] * ab
        if squash != 1:
            off = off * np.array([1, 1 / squash, 1], np.float32)
        d = np.sqrt((off * off).sum(1)) - mix(radii[i], radii[i + 1], t)
        near = d < best
        best, along = np.where(near, d, best), np.where(near, mix(start[i], start[i + 1], t), along)
    return best, along


def spline(points, n: int = 24):
    """A soft path through the points."""
    pts = np.asarray(points, float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    return PchipInterpolator(t, pts)(np.linspace(0, t[-1], n))


class Sheet:
    """A drawing on the flat (x right, z up) that fields read: shapes as distances, reliefs as heights."""

    def __init__(self, x0, x1, z0, z1, pitch: float = 0.003):
        self.x0, self.z1, self.pitch = x0, z1, pitch
        self.size = int((x1 - x0) / pitch), int((z1 - z0) / pitch)
        self.image = Image.new("L", self.size, 0)
        self.pen = ImageDraw.Draw(self.image)

    def shape(self, points, fill: int = 255):
        self.pen.polygon([((x - self.x0) / self.pitch, (self.z1 - z) / self.pitch) for x, z in points], fill=fill)
        return self

    def _read(self, grid, x, z):
        return map_coordinates(grid, [(self.z1 - z) / self.pitch, (x - self.x0) / self.pitch], order=1, mode="nearest").astype(np.float32)

    def distance(self):
        inside = np.asarray(self.image) > 127
        grid = ((distance_transform_edt(~inside) - distance_transform_edt(inside)) * self.pitch).astype(np.float32)
        return lambda x, z: self._read(grid, x, z)

    def relief(self, bevel: float):
        """0 outside, rising to 1 over `bevel` studs inside."""
        grid = np.clip(distance_transform_edt(np.asarray(self.image) > 127) * self.pitch / bevel, 0, 1).astype(np.float32)
        return lambda x, z: self._read(grid, x, z)

    def line(self, points):
        """Distance to a line through the points."""
        self.pen.line([((x - self.x0) / self.pitch, (self.z1 - z) / self.pitch) for x, z in points], fill=255, width=1)
        grid = (distance_transform_edt(np.asarray(self.image) < 128) * self.pitch).astype(np.float32)
        return lambda x, z: self._read(grid, x, z)


def wedge(at, length: float, turn: float, head: float = 0.5):
    """One cuneiform wedge: a three-cornered head with a long tail."""
    c, s = math.cos(turn), math.sin(turn)
    flat = [(-head / 2, 0), (head / 2, 0), (head * 0.13, -head * 0.62), (0.008, -length), (-0.008, -length), (-head * 0.13, -head * 0.62)]
    return [(at[0] + x * c - y * s, at[1] + x * s + y * c) for x, y in flat]


# ---------------------------------------------------------------- parts
@dataclass
class Spot:
    """What paint knows about every vertex: place, normal, how exposed (edge) or sunken (hollow) it is, and nearness to other parts."""
    p: np.ndarray
    n: np.ndarray
    fine: np.ndarray
    broad: np.ndarray
    joint: np.ndarray

    edge = property(lambda s: step(0.15, 1.1, s.fine) * 0.6 + step(0.1, 0.8, s.broad) * 0.6)
    hollow = property(lambda s: step(0.12, 1.0, -s.fine) * 0.6 + step(0.1, 0.8, -s.broad) * 0.7)


@dataclass
class Part:
    name: str
    lo: tuple
    hi: tuple
    base: Callable  # p -> distance
    detail: Callable  # p, d -> distance, only near the surface
    paint: Callable  # Spot -> rgb (0-255), roughness, metalness
    triangles: int
    voxel: float = 0.007
    weight: float = 1.0
    touches: tuple = ()  # parts whose joints gather dirt here
    plain: bool = False  # the light mesh follows the base shape; cracks and pits live in the maps only
    mesh: Callable | None = None  # instead of a field: returns vertices, faces, normals, fine, broad


def fit(parts: list, scale: float, *heights) -> list:
    """Hilts for big square hands: widens parts by `scale` and moves their heights, (drawn, wanted) pairs; lofted blades stay as they are."""
    drawn, wanted = np.array(sorted(heights), np.float32).T
    drawn = np.concatenate([[drawn[0] - 9 / scale], drawn, [drawn[-1] + 9 / scale]])
    wanted = np.concatenate([[wanted[0] - 9], wanted, [wanted[-1] + 9]])

    def back(p):
        return np.stack([p[:, 0] / scale, p[:, 1] / scale, np.interp(p[:, 2], wanted, drawn)], -1).astype(np.float32)

    def one(q):
        up = lambda z: float(np.interp(z, drawn, wanted))
        return replace(q, lo=(q.lo[0] * scale, q.lo[1] * scale, up(q.lo[2])), hi=(q.hi[0] * scale, q.hi[1] * scale, up(q.hi[2])),
                       base=lambda p: q.base(back(p)) * scale, detail=lambda p, d: q.detail(back(p), d / scale) * scale,
                       paint=lambda s: q.paint(replace(s, p=back(s.p))), voxel=q.voxel * min(scale, 1.15))
    return [q if q.mesh else one(q) for q in parts]


_JOB: dict = {}


def _slab(job):
    k, full = job
    part, xs, ys, zs = _JOB["part"], _JOB["xs"], _JOB["ys"], _JOB["zs"][k]
    shape = len(zs), len(ys), len(xs)
    z, y, x = np.meshgrid(zs, ys, xs, indexing="ij")
    p = np.stack([x.ravel(), y.ravel(), z.ravel()], -1).astype(np.float32)
    d = part.base(p).astype(np.float32)
    near = np.abs(d) < BAND
    if full and near.any():
        d[near] = part.detail(p[near], d[near])
    return np.clip(d, -BAND, BAND).reshape(shape)


def _carve(part: Part, full: bool = True):
    from skimage.measure import marching_cubes
    axes = [np.arange(a, b + part.voxel, part.voxel, dtype=np.float32) for a, b in zip(part.lo, part.hi)]
    _JOB.update(part=part, xs=axes[0], ys=axes[1], zs=np.array_split(axes[2], max(8, len(axes[2]) // 48)))
    with ProcessPoolExecutor(4, mp_context=get_context("fork")) as pool:
        d = np.concatenate(list(pool.map(_slab, [(k, full) for k in range(len(_JOB["zs"]))])))
    v, f, _, _ = marching_cubes(d, 0)
    grad = [map_coordinates(g, v.T, order=1, mode="nearest") for g in np.gradient(gaussian_filter(d, 0.8))]
    n = np.stack([grad[2], grad[1], grad[0]], -1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
    read = lambda s: map_coordinates(gaussian_filter(d, s), v.T, order=1, mode="nearest")
    small, large = read(1.6), read(6)
    fine, broad = small / (part.voxel * 0.45), (large - small) / (part.voxel * 2.2)
    place = lambda q: (q[:, ::-1] * part.voxel + np.asarray(part.lo)).astype(np.float32)
    calm = gaussian_filter(d, 1.1)  # the light mesh comes from a calmer shape: thinning a rough one leaves folded triangles
    if calm.min() < 0:
        a, b, _, _ = marching_cubes(calm, 0)
        a, b, _ = _largest(a, b, [], 0.01)
        _JOB["calm"] = place(a), b
    return place(v), f, n.astype(np.float32), fine, broad


def _linear(rgb):
    c = np.clip(rgb / 255, 0, 1)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def _largest(v, f, rest, keep: float = 0.004):
    """Drops crumbs that float free of the part."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    graph = coo_matrix((np.ones(len(f) * 2), (f[:, [0, 1]].ravel(), f[:, [1, 2]].ravel())), (len(v), len(v)))
    _, label = connected_components(graph, False)
    good = np.bincount(label)[label] > keep * len(v)
    index = np.cumsum(good) - 1
    return v[good], index[f[good[f[:, 0]]]], [r[good] for r in rest]


def _outward(v, f):
    """Turns a mesh that is inside out; the bake would look the wrong way."""
    one, two, three = (v[f[:, k]].astype(float) for k in range(3))
    return f[:, ::-1] if np.einsum("ij,ij->i", one, np.cross(two, three)).sum() < 0 else f


def _object(name, v, f, n=None, colour=None, rma=None):
    import bpy
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(v, [], f) if len(v) < 4000 else _fast(mesh, v, f)
    for key, data in (("Shade", colour), ("RMA", rma)):
        if data is not None:
            a = mesh.attributes.new(key, "FLOAT_COLOR", "POINT")
            a.data.foreach_set("color", np.c_[data, np.ones(len(v))].astype(np.float32).ravel())
    mesh.shade_smooth()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _fast(mesh, v, f):
    mesh.vertices.add(len(v))
    mesh.vertices.foreach_set("co", v.astype(np.float32).ravel())
    mesh.loops.add(f.size)
    mesh.loops.foreach_set("vertex_index", f.astype(np.int32).ravel())
    mesh.polygons.add(len(f))
    mesh.polygons.foreach_set("loop_start", np.arange(0, f.size, f.shape[1], dtype=np.int32))
    mesh.update(calc_edges=True)
    mesh.validate()


def _select(objects):
    import bpy
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]


def _lighten(high, part: Part, shape=None):
    """The mesh for the game: the fine one with everything flat taken out, laid out for its maps."""
    import bpy
    if shape:
        low = _object(part.name + "Low", *shape)
    else:
        low = high.copy()
        low.data = high.data.copy()
        low.name = part.name + "Low"
        bpy.context.scene.collection.objects.link(low)
        for a in ("Shade", "RMA"):
            low.data.attributes.remove(low.data.attributes[a])
        low.data.materials.clear()
    _select([low])
    m = low.modifiers.new("Less", "DECIMATE")
    m.ratio = part.triangles / max(len(low.data.loop_triangles) or sum(len(p.vertices) - 2 for p in low.data.polygons), 1)
    bpy.ops.object.modifier_apply(modifier="Less")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=0.0)
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(low.data.loops) * 2, np.float32)
    layer = low.data.uv_layers.active
    layer.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    start = np.empty(len(low.data.polygons), np.int32)
    low.data.polygons.foreach_get("loop_start", start)
    one, two = uv[start + 1] - uv[start], uv[start + 2] - uv[start]
    area = np.abs(one[:, 0] * two[:, 1] - one[:, 1] * two[:, 0]).sum() / 2
    uv *= math.sqrt(sum(p.area for p in low.data.polygons) / max(area, 1e-9)) * part.weight
    layer.data.foreach_set("uv", uv.ravel())
    layer.name = "UVMap"
    return low


def _emitter(attribute: str, channel: int | None):
    import bpy
    mat = bpy.data.materials.new(attribute + str(channel))
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    a = nt.nodes.new("ShaderNodeAttribute")
    a.attribute_name = attribute
    e, out = nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeOutputMaterial")
    source = a.outputs["Color"]
    if channel is not None:
        split = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(source, split.inputs[0])
        source = split.outputs[channel]
    nt.links.new(source, e.inputs["Color"])
    nt.links.new(e.outputs[0], out.inputs["Surface"])
    return mat


def _places(pairs, targets, size: int, out: Path):
    """Where on the light mesh every texel lies, as a picture of places (x, y, z, covered)."""
    import bpy
    scene = bpy.context.scene
    image = bpy.data.images.new("Places", size, size, alpha=False, float_buffer=True)
    image.colorspace_settings.name = "Non-Color"
    scene.render.bake.use_selected_to_active = False
    for t in targets:
        t.node_tree.nodes.active.image = image
        nt = t.node_tree
        geo, add, emit = (nt.nodes.new(k) for k in ("ShaderNodeNewGeometry", "ShaderNodeVectorMath", "ShaderNodeEmission"))
        add.inputs[1].default_value = (20, 20, 20)  # kept above 0, so that 0 means no surface
        nt.links.new(geo.outputs["Position"], add.inputs[0])
        nt.links.new(add.outputs[0], emit.inputs["Color"])
        nt.links.new(emit.outputs[0], next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
    for k, (_, o) in enumerate(pairs):
        _select([o])
        bpy.ops.object.bake(type="EMIT", use_clear=k == 0)
    flat = np.empty(size * size * 4, np.float32)
    image.pixels.foreach_get(flat)
    return flat.reshape(size, size, 4)[::-1, :, :3] - 20


def _heal(out: Path, name: str, size: int, truth, places) -> None:
    """Rays miss a few texels at folds and sharp rims (nothing painted is glossier than 0.05). Those take the colour of the
    nearest spot on the fine mesh. Then the maps are halved."""
    maps = {c: np.asarray(Image.open(out / f"{name}_{c}.png").convert("RGB")) for c in ("Roughness", "Color", "Metalness", "Normal")}
    missed = maps["Roughness"][..., 0] < 8
    there = missed & (places[..., 0] > -19)
    v, rgb, rma = truth
    _, index = cKDTree(v).query(places[there], workers=4)
    near = tuple(distance_transform_edt(missed, return_distances=False, return_indices=True))
    for channel, pixels in maps.items():
        if channel == "Normal":
            pixels = np.where((there | (~missed & (pixels[..., 2] < 140)))[..., None], (128, 128, 255), pixels).astype(np.uint8)
            pixels = np.where((missed & ~there)[..., None], pixels[near], pixels)
        else:
            pixels = pixels[near]
            pixels[there] = np.clip(rgb[index], 0, 255) if channel == "Color" else (rma[index, 0 if channel == "Roughness" else 1] * 255)[:, None]
        Image.fromarray(pixels).resize((size, size), Image.BOX).save(out / f"{name}_{channel}.png")
    print("missed", round(there.mean() * 100, 2), "%", flush=True)


def build(name: str, parts: list[Part], out: Path, size: int = 1024) -> int:
    """Carves, paints, lightens and bakes one weapon; writes <name>.fbx and its four maps. Returns its triangles."""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    out.mkdir(parents=True, exist_ok=True)
    known = {p.name: p for p in parts}
    highs, lows, truth = [], [], []
    for part in parts:
        v, f, n, fine, broad = part.mesh() if part.mesh else _carve(part)
        if not part.mesh:
            v, f, (n, fine, broad) = _largest(v, f, (n, fine, broad))
        f = _outward(v, f)
        joint = np.full(len(v), 9, np.float32)
        for other in part.touches:
            joint = np.minimum(joint, np.abs(known[other].base(v)))
        rgb, rough, metal = part.paint(Spot(v, n, fine, broad, np.exp(-joint / 0.035)))
        high = _object(part.name, v, f, None, _linear(rgb), np.c_[np.clip(rough, 0.05, 1), np.clip(metal, 0, 1), rough * 0])
        highs.append(high)
        truth.append((v, rgb, np.c_[np.clip(rough, 0.05, 1), np.clip(metal, 0, 1)]))
        shape = _JOB.pop("calm", None) if not part.mesh else None
        if shape:
            shape = shape[0], _outward(*shape)
        if part.plain:
            a, b = _carve(part, False)[:2]
            shape = a, _outward(a, b)
        lows.append(_lighten(high, part, shape))
        print(part.name, len(f), "->", len(lows[-1].data.polygons), flush=True)
    targets = []
    for low in lows:  # one material a part, so each part can be baked by itself
        target = bpy.data.materials.new("Target" + low.name)
        target.use_nodes = True
        target.node_tree.nodes.active = target.node_tree.nodes.new("ShaderNodeTexImage")
        low.data.materials.append(target)
        targets.append(target)
    _select(lows)
    bpy.ops.object.join()
    low = bpy.context.view_layer.objects.active
    low.name = low.data.name = name
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.002, shape_method="CONCAVE")
    bpy.ops.uv.seams_from_islands(mark_seams=False, mark_sharp=True)
    bpy.ops.mesh.separate(type="MATERIAL") if len(lows) > 1 else None
    bpy.ops.object.mode_set(mode="OBJECT")
    lows = list(bpy.context.selected_objects)
    pairs = [(highs[targets.index(o.material_slots[o.data.polygons[0].material_index].material)], o) for o in lows]
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 4
    b = scene.render.bake
    b.use_selected_to_active, b.cage_extrusion, b.max_ray_distance, b.margin = True, 0.045, 0.12, 0  # no margin: it would paint over other parts; _heal fills the gaps
    big = size * 2
    for channel, mat in (("Color", _emitter("Shade", None)), ("Roughness", _emitter("RMA", 0)), ("Metalness", _emitter("RMA", 1)), ("Normal", None)):
        image = bpy.data.images.new(channel, big, big, alpha=False)
        image.colorspace_settings.name = "sRGB" if channel == "Color" else "Non-Color"
        for t in targets:
            t.node_tree.nodes.active.image = image
        for h in highs:
            h.data.materials.clear()
            if mat:
                h.data.materials.append(mat)
        for k, (h, o) in enumerate(pairs):
            _select([o, h])
            part = known[h.name]
            b.cage_extrusion = 0.045 if part.plain or part.voxel > 0.0062 else 0.022  # a wide cage would overshoot small knobs
            bpy.ops.object.bake(type="EMIT" if mat else "NORMAL", use_clear=k == 0)
        path = out / f"{name}_{channel}.png"
        image.filepath_raw, image.file_format = str(path), "PNG"
        image.save()
    _heal(out, name, size, [np.concatenate(k) for k in zip(*truth)], _places(pairs, targets, big, out))
    for h in highs:
        bpy.data.objects.remove(h)
    _select(lows)
    bpy.ops.object.join() if len(lows) > 1 else None
    low = bpy.context.view_layer.objects.active
    low.name = low.data.name = name
    low.data.materials.clear()
    low.data.polygons.foreach_set("material_index", np.zeros(len(low.data.polygons), np.int32))
    bpy.ops.export_scene.fbx(filepath=str(out / f"{name}.fbx"), use_selection=True, mesh_smooth_type="FACE", path_mode="STRIP")
    return len(low.data.polygons)
