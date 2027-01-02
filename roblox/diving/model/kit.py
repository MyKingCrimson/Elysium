"""Shapes for the dive sites, made of triangles in studs: x right, y up, z back, as in the game.
A Mesh is a soup: per corner a place P, a normal N, a picture place U and a colour C (colour x picture, as Roblox does it).
Public: box, tube, lathe, rock, plank, ribbon, fan, tuft, slab, load, Mesh.{move, clip, bend}, shade (corners in shadow, silt on top), save (glb)."""
import json, math, struct
import numpy as np

rng = np.random.default_rng(7)


def rot(yaw=0.0, pitch=0.0, roll=0.0):
    """Degrees: turn about y, then nose down about x, then lean about z."""
    a, b, c = np.radians([yaw, pitch, roll])
    Y = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    X = np.array([[1, 0, 0], [0, math.cos(b), -math.sin(b)], [0, math.sin(b), math.cos(b)]])
    Z = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return Y @ X @ Z


def _hash(i):
    i = i.astype(np.int64)
    h = (i[..., 0] * 374761393 + i[..., 1] * 668265263 + i[..., 2] * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535


def noise(P, size=1.0, octaves=3):
    """Smooth noise, -1 to 1."""
    P = np.asarray(P, float) / size
    out, amp, total = 0.0, 1.0, 0.0
    for _ in range(octaves):
        i = np.floor(P); f = P - i; f = f * f * (3 - 2 * f)
        s = 0.0
        for c in range(8):
            o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1])
            s = s + _hash(i + o) * np.prod(np.where(o, f, 1 - f), axis=-1)
        out = out + (s * 2 - 1) * amp; total += amp; amp *= 0.5; P = P * 2.03 + 17.1
    return out / total


class Mesh:
    def __init__(self, P, N=None, U=None, C=None, mat="stone", smooth=False):
        self.P = np.asarray(P, float).reshape(-1, 3)
        self.mat = mat
        if N is None:
            T = self.P.reshape(-1, 3, 3)
            f = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
            N = np.repeat(f, 3, 0)
            if smooth:
                _, inv = np.unique(np.round(self.P, 3), axis=0, return_inverse=True); inv = inv.ravel()
                s = np.zeros((inv.max() + 1, 3)); np.add.at(s, inv, N); N = s[inv]
            N = N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)
        self.N = np.asarray(N, float).reshape(-1, 3)
        self.U = self.box_uv(8.0) if U is None else np.asarray(U, float).reshape(-1, 2)
        self.C = np.ones((len(self.P), 3)) if C is None else np.broadcast_to(np.asarray(C, float), (len(self.P), 3)).copy()

    def box_uv(self, size):
        n = np.abs(np.cross(self.P[1::3] - self.P[0::3], self.P[2::3] - self.P[0::3])); a = np.repeat(n.argmax(1), 3)
        x, y, z = self.P.T / size
        return np.c_[np.where(a == 0, z, x), np.where(a == 1, z, -y)]

    def move(self, at=(0, 0, 0), R=None, scale=1.0):
        P, N = self.P * scale, self.N / scale
        if R is not None:
            P, N = P @ R.T, N @ R.T
        N = N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)
        return Mesh(P + np.asarray(at, float), N, self.U, self.C, self.mat)

    def tint(self, c):
        return Mesh(self.P, self.N, self.U, self.C * np.asarray(c, float), self.mat)

    def bend(self, f):
        """Moves every corner by f(P) -> P and finds the normals anew."""
        return Mesh(f(self.P), None, self.U, self.C, self.mat, smooth=True)

    def clip(self, v):
        """Keeps what has v > 0; v is one number per corner. Triangles on the line are cut."""
        A = np.c_[self.P, self.N, self.U, self.C].reshape(-1, 3, 11); v = np.asarray(v, float).reshape(-1, 3)
        k = (v > 0).sum(1); out = [A[k == 3].reshape(-1, 11)]
        cut = lambda a, b, x, y: a + (b - a) * (x / (x - y))[:, None]
        for n in (1, 2):
            m = k == n; a, w = A[m], v[m]
            if not len(a):
                continue
            lone = (w > 0).argmax(1) if n == 1 else (w <= 0).argmax(1)
            r = np.arange(len(a)); p, q, s = a[r, lone], a[r, (lone + 1) % 3], a[r, (lone + 2) % 3]
            x, y, z = w[r, lone], w[r, (lone + 1) % 3], w[r, (lone + 2) % 3]
            pq, ps = cut(p, q, x, y), cut(p, s, x, z)
            out += [np.stack([p, pq, ps], 1).reshape(-1, 11)] if n == 1 else [np.stack([pq, q, s], 1).reshape(-1, 11), np.stack([pq, s, ps], 1).reshape(-1, 11)]
        B = np.concatenate(out); return Mesh(B[:, :3], B[:, 3:6], B[:, 6:8], B[:, 8:], self.mat)

    @property
    def tris(self):
        return len(self.P) // 3


