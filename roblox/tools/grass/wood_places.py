"""Stills of the Old War Wood's new stretch, drawn from the same baked plan that the installer plants (wood_stretch.py).
The trees are stand-ins with the true sizes, places and leans of the map's own models; light, mist and materials are a renderer's."""
import json, math, os, random
import numpy as np
from ground_scenes import *
from ground_scenes import FOG, MESH, OUT, PAINT
import ground_scenes as G
import bpy, bmesh
from mathutils import Matrix, Vector, noise as mnoise
import wood_stretch as W

T = math.tau
LEAVES = dict(ForestOak1=(36, 31, 43, -5.2), ForestOak2=(54, 41, 43, -6.1), ForestOak3=(51, 50, 65, -7.8), ForestOak4=(35, 27, 40, -4.4), ForestOak5=(49, 50, 44, -7.6), ForestOak6=(34, 29, 33, -4.8), ForestOak7=(38, 33, 46, -3.9))  # crown at scale 1, and how far the trunk's middle hangs below the crown's


def join(name, build, mats, smooth=True):  # one mesh, used again and again
    if name in bpy.data.meshes: return bpy.data.meshes[name]
    v, f, m = build(); me = bpy.data.meshes.new(name); me.from_pydata(v, [], f)
    for q in mats: me.materials.append(q)
    me.polygons.foreach_set("material_index", m); me.polygons.foreach_set("use_smooth", [smooth] * len(f)); me.update(); return me


def tube(v, f, m, pts, rs, n, mat=0, wob=0.0, seed=0):
    base = len(v); d = [(Vector(b) - Vector(a)).normalized() for a, b in zip(pts, pts[1:])]; d.append(d[-1])
    for i, (p, r) in enumerate(zip(pts, rs)):
        q = Vector((0, 0, 1)).rotation_difference(d[i])
        for k in range(n):
            a = k / n * T; c = Vector((math.cos(a), math.sin(a), 0)); rr = r * (1 + wob * mnoise.noise(Vector((c.x * 1.7 + seed, c.y * 1.7, i * .5))))
            v.append(tuple(Vector(p) + q @ (c * rr)))
    for i in range(len(pts) - 1):
        for k in range(n): f.append((base + i * n + k, base + i * n + (k + 1) % n, base + (i + 1) * n + (k + 1) % n, base + (i + 1) * n + k)); m.append(mat)


def trunk(seed, slim=False):  # height 1 from the ground, limbs out to about half a unit
    def build():
        r = random.Random(seed); v, f, m = [], [], []; w = .012 if slim else .034; bend = [0, 0]; pts, rs = [], []
        for i in range(9):
            t = i / 8; pts.append((bend[0], bend[1], t * .82 - .02)); rs.append(w * ((1.75 if i == 0 else 1.16 if i == 1 else 1) * (1 - .72 * t))); bend[0] += r.gauss(0, .011); bend[1] += r.gauss(0, .011)
        tube(v, f, m, pts, rs, 9 if slim else 18, 0, .16, seed)
        if not slim:
            for i in range(8):
                a = i / 8 * T + r.uniform(-.3, .3); l = r.uniform(2.4, 4.2) * w; c, s = math.cos(a), math.sin(a)
                tube(v, f, m, [(c * w * .5, s * w * .5, .05), (c * w * 1.3, s * w * 1.3, .016), (c * l, s * l, -.012)], [w * .5, w * .38, w * .1], 7, 0, .3, seed + i)
        for i in range(8 if not slim else 7):
            t = r.uniform(.3, .92); j = min(7, int(t * 8)); p = Vector(pts[j]); a = i * 2.4 + r.random(); l = r.uniform(.2, .4) * (1.15 - .5 * t) * (1 if not slim else .3); c, s = math.cos(a), math.sin(a); up = r.uniform(.25, .7)
            mid = p + Vector((c * l * .45, s * l * .45, l * up * .3)); end = p + Vector((c * l, s * l, l * up)); q = rs[j] * .55
            tube(v, f, m, [p, mid, end], [q, q * .66, q * .22], 7, 0, .2, seed + i); tube(v, f, m, [mid, mid + Vector((c * l * .3 - s * l * .3, s * l * .3 + c * l * .3, l * .3))], [q * .45, q * .12], 5)
        return v, f, m
    return build


