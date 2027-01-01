"""A sculpted animal as files for Studio. python3 export.py NAME NAME.npz OUT   writes Hunt_<Name>.fbx (near, with its one picture inside), Hunt_<Name>Far.fbx, Hunt_<Name>_Color.png,
Animals.json (sizes, places, bones of every animal written to OUT: what build_animals.py puts into the installer) and <name>_look.npz (points, corners, picture places: for the stills).
The picture's clear parts let the mesh's own Color through (SurfaceAppearance, AlphaMode Overlay), so every rare coat is one colour and no upload. Every mesh carries the bone Root at the spot on the ground under it."""
import bpy, json, sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sculpt as D
B_ = D.beast(sys.argv[1]); SC = B_.unit; HAIR = B_.hair.get("fine", 1) * SC / .737
SIDE, OUT = 1024, Path(sys.argv[3]); OUT.mkdir(parents=True, exist_ok=True)
TURN = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1.]])                        # drawn (x ahead, y left) to Blender as Studio reads it (ahead = -Y)
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.unit_settings.scale_length = 1
z = np.load(sys.argv[2]); NM = [str(n) for n in z["bones"]]; HEAD = z["heads"]; PAR = dict(zip(NM, map(str, z["parents"])))
sets = {d: [z[d + k] for k in "VFWCASN"] for d in ("Near", "Far")}
# one picture for both: unwrapped together
V = np.concatenate([sets["Near"][0], sets["Far"][0]]); n0, f0 = len(sets["Near"][0]), len(sets["Near"][1]); F = np.r_[sets["Near"][1], sets["Far"][1] + n0]
me = bpy.data.meshes.new("u"); me.from_pydata((V @ TURN.T).tolist(), [], F.tolist()); o = bpy.data.objects.new("u", me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=.004); bpy.ops.object.mode_set(mode="OBJECT")
UV = np.zeros(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", UV); UV = UV.reshape(-1, 3, 2)
def normals(V, F, given):
    f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); v = np.zeros_like(V); [np.add.at(v, F[:, i], f) for i in range(3)]; unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
    own = unit(unit(v)[F] * .75 + unit(f)[:, None] * .25); g = given[F]; return np.where(np.linalg.norm(g, axis=-1, keepdims=True) > .5, g, own)
N = np.concatenate([normals(*sets[d][:2], sets[d][6]) for d in sets]); C = np.concatenate([sets[d][3] for d in sets]); A = np.concatenate([sets[d][4] for d in sets])
KIND = np.concatenate([sets[d][5] for d in sets])                            # 1 = skin, 2 = a loose part with its own coat, 0 = painted face by face
def noise(p, seed):                                                          # soft noise from a few lattices
    i = np.floor(p).astype(int); f = p - i; f = f * f * (3 - 2 * f); out = 0
    for c in np.ndindex(2, 2, 2):
        h = np.sin(((i + c) * (127.1, 311.7, 74.7)).sum(1) + seed) * 43758.5453; out = out + (h - np.floor(h)) * np.prod(np.where(c, f, 1 - f), 1)
    return out
im = np.zeros((SIDE, SIDE, 4)); filled = np.zeros((SIDE, SIDE), bool)
for t in range(len(F)):
    u = UV[t] * SIDE - .5; lo = np.maximum(np.floor(u.min(0)).astype(int) - 1, 0); hi = np.minimum(np.ceil(u.max(0)).astype(int) + 2, SIDE); X, Y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1])); d = u[1:] - u[0]; det = d[0, 0] * d[1, 1] - d[0, 1] * d[1, 0]
    if abs(det) < 1e-9: continue
    q = np.stack([X.ravel(), Y.ravel()], 1) - u[0]; b1 = (q[:, 0] * d[1, 1] - q[:, 1] * d[1, 0]) / det; b2 = (q[:, 1] * d[0, 0] - q[:, 0] * d[0, 1]) / det; B = np.stack([1 - b1 - b2, b1, b2], 1); inside = B.min(1) >= -1e-6; near = B.min(1) >= -.6
    use = near & (inside | ~filled[Y.ravel(), X.ravel()])
    if not use.any(): continue
    B = np.clip(B[use], 0, 1); B /= B.sum(1, keepdims=True); p = B @ V[F[t]] / SC
    if KIND[t]:
        n = B @ N[t]; n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9; c, a = B_.coat(p, n, *(("jaw",) if KIND[t] == 2 else ()))
        # hair: fine dark and light strokes that run along the body, over coat and markings alike
        s = noise(p * HAIR * (4, 22, 22), 3) * .6 + noise(p * HAIR * (9, 46, 46), 9) * .4; big = noise(p * HAIR * 1.7, 5); dark = np.clip((.47 - s) * 2.4, 0, 1) * .34 + np.clip(.45 - big, 0, 1) * .28; light = np.clip((s - .58) * 2.6, 0, 1) * .1
        for col, w in ((D.rgb("#1d120b"), dark * (1 - .5 * a)), (D.rgb("#f2dcb8"), light)):
            k = w / np.maximum(w + a * (1 - w), 1e-9); c = c * (1 - k[:, None]) + col * k[:, None]; a = a + w - a * w
    else: c, a = np.tile(C[t], (len(p), 1)) * (.9 + .2 * noise(p * HAIR * 9, 2))[:, None], np.full(len(p), A[t])
    y, x = Y.ravel()[use], X.ravel()[use]; im[y, x] = np.c_[np.clip(c, 0, 255), a * 255]; filled[y, x] |= inside[use]