def join(parts):
    """One Mesh per material."""
    by = {}
    for m in parts:
        by.setdefault(m.mat, []).append(m)
    return [Mesh(*(np.concatenate([getattr(m, k) for m in L]) for k in "PNUC"), mat) for mat, L in by.items()]


def quads(P, nu, nv, U=None, mat="stone", smooth=True, C=None):
    """A grid of (nu+1) x (nv+1) points as triangles."""
    i = np.arange(nu)[:, None] * (nv + 1) + np.arange(nv)[None]; a = i.ravel(); b, c, d = a + 1, a + nv + 1, a + nv + 2
    F = np.stack([a, c, b, b, c, d], 1).reshape(-1)
    P = np.asarray(P).reshape(-1, 3)
    return Mesh(P[F], None, None if U is None else np.asarray(U).reshape(-1, 2)[F], None if C is None else np.asarray(C).reshape(-1, 3)[F], mat, smooth)


def outward(m, up=False):
    """Turns a skin whose normals look inward (or, for a sheet, down): shade() sends its rays along them."""
    T = m.P.reshape(-1, 3, 3) - m.P.mean(0); n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    if (n[:, 1].sum() if up else (T[:, 0] * n).sum()) >= 0: return m
    i = np.arange(len(m.P)).reshape(-1, 3)[:, ::-1].ravel(); return Mesh(m.P[i], -m.N[i], m.U[i], m.C[i], m.mat)


def box(sx, sy, sz, mat="stone", wear=0.0, C=None):
    """A block whose corners are worn by `wear` studs."""
    c = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)]) * [sx, sy, sz]
    c = c + rng.uniform(-wear, wear, c.shape)
    F = [0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 4, 5, 0, 5, 1, 2, 3, 7, 2, 7, 6, 0, 2, 6, 0, 6, 4, 1, 5, 7, 1, 7, 3]
    return Mesh(c[F], None, None, C, mat)


def tube(points, r0, r1=None, sides=7, mat="wood_hull", C=None, cap=True):
    p = np.asarray(points, float); r1 = r0 if r1 is None else r1; n = len(p)
    t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1)[:, None] + 1e-9
    u = np.cross(t[0], [0.31, 0.2, 0.93]); u /= np.linalg.norm(u); R = []; L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; W = []
    for i in range(n):
        u = u - t[i] * (u @ t[i]); u /= np.linalg.norm(u); w = np.cross(t[i], u); r = r0 + (r1 - r0) * i / (n - 1)
        a = np.arange(sides + 1) / sides * 2 * np.pi
        R.append(p[i] + r * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w)); W.append(np.c_[a / 6.283 * max(1, round(r0 * 2)) / 2, np.full(sides + 1, L[i] / 8)])
    m = quads(np.array(R), n - 1, sides, np.array(W), mat, True, None)
    c = m.P - p[np.abs(m.P[:, None] - p[None]).sum(2).argmin(1)] if n * len(m.P) < 4e5 else m.N
    if (c * m.N).sum() < 0: k = np.arange(len(m.P)).reshape(-1, 3)[:, ::-1].ravel(); m = Mesh(m.P[k], -m.N[k], m.U[k], None, mat)
    out = [m]
    if cap:
        for i, s in ((0, 1), (n - 1, -1)):
            k = R[i][:-1][::s]; T = np.stack([np.repeat(p[i][None], sides, 0), k, np.roll(k, -1, 0)], 1); out.append(Mesh(T.reshape(-1, 3), mat=mat))
    j = join(out)[0]
    return j.tint(C) if C is not None else j


