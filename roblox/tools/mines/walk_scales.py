"""Walks the Platinum Cave's pieces outside Studio.   python3 walk_scales.py <out folder of scales.py> <land .npz>
Ways on foot, every stone in every lean (nothing touches, one can step over), no ray out of the rock, no hole from above."""
import game, numpy as np, sys, json, math; from mathutils.bvhtree import BVHTree; from mathutils import Vector as Q
d = np.load(sys.argv[1] + '/solid.npz'); J = json.load(open(sys.argv[1] + '/platinum.json')); H = np.load(sys.argv[2]); w = lambda p: np.array([p[0], -p[2], p[1]], float); mv = {p['name']: p['move'] for p in J['parts'] if p.get('move')}; SC = J['scales']
h = H['H'] - 349.4; X = 1448 - H['xs']; Y = H['zs'] + 6280; T = []
for i in range(len(Y) - 1):
    for j in range(len(X) - 1):
        q = [(X[j], Y[i], h[i, j]), (X[j + 1], Y[i], h[i, j + 1]), (X[j + 1], Y[i + 1], h[i + 1, j + 1]), (X[j], Y[i + 1], h[i + 1, j])]
        if not np.isnan([a[2] for a in q]).any(): T += [q[0], q[1], q[2], q[0], q[2], q[3]]
