#!/usr/bin/env python3
"""Before/after pictures of the grass at game scale: today's bands against bands + carpet (GrassCarpet).

    python3 roblox/tools/grass/carpet_preview.py <out_dir> [view ...]

Places every blade of a High-quality field round the player with the same bands, counts, sizes and
colours as GrassSystem.lua / GrassCarpet.lua (mirror them when tuning), on faceted ground like the map's
(90-stud facets, one colour each), and draws it with the pip Blender (Cycles used only as a rasteriser:
all light is worked out here, sun + sky on the mesh normals, the way Roblox lights a part without shadow).
Prints how many parts and triangles each version draws. It shows look and counts, not frame rate.
"""
import math
import os
import random
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_grass_v3 as V3  # noqa: E402
import preview as P  # noqa: E402

SUN = np.array([0.5, 0.62, -0.35])
SUN = SUN / np.linalg.norm(SUN)
AMB, DIF = 0.55, 0.62
SKY = P.rgb(196, 212, 222)

OLD = dict(R=144, lod=[(0.34, 1, 1, 0), (0.5, .7, .92, .12), (0.66, .42, .8, .3), (0.82, .22, .66, .5), (9, .1, .52, .72)])
NEW = dict(R=88, lod=[(0.42, 1, 1, 0), (0.62, .55, .94, .08), (0.8, .28, .86, .18), (9, .1, .76, .3)])
CARPET = dict(Far=200, near=5.34, far=8.0, over=1.16, H=(1.05, 1.4))
# band: up to (studs; fractions of R / Far worked out below), share of the height that shows, tint to ground
FACET = 90
EYE_FOV = 70


def n2(x, z, s):
    return P.vnoise(x, z, s)


# ---- world: rolling faceted ground ----------------------------------------------------------------
def raw_h(x, z):
    return 26 * n2(x / 260, z / 260, 3.1) + 10 * n2(x / 120, z / 120, 8.2)


def corner(i, j):
    x = i * FACET + 26 * n2(i * 1.7, j * 1.3, 5) * 2
    z = j * FACET + 26 * n2(i * 1.1, j * 1.9, 6) * 2
    return x, z


_H = {}


def cor(i, j):
    if (i, j) not in _H:
        x, z = corner(i, j)
        _H[(i, j)] = (x, raw_h(x, z), z)
    return _H[(i, j)]


class World:
    def __init__(self, sets, seam=None, path=True):
        self.sets, self.seam, self.path = sets, seam, path
        self.tris = {}
        self.list = []
        for i in range(-5, 5):
            for j in range(-5, 5):
                a, b, c, d = cor(i, j), cor(i + 1, j), cor(i, j + 1), cor(i + 1, j + 1)
                for k, t in enumerate(((a, c, b), (b, c, d))):
                    t = np.array(t)
                    n = np.cross(t[1] - t[0], t[2] - t[0])
                    n = n / np.linalg.norm(n)
                    m = t.mean(0)
                    self.list.append((t, n, self.facet_colour(m[0], m[2], i * 31 + j * 17 + k)))
        self.T = np.array([t for t, _, _ in self.list])
        self.N = np.array([n for _, n, _ in self.list])
        self.C = np.array([c for _, _, c in self.list])

    def weights(self, x, z):
        if len(self.sets) == 1:
            return {self.sets[0]: 1.0}
        t = P.ssf(-45, 45, x * 0.8 + z * 0.35 + 40 * n2(x / 50, z / 50, 21))
        return {self.sets[0]: 1 - t, self.sets[1]: t}

    def field(self, x, z):
        return sum(P.SET_GROUND[n] * w for n, w in self.weights(x, z).items())

    def facet_colour(self, x, z, k):
        c = self.field(x, z)
        r = random.Random(k)
        return c * (0.95 + 0.1 * r.random())

    def on_path(self, x, z):
        return self.path and abs(z - 16 - 9 * math.sin(x / 34) - x * 0.28) < 3.4

    def at(self, x, z):
        T = self.T
        a, b, c = T[:, 0], T[:, 1], T[:, 2]
        d = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2])
        u = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / d
        v = ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / d
        ok = np.nonzero((u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6))[0]
        if not len(ok):
            return None
        i = ok[0]
        return u[i] * a[i, 1] + v[i] * b[i, 1] + (1 - u[i] - v[i]) * c[i, 1], self.N[i], self.C[i]


# ---- meshes -----------------------------------------------------------------------------------------
KIND = {"Grass": ["sprig1", "sprig2", "sprig3"], "Tall": ["tall1", "tall2"], "Clover": ["clover1", "clover2"], "Reed": ["reed1", "reed2"],
        "Tuft": ["tuft1", "tuft2"], "Fern": ["fern1", "fern2"], "Cushion": ["cushion1", "cushion2"]}
