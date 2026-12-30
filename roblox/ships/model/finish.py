"""Purpose: paints the fleet's pictures and writes a ship as a model file, with the shade of her corners baked into the vertices.
Dependencies: numpy, Pillow, bpy, fleet.py. Public: python3 finish.py <out folder> <ship,ship...>  ->  <ship>.glb, <ship>.json; paint(folder), pictures(folder) -> the pictures.
"""
import json, math, os, sys
import numpy as np
from PIL import Image

N, PI = 512, math.pi
yy, xx = np.mgrid[0:N, 0:N] / N

def noise(cell, seed, stretch=(1, 1)):
    r = np.random.default_rng(seed); gx, gy = max(1, int(N / cell / stretch[0])), max(1, int(N / cell / stretch[1]))
    g = np.pad(r.random((gy, gx)), ((0, 1), (0, 1)), mode="wrap"); fx, fy = xx * gx, yy * gy
    i, j = fx.astype(int), fy.astype(int); a, b = fx - i, fy - j; a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
    return g[j, i] * (1 - a) * (1 - b) + g[j, i + 1] * a * (1 - b) + g[j + 1, i] * (1 - a) * b + g[j + 1, i + 1] * a * b

def mix(a, b, k): return np.array(a)[None, None] * (1 - k[..., None]) + np.array(b)[None, None] * k[..., None]
line = lambda d, w: np.exp(-(d / w) ** 2)

def painted(base, bare, worn, seed, streak=.12):
    """Four boards of old paint to the picture, running along x: chalky, thin at the edges, gone down to the grey wood where hands, ropes and stones have been."""
    v = yy * 4; k = np.floor(v).astype(int); fr = v - k; edge = np.minimum(fr, 1 - fr); tone = np.random.default_rng(seed).random(4)[np.clip(k, 0, 3)]
    grain = noise(5, seed + 1, (18, .5)) * .6 + noise(12, seed + 2, (9, .6)) * .4; cloud = noise(64, seed + 3, (2.2, 1)); run = noise(9, seed + 4, (.5, 9))
    c = np.array(base)[None, None] * (.84 + .13 * tone + .16 * cloud + .10 * grain - streak * np.clip(run - .5, 0, 1) * 2)[..., None]
    wood = np.array(bare)[None, None] * (.62 + .6 * grain)[..., None]
    gone = np.clip((noise(38, seed + 5, (3.5, .7)) * .55 + noise(10, seed + 6, (4, .7)) * .35 + .22 * line(edge, .10) - (1 - worn)) * 9, 0, 1)
    c = c * (1 - gone[..., None]) + wood * gone[..., None]; rim = np.clip(1 - np.abs(gone - .35) / .3, 0, 1)
    c = c * (1 + .14 * rim[..., None])  # the lip of the paint catches the light
    return c * (1 - .58 * line(edge, .035))[..., None]

