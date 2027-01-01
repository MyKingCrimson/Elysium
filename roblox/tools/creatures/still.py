"""python3 still.py MOMENTS.txt LABEL OUT W H SAMPLES ex,ey,ez ax,ay,az LENS FOLDER FILE[+PICTURE] ...   A still of a creature's game model (its FBX files with their bones) at a moment a test wrote:
lines "K|S label [set] bone x y z and nine numbers of the turn", places in studs; S lines already have the pivot taken off. Eye and aim in studs: right, ahead, up. Cycles."""
import bpy, sys, math, re, pathlib
import numpy as np
from mathutils import Matrix, Vector
TXT, LABEL, OUT, W, H, SMP, EYE, AIM, LENS, DIR = *sys.argv[1:4], *map(int, sys.argv[4:7]), *[Vector(map(float, a.split(","))) for a in sys.argv[7:9]], float(sys.argv[9]), pathlib.Path(sys.argv[10])
M, T = np.array([[-1, 0, 0], [0, 0, 1.], [0, 1, 0]]), {}                       # Roblox to Blender as the FBX files have it
for line in open(TXT):
    q = line.split()
    if q and q[0] in "KS" and len(q[0]) == 1 and q[1] == LABEL and (q[0] == "K" or q[2] == "body"):
        v = np.array(q[-12:], float); T[q[-13]] = (v[:3], v[3:].reshape(3, 3), q[0])
home = np.zeros(3)
if "Body" in T: home = np.array([l.split()[-12:-9] for l in open(TXT) if l.startswith("S ") and " body Body " in l], float)[0] * [1, 1, 1]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
for name in sys.argv[11:]:
    f, pic = (name.split("+") + [None])[:2]; old = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=str(DIR / (f + ".fbx")))
    new = [o for o in bpy.data.objects if o not in old]; rig = next(o for o in new if o.type == "ARMATURE"); o = next(o for o in new if o.type == "MESH")
    rest = {b.name: np.array(rig.matrix_world @ b.head_local) * 100 for b in rig.data.bones}; P = np.array([o.matrix_world @ v.co for v in o.data.vertices]) * 100; Q, sum_ = np.zeros_like(P), np.zeros(len(P)); G = [g.name for g in o.vertex_groups]; A = {}
    for i, v in enumerate(o.data.vertices):
        for g in v.groups: A.setdefault(G[g.group], []).append((i, g.weight))
    for bone, list_ in A.items():
        idx, w = np.array([a for a, _ in list_]), np.array([b for _, b in list_]); pos, rot, how = T.get(bone, T.get("Body") or T["Hips"]); R = M @ rot @ M.T
        p = (P[idx] - (rest[bone] if how == "K" else 0)) @ R.T + M @ (pos - home); Q[idx] += p * w[:, None]; sum_[idx] += w
    Q /= np.maximum(sum_, 1e-6)[:, None]
    o.modifiers.clear(); o.parent = None; o.matrix_world = Matrix.Identity(4); o.data.vertices.foreach_set("co", Q.ravel()); o.data.update(); bpy.data.objects.remove(rig)
    m = bpy.data.materials.new(f); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .8; b.inputs["Specular IOR Level"].default_value = .25
    if pic: t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(pic if pic.startswith("/") else str(DIR / (pic + ".png"))); m.node_tree.links.new(t.outputs[0], b.inputs["Base Color"])
    o.data.materials.clear(); o.data.materials.append(m)
    for q in o.data.polygons: q.material_index = 0
def plain(name, col): m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = .95; return m
def man(x, y):                                                               # somebody as tall as a player: 5.4 studs
    m = plain("man", (.03, .03, .04))
    for a, b, r in (((-.45, 0, 0), (-.35, 0, 2.5), .36), ((.45, 0, 0), (.35, 0, 2.5), .36), ((0, 0, 2.5), (0, 0, 4.1), .72), ((-1.0, 0, 2.3), (-.8, 0, 4.1), .27), ((1.0, 0, 2.3), (.8, 0, 4.1), .27), ((0, 0, 4.85), (0, 0, 4.9), .55)):
        a, b = Vector(a), Vector(b); d = b - a; bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d.length + r, location=Vector((x, y, 0)) + (a + b) / 2); o = bpy.context.object; o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); o.data.materials.append(m)