MESH = {n: (np.array(v), np.array(nn), np.array(f)[::2] if n.startswith("carpet") else np.array(f)) for n, v, nn, f in V3.build()}


def one_side(faces):
    seen, out = set(), []
    for f in faces:
        k = tuple(sorted(f))
        if k not in seen:
            seen.add(k)
            out.append(f)
    return np.array(out)


MESH = {n: (v, nn, one_side(f)) for n, (v, nn, f) in MESH.items()}


class Field:
    def __init__(self):
        self.v, self.c, self.parts, self.tris = [], [], 0, 0

    def add(self, name, pos, size, yaw, up, col, soft, eye):
        v, n, f = MESH[name]
        self.parts += 1
        self.tris += len(f) * 2
        p = np.empty_like(v)
        p[:, 0], p[:, 1], p[:, 2] = v[:, 0] * size[0], (v[:, 1] + 0.5) * size[1], v[:, 2] * size[0]
        cs, sn = math.cos(yaw), math.sin(yaw)

        def turn(q):
            x, z = q[:, 0] * cs - q[:, 2] * sn, q[:, 0] * sn + q[:, 2] * cs
            q = np.stack([x, q[:, 1], z], 1)
            if up[1] < 0.99999:  # tilt the up axis onto the ground's normal
                ax = np.array([up[2], 0, -up[0]])
                s = np.linalg.norm(ax)
                ax = ax / s
                q = q * up[1] + np.cross(ax, q) * s + np.outer(q @ ax, ax) * (1 - up[1])
            return q
        w = turn(p) + pos
        tri = w[f]
        if soft:
            nn = turn(n)[f]
        else:
            fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            fn = fn / (np.linalg.norm(fn, axis=1, keepdims=True) + 1e-9)
            flip = np.einsum("ij,ij->i", fn, eye - tri.mean(1)) < 0
            fn[flip] *= -1
            nn = np.repeat(fn[:, None], 3, 1)
        lit = AMB * (0.8 + 0.2 * nn[..., 1]) + DIF * np.clip(nn @ SUN, 0, None)
        self.v.append(tri.reshape(-1, 3))
        self.c.append((col[None, None] * lit[..., None]).reshape(-1, 3))


    def box(self, c, size, col, count=False):
        self.parts += count
        self.tris += 12 * count
        c, h = np.array(c, float), np.array(size) / 2
        for a in range(3):
            for s in (-1, 1):
                n = np.zeros(3)
                n[a] = s
                b, d = (a + 1) % 3, (a + 2) % 3
                q = []
                for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = c.copy()
                    p[a] += s * h[a]
                    p[b] += u * h[b]
                    p[d] += v * h[d]
                    q.append(p)
                self.v.append(np.array([q[0], q[1], q[2], q[0], q[2], q[3]]))
                lit = AMB * (0.8 + 0.2 * n[1]) + DIF * max(0, n @ SUN)
                self.c.append(np.repeat((np.array(col) * lit)[None], 6, 0))

    def figure(self, x, y, z):
        """A 5.5 stud blocky character, for scale."""
        skin, coat, legs = P.rgb(196, 160, 128), P.rgb(150, 138, 116), P.rgb(58, 46, 40)
        for dx in (-0.5, 0.5):
            self.box((x + dx, y + 1, z), (0.95, 2, 1), legs)
            self.box((x + dx * 3, y + 3, z), (0.95, 2, 1), coat)
        self.box((x, y + 3, z), (2, 2, 1), coat)
        self.box((x, y + 4.6, z), (1.2, 1.2, 1.2), skin)
        self.box((x, y + 5.1, z - 0.1), (1.3, 0.5, 1.3), P.rgb(30, 26, 24))


def wobble(d, x, z):
    return d * (1 - 0.22 * max(-1, min(1, n2(x / 16 * 0.21, z / 16 * 0.21, 3.7) * 1.6)))


