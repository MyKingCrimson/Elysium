"""python3 body.py MODELS OUT   The six kobolds as files for Studio: MODELS holds NAME.npz (points, light, texture, four bones a point), NAME.png, NAME_glow.png, NAME_bones.json.

Writes Kobold_<Name>[Mid|Far|Glow].fbx, the pictures, Kobolds.json (sizes, places, bones: what build_body.py puts into the installer) and NAME_NearMidFar.npz to look at. Every mesh carries
the bone Root at the spot on the ground under it. What glows (where the dragon piece broke off; the lamp) is a small mesh of its own, because light masks show nothing in our place."""
import bpy, json, re, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
SRC, OUT = Path(sys.argv[1]), Path(sys.argv[2]); OUT.mkdir(parents=True, exist_ok=True)
SC = 1 / 2.5                       # the film draws 2.5 units to a stud
TURN = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1.]])   # film (x ahead, y left) to Blender as Studio reads it (ahead = -Y)
WHO = {"claw": "Claw", "horn": "Horn", "scale": "Scale", "tail": "Tail", "full": "Elder", "young": "Young"}
FACES = {"Mid": dict(claw=3400, horn=4000, scale=3900, tail=3300, full=3500, young=2000), "Far": dict(claw=1000, horn=1100, scale=1100, tail=950, full=1000, young=650)}
LIFT = .06                         # studs the light lies over the skin


def carrier(n, detail, par):
    """The bone that carries this one's skin at a distance."""
    while detail != "Near":
        up = n
        if re.fullmatch(r"Lid[LR]|Tongue|Fing[LR]", n): up = par[n]
        if detail == "Far" and re.fullmatch(r"Toe[LR]|Rag2|Cape3|Cape2|Waist|Neck2|Charm|T(3|5|7|9|10)", n): up = par[n]
        if up == n: break
        n = up
    return n


def four(W):
    k = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, k, 1); w = np.where(w < .02, 0, w); return k, w / w.sum(1, keepdims=True)


def welded(P, N, UV, W):
    """Corners that share place and weights become one point. (Light and texture stay with the corner.)"""
    key = np.c_[np.round(P, 3), np.round(W * 20)]; _, first, i = np.unique(key, axis=0, return_index=True, return_inverse=True); i = i.ravel(); q = P[first]; Wq = np.zeros((len(q), W.shape[1])); n = np.zeros(len(q)); np.add.at(Wq, i, W); np.add.at(n, i, 1)
    F = i.reshape(-1, 3); ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])
    return q, F[ok], N.reshape(-1, 3, 3)[ok].reshape(-1, 3), UV.reshape(-1, 3, 2)[ok].reshape(-1, 2), Wq / n[:, None]


def thinned(q, F, UV, Wq, faces):
    me = bpy.data.meshes.new("m"); me.from_pydata(q.tolist(), [], F.tolist()); me.uv_layers.new(name="u").data.foreach_set("uv", UV.ravel()); o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
    d = o.modifiers.new("d", "DECIMATE"); d.ratio, d.use_collapse_triangulate = faces / len(me.polygons), True
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
    v = np.array([a.co for a in e.vertices]); t = np.array([a.vertices for a in e.loop_triangles]); uv = np.array([a.uv for a in e.uv_layers[0].data])[np.array([a.loops for a in e.loop_triangles]).ravel()]
    far, near = cKDTree(q).query(v, k=3); s = 1 / (far + 1e-4); W = (Wq[near] * (s / s.sum(1, keepdims=True))[:, :, None]).sum(1); bpy.data.objects.remove(o)
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); vn = np.zeros_like(v); [np.add.at(vn, t[:, i], fn) for i in range(3)]
    unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
    return v, t, unit(unit(fn)[:, None] * .6 + unit(vn)[t] * .4).reshape(-1, 3), uv, W