def lathe(profile, sides=12, mat="clay", C=None, dent=0.0):
    """Turns [(radius, y), ...] about y."""
    q = np.asarray(profile, float); a = np.arange(sides + 1) / sides * 2 * np.pi
    P = np.stack([q[:, :1] * np.cos(a), np.repeat(q[:, 1:], sides + 1, 1), -q[:, :1] * np.sin(a)], 2)
    if dent:
        P[..., [0, 2]] *= (1 + dent * noise(np.stack([np.cos(a), np.sin(a), a * 0], 1)[None] + q[:, None, 1:] * .7, .8, 2))[..., None]; P[:, -1] = P[:, 0]
    U = np.stack([np.repeat((a / 6.283 * 2)[None], len(q), 0), np.repeat(q[:, 1:] / 4, sides + 1, 1)], 2)
    m = outward(quads(P, len(q) - 1, sides, U, mat)); return m.tint(C) if C is not None else m


def _ico(n):
    t = (1 + 5 ** .5) / 2
    V = np.array([[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]], float)
    F = np.array([0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])
    T = V[F].reshape(-1, 3, 3)
    for _ in range(n):
        a, b, c = T[:, 0], T[:, 1], T[:, 2]; ab, bc, ca = (a + b) / 2, (b + c) / 2, (c + a) / 2
        T = np.concatenate([np.stack(x, 1) for x in ((a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca))])
    P = T.reshape(-1, 3); return P / np.linalg.norm(P, axis=1)[:, None]


def rock(size, detail=2, rough=.35, mat="stone", C=None, seed=0, flat=0.0, ledges=0.0):
    """A stone or a head of coral, `size` = its three radii."""
    P = _ico(detail); s = np.asarray(size, float) * np.ones(3)
    k = 1 + rough * noise(P + seed * 13.7, .9, 3)[:, None] + rough * .25 * np.abs(noise(P + seed * 3.1, .3, 1))[:, None]
    if ledges:
        k = k * (1 + ledges * np.sign(np.sin(P[:, 1:2] * 8 + 3 * noise(P + seed, 1.3, 1)[:, None])))
    P = P * k
    if flat:
        P[:, 1] = np.maximum(P[:, 1], -flat)
    m = Mesh(P * s, None, None, None, mat, smooth=True); return m.tint(C) if C is not None else m


def ribbon(points, width, mat="weed", C=None, tip=.2, up=(0, 0, 1), U=(0, 1)):
    """A flat leaf or strap along points."""
    p = np.asarray(points, float); n = len(p); t = np.gradient(p, axis=0); s = np.cross(t, up); s /= np.linalg.norm(s, axis=1)[:, None] + 1e-9
    k = np.linspace(0, 1, n); w = width / 2 * (1 - (1 - tip) * k ** 2.5)[:, None]
    m = quads(np.stack([p - s * w, p + s * w], 1), n - 1, 1, np.stack([np.stack([np.full(n, U[0]), k * n / 3], 1), np.stack([np.full(n, U[1]), k * n / 3], 1)], 1), mat)
    return m.tint(C) if C is not None else m