for _ in range(6):                                                           # the edges run on, so nothing shows through from afar
    have = im.any(2); s = np.zeros_like(im); k = np.zeros((SIDE, SIDE))
    for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)): s += np.roll(im * have[..., None], (dy, dx), (0, 1)); k += np.roll(have, (dy, dx), (0, 1))
    g = ~have & (k > 0); im[g] = s[g] / k[g][:, None]
name = "Hunt_" + B_.name; Image.fromarray(np.flipud(im).round().astype("u1"), "RGBA").save(OUT / f"{name}_Color.png")
m = bpy.data.materials.new(name); m.use_nodes = True; x = m.node_tree.nodes.new("ShaderNodeTexImage"); x.image = bpy.data.images.load(str(OUT / f"{name}_Color.png")); b = m.node_tree.nodes["Principled BSDF"]; m.node_tree.links.new(x.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .9
bpy.data.objects.remove(o); rows = {}; look = {"F0": f0, "N0": n0}
def write(label, d, v, F, N, UV, W, material):
    if d == "Far":                                                           # what nobody sees from afar goes with the bone that carries it
        for a in NM:
            if a[:3] in ("Jaw", "Ear"): W[:, NM.index("Head")] += W[:, NM.index(a)]; W[:, NM.index(a)] = 0
            if a[:5] == "Flank": W[:, NM.index("Spine")] += W[:, NM.index(a)]; W[:, NM.index(a)] = 0
    k = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, k, 1); w = np.where(w < .03, 0, w); w /= w.sum(1, keepdims=True); v = v @ TURN.T; N = N @ TURN.T
    me = bpy.data.meshes.new(label); me.from_pydata(v.tolist(), [], F.tolist()); me.uv_layers.new(name="UVMap").data.foreach_set("uv", UV.ravel()); me.polygons.foreach_set("use_smooth", [True] * len(F)); me.normals_split_custom_set(N.reshape(-1, 3).tolist())
    o = bpy.data.objects.new(label, me); bpy.context.scene.collection.objects.link(o)
    if material: me.materials.append(material)
    used = sorted(set(k[w > 0])); keep = set()
    for i in used:
        q = NM[i]
        while q: keep.add(q); q = PAR[q]
    a = bpy.data.armatures.new(label + "Rig"); r = bpy.data.objects.new(label + "Rig", a); bpy.context.scene.collection.objects.link(r); bpy.context.view_layer.objects.active = r; bpy.ops.object.mode_set(mode="EDIT")
    root = a.edit_bones.new("Root"); root.head, root.tail = (0, 0, 0), (0, 0, .4); made = {"": root}; h = HEAD @ TURN.T
    for i, q in enumerate(NM):
        if q in keep: e = made[q] = a.edit_bones.new(q); e.head, e.tail = tuple(h[i]), tuple(h[i] + (0, 0, .4)); e.parent = made[PAR[q]]
    bpy.ops.object.mode_set(mode="OBJECT")
    for i in used:
        g = o.vertex_groups.new(name=NM[i]); R, K = np.nonzero((k == i) & (w > 0))
        for x, y in zip(R, K): g.add([int(x)], float(w[x, y]), "REPLACE")
    o.parent = r; o.modifiers.new("Skin", "ARMATURE").object = r; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True), r.select_set(True)
    bpy.ops.export_scene.fbx(filepath=str(OUT / f"{label}.fbx"), use_selection=True, object_types={"MESH", "ARMATURE"}, mesh_smooth_type="FACE", bake_space_transform=True, add_leaf_bones=False, path_mode="COPY", embed_textures=True, bake_anim=False, global_scale=.01)
    lo, hi = v.min(0), v.max(0); turn = lambda p: [round(float(-p[0]), 4), round(float(p[2]), 4), round(float(p[1]), 4)]
    return dict(mesh=label, size=[round(float((hi - lo)[i]), 4) for i in (0, 2, 1)], centre=turn((lo + hi) / 2), triangles=len(F), points=len(v), bones=len(keep) + 1, detail=d)
for d, (a, b) in (("Near", (0, f0)), ("Far", (f0, len(F)))): v, f, w = sets[d][:3]; rows[d] = write(name + ("" if d == "Near" else d), d, v, f, N[a:b], UV[a:b], w.copy(), m if d == "Near" else None); print(d, rows[d])
for d in B_.more: a = {k: z[d + k] for k in "VFWN"}; rows[d] = write(name + d, d, a["V"], a["F"], a["N"][a["F"]], np.zeros((len(a["F"]), 3, 2)), a["W"].copy(), None); print(d, rows[d])
f = OUT / "Animals.json"; old = json.load(open(f))["animals"] if f.exists() else {}
json.dump({"about": "Studs, Roblox axes, from the spot on the ground under it (ahead = -Z). Every bone rests unrotated.", "animals": old | {B_.name: rows}}, open(f, "w"), indent=1)
np.savez_compressed(OUT / f"{B_.name.lower()}_look.npz", V=sets["Near"][0], F=sets["Near"][1], W=sets["Near"][2], N=N[:f0], UV=UV[:f0], heads=HEAD, bones=NM)
