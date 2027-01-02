"""Walks the Diamond Cave's pieces outside Studio.   python3 walk_chimney.py <out folder of chimney.py> <land heights .npz>
Floor under every half stud of every way, no step over 1.6 studs either way, room for a body, nothing in the way, no ray out of the rock."""
import bpy, numpy as np, sys, json, math; from mathutils.bvhtree import BVHTree; from mathutils import Vector as Q
d = np.load(sys.argv[1] + '/solid.npz'); J = json.load(open(sys.argv[1] + '/diamond.json')); H = np.load(sys.argv[2]); S = [d[k] for k in d if k.startswith('Glow_great') or not k.startswith(('Glow', 'Core', 'Move_'))]
h = H['H'] - 478; xs = H['xs'] - 3504; ys = -(H['zs'] + 10728); T = []
for i in range(len(ys) - 1):
    for j in range(len(xs) - 1):
        q = [(xs[j], ys[i], h[i, j]), (xs[j + 1], ys[i], h[i, j + 1]), (xs[j + 1], ys[i + 1], h[i + 1, j + 1]), (xs[j], ys[i + 1], h[i + 1, j])]
        if not np.isnan([a[2] for a in q]).any(): T += [q[0], q[1], q[2], q[0], q[2], q[3]]
A = np.concatenate([*S, np.array(T)]); tr = BVHTree.FromPolygons(A.tolist(), np.arange(len(A)).reshape(-1, 3).tolist()); dn = lambda L: np.array([(p[0], -p[2], p[1]) for p in L], float)
way, side, ax = dn(J['way']), dn(J['side']), dn([J['axis']])[0]; n = next(i for i in range(len(way)) if np.hypot(*(way[i] - ax)[:2]) < 33); out_ = way[0] - way[3]; out_ /= np.linalg.norm(out_)
ring = lambda r, a, z: ax + np.array([r * math.cos(a), r * math.sin(a), z]); PH = 2.035 - 5.9
P = lambda r, a, z: ax + np.array([r * math.cos(a - PH) , r * math.sin(a - PH), z]); R_ = lambda a: -a
def dense(L, st=.5):
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; t = np.arange(0, s[-1], st); return np.stack([np.interp(t, s, L[:, k]) for k in range(3)], -1)
ways = {'in': (np.r_[[way[0] + out_ * 40], way[:n + 1]], 4), 'stair': (way[n:], 2), 'side': (np.r_[dn([J['crown']]), side], 2)}
for nm, (L, wd) in ways.items():
    L = dense(L); bad = {}; prev = {}
    for i in range(len(L) - 1):
        t = L[i + 1] - L[i]; t[2] = 0; t /= np.linalg.norm(t); sd = np.array([-t[1], t[0], 0])
        for o in range(-wd, wd + 1):
            p = L[i] + sd * o; z0 = prev.get(o, L[i][2] + 1); r = tr.ray_cast(Q((p[0], p[1], z0 + 4)), Q((0, 0, -1)), 40)
            def b(k, v=''): bad.setdefault((k, o), []).append((i // 2, v, tuple(np.round(p, 1))))
            if r[0] is None: b('no floor'); continue
            z = r[0][2]; u = tr.ray_cast(Q((p[0], p[1], z + .3)), Q((0, 0, 1)), 12)
            if o in prev and abs(z - z0) > 1.6: b('step', round(z - z0, 1))
            if u[0] is not None and u[3] < 6.2: b('roof', round(u[3] + .3, 1))
            for zz in (1.8, 3., 4.8):
                f = tr.ray_cast(Q((p[0], p[1], z + zz)), Q(t), 1.2)
                if f[0] is not None: b('wall', zz)
            prev[o] = z
    print(nm, len(L) // 2, 'studs;', {k: (len(v), v[:3]) for k, v in sorted(bad.items())} or 'clean')
g = np.random.default_rng(1); leak = {}; eyes = [way[i] + (0, 0, 6) for i in range(4, n, 5)] + [side[i] + (0, 0, 4) for i in range(2, len(side), 4)] + [ax + (4, 3, z) for z in range(-70, 60, 15)]; mouth = way[0]
for e in eyes:
    for _ in range(2500):
        u = g.normal(size=3); u /= np.linalg.norm(u); r = tr.ray_cast(Q(e), Q(u))
        if r[0] is None:
            k = ((mouth - e) @ out_) / (u @ out_) if u @ out_ > .01 else -1; w = e + u * max(k, 0)
            if k > 0 and np.hypot(*(w - mouth)[:2]) < 17 and w[2] < 22: continue
            leak.setdefault(tuple(e.round()), []).append(u)
print('rays out', sum(map(len, leak.values())), 'of', len(eyes) * 2500, {k: (len(v), np.round(np.mean(v, 0), 1).tolist()) for k, v in list(leak.items())[:14]})