def glowing(P, N, UV, W, mask, own, cuts=4):
    """What the light mask marks on the triangles `own`, cut out along its edge and lifted off the skin."""
    side = len(mask)
    def light(uv):
        x = np.clip(uv * side - .5, 0, side - 1.001); a = x.astype(int); f = x - a; g = lambda i, j: mask[a[:, 1] + j, a[:, 0] + i]
        return (g(0, 0) * (1 - f[:, 0]) + g(1, 0) * f[:, 0]) * (1 - f[:, 1]) + (g(0, 1) * (1 - f[:, 0]) + g(1, 1) * f[:, 0]) * f[:, 1]
    tri = []; small = [((i, j), (i + 1, j), (i, j + 1)) for i in range(cuts) for j in range(cuts - i)] + [((i + 1, j), (i + 1, j + 1), (i, j + 1)) for i in range(cuts) for j in range(cuts - i - 1)]
    S = np.array([[(1 - (a + b) / cuts, a / cuts, b / cuts) for a, b in s] for s in small])
    for t in np.flatnonzero(own):
        L = light((S.reshape(-1, 3) @ UV[3 * t:3 * t + 3])).reshape(-1, 3) - 95
        for s, l in zip(S, L):
            if (l <= 0).all(): continue
            ring = []
            for a in range(3):                    # along the mask's edge
                b = (a + 1) % 3
                if l[a] > 0: ring.append(s[a])
                if (l[a] > 0) != (l[b] > 0): ring.append(s[a] + (s[b] - s[a]) * l[a] / (l[a] - l[b]))
            tri += [(t, ring[0], ring[i], ring[i + 1]) for i in range(1, len(ring) - 1)]
    if not tri: return None
    t = np.array([q[0] for q in tri]); S = np.array([q[1:] for q in tri]); at = lambda A: np.einsum("tcs,tsd->tcd", S, A.reshape(-1, 3, A.shape[1])[t]).reshape(-1, A.shape[1])
    n = at(N); n /= np.linalg.norm(n, axis=1, keepdims=True); return at(P) + n * LIFT, n, at(UV), at(W)


