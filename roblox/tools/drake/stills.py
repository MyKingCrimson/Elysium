"""python3 stills.py MODEL MOMENTS.txt OUT LABEL W H SAMPLES [cam] [bare] [light]   One still of him from a moment that `run.py LUAU moments` wrote: MODEL as for body.py. Cycles, his own game textures, on snow."""
import bpy, json, sys, math
import numpy as np
from mathutils import Vector, Matrix
SRC, TXT, OUT, LABEL, W, H, SMP = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], *map(int, sys.argv[5:8])
CAM = sys.argv[8] if len(sys.argv) > 8 else "front"
BARE = "bare" in sys.argv          # without head and upper neck: does the body alone say what he wants?
LIGHT = float(sys.argv[-1]) if len(sys.argv) > 9 and sys.argv[-1][0].isdigit() else .9   # how strongly his slits glow
SC = 1 / .717; B = json.load(open(SRC + "/bones.json")); I = {b["n"]: i for i, b in enumerate(B)}
T = np.array([[0, -1, 0], [0, 0, 1.], [-1, 0, 0]])           # film (ahead, left, up) to Roblox (right, up, back)
S = np.array([[1, 0, 0], [0, 0, -1.], [0, 1, 0]])            # Roblox to Blender
rest = np.array([T @ np.array(b["h"]) * SC for b in B]); pos = rest.copy(); rot = np.tile(np.eye(3), (len(B), 1, 1))
for line in open(TXT):
    q = line.split()
    if line.startswith("M ") and q[1] == LABEL:
        v = np.array(q[3:], float); pos[I[q[2]]] = v[:3]; rot[I[q[2]]] = v[3:].reshape(3, 3).T
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
for g in ("body", "wings", "ends"):
    z = np.load(f"{SRC}/{g}.npz"); P = z["P"] @ T.T * SC; N = z["N"] @ T.T; k, w = z["k"], z["w"]
    if BARE:
        top = k[np.arange(len(k)), w.argmax(1)]; off = np.array([n in ("Head", "Jaw", "Neck6", "Neck5", "Neck4") or B[i]["p"] in ("Head", "Jaw", "Neck6", "Neck5", "Neck4") for i, n in enumerate(b["n"] for b in B)])[top].reshape(-1, 3).any(1); P = P.copy(); P[np.repeat(off, 3)] = rest[I["Chest"]]; k = k.copy(); k[np.repeat(off, 3)] = I["Chest"]
    Q = np.einsum("nj,njk->nk", w, np.einsum("njab,njb->nja", rot[k], P[:, None] - rest[k]) + pos[k]) @ S.T
    M = np.einsum("nj,njk->nk", w, np.einsum("njab,nb->nja", rot[k], N)) @ S.T; M /= np.linalg.norm(M, axis=1, keepdims=True) + 1e-9
    n = len(Q) // 3; me = bpy.data.meshes.new(g); me.from_pydata(Q.tolist(), [], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(n)])
    uv = z["UV"].copy(); uv[:, 1] = 1 - uv[:, 1]; me.uv_layers.new().data.foreach_set("uv", uv[np.array([l.vertex_index for l in me.loops])].ravel().astype("f4")); me.normals_split_custom_set_from_vertices(M.tolist())
    o = bpy.data.objects.new(g, me); sc.collection.objects.link(o)
    m = bpy.data.materials.new(g); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{SRC}/{g}.png"); nt.links.new(t.outputs[0], b.inputs["Base Color"])
    e = nt.nodes.new("ShaderNodeTexImage"); e.image = bpy.data.images.load(f"{SRC}/{g}_glow.png"); e.image.colorspace_settings.name = "Non-Color"; x = nt.nodes.new("ShaderNodeMath"); x.operation = "MULTIPLY"; x.inputs[1].default_value = LIGHT
    nt.links.new(e.outputs[0], x.inputs[0]); nt.links.new(x.outputs[0], b.inputs["Emission Strength"]); nt.links.new(t.outputs[0], b.inputs["Emission Color"]); b.inputs["Roughness"].default_value = .7; b.inputs["Specular IOR Level"].default_value = .25; me.materials.append(m)
