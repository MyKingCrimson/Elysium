"""Shared tools for building creatures: skins, plates and limbs as light meshes, and the bake of the fine ones onto them.

Purpose: one place for what every creature of this kin is made of, so they look related. Used by every creature here.
Dependencies: numpy, Pillow, bpy (only in make_object, paint_material and bake), ../items/game_light.py.
Public API: Mesh, slab, tube, simplify, Limb, Course, Pleats, ringed, crooked, fan_plate, roll_point, smooth_path, smooth_step, chain, rgb, mix, clouds, shell_paint, pearl_paint, make_object, bake,
draw_all, build_skinned, pick, roblox_axes.
"""
from __future__ import annotations

import json
import copy
import math
import multiprocessing
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent.parent / "items"))

SUPER = 2  # baked larger, then shrunk
STUDIO_SCALE = 0.01  # Studio reads one FBX unit as 100 studs
SHELL = ("#26343b", "#5f7479")
PEARL = ("#8f9ba0", "#e9ebe4")
FLESH = ("#8d8c89", "#d9d2c4")
ARM = ("#8f999c", "#d3d8d4")
NAIL = ("#98a3a4", "#dfe3dc")
SHEEN = ("#e8cfd2", "#c6e0dc", "#c8cbe4")  # the slow colour play of the pearl
ROUGH = {"shell": .42, "pearl": .34, "flesh": .8, "arm": .74, "nail": .5, "head": .4, "eye": .72}
X = np.array((1.0, 0, 0))
GAP = 60.0  # studs between the UV islands of one piece; the packer closes it


