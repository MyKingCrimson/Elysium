"""Render preview pictures of the built map with Blender's Cycles (bpy), from dump_parts.luau output.

    python3 roblox/map/tools/render_blender.py parts.txt out_dir name:cx,cy,cz:tx,ty,tz:lens [name:...]

Each view is name:camera position:target:lens(mm). Needs the bpy package (pip install bpy).
Sun, sky and soft shadows only roughly match Roblox's Future lighting; it is a preview.
"""
import sys
import math
import numpy as np
import bpy

src, out_dir = sys.argv[1], sys.argv[2]
views = sys.argv[3:]

BOX = np.array([[-1, -1, -1], [1, -1, -1], [1, 1, -1], [-1, 1, -1], [-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]]) * 0.5
BOX_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (3, 7, 6, 2), (0, 4, 7, 3), (1, 2, 6, 5)]
WED = np.array([[-1, -1, 1], [1, -1, 1], [-1, 1, 1], [1, 1, 1], [-1, -1, -1], [1, -1, -1]]) * 0.5
WED_F = [(0, 1, 3, 2), (0, 4, 5, 1), (2, 3, 5, 4), (0, 2, 4), (1, 5, 3)]
# a Roblox cylinder runs along its X axis: a 12-sided prism
_a = np.linspace(0, 2 * np.pi, 13)[:-1]
CYL = np.array([[sx, np.cos(t) * 0.5, np.sin(t) * 0.5] for sx in (-0.5, 0.5) for t in _a])
CYL_F = [tuple(range(11, -1, -1)), tuple(range(12, 24))] + [(k, (k + 1) % 12, 12 + (k + 1) % 12, 12 + k) for k in range(12)]

groups = {"solid": ([], [], []), "neon": ([], [], []), "glass": ([], [], []), "water": ([], [], [])}
for line in open(src):
    t = line.split()
    cls, name = t[0], t[1]
    v = list(map(float, t[2:17]))
    pos = np.array(v[0:3])
    Rm = np.array([v[3:6], v[6:9], v[9:12]]).T
    size = np.array(v[12:15])
    col = [(int(c) / 255) ** 2.2 for c in t[17:20]]  # sRGB -> linear
    neon = t[20] == "1"
    transp = float(t[21])
    if name in ("SeaFloor", "WorldBorder"):
        continue
    g = "neon" if neon else ("water" if name in ("Sea", "River") else ("glass" if transp > 0.05 else "solid"))
    if cls == "WedgePart":
        verts, faces = WED * size @ Rm.T + pos, WED_F
    elif cls == "Cylinder":
        d = min(size[1], size[2])
        verts, faces = CYL * np.array([size[0], d, d]) @ Rm.T + pos, CYL_F
    else:
        verts, faces = BOX * size @ Rm.T + pos, BOX_F
    V, F, C = groups[g]
    base = len(V)
    # Roblox is Y-up, Blender is Z-up: (x, y, z) -> (x, -z, y)
    for p in verts:
        V.append((p[0], -p[2], p[1]))
    for fc in faces:
        F.append(tuple(base + i for i in fc))
        C.append(col + [1.0 - transp])

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def material(name, kind):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    if kind == "neon":
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 4.0
        nt.links.new(attr.outputs["Alpha"], bsdf.inputs["Alpha"])
    elif kind == "water":
        bsdf.inputs["Roughness"].default_value = 0.08
        bsdf.inputs["Alpha"].default_value = 0.78
    elif kind == "glass":
        bsdf.inputs["Roughness"].default_value = 0.1
        nt.links.new(attr.outputs["Alpha"], bsdf.inputs["Alpha"])
    return m


for g, (V, F, C) in groups.items():
    if not F:
        continue
    me = bpy.data.meshes.new(g)
    me.from_pydata(V, [], F)
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    cols = np.repeat(np.array(C, dtype=np.float32), [len(f) for f in F], axis=0)
    attr.data.foreach_set("color", cols.ravel())
    ob = bpy.data.objects.new(g, me)
    ob.data.materials.append(material(g, g))
    scene.collection.objects.link(ob)

# sky and sun
world = bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
wn = world.node_tree
sky = wn.nodes.new("ShaderNodeTexSky")
try:
    sky.sky_type = "NISHITA"
except Exception:
    pass
sky.sun_elevation = math.radians(48)
sky.sun_rotation = math.radians(210)
wn.links.new(sky.outputs["Color"], wn.nodes["Background"].inputs["Color"])
wn.nodes["Background"].inputs["Strength"].default_value = 0.22
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = 3.0
sun.angle = math.radians(2.5)
sun.color = (1.0, 0.96, 0.9)
so = bpy.data.objects.new("Sun", sun)
so.rotation_euler = (math.radians(42), 0, math.radians(210))
scene.collection.objects.link(so)

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 3
scene.render.resolution_x = 1600
scene.render.resolution_y = 900
scene.view_settings.view_transform = "Standard"
scene.view_settings.exposure = -1.6


cam_data = bpy.data.cameras.new("Cam")
cam_data.clip_start = 1
cam_data.clip_end = 60000
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam

for v in views:
    name, c, tg, lens = v.split(":")
    cx, cy, cz = map(float, c.split(","))
    tx, ty, tz = map(float, tg.split(","))
    cam.location = (cx, -cz, cy)
    d = np.array([tx - cx, -(tz - cz), ty - cy])
    d /= np.linalg.norm(d)
    cam.rotation_euler = (math.atan2(math.hypot(d[0], d[1]), -d[2]), 0, math.atan2(d[1], d[0]) - math.pi / 2)
    cam_data.lens = float(lens)
    scene.render.filepath = f"{out_dir}/{name}.png"
    bpy.ops.render.render(write_still=True)
    print("rendered", scene.render.filepath, flush=True)
