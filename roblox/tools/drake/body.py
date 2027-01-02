"""python3 body.py MODEL OUT   The feral Drake as files for Studio: MODEL holds body/wings/ends.npz (points, light, texture, four bones a point), their .png and _glow.png, bones.json, helpers.json.

Writes Drake_<Mesh>[Mid|Far].fbx, Drake.json (sizes, places, bones: what build_body.py puts into the installer) and check.npz. Every mesh carries the bone Root at the spot on the ground
under him, with his axes; the light in his chest, his eyes and the eyes on his wings are meshes of their own (Glow...), because light masks show nothing in our place."""
import bpy, json, re, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
SRC, OUT = Path(sys.argv[1]), Path(sys.argv[2]); OUT.mkdir(parents=True, exist_ok=True)
SC = 1 / .717                      # the film draws a player .717 as tall as the game does
TURN = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1.]])   # film (x ahead, y left) to Blender as Studio reads it (ahead = -Y)
B = json.load(open(SRC / "bones.json")); NM = [b["n"] for b in B]; I = {n: i for i, n in enumerate(NM)}; PAR = {b["n"]: b["p"] for b in B}; HEAD = np.array([b["h"] for b in B]) @ TURN.T * SC
HELP = json.load(open(SRC / "helpers.json")); HALF = {n: b for n, a, b in HELP["half"]}; TWIST = {t[0]: t[1] for t in HELP["twist"]}
GROUPS = {"Body": "body", "Wings": "wings", "Ends": "ends"}
FACES = {"Mid": dict(Body=5200, Wings=3400, Ends=4000), "Far": dict(Body=1500, Wings=1000, Ends=1000)}
GLOWS = {"GlowChest": ("body", None, "Lead"), "GlowEyes": ("ends", "EH", "Own"), "GlowRed": ("wings", "0", "Red"), "GlowBlue": ("wings", "1", "Blue"), "GlowGreen": ("wings", "2", "Green"), "GlowOchre": ("wings", "3", "Ochre")}
LIFT = .05                         # studs the light lies over the skin


def carrier(name, detail):
    """The bone that carries this one's skin at a distance."""
    n = name
    while True:
        up = n
        if detail != "Near":
            if re.fullmatch(r"[OP]C\d|[BRQ]F[lr]|Ld[LR]|Belly|Throat", n): up = PAR[n]
            elif n in HALF: up = HALF[n]
            elif n in TWIST: up = TWIST[n]
            elif n[0] == "M" or n[:4] == "Lung" or n == "Gullet" or re.fullmatch(r"W.S\d[ab]", n): up = PAR[n]
        if up == n and detail == "Mid":
            if m := re.fullmatch(r"([FH][LR]t)([123])([ab])", n): return f"{m[1]}1{m[3]}"   # its front toes move as one
            if re.fullmatch(r"[TOBRPQS]\d+", n) and int(n[1:]) % 2 == 0 and n[1:] != "2": up = PAR[n]
        if up == n and detail == "Far":
            if n[:2] in ("EW", "EH") or n in ("Jaw", "Rib") or re.fullmatch(r"[FH][LR]t\d[ab]|W.F\d[2]|Neck[246]|Tg\d|No[LR]|Li[LR]", n): up = PAR[n]
            elif re.fullmatch(r"[TOBRPQS]\d+", n) and int(n[1:]) % 3 != 1: up = PAR[n]
        if up == n: return n
        n = up


def four(W):
    k = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, k, 1); w = np.where(w < .02, 0, w); return k, w / w.sum(1, keepdims=True)


def load(group):
    z = np.load(SRC / f"{group}.npz"); P = z["P"] @ TURN.T * SC; N = z["N"] @ TURN.T; W = np.zeros((len(P), len(B)), "f4"); np.add.at(W, (np.arange(len(P))[:, None], z["k"]), z["w"])
    return P, N, z["UV"], W


def welded(P, N, UV, W):
    """Corners that share place and weights become one point. (Light and texture stay with the corner.)"""
    q, i = np.unique(np.round(P, 3), axis=0, return_inverse=True); i = i.ravel(); Wq = np.zeros((len(q), W.shape[1]), "f4"); n = np.zeros(len(q)); np.add.at(Wq, i, W); np.add.at(n, i, 1)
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