def rgb(code: str) -> np.ndarray:
    return np.array([int(code[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def mix(pair, g):
    g = np.clip(g, 0, 1)
    return rgb(pair[0]) + (rgb(pair[1]) - rgb(pair[0])) * (g[..., None] if np.ndim(g) else g)


def clouds(p, scale: float, seed: int = 0):
    """Soft mottling, about -1 to 1."""
    rs = np.random.RandomState(seed)
    ways = rs.normal(size=(6, 3)) * scale
    if np.ndim(p) > 1:
        return np.sin(p @ ways.T + rs.rand(6) * 6.28).mean(-1) * 1.8
    return float(np.sin(ways @ np.asarray(p) + rs.rand(6) * 6.28).mean() * 1.8)


def smooth_path(points, per: int = 40) -> np.ndarray:
    pts = [np.array(p, float) for p in points]
    pts = [2 * pts[0] - pts[1], *pts, 2 * pts[-1] - pts[-2]]
    out = []
    for i in range(1, len(pts) - 2):
        a, b, c, d = pts[i - 1:i + 3]
        for t in np.linspace(0, 1, per, endpoint=False):
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [pts[-2]])


def shell_paint(v, g):
    return mix(SHELL, g + .1 * clouds(v, 1.6, 3)), ROUGH["shell"]


def pearl_paint(v, g):
    play = [max(0, clouds(v, 1.0, 10 + i)) for i in range(3)]
    tint = sum((rgb(c) * w for c, w in zip(SHEEN, play)), np.ones(3) * .6) / (.6 + sum(play))
    return mix(PEARL, .35 + .6 * g) * tint ** .8, ROUGH["pearl"]


class Mesh:
    def __init__(self):
        self.v, self.f, self.uv, self.c, self.r = [], [], [], [], []
        self.patch = []  # one number per face where a surface folds over itself: each patch is baked apart

    def grid(self, rows, cols, point, rect, closed=False, flip=False, split=False):
        """point(i, j) -> (xyz, colour, rough); rect = (u0, v0, u1, v1) in studs. Returns the index of vert (i, j).
        split: triangles with one fixed diagonal, so the two sides of a thin sheet never cross."""
        base, wide = len(self.v), cols if closed else cols
        for i in range(rows):
            for j in range(wide):
                p, c, r = point(i, j)
                self.v.append(tuple(p)), self.c.append(tuple(c)), self.r.append(r)
        n = cols if closed else cols - 1
        uv = lambda i, j: (rect[0] + (rect[2] - rect[0]) * i / (rows - 1), rect[1] + (rect[3] - rect[1]) * j / n)  # noqa: E731
        for i in range(rows - 1):
            for j in range(n):
                quad = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
                for face in ((quad[:3], [quad[0], *quad[2:]]) if split else (quad,)):
                    face = face[::-1] if flip else face
                    self.f.append(tuple(base + a * wide + b % wide for a, b in face))
                    self.uv.append([uv(a, b) for a, b in face])
        return lambda i, j: base + i * wide + j % wide

    def surface(self, points, colours, rough, along, around, flip=False, patch=None):
        """A ready grid of points, closed round its second axis. patch = one number per point for the face that starts there. along, around = where its rows and columns lie on the sheet, in studs; around has one more entry, for the seam."""
        rows, cols = points.shape[:2]
        base = len(self.v)
        self.v += [tuple(p) for p in points.reshape(-1, 3)]
        self.c += [tuple(c) for c in colours.reshape(-1, 3)]
        self.r += rough.ravel().tolist()
        for i in range(rows - 1):
            for j in range(cols):
                quad = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)][::-1 if flip else 1]
                self.f.append(tuple(base + a * cols + b % cols for a, b in quad))
                self.uv.append([(along[a], around[b]) for a, b in quad])
                if patch is not None:
                    self.patch.append(int(patch[i, j]))

    def fan(self, ring, tip, colour, rough, rect):
        k = len(self.v)
        self.v.append(tuple(tip)), self.c.append(tuple(colour)), self.r.append(rough)
        m = len(ring)
        spot = lambda j: (rect[0] + rect[2] * (1 + math.cos(6.283 * j / m)), rect[1] + rect[2] * (1 + math.sin(6.283 * j / m)))  # noqa: E731
        for j in range(m):
            self.f.append((ring[j], ring[(j + 1) % m], k))
            self.uv.append([spot(j), spot(j + 1), (rect[0] + rect[2], rect[1] + rect[2])])


def slab(m: Mesh, surface, na, nb, thick, size, at=0.0, outward=None, paint=None, inner=1.0):
    """A plate: shell outside, pearl inside and on the rim. paint = (outside, inside), each (point, shade) -> (colour, roughness).
    inner = how much of its real size the inside gets on the texture sheet."""
    outside, inside = paint or (shell_paint, pearl_paint)
    e = 1e-3
    cache = {}

    def pn(i, j):
        if (i, j) not in cache:
            a, b = i / (na - 1), j / (nb - 1)
            a_, b_ = min(max(a, .02), .98), min(max(b, .02), .98)
            n = np.cross(surface(a_ + e, b_)[0] - surface(a_ - e, b_)[0], surface(a_, b_ + e)[0] - surface(a_, b_ - e)[0])
            n /= max(np.linalg.norm(n), 1e-9)
            cache[i, j] = (*surface(a, b), n)
        return cache[i, j]

    mid = pn(na // 2, nb // 2)
    sign = 1 if mid[2].dot(outward) > 0 else -1
    la, lb = size

    def front(i, j):
        v, g, n = pn(i, j)
        return (v + sign * n * thick / 2, *outside(v, g))

    def back(i, j):
        v, g, n = pn(i, j)
        return (v - sign * n * thick / 2, *inside(v, g))

    f = m.grid(na, nb, front, (at, 0, at + la, lb), flip=sign > 0)
    k = m.grid(na, nb, back, (at + GAP, 0, at + GAP + la * inner, lb * inner), flip=sign < 0)
    edge = [(i, 0) for i in range(na)] + [(na - 1, j) for j in range(1, nb)] + [(i, nb - 1) for i in range(na - 2, -1, -1)] + [(0, j) for j in range(nb - 2, 0, -1)]
    around = 2 * (la + lb) * inner
    for s, (p, q) in enumerate(zip(edge, edge[1:] + edge[:1])):
        quad = [f(*p), k(*p), k(*q), f(*q)]
        u, w = around * s / len(edge), around * (s + 1) / len(edge)
        uv = [(at + GAP * 2 + u, 0), (at + GAP * 2 + u, thick), (at + GAP * 2 + w, thick), (at + GAP * 2 + w, 0)]
        m.f.append(tuple(quad if sign > 0 else quad[::-1])), m.uv.append(uv if sign > 0 else uv[::-1])


def tube(m: Mesh, point, radius, axis, s0, s1, rows, segs, length, girth, dome0=True, dome1=True, at=0.0, flip=False, stops=None):
    """A limb piece from s0 to s1 with rounded ends that sit inside its neighbours, so a bent joint shows no gap.
    dome1 may also be rings (share of the radius, how far out) that close its end in another shape; a cup goes back in."""
    stops = [(s, 1.0, 0.0) for s in (np.linspace(s0, s1, rows) if stops is None else stops)]
    if dome0:
        stops.insert(0, (s0, .72, -.45))
    cup = dome1 if isinstance(dome1, tuple) else ((.72, .45),) if dome1 else ()
    stops += [(s1, *ring) for ring in cup]

    def at_(i, j):
        s, k, push = stops[i]
        p, c, r = point(s, j / segs)
        mid = axis(s)
        return mid[0] + (np.asarray(p) - mid[0]) * k + mid[1] * push * radius(s), c, r

    g = m.grid(len(stops), segs, at_, (at, 0, at + length, girth), closed=True, flip=flip)
    for i, push in ((0, -.7 if dome0 else 0), (len(stops) - 1, cup[-1][1] if isinstance(dome1, tuple) else .7 if dome1 else 0)):
        s = stops[i][0]
        ring = [g(i, j) for j in range(segs)]
        ring = ring[::-1] if (i == 0) != flip else ring
        _, c, r = point(s, .25)
        spread = min(.18, girth / 8)
        m.fan(ring, axis(s)[0] + axis(s)[1] * push * radius(s), c, r, (at + GAP * (3 if i == 0 else 4), 0, spread))


class Limb:
    """A tapering tube along a curve, with a frame that never twists."""

    def __init__(self, path, radii, flat=1.0, kind="arm"):
        self.q = smooth_path([tuple(p) + (r,) for p, r in zip(path, radii)], 30)
        # bends as wide as the limb is thick: tighter ones fold the skin through itself
        run = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(self.q[:, :3], axis=0), axis=1))))
        even = np.linspace(-run[-1], 2 * run[-1], 1201)  # by length: the samples lie closer together near a joint and would pull the curve into a corner
        path = np.stack([np.interp(even, run, self.q[:, k]) for k in range(3)], 1)
        path[:400], path[801:] = 2 * path[400] - path[800:400:-1], 2 * path[800] - path[799:399:-1]  # carried on past both ends, so those stay put
        wide = np.polyval(np.polyfit(run, self.q[:, 3], 1), run) * (2.4 if kind == "nail" else 1.1)
        near = np.exp(-((run[:, None] - even[None]) / wide[:, None]) ** 2 / 2)
        self.q[:, :3] = near @ path / near.sum(1)[:, None]
        t = np.gradient(self.q[:, :3], axis=0)
        self.t = t / np.linalg.norm(t, axis=1)[:, None]
        a = np.array((.45, 1.0, 0))
        self.a = []
        for d in self.t:
            a = a - d * a.dot(d)
            a = a / np.linalg.norm(a)
            self.a.append(a)
        self.flat, self.kind = flat, kind
        self.length = float(np.linalg.norm(np.diff(self.q[:, :3], axis=0), axis=1).sum())

    def _at(self, s):
        """Middle, radius, direction and side at a share s of the length, blended between the samples: steps would show as rings."""
        f = min(max(s, 0), 1) * (len(self.q) - 1)
        i = min(int(f), len(self.q) - 2)
        q, t, a = ((1 - f + i) * v[i] + (f - i) * v[i + 1] for v in (self.q, self.t, self.a))
        t = t / np.linalg.norm(t)
        a = a - t * a.dot(t)
        return q[:3], float(q[3]), t, a / np.linalg.norm(a)

    def straight(self):
        """The same limb pulled straight."""
        out = copy.copy(self)
        run = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(self.q[:, :3], axis=0), axis=1))))
        out.q = np.c_[np.zeros((len(run), 2)), run, self.q[:, 3]]
        out.t, out.a = np.tile((0, 0, 1.0), (len(run), 1)), [np.array((1.0, 0, 0))] * len(run)
        return out

    def knuckles(self, joints, sizes):
        """Swells the limb at these points into bony knuckles with a collar on both sides; rows() then gives them lines of their own."""
        run = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(self.q[:, :3], axis=0), axis=1))))
        thin, share = self.q[:, 3].copy(), np.linspace(0, 1, len(run))
        self.knots = []
        for joint, size in zip(joints, sizes):
            k = np.argmin(((self.q[:, :3] - joint) ** 2).sum(1))
            x, r = (run - run[k]) / thin[k], thin[k]
            self.q[:, 3] += r * (size * np.exp(-np.abs(x / 1.15) ** 2.6) + .3 * size * np.exp(-((np.abs(x) - 2.0) / .3) ** 2) - .28 * size * np.exp(-((np.abs(x) - 1.45) / .25) ** 2))
            self.knots += [float(np.interp(run[k] + q * r, run, share)) for q in (-2.4, -2.0, -1.45, -.75, 0, .75, 1.45, 2.0, 2.4)]
        return self

    def rows(self, count):
        """Shares of the length for a light mesh: many where the limb bends, few where it is straight."""
        turn = np.arccos(np.clip((self.t[1:] * self.t[:-1]).sum(1), -1, 1))
        turn = np.convolve(turn, np.hanning(9) / np.hanning(9).sum(), "same")
        gone = np.concatenate([[0], np.cumsum(1 / len(turn) + 1.1 * turn / max(turn.sum(), 1e-6))])
        even = np.interp(np.linspace(0, gone[-1], count), gone, np.linspace(0, 1, len(gone)))
        knots = getattr(self, "knots", [])
        if knots:  # always the same number of lines, so limbs of one kind can share a sheet
            room = [min(abs(s - q) for q in knots) if 0 < s < 1 else 9 for s in even]
            even = even[np.sort(np.argsort(room, kind="stable")[round(.7 * count):])]
        return sorted([*even, *knots])

    def axis(self, s):
        middle, _, t, _ = self._at(s)
        return middle, t

    def radius(self, s):
        return self._at(s)[1]

    def point(self, s, t):
        middle, r, d, a = self._at(s)
        an = 2 * math.pi * t
        out = a * math.cos(an) + np.cross(d, a) * math.sin(an) * self.flat
        if self.kind == "arm":
            c = mix(ARM, .66 - .16 * math.sin(an + .6))
            soft = max(0, 1 - s / .16)  # the first part is still body
            c = c * (1 - soft) + mix(FLESH, .75) * soft
            return middle + out * r, c, ROUGH["arm"]
        step = (s * 13) % 1
        return middle + out * r * (.95 + .13 * step), mix(NAIL, .3 + .7 * step), ROUGH["nail"]