def crown(seed, lumps=30, loose=.0):  # in a box of 1: lumps of leaves on limbs, with holes between them, like the map's own round crowns
    def build():
        LUMPS = list(lumpy(random.Random(seed), lumps)); r = random.Random(seed + 7); v, f, m = [], [], []; ico = bmesh.new(); bmesh.ops.create_icosphere(ico, subdivisions=3, radius=1); co = [q.co.copy() for q in ico.verts]; fa = [tuple(q.index for q in p.verts) for p in ico.faces]
        for i in range(lumps):
            _, c, s, fl = LUMPS[i]; base = len(v); sd = Vector((r.random() * 50, r.random() * 50, i))
            for q in co:
                n = mnoise.noise(q * 1.6 + sd) * .5 + mnoise.noise(q * 5 + sd) * .3 + mnoise.noise(q * 12 + sd) * .22; p = c + Vector((q.x, q.y, q.z * fl)) * s * (1 + n); v.append(tuple(p))
            f += [tuple(base + j for j in t) for t in fa]; m += [0] * len(fa)
        return v, f, m
    return build


def lumpy(r, lumps):
    for i in range(lumps):
        z = 1 - 2 * (i + .5) / lumps; a = i * 2.39996 + r.uniform(-.35, .35); h = math.sqrt(1 - z * z); k = r.uniform(.62, 1) * .38
        yield i, Vector((math.cos(a) * h * k, math.sin(a) * h * k, z * k + .02)), r.uniform(.105, .185), r.uniform(.55, .8)


def spray(seed, n=900, like=None):  # single leaves round the lumps, so an edge against the light is leaves and not a ball
    def build():
        r = random.Random(seed); v, f, m = [], [], []
        L = list(lumpy(random.Random(like[0]), like[1])) if like else None
        for i in range(n):
            z = r.uniform(-1, 1); a = r.random() * T; h = math.sqrt(1 - z * z); k = r.uniform(.3, .51); c = Vector((math.cos(a) * h * k, math.sin(a) * h * k, z * k * .95)); s = r.uniform(.0045, .0085) * like[2] if like else r.uniform(.0045, .0085)
            if L: _, lc, ls, fl = L[i % len(L)]; w = r.uniform(.92, 1.28); c = lc + Vector((math.cos(a) * h, math.sin(a) * h, z * fl)) * ls * w; u = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, .5))).normalized(); w = u.orthogonal().normalized(); b = len(v)
            v += [tuple(c - u * s), tuple(c + w * s * .5), tuple(c + u * s), tuple(c - w * s * .5)]; f.append((b, b + 1, b + 2, b + 3)); m.append(0)
        return v, f, m
    return build


def obj(me, mat, col=None, soft=False):
    ob = bpy.data.objects.new("t", me); bpy.context.scene.collection.objects.link(ob); ob.matrix_world = mat
    if col: ob.color = (*lin(col), 1)
    if soft: ob["soft"] = 1
    return ob


TREES = "/mnt/project-files/world-surfaces/"


def tree_models():
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=TREES + "trees/broadleaf-trees-v1.glb"); d = {}
    for ob in set(bpy.data.objects) - old:
        n, l, p = ob.name.split("_"); me = ob.data; me.transform(ob.matrix_world); z = [v.co.z for v in me.vertices]; me["tall"] = max(z) - min(z); me.name = ob.name; d[n, int(l[1]), p] = me; bpy.data.objects.remove(ob)
    return d