def glowing(group, eye, cuts):
    """What the light mask of a group marks, cut out along its edge and lifted off the skin."""
    P, N, UV, W = load(group); mask = np.array(Image.open(SRC / f"{group}_glow.png").convert("L")).astype(float); side = len(mask)
    if eye: who = np.array(NM)[W.reshape(-1, 3, len(B)).sum(1).argmax(1)]; own = np.array([(n[:2] == eye) if eye == "EH" else n[:2] == "EW" and n[3] == eye for n in who])
    else: own = np.ones(len(P) // 3, bool)
    def light(uv):
        x = np.clip(uv * side - .5, 0, side - 1.001); a = x.astype(int); f = x - a; g = lambda i, j: mask[a[:, 1] + j, a[:, 0] + i]
        return (g(0, 0) * (1 - f[:, 0]) + g(1, 0) * f[:, 0]) * (1 - f[:, 1]) + (g(0, 1) * (1 - f[:, 0]) + g(1, 1) * f[:, 0]) * f[:, 1]
    tri = []
    small = [((i, j), (i + 1, j), (i, j + 1)) for i in range(cuts) for j in range(cuts - i)] + [((i + 1, j), (i + 1, j + 1), (i, j + 1)) for i in range(cuts) for j in range(cuts - i - 1)]
    S = np.array([[(1 - (a + b) / cuts, a / cuts, b / cuts) for a, b in s] for s in small])
    for t in np.flatnonzero(own):
        c = slice(3 * t, 3 * t + 3); L = light((S.reshape(-1, 3) @ UV[c])).reshape(-1, 3) - 95
        for s, l in zip(S, L):
            if (l <= 0).all(): continue
            ring = []
            for a in range(3):                    # along the mask's edge
                b = (a + 1) % 3
                if l[a] > 0: ring.append(s[a])
                if (l[a] > 0) != (l[b] > 0): ring.append(s[a] + (s[b] - s[a]) * l[a] / (l[a] - l[b]))
            tri += [(t, ring[0], ring[i], ring[i + 1]) for i in range(1, len(ring) - 1)]
    t = np.array([q[0] for q in tri]); S = np.array([q[1:] for q in tri]); at = lambda A: np.einsum("tcs,tsd->tcd", S, A.reshape(-1, 3, A.shape[1])[t]).reshape(-1, A.shape[1])
    n = at(N); n /= np.linalg.norm(n, axis=1, keepdims=True); return at(P) + n * LIFT, n, at(UV), at(W)


def rig(name, needed):
    keep = set()
    for n in needed:
        while n: keep.add(n); n = PAR[n]
    a = bpy.data.armatures.new(name); o = bpy.data.objects.new(name, a); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode="EDIT")
    root = a.edit_bones.new("Root"); root.head, root.tail = (0, 0, 0), (0, 0, .4); made = {None: root}
    for n in NM:
        if n in keep: e = made[n] = a.edit_bones.new(n); e.head, e.tail = tuple(HEAD[I[n]]), tuple(HEAD[I[n]] + (0, 0, .4)); e.parent = made[PAR[n]]
    bpy.ops.object.mode_set(mode="OBJECT"); return o, keep


def paint(group):
    """Colour, and how rough it is: bone and claws a little smoother than hide, the grooves dull."""
    im = Image.open(SRC / f"{group}.png"); im = im if group == "wings" else im.convert("RGB"); im.save(OUT / f"Drake_{group.title()}_Color.png")
    g = np.array(im.convert("L")).astype(float) / 255; Image.fromarray((255 * np.clip(.93 - .28 * g, .6, .95)).astype("u1")).resize((512, 512), Image.LANCZOS).save(OUT / f"Drake_{group.title()}_Roughness.png")
    m = bpy.data.materials.new(f"Drake_{group}"); m.use_nodes = True; n, k = m.node_tree.nodes, m.node_tree.links
    for channel, socket in (("Color", "Base Color"), ("Roughness", "Roughness")):
        x = n.new("ShaderNodeTexImage"); x.image = bpy.data.images.load(str(OUT / f"Drake_{group.title()}_{channel}.png")); k.new(x.outputs[0], n["Principled BSDF"].inputs[socket])
        if channel != "Color": x.image.colorspace_settings.name = "Non-Color"
    return m


