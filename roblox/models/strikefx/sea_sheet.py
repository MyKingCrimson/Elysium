"""The water of a sea strike: one skinned sheet, thin and wide, with pointed ends and a torn trailing edge.
Usage: python3 roblox/models/strikefx/sea_sheet.py   -> out/combo/SeaStrikeSheet.fbx, sheet.json (for the viewer)
Space (Studio's): +X toward its head, +Z toward its torn edge, +Y through its thickness; 1 unit = 1 stud, lying flat, centre at the origin.
Bones: "S<along 1..9>_<across 1..5>" on an even grid, none with a parent: StrikeCombos places each one."""
import json, os
import bpy
import numpy as np
from mathutils import noise, Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out', 'combo'); os.makedirs(OUT, exist_ok=True)
LONG, WIDE, ALONG, ACROSS, NX, NZ = 8., 2., 9, 5, 44, 9
STUDIO_SCALE = 0.01
n = lambda x, y, s: noise.noise(Vector((x, y, s)))

def outline(s):
    """Half widths of the clean and the torn side at s (0 tail, 1 head)."""
    full = np.clip(np.sin(np.pi * np.clip(s * .80 + .02, 0, 1)), 0, 1) ** .62   # a point at the tail, a ragged lip at the head
    tear = .80 + .55 * n(s * 9, 0, 3.) + .38 * n(s * 23, 0, 8.)
    tear += (.86 - tear) * np.clip((s - .72) / .2, 0, 1) # no spikes at the head
    return full * (.95 + .10 * n(s * 5, 0, 1.)), full * np.clip(tear, .32, 1.12)

verts, uv = [], []
for side in (1, -1):
    for i in range(NX + 1):
        s = i / NX; a, b = outline(s)
        for j in range(NZ + 1):
            w = j / NZ * 2 - 1; z = (a if w < 0 else b) * w * WIDE / 2
            x = (s - .5) * LONG + .22 * n(w * 4, s * 3, 5.) * (0 < i < NX) - (.5 * abs(n(w * 5, 0, 2.)) + .5 * w * w) * max(0, s - .8) / .2
            thick = .25 * (1 - abs(w) ** 2.6) * np.sin(np.pi * np.clip(s * .95 + .02, 0, 1)) ** .5 * (1 + .75 * n(s * 5, w * 1.3, 11.)) + .008
            y = side * thick + .10 * n(s * 4, w * 1.5, 17.) * (1 - abs(w))
            verts.append((x, y, z)); uv.append((s, 1 - (z / WIDE * .86 + .5)))
row = NZ + 1; half = (NX + 1) * row; faces = []
for i in range(NX):
    for j in range(NZ):
        a, b, c, d = i * row + j, (i + 1) * row + j, (i + 1) * row + j + 1, i * row + j + 1
        faces += [(a, c, b), (a, d, c)] if (i + j) % 2 else [(a, d, b), (d, c, b)]
        a, b, c, d = (k + half for k in (a, b, c, d)); faces += [(a, b, c), (a, c, d)]
    for j in (0, NZ):                                    # close the rims
        a, b = i * row + j, (i + 1) * row + j; q = [(a, b, b + half), (a, b + half, a + half)]
        faces += q if j == 0 else [f[::-1] for f in q]
V = np.array(verts)
names = ['S%d_%d' % (i + 1, j + 1) for i in range(ALONG) for j in range(ACROSS)]
rest = np.array([((i / (ALONG - 1) - .5) * LONG, 0, (j / (ACROSS - 1) - .5) * WIDE) for i in range(ALONG) for j in range(ACROSS)])
W = np.zeros((len(V), len(names)))
for k, (x, _, z) in enumerate(V):
    s, w = np.clip(x / LONG + .5, 0, 1) * (ALONG - 1), np.clip(z / WIDE + .5, 0, 1) * (ACROSS - 1)
    i, j = min(int(s), ALONG - 2), min(int(w), ACROSS - 2); p, q = s - i, w - j
    for a, b, m in ((0, 0, (1 - p) * (1 - q)), (1, 0, p * (1 - q)), (0, 1, (1 - p) * q), (1, 1, p * q)): W[k, (i + a) * ACROSS + j + b] += m
W[W < .01] = 0; W /= W.sum(1, keepdims=True); assert (W > 0).sum(1).max() <= 4

bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new('SeaStrikeSheet'); me.from_pydata([(-x, z, y) for x, y, z in V], [], faces); me.update()
ob = bpy.data.objects.new('SeaStrikeSheet', me); bpy.context.scene.collection.objects.link(ob)
layer = me.uv_layers.new(name='UV')
for l in me.loops: layer.data[l.index].uv = uv[l.vertex_index]
for p in me.polygons: p.use_smooth = True
data = bpy.data.armatures.new('SeaStrikeSheetRig'); arm = bpy.data.objects.new('SeaStrikeSheetRig', data); bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm; arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
for name, (x, y, z) in zip(names, rest):
    b = data.edit_bones.new(name); b.head = (-x, z, y); b.tail = (-x, z, y + .15)
bpy.ops.object.mode_set(mode='OBJECT')
for k, name in enumerate(names):
    g = ob.vertex_groups.new(name=name)
    for i in np.nonzero(W[:, k])[0]: g.add([int(i)], float(W[i, k]), 'REPLACE')
ob.parent = arm; ob.modifiers.new('Rig', 'ARMATURE').object = arm; ob.select_set(True)
# the winding must look outward
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT'); arm.select_set(True)
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, 'SeaStrikeSheet.fbx'), use_selection=True, add_leaf_bones=False, bake_anim=False, global_scale=STUDIO_SCALE, mesh_smooth_type='FACE')
N = np.array([(-q.vector.x, q.vector.z, q.vector.y) for q in me.vertex_normals]); order = np.argsort(-W, 1)[:, :4]
json.dump({'SeaStrikeSheet': {'v': V.round(4).tolist(), 'n': N.round(3).tolist(), 'uv': np.round(uv, 4).tolist(), 'f': [list(p.vertices) for p in me.polygons], 'j': order.tolist(),
           'w': np.take_along_axis(W, order, 1).round(4).tolist(), 'bones': names, 'rest': rest.round(4).tolist()}}, open(os.path.join(OUT, 'sheet.json'), 'w'))
up = N[:half][:, 1].mean(); print(len(me.polygons), 'triangles', V.min(0).round(2), V.max(0).round(2), 'top looks up:', round(up, 2))