def crooked(path, radius, drop=0.0) -> Limb:
    """A long thin leg with one bend too many: thick at the joints, thin between them."""
    path = [np.array(q, float) - np.array((0, 0, drop)) for q in path]
    pts = []
    for a, b in zip(path[:-1], path[1:]):
        pts += [a, a + (b - a) * .12, a + (b - a) * .5, a + (b - a) * .88]
    pts.append(path[-1])
    n = len(pts)
    return Limb(pts, [radius * (1.25 if i % 4 == 0 else .8 if i % 4 == 2 else .95) * (1 - .55 * i / (n - 1)) for i in range(n)], .8, "nail")


def roll_point(roll: Limb, s, t):
    middle, r, d, a = roll._at(s)
    an = 2 * math.pi * t
    return middle + (a * math.cos(an) + np.cross(d, a) * math.sin(an)) * r


def fan_plate(m: Mesh, fine, centre, up, along, length, wide, at):
    up, along = np.asarray(up, float) / np.linalg.norm(up), np.asarray(along, float)
    along = along - up * along.dot(up)
    along /= np.linalg.norm(along)
    side = np.cross(up, along)

    def surface(a, b):
        x, y = 2 * b - 1, a
        w = wide * (.35 + .65 * math.sin(math.pi * min(.5, .1 + y * .55))) * (1 - .45 * max(0, y - .7) / .3)
        ring = (y * 3 + .3 * x * x) % 1
        return centre + along * length * (y - .4) * (1 - .12 * x * x) + side * w * x + up * (.12 * length * (1 - x * x) + .015 * ring), .1 + .7 * ring

    slab(m, surface, 24 if fine else 3, 24 if fine else 3, .05, (length, wide * 2), at, up)