def tuft(n, h, spread=.8, width=.35, C=(1, 1, 1), lean=(0, 0), seed=0, seg=4, mat="weed"):
    """Sea grass or strap weed: n leaves from one foot."""
    g = np.random.default_rng(seed); out = []
    for _ in range(n):
        a = g.uniform(0, 6.283); r = g.uniform(0, spread); H = h * g.uniform(.6, 1.1); b = g.uniform(.1, .5) * H; k = np.linspace(0, 1, seg + 1)
        w = np.sin(k * g.uniform(2, 4) + g.uniform(0, 6)) * .07 * H * k
        p = np.c_[r * math.cos(a) + b * k ** 2 * math.cos(a) + lean[0] * H * k ** 1.6 + w, H * k, r * math.sin(a) + b * k ** 2 * math.sin(a) + lean[1] * H * k ** 1.6 + w]
        q = a + g.uniform(-.7, .7); m = ribbon(p, width * g.uniform(.7, 1.3), mat, None, .15, (math.cos(q), 0, math.sin(q)))
        m.C = np.asarray(C, float) * g.uniform(.75, 1.15) * (.45 + .65 * np.clip(m.P[:, 1:2] / h, 0, 1)); out.append(m)
    return join(out)[0]


def fan(size, C=(1, 1, 1), seed=0, depth=5, mat="coral", wide=.62):
    """A sea fan or stag coral: branches in nearly one plane."""
    g = np.random.default_rng(seed); out = []

    def grow(p, d, L, r, k):
        e = p + d * L + [0, 0, g.normal(0, .04) * L]; mid = (p + e) / 2 + g.normal(0, .06, 3) * L
        out.append(tube([p, mid, e], r, r * .72, 4 if k < 3 else 3, mat, cap=False))
        if k == depth:
            return
        for s in (-1, 1) if k else (-1, 0, 1):
            a = s * wide * g.uniform(.6, 1.2) + g.normal(0, .12); c, n = math.cos(a), math.sin(a)
            grow(e, np.array([d[0] * c - d[1] * n, d[0] * n + d[1] * c, d[2] + g.normal(0, .12)]), L * g.uniform(.68, .86), r * .72, k + 1)
    grow(np.zeros(3), np.array([0, 1., 0]), size * .26, size * .035, 0)
    return join(out)[0].tint(C)


def scatter(n, box_, seed=0):
    g = np.random.default_rng(seed); (x0, x1), (z0, z1) = box_; return np.c_[g.uniform(x0, x1, n), g.uniform(z0, z1, n)], g


