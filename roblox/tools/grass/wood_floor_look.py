"""A plain test picture of a wood's floor: true ground, trunks as posts, the plants of wood_floor.py. Only to judge the floor.
  python wood_floor_look.py <five-woods folder> <plants folder> <things.json> <out.png> <Wood> [width] [samples]"""
import json, math, os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, numpy as np
from mathutils import Matrix, Vector
src, plants, things, out, wood = sys.argv[1:6]; W = int(sys.argv[6]) if len(sys.argv) > 6 else 900; SPP = int(sys.argv[7]) if len(sys.argv) > 7 else 24
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
g = np.load(f"{src}/src/ground-{wood}.npz"); n = 268; x0, z0 = float(g["x0"]), float(g["z0"]); H, D, MO = g["height"], g["path_distance"], g["moss"]; ex, ez = map(float, g["eye"]); lx, lz, lu = map(float, g["look"])
from wood_floor import EYES
if wood in EYES: ex, ez, lx, lz = EYES[wood]
hg = lambda x, z: float(H[int(round((x - x0) / 3)), int(round((z - z0) / 3))])
FL = dict(Hollow=("f_needle", "f_moss"), Elven=("f_moss", "f_litter"), Golden=("f_litter", "f_moss"), Working=("f_litter", "f_moss"), Vine=("f_wine", "f_moss"))[wood]
SUN = dict(Hollow=(.50, -.56, -.55), Elven=(.55, -.62, -.30), Golden=(.35, -.52, .62), Working=(.62, -.55, -.20), Vine=(.55, -.55, .30))[wood]
FILL = dict(Hollow=(.425, .425, .46), Elven=(.389, .472, .448), Golden=(.448, .425, .389), Working=(.413, .437, .484), Vine=(.437, .425, .448))[wood]
def mat(name, pics=None, col=(1, 1, 1)):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes.new, nt.links.new; b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = 1; b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Specular IOR Level"].default_value = .1
    at = N("ShaderNodeVertexColor")
    def mix(f, a, c, mode="MIX"):
        q = N("ShaderNodeMix"); q.data_type = "RGBA"; q.blend_type = mode
        if f is None: q.inputs[0].default_value = 1
        else: L(f, q.inputs[0])
        L(a, q.inputs[6]); L(c, q.inputs[7]); return q.outputs[2]
    if pics:
        at.layer_name = "W"; s = N("ShaderNodeSeparateColor"); L(at.outputs[0], s.inputs[0]); tc = N("ShaderNodeTexCoord"); mp = N("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (.055,) * 3; L(tc.outputs["Object"], mp.inputs[0]); c = None
        for i, p in enumerate(pics):
            t = N("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{src}/src/{p}.png"); L(mp.outputs[0], t.inputs[0]); c = t.outputs[0] if c is None else mix(s.outputs[i - 1], c, t.outputs[0])
        L(c, b.inputs["Base Color"]); L(c, b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = .43
    return m
i, j = np.meshgrid(np.arange(n), np.arange(n), indexing="ij"); V = np.stack([x0 + i * 3 - ex, -(z0 + j * 3 - ez), H], -1).reshape(-1, 3)
i, j = i[:-1, :-1].ravel(), j[:-1, :-1].ravel(); k = i * n + j; me = bpy.data.meshes.new("g"); me.from_pydata(V.tolist(), [], np.stack([k, k + 1, k + n + 1, k + n], 1).tolist()); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
PW = np.clip(1 - (D - 1.2) / 4.5, 0, 1); ca = me.color_attributes.new("W", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.stack([MO * (1 - PW), PW, PW * 0, PW * 0 + 1], -1).reshape(-1).astype("f4")); me.materials.append(mat("ground", (*FL, "f_path"))); o = bpy.data.objects.new("g", me); sc.collection.objects.link(o)
bark = mat("bark", col=(.09, .065, .05)); stone = mat("stone", col=(.22, .21, .18))
bpy.ops.mesh.primitive_cylinder_add(vertices=12); cyl = bpy.context.object.data; bpy.ops.mesh.primitive_cube_add(); cube = bpy.context.object.data; bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3); ball = bpy.context.object.data
for ob in list(sc.collection.objects)[-3:]: bpy.data.objects.remove(ob)
for t in json.load(open(things))[wood] + [["Trunk", "", x, 0, z, 0, 80, 0, 0] for k_, x, z, s, r in json.load(open(f"{src}/src/plan-{wood}.json"))["added"]]:
    K, x, z = t[0], t[2], t[4]; d = math.hypot(x - ex, z - ez)
    if d > 190 or d < 6 or K not in ("Trunk", "Stone", "Wall", "Stump", "Ring") or t[1] == "HeadRest": continue
    a, h, c = (1.6, 80, 1.6) if K == "Trunk" else (t[5] * .3, 3, t[5] * .3) if K == "Stump" else (t[5] / 2, t[6], t[7] / 2)
    q = (cyl if K in ("Trunk", "Stump") else ball if K == "Stone" else cube).copy(); q.materials.clear(); q.materials.append(bark if K in ("Trunk", "Stump", "Ring") else stone); ob = bpy.data.objects.new(K, q); sc.collection.objects.link(ob)
    if K == "Ring": h = 2
    ob.matrix_world = Matrix.Translation((x - ex, -(z - ez), hg(x, z) + h / 2 - .5)) @ Matrix.Rotation(t[8], 4, "Z") @ Matrix.Diagonal((a, c, h / 2, 1))
exec(open(f"{plants}/plants.py").read()); add_floor(plants, wood, ex, ez, FILL)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.location = (0, 0, hg(ex, ez) + 6.2); cam.rotation_euler = (Vector((lx - ex, -(lz - ez), hg(lx, lz) + lu * .35)) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.angle = math.radians(60); cam.data.clip_end = 900
s = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sc.collection.objects.link(s); s.data.energy = 3.6; s.data.color = (1, .86, .66); s.data.angle = .05; s.rotation_euler = Vector((SUN[0], -SUN[2], SUN[1])).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.42, .50, .46, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .05
sc.view_settings.view_transform = "Standard"; sc.render.engine = "CYCLES"; c = sc.cycles; c.device, c.samples, c.use_denoising, c.max_bounces = "CPU", SPP, True, 3
sc.render.resolution_x, sc.render.resolution_y, sc.render.filepath = W, int(W * 9 / 16), out; bpy.ops.render.render(write_still=True)