def orchard_sail(out, save):
    """The Orchard's mark on old cream cloth: an apple bough, painted by hand with a wide brush, and russet patches."""
    from PIL import ImageDraw, ImageFilter
    M = 1024; cloth = Image.open("/mnt/project-files/ships/model/tex/ship sail cloth grey.png").convert("RGB").resize((M, M)); a = np.asarray(cloth) / 255.; a = np.clip(a / a.mean((0, 1)) * np.array((.72, .65, .50)), 0, 1)
    r = np.random.default_rng(5); ink = Image.new("RGBA", (M * 2, M * 2), (0, 0, 0, 0)); d = ImageDraw.Draw(ink); q = lambda x, y: (x * 2 * M, y * 2 * M)
    for x, y, w, h, t in ((.15, .76, .15, .12, 4), (.68, .14, .14, .11, -5), (.74, .77, .12, .10, 3)):  # patches with their stitches
        cs, sn = math.cos(math.radians(t)), math.sin(math.radians(t)); P = [q(x + (u * cs - v * sn), y + (u * sn + v * cs)) for u, v in ((0, 0), (w, 0), (w, h), (0, h))]
        d.polygon(P, fill=(128, 72, 42, 235)); d.line(P + P[:1], fill=(96, 58, 38, 220), width=7)
        for A, B in zip(P, P[1:] + P[:1]):
            for e in np.arange(.06, 1, .11): d.line([(A[0] + (B[0] - A[0]) * e + o * 9, A[1] + (B[1] - A[1]) * e + o * 7) for o in (-1, 1)], fill=(70, 46, 34, 235), width=5)
    def limb(P, w0, w1):
        P = [np.array(p) for p in P]; pts = []
        for i in range(40):
            u = i / 39; b = (1 - u) ** 3 * P[0] + 3 * u * (1 - u) ** 2 * P[1] + 3 * u * u * (1 - u) * P[2] + u ** 3 * P[3]; pts.append(b); w = (w0 + (w1 - w0) * u) * 2 * M * (.9 + .2 * r.random()); x, y = q(*b); d.ellipse([x - w, y - w, x + w, y + w], fill=(82, 54, 38, 245))
        return pts
    main = limb([(.17, .66), (.34, .62), (.46, .44), (.80, .33)], .017, .006); up = limb([main[14], (.42, .47), (.40, .36), (.47, .25)], .011, .004); low = limb([main[22], (.60, .50), (.67, .56), (.73, .60)], .010, .004)
    def leaf(c, t, s):
        L = []; c = np.array(c)
        for u in np.linspace(0, 1, 9): L.append((u, .30 * math.sin(u * PI) ** .8))
        for u in np.linspace(1, 0, 9): L.append((u, -.30 * math.sin(u * PI) ** .8))
        cs, sn = math.cos(t), math.sin(t); g = r.choice(3); col = ((74, 112, 48), (96, 134, 58), (58, 92, 46))[g]
        d.polygon([q(*(c + s * np.array((u * cs - v * sn, u * sn + v * cs)))) for u, v in L], fill=col + (245,)); d.line([q(*c), q(*(c + s * np.array((cs, sn)) * .9))], fill=(168, 178, 110, 230), width=5)
    for br, s in ((main[8:], .105), (up[8:], .09), (low[6:], .09)):
        for i in range(0, len(br) - 1, 3):
            w = br[i + 1] - br[i]; t = math.atan2(w[1], w[0])
            for sd in (1, -1):
                if r.random() < .85: leaf(br[i], t + sd * (.75 + .4 * r.random()), s * (.8 + .4 * r.random()))
    for x, y, s in ((.36, .69, .052), (.56, .56, .056), (.74, .44, .05), (.50, .36, .046), (.70, .68, .05)):
        X, Y = q(x, y); s *= 2 * M; d.line([(X, Y - s * .7), (X + s * .25, Y - s * 1.7)], fill=(70, 46, 34, 245), width=10)
        d.ellipse([X - s, Y - s * .92, X + s, Y + s * .96], fill=(150, 92, 40, 250)); d.ellipse([X - s * .82, Y - s * .8, X + s * .35, Y + s * .5], fill=(196, 146, 52, 240)); d.ellipse([X - s * .6, Y - s * .62, X - s * .12, Y - s * .16], fill=(228, 196, 108, 230))
    ink = ink.crop((int(.09 * 2 * M), int(.10 * 2 * M), int(.91 * 2 * M), int(.92 * 2 * M))).resize((2 * M, 2 * M), Image.LANCZOS)
    ink = np.asarray(ink.filter(ImageFilter.GaussianBlur(1.6)).resize((M, M), Image.LANCZOS)) / 255.; thin = np.kron(.70 + .30 * noise(6, 71, (.6, 5)), np.ones((2, 2))) * np.clip(a.mean(2) / a.mean() * 1.05, .5, 1.1)
    k = np.clip(ink[..., 3] * thin, 0, 1)[..., None] * .94; save("orchardsail", a * (1 - k) + ink[..., :3] * np.clip(a.mean(2) / a.mean(), .6, 1.15)[..., None] * k)