def _apart(bpy, m: Mesh, step=30.0) -> tuple:
    """The same surface with its patches moved step studs apart, and the normals it had as a whole, one per face corner."""
    me = bpy.data.meshes.new("whole")
    me.from_pydata(m.v, [], m.f)
    normals = np.empty(len(m.v) * 3, np.float32)
    me.vertex_normals.foreach_get("vector", normals)
    normals = normals.reshape(-1, 3)
    out, place = Mesh(), {}
    out.uv = m.uv
    patches = m.patch + [-1] * (len(m.f) - len(m.patch))
    for face, patch in zip(m.f, patches):
        for v in face:
            if (v, patch) not in place:
                place[v, patch] = len(out.v)
                out.v.append((m.v[v][0], m.v[v][1], m.v[v][2] + step * (patch + 1))), out.c.append(m.c[v]), out.r.append(m.r[v])
        out.f.append(tuple(place[v, patch] for v in face))
    return out, [tuple(normals[v]) for face in m.f for v in face]


def make_object(bpy, name, mesh: Mesh, shift, uv=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(np.asarray(v) + shift) for v in mesh.v], [], mesh.f)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if uv:
        layer = me.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", np.array([c for face in mesh.uv for c in face], np.float32).ravel())
    col = me.attributes.new("tone", "FLOAT_COLOR", "POINT")
    rgb = np.array(mesh.c)
    col.data.foreach_set("color", np.c_[np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4), np.ones(len(rgb))].astype(np.float32).ravel())
    rough = me.attributes.new("rough", "FLOAT", "POINT")
    rough.data.foreach_set("value", np.array(mesh.r, np.float32))
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return ob


def paint_material(bpy, image):
    mat = bpy.data.materials.new("fine")
    mat.use_nodes = True
    n, k = mat.node_tree.nodes, mat.node_tree.links
    n.clear()
    out, emit, tone, rough = (n.new(t) for t in ("ShaderNodeOutputMaterial", "ShaderNodeEmission", "ShaderNodeAttribute", "ShaderNodeAttribute"))
    tone.attribute_name, rough.attribute_name = "tone", "rough"
    diffuse, noise, bump, where = (n.new(t) for t in ("ShaderNodeBsdfDiffuse", "ShaderNodeTexNoise", "ShaderNodeBump", "ShaderNodeTexCoord"))
    noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = 9, 5
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = .5, .03
    k.new(where.outputs["Object"], noise.inputs["Vector"]), k.new(noise.outputs["Fac"], bump.inputs["Height"]), k.new(bump.outputs[0], diffuse.inputs["Normal"])
    return mat, {"Color": lambda: (k.new(tone.outputs["Color"], emit.inputs[0]), k.new(emit.outputs[0], out.inputs[0])),
                 "Roughness": lambda: (k.new(rough.outputs["Fac"], emit.inputs[0]), k.new(emit.outputs[0], out.inputs[0])),
                 "Normal": lambda: k.new(diffuse.outputs[0], out.inputs[0])}