nm = [k for k in d if k not in mv] + ['land']; S = [d[k] for k in nm[:-1]] + [np.array(T)]; own = np.repeat(np.arange(len(S)), [len(s) // 3 for s in S]); tree = lambda P: BVHTree.FromPolygons(P.tolist(), np.arange(len(P)).reshape(-1, 3).tolist()); tr = tree(np.concatenate(S))
def frame(s, lean): y, b = math.radians(s['yaw']), math.radians(lean); return np.array([[math.cos(y), math.sin(y), 0], [-math.sin(y), math.cos(y), 0], [0, 0, 1]]).T @ np.array([[math.cos(b), 0, -math.sin(b)], [0, 1, 0], [math.sin(b), 0, math.cos(b)]]), w(s['at'])
def placed(n, lean, heap=True): R, t = frame(SC[n], lean); P = np.concatenate([d[k] for k, m in mv.items() if m == n and (heap or k.startswith('Move'))]); return P @ R.T + t
def along(name, L, wd, tr=tr, own=own, nm=nm, step=1.7):
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; t = np.arange(0, s[-1], .5); L = np.stack([np.interp(t, s, L[:, k]) for k in range(3)], -1); bad = {}; prev = {}; tops = []
    for i in range(len(L) - 1):
        t = L[i + 1] - L[i]; t[2] = 0; t /= np.linalg.norm(t); sd = np.array([-t[1], t[0], 0])
        for o in range(-wd, wd + 1):
            p = L[i] + sd * o; z0 = prev.get(o, L[i][2] + .5); r = tr.ray_cast(Q((p[0], p[1], z0 + 3.5)), Q((0, 0, -1)), 30); b = lambda k, v='': bad.setdefault((k, o), []).append((i // 2, v))
            if r[0] is None: b('no floor'); continue
            z = r[0][2]; u = tr.ray_cast(Q((p[0], p[1], z + .3)), Q((0, 0, 1)), 12)
            if o in prev and abs(z - z0) > step: b('step', round(z - z0, 1))
            if u[0] is not None and u[3] < 6: b('roof ' + nm[own[u[2]]], round(u[3] + .3, 1))
            for zz in (2., 3.2, 4.8):
                f = tr.ray_cast(Q((p[0], p[1], z + zz)), Q(t), 1.)
                if f[0] is not None: b('wall ' + nm[own[f[2]]], zz)
            prev[o] = z
            if o == 0: tops.append([*p[:2], z])
    print(name, len(L) // 2, 'studs;', {k: (len(v), v[:3]) for k, v in sorted(bad.items())} or 'clean'); return np.array(tops)
W = np.array([w(p) for p in J['outside']]); M = np.array([w(p) for p in J['way']]); a = along('outside and in', np.r_[W, M], 2); b = along('climb out of the water', np.array([w(p) for p in J['climb']] + [w(J['shelf']['door'])]), 2)
J['probes'] = [[round(float(q), 2) for q in (p[0], p[2], -p[1])] for p in np.r_[a[::5], b[::5]]]; json.dump(J, open(sys.argv[1] + '/platinum.json', 'w'))
mx = lambda s: abs(s['rest']); LE = {n: (np.linspace(-mx(s), mx(s), 7) if n != 'last' else np.linspace(s['rest'], s['tip'], 14)) for n, s in SC.items()}
for n, s in SC.items():
    st = {}
    for le in LE[n]:
        A = placed(n, le); t = tree(A)
        for i, j in t.overlap(tr):
            k = nm[own[j]]
            if k.startswith('Needle') and n != 'last' and k[7:9] == str(31 + ['one', 'two', 'three', 'four'].index(n)): continue
            st.setdefault(k, set()).add(round(float(le), 1))
        for m, q in SC.items():
            if m != n and m > n:
                for l2 in LE[m][::3]:
                    if t.overlap(tree(placed(m, l2))): st.setdefault(m, set()).add(round(float(le), 1))
    print(n, 'touches', {k: sorted(v) for k, v in st.items()} or 'nothing')
# from one to the next: where somebody steps off, how far it is and how high
nxt = [('door', 'one', -1), ('one', 'two', 0), ('two', 'low', 1), ('low', 'three', -1), ('three', 'mid', 1), ('mid', 'four', -1), ('four', 'top', 1)]; end = lambda n, e, le: (lambda R, t: R @ np.array([e * (SC[n]['half'] - .8), 0, 0]) + t)(*frame(SC[n], le))
print('ends at rest:', {(n, e): [round(float(q), 1) for q in end(n, e, SC[n]['rest'])] for n in ('one', 'two', 'three', 'four') for e in (-1, 1)}, 'shelves', {k: q[1] for k, q in J['shelf'].items()})
def prof(n, le): # height of the stone's top along its middle and edges, in its own frame
    s = SC[n]; t = tree(np.concatenate([d[k] for k in mv if mv[k] == n and k.startswith('Move')])); a = -s['half'] if n != 'last' else -4.5; o = []
    for v_ in (-1.5, 0, 1.5): o.append([r[0][2] if (r := t.ray_cast(Q((x, v_, 9)), Q((0, 0, -1))))[0] is not None else None for x in np.arange(a, s['half'] + 1, 1.)])
    return o
for n in SC: P = prof(n, 0); print(n, 'top uneven', [(round(min(q for q in r if q is not None), 1), round(max(q for q in r if q is not None), 1), [i for i, q in enumerate(r) if q is None]) for r in P])
solid = {**{k: d[k] for k in nm[:-1]}}
def rim(P, c, r=9): q = P[(np.linalg.norm(P[:, :2] - c[:2], axis=1) < r)]; return q
bedt = d['Bed'].reshape(-1, 3, 3)
def hop(a, b, la, lb, e1, e2):
    def pts(n, e, le):
        if n in SC: R, t = frame(SC[n], le); s = SC[n]; x = np.linspace(-s['wide'] * .8, s['wide'] * .8, 9); return np.stack([np.full(9, e * (s['half'] - .5)), x, 0 * x], -1) @ R.T + t
        z = J['shelf'][n][1]; q = bedt[np.abs(bedt[:, :, 2] - z + .05).max(1) < .02].reshape(-1, 3); return q
    A, B = pts(a, e1, la), pts(b, e2, lb); D = np.linalg.norm(A[:, None, :2] - B[None, :, :2], axis=2); i, j = np.unravel_index(D.argmin(), D.shape); return round(float(D[i, j]), 1), round(float(B[j, 2] - A[i, 2]), 1)
lean = lambda n, w: abs(SC[n]['rest']) * np.clip(((1.7 if n == 'four' else 2.2) - w) / 1.5, -1, 1) * np.sign(SC[n]['rest'])
for a, b, e1, e2 in (('door', 'one', 0, -1), ('one', 'two', 1, -1), ('two', 'low', 1, 0), ('low', 'three', 0, -1), ('three', 'mid', 1, 0), ('mid', 'four', 0, -1), ('four', 'top', 1, 0)):
    o = {}
    for w_ in (1, 2, 3): # weight of who comes off the stone; onto a stone that stands at rest
        o[w_] = hop(a, b, lean(a, w_) if a != 'one' else SC['one']['rest'], SC[b]['rest'] if b in SC else 0, e1, e2) if a in SC else hop(a, b, 0, SC[b]['rest'], e1, e2)
    print('hop', a, b, '(wide, up) by weight', o)
print('last at its foot', hop('last', 'door', SC['last']['tip'], 0, 1, 0))
g = np.random.default_rng(1); leak = {}; mouth = w(J['outside'][-1]); out_ = np.array([-.5, .866, 0])
for e in [(88, 0, z) for z in (-40, -10, 20, 50)] + [m + (0, 0, 5) for m in M[3::2]] + [w(p) + (0, 0, 5) for p in J['climb'][::8]] + [w(q) + (0, 0, 5) for q in J['shelf'].values()]:
    e = np.array(e, float)
    for _ in range(900):
        u = g.normal(size=3); u /= np.linalg.norm(u); r = tr.ray_cast(Q(e), Q(u))
        if r[0] is None:
            k = ((mouth - e) @ out_) / (u @ out_) if u @ out_ > .01 else -1; p = e + u * max(k, 0)
            if k > 0 and np.linalg.norm((p - mouth)[:2]) < 13 and p[2] < 50: continue
            leak.setdefault(tuple(e.round()), []).append(u)
print('rays out', {k: (len(v), np.round(np.mean(v, 0), 1).tolist()) for k, v in leak.items()} or 'none')
hole = [(x, y) for x in np.arange(-60, 90, 1.5) for y in np.arange(-80, 80, 1.5) if tr.ray_cast(Q((x, y, 300)), Q((0, 0, -1)))[0] is None]; print('open from above', len(hole), hole[::max(1, len(hole) // 10)])
