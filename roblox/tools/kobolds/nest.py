"""python3 nest.py COALCAVE.glb OUT.glb   What the kobolds have made of their corner in the Coal Cave: a nest of sacks, torn cloth and straw, a turned-over crate, a heavy sack, and what they have learned scratched into the wall.

Five meshes, painted in their points, no pictures. Places as the mine's own data: `s` studs along the way of KoboldDen, `side` studs to the left. The scratches lie on the rock of the mine itself."""
import bpy, math, re, sys
import numpy as np
from pathlib import Path
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
HERE = Path(__file__).resolve().parents[2]
DEN = (HERE / "src/server/KoboldDen.lua").read_text()
WAY = [tuple(map(float, p.split(","))) for p in re.findall(r"\{ (-?[\d.]+, -?[\d.]+, -?[\d.]+) \}", DEN.split("Way = {")[1].split("Range")[0])]
B = lambda p: Vector((p[0], -p[2], p[1]))
rng = np.random.default_rng(11)


def at(s, side=0, up=0):
    for a, b in zip(WAY, WAY[1:]):
        a, b = Vector(a), Vector(b); L = (b - a).length
        if s <= L or b == Vector(WAY[-1]):
            d = b - a; t = Vector((d.x, 0, d.z)).normalized(); return B(a + d * (s / L) + Vector((t.z, 0, -t.x)) * side + Vector((0, up, 0)))
        s -= L


def along(s): return (at(s + .5) - at(s - .5)).normalized()
def spots(text):
    """Nest, crate and sack where KoboldDen has them."""
    return {n: (float(a), float(b)) for n, a, b in re.findall(r"(\w+) = \{ s = ([-\d.]+), side = ([-\d.]+)", text)}


SPOT = spots(DEN)


def rock(path):
    V, F = [], []
    for o in list(bpy.data.objects):
        if o.type != "MESH": continue
        z = [(o.matrix_world @ Vector(c)).z for c in o.bound_box]
        if min(z) > -236 or max(z) < -253: continue
        for p in o.data.polygons:
            if o.data.materials and o.data.materials[p.material_index].name.split(".")[0] in ("Rock", "Floor"):
                n = len(V); V += [o.matrix_world @ o.data.vertices[i].co for i in p.vertices]; F.append(list(range(n, n + len(p.vertices))))
    return BVHTree.FromPolygons(V, F)


def floor(bv, p):
    h = bv.ray_cast(p + Vector((0, 0, 2)), Vector((0, 0, -1)), 6); return h[0] or p