def sprigs(world, F, spec, here, eye, soft):
    R = spec["R"]
    n = int(R * 1.22 // 16) + 1
    for cx in range(-n, n + 1):
        for cz in range(-n, n + 1):
            mx, mz = (cx + .5) * 16, (cz + .5) * 16
            d = wobble(math.hypot(mx - here[0], mz - here[1]), mx, mz)
            if d > R:
                continue
            keep, hm, tint = next((k, h, t) for u, k, h, t in spec["lod"] if d / R <= u)
            rng = random.Random(cx * 7919 + cz * 104729)
            for _ in range(math.ceil(160 * keep)):
                x, z = cx * 16 + rng.random() * 16, cz * 16 + rng.random() * 16
                g = world.at(x, z)
                b = P.blade(rng, x, z, world.weights(x, z), g[2] if g else np.zeros(3), "Grass")
                if not g or not b or world.on_path(x, z):
                    continue
                kind, h, w, yaw, c, flower, var = b
                c = c * (1 - tint) + g[2] * tint
                name = KIND[kind][var % len(KIND[kind])]
                full = h
                F.add(name, np.array([x, g[0] - 0.15 - full * (1 - hm), z]), (w, full), yaw, (0, 1, 0), c, soft, eye)
                if flower is not None and d / R < (0.66 if not soft else 0.8):
                    F.box((x, g[0] - 0.15 + h * hm, z), (0.3, 0.3, 0.3), flower, count=True)


def patch_look(world, x, z, ground, rng):
    w = world.weights(x, z)
    density, hmul, tint, tk, base = P.mix_props(w, "Grass", x, z)
    lush = min(1, max(0, (math.sin(x * 0.11) * math.cos(z * 0.09)) * 0.7 + 0.5))
    c = P.lerp(P.lerp(ground, base, 0.25), P.rgb(190, 200, 110), 0.11)
    if tint is not None:
        c = P.lerp(c, tint, min(0.85, tk))
    return density, hmul * (1 + 0.3 * lush), np.minimum(1, c * (0.95 + 0.06 * rng.random()))


def carpet(world, F, spec, here, eye):
    R, Far = spec["R"], CARPET["Far"]
    n = int(Far * 1.1 // 16) + 1

    def place(x, z, s, rng, far, show, tint, depth):
        g = world.at(x, z)
        if not g:
            return
        o = s * 0.42
        pts = [(x + a * o, z + b * o) for a in (-1, 1) for b in (-1, 1)]
        gs = [world.at(*p) for p in pts]
        bare = world.on_path(x, z) or any(q is None or world.on_path(*p) for p, q in zip(pts, gs))
        hs = None if any(q is None for q in gs) else [q[0] for q in gs]
        if bare or abs(g[0] - sum(hs) / 4) > 0.6:
            if depth < (2 if far else 1):
                for a in (-1, 1):
                    for b in (-1, 1):
                        place(x + a * s / 4, z + b * s / 4, s / 2, rng, far, show, tint, depth + 1)
            return
        avg = sum(hs) / 4
        gx, gz = (hs[2] + hs[3] - hs[0] - hs[1]) / (4 * o), (hs[1] + hs[3] - hs[0] - hs[2]) / (4 * o)
        up = np.array([-gx, 1, -gz])
        up = up / np.linalg.norm(up)
        density, hmul, c = patch_look(world, x, z, g[2], rng)
        if rng.random() > density * 1.15:
            return
        h = (CARPET["H"][0] + (CARPET["H"][1] - CARPET["H"][0]) * rng.random()) * hmul
        c = c * (1 - tint) + g[2] * tint
        name = ("carpetfar" if far else "carpet") + str(rng.randrange(2) + 1)
        F.add(name, np.array([x, min(g[0], avg), z]) - up * 0.08, (s * CARPET["over"], h * show), rng.random() * math.tau, up, c, True, eye)

    for cx in range(-n, n + 1):
        for cz in range(-n, n + 1):
            mx, mz = (cx + .5) * 16, (cz + .5) * 16
            d = wobble(math.hypot(mx - here[0], mz - here[1]), mx, mz)
            if d > Far:
                continue
            far = d > R * 1.02
            show, tint = (0.62, 0) if d < R * .42 else (0.76, .04) if d < R * .62 else (0.88, .08) if d < R * .8 else (1, .12) if d < Far * .7 \
                else (0.75, .35) if d < Far * .86 else (0.45, .65)
            k = 2 if far else 3
            rng = random.Random(cx * 15485863 + cz * 32452843 + far)
            for i in range(k):
                for j in range(k):
                    s = 16 / k
                    place(cx * 16 + (i + .5) * s + rng.uniform(-.1, .1) * s, cz * 16 + (j + .5) * s + rng.uniform(-.1, .1) * s, s, rng, far, show, tint, 0)


# ---- drawing ----------------------------------------------------------------------------------------
def lin(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def draw(world, F, eye, look, path, size=(1600, 800)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising, sc.cycles.max_bounces = 24, False, 0
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.image_settings.file_format = "PNG"
    # ground, cut finer so the path shows
    gv, gc = [], []
    path_c = P.rgb(134, 112, 84)
    for t, n, c in zip(world.T, world.N, world.C):
        lit = AMB * (0.8 + 0.2 * n[1]) + DIF * max(0, n @ SUN)
        near = np.linalg.norm(t.mean(0)[[0, 2]] - np.array([eye[0], eye[2]])) < 260
        k = 64 if near and world.path else 1
        if k == 1:
            gv.append(t)
            gc += [c * lit] * 3
            continue
        i, j = np.meshgrid(np.arange(k), np.arange(k), indexing="ij")
        for up_ in (0, 1):
            m = (i + j < k) if not up_ else (i + j < k - 1)
            a, b = i[m], j[m]
            q = [(a, b), (a + 1, b), (a, b + 1)] if not up_ else [(a + 1, b), (a + 1, b + 1), (a, b + 1)]
            tri = np.stack([t[0] + (t[1] - t[0]) * (u / k)[:, None] + (t[2] - t[0]) * (v / k)[:, None] for u, v in q], 1)
            mid = tri.mean(1)
            on = np.array([world.on_path(p[0], p[2]) for p in mid])
            gv.append(tri.reshape(-1, 3))
            gc += list(np.repeat(np.where(on[:, None], path_c, c) * lit, 3, 0))
    v = np.concatenate([np.concatenate(gv)] + F.v)
    c = np.concatenate([np.array(gc)] + F.c)
    dist = np.linalg.norm(v - eye, axis=1)
    fog = np.clip((dist - 60) / 520, 0, 0.6)[:, None]
    c = lin(c * (1 - fog) + SKY * fog)
    me = bpy.data.meshes.new("all")
    nt = len(v) // 3
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).astype(np.float32).ravel())
    me.loops.add(len(v))
    me.loops.foreach_set("vertex_index", np.arange(len(v), dtype=np.int32))
    me.polygons.add(nt)
    me.polygons.foreach_set("loop_start", np.arange(0, len(v), 3, dtype=np.int32))
    me.update(calc_edges=True)
    at = me.color_attributes.new("lit", "FLOAT_COLOR", "POINT")
    at.data.foreach_set("color", np.concatenate([c, np.ones((len(c), 1))], 1).astype(np.float32).ravel())
    ob = bpy.data.objects.new("all", me)
    sc.collection.objects.link(ob)
    m = bpy.data.materials.new("lit")
    m.use_nodes = True
    nt_ = m.node_tree
    nt_.nodes.clear()
    a, e, o = (nt_.nodes.new(t) for t in ("ShaderNodeAttribute", "ShaderNodeEmission", "ShaderNodeOutputMaterial"))
    a.attribute_name = "lit"
    nt_.links.new(a.outputs["Color"], e.inputs["Color"])
    nt_.links.new(e.outputs[0], o.inputs[0])
    me.materials.append(m)
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (*lin(SKY), 1)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = math.radians(EYE_FOV * 0.8)
    cam.data.clip_end = 2000
    cam.location = (eye[0], -eye[2], eye[1])
    dx, dy, dz = look[0] - eye[0], -(look[2] - eye[2]), look[1] - eye[1]
    cam.rotation_euler = (math.atan2(math.hypot(dx, dy), -dz), 0, math.atan2(dy, dx) - math.pi / 2)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


VIEWS = {  # sets, player spot, camera height above ground, distance behind, look-down
    "meadow": (["Meadow"], (0, 0), 7, 13, 0.26),
    "border": (["Lush", "Causse"], (0, 0), 9, 14, 0.28),
    "hill": (["Meadow"], (10, -30), 26, 30, 0.36),
    "heath": (["Heath"], (0, 0), 7, 13, 0.26),
}


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name in sys.argv[2:] or VIEWS:
        sets, here, up, back, down = VIEWS[name]
        world = World(sets)
        ey = world.at(here[0] - back * .3, here[1] - back)[0] + up
        eye = np.array([here[0] - back * .3, ey, here[1] - back])
        look = eye + np.array([0.3, -down, 1.0]) * 50
        for tag in ("before", "after"):
            F = Field()
            if tag == "before":
                sprigs(world, F, OLD, here, eye, False)
            else:
                sprigs(world, F, NEW, here, eye, True)
                carpet(world, F, NEW, here, eye)
            F.figure(here[0], world.at(*here)[0], here[1])
            print("%s %s: %d parts, %d triangles" % (name, tag, F.parts, F.tris), flush=True)
            draw(world, F, eye, look, os.path.join(out, "%s-%s.png" % (name, tag)))


if __name__ == "__main__":
    main()