def plain(name, col, rough=.9):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; return m
rng = np.random.default_rng(3); g = 90; xs = np.linspace(-260, 260, g); hh = sum(a * np.sin(xs[:, None] * f + p) * np.cos(xs[None] * f * .8 + 2 * p) for a, f, p in ((.25, .05, 1), (.15, .13, 2), (.08, .3, 4))) + rng.normal(0, .03, (g, g))
me = bpy.data.meshes.new("snow"); me.from_pydata([(xs[i], xs[j], hh[i, j] * .4 - .12) for i in range(g) for j in range(g)], [], [(i * g + j, i * g + g + j, i * g + g + j + 1, i * g + j + 1) for i in range(g - 1) for j in range(g - 1)]); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); me.materials.append(plain("snow", (.62, .66, .74))); sc.collection.objects.link(bpy.data.objects.new("snow", me))
def man(x, y):  # somebody as tall as a player: 5.4 studs
    m = plain("man", (.035, .035, .045))
    for a, b, r in (((-.45, 0, 0), (-.35, 0, 2.5), .36), ((.45, 0, 0), (.35, 0, 2.5), .36), ((0, 0, 2.5), (0, 0, 4.1), .72), ((-1.0, 0, 2.3), (-.8, 0, 4.1), .27), ((1.0, 0, 2.3), (.8, 0, 4.1), .27), ((0, 0, 4.85), (0, 0, 4.9), .55)):
        a, b = Vector(a), Vector(b); d = b - a; bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d.length + r, location=Vector((x, y, 0)) + (a + b) / 2); o = bpy.context.object; o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); o.data.materials.append(m)
def lump(x, y, z, size, mat, turn=(0, 0, 0)): bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=.5, location=(x, y, z), rotation=turn); o = bpy.context.object; o.scale = size; o.data.materials.append(mat); bpy.ops.object.shade_smooth()
SNOW, HOLLOW = plain("lumps", (.62, .66, .74)), plain("hollow", (.46, .5, .59))
for line in open(TXT):  # the hollows his paws left and the snow pushed up round them, as DrakePoses lays them; the puff of a fresh one stands for its particles
    q = line.split()
    if line.startswith("P ") and q[1] == LABEL:
        x, y, paw, age = float(q[2]), -float(q[3]), int(q[4]), int(q[5]) / 60; wide = 6.2 if paw <= 2 else 5.4
        if age > 11: continue
        bpy.ops.mesh.primitive_cylinder_add(radius=wide / 2, depth=.12, location=(x, y, .05)); bpy.context.object.data.materials.append(HOLLOW)
        for n in range(6):
            way = n * math.pi / 3 + paw; big = .7 + .5 * ((y * 7 + n * 3.3) % 1); lump(x + math.cos(way) * wide * .52, y - math.sin(way) * wide * .52, .05, (4.2 * big, 1.9 * big, 1.3 * big), SNOW, (.25, .1, way + math.pi / 2))
        if age < .5:
            for n in range(46): way, out, up = rng.uniform(0, 6.28), wide * (.5 + rng.uniform(0, 2.6) * age), rng.uniform(0, 1) * (1.2 + 9 * age * (1 - age)); r = rng.uniform(.06, .2); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r, location=(x + math.cos(way) * out, y + math.sin(way) * out, .1 + up)); bpy.context.object.data.materials.append(SNOW)
man(-13, 56)
cams = {"front": ((-66, 88, 15), (3, 10, 15.5), 36), "side": ((-128, 58, 11), (-4, 2, 20), 31), "behind": ((-70, -78, 17), (-2, 4, 15), 33), "tails": ((-150, -66, 24), (0, -26, 30), 27.5), "near": ((-36, 74, 11), (1, 27, 15), 44)}
hd = S @ pos[I["Head"]]; cams["face"] = (tuple(hd + np.array([-27, 27, 3.])), tuple(hd + np.array([1.5, 2, -1.5])), 42)
c, t, lens = cams[CAM]; cd = bpy.data.cameras.new("c"); cd.lens = lens; co = bpy.data.objects.new("c", cd); co.location = c; co.rotation_euler = (Vector(t) - Vector(c)).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(co); sc.camera = co
l = bpy.data.lights.new("sun", "SUN"); l.energy = 3.2; l.color = (1, .83, .66); l.angle = .03; lo = bpy.data.objects.new("sun", l); lo.rotation_euler = (math.radians(58), 0, math.radians(-118 + 180)); sc.collection.objects.link(lo)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"]; bg.inputs[0].default_value = (.36, .44, .58, 1); bg.inputs[1].default_value = .75
sc.render.engine = "CYCLES"; sc.cycles.samples = SMP; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.render.resolution_x, sc.render.resolution_y = W, H; sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"
sc.render.image_settings.file_format = "JPEG" if OUT.endswith("jpg") else "PNG"; sc.render.filepath = OUT; bpy.ops.render.render(write_still=True)
