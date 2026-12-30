"""python3 body.py MODELS OUT NAME...   The boulder crabs as files for Studio. MODELS holds NAME.json, NAME.bin, NAME_<part>.png (project files, creatures/rock-crabs/models).

Every plate of stone hangs on exactly one bone. Near: one mesh per picture (Rock, Top, Trees, Limbs). Mid and Far: everything in one mesh with one small picture (NAME_Far.png, the four pictures side by side).
Husk: the stone that breaks off; it stays behind. Glow: lit windows and the beacon. Every mesh carries the bone Root at the spot on the ground under it.
Writes Boulder_<Name><Piece>.fbx, NAME_rows.json (sizes, places, bones: build_body.py) and NAME_look.npz (to look at)."""
import bpy, json, sys
from pathlib import Path
import numpy as np
from PIL import Image
SRC, OUT = Path(sys.argv[1]), Path(sys.argv[2]); OUT.mkdir(parents=True, exist_ok=True)
SC = 2.0                                               # studs in one unit of the film
TURN = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1.]])   # film (x ahead, y left) to Blender as Studio reads it (ahead = -Y)
PART = dict(rock="Rock", top="Top", trees="Trees", limbs="Limbs", crust="Husk"); MOST = 19400; BREAKS = 8000
MID, FAR = 7000, 1700                                   # triangles of the whole crab
LIFT = .12


def carrier(n, par, far):
    """The bone that carries this one's stone from further off."""
    if n.startswith("Fing"): return "Claw" + n[-1]
    if n.startswith(("Feel", "Eye", "Mouth")): return "Core" if "Core" in par else "Body"
    if far and n.startswith("Tree"): return "Body"
    return n


def welded(P, N, UV, b):
    key = np.c_[np.round(P, 3), b]; _, first, i = np.unique(key, axis=0, return_index=True, return_inverse=True); i = i.ravel(); F = i.reshape(-1, 3)
    ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2]); return P[first], F[ok], N.reshape(-1, 3, 3)[ok].reshape(-1, 3), UV.reshape(-1, 3, 2)[ok].reshape(-1, 2), b[first]


def thinned(q, F, UV, b, faces):
    """Fewer triangles; stone of one bone never grows together with stone of another."""
    if len(F) <= faces: 
        v, t, uv, k = q, F, UV, b
    else:
        me = bpy.data.meshes.new("m"); me.from_pydata(q.tolist(), [], F.tolist()); me.uv_layers.new(name="u").data.foreach_set("uv", UV.ravel()); me.attributes.new("b", "FLOAT", "POINT").data.foreach_set("value", b.astype(float))
        o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o); d = o.modifiers.new("d", "DECIMATE"); d.ratio, d.use_collapse_triangulate = faces / len(me.polygons), True
        e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles(); v = np.array([a.co for a in e.vertices]); t = np.array([a.vertices for a in e.loop_triangles])
        uv = np.array([a.uv for a in e.uv_layers[0].data])[np.array([a.loops for a in e.loop_triangles]).ravel()]; k = np.zeros(len(v)); e.attributes["b"].data.foreach_get("value", k); k = np.rint(k).astype(int); bpy.data.objects.remove(o)
        assert (k[t] == k[t[:, :1]]).all(), "a triangle between two bones"
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9); return v, t, np.repeat(fn, 3, 0), uv, k


