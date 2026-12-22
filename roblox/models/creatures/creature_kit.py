"""Shared tools for building creatures: skins, plates and limbs as light meshes, and the bake of the fine ones onto them.

Purpose: one place for what every creature of this kin is made of, so they look related. Used by field_keeper.py and stooper.py.
Dependencies: numpy, Pillow, bpy (only in make_object, paint_material and bake), ../items/game_light.py.
Public API: Mesh, slab, tube, Limb, crooked, fan_plate, roll_point, smooth_path, rgb, mix, clouds, shell_paint, pearl_paint, make_object, bake.
"""
from __future__ import annotations

import math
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
    return rgb(pair[0]) + (rgb(pair[1]) - rgb(pair[0])) * np.clip(g, 0, 1)


def clouds(p, scale: float, seed: int = 0) -> float:
    """Soft mottling, about -1 to 1."""
    rs = np.random.RandomState(seed)
    ways = rs.normal(size=(6, 3)) * scale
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


def tube(m: Mesh, point, radius, axis, s0, s1, rows, segs, length, girth, dome0=True, dome1=True, at=0.0, flip=False):
    """A limb piece from s0 to s1 with rounded ends that sit inside its neighbours, so a bent joint shows no gap."""
    stops = [(s, 1.0, 0.0) for s in np.linspace(s0, s1, rows)]
    if dome0:
        stops.insert(0, (s0, .72, -.45))
    if dome1:
        stops.append((s1, .72, .45))

    def at_(i, j):
        s, k, push = stops[i]
        p, c, r = point(s, j / segs)
        mid = axis(s)
        return mid[0] + (np.asarray(p) - mid[0]) * k + mid[1] * push * radius(s), c, r

    g = m.grid(len(stops), segs, at_, (at, 0, at + length, girth), closed=True, flip=flip)
    for i, push in ((0, -.7 if dome0 else 0), (len(stops) - 1, .7 if dome1 else 0)):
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
        near = np.exp(-((run[:, None] - run[None]) / (self.q[:, 3:] * 1.1)) ** 2 / 2)
        near *= np.minimum(run, run[-1] - run)[:, None] >= np.abs(run[:, None] - run[None]) - 1e-9  # even on both sides, so the ends stay put
        self.q[:, :3] = near @ self.q[:, :3] / near.sum(1)[:, None]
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
    from PIL import Image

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
    for channel, kind in (("Color", "EMIT"), ("Roughness", "EMIT"), ("Normal", "NORMAL")):
        wire[channel]()
        image.colorspace_settings.name = "sRGB" if channel == "Color" else "Non-Color"
        for fine_one, light_one, cage in joined:
            bpy.ops.object.select_all(action="DESELECT")
            fine_one.select_set(True), light_one.select_set(True)
            bpy.context.view_layer.objects.active = light_one
            bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=cage, max_ray_distance=cage * 2.6, margin=10, use_clear=cage == joined[0][2])
        px = np.empty(image.size[0] * image.size[1] * 4, np.float32)
        image.pixels.foreach_get(px)
        px = (np.clip(px.reshape(image.size[1], image.size[0], 4)[::-1, :, :3], 0, 1) * 255 + .5).astype(np.uint8)
        small = Image.fromarray(px).resize((map_size, map_size), Image.LANCZOS)
        if channel == "Color":
            small.save(folder / f"{stem}_ColorStudio.png")
            small = Image.fromarray(lift(np.asarray(small), np.zeros((map_size, map_size), np.uint8), .55))
        small.convert("L" if channel == "Roughness" else "RGB").save(folder / f"{stem}_{channel}.png")
    return sheet
