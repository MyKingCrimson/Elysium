#!/usr/bin/env python3
"""The unseen ground and walls one really stands on. Roblox turns a hollow rock mesh into rough solid blocks that fill the tunnel, so the
models carry no collision of their own: this makes a coarse copy of the rock near the ways out of triangles, and a box for every beam and stone.
    python3 collide.py <mine> [...]     writes OUT/<mine>/<Site>.solid.json: tris [[surface, 9 numbers]], boxes [[surface, piece, mesh name, middle, axes, size]]"""
import bpy, bmesh, sys, os, json, numpy as np, fast_simplification as fs
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree, ConvexHull
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE]
OUT = os.environ.get('OUT', '/mnt/project-files/mines/game')
SHELL = {'Rock', 'Floor', 'Land', 'Turf', 'CoalFace', 'Root'}; FLOOR = {'Floor', 'Turf'}
NONE = {'Iron', 'Rope', 'Foliage', 'FoliageGlow', 'MushGill', 'MushCap', 'Heart'}   # one walks through these
REACH, RATIO = 9., .08                                          # studs from a floor; share of the triangles kept


def split(V, F):
    """loose pieces of a mesh"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    k = np.round(V, 2); u, inv = np.unique(k, axis=0, return_inverse=True); inv = inv.ravel(); f = inv[F]
    n, lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (len(u),) * 2), directed=False)
    L = lab[f[:, 0]]; return [(u, f[L == i]) for i in np.unique(L)]


def obb(P):
    """smallest box round the points, tried along every face of their hull"""
    h = ConvexHull(P, qhull_options='QJ'); H = P[h.vertices]; best = None; N = np.unique(np.round(h.equations[:, :3], 2), axis=0)
    for n in N[:200]:
        n = n / np.linalg.norm(n); a = np.cross(n, [0, 0, 1.] if abs(n[2]) < .9 else [1., 0, 0]); a /= np.linalg.norm(a); b = np.cross(n, a)
        q = np.c_[H @ a, H @ b]
        for t in np.linspace(0, np.pi / 2, 12, False):
            c, s = np.cos(t), np.sin(t); r = np.c_[q[:, 0] * c + q[:, 1] * s, -q[:, 0] * s + q[:, 1] * c]; lo, hi = np.r_[r.min(0), (H @ n).min()], np.r_[r.max(0), (H @ n).max()]; vol = np.prod(hi - lo)
            if best is None or vol < best[0]: best = (vol, np.array([a * c + b * s, -a * s + b * c, n]), lo, hi)
    vol, R, lo, hi = best; return R, (lo + hi) / 2 @ R, hi - lo, h.volume / max(vol, 1e-6), h


def main(m):
    f = next(x for x in os.listdir(f'{OUT}/{m}') if x.endswith('.glb')); s = f[:-4]; d = json.load(open(f'{OUT}/{m}/{s}.json')); part = {p['name']: p for p in d['parts']}
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{OUT}/{m}/{f}')
    A, FL, props, V_, F_, S_ = 0, [], [], [], [], []
    for o in bpy.data.objects:
        p = part.get(o.name)
        if o.type != 'MESH' or not p or p['mat'] in NONE: continue
        t = o.data.copy(); t.transform(o.matrix_world); t.calc_loop_triangles(); V = np.array([v.co[:] for v in t.vertices], float); F = np.array([q.vertices[:] for q in t.loop_triangles])
        if not len(F): continue
        if p['mat'] in SHELL and not p.get('move'):
            V_.append(V); F_.append(F + A); A += len(V); S_ += [p['mat']] * len(F)
            if p['mat'] in FLOOR: FL.append(V[F].mean(1))
        else: props.append((p, V, F))
    V, F, S_ = np.concatenate(V_), np.concatenate(F_), np.array(S_); L = [np.array(w, float).reshape(-1, 3) for w in d['ways'].values()]; L = [np.concatenate([a + (b - a) * np.linspace(0, 1, max(2, int(np.linalg.norm(b - a))))[:, None] for a, b in zip(w, w[1:])]) for w in L]; FL = np.concatenate(FL + [np.stack([w[:, 0], -w[:, 2], w[:, 1]], 1) for w in L]); near = cKDTree(FL); C = V[F].mean(1); owner = cKDTree(C)
    u, inv = np.unique(np.round(V / .05).astype(int), axis=0, return_inverse=True); W = np.zeros((len(u), 3)); W[inv.ravel()] = V; G = inv.ravel()[F]; G_ok = (G[:, 0] != G[:, 1]) & (G[:, 1] != G[:, 2]) & (G[:, 2] != G[:, 0]); G = G[G_ok]; S_, C = S_[G_ok], C[G_ok]; owner = cKDTree(C)
    v, g = fs.simplify(W.astype(np.float32), G.astype(np.int32), target_reduction=1 - RATIO, agg=8); v = v.astype(float); T = BVHTree.FromPolygons(v.tolist(), g.tolist())
    c = v[g].mean(1); corner = np.stack([near.query(v[g][:, i])[0] for i in range(3)] + [near.query(c)[0]]).min(0); g = g[corner < REACH]
    tris = [(str(S_[owner.query(v[q].mean(0))[1]]), v[q]) for q in g]
    # what the coarse copy lost is laid as it is
    flat = np.isin(S_, list(FLOOR)); N = np.cross(W[G][:, 1] - W[G][:, 0], W[G][:, 2] - W[G][:, 0]); area = np.linalg.norm(N, axis=1) / 2; lost = 0
    for i in np.where((near.query(C)[0] < REACH) & (area > .3))[0]:
        if T.find_nearest(Vector(C[i]))[3] > (.7 if flat[i] else 1.5): tris.append((str(S_[i]), W[G[i]])); lost += 1
    boxes = []; hulls = 0
    for p, V, F in props:
        for v, q in split(V, F):
            P = v[np.unique(q)]; ext = np.ptp(P, axis=0)
            if ext.max() < 1.6 or len(P) < 4 or (not p.get('move') and near.query(P)[0].min() > REACH): continue
            try: R, mid, size, fill, h = obb(P)
            except Exception: continue
            if np.sort(size)[1] < .3: continue
            if fill > .62 or size.max() < 5 or (p['mat'].startswith('Crystal') or p['mat'] == 'Step') and fill > .3:
                k = .8 if fill < .62 else 1.; boxes.append((p['mat'], p.get('move') or '', p['name'], mid, R, np.maximum(size * k, .1)))
            else:                                               # a crooked thing: the thing itself, coarse
                a, b = (v, q) if len(q) < 60 else fs.simplify(v.astype(np.float32), q.astype(np.int32), target_count=240 if p['mat'] == 'Root' else 40, agg=8)
                tris += [(p['mat'], a[x], p.get('move') or '', p['name']) for x in b]; hulls += 1
    rb = lambda P: [round(float(k), 1) for k in np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1).ravel()]
    M = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float); out = []
    for mat, mv, nm, mid, R, size in boxes:
        E = (M @ R.T)                                            # columns = the box's own axes in game coordinates
        if np.linalg.det(E) < 0: E[:, 2] *= -1
        out.append([mat, mv, nm, *[round(float(k), 2) for k in M @ mid], *[round(float(k), 4) for k in E.ravel()], *[round(float(k), 2) for k in size]])
    json.dump(dict(tris=[[t[0], *rb(np.asarray(t[1], float)), *t[2:]] for t in tris], boxes=out), open(f'{OUT}/{m}/{s}.solid.json', 'w'))
    print(f'R {s}: {len(tris)} triangles ({lost} laid as they are), {len(out)} boxes, {hulls} crooked things', flush=True)


if __name__ == '__main__':
    for m in sys.argv[1:]: main(m)