def make(name):
    who = name.title(); J = json.load(open(SRC / f"{name}.json")); raw = open(SRC / f"{name}.bin", "rb").read(); B = [b for b in J["bones"]]; NM = [b["n"] for b in B]; I = {n: i for i, n in enumerate(NM)}; PAR = {b["n"]: (b["p"] if b["p"] != "Root" else None) for b in B if b["n"] != "Root"}; HEAD = np.array([b["h"] for b in B]) @ TURN.T * SC
    rows, look, got = {}, {}, {}

    def rig(label, needed):
        keep = set()
        for q in needed:
            while q: keep.add(q); q = PAR[q]
        a = bpy.data.armatures.new(label); o = bpy.data.objects.new(label, a); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode="EDIT")
        root = a.edit_bones.new("Root"); root.head, root.tail = (0, 0, 0), (0, 0, 2); made = {None: root}
        for q in NM:
            if q in keep: e = made[q] = a.edit_bones.new(q); e.head, e.tail = tuple(HEAD[I[q]]), tuple(HEAD[I[q]] + (0, 0, 2)); e.parent = made[PAR[q]]
        bpy.ops.object.mode_set(mode="OBJECT"); return o, keep

    def write(key, v, F, N, UV, b, detail, picture, **more):
        label = f"Boulder_{who}{key}"; me = bpy.data.meshes.new(label); me.from_pydata(v.tolist(), [], np.asarray(F).tolist()); me.uv_layers.new(name="UVMap").data.foreach_set("uv", UV.ravel()); me.polygons.foreach_set("use_smooth", [True] * len(F))
        me.normals_split_custom_set(N.tolist()); o = bpy.data.objects.new(label, me); bpy.context.scene.collection.objects.link(o)
        if picture:
            m = bpy.data.materials.new(label); m.use_nodes = True; x = m.node_tree.nodes.new("ShaderNodeTexImage"); x.image = bpy.data.images.load(str(OUT / picture)); m.node_tree.links.new(x.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"]); me.materials.append(m)
        r, keep = rig(label + "Rig", [NM[i] for i in np.unique(b)])
        for i in np.unique(b): o.vertex_groups.new(name=NM[i]).add(np.flatnonzero(b == i).tolist(), 1.0, "REPLACE")
        o.parent = r; o.modifiers.new("Skin", "ARMATURE").object = r; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True), r.select_set(True)
        bpy.ops.export_scene.fbx(filepath=str(OUT / f"{label}.fbx"), use_selection=True, object_types={"MESH", "ARMATURE"}, mesh_smooth_type="FACE", bake_space_transform=True, add_leaf_bones=False, path_mode="COPY", embed_textures=True, bake_anim=False, global_scale=.01)
        t = v[np.asarray(F)]; kept = v[np.unique(np.asarray(F)[np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) / 2 > .01])]  # Studio's importer drops triangles collapsed to a line, so they may not count for the size
        lo, hi = kept.min(0), kept.max(0); assert len(F) <= 20000, label; turn = lambda p: [round(float(-p[0]), 4), round(float(p[2]), 4), round(float(p[1]), 4)]; look[key] = (v @ TURN / SC, F, UV, b, N @ TURN)
        rows[key] = dict(mesh=label, size=[round(float((hi - lo)[i]), 4) for i in (0, 2, 1)], centre=turn((lo + hi) / 2), triangles=len(F), bones=len(keep) + 1, detail=detail, picture=bool(picture), **more)

    atlas = Image.new("RGB", (1024, 1024)); CELL = dict(rock=(0, 0), top=(1, 0), trees=(0, 1), limbs=(1, 1)); whole = []
    for p in J["parts"]:
        n, g = p["n"], p["g"]; at = lambda k, t, w: np.frombuffer(raw, t, n * w, p[k]).reshape(-1, w)
        P, N, UV, b = at("P", "f4", 3) @ TURN.T * SC, at("N", "f4", 3) @ TURN.T, at("UV", "f4", 2).astype(float), at("b", "u2", 1).ravel().astype(int); UV = np.c_[UV[:, 0], 1 - UV[:, 1]]
        if g != "crust" and (b == I["Root"]).any(): b = np.where(b == I["Root"], I["Body"], b)
        im = Image.open(SRC / f"{name}_{g}.png").convert("RGB"); pic = f"Boulder_{who}{PART[g]}.png"; im.save(OUT / pic); q, F, Nw, U, k = welded(P, N, UV, b); shape = "Main" if g == "rock" else PART[g]
        if len(F) > (MOST if g != "crust" else BREAKS): q, F, Nw, U, k = thinned(q, F, U, k, MOST if g != "crust" else BREAKS)
        write(PART[g], q, F, Nw, U, k, "Near", pic, shape=shape)
        light = np.flipud(np.array(Image.open(SRC / f"{name}_{g}_glow.png").convert("L"))).astype(float)
        if (light > 90).any() and g in ("top", "rock"):
            fine = [[], [], [], []]; K = 10; grid = [((i, j), (i + 1, j), (i, j + 1)) for i in range(K) for j in range(K - i)] + [((i + 1, j), (i + 1, j + 1), (i, j + 1)) for i in range(K) for j in range(K - i - 1)]
            S = np.array([[(1 - (x + y) / K, x / K, y / K) for x, y in t] for t in grid]); px = np.clip((np.einsum("gc,tcd->tgd", S.mean(1), UV.reshape(-1, 3, 2)) * light.shape[0]).astype(int), 0, light.shape[0] - 1); lit = light[px[..., 1], px[..., 0]] > 90
            for t in np.flatnonzero(lit.mean(1) > (.5 if lit.any(1).sum() > 60 else 0)):               # a flame whole, of a wall only the lit panes
                c = (np.eye(3) if lit[t].mean() > .5 else S[lit[t]].reshape(-1, 3)); T3 = slice(3 * t, 3 * t + 3)
                fine[0].append(c @ (P[T3] + N[T3] * LIFT)), fine[1].append(c @ N[T3]), fine[2].append(c @ UV[T3]), fine[3].append(np.full(len(c), b[3 * t]))
            if len(fine[0]) and sum(map(len, fine[0])) > 18: got["Glow"] = welded(*map(np.concatenate, fine))
        if g == "crust":
            v, t, Nn, U2, k2 = thinned(q, F, U, k, 900); write("HuskFar", v, t, Nn, U2, k2, "Mid", None, shape="Husk"); continue
        cx, cy = CELL[g]; atlas.paste(im.resize((512, 512), Image.LANCZOS), (cx * 512, cy * 512)); m = 6 / 1024; whole.append((q, F, np.c_[(np.clip(U[:, 0], m, 1 - m) + cx) / 2, (np.clip(U[:, 1], m, 1 - m) + 1 - cy) / 2], k))
    if "Glow" in got: write("Glow", *got["Glow"], "Near", None, shape="Glow", glows="Fire")
    atlas.save(OUT / f"Boulder_{who}Whole.png"); total = sum(len(w[1]) for w in whole)
    for key, faces, far in (("Mid", MID, False), ("Far", FAR, True)):
        V, T, NN, UU, K, n = [], [], [], [], [], 0
        for q, F, U, k in whole:
            v, t, Nn, u, kk = thinned(q, F, U, k, max(int(faces * len(F) / total), 60)); V.append(v), T.append(t + n), NN.append(Nn), UU.append(u), K.append(kk); n += len(v)
        k = np.concatenate(K); k = np.array([I[carrier(NM[i], PAR, far)] for i in range(len(NM))])[k]
        write(key, np.concatenate(V), np.concatenate(T), np.concatenate(NN), np.concatenate(UU), k, key, f"Boulder_{who}Whole.png" if key == "Mid" else None, shape="Main")
    np.savez_compressed(OUT / f"{name}_look.npz", **{f"{d}|{f}": a for d, t in look.items() for f, a in zip(("v", "F", "UV", "b", "N"), t)}); json.dump({who: rows}, open(OUT / f"{name}_rows.json", "w"), indent=1)
    for d, l in rows.items(): print(f"{who:7}{d:8} {l['triangles']:6} triangles {l['bones']:3} bones  size {l['size']}", flush=True)


bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.unit_settings.scale_length = 1
for n in sys.argv[3:]: make(n)
if len(sys.argv) > 3:                                    # one footprint: pressed flat in the middle, a torn rim of earth round it; 11 studs across; its up is Studio's X (BoulderTracks turns it)
    n, r = 22, np.random.default_rng(4); a = np.arange(n) / n * 2 * np.pi; side = 1 + .45 * np.cos(a - .6); jag = r.uniform(-1, 1, n); ring = lambda q, h, w: np.c_[np.cos(a) * q * (1 + r.uniform(-w, w, n)) * 1.05, np.sin(a) * q * (1 + r.uniform(-w, w, n)) * .92, h * side * r.uniform(.45, 1.45, n)]
    R = [ring(1.5, .18, .3), ring(3.0, .1, .14), ring(3.9, .75, .09), ring(4.7, .95, .1), ring(5.5, -.25, .13)]; R[2][:, 2] += .25 * jag; v = np.concatenate([[[.2, -.1, .3]], *R]); F = [(0, 1 + j, 1 + (j + 1) % n) for j in range(n)]
    for i in range(4):
        for j in range(n): p, q = 1 + i * n + j, 1 + i * n + (j + 1) % n; F += [(p, p + n, q + n), (p, q + n, q)] if (i + j) % 2 else [(p, p + n, q), (q, p + n, q + n)]
    for _ in range(26):                                  # crumbs: in it, and thrown out ahead
        t = r.uniform(0, 6.28); q = r.uniform(.4, 3.2) if r.random() < .5 else r.uniform(4.3, 6.2); c = np.array([np.cos(t) * q, np.sin(t) * q, .15 if q < 4 else .45 if q < 5 else .1]); w = r.uniform(.22, .55); k = len(v); v = np.concatenate([v, c + w * np.array([[1, 0, -.3], [-.5, .87, -.3], [-.5, -.87, -.3], [r.uniform(-.3, .3), r.uniform(-.3, .3), .9]])]); F += [(k, k + 1, k + 3), (k + 1, k + 2, k + 3), (k + 2, k, k + 3)]
    json.dump([v.round(3).tolist(), [list(map(int, f)) for f in F]], open(OUT / "print_look.json", "w")); v = np.c_[-v[:, 2], v[:, 0], v[:, 1]]; me = bpy.data.meshes.new("Boulder_Print"); me.from_pydata(v.tolist(), [], F); o = bpy.data.objects.new("Boulder_Print", me); bpy.context.scene.collection.objects.link(o)
    c = np.mean([np.cross(v[f[1]] - v[f[0]], v[f[2]] - v[f[0]]) for f in F[:n]], 0); assert abs(c[0]) > .1
    if c[0] > 0: me.flip_normals()
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.ops.export_scene.fbx(filepath=str(OUT / "Boulder_Print.fbx"), use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE", bake_space_transform=True, global_scale=.01)
    lo, hi = v.min(0), v.max(0); json.dump([round(float(x), 4) for x in (hi - lo)[[0, 2, 1]]], open(OUT / "print_size.json", "w")); print("Print", len(F), "faces", (hi - lo)[[0, 2, 1]].round(2))
