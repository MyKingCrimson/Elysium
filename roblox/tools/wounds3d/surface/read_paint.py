"""Step 1b: what the front of every armour mesh looks like, from its own textures: the outermost point in each of 64 by 64 cells of its body part with colour and metalness (dense, or the layers under it show through), in paint<K>.pkl. Needs bpy.
python3 read_paint.py OUTDIR LOADED.pkl LIST.txt K OF    LOADED.pkl = (models, good) as bake.load gives them (dress.py writes it)."""
import bpy, os, pickle, sys
import numpy as np
out_dir, loaded, listing, k, of = *sys.argv[1:4], int(sys.argv[4]), int(sys.argv[5]); good = pickle.load(open(loaded, 'rb'))[1]; out = {}; rng = np.random.default_rng(1)
def pixels(im):
    w, h = im.size
    if w > 256: im.scale(256, 256); w = h = 256
    a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(h, w, 4)[..., :3]
for f in [x for x in open(listing).read().split('\n') if x][k::of]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    try: bpy.ops.import_scene.fbx(filepath=f)
    except Exception: continue
    seen = {}
    for o in bpy.data.objects:
        n = o.name.split('.')[0]
        if o.type != 'MESH' or n not in good or n in out or not o.data.uv_layers: continue
        me = o.data; v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); M = np.array(o.matrix_world); v = v.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]; own = good[n][0]
        if v.shape != own.shape or np.abs(v - own).max() > 1e-4: continue
        w = np.stack([-v[:, 0], v[:, 2], v[:, 1]], 1) * 100; w = w - (w.max(0) + w.min(0)) / 2 + good[n][2]; me.calc_loop_triangles(); m = len(me.loop_triangles)
        T, L = np.empty(m * 3, np.int32), np.empty(m * 3, np.int32); me.loop_triangles.foreach_get('vertices', T); me.loop_triangles.foreach_get('loops', L); T, L = T.reshape(-1, 3), L.reshape(-1, 3)
        uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); p = w[T]; e = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]); area = np.abs(e[:, 2]) * (p[:, :, 2].min(1) < 0)
        if area.sum() <= 0: continue
        maps = {}
        for s in o.material_slots:
            for node in s.material.node_tree.nodes if s.material and s.material.node_tree else []:
                for kind in ('Color', 'Metalness'):
                    if node.type == 'TEX_IMAGE' and node.image and '_' + kind in node.image.name:
                        try: maps[kind] = seen.setdefault(node.image.name, None) if seen.get(node.image.name) is not None else seen.__setitem__(node.image.name, pixels(node.image)) or seen[node.image.name]
                        except Exception: pass
        if 'Color' not in maps: continue
        N = 60000; i = rng.choice(m, N, p=area / area.sum()); b = rng.random((N, 2)); b[b.sum(1) > 1] = 1 - b[b.sum(1) > 1]; b = np.stack([1 - b.sum(1), b[:, 0], b[:, 1]], 1)[..., None]
        at, t = (p[i] * b).sum(1), (uv[L[i]] * b).sum(1) % 1; pick = lambda a: a[np.minimum((t[:, 1] * a.shape[0]).astype(int), a.shape[0] - 1), np.minimum((t[:, 0] * a.shape[1]).astype(int), a.shape[1] - 1)]
        cx, cy = np.clip(((at[:, 0] + .5) * 64).astype(int), 0, 63), np.clip(((at[:, 1] + .5) * 64).astype(int), 0, 63); cell = cy * 64 + cx; o_ = np.lexsort((at[:, 2], cell)); first = o_[np.r_[True, np.diff(cell[o_]) > 0]]; at, t = at[first], t[first]   # the front is -Z
        out[n] = (at.astype(np.float32), pick(maps['Color']).astype(np.float16), pick(maps['Metalness'])[:, 0].astype(np.float16) if 'Metalness' in maps else np.zeros(len(at), np.float16))
pickle.dump(out, open(os.path.join(out_dir, 'paint%d.pkl' % k), 'wb')); print(k, len(out))