def load(path):
    """The meshes of a glb of ours, by name, moved by their nodes."""
    b = open(path, "rb").read(); L = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + L]); B = b[28 + L:]
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a["componentType"]]; k = {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        return np.frombuffer(B, t, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    out = {}
    for n in j["nodes"]:
        if "mesh" in n:
            for p in j["meshes"][n["mesh"]]["primitives"]:
                i = acc(p["indices"]).ravel(); at = p["attributes"]
                m = Mesh(acc(at["POSITION"])[i] + np.array(n.get("translation", (0, 0, 0))), acc(at["NORMAL"])[i], acc(at["TEXCOORD_0"])[i], None, j["materials"][p["material"]]["name"])
                out.setdefault(n["name"], []).append(m)
    return {k: v[0] if len(v) == 1 else v for k, v in out.items()}


def shade(parts, silt=(.62, .66, .56), floor=0.0, reach=9.0, rays=20, silted=.75, lift=.05):
    """Darkens corners that see little of the open water and lays silt on what faces up. Needs Blender's bpy (mathutils) for the rays."""
    import bpy  # brings mathutils
    from mathutils.bvhtree import BVHTree
    P = np.concatenate([m.P for m in parts]); solid = [m for m in parts if m.mat not in ("weed", "ice")]; S = np.concatenate([m.P for m in solid])
    tree = BVHTree.FromPolygons(S.tolist(), np.arange(len(S)).reshape(-1, 3).tolist())
    ground = lambda o, d: d[1] < -1e-3 and (floor - o[1]) / d[1] < reach
    g = np.random.default_rng(3); D = g.normal(size=(rays, 3)); D /= np.linalg.norm(D, axis=1)[:, None]; D[:, 1] = np.abs(D[:, 1]) * 1.2 - .25; D /= np.linalg.norm(D, axis=1)[:, None]
    from mathutils import Vector
    for m in parts:
        q, inv = np.unique(np.round(np.c_[m.P, m.N], 2), axis=0, return_inverse=True); inv = inv.ravel(); a = np.zeros(len(q))
        for i, v in enumerate(q):
            n = v[3:]; o = Vector(v[:3] + n * .06); hit = w = 0.0
            for d in D:
                c = d @ n
                if c < 0:
                    if m.mat in ("weed", "canvas", "canvas_mark", "rope", "ice"): d = d - 2 * c * n; c = -c
                    else: continue
                w += .3 + c; h = tree.ray_cast(o, Vector(d), reach)[3]
                if h is not None: hit += (.3 + c) * (1 - h / reach * .8)
                elif ground(o, d): hit += (.3 + c) * .4
            a[i] = 1 - hit / w if w else 1
        ao = (.16 + .84 * np.clip(a, 0, 1) ** 1.25)[inv][:, None]
        if m.mat not in ("weed", "coral", "glow", "silt", "ice"):
            k = np.clip((m.N[:, 1] - .35) * 2.2, 0, 1) * np.clip(.55 + .9 * noise(m.P, 3.5, 2), 0, 1) * silted
            m.C = m.C * (1 - k[:, None]) + np.asarray(silt) * 1.25 * k[:, None]
        m.C = np.clip(m.C * ao, 0, 1.6)
    return parts


def thin(m, share):
    """The same shape with `share` of its triangles, taken where they matter least. Blender's own collapse; colour, normals and picture come along."""
    import bpy
    P, inv = np.unique(np.round(m.P, 3), axis=0, return_inverse=True); T = inv.ravel().reshape(-1, 3)
    ok = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2]); keep = np.repeat(ok, 3); T = T[ok]
    d = bpy.data.meshes.new("thin"); d.from_pydata(P.tolist(), [], T.tolist())
    if len(d.polygons) != len(T): raise ValueError("faces lost")
    uv = d.uv_layers.new(name="uv"); uv.data.foreach_set("uv", m.U[keep].astype(np.float32).ravel())
    for name, a in (("tone", m.C), ("way", m.N)):
        d.color_attributes.new(name, "FLOAT_COLOR", "CORNER").data.foreach_set("color", np.c_[a[keep], np.ones(keep.sum())].astype(np.float32).ravel())
    o = bpy.data.objects.new("thin", d); bpy.context.scene.collection.objects.link(o); c = o.modifiers.new("d", "DECIMATE"); c.ratio = share; c.use_collapse_triangulate = True
    q = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); n = len(q.loops)
    def read(data, key, w): a = np.empty(n * w, np.float32); data.foreach_get(key, a); return a.reshape(n, w).astype(float)
    V = np.empty(len(q.vertices) * 3, np.float32); q.vertices.foreach_get("co", V); at = np.empty(n, np.int32); q.loops.foreach_get("vertex_index", at)
    assert n == len(q.polygons) * 3; N = read(q.color_attributes["way"].data, "color", 4)[:, :3]; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
    r = Mesh(V.reshape(-1, 3)[at].astype(float), N, read(q.uv_layers["uv"].data, "uv", 2), read(q.color_attributes["tone"].data, "color", 4)[:, :3], m.mat)
    o.to_mesh_clear(); bpy.data.objects.remove(o); bpy.data.meshes.remove(d); return r