def bake(bpy, lows, highs, folder: Path, stem: str, map_size: int, cage_of, sharp) -> dict:
    """Packs the light pieces on one sheet and bakes the fine ones onto it: writes <stem>_Color, _ColorStudio, _Roughness and _Normal.
    cage_of(name) = studs the rays start outside a piece, sharp(name) = degrees from where an edge stays crisp. Returns {name: flat list of UVs}."""
    from PIL import Image, ImageFilter

    from game_light import lift

    scene = bpy.context.scene
    # one texture sheet: every island keeps its real size, the packer places them
    bpy.ops.object.select_all(action="DESELECT")
    for ob in lows:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = lows[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin_method="FRACTION", margin=.0035, shape_method="AABB")
    bpy.ops.object.mode_set(mode="OBJECT")
    sheet = {}
    for ob in lows:
        flat = np.empty(len(ob.data.loops) * 2, np.float32)
        ob.data.uv_layers[0].data.foreach_get("uv", flat)
        sheet[ob.name] = flat
        if not ob.data.has_custom_normals:
            ob.data.set_sharp_from_angle(angle=math.radians(sharp(ob.name)))

    image = bpy.data.images.new("bake", map_size * SUPER, map_size * SUPER, float_buffer=False)
    plain = bpy.data.materials.new("light")
    plain.use_nodes = True
    node = plain.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    plain.node_tree.nodes.active = node
    for ob in lows:
        ob.data.materials.append(plain)
    fine, wire = paint_material(bpy, image)
    for ob in highs:
        ob.data.materials.append(fine)
    cages = [cage_of(ob.name) for ob in lows]
    joined = []
    for cage in sorted(set(cages), reverse=True):
        pair = []
        for obs in (highs, lows):
            copies = []
            for ob, own in zip(obs, cages):
                if own == cage:
                    c = ob.copy()
                    c.data = ob.data.copy()
                    scene.collection.objects.link(c)
                    copies.append(c)
            bpy.ops.object.select_all(action="DESELECT")
            for c in copies:
                c.select_set(True)
            bpy.context.view_layer.objects.active = copies[0]
            bpy.ops.object.join()
            pair.append(copies[0])
        joined.append((*pair, cage))
    for ob in lows + highs:
        ob.hide_render = True
    missed = None
    for channel, kind in (("Roughness", "EMIT"), ("Color", "EMIT"), ("Normal", "NORMAL")):
        wire[channel]()
        image.colorspace_settings.name = "sRGB" if channel == "Color" else "Non-Color"
        layers = []
        for wider in (1, 3, 8):  # a narrow cage keeps apart what lies close together; where its rays find nothing, a wider one fills in
            for fine_one, light_one, cage in joined:
                bpy.ops.object.select_all(action="DESELECT")
                fine_one.select_set(True), light_one.select_set(True)
                bpy.context.view_layer.objects.active = light_one
                bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=cage * wider, max_ray_distance=cage * wider * 2.6, margin=10, use_clear=cage == joined[0][2])
            px = np.empty(image.size[0] * image.size[1] * 4, np.float32)
            image.pixels.foreach_get(px)
            layers.append((np.clip(px.reshape(image.size[1], image.size[0], 4)[::-1, :, :3], 0, 1) * 255 + .5).astype(np.uint8))
        if missed is None:
            missed = [layer.max(2, keepdims=True) < 20 for layer in layers]  # nothing is that smooth
            nearest = _nearest_painted(~missed[0][..., 0] | ~missed[1][..., 0] | ~missed[2][..., 0])
        px = np.where(missed[0], np.where(missed[1], layers[2], layers[1]), layers[0])[nearest]
        if channel == "Normal":  # leaning over this far, a ray has hit the back of a folded layer: such spots become flat, or they shine black
            wrong = Image.fromarray(((px[..., 2] < 170) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(2))
            flat = Image.new("RGB", wrong.size, (128, 128, 255))
            px = np.asarray(Image.composite(flat, Image.fromarray(px).convert("RGB"), wrong))
        small = Image.fromarray(px).resize((map_size, map_size), Image.LANCZOS)
        if channel == "Color":
            small.save(folder / f"{stem}_ColorStudio.png")
            small = Image.fromarray(lift(np.asarray(small), np.zeros((map_size, map_size), np.uint8), .55))
        small.convert("L" if channel == "Roughness" else "RGB").save(folder / f"{stem}_{channel}.png")
    return sheet


def _nearest_painted(painted: np.ndarray) -> tuple:
    """Rows and columns of a painted pixel close to each pixel. What no ray has reached, and all the room between the islands, takes its paint:
    left black it shines through at the seams as soon as the sheet is seen smaller."""
    size = painted.shape
    for axis in (0, 1):  # the outermost pixels are half black already
        painted = painted & np.roll(painted, 2, axis) & np.roll(painted, -2, axis)
    row, col = (np.where(painted, k, -(1 << 20)).astype(np.int32) for k in np.indices(size))
    here = np.indices(size)
    for step in [1, *(1 << k for k in range(max(size).bit_length() - 1, -1, -1))]:
        for down, right in ((0, step), (0, -step), (step, 0), (-step, 0), (step, step), (-step, -step), (step, -step), (-step, step)):
            r2, c2 = (np.roll(k, (down, right), (0, 1)) for k in (row, col))
            closer = (r2 - here[0]) ** 2.0 + (c2 - here[1]) ** 2.0 < (row - here[0]) ** 2.0 + (col - here[1]) ** 2.0
            row, col = np.where(closer, r2, row), np.where(closer, c2, col)
    return np.clip(row, 0, size[0] - 1), np.clip(col, 0, size[1] - 1)


def smooth_step(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


class Course:
    """A smooth line with a frame that keeps one direction sideways."""

    def __init__(self, points, per=40, side=X):
        self.p = smooth_path(points, per)
        self.side = np.asarray(side, float)
        t = np.gradient(self.p, axis=0)
        self.t = t / np.linalg.norm(t, axis=1)[:, None]

    def frame(self, u):
        """Point, towards the belly, along, sideways."""
        i = min(max(u, 0), 1) * (len(self.p) - 1)
        k = min(int(i), len(self.p) - 2)
        d = self.t[k] + (self.t[k + 1] - self.t[k]) * (i - k)
        d = d / np.linalg.norm(d)
        side = self.side - d * self.side.dot(d)
        side /= np.linalg.norm(side)
        return self.p[k] + (self.p[k + 1] - self.p[k]) * (i - k), -np.cross(d, side), d, side

    def share(self, points):
        """How far along the line each point is."""
        points = np.asarray(points, float)
        return np.array([np.argmin(((self.p - q) ** 2).sum(1)) for q in points]) / (len(self.p) - 1)


class Pleats:
    """A bare neck in loose, slanting pleats. lump = (share of the way, height, length) of a thicker place, as a share of the radius."""

    def __init__(self, course: Course, radii, rings: int, colours, lump=None):
        self.course, self.rings, self.colours, self.lump = course, rings, colours, lump
        self.r = smooth_path([(r, 0, 0) for r in radii], 60)[:, 0]

    def share(self, ring, an):
        """Where along the neck a pleat lies at one side."""
        u = ring / self.rings
        for _ in range(12):
            u = (ring - .35 * math.sin(an + u * 9) - .22 * math.sin(2 * an + 3)) / self.rings
        return min(1, max(0, u))

    def point(self, ring, t):
        """ring counts the pleats from the chest to the head; whole numbers are the valleys."""
        an = 2 * math.pi * t
        u = self.share(ring, an)
        p, n, d, si = self.course.frame(u)
        f = abs(math.sin(math.pi * ring)) ** .6
        r = float(np.interp(u, np.linspace(0, 1, len(self.r)), self.r))
        big = self.r.max()
        lump = self.lump[1] * math.exp(-abs((u - self.lump[0]) / self.lump[2]) ** 2.4) if self.lump else 0
        r *= 1 + .13 * (f - .6) + .05 * math.sin(3 * an + u * 14) + lump * (1 + .12 * math.sin(an + 1))
        v = p + (si * math.cos(an) + n * math.sin(an)) * r
        vein = clouds(v / big, 2.6, 6)
        return v + (v - p) * .012 * vein * f, mix(self.colours, .14 + .68 * f + .07 * math.sin(4 * an + u * 20) * f + .07 * vein), ROUGH["flesh"]


def ringed(limb: Limb, colours, rings=1.45, round_from=.90):
    """A flat feeler in soft rings, like a tongue: point(s, t) for tube()."""
    def point(s, t):
        middle, rad, d, a = limb._at(s)
        an = 2 * math.pi * t
        ring = abs(math.sin(math.pi * s * limb.length * rings)) ** .5
        round_ = float(smooth_step(round_from, 1, s))
        thick = limb.flat * (1 - round_) + round_
        groove = 1 - .16 * math.exp(-(math.cos(an) / .25) ** 2) * (math.sin(an) > 0) * (1 - round_)
        rad *= .90 + .12 * ring
        v = middle + a * rad * math.cos(an) + np.cross(d, a) * rad * math.sin(an) * thick * groove
        return v, mix(colours, .36 + .46 * ring + .10 * math.sin(3 * an) + .10 * clouds(v, 1.5, 9)), ROUGH["arm"]
    return point


def chain(share, stops, names, soft):
    """{bone: weights}: each point follows the bone it lies on, blended round the joints between them."""
    share = np.asarray(share)
    rise = [np.ones(len(share)), *(smooth_step(stop - soft, stop + soft, share) for stop in stops[1:]), np.zeros(len(share))]
    return {name: rise[k] - rise[k + 1] for k, name in enumerate(names)}


def simplify(m: Mesh, triangles: int) -> np.ndarray:
    """Thins a closed grid out to so many triangles; ridges and valleys keep theirs. Returns where each vertex left lies on the sheet."""
    import bpy
    import bmesh  # comes with bpy, so after it
    me = bpy.data.meshes.new("dense")
    me.from_pydata(m.v, [], m.f)
    layer = me.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", np.array([c for face in m.uv for c in face], np.float32).ravel())
    ob = bpy.data.objects.new("dense", me)
    bpy.context.scene.collection.objects.link(ob)
    thin = ob.modifiers.new("thin", "DECIMATE")
    thin.ratio = triangles / (2 * len(m.f))
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    b = bmesh.new()
    b.from_mesh(done)
    sheet = b.loops.layers.uv.active
    colour = {tuple(np.round(v, 3)): (c, k) for v, c, k in zip(m.v, m.c, m.r)}
    some = next(iter(colour.values()))
    m.v = [tuple(v.co) for v in b.verts]
    m.c, m.r = (list(q) for q in zip(*(colour.get(tuple(np.round(v, 3)), some) for v in m.v)))
    m.f = [tuple(v.index for v in f.verts) for f in b.faces]
    m.uv = [[tuple(loop[sheet].uv) for loop in f.loops] for f in b.faces]
    where = np.array([tuple(v.link_loops[0][sheet].uv) for v in b.verts])
    b.free()
    bpy.data.objects.remove(ob)  # or it would lie in the light while the sheets are baked
    return where


_JOBS: list = []  # what the drawing processes work through


def draw_all(jobs) -> list[dict]:
    """jobs = [(name, mesh, draw(Mesh, fine), weigh(points) -> bone name or {bone: weights}, name of the part it shares its texture with or None,
    draw for the bake or None)], drawn on all cores. The last one is the same surface pulled straight: tight knees do not bake cleanly."""
    _JOBS[:] = jobs
    with multiprocessing.get_context("fork").Pool() as pool:
        return pool.map(_draw, range(len(jobs)), 1)


def _draw(k):
    name, mesh, draw, weigh, *share = _JOBS[k]
    share, straight = (*share, None, None)[:2]
    low, high, bake_low = Mesh(), Mesh(), Mesh()
    draw(low, False)
    if share is None:
        (straight or draw)(high, True)
        if straight:
            straight(bake_low, False)
    weights = weigh(np.array(low.v))
    if isinstance(weights, str):
        weights = {weights: np.ones(len(low.v))}
    return {"name": name, "mesh": mesh, "low": low, "bake_low": bake_low if straight else low, "high": high, "share": share, "weights": weights}


def pick(table, rest, name):
    return next((v for k, v in table.items() if name.startswith(k)), rest)


def _material(bpy, folder, stem):
    mat = bpy.data.materials.new(stem)
    mat.use_nodes = True
    n, k = mat.node_tree.nodes, mat.node_tree.links
    shader = n["Principled BSDF"]
    for channel in ("Color", "Roughness", "Normal"):
        tex = n.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(folder / f"{stem}_{channel}.png"))
        if channel != "Color":
            tex.image.colorspace_settings.name = "Non-Color"
        if channel == "Normal":
            bend = n.new("ShaderNodeNormalMap")
            k.new(tex.outputs[0], bend.inputs["Color"]), k.new(bend.outputs[0], shader.inputs["Normal"])
        else:
            k.new(tex.outputs[0], shader.inputs["Base Color" if channel == "Color" else "Roughness"])
    return mat


def _rig(bpy, name, bones, needed, root):
    """An armature with the bones a mesh needs and all bones above them; the root bone lies at the origin and moves nothing itself."""
    keep = set()
    for bone in needed:
        while bone:
            keep.add(bone)
            bone = bones[bone][1]
    armature = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name, armature)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for bone, (spot, parent) in bones.items():
        if bone in keep:
            made[bone] = armature.edit_bones.new(bone)
            made[bone].head, made[bone].tail = tuple(spot - root), tuple(spot - root + np.array((0, 0, .4)))
    for bone in made:
        if bones[bone][1]:
            made[bone].parent = made[bones[bone][1]]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig, sorted(keep)