def paint(out):
    """The pictures the fleet adds to the Jaeger's: ghostwood, its cloth, old copper."""
    save = lambda n, c: Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(f"{out}/{n}.png")
    # ghostwood: four planks to the picture, running along x; pale silver wood, fine grain, blue where the frozen core shines through
    v = yy * 4; k = np.floor(v).astype(int); fr = v - k
    grain = noise(7, 1, (16, .5)) * .5 + noise(5, 2, (22, .5)) * .5; flow = noise(46, 3, (5, 1)); tone = np.array((.5, .72, .38, .6))[np.clip(k, 0, 3)]
    c = mix((.40, .47, .53), (.84, .87, .86), np.clip(.20 * grain + .42 * flow + .40 * tone, 0, 1))
    vein = np.abs(((yy * 4 + .16 * (noise(60, 4, (5, 1)) - .5) * 4) * 2.5 + flow * .9) % 1 - .5); c = c * (1 - .28 * line(vein, .045)[..., None]) + np.array((.42, .66, .78)) * .26 * line(vein, .045)[..., None]
    edge = np.minimum(fr, 1 - fr); c = c * (1 - .45 * line(edge, .035)[..., None]) + np.array((.96, 1.0, 1.0)) * .30 * line(edge - .10, .03)[..., None]
    rime = np.clip((noise(60, 5, (4, 1)) - .55) * 2.5, 0, 1) * (.6 + .4 * noise(5, 6, (6, 1))); save("ghostwood", c * (1 - .30 * rime[..., None]) + .29 * rime[..., None])
    # the cloth: spun thin, seams like leaf veins that leave the trunk and bend upwards
    c = mix((.66, .70, .72), (.95, .95, .92), np.clip(.35 * noise(90, 7) + .4 * noise(30, 8, (3, 1)) + .20, 0, 1))
    d = np.abs(((yy + .10 * xx ** 1.5) * 10) % 1 - .5); c *= (1 - .14 * line(d, .09))[..., None]
    c *= (1 - .22 * np.clip((.06 - np.minimum(xx, 1 - xx)) / .06, 0, 1))[..., None]; save("frostcloth", c)
    # her deck: ashwood gone pale and cold, ten planks to the picture, running along y
    v = xx * 10; k = np.floor(v).astype(int) % 10; fr = v % 1; tone = np.random.default_rng(12).random(10)[k]
    c = mix((.47, .51, .55), (.84, .87, .87), np.clip(.30 * noise(6, 13, (.5, 14)) + .25 * noise(50, 14) + .45 * tone, 0, 1)); c *= (1 - .55 * line(np.minimum(fr, 1 - fr), .07))[..., None]
    butt = np.abs((yy * 2 + np.random.default_rng(15).random(10)[k]) % 1 - .5); c *= (1 - .5 * line(butt, .008))[..., None]; save("ashdeck", c)
    # the working ships' deck: scrubbed timber, eight planks to the picture, close in tone so that it lies calm under the light
    v = xx * 8; k = np.floor(v).astype(int) % 8; fr = v % 1; tone = np.random.default_rng(21).random(8)[k]
    c = mix((.52, .43, .33), (.70, .60, .48), np.clip(.34 * noise(5, 22, (.5, 12)) + .20 * noise(44, 23) + .40 * tone, 0, 1)); c *= (1 - .38 * line(np.minimum(fr, 1 - fr), .06))[..., None]
    butt = np.abs((yy + np.random.default_rng(24).random(8)[k]) % 1 - .5); c *= (1 - .35 * line(butt, .005))[..., None]; save("shipdeck", c)
    # old copper: plates with nails, streaked by rain
    px, py = xx * 4, yy * 4 + .5 * (np.floor(xx * 4) % 2); ex, ey = np.minimum(px % 1, 1 - px % 1), np.minimum(py % 1, 1 - py % 1)
    c = mix((.62, .60, .58), (1.0, 1.0, .98), np.clip(.5 * noise(40, 9) + .5 * noise(9, 10, (.6, 5)), 0, 1)); c *= (1 - .5 * np.maximum(line(ex, .02), line(ey, .025)))[..., None]
    save("copper", c)
    # what the boats are painted with: chalk blue, apple green, tar; and a pale paint for rims and bands, tinted by the mesh
    save("paintblue", painted((.35, .46, .525), (.44, .42, .39), .50, 31)); save("paintgreen", painted((.42, .49, .20), (.36, .29, .21), .36, 41)); save("painttar", painted((.17, .175, .19), (.42, .41, .39), .30, 51, .05)); save("paintpale", painted((.80, .78, .73), (.42, .38, .33), .35, 61))
    # old bronze, cast in one piece: smooth, brown-gold, verdigris running down from every edge
    c = mix((.56, .40, .19), (.88, .67, .34), np.clip(.55 * noise(90, 81) + .30 * noise(22, 82) + .15 * noise(4, 83), 0, 1)); g = np.clip((noise(14, 84, (.6, 9)) * .7 + noise(40, 85, (1, 3)) * .45 - .58) * 4.5, 0, 1) * (.45 + .55 * noise(6, 86, (.7, 4)))
    save("bronze", c * (1 - .82 * g[..., None]) + np.array((.42, .72, .60)) * .82 * g[..., None]); orchard_sail(out, save)

