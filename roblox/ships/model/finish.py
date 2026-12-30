"""Purpose: paints the fleet's pictures and writes a ship as a model file, with the shade of her corners baked into the vertices.
Dependencies: numpy, Pillow, bpy, fleet.py. Public: python3 finish.py <out folder> <ship,ship...>  ->  <ship>.glb, <ship>.json; paint(folder), pictures(folder) -> the pictures.
"""
import json, math, os, sys
import numpy as np
from PIL import Image

N = 512
yy, xx = np.mgrid[0:N, 0:N] / N

def noise(cell, seed, stretch=(1, 1)):
    r = np.random.default_rng(seed); gx, gy = max(1, int(N / cell / stretch[0])), max(1, int(N / cell / stretch[1]))
    g = np.pad(r.random((gy, gx)), ((0, 1), (0, 1)), mode="wrap"); fx, fy = xx * gx, yy * gy
    i, j = fx.astype(int), fy.astype(int); a, b = fx - i, fy - j; a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
    return g[j, i] * (1 - a) * (1 - b) + g[j, i + 1] * a * (1 - b) + g[j + 1, i] * (1 - a) * b + g[j + 1, i + 1] * a * b

def mix(a, b, k): return np.array(a)[None, None] * (1 - k[..., None]) + np.array(b)[None, None] * k[..., None]
line = lambda d, w: np.exp(-(d / w) ** 2)

def paint(out):
    """The three pictures the fleet adds to the Jaeger's: ghostwood, its cloth, old copper."""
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
                **{n: f"{out}/{n}.png" for n in ("ghostwood", "frostcloth", "copper", "ashdeck")})

if __name__ == "__main__":
    import fleet
    tex = pictures(sys.argv[1])
    for n in sys.argv[2].split(","): write(fleet.build(n), sys.argv[1], tex)