def roblox_axes(v) -> list:
    """Building axes to the root's own axes."""
    return [round(float(-v[0]), 4), round(float(v[2]), 4), round(float(v[1]), 4)]


def _thinned(bpy, ob, name, share):
    """A copy with fewer triangles, on the same bones and textures."""
    thin = ob.copy()
    thin.data = ob.data.copy()
    thin.name = thin.data.name = name
    bpy.context.scene.collection.objects.link(thin)
    bpy.ops.object.select_all(action="DESELECT")
    thin.select_set(True)
    bpy.context.view_layer.objects.active = thin
    fewer = thin.modifiers.new("Fewer", "DECIMATE")
    fewer.ratio, fewer.use_collapse_triangulate = share, True
    thin.modifiers.move(len(thin.modifiers) - 1, 0)
    bpy.ops.object.modifier_apply(modifier="Fewer")
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    return thin


def _as_one(bpy, objects, names, share):
    """Copies of objects that were cut from one skin, thinned out as one: the cut stays closed and the light runs on over it."""
    copies = []
    for ob in objects:
        c = ob.copy()
        c.data = ob.data.copy()
        c.parent = None
        c.modifiers.clear()
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    stuff = [ob.data.materials[0] for ob in objects]
    bones = [{b.name for b in ob.parent.data.bones} for ob in objects]
    bpy.ops.object.select_all(action="DESELECT")
    for c in copies:
        c.select_set(True)
    whole = copies[0]
    bpy.context.view_layer.objects.active = whole
    bpy.ops.object.join()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="VERT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.mesh.select_non_manifold()
    bpy.ops.mesh.remove_doubles(threshold=1e-4)
    bpy.ops.object.mode_set(mode="OBJECT")
    if share < 1:
        fewer = whole.modifiers.new("Fewer", "DECIMATE")
        fewer.ratio, fewer.use_collapse_triangulate = share, True
        bpy.ops.object.modifier_apply(modifier="Fewer")
        bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    me = whole.data
    normal = {}
    for f in me.polygons:
        for i, v in zip(f.loop_indices, f.vertices):
            normal[tuple(np.round(f.center, 4)), tuple(np.round(me.vertices[v].co, 4))] = tuple(me.corner_normals[i].vector)
    before = set(bpy.data.objects)
    bpy.ops.object.select_all(action="DESELECT")
    whole.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    out = []
    for part in [whole, *(set(bpy.data.objects) - before)]:
        me = part.data
        k = stuff.index(me.materials[me.polygons[0].material_index])
        me.materials.clear()
        me.materials.append(stuff[k])
        for group in [g for g in part.vertex_groups if g.name not in bones[k]]:
            part.vertex_groups.remove(group)
        bpy.ops.object.select_all(action="DESELECT")
        part.select_set(True)
        bpy.context.view_layer.objects.active = part
        bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
        me.normals_split_custom_set([normal[tuple(np.round(f.center, 4)), tuple(np.round(me.vertices[v].co, 4))] for f in me.polygons for v in f.vertices])
        part.name = me.name = names[k]
        part.parent = objects[k].parent
        part.modifiers.new("Skin", "ARMATURE").object = objects[k].parent
        out.append((k, part))
    return [part for _, part in sorted(out, key=lambda q: q[0])]