def write(ship, out, tex, bake=True):
    import bpy
    from mathutils import Matrix, Vector
    from mathutils.bvhtree import BVHTree
    bpy.ops.wm.read_factory_settings(use_empty=True)
    solid = [m for m in ship.meshes.values() if m.f and not m.name.startswith(("Sail", "Rope", "Glow", "Lamp", "Panes", "Seam", "Pennant", "Awning", "Furled"))]
    vs, fs = [], []
    for m in solid: b = len(vs); vs += [tuple(p) for p in m.v]; fs += [[i + b for i in f] for f in m.f]
    tree = BVHTree.FromPolygons(vs, fs); r = np.random.default_rng(3); dirs = r.normal(size=(28, 3)); dirs /= np.linalg.norm(dirs, axis=1)[:, None]; dirs = [Vector(d) for d in dirs]
    reach = 9 * max(1, ship.L / 50) ** .6 * ship.size; mats, info = {}, dict(meshes={}, total=0)
    def material(t):
        if t in mats: return mats[t]
        ma = bpy.data.materials.new(t); ma.use_nodes = True; im = ma.node_tree.nodes.new("ShaderNodeTexImage"); im.image = bpy.data.images.load(os.path.abspath(tex[t])); ma.node_tree.links.new(im.outputs[0], ma.node_tree.nodes["Principled BSDF"].inputs["Base Color"]); mats[t] = ma; return ma
    for m in ship.meshes.values():
        if not m.f: continue
        key, idx, pts = {}, [], []
        for p in m.v:
            k = tuple(np.round(p, 3))
            if k not in key: key[k] = len(pts); pts.append(k)
            idx.append(key[k])
        faces, uvs = [], []
        for f, uv in zip(m.f, m.uv):
            q = [idx[i] for i in f]; keep = [i for i in range(len(q)) if q[i] != q[i - 1]]; q, t = [q[i] for i in keep], [uv[i] for i in keep]
            if len(set(q)) == len(q) >= 3: faces.append(q); uvs.append(t)
        me = bpy.data.meshes.new(m.name); R = getattr(m, "turn", np.eye(3)); me.from_pydata([tuple((np.array(p) - m.pivot) @ R) for p in pts], [], faces)
        if len(me.polygons) != len(faces): raise SystemExit("lost faces in " + m.name)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for t in uvs for p in t for c in p])
        me.polygons.foreach_set("use_smooth", [True] * len(faces)); me.update(); me.set_sharp_from_angle(angle=math.radians(m.smooth))
        col = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER"); tint = getattr(m, "tint", (1, 1, 1)); shade = bake and m in solid
        for po in me.polygons:
            n = Vector(R @ np.array(po.normal)); c0 = Vector(R @ np.array(po.center) + m.pivot)
            for li in po.loop_indices:
                sh = 1.0
                if shade:
                    o = Vector(pts[me.loops[li].vertex_index]) * .9 + c0 * .1 + n * .14; hit = tot = 0
                    for d in dirs:
                        w = d.dot(n)
                        if w > .05:
                            tot += w
                            if tree.ray_cast(o, d, reach)[0] is not None: hit += w
                    sh = 1 - .70 * (hit / max(tot, 1e-6)) ** 1.1
                col.data[li].color_srgb = tuple(min(1, sh * q) for q in tint) + (1,)
        me.materials.append(material(m.tex)); ob = bpy.data.objects.new(m.name, me); ob.matrix_world = Matrix([[*R[i], m.pivot[i]] for i in range(3)] + [[0, 0, 0, 1]]); bpy.context.collection.objects.link(ob)
        t = sum(len(f) - 2 for f in faces); info["meshes"][m.name] = t; info["total"] += t
    json.dump(info, open(f"{out}/{ship.name}.json", "w"), indent=1)
    bpy.ops.export_scene.gltf(filepath=f"{out}/{ship.name}.glb", export_format="GLB", export_yup=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print(ship.name, info["total"])
    return info["meshes"]

def pictures(out):
    """Paints the fleet's own pictures into the folder; returns where each picture lies."""
    base = "/mnt/project-files/ships/model/tex/"
    os.makedirs(out, exist_ok=True); paint(out)
    return dict(wood_hull=base + "ship wood hull.png", wood_deck=out + "/shipdeck.png", bone=base + "ship bone.png", iron=base + "ship rusty iron.png", rope=base + "ship rope.png", glow=base + "ship lantern glow.png", canvas=base + "ship sail cloth grey.png",
                **{n: f"{out}/{n}.png" for n in ("ghostwood", "frostcloth", "copper", "ashdeck", "paintblue", "paintgreen", "painttar", "paintpale", "bronze", "orchardsail")})

if __name__ == "__main__":
    import fleet
    tex = pictures(sys.argv[1])
    for n in sys.argv[2].split(","): write(fleet.build(n), sys.argv[1], tex)
