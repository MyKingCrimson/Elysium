"""Walks and swims through the Sapphire Cave's new mouth outside Studio.   python3 walk_grotto.py <out folder of grotto.py> <land .npz> <old mine .npz>"""
import game, numpy as np, sys, json, math; from mathutils.bvhtree import BVHTree; from mathutils import Vector as Q
d = np.load(sys.argv[1] + '/solid.npz'); J = json.load(open(sys.argv[1] + '/mouth.json')); H = np.load(sys.argv[2]); M = np.load(sys.argv[3]); S = [d[k] for k in d]; W = lambda P: np.stack([P[:, 1], -P[:, 0], P[:, 2]], -1)   # drawing -> map frame
q = M['OldStone_cut_01|P']; S.append(np.stack([-q[:, 1], q[:, 0], q[:, 2]], -1)); h = H['H'] - 48; xs = H['xs'] - 2480; ys = -(H['zs'] - 2260); T = []
for i in range(len(ys) - 1):
    for j in range(len(xs) - 1):
        q = [(xs[j], ys[i], h[i, j]), (xs[j + 1], ys[i], h[i, j + 1]), (xs[j + 1], ys[i + 1], h[i + 1, j + 1]), (xs[j], ys[i + 1], h[i + 1, j])]
        if not np.isnan([a[2] for a in q]).any(): T += [q[0], q[1], q[2], q[0], q[2], q[3]]
nm = [k for k in d] + ['OldStone', 'land']; S.append(np.array(T)); own = np.repeat(np.arange(len(S)), [len(s) // 3 for s in S]); A = np.concatenate(S); tr = BVHTree.FromPolygons(A.tolist(), np.arange(len(A)).reshape(-1, 3).tolist())
m2 = lambda L: np.array([(p[2], p[0], p[1]) for p in L], float)                 # mine studs (x, up, z) -> map frame (east = z, north = x, up)
way = m2(J['way']); end = m2([(-4, -2, 0), (2, -4.7, 0), (10, -8.1, 0), (17.5, -12.5, 0), (24, -16, 0), (34, -23, 0)]); L = np.r_[way[:1] + (way[:1] - way[1:2]) * 2.5, way, end]; s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]
t = np.arange(0, s[-1], .5); L = np.stack([np.interp(t, s, L[:, k]) for k in range(3)], -1); bad = {}; prev = {}; line, PR = [], []
for i in range(len(L) - 1):
    t = L[i + 1] - L[i]; t[2] = 0; t /= np.linalg.norm(t); sd = np.array([-t[1], t[0], 0])
    for o in (-2, -1, 0, 1, 2):
        p = L[i] + sd * o; z0 = prev.get(o, L[i][2] + 1); r = tr.ray_cast(Q((p[0], p[1], z0 + 3.5)), Q((0, 0, -1)), 30); b = lambda k, v='': bad.setdefault((k, o), []).append((round(-p[1], 1), v))
        if r[0] is None: b('no floor'); continue
        z = r[0][2]; u = tr.ray_cast(Q((p[0], p[1], z + .3)), Q((0, 0, 1)), 12)
        if o in prev and abs(z - z0) > 1.9: b('step', round(z - z0, 1))
        if u[0] is not None and u[3] < 5.6: b('roof', round(u[3] + .3, 1))
        for zz in (2.4, 3.4, 4.8):
            f = tr.ray_cast(Q((p[0], p[1], z + zz)), Q(t), 1.)
            if f[0] is not None: b('wall ' + nm[own[f[2]]], zz)
        prev[o] = z
        if o == 0 and i % 4 == 0: PR.append([round(float(q), 2) for q in (p[1], z, p[0])])
        if o == 0 and i % 8 == 0: line.append((round(-p[1], 1), round(z, 1), nm[own[r[2]]]))
J['probes'] = [q for q in PR if -34 < q[0] < 24]; json.dump(J, open(sys.argv[1] + '/mouth.json', 'w')); print('floor (x out of the hill, height):', line); print('dry walk', len(L) // 2, 'studs', {k: (len(v), v[:3]) for k, v in sorted(bad.items())} or 'clean')
# a swimmer, 2 studs thick, any of a few lines through the arch
for o, dz in ((-1.5, 3.5), (0, 3.5), (1.5, 3.5), (0, 5.)):
    hit = []
    for i in range(len(L) - 2):
        if L[i][1] < -4: continue
        a = L[i] + (o, 0, dz); a[2] = min(a[2], -2); e = L[i + 1] + (o, 0, dz); e[2] = min(e[2], -2)
        for k in ((0, 0, 0), (1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)): r = tr.ray_cast(Q(a + k), Q(e - a), np.linalg.norm(e - a)); r[0] is not None and hit.append((round(-a[1], 1), nm[own[r[2]]]))
    print('swim', o, dz, hit[:4] or 'free')
g = np.random.default_rng(1); leak = {}
for e in [(0, -y, z) for y, z in ((6, -2), (0, -2), (0, 4), (-6, -4), (-12, -6), (-17, -9), (-20, -10), (-24, -13))]:
    for _ in range(1500):
        u = g.normal(size=3); u /= np.linalg.norm(u); r = tr.ray_cast(Q(e), Q(u))
        if r[0] is None and not (u[2] > -.1 and -u[1] > -.35 or u[2] < .1 and u[1] > .8 and abs(u[0]) < .25 or u[1] > .6 and abs(e[0] + u[0] * (20 - e[1]) / u[1]) < 5 and -14 < e[2] + u[2] * (20 - e[1]) / u[1] < -3): leak.setdefault(e, []).append(u)
print('rays out', {k: (len(v), np.round(v[:3], 2).tolist()) for k, v in leak.items()} or 'none (sky apart)')
for z0 in (60,): # from above nothing may fall through
    hole = [(x, y) for x in np.arange(-44, 130, 1.) for y in np.arange(-130, 48, 1.) if tr.ray_cast(Q((x, y, 90)), Q((0, 0, -1)))[0] is None and abs(x) < 125]; print('open from above', len(hole), hole[::max(1, len(hole) // 12)])