def make(name):
    B = json.load(open(SRC / f"{name}_bones.json")); NM = [b["n"] for b in B]; I = {n: i for i, n in enumerate(NM)}; PAR = {b["n"]: b["p"] for b in B}; HEAD = np.array([b["h"] for b in B]) @ TURN.T * SC
    z = np.load(SRC / f"{name}.npz"); P = z["P"] @ TURN.T * SC; N = z["N"] @ TURN.T; W = np.zeros((len(P), len(B))); np.add.at(W, (np.arange(len(P))[:, None], z["k"]), z["w"]); UV = z["UV"].astype(float)
    UV = np.c_[UV[:, 0], 1 - UV[:, 1]]                                   # the film counts rows from the top, Blender from the bottom
    im = Image.open(SRC / f"{name}.png"); hole = (np.array(im)[..., 3] < 128).mean() > 0; im = im if hole else im.convert("RGB"); who = WHO[name]; im.save(OUT / f"Kobold_{who}_Color.png")
    g = np.array(im.convert("L")).astype(float) / 255; Image.fromarray((255 * np.clip(.95 - .25 * g, .65, .95)).astype("u1")).resize((512, 512), Image.LANCZOS).save(OUT / f"Kobold_{who}_Roughness.png")
    m = bpy.data.materials.new(f"Kobold_{who}"); m.use_nodes = True; n, k = m.node_tree.nodes, m.node_tree.links
    for channel, socket in (("Color", "Base Color"), ("Roughness", "Roughness")):
        x = n.new("ShaderNodeTexImage"); x.image = bpy.data.images.load(str(OUT / f"Kobold_{who}_{channel}.png")); k.new(x.outputs[0], n["Principled BSDF"].inputs[socket])
        if channel != "Color": x.image.colorspace_settings.name = "Non-Color"

    def rig(label, needed):
        keep = set()
        for q in needed:
            while q: keep.add(q); q = PAR[q]
        a = bpy.data.armatures.new(label); o = bpy.data.objects.new(label, a); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode="EDIT")
        root = a.edit_bones.new("Root"); root.head, root.tail = (0, 0, 0), (0, 0, .4); made = {None: root}
        for q in NM:
            if q in keep: e = made[q] = a.edit_bones.new(q); e.head, e.tail = tuple(HEAD[I[q]]), tuple(HEAD[I[q]] + (0, 0, .4)); e.parent = made[PAR[q]]
        bpy.ops.object.mode_set(mode="OBJECT"); return o, keep

    def write(label, v, F, N, UV, W, detail, material, more):
        to = np.array([I[carrier(q, detail, PAR)] for q in NM]); M = np.zeros_like(W); np.add.at(M.T, to, W.T); kk, w = four(M); F = np.asarray(F)
        me = bpy.data.meshes.new(label); me.from_pydata(v.tolist(), [], F.tolist()); me.uv_layers.new(name="UVMap").data.foreach_set("uv", UV.ravel()); me.polygons.foreach_set("use_smooth", [True] * len(F))
        me.normals_split_custom_set((N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)).tolist()); o = bpy.data.objects.new(label, me); bpy.context.scene.collection.objects.link(o)
        if material: me.materials.append(material)
        used = sorted(set(kk[w > 0])); r, keep = rig(label + "Rig", [NM[i] for i in used])
        for i in used:
            g = o.vertex_groups.new(name=NM[i]); rows, cols = np.nonzero((kk == i) & (w > 0))
            for x, y in zip(rows, cols): g.add([int(x)], float(w[x, y]), "REPLACE")
        o.parent = r; o.modifiers.new("Skin", "ARMATURE").object = r; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True), r.select_set(True)
        bpy.ops.export_scene.fbx(filepath=str(OUT / f"{label}.fbx"), use_selection=True, object_types={"MESH", "ARMATURE"}, mesh_smooth_type="FACE", bake_space_transform=True, add_leaf_bones=False, path_mode="COPY", embed_textures=True, bake_anim=False, global_scale=.01)
        lo, hi = v.min(0), v.max(0); turn = lambda p: [round(float(-p[0]), 4), round(float(p[2]), 4), round(float(p[1]), 4)]; assert len(F) <= 20000 and (w > 0).sum(1).max() <= 4, label
        look[detail if material else "Glow"] = (v @ TURN / SC, F, UV, kk, w, N @ TURN)
        return dict(mesh=label, size=[round(float((hi - lo)[i]), 4) for i in (0, 2, 1)], centre=turn((lo + hi) / 2), triangles=len(F), points=len(v), bones=len(keep) + 1, detail=detail, **more)

    look, rows = {}, {}
    q, F, Nw, UVw, Ww = welded(P, N, UV, W); rows["Near"] = write(f"Kobold_{who}", q, F, Nw, UVw, Ww, "Near", m, {"holes": bool(hole)})
    for d in FACES: rows[d] = write(f"Kobold_{who}{d}", *thinned(q, F, UVw, Ww, FACES[d][name]), d, m, {"holes": bool(hole)})
    dom = np.array(NM)[W.reshape(-1, 3, len(B)).sum(1).argmax(1)]; own = dom == "Lamp" if name == "tail" else dom != "Head"     # the glints in the eyes are painted
    mask = np.flipud(np.array(Image.open(SRC / f"{name}_glow.png").convert("L"))).astype(float); light = glowing(P, N, UV, W, mask, own)
    if light: q, F, Nw, UVw, Ww = welded(*light); rows["Glow"] = write(f"Kobold_{who}Glow", q, F, Nw, UVw, Ww, "Near", None, {"glows": "Lamp" if name == "tail" else "Crack"})
    np.savez_compressed(OUT / f"{name}_look.npz", **{f"{d}|{f}": a for d, t in look.items() for f, a in zip(("v", "F", "UV", "k", "w", "N"), t)})
    for d, l in rows.items(): print(f"{who:6}{d:5} {l['triangles']:6} triangles {l['points']:6} points {l['bones']:3} bones  size {l['size']}", flush=True)
    return who, rows


bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.unit_settings.scale_length = 1
json.dump({"about": "Studs, Roblox axes, from the spot on the ground under it (forward = -Z). Every bone rests unrotated.", "kobolds": dict(make(n) for n in WHO)}, open(OUT / "Kobolds.json", "w"), indent=1)