def write(name, v, F, N, UV, W, detail, material, more):
    to = np.array([I[carrier(n, detail)] for n in NM]); M = np.zeros_like(W); np.add.at(M.T, to, W.T); k, w = four(M)
    me = bpy.data.meshes.new(name); me.from_pydata(v.tolist(), [], F.tolist()); me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.c_[UV[:, 0], 1 - UV[:, 1]].ravel())  # the film counts rows from the top, Blender from the bottom
    me.polygons.foreach_set("use_smooth", [True] * len(F))
    assert len(me.polygons) == len(F); me.normals_split_custom_set((N / np.linalg.norm(N, axis=1, keepdims=True)).tolist())
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    if material: me.materials.append(material)
    used = sorted(set(k[w > 0])); r, keep = rig(name + "Rig", [NM[i] for i in used])
    for i in used:
        g = o.vertex_groups.new(name=NM[i]); rows, cols = np.nonzero((k == i) & (w > 0))
        for x, y in zip(rows, cols): g.add([int(x)], float(w[x, y]), "REPLACE")
    o.parent = r; o.modifiers.new("Skin", "ARMATURE").object = r
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True), r.select_set(True)
    bpy.ops.export_scene.fbx(filepath=str(OUT / f"{name}.fbx"), use_selection=True, object_types={"MESH", "ARMATURE"}, mesh_smooth_type="FACE", bake_space_transform=True, add_leaf_bones=False, path_mode="COPY",
                             embed_textures=True, bake_anim=False, global_scale=.01)
    lo, hi = v.min(0), v.max(0); turn = lambda p: [round(float(-p[0]), 4), round(float(p[2]), 4), round(float(p[1]), 4)]; assert len(F) <= 20000 and len(keep) + 1 <= 256 and (w > 0).sum(1).max() <= 4, name
    keepit[name] = (v, F, UV, k, w)
    return dict(mesh=name, size=[round(float((hi - lo)[i]), 4) for i in (0, 2, 1)], centre=turn((lo + hi) / 2), triangles=len(F), points=len(v), bones=len(keep) + 1, detail=detail, **more)


bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.unit_settings.scale_length = 1
listing, keepit, every = {}, {}, {}
for mesh, group in GROUPS.items():
    q, F, N, UV, W = welded(*load(group)); stuff = paint(group)
    listing[mesh] = write(f"Drake_{mesh}", q, F, N, UV, W, "Near", stuff, {})
    for detail in FACES: v, t, n, uv, w = thinned(q, F, UV, W, FACES[detail][mesh]); listing[mesh + detail] = write(f"Drake_{mesh}{detail}", v, t, n, uv, w, detail, stuff, {})
for mesh, (group, eye, who) in GLOWS.items():
    q, F, N, UV, W = welded(*glowing(group, eye, 4 if group == "body" else 2))
    for detail, share in (("Near", .75), ("Mid", .4), ("Far", .15)):
        v, t, n, uv, w = thinned(q, F, UV, W, share * len(F)); name = mesh + ("" if detail == "Near" else detail); listing[name] = write(f"Drake_{name}", v, t, n, uv, w, detail, None, {"glows": who})
json.dump({"about": "Studs, Roblox axes, from the spot on the ground under him (forward = -Z). Every bone rests unrotated.", "meshes": listing}, open(OUT / "Drake.json", "w"), indent=1)
np.savez_compressed(OUT / "check.npz", **{f"{n}|{f}": a for n, z in keepit.items() for f, a in zip(("v", "F", "UV", "k", "w"), z)})
for n, l in listing.items(): print(f"{n:14} {l['triangles']:6} triangles {l['points']:6} points {l['bones']:4} bones  size {l['size']}")
print({d: (sum(l["triangles"] for l in listing.values() if l["detail"] == d), sum(l["bones"] for l in listing.values() if l["detail"] == d)) for d in ("Near", "Mid", "Far")})
