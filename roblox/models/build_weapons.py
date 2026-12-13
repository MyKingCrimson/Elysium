# Elysium: Ringbearers - starter weapon models.
# Run inside Blender (Scripting tab > Text Editor > Run Script). Writes
# Dagger/Sword/Spear/Greataxe .fbx to ~/Documents/Elysium/weapons.
import bpy, os, math

out_dir = os.path.join(os.path.expanduser("~"), "Documents", "Elysium", "weapons")
os.makedirs(out_dir, exist_ok=True)

scn = bpy.data.scenes.get("Weapons") or bpy.data.scenes.new("Weapons")
bpy.context.window.scene = scn
for o in list(scn.objects):
    bpy.data.objects.remove(o, do_unlink=True)

def mat(name, rgb, metal=0.0, rough=0.5):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*rgb, 1)
    return m

STEEL = mat("Steel", (0.72, 0.74, 0.78), 0.9, 0.3)
DARK = mat("DarkSteel", (0.25, 0.26, 0.3), 0.8, 0.4)
LEATHER = mat("Leather", (0.28, 0.16, 0.08), 0.0, 0.8)
WOOD = mat("Wood", (0.42, 0.27, 0.13), 0.0, 0.7)
GOLD = mat("Brass", (0.8, 0.6, 0.25), 0.9, 0.35)

def mesh_from(name, verts, faces, m, coll):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(m)
    coll.objects.link(ob)
    return ob

def box(name, size, loc, m, coll):
    sx, sy, sz = [s / 2 for s in size]
    v = [(x * sx + loc[0], y * sy + loc[1], z * sz + loc[2]) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return mesh_from(name, v, f, m, coll)

def cyl(name, r, length, z0, m, coll, seg=8):
    v = []
    for z in (z0, z0 + length):
        for i in range(seg):
            a = 2 * math.pi * i / seg
            v.append((r * math.cos(a), r * math.sin(a), z))
    f = [tuple(range(seg))[::-1], tuple(range(seg, 2 * seg))]
    for i in range(seg):
        j = (i + 1) % seg
        f.append((i, j, seg + j, seg + i))
    return mesh_from(name, v, f, m, coll)

def blade(name, width, thick, length, z0, tip, m, coll, taper=1.0):
    w, t = width / 2, thick / 2
    w2 = w * taper
    v = [(-w, 0, z0), (0, t, z0), (w, 0, z0), (0, -t, z0),
         (-w2, 0, z0 + length), (0, t, z0 + length), (w2, 0, z0 + length), (0, -t, z0 + length),
         (0, 0, z0 + length + tip)]
    f = [(0, 3, 2, 1)]
    for i in range(4):
        j = (i + 1) % 4
        f.append((i, j, j + 4, i + 4))
        f.append((i + 4, j + 4, 8))
    return mesh_from(name, v, f, m, coll)

def new_coll(n):
    c = bpy.data.collections.new(n)
    scn.collection.children.link(c)
    return c

made = {}
# Origin = grip point, blade/head along +Z, 1 unit = 1 stud.
c = new_coll("Dagger")
cyl("Dagger_Handle", 0.08, 0.5, -0.3, LEATHER, c)
box("Dagger_Guard", (0.45, 0.1, 0.08), (0, 0, 0.24), GOLD, c)
blade("Dagger_Blade", 0.2, 0.05, 0.85, 0.28, 0.25, STEEL, c, taper=0.8)
box("Dagger_Pommel", (0.14, 0.14, 0.1), (0, 0, -0.33), GOLD, c)
made["Dagger"] = c

c = new_coll("Sword")
cyl("Sword_Handle", 0.09, 0.9, -0.5, LEATHER, c)
box("Sword_Guard", (0.9, 0.14, 0.12), (0, 0, 0.44), DARK, c)
blade("Sword_Blade", 0.28, 0.06, 2.6, 0.5, 0.35, STEEL, c, taper=0.85)
box("Sword_Pommel", (0.18, 0.18, 0.16), (0, 0, -0.55), DARK, c)
made["Sword"] = c

c = new_coll("Spear")
cyl("Spear_Shaft", 0.08, 7.0, -2.5, WOOD, c)
blade("Spear_Head", 0.32, 0.07, 0.5, 4.5, 0.7, STEEL, c, taper=1.0)
cyl("Spear_Collar", 0.11, 0.25, 4.3, DARK, c)
cyl("Spear_Butt", 0.1, 0.2, -2.65, DARK, c)
made["Spear"] = c

c = new_coll("Greataxe")
cyl("Greataxe_Haft", 0.11, 5.6, -1.6, WOOD, c)
box("Greataxe_Socket", (0.36, 0.36, 0.7), (0, 0, 3.55), DARK, c)
def bit(name, side):
    s = side
    v = [(s * 0.18, -0.06, 3.15), (s * 0.18, 0.06, 3.15), (s * 0.18, -0.06, 3.95), (s * 0.18, 0.06, 3.95),
         (s * 1.25, -0.015, 2.7), (s * 1.25, 0.015, 2.7), (s * 1.25, -0.015, 4.4), (s * 1.25, 0.015, 4.4)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    if side < 0:
        f = [tuple(reversed(x)) for x in f]
    return mesh_from(name, v, f, STEEL, c)
bit("Greataxe_BitR", 1)
bit("Greataxe_BitL", -1)
cyl("Greataxe_Spike", 0.07, 0.5, 3.9, DARK, c)
box("Greataxe_Wrap", (0.26, 0.26, 0.8), (0, 0, -0.3), LEATHER, c)
made["Greataxe"] = c

for i, (n, c) in enumerate(made.items()):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in c.objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = c.objects[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(out_dir, n + ".fbx"), use_selection=True,
                             apply_unit_scale=True, axis_forward='-Z', axis_up='Y',
                             object_types={'MESH'}, mesh_smooth_type='FACE')
    for ob in c.objects:
        ob.location.x = i * 3.0