far = (EYE - AIM).length
# what flies at that moment (lines "D label kind x y z age strength size", boulder/test.luau shots), with the numbers of BoulderDust
rng = np.random.default_rng(5); stone = plain("stone", (.13, .12, .11)); PUFF = pathlib.Path(__file__).resolve().parents[2] / "models/strikefx/out/dust_puff.png"
def cloud(at, size, alpha):
    bpy.ops.mesh.primitive_plane_add(size=size, location=at); o = bpy.context.object; o.rotation_euler = (EYE - Vector(at)).to_track_quat("Z", "Y").to_euler(); o.visible_shadow = False
    m = bpy.data.materials.new("dust"); m.use_nodes = True; n, k = m.node_tree.nodes, m.node_tree.links; b = n["Principled BSDF"]; b.inputs["Base Color"].default_value = (.34, .31, .27, 1); b.inputs["Roughness"].default_value = 1
    i = n.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(str(PUFF), check_existing=True); x = n.new("ShaderNodeMath"); x.operation = "MULTIPLY"; x.inputs[1].default_value = alpha; k.new(i.outputs["Alpha"], x.inputs[0]); k.new(x.outputs[0], b.inputs["Alpha"]); o.data.materials.append(m)
for line in open(TXT):
    q = line.split()
    if q and q[0] == "F" and len(q) == 4: p = M @ (np.array(q[1:], float) - home); bpy.ops.mesh.primitive_cylinder_add(radius=2.2, depth=.12, location=p); bpy.context.object.data.materials.append(bpy.data.materials.get("mark") or plain("mark", (.75, .68, .5)))   # a spot somebody marked on the ground
    if len(q) != 9 or q[0] != "D" or q[1] != LABEL: continue
    at, age, strong, size = M @ (np.array(q[3:6], float) - home), *map(float, q[6:9])
    for i in range(round((16 if q[2] == "shed" else 16) * strong)):
        side, life = rng.uniform(-7, 7, 2) * size, rng.uniform(1, 1.7)
        if q[2] == "shed":
            z = at[2] - rng.uniform(1, 6) * age - 22.5 * age * age
            if z > .2 and age < life: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=(2 - 1.1 * age / life) * size * rng.uniform(.35, .65), location=(at[0] + side[0], at[1] + side[1], z), rotation=rng.uniform(0, 6, 3)); bpy.context.object.data.materials.append(stone)
            if i < 6: cloud((at[0] + side[0], at[1] + side[1], at[2] - 3 * age - 3 * age * age), (2 + 5 * min(1, age / 1.4)) * size, .3 * max(0, 1 - age / 1.5))
        else:
            life, go, way = rng.uniform(1.1, 2.2), rng.uniform(5, 15) / 2.4 * (1 - math.exp(-2.4 * age)) + 3.5 * strong, rng.uniform(0, 6.3)
            if age < life: cloud((at[0] + go * math.cos(way), at[1] + go * math.sin(way), at[2] + .6 + go * .2 + age * age), (4 + 9 * age / life) * strong, .45 * (1 - age / life))
if "Body" in T: man(AIM.x + far * .42, AIM.y - far * .1)
bpy.ops.mesh.primitive_plane_add(size=far * 30); bpy.context.object.data.materials.append(plain("ground", (.20, .19, .16)))
cd = bpy.data.cameras.new("c"); cd.lens = LENS; cd.clip_end = 1e4; co = bpy.data.objects.new("c", cd); co.location = EYE; co.rotation_euler = (AIM - EYE).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(co); sc.camera = co
l = bpy.data.lights.new("sun", "SUN"); l.energy = 3.4; l.color = (1, .85, .68); l.angle = .04; lo = bpy.data.objects.new("sun", l); lo.rotation_euler = (math.radians(50), 0, math.radians(35)); sc.collection.objects.link(lo)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.38, .44, .54, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
sc.render.engine = "CYCLES"; sc.cycles.samples = SMP; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.cycles.transparent_max_bounces = 48; sc.render.resolution_x, sc.render.resolution_y = W, H; sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"
sc.render.image_settings.file_format = "PNG"; sc.render.filepath = OUT; bpy.ops.render.render(write_still=True)
