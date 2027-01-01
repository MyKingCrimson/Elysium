"""Holes in the ground (one falls into the sea under the land) and the missing triangles for them.
python3 ground_holes.py scene.pkl holes2.json out.json   holes2.json: [x, z, sx, sz, area, rim height] from the 4 stud raster
A hole beside a mine's mouth or a cave's entrance is left open. Corners come from the triangles round the hole, nothing is invented."""
import sys, json, pickle, collections, numpy as np
from scipy.spatial import Delaunay, cKDTree
from scipy import ndimage as N
d = pickle.load(open(sys.argv[1], 'rb')); H = json.load(open(sys.argv[2])); P, Z, R = d['P'], d['size'], d['R']; nm, pa = d['name'], d['parent']; E = np.einsum('nij,nj->ni', np.abs(R), Z/2)
solid = d['col'] & (P[:, 1]+E[:, 1] > -35) & (P[:, 1] > -500); wed = (d['cls'] == 'WedgePart') & solid & (Z.min(1) < 8); S, NEAR = 1.0, float(sys.argv[4]) if len(sys.argv) > 4 else 5
def path(r):
    q = []
    while r in nm and len(q) < 9: q.append(nm[r]); r = pa.get(r)
    return q[::-1]
def span(i, X, Y):
    """the heights between which the part lies over every column"""
    h, r, p = Z[i]/2, R[i], P[i]; pl = [(np.eye(3)[j]*g, h[j]) for j in range(3) for g in (1, -1)]
    if d['cls'][i] == 'WedgePart': pl[2] = (np.array([0, Z[i, 2], -Z[i, 1]])/np.hypot(Z[i, 1], Z[i, 2]), 0.)
    lo, hi = np.full(X.shape, -1e9), np.full(X.shape, 1e9)
    for n, o in pl:
        g = r @ n; v = o+.02-g[0]*(X-p[0])-g[2]*(Y-p[2])
        if g[1] > 1e-6: hi = np.minimum(hi, v/g[1])
        elif g[1] < -1e-6: lo = np.maximum(lo, v/g[1])
        else: hi = np.where(v < 0, -1e9, hi)
    return lo <= hi, hi+p[1]
def corners(i):
    h = Z[i]/2; q = int(np.argmin(Z[i])); out = None
    if q != 0: return np.zeros((0, 3))
    u = h[0]*np.sign(R[i][1, 0]); return np.array([[u, -h[1], -h[2]], [u, -h[1], h[2]], [u, h[1], h[2]]]) @ R[i].T+P[i]
out, left = [], []
for hx, hz, sx, sz, area, rim in H:
    if rim is None or rim < 0 or rim > 1400 or area < 30: continue
    M = 110; x0, x1, z0, z1 = hx-sx/2-M, hx+sx/2+M, hz-sz/2-M, hz+sz/2+M; near = np.nonzero(solid & (P[:, 0]+E[:, 0] > x0) & (P[:, 0]-E[:, 0] < x1) & (P[:, 2]+E[:, 2] > z0) & (P[:, 2]-E[:, 2] < z1) & (P[:, 1] < 1500))[0]
    names = collections.Counter(path(int(d['ref'][i]))[3] if len(path(int(d['ref'][i]))) > 3 else '' for i in near if wed[i] or 'Ground' in path(int(d['ref'][i])))
    if any(n.startswith('Mine_') or n in ('CaveGround', 'Land_Bridge', 'BrokenBridgeGround', 'The City of Kairos', 'Land_Pass', 'PlatinumGoldCave', 'RubyCave', 'AmethystCave', 'SapphireCave') for n in names): left.append([hx, hz, 'a mouth, a ravine or a built place']); continue
    X, Y = np.meshgrid(np.arange(x0, x1, S), np.arange(z0, z1, S), indexing='ij'); cov = np.zeros(X.shape, bool); top = np.full(X.shape, -1e9)
    for i in near:
        a, b = max(0, int((P[i, 0]-E[i, 0]-x0)/S)-1), int((P[i, 0]+E[i, 0]-x0)/S)+2; c, e = max(0, int((P[i, 2]-E[i, 2]-z0)/S)-1), int((P[i, 2]+E[i, 2]-z0)/S)+2
        k, t = span(i, X[a:b, c:e], Y[a:b, c:e]); cov[a:b, c:e] |= k; q = top[a:b, c:e]; q[k] = np.maximum(q[k], t[k])
    L, n = N.label(~cov); ins = [j for j in np.unique(L) if j and (L == j).sum() > 8 and abs(X[L == j]-hx).min() < sx/2+8 and abs(Y[L == j]-hz).min() < sz/2+8]; hole = np.isin(L, ins)
    if not hole.any(): left.append([hx, hz, 'closed at 1 stud']); continue
    V = [corners(i) for i in near if wed[i]]; V = np.concatenate(V) if V else np.zeros((0, 3)); dist = N.distance_transform_edt(~hole)*S
    gi = np.clip(((V[:, [0, 2]]-[x0, z0])/S).round().astype(int), 0, np.array(X.shape)-1); inside = (V[:, 0] > x0) & (V[:, 0] < x1) & (V[:, 2] > z0) & (V[:, 2] < z1); V = V[inside & (dist[gi[:, 0], gi[:, 1]] < NEAR)]
    if len(V) < 3: left.append([hx, hz, 'no corners']); continue
    keep = [] # one corner per place, the highest
    for v in V[np.argsort(-V[:, 1])]:
        if all(np.hypot(v[0]-k[0], v[2]-k[2]) > 1.5 for k in keep): keep.append(v)
    V = np.array(keep)
    if len(V) < 3: left.append([hx, hz, 'no corners']); continue
    T = Delaunay(V[:, [0, 2]]); tris = []; fill = np.zeros_like(hole)
    who = T.find_simplex(np.stack([X.ravel(), Y.ravel()], 1)).reshape(X.shape)
    for j, s in enumerate(T.simplices):
        k = who == j; c = k.sum()
        if c and hole[k].sum() > 3 and hole[k].mean() > .25: tris.append(V[s].round(2).tolist()); fill |= k
    rest = float((hole & ~fill).sum())*S*S
    out.append(dict(at=[round(hx), round(float(np.median(V[:, 1]))), round(hz)], hole=float(hole.sum()), rest=rest, over=float((fill & ~hole).sum()), tris=tris, longest=round(max([0]+[max(np.linalg.norm(np.subtract(t[a], t[b])) for a, b in ((0, 1), (1, 2), (0, 2))) for t in tris])), names=names.most_common(3)))
json.dump(dict(holes=out, left=left), open(sys.argv[3], 'w'))
print(len(out), 'holes', sum(len(o['tris']) for o in out), 'triangles; left open', len(left))
for o in out: print(o['at'], 'hole', round(o['hole']), 'rest', round(o['rest']), 'over', round(o['over']), len(o['tris']), 'longest', o['longest'], o['names'][:2])
print(left)