def _tuck(ob, ways):
    """Moves every point back by the ways its bones have gone. Its light stays as it is out there, because sliding bones do not turn it."""
    me = ob.data
    light = [tuple(q.vector) for q in me.corner_normals]
    back = {g.index: np.asarray(ways[g.name], float) for g in ob.vertex_groups if g.name in ways}
    for v in me.vertices:
        step = sum((back[g.group] * g.weight for g in v.groups if g.group in back), np.zeros(3))
        if step.any():
            v.co = tuple(np.array(v.co) - step)
    me.normals_split_custom_set(light)


def build_skinned(folder: Path, name: str, pieces: list[dict], bones: dict, root, map_size: dict, cage_of, sharp, more: dict, along: dict | None = None,
                  lighter: dict | None = None, halves: tuple = (), bare: dict | None = None, tuck: dict | None = None) -> dict:
    """Bakes the parts and joins them into one skinned mesh for each value of their "mesh", all on one skeleton that rests unrotated around root.
    map_size = {mesh: pixels}. along = {bone: from its joint to its far end}, for whoever aims it. lighter = {"Mid": .4}: the same body with that
    share of its triangles for further away, in <name>_<mesh>Mid.fbx.
    halves = names of meshes that are pieces of one skin: the light runs on over the cut, and it stays closed further away.
    tuck = {bone: way}: parts are drawn with this bone already gone that way; every finished mesh is moved back by it, so it rests hidden and keeps the light it has out there.
    bare = {mesh: (Mesh, weights)} that need no bake; its sheet is drawn elsewhere. Writes <name>_<mesh>.fbx, <name>.json (with `more` in it), <name>.blend and the texture sheets."""
    import bpy

    for p in pieces:  # before the long bake
        count, total = sum(w > .004 for w in p["weights"].values()), sum(p["weights"].values())
        assert count.max() <= 4 and count.min() >= 1 and abs(total - 1).max() < 1e-6, (p["name"], count.max(), total.min(), total.max())
        assert set(p["weights"]) <= set(bones), (p["name"], set(p["weights"]) - set(bones))
    folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.engine = "CYCLES"
    bpy.context.scene.cycles.samples = 4
    order, meshes = list(bones), list(dict.fromkeys(p["mesh"] for p in pieces))
    pieces.sort(key=lambda p: p["share"] is not None)
    sheets = {}
    for mesh in meshes:
        own = [p for p in pieces if p["mesh"] == mesh and p["share"] is None]
        lows, highs = [], []
        far = max(np.ptp(np.array(p["low"].v), axis=0).max() for p in own)
        for i, p in enumerate(own):  # apart, so no ray meets a neighbour
            shift = np.array((i % 8, i // 8, 0)) * max(45.0, 1.4 * far)
            (low, corners), (high, _) = (_apart(bpy, m, max(30.0, 1.4 * far)) if m.patch else (m, None) for m in (p["bake_low"], p["high"]))
            lows.append(make_object(bpy, p["name"], low, shift)), highs.append(make_object(bpy, p["name"] + "_fine", high, shift, uv=False))
            if corners:
                lows[-1].data.normals_split_custom_set(corners)
        sheets |= bake(bpy, lows, highs, folder, f"{name}_{mesh}", map_size[mesh], cage_of, sharp)
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob)

    turn = roblox_axes
    listing, home, finished, carried = {}, {}, [], {}
    bare = {m: {"name": m, "mesh": m, "low": low, "share": None, "weights": w} for m, (low, w) in (bare or {}).items()}
    for mesh in [*meshes, *bare]:
        stem = f"{name}_{mesh}"
        mat = bpy.data.materials.new(stem) if mesh in bare else _material(bpy, folder, stem)
        objects = []
        for p in [p for p in pieces if p["mesh"] == mesh] or [bare[mesh]]:
            ob = make_object(bpy, p["name"], p["low"], -root)
            if mesh not in bare:
                sheet = sheets[p["share"] or p["name"]]
                assert len(sheet) == 2 * len(ob.data.loops), (p["name"], "is not cut like", p["share"])
                ob.data.uv_layers[0].data.foreach_set("uv", sheet)
            ob.data.set_sharp_from_angle(angle=math.radians(sharp(p["name"])))
            for extra in ("tone", "rough"):
                ob.data.attributes.remove(ob.data.attributes[extra])
            ob.data.materials.append(mat)
            for bone, w in p["weights"].items():
                group = ob.vertex_groups.new(name=bone)
                for i in np.flatnonzero(w > .004):
                    group.add([int(i)], float(w[i]), "REPLACE")
                if (w > .004).any():
                    lies = carried.setdefault(bone, np.zeros(4))
                    lies += np.append((np.array(p["low"].v) * w[:, None]).sum(0), w.sum())
                    home.setdefault(bone, []).append(mesh) if mesh not in home.get(bone, []) else None
            objects.append(ob)
        bpy.ops.object.select_all(action="DESELECT")
        for ob in objects:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        ob = objects[0]
        ob.name = ob.data.name = stem
        rig, kept = _rig(bpy, f"{stem}Rig", bones, [b for b, where in home.items() if mesh in where], root)
        for bone in kept:
            home.setdefault(bone, []).append(mesh) if mesh not in home.get(bone, []) else None
        ob.parent = rig
        ob.modifiers.new("Skin", "ARMATURE").object = rig
        v = np.array([w.co for w in ob.data.vertices])
        lo, hi = v.min(0), v.max(0)
        listing[mesh] = {"mesh": stem, "size": [round(float((hi - lo)[i]), 4) for i in (0, 2, 1)], "centre": turn((lo + hi) / 2), "triangles": sum(len(f.vertices) - 2 for f in ob.data.polygons), "bones": len(kept), "detail": "Near"}
        finished.append((stem, ob, rig))
        for far, share in ({} if mesh in halves else lighter or {}).items():
            thin = _thinned(bpy, ob, f"{stem}{far}", share)
            listing[mesh + far] = listing[mesh] | {"mesh": f"{stem}{far}", "triangles": len(thin.data.polygons), "detail": far}
            finished.append((f"{stem}{far}", thin, rig))
    if halves:
        cut = [ob for stem, ob, _ in finished if stem in [f"{name}_{m}" for m in halves]]
        finished = [f for f in finished if f[1] not in cut]
        for far, share in {"": 1, **(lighter or {})}.items():
            for mesh, thin in zip(halves, _as_one(bpy, cut, [f"{name}_{m}{far}" for m in halves], share)):
                listing[mesh + far] = listing[mesh] | {"mesh": f"{name}_{mesh}{far}", "triangles": sum(len(f.vertices) - 2 for f in thin.data.polygons), "detail": far or "Near"}
                finished.append((f"{name}_{mesh}{far}", thin, thin.parent))
        for ob in cut:
            bpy.data.objects.remove(ob)
    if tuck:
        for stem, ob, _ in finished:
            _tuck(ob, tuck)
            v = np.array([w.co for w in ob.data.vertices])
            lo, hi = v.min(0), v.max(0)
            listing[stem.removeprefix(f"{name}_")] |= {"size": [round(float((hi - lo)[i]), 4) for i in (0, 2, 1)], "centre": turn((lo + hi) / 2)}
        for bone, way in tuck.items():
            if bone in carried:
                carried[bone][:3] -= way * carried[bone][3]
    data = {"about": "Studs, Roblox axes, measured from the HumanoidRootPart of the sleeper it sits on (forward = -Z, unrotated at rest). pivot = joint, centre = middle of the skin a bone carries. Every bone rests unrotated; `in` = the meshes that have it: "
                     "a bone that is in more than one gets the same Transform in each.",
            **more, "triangles": sum(listing[m]["triangles"] for m in [*meshes, *bare]), "meshes": listing,
            "parts": {bone: {"parent": bones[bone][1], "pivot": turn(bones[bone][0] - root),
                             "centre": turn((carried[bone][:3] / carried[bone][3] if bone in carried else bones[bone][0]) - root), "in": [f"{name}_{m}" for m in dict.fromkeys(home[bone])],
                             **({"along": turn(along[bone])} if along and bone in along else {})} for bone in order if bone in home}}
    (folder / f"{name}.json").write_text(json.dumps(data, indent=1))
    for stem, ob, rig in finished:
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True), rig.select_set(True)
        bpy.ops.export_scene.fbx(filepath=str(folder / f"{stem}.fbx"), use_selection=True, object_types={"MESH", "ARMATURE"}, mesh_smooth_type="FACE", bake_space_transform=True,
                                 add_leaf_bones=False, path_mode="COPY", embed_textures=True, global_scale=STUDIO_SCALE)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder / f"{name}.blend"))
    return data