def leafmat(name, back=.35):  # colour per tree, light through the leaves
    m = material(name, (1, 1, 1), "leafy"); nt = m.node_tree
    vc = [n for n in nt.nodes if n.bl_idname == "ShaderNodeVertexColor"][0]; mixn = vc.outputs[0].links[0].to_node; nt.links.remove(vc.outputs[0].links[0])
    t, rmp, co = nt.nodes.new("ShaderNodeTexNoise"), nt.nodes.new("ShaderNodeMix"), nt.nodes.new("ShaderNodeNewGeometry"); t.inputs["Scale"].default_value = 1.7; t.inputs["Detail"].default_value = 6; nt.links.new(co.outputs["Position"], t.inputs["Vector"])
    rmp.data_type = "RGBA"; mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value, mr.inputs[2].default_value = .36, .64; nt.links.new(t.outputs[0], mr.inputs[0]); nt.links.new(mr.outputs[0], rmp.inputs[0])
    rmp.inputs[6].default_value, rmp.inputs[7].default_value = (.36, .40, .34, 1), (1.25, 1.2, .95, 1); nt.links.new(rmp.outputs[2], mixn.inputs[6])
    for n in nt.nodes:
        if n.bl_idname == "ShaderNodeMixShader" and n.inputs[1].links and n.inputs[1].links[0].from_node.bl_idname == "ShaderNodeBsdfDiffuse": n.inputs[0].default_value = back
    return m