def mesh(name, V, F, C):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V], [], F); c = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    c.data.foreach_set("color", np.c_[np.clip(np.array(C), 0, 1), np.ones(len(V))].ravel().astype("f4")); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; v = m.node_tree.nodes.new("ShaderNodeVertexColor"); v.layer_name = "Color"; m.node_tree.links.new(v.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .95; b.inputs["Specular IOR Level"].default_value = .1
    me.materials.append(m); me.polygons.foreach_set("use_smooth", [name not in ("KoboldCrate",)] * len(me.polygons)); return o


class Pile:
    def __init__(self): self.V, self.F, self.C = [], [], []
    def add(self, V, F, C): n = len(self.V); self.V += list(V); self.F += [[i + n for i in f] for f in F]; self.C += list(C)
    def mesh(self, name): return mesh(name, self.V, self.F, self.C)


def sack(pile, M, size, col, tied=True, slump=.35, seed=0):
    """A sack that has slumped: wide where it lies, its folds run up to where it is tied, the torn end stands out of it."""
    nu, nv = 22, 15; V, F, C = [], [], []
    for j in range(nv + 1):
        t = j / nv
        r = (math.sin(min(t / .62, 1) * math.pi * .5) ** .55) if t < .62 else 1 - (1 - .2) * ((t - .62) / .22) ** 1.5 if t < .84 else .2 + .24 * ((t - .84) / .16) ** .8
        if not tied and t > .62: r = 1 - .25 * (t - .62) / .38
        z = t * (1 - .25 * slump)
        for i in range(nu):
            a = 2 * math.pi * i / nu; fold = .10 * abs(math.sin(a * 4 + 2.2 * math.sin(t * 3 + seed))) * (t if t < .84 else 1.6) + .05 * math.sin(a * 9 + seed)
            n = noise.noise(Vector((math.cos(a) * 1.3 + seed, math.sin(a) * 1.3, t * 2.2))) * .22
            rr = r * (1 - fold + n * (1 - t * .6)); lean = Vector((slump * t * t * .9, .15 * slump * math.sin(t * 2), 0))
            p = Vector((math.cos(a) * rr * (1 + .15 * (1 - t)), math.sin(a) * rr, max(0, z * 1.35 - .03 * abs(n)))) + lean
            V.append(M @ Vector((p.x * size[0], p.y * size[1], p.z * size[2])))
            dark = .55 + .45 * min(1, t * 1.6) - 1.6 * fold * .5 + .25 * n; tie = .84 - .03 < t < .84 + .035 and tied
            weave = 1 + .05 * ((i + j) % 2); C.append([c * dark * weave for c in col] if not tie else (.16, .09, .05))
    for j in range(nv):
        for i in range(nu): a, b = j * nu + i, j * nu + (i + 1) % nu; F.append([a, b, b + nu, a + nu])
    V.append(M @ Vector((slump * .9 * size[0], 0, (1 - .25 * slump) * 1.35 * size[2] * .9))); C.append([c * .3 for c in col]); k = len(V) - 1
    F += [[nv * nu + i, nv * nu + (i + 1) % nu, k] for i in range(nu)]
    pile.add(V, F, C)


def bundle(pile, M, n=26, nu=18):
    """The sack two of them want: full in the middle, its two ends gathered where they take hold. Along x, 2.4 long."""
    V, F, C = [], [], []
    for j in range(n + 1):
        u = -1 + 2 * j / n; a = abs(u); r = .33 * math.sqrt(max(0, 1 - (a / .66) ** 2.3)) + .05 if a < .66 else .05 + .2 * ((a - .66) / .34) ** .7
        for i in range(nu):
            k = 2 * math.pi * i / nu; f = (.10 + .26 * a) * abs(math.sin(k * 5 + 1.1 * math.sin(u * 4))) + .10 * abs(math.sin(k + u * 7)) * (1 - a); rr = r * (1 - f + .16 * noise.noise(Vector((u * 2.5, math.cos(k), math.sin(k))))) # creases that run into its tied necks
            V.append(M @ Vector((u * 1.2, math.cos(k) * rr * 1.25, math.sin(k) * rr * 1.2 - .10 * (1 - a * a)))); d = .98 - 1.9 * f - .3 * max(0, -math.sin(k)); tie = abs(a - .66) < .06; C.append((.13, .07, .04) if tie else [c * d for c in (.46, .35, .21)])
    for j in range(n):
        for i in range(nu): q, w = j * nu + i, j * nu + (i + 1) % nu; F.append([q, q + nu, w + nu, w])
    F += [[i for i in range(nu)], [n * nu + i for i in reversed(range(nu))]]; pile.add(V, F, C)


def lantern(pile, M):
    dark = (.05, .04, .035)
    for z, r in ((0, .24), (.5, .24), (.6, .13)):
        k = 10; V = [M @ Vector((r * s * math.cos(2 * math.pi * i / k), r * s * math.sin(2 * math.pi * i / k), z + h)) for h, s in ((0, 1), (.06, .9)) for i in range(k)]; pile.add(V, [[i, (i + 1) % k, k + (i + 1) % k, k + i] for i in range(k)] + [list(range(k))[::-1], list(range(k, 2 * k))], [dark] * (2 * k))
    for i in range(5):
        a = 2 * math.pi * i / 5; board(pile, M @ Matrix.Translation((.2 * math.cos(a), .2 * math.sin(a), .28)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), (.5, .035, .035), dark)


def rag(pile, bv, mid, ax, w, l, col, seed, lift=.1):
    """Torn cloth laid over what is there, its edge in tatters."""
    n, m = 14, 18; V, F, C = [], [], []; ay = Vector((0, 0, 1)).cross(ax)
    for i in range(n + 1):
        for j in range(m + 1):
            u, v = i / n - .5, j / m - .5; tear = .5 + .12 * noise.noise(Vector((u * 7 + seed, v * 7, 1))) + .07 * ((i * 7 + j * 3) % 3 - 1)
            edge = max(abs(u), abs(v)) * 2; s = 1 if edge < .8 else .8 / edge + (edge - .8) * tear * 2
            p = mid + ax * (u * l * s) + ay * (v * w * s); f = floor(bv, p); h = .34 * max(0, 1 - 2.2 * math.hypot(u, v)) + .16 * abs(math.sin(6 * u + 4 * v + seed)) + .12 * noise.noise(Vector((u * 5, v * 5, seed)))
            V.append(f + Vector((0, 0, max(.07, lift + h)))); C.append([c * (.55 + 1.1 * h + .2 * ((i + j) % 2) * .3) for c in col])
    for i in range(n):
        for j in range(m): a = i * (m + 1) + j; F.append([a, a + m + 1, a + m + 2, a + 1])
    pile.add(V, F, C)


def straw(pile, bv, mid, ax, n):
    ay = Vector((0, 0, 1)).cross(ax)
    for _ in range(n):
        a, r = rng.uniform(0, 2 * math.pi), rng.uniform(.25, 1) ** .6; p = mid + ax * (math.cos(a) * r * 2.5) + ay * (math.sin(a) * r * 1.75)
        d = a + math.pi / 2 + rng.normal(0, .55); d = Vector(ax * math.cos(d) + ay * math.sin(d)); L, w = rng.uniform(.5, 1.15), rng.uniform(.03, .055); side = Vector((0, 0, 1)).cross(d) * w; z = .06 + .42 * math.exp(-((r - .8) / .28) ** 2) * rng.uniform(.2, 1); up = rng.uniform(-.05, .22)
        f = floor(bv, p).z; q = [Vector((*(p + d * (k - .5) * L).xy, max(f + .05, f + z + up * (k - .5) * 2 + .1 * math.sin(k * 3)))) for k in (0, .5, 1)]; c = np.array((.50, .37, .15)) * rng.uniform(.55, 1.2)
        pile.add([q[0] - side, q[0] + side, q[1] - side, q[1] + side, q[2]], [[0, 1, 3, 2], [2, 3, 4]], [c * .7, c * .7, c, c, c * 1.1])


def board(pile, M, size, col):
    x, y, z = [v / 2 for v in size]; V, F, C = [], [], []; n = 5
    for i in range(n + 1):
        for a, b in ((-y, -z), (y, -z), (y, z), (-y, z)):
            u = -x + 2 * x * i / n; w = .02 * noise.noise(Vector((u * 2, a * 9, b * 9 + size[0]))); V.append(M @ Vector((u + (w * 3 if i in (0, n) else 0), a + w, b + w))); C.append([c * (.72 + .4 * ((i * 5) % 3) / 2 + w * 6) for c in col])
    for i in range(n):
        for k in range(4): F.append([i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k])
    F += [[3, 2, 1, 0], [n * 4 + k for k in range(4)]]; pile.add(V, F, C)


def crate(pile, base):
    """Upside down: its bottom is their table. One board is missing, one hangs."""
    L, W, H = 1.9, 1.3, .88; wood = (.30, .18, .09)
    for k in range(4): board(pile, base @ Matrix.Translation((0, -W / 2 + .16 + k * .325, H)) @ Matrix.Rotation(rng.normal(0, .02), 4, "Z"), (L + .1, .3, .08), [c * rng.uniform(.8, 1.2) for c in wood])
    for sx in (-1, 1):
        for k in range(3):
            if (sx, k) == (1, 1): continue
            board(pile, base @ Matrix.Translation((sx * L / 2, 0, .15 + k * .29)) @ Matrix.Rotation(math.pi / 2, 4, "Z") @ Matrix.Rotation(.22 if (sx, k) == (-1, 2) else 0, 4, "Y"), (W, .08, .25), [c * rng.uniform(.75, 1.15) for c in wood])
        for sy in (-1, 1): board(pile, base @ Matrix.Translation((sx * (L / 2 - .09), sy * (W / 2 - .09), H / 2)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), (H - .08, .17, .17), [c * .8 for c in wood])
    for sy in (-1, 1):
        for k in range(3): board(pile, base @ Matrix.Translation((0, sy * W / 2, .15 + k * .29)), (L, .08, .25), [c * rng.uniform(.75, 1.15) for c in wood])


# What they have learned, in lines: x along the wall, y up, studs.
def ring(x, y, r, n=9, a=0, b=2 * math.pi): return [(x + r * math.cos(a + (b - a) * i / n), y + r * math.sin(a + (b - a) * i / n)) for i in range(n + 1)]
def small(x, y, k=1): return [ring(x, y + .62 * k, .2 * k), [(x - .13 * k, y + .8 * k), (x - .3 * k, y + 1.06 * k)], [(x + .13 * k, y + .8 * k), (x + .3 * k, y + 1.06 * k)], [(x, y + .42 * k), (x - .03 * k, y + .05 * k), (x - .2 * k, y - .25 * k)], [(x - .03 * k, y + .05 * k), (x + .2 * k, y - .25 * k)], [(x - .26 * k, y + .12 * k), (x, y + .3 * k), (x + .28 * k, y + .2 * k)], [(x - .03 * k, y + .05 * k), (x - .4 * k, y - .05 * k), (x - .62 * k, y + .16 * k)]]
DRAWN = [ # a dragon, and a piece that falls off it and gets up; the tall ones with the iron; how many days
    [(-2.5, 3.0), (-2.1, 3.25), (-1.6, 3.1), (-1.0, 3.35), (-.3, 3.1), (.25, 3.25), (.7, 2.95)], [(-2.5, 3.0), (-2.15, 2.9), (-1.6, 2.85), (-.9, 2.9), (-.3, 2.8), (.25, 3.0), (.7, 2.95)], [(-1.3, 3.3), (-1.7, 4.0), (-1.2, 3.8), (-.9, 4.15), (-.6, 3.7), (-.35, 3.95), (-.3, 3.15)], [(-1.5, 2.85), (-1.6, 2.45)], [(-.5, 2.82), (-.45, 2.42)],
    [(.95, 2.8), (1.0, 2.55)], [(1.05, 2.4), (1.0, 2.15)], *small(1.5, 1.7, .95),
    ring(-2.0, 1.85, .17), [(-2.0, 1.68), (-2.0, 1.1), (-2.2, .55)], [(-2.0, 1.1), (-1.82, .55)], [(-2.3, 1.2), (-2.0, 1.5), (-1.6, 1.62)], [(-1.75, 1.3), (-1.42, 1.98)], [(-1.75, 1.95), (-1.42, 1.98), (-1.2, 1.72)],
    *small(-.75, 1.05, .72), *small(.1, 1.05, .6), *[[(2.3 + .2 * i, 2.5), (2.33 + .2 * i, 3.05)] for i in range(4)], [(2.18, 2.6), (3.05, 2.95)], *[[(2.3 + .2 * i, 1.6), (2.28 + .2 * i, 2.12)] for i in range(3)],
]


def scratches(pile, bv, s0, up0, sign):
    def wall(x, y):
        a = at(s0 + x, 0, up0 + y); d = (at(s0 + x, sign, up0 + y) - a).normalized(); h = bv.ray_cast(a, d, 12); return (h[0] - d * .07, d) if h[0] else None
    for line in DRAWN:
        pts = []
        for (x, y), (X, Y) in zip(line, line[1:]):
            n = max(2, int(math.hypot(X - x, Y - y) / .16)); pts += [(x + (X - x) * k / n + rng.normal(0, .012), y + (Y - y) * k / n + rng.normal(0, .012)) for k in range(n)]
        pts.append(line[-1]); q = [wall(-sign * x * -1, y) for x, y in pts]
        if any(p is None for p in q): continue
        V, F, C = [], [], []
        for i, (p, d) in enumerate(q):
            t = (q[min(i + 1, len(q) - 1)][0] - q[max(i - 1, 0)][0]).normalized(); w = t.cross(d).normalized() * (.045 if 0 < i < len(q) - 1 else .015) * rng.uniform(.7, 1.3); V += [p - w, p + w]; c = rng.uniform(.62, .8); C += [(c, c * .93, c * .8)] * 2
        F = [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(len(q) - 1)]; pile.add(V, F, C)


def build(bv):
    out = []; (ns, nd), (cs, cd), (ts, td) = SPOT["Bed"], SPOT["Crate"], SPOT["Sack"]; up = Vector((0, 0, 1))
    def base(s, side, yaw):
        p = floor(bv, at(s, side)); x = along(s); y = up.cross(x); return Matrix.Translation(p) @ Matrix((( x.x, y.x, 0, 0), (x.y, y.y, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))) @ Matrix.Rotation(yaw, 4, "Z")
    sacks = Pile(); tan, grey, rust = (.33, .245, .14), (.24, .225, .19), (.30, .17, .10)
    for ds, dd, yaw, size, col, tied, slump in ((-2.3, -.5, .5, (.85, .75, .95), tan, True, .9), (-1.2, -1.25, 1.9, (.95, .7, .85), grey, True, .5), (.35, -1.45, 1.2, (.9, .75, 1.0), rust, True, .7), (1.8, -1.0, 2.4, (.8, .8, .8), tan, True, 1.0), (2.35, .15, 3.3, (.7, .6, .5), grey, False, .6)):
        sack(sacks, base(ns + ds, nd + dd, yaw), size, col, tied, slump, seed=ds * 3)
    out.append(sacks.mesh("KoboldSacks"))
    cloth = Pile(); M = at(ns, nd); rag(cloth, bv, M, along(ns), 2.6, 3.9, (.26, .10, .08), 1, .16); rag(cloth, bv, at(ns + .7, nd + .55), (along(ns) + up.cross(along(ns)) * .5).normalized(), 1.5, 2.3, (.12, .17, .20), 4, .3);
    st = Pile(); straw(st, bv, M, along(ns), 420); out += [cloth.mesh("KoboldCloth"), st.mesh("KoboldStraw")]
    cr = Pile(); crate(cr, base(cs, cd, .18)); out.append(cr.mesh("KoboldCrate"))
    one, two = [at(*map(float, m)) for m in re.findall(r"at = \{ ([-\d.]+), ([-\d.]+) \}, to = [^}]*\}, does = \"tug\"", DEN)]; d = two - one; e = along(ts); yaw = math.atan2(e.x * d.y - e.y * d.x, e.x * d.x + e.y * d.y)
    heavy = Pile(); bundle(heavy, base(ts, td, yaw) @ Matrix.Translation((0, 0, .43))); out.append(heavy.mesh("KoboldSack"))
    lamp = SPOT["Lantern"]; la = Pile(); lantern(la, Matrix.Translation(at(*lamp) + Vector((0, 0, 0))) @ Matrix.Translation((0, 0, floor(bv, at(*lamp)).z + .94 - at(*lamp).z))); out.append(la.mesh("KoboldCage"))
    sc = Pile(); scratches(sc, bv, cs - .1, 1.0, -1); out.append(sc.mesh("KoboldScratches"))
    return out


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=sys.argv[1]); bv = rock(sys.argv[1])
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    made = build(bv)
    rows = []
    for o in made:
        o.data.calc_loop_triangles(); c = np.array([v.co for v in o.data.vertices]); m = (c.min(0) + c.max(0)) / 2; d = c.max(0) - c.min(0)
        rows.append("\t%s = { at = V(%.3f, %.3f, %.3f), size = V(%.3f, %.3f, %.3f) }, -- %d triangles" % (o.name, m[0], m[2], -m[1], d[0], d[2], d[1], len(o.data.loop_triangles)))
        print("\t%s = { %.3f, %.3f, %.3f }, -- %d triangles" % (o.name, m[0], m[2], -m[1], len(o.data.loop_triangles)))
    (HERE / "install/install_kobold_corner.lua").write_text((Path(__file__).with_name("corner.lua")).read_text().replace("--ROWS--", "\n".join(rows)))
    bpy.ops.export_scene.gltf(filepath=sys.argv[2], export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
