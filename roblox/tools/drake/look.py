"""python3 look.py FOLDER OUT.jpg [PICTURES] [Mid | Far]   Draws the very FBX files that go to Studio, with the pictures inside them, or with PICTURES/Drake_<Mesh>_<Map>_turned.png. Look at this before any import: stills.py draws the film's model, not the files."""
import bpy, sys
from mathutils import Vector
D, OUT = sys.argv[1], sys.argv[2]; rest = sys.argv[3:]; detail = next((a for a in rest if a in ("Mid", "Far")), ""); pics = next((a for a in rest if a not in ("Mid", "Far")), None)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
for n in ("Body", "Wings", "Ends"): bpy.ops.import_scene.fbx(filepath=f"{D}/Drake_{n}{detail}.fbx")
if pics:
    for m in bpy.data.materials:
        for x in m.node_tree.nodes if m.node_tree else []:
            if x.type == "TEX_IMAGE":
                data = x.image.colorspace_settings.name; x.image = bpy.data.images.load(f"{pics}/{x.image.name.split('.')[0]}_turned.png"); x.image.colorspace_settings.name = data
P = [o.matrix_world @ Vector(c) for o in bpy.data.objects if o.type == "MESH" for c in o.bound_box]; lo, hi = (Vector([f(p[i] for p in P) for i in range(3)]) for f in (min, max)); c, L = (lo + hi) / 2, (hi - lo).length
cd = bpy.data.cameras.new("c"); cd.clip_end, cd.lens = L * 9, 50; o = bpy.data.objects.new("c", cd); o.location = c + Vector((-1.0, -.72, .2)) * L; o.rotation_euler = (c - o.location).to_track_quat("-Z", "Y").to_euler(); S.collection.objects.link(o); S.camera = o
l = bpy.data.lights.new("s", "SUN"); l.energy = 3; q = bpy.data.objects.new("s", l); q.rotation_euler = (.8, 0, -.9); S.collection.objects.link(q)
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .6, .7, 1)
S.render.engine = "CYCLES"; S.cycles.samples = 24; S.cycles.use_denoising = True; S.render.resolution_x, S.render.resolution_y = 1120, 630; S.view_settings.view_transform = "AgX"; S.render.image_settings.file_format = "JPEG"; S.render.filepath = OUT; bpy.ops.render.render(write_still=True)