def lighter(m, share, twigs=.45):
    """`thin` for one thing at a time: what is made of many small pieces (branches, beads) loses its smallest twigs and keeps the rest whole."""
    _, inv = np.unique(np.round(m.P, 3), axis=0, return_inverse=True); T = inv.ravel().reshape(-1, 3); label = np.arange(T.max() + 1)
    while True:  # pieces that hang together share a number
        low = label[T].min(1); new = label.copy()
        for k in range(3): np.minimum.at(new, T[:, k], low)
        new = new[new]
        if (new == label).all(): break
        label = new
    part = label[T[:, 0]]; names, idx = np.unique(part, return_inverse=True); idx = idx.ravel()
    if len(names) < 12: return thin(m, share) if m.tris > 40 else m
    C = m.P.reshape(-1, 3, 3); lo = np.full((len(names), 3), 1e9); hi = -lo; np.minimum.at(lo, idx, C.min(1)); np.maximum.at(hi, idx, C.max(1)); size = np.linalg.norm(hi - lo, axis=1)
    keep = np.repeat((size >= np.quantile(size, 1 - twigs))[idx], 3)
    return Mesh(m.P[keep], m.N[keep], m.U[keep], m.C[keep], m.mat)


def save(path, groups):
    """groups = {name: [Mesh, ...]}: one mesh a material, named <name>_<material>. Corners that agree are shared. Returns the triangles."""
    js = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [], "accessors": [], "bufferViews": []}; B = b""; mats = {}; count = {}
    def put(a, kind, target, mm=False):
        nonlocal B
        js["bufferViews"].append({"buffer": 0, "byteOffset": len(B), "byteLength": a.nbytes, "target": target}); B += a.tobytes() + b"\0" * (-a.nbytes % 4)
        d = {"bufferView": len(js["bufferViews"]) - 1, "componentType": 5126 if a.dtype == np.float32 else 5125, "count": len(a), "type": kind}
        if mm: d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        js["accessors"].append(d); return len(js["accessors"]) - 1
    def pieces(m, most=9000):  # small meshes are drawn only when near, and Roblox takes at most 20,000 triangles in one
        if m.tris <= most: return [m]
        c = m.P.reshape(-1, 3, 3).mean(1); a = int(np.ptp(c, axis=0).argmax()); k = np.repeat(c[:, a] <= np.median(c[:, a]), 3)
        return [q for w in (k, ~k) for q in pieces(Mesh(m.P[w], m.N[w], m.U[w], m.C[w], m.mat), most)]
    for name, m, label in [(name, p, f"{name}_{m.mat}" + (f"_{i + 1}" if i else "")) for name, parts in groups.items() for m in join(parts) for i, p in enumerate(pieces(m))]:
        V, inv = np.unique(np.round(np.c_[m.P, m.N, m.U, m.C], 3).astype(np.float32), axis=0, return_inverse=True); inv = inv.ravel().astype(np.uint32)
        T = inv.reshape(-1, 3); T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])].ravel()
        if m.mat not in mats: mats[m.mat] = len(mats); js["materials"].append({"name": m.mat, "doubleSided": True, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": .9}})
        C = np.clip(V[:, 8:] / 1.6, 0, 1).astype(np.float32)
        at = {"POSITION": put(V[:, :3], "VEC3", 34962, True), "NORMAL": put(V[:, 3:6], "VEC3", 34962), "TEXCOORD_0": put(V[:, 6:8], "VEC2", 34962), "COLOR_0": put(C, "VEC3", 34962)}
        js["meshes"].append({"name": label, "primitives": [{"attributes": at, "indices": put(T, "SCALAR", 34963), "material": mats[m.mat]}]})
        js["nodes"].append({"mesh": len(js["meshes"]) - 1, "name": label}); js["scenes"][0]["nodes"].append(len(js["nodes"]) - 1); count[label] = len(T) // 3
    js["buffers"] = [{"byteLength": len(B)}]; J = json.dumps(js, separators=(",", ":")).encode(); J += b" " * (-len(J) % 4)
    open(path, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(J) + len(B)) + struct.pack("<I4s", len(J), b"JSON") + J + struct.pack("<I4s", len(B), b"BIN\0") + B)
    return count
