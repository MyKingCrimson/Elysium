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

PAINT = dict(eelskin=(.29, .30, .36), paintblue=(.37, .45, .495), paintgreen=(.42, .46, .33), painttar=(.17, .175, .19), paintpale=(.80, .78, .73))  # the middle colour of each picture

def painted(base, bare, worn, seed, streak=.12):
    """Four boards of old paint to the picture, running along x: chalky, thin at the edges, gone down to the grey wood where hands, ropes and stones have been."""
    v = yy * 4; k = np.floor(v).astype(int); fr = v - k; edge = np.minimum(fr, 1 - fr); tone = np.random.default_rng(seed).random(4)[np.clip(k, 0, 3)]
    grain = noise(5, seed + 1, (18, .5)) * .6 + noise(12, seed + 2, (9, .6)) * .4; cloud = noise(64, seed + 3, (2.2, 1)); run = noise(9, seed + 4, (.5, 9))
    c = np.array(base)[None, None] * (.84 + .13 * tone + .16 * cloud + .10 * grain - streak * np.clip(run - .5, 0, 1) * 2)[..., None]
    wood = np.array(bare)[None, None] * (.62 + .6 * grain)[..., None]
    gone = np.clip((noise(38, seed + 5, (3.5, .7)) * .55 + noise(10, seed + 6, (4, .7)) * .35 + .22 * line(edge, .10) - (1 - worn)) * 9, 0, 1)
    c = c * (1 - gone[..., None]) + wood * gone[..., None]; rim = np.clip(1 - np.abs(gone - .35) / .3, 0, 1)
    c = c * (1 + .14 * rim[..., None])  # the lip of the paint catches the light
    c = c * (1 - .58 * line(edge, .035))[..., None]
    for b in range(4):  # where two planks meet end to end, and the nails that hold them, each with its streak of rust
        for x0 in (.18 + .27 * b % 1, .68 + .27 * b % 1):
            d = np.abs((xx - x0 + .5) % 1 - .5); c = c * (1 - .5 * (line(d, .0035) * (k == b)))[..., None]
            for dx in (-.022, .022):
                for h in (.24, .76):
                    q = np.hypot((xx - x0 - dx + .5) % 1 - .5, (fr - h) / 4); head = np.clip((.0075 - q) / .002, 0, 1) * (k == b); fall = line((xx - x0 - dx + .5) % 1 - .5, .004) * np.clip((fr - h) * 6, 0, 1) * np.clip(1 - (fr - h) * 3.2, 0, 1) * (k == b) * .55
                    c = c * (1 - fall[..., None]) + np.array((.36, .20, .11)) * fall[..., None]; c = c * (1 - head[..., None]) + np.array((.16, .14, .13)) * head[..., None]
    return c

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
    # forged plate: grey iron without any joint, hammer marks, cloudy, ash and a little rust run down it by the rain; tinted by the mesh
    c = mix((.52, .53, .55), (.93, .93, .92), np.clip(.45 * noise(70, 91) + .30 * noise(16, 92) + .32 * noise(9, 93, (.6, 8)) - .05, 0, 1)); g = np.clip((noise(12, 94, (.6, 10)) * .7 + noise(50, 95) * .5 - .72) * 3.5, 0, 1)
    save("plate", c * (1 - .55 * g[..., None]) + np.array((.60, .40, .27)) * .55 * g[..., None])
    # old bone, smooth from handling and weather: soft clouds of ivory and tea, a few hairline cracks, pores where it was light and spongy
    c = mix((.70, .65, .55), (.86, .82, .72), np.clip(.55 * noise(128, 101) + .35 * noise(52, 102) + .16 * noise(20, 103) - .02, 0, 1)); from PIL import ImageDraw
    n = c.shape[0]; dark = Image.new("L", (n * 2, n * 2), 0); pen = ImageDraw.Draw(dark); r = np.random.default_rng(104)
    def crack(x, y, a, long, wide):  # it runs with the bone, wanders a little, forks and thins out; never a ring
        while long > 0 and wide > .5:
            a += r.normal(0, .22) - .12 * a; b = (x + 11 * np.sin(a), y + 11 * np.cos(a))
            for ox in (-2 * n, 0, 2 * n):
                for oy in (-2 * n, 0, 2 * n): pen.line((x + ox, y + oy, b[0] + ox, b[1] + oy), fill=int(min(60 + 60 * wide, 210)), width=max(int(wide), 1))
            if r.random() < .06: crack(*b, a + r.choice((-.6, .6)), long * .4, wide * .7)
            x, y = b; long -= 11; wide *= .985
    for _ in range(9): crack(r.random() * 2 * n, r.random() * 2 * n, r.normal(0, .3), (.15 + .4 * r.random()) * 2 * n, 1.2 + 1.6 * r.random())
    c *= (1 - .55 * np.asarray(dark.resize((n, n), Image.LANCZOS)) / 255)[..., None]
    c *= (1 - .30 * np.clip((noise(5, 108) - .86) * 9, 0, 1) * np.clip((noise(70, 109) - .5) * 4, 0, 1))[..., None]; save("oldbone", c)
    from PIL import ImageDraw
    # the hide of a beast of the deep: slate and violet, blotched like a moray's, loose folds across it, small scars; no scale anywhere
    c = mix((.185, .195, .25), (.37, .385, .46), np.clip(.50 * noise(120, 111) + .34 * noise(40, 112) + .22 * noise(12, 113) - .04, 0, 1)); spot = np.clip((noise(30, 116) * .62 + noise(13, 117) * .42 - .55) * 9, 0, 1) * (.35 + .65 * noise(90, 118))
    c = c * (1 - .62 * spot[..., None]) + np.array((.47, .47, .45)) * .62 * spot[..., None]; ink = np.clip((noise(46, 119) * .6 + noise(16, 120) * .42 - .58) * 8, 0, 1); c *= (1 - .42 * ink)[..., None]
    fold = np.abs(((yy * 9 + 1.5 * noise(70, 121) + .6 * noise(24, 122)) % 1) - .5); c *= (1 - .20 * line(fold, .07) * (.3 + .7 * noise(60, 123)))[..., None]; c *= (.90 + .2 * noise(4, 124))[..., None]
    im = Image.new("L", (N, N), 0); d = ImageDraw.Draw(im); r = np.random.default_rng(125)
    for _ in range(26): x, y, a = r.random() * N, r.random() * N, r.normal(0, .5); l = N * (.02 + .06 * r.random()); d.line((x, y, x + l * math.cos(a), y + l * math.sin(a)), fill=130, width=2)
    sc = np.asarray(im, float)[..., None] / 255; save("eelskin", c * (1 - .5 * sc) + np.array((.60, .60, .62)) * .5 * sc)
    # its fin: a thin skin between two arms (x = 0 and 1), dark where it hangs from them, threadbare towards the torn edge (y = 1), crossed by long sagging strands
    c = mix((.27, .265, .32), (.60, .59, .60), np.clip(.34 * noise(110, 126) + .26 * noise(30, 127) + .42 * np.sin(np.pi * xx) ** .8 * (.35 + .65 * yy) + .06 * noise(5, 128) - .05, 0, 1)); g = np.clip((noise(70, 129) - .52) * 2.4, 0, 1) * .30; c = c * (1 - g[..., None]) + np.array((.33, .38, .40)) * g[..., None]
    im = Image.new("L", (N * 2, N * 2), 0); d = ImageDraw.Draw(im)
    for y0 in np.linspace(.03, .97, 17):
        y0 += r.normal() * .012; P = [(x * 2 * N, (y0 + .05 * math.sin(math.pi * x) * (1 if y0 < .9 else .3) + .006 * math.sin(x * 23 + y0 * 50)) * 2 * N) for x in np.linspace(0, 1, 50)]; w = 3 + 5 * r.random()
        for i, (p, q) in enumerate(zip(P[:-1], P[1:])): d.line((*p, *q), fill=int(120 + 90 * r.random() ** .5), width=max(2, round(w * (1 - .6 * math.sin(math.pi * i / 49)))))
        for _ in range(2):
            i = int(r.random() * 44) + 2; d.line((*P[i], P[i][0] + r.normal() * 40, P[i][1] + 2 * N * .055), fill=110, width=2)
    ve = np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255; c *= (1 - .58 * ve)[..., None]; save("finskin", c)
    # what the boats are painted with: chalk blue, apple green, tar; and a pale paint for rims and bands, tinted by the mesh
    save("paintblue", painted((.37, .45, .495), (.44, .42, .39), .50, 31)); save("paintgreen", painted((.42, .46, .33), (.36, .29, .21), .36, 41)); save("painttar", painted((.17, .175, .19), (.42, .41, .39), .30, 51, .05)); save("paintpale", painted((.80, .78, .73), (.42, .38, .33), .35, 61))
    # old bronze, cast in one piece: smooth, brown-gold, verdigris running down from every edge
    c = mix((.56, .40, .19), (.88, .67, .34), np.clip(.55 * noise(90, 81) + .30 * noise(22, 82) + .15 * noise(4, 83), 0, 1)); g = np.clip((noise(14, 84, (.6, 9)) * .7 + noise(40, 85, (1, 3)) * .45 - .58) * 4.5, 0, 1) * (.45 + .55 * noise(6, 86, (.7, 4)))
    save("bronze", c * (1 - .82 * g[..., None]) + np.array((.42, .72, .60)) * .82 * g[..., None])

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
        key, idx, pts, dabs = {}, [], [], []; dab = getattr(m, "dab", ()); dab = list(dab) + [(1, 1, 1)] * (len(m.v) - len(dab))  # dab: a colour of its own for each corner
        for p, hue in zip(m.v, dab):
            k = tuple(np.round(p, 3))
            if k not in key: key[k] = len(pts); pts.append(k); dabs.append(hue)
            idx.append(key[k])
        faces, uvs = [], []
        for f, uv in zip(m.f, m.uv):
            q = [idx[i] for i in f]; keep = [i for i in range(len(q)) if q[i] != q[i - 1]]; q, t = [q[i] for i in keep], [uv[i] for i in keep]
            if len(set(q)) == len(q) >= 3: faces.append(q); uvs.append(t)
        me = bpy.data.meshes.new(m.name); R = getattr(m, "turn", np.eye(3)); me.from_pydata([tuple((np.array(p) - m.pivot) @ R) for p in pts], [], faces)
        if len(me.polygons) != len(faces): raise SystemExit("lost faces in " + m.name)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for t in uvs for p in t for c in p])
        me.polygons.foreach_set("use_smooth", [True] * len(faces)); me.update(); me.set_sharp_from_angle(angle=math.radians(m.smooth))
        col = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER"); tint = getattr(m, "tint", (1, 1, 1)); shade = bake and m in solid and not getattr(m, "flat", False)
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
                if m.name == "HullPaint" and bake:  # weed and wet below, ragged at its edge
                    p = pts[me.loops[li].vertex_index]; wet = max(0, min(1, ((.55 + .35 * math.sin(p[2] * .9) + .25 * math.sin(p[2] * 2.3 + 1)) * ship.size - p[1]) / (.9 * ship.size) + .25)); T = PAINT[m.tex]; L = .3 * tint[0] * T[0] + .55 * tint[1] * T[1] + .15 * tint[2] * T[2]
                    salt = .62 * max(0, min(1, 1.25 - (p[1] / ship.size) / (3.4 + .7 * math.sin(p[2] * .5) + .5 * math.sin(p[2] * 1.7 + 2)))) * (.45 if m.tex == "eelskin" else 1) if m.tex != "painttar" else 0  # dried spray takes the colour out of her, most near the water
                    col.data[li].color_srgb = tuple(min(1, sh * ((q * (1 - salt) + min(1, L / t) * salt) * (1 - wet) + g * wet)) for q, g, t in zip(tint, [getattr(ship, "weed", 1) * q for q in (.40, .47, .30)], T)) + (1,); continue
                if hasattr(m, "dusk"): sh *= m.dusk(np.array(pts[me.loops[li].vertex_index]) / ship.size)  # hollows the light does not reach
                col.data[li].color_srgb = tuple(min(1, max(0, sh * q * w)) for q, w in zip(tint, dabs[me.loops[li].vertex_index])) + (1,)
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
    a = np.asarray(Image.open(base + "ship sail cloth grey.png").convert("RGB")).copy(); M = len(a); q = lambda v: int(v * M)  # plain cloth: no patch, no sign
    for x0, x1, y0, y1, d in ((.055, .225, .06, .245, 1 / 3), (.68, .875, .70, .94, -1 / 3)): a[q(y0):q(y1), q(x0):q(x1)] = a[q(y0):q(y1), q(x0 + d):q(x0 + d) + q(x1) - q(x0)]
    Image.fromarray(a).save(out + "/plaincloth.png")
    return dict(wood_hull=base + "ship wood hull.png", wood_deck=out + "/shipdeck.png", bone=base + "ship bone.png", iron=base + "ship rusty iron.png", rope=base + "ship rope.png", glow=base + "ship lantern glow.png", canvas=out + "/plaincloth.png",
                **{n: f"{out}/{n}.png" for n in ("ghostwood", "frostcloth", "copper", "ashdeck", "paintblue", "paintgreen", "painttar", "paintpale", "bronze", "plate", "oldbone", "eelskin", "finskin")})

if __name__ == "__main__":
    import fleet
    tex = pictures(sys.argv[1])
    for n in sys.argv[2].split(","): write(fleet.build(n), sys.argv[1], tex)