def stretch(s0, side, height, look, fov, sunlow=(.75, .25, .62)):
    """eye at s0 along the path, side studs to the left; look = (s, d, height)"""
    def draw(mode):
        near = json.load(open(os.path.join(OUT, "..", "near.json"))); rows = W.plan(near) if mode == "new" else []
        ex, ez = W.at(s0); fx, fz = W.at(s0 + 60); l = math.hypot(fx - ex, fz - ez); ux, uz = (fx - ex) / l, (fz - ez) / l
        loc = lambda x, z: (-(x - ex) * uz + (z - ez) * ux, (x - ex) * ux + (z - ez) * uz)
        way = [loc(*W.at(s)) for s in range(-10, 700, 10)]
        def mid(y):  # the path's middle at a distance y
            for a, b in zip(way, way[1:]):
                if a[1] <= y <= b[1]: return a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1])
            return way[0][0] if y < way[0][1] else way[-1][0]
        def h(x, y): d = abs(x - mid(y)); return (.9 * math.sin(x / 13 + 1) * math.cos(y / 17) + .35 * math.sin(x / 5 + y / 6)) * min(1, max(0, (d - 5) / 12)) - .3 * max(0, 1 - d / 5) + min(2.2, max(0, (d - 12) / 26))
        FOG.update(col=G.rgb(142, 146, 122), dist=135, start=48, power=.9, lift=(.27, .30, .21))
        rut = lambda ma, X, Y: ma("DIVIDE", ma("SUBTRACT", ma("ABSOLUTE", X, 0), 3.6), 3.4)
        # the floor is laid out along the path, so the mask is a plain distance from the middle
        me_floor = material("floor", (1.02, .92, .80), "ground", img=os.path.join(PAINT, "wide", "camp.png"), bump=.35, blend=(os.path.join(PAINT, "wide", "wood.png"), (1.62, 1.5, 1.28), rut)) if mode == "new" else material("woodsoil", G.rgb(74, 80, 46), "plain", 1, G.rgb(58, 62, 38))
        sheet(lambda u, v: (lambda x, y: (x + mid(y) * 1, y, h(x + mid(y), y)))(-200 + 400 * u, -30 + 520 * v), 330, 430, me_floor, use=("Grass", 0, 0))
        bark = material("bark", G.rgb(118, 96, 76), "mossy", .5, G.rgb(54, 43, 36), bump=1.0); pale = material("birchbark", G.rgb(188, 180, 164), "plain", 1.6, G.rgb(74, 66, 60), bump=.4); leaf = leafmat("crownleaf"); spr = leafmat("sprayleaf", .5)
        trunks = [join(f"tr{i}", trunk(40 + i), [bark]) for i in range(4)]; slim = [join(f"sl{i}", trunk(70 + i, True), [pale]) for i in range(3)]; young = [join(f"yo{i}", trunk(90 + i, True), [bark]) for i in range(2)]
        crowns = [join(f"cr{i}", crown(10 + i, 34), [leaf], True) for i in range(3)]; sprays = [join(f"sp{i}", spray(20 + i, 42000, (10 + i, 34, .8)), [spr], False) for i in range(3)]; bushes = [join(f"bu{i}", crown(50 + i, 13), [leaf], True) for i in range(2)]; bsp = [join(f"bs{i}", spray(60 + i, 7000, (50 + i, 13, 2.4)), [spr], False) for i in range(2)]
        q = random.Random(9); stone = material("rock", G.rgb(140, 134, 118), "mossy", .22, G.rgb(84, 82, 74), bump=.8)
        GREEN = [G.rgb(92, 112, 52), G.rgb(82, 104, 50), G.rgb(104, 116, 54), G.rgb(76, 98, 52)]
        LVL = tree_models(); leaves, stem = material("oakleaves", (1, 1, 1), "leaves", img=TREES + "trees/textures/leaves_green.png"), material("oakbark", (1.05, 1, .95), "bark", img=TREES + "orchard/color/apple_bark.png", bump=.6)
        for me in LVL.values(): me.materials.clear(); me.materials.append(leaves if me.name.endswith("Leaves") else stem)
        TINT = [(1, 1, 1), (.8, .95, .98), (1, .94, .75), (.9, 1, .9)]
        def oak(kind, x, y, k, yaw, lean, to, tint):  # the art style thread's new crowns, in the detail level the game shows at that distance
            th = W.SIZE[kind][1] * k; l = 0 if y < 110 else 1; f = th / LVL[kind, 0, "Trunk"]["tall"]; i = q.randrange(99); m = Matrix.Translation((x, y, h(x, y) - .6)) @ tip(lean, to) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Scale(f, 4)
            obj(LVL[kind, l, "Trunk"], m); obj(LVL[kind, l, "Leaves"], m, tuple(v * tint for v in TINT[i % 4]), True)
        def tip(lean, to): return Matrix.Rotation(-lean * to if to else 0, 4, "Y")  # to = +1: towards the left
        def bush(x, y, sx, sz, yaw, col): m = Matrix.Translation((x, y, h(x, y) + sz * .42)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Diagonal((sx, sx * .72, sz * 1.15, 1)); i = q.randrange(2); obj(bushes[i], m, col, True); obj(bsp[i], m, tuple(v * 1.2 for v in col), True)
        for n, x, y0, z, a, b, c in near:  # what already stands there
            X, Y = loc(x, z)
            if not -30 < Y < 480 or abs(X) > 200: continue
            if n == "Trunk":
                kind = min(LEAVES, key=lambda k: abs(b / max(a, c) - W.SIZE[k][1] / max(W.SIZE[k][0], W.SIZE[k][2]))); oak(kind, X, Y, b / W.SIZE[kind][1], q.random() * T, 0, 0, .95)
            elif n.startswith("WarTree"):
                oak("ForestOak3", X, Y, b * .56 / W.SIZE["ForestOak3"][1], 2.2, 0, 0, 1.05); th = b
                shield(X, Y, h(X, Y), 2.0)
            elif n == "Birch": obj(slim[0], Matrix.Translation((X, Y, h(X, Y))) @ Matrix.Diagonal((b * 1.3, b * 1.3, b, 1)))
            elif n == "LeanStone0": obj(lean_stone(stone), Matrix.Translation((X, Y, h(X, Y) + b * .42)) @ Matrix.Rotation(.16 if X < mid(Y) else -.13, 4, "Y") @ Matrix.Diagonal((a / 2, c / 2, b / 2, 1)))
            elif n == "BendStumpAxe": beam((X, Y, h(X, Y) - .3), (X, Y, h(X, Y) + 3), 2, bark, 12, 1.6); beam((X, Y, h(X, Y) + 3), (X + 1.6, Y - .6, h(X, Y) + 5.2), .14, bark, 6); box((X + .1, Y, h(X, Y) + 3.2), (.9, .2, 1), material("axe", G.rgb(130, 126, 118), "plain", 2), .3)
            elif n in ("BendMossRock", "MossRock"): blob((X, Y, h(X, Y) + b * .3), a * .42, stone, 5, .6)
            elif n == "NestHelmet": helmet(X, Y, h(X, Y))
        for p in rows:
            X, Y = loc(p["x"], p["z"]); k, s, yaw = p["k"], p["s"], p["yaw"]
            if not -30 < Y < 270: continue
            if k.startswith("ForestOak"): oak(k, X, Y, s, yaw, p["lean"], p["to"], p["tint"])
            elif k == "Birch":
                th = W.SIZE[k][1] * s; base = Matrix.Translation((X, Y, h(X, Y))) @ tip(p["lean"], p["to"]); obj(slim[int(yaw * 9) % 3], base @ Matrix.Diagonal((th * 1.3, th * 1.3, th, 1)))
                m = base @ Matrix.Translation((0, 0, th * .66)) @ Matrix.Diagonal((21 * s, 17.6 * s, 26 * s, 1)); obj(sprays[int(yaw * 7) % 3], m, G.rgb(118, 138, 58), True); obj(sprays[int(yaw * 5) % 3], m @ Matrix.Rotation(1, 4, "Z") @ Matrix.Scale(.8, 4), G.rgb(100, 124, 52), True)
            elif k in ("Bush", "Thicket"): w, t, _ = W.SIZE[k]; bush(X, Y, w * s, t * s, yaw, [G.rgb(74, 96, 44), G.rgb(96, 110, 50), G.rgb(62, 84, 44)][int(yaw * 10) % 3])
            elif k == "FallenLog": fallen(X, Y, h, s, yaw + math.pi / 2, bark)  # the plan counts it from the path
            elif k == "Stump1": beam((X, Y, h(X, Y) - .3), (X, Y, h(X, Y) + 3 * s), 1.6 * s, bark, 11, 1.2 * s)
            elif k == "MossRock": blob((X, Y, h(X, Y) + 1.4 * s), 4.2 * s, stone, int(yaw * 100), .6)
            elif k == "BankStone": blob((X, Y, h(X, Y) + p.get("up", .5)), 1.25 * s, stone, int(yaw * 100) + 3, .45)
            elif k.startswith("Caps"):
                for i in range(6): a = i * 1.1; cx, cy = X + math.cos(a) * 1.3, Y + math.sin(a) * 1.0; hh = .5 + .5 * (i % 3) / 2; beam((cx, cy, h(cx, cy) - .1), (cx, cy, h(cx, cy) + hh), .11, material("stem", G.rgb(206, 192, 164)), 6); blob((cx, cy, h(cx, cy) + hh), .42, material("cap", G.rgb(150, 92, 58), "plain", 2), i, .4)
            elif k.startswith("PathRoot"):
                for i in range(3): beam((X - 5 + i * 2, Y - 2 + i, h(X - 5, Y) - .25), (X + 4, Y + i * 1.4 - 1, h(X + 4, Y) - .1), .5, bark, 7, .2)
        if s0 < 100: person(mid(58) + 2.6, 58, h(mid(58), 58), 2.7, G.rgb(96, 62, 46), cape=G.rgb(104, 60, 44))
        put, count = instances(); g = grids(-60, -12, 60, 112)
        FERN = ["Bracken"]
        for p in rows:
            if p["k"] != "Fern": continue
            X, Y = loc(p["x"], p["z"])
            if FERN and -4 < Y < 150: t = 1 + .2 * math.sin(p["yaw"] * 7); put(FERN[int(p["yaw"] * 10) % len(FERN)], X, Y, h(X, Y) - .1, 1.15 * p["s"], 1.25 * p["s"], p["yaw"], (.40 * t, .52 * t, .24 * t))
        eye = (mid(0) - side, 0)
        real_meadow(put, g, (-6900, -2100), True, None if mode == "new" else "fd2bd04", eye, LIFT if mode == "new" else 1.0)
        S, D, H = look; lx, ly = loc(*W.at(S, D))
        if mode == "new":
            for p in rows:  # the installer's warm lamps: a patch of sun on the floor at the foot of each beam
                if p["k"] == "Sunbeam":
                    X, Y = loc(p["x"], p["z"]); d = Vector(sunlow).normalized(); a = Vector((X, Y, h(X, Y))) + d * 21; q = bpy.data.lights.new("patch", "SPOT"); q.energy, q.color, q.spot_size, q.spot_blend, q.shadow_soft_size = 105000, (1, .76, .42), .66, .75, .5; o = bpy.data.objects.new("patch", q); bpy.context.scene.collection.objects.link(o); o.location = a; o.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler(); q.use_shadow = False
        if mode == "new": shafts(rows, loc, h, sunlow)
        stage((*eye, h(*eye) + height), (lx, ly, h(lx, ly) + H), fov, sunlow, sunc=(1, .80, .52), power=11, sky=(G.rgb(196, 190, 150), G.rgb(150, 152, 124)), amb=.95, expo=.38, soft=.7, top=.5)
        return count
    return draw


LIFT = .85


def lean_stone(mat):
    def build():
        v, f, m = [], [], []; tube(v, f, m, [(0, 0, -1), (.04, 0, -.3), (0, .05, .5), (.1, 0, 1)], [1, 1.0, .8, .42], 9, 0, .18, 4); b = len(v); f.append(tuple(range(b - 9, b))); m.append(0); return v, f, m
    return join("leanstone", build, [mat], False)


def shield(x, y, z, r):  # the round shield the bark has grown over, on the side of the path
    s = -1 if x > 0 else 1; a = math.atan2(-.55, s); c = Vector((x + math.cos(a) * r * 1.0, y + math.sin(a) * r * 1.0, z + 7.2)); d = Vector((math.cos(a), math.sin(a), .06)).normalized()
    wood, iron, bark = material("shieldface", G.rgb(126, 52, 40), "plain", 1.4, G.rgb(74, 44, 36), bump=.5), material("shieldiron", G.rgb(146, 136, 116), "plain", 2, G.rgb(92, 72, 52)), material("bark", (0, 0, 0))
    beam(c, c + d * .55, 2.2, wood, 20, 2.0); beam(c + d * .5, c + d * .95, .62, iron, 12, .3)
    n = d.to_track_quat("Z", "Y")
    for i in range(20): a0, a1 = i / 20 * T, (i + 1) / 20 * T; beam(c + d * .4 + n @ Vector((math.cos(a0), math.sin(a0), 0)) * 2.1, c + d * .4 + n @ Vector((math.cos(a1), math.sin(a1), 0)) * 2.1, .17, iron, 6)
    for i in range(13): a0, a1 = 1.2 + i * .33, 1.2 + (i + 1) * .33; beam(c + d * .35 + n @ Vector((math.cos(a0), math.sin(a0), 0)) * 2.45, c + d * .35 + n @ Vector((math.cos(a1), math.sin(a1), 0)) * 2.45, .62, bark, 8, .6)


def helmet(x, y, z):
    iron = material("helm", G.rgb(116, 112, 104), "plain", 2, G.rgb(94, 70, 52), rough=.55); blob((x, y, z + .7), 1.25, iron, 3, .85); straw = material("straw", G.rgb(150, 124, 78), "plain", 3)
    r = random.Random(2)
    for i in range(60): a = r.random() * T; q = r.uniform(.5, 1.1); beam((x + math.cos(a) * q, y + math.sin(a) * q, z + 1.65 + r.uniform(-.1, .25)), (x + math.cos(a + .9) * q, y + math.sin(a + .9) * q, z + 1.7 + r.uniform(-.1, .3)), .04, straw, 4)


def fallen(x, y, h, s, yaw, bark):
    l, r = 15 * s, 2.6 * s; c, n = math.cos(yaw), math.sin(yaw); a, b = (x - c * l, y - n * l), (x + c * l, y + n * l)
    beam((*a, h(*a) + r * .75), (*b, h(*b) + r * .5), r, bark, 13, r * .72)
    for i, t in enumerate((-.3, .1, .5)): p = Vector((x + c * l * t, y + n * l * t, h(x, y) + r)); w = (-1) ** i; beam(p, p + Vector((-n * w * 4 * s, c * w * 4 * s, (3 + i) * s)), r * .24, bark, 7, r * .06)
    for i in range(7): t = i / 7 * T; beam((*a, h(*a) + r * .75), (a[0] - c * 2.2 * s + -n * math.cos(t) * 4 * s, a[1] - n * 2.2 * s + c * math.cos(t) * 4 * s, h(*a) + r * .75 + math.sin(t) * 3.6 * s), r * .3, bark, 6, r * .05)


def shafts(rows, loc, h, sun):  # the wood's own Sunbeam pieces: thin and pale, wide at the foot
    m = bpy.data.materials.new("shaft"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); o, mx, tr, em, tc, sp = (nt.nodes.new(t) for t in ("ShaderNodeOutputMaterial", "ShaderNodeMixShader", "ShaderNodeBsdfTransparent", "ShaderNodeEmission", "ShaderNodeUVMap", "ShaderNodeSeparateXYZ"))
    em.inputs[0].default_value = (1, .82, .52, 1); em.inputs[1].default_value = 1.1; nt.links.new(tc.outputs[0], sp.inputs[0])
    def ma(op, a, b):
        n = nt.nodes.new("ShaderNodeMath"); n.operation = op
        for i, q in enumerate((a, b)):
            if hasattr(q, "links"): nt.links.new(q, n.inputs[i])
            else: n.inputs[i].default_value = q
        return n.outputs[0]
    e = ma("MULTIPLY", ma("SINE", ma("MULTIPLY", sp.outputs[0], math.pi), 0), ma("SINE", ma("MULTIPLY", ma("POWER", sp.outputs[1], .8), math.pi), 0)); nt.links.new(ma("MULTIPLY", ma("POWER", e, 1.5), .17), mx.inputs[0]); nt.links.new(tr.outputs[0], mx.inputs[1]); nt.links.new(em.outputs[0], mx.inputs[2]); nt.links.new(mx.outputs[0], o.inputs[0])
    d = Vector(sun).normalized(); r = random.Random(4)
    for p in rows:
        if p["k"] != "Sunbeam": continue
        X, Y = loc(p["x"], p["z"])
        for i in range(2):
            a = Vector((X + r.uniform(-7, 7), Y + r.uniform(-7, 7), 0)); a.z = h(a.x, a.y); b = a + d * (44 / d.z); w = Vector((1, 0, 0)); me = bpy.data.meshes.new("shaft"); me.from_pydata([a - w * r.uniform(3, 5), a + w * r.uniform(3, 5), b + w * 2.5, b - w * 2.5], [], [(0, 1, 2, 3)]); uv = me.uv_layers.new(name="UVMap")
            for l, c in zip(uv.data, ((0, 0), (1, 0), (1, 1), (0, 1))): l.uv = c
            me.materials.append(m); ob = obj(me, Matrix(), None, True); ob.visible_shadow = False; ob.visible_diffuse = False


# the find of each view: the leaning stones, the nest in the helmet and the bent birch; the shield in the oak's bark
PLACES = {"stretch1": stretch(-5, .6, 6, (60, 0, 8), 66), "stretch2": stretch(254, -2, 5.8, (292, 9, 8), 66)}
