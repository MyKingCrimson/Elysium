"""The Diamond Cave (the old volcano that breathes) as pieces for Roblox.   python3 chimney.py <outside.npz> <chimney.npz> <out folder>

The two dumps come from the drawing (project folder mines/cave-looks-2jan/src/diamond.py with DUMP=<file>, views far and quiet).
Writes DiamondCave.glb, diamond.json (pieces, poses, ways, air, places) and solid.npz for the walk test (walk_chimney.py).
Here: studs from the mine's own zero, x east, y north, z up; the zero stands in the world at (3504, 478, -10728), no turn.
"""
import sys, json, os, math, numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt
from game import cores, Out, decimate, split, vnorm, noise, up
from mathutils.bvhtree import BVHTree
from mathutils import Vector as Q
sys.path.insert(0, '/mnt/project-files/mines/cave-looks-2jan/src'); from look import volume
fa, fb, out = sys.argv[1:4]; os.makedirs(out, exist_ok=True); A, B = np.load(fa), np.load(fb); g = np.random.default_rng(8); O = Out()
V = lambda *a: np.array(a, float); ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
PH = 2.035 - 5.9; RP = np.array([[math.cos(PH), math.sin(PH), 0], [-math.sin(PH), math.cos(PH), 0], [0, 0, 1]]); pipe = lambda p: np.asarray(p, float) @ RP + V(1, -1, 0)
RO = np.array([[-.5, .866, 0], [-.866, -.5, 0], [0, 0, 1]]); outer = lambda p: np.asarray(p, float) @ RO + V(-52, 105, 0)
LOW = -78.; CROWN = 32.

# ---------- the two tubes: the way in, and the old side tube from the Crown down to it
pol = lambda r, a, z: pipe(V(r * math.cos(a), r * math.sin(a), z))
PATH = lambda x: -1.5 * ss(-10, 20, x) + 5 * ss(-16, -52, x) + 1.9 * ss(-56, -84, x)
MAIN = np.array([outer(V(x, PATH(x), 0)) for x in np.arange(3, -85, -2.)])
k = np.linspace(0, 1, 60); SIDE = [pol(33.5, 2.50, CROWN), pol(40, 2.50, CROWN), pol(46, 2.51, CROWN)] + [pol(54 + 15 * float(ss(.80, 1, q)), 2.57 + 3.28 * q, CROWN - 31.6 * float(ss(-.02, 1.0, q) * .35 + q * .65)) for q in k]; SIDE = np.array(SIDE)
for _ in range(3): SIDE[1:-1] = (SIDE[:-2] + SIDE[1:-1] * 2 + SIDE[2:]) / 4
def near(P, L): # nearest point on a polyline: how far sideways, its height there, studs along
    a, b = L[:-1, :2], L[1:, :2]; d = b - a; ln = np.linalg.norm(d, axis=1); best = np.full(len(P), 1e9); z = np.zeros(len(P)); s = np.zeros(len(P)); at = np.r_[0, np.cumsum(ln)]
    for i in range(len(a)):
        t = np.clip(((P[:, :2] - a[i]) @ d[i]) / ln[i] ** 2, 0, 1); q = np.linalg.norm(P[:, :2] - a[i] - t[:, None] * d[i], axis=1) + 0.; m = q < best; best[m] = q[m]; z[m] = (L[i, 2] + t * (L[i + 1, 2] - L[i, 2]))[m]; s[m] = (at[i] + t * ln[i])[m]
    return best, z, s
LM = np.linalg.norm(np.diff(MAIN[:, :2], axis=0), axis=1).sum(); LS = np.linalg.norm(np.diff(SIDE[:, :2], axis=0), axis=1).sum()
def hollow(P):
    d, z, s = near(P, MAIN); w = 13.2 - 2.6 * ss(LM - 22, LM - 6, s) + .5 * np.sin(s * .5); h = 15.5 - 1.5 * ss(LM - 22, LM - 6, s); zz = P[:, 2]; a = (np.sqrt((d / w) ** 2 + (np.maximum(zz - 1.5, 0) / h) ** 2) - 1) * 11; a = np.maximum(a, (.22 * np.sin(s * 1.1) + .012 * d ** 2) - zz)
    e, zs, t = near(P, SIDE); w = 5.6 + .5 * np.sin(t * .31) + .8 * np.sin(t * .11 + 1); h = 10.6 + .8 * np.sin(t * .23); b = (np.sqrt((e / w) ** 2 + (np.maximum(zz - zs - 1.2, 0) / h) ** 2) - 1) * 5.2; b = np.maximum(b, (zs + .12 * np.sin(t * .9) + .03 * e ** 2) - zz)
    return np.minimum(a, b)
lo, hi = np.r_[np.minimum(MAIN.min(0), SIDE.min(0))[:2] - 19, -4], np.r_[np.maximum(MAIN.max(0), SIDE.max(0))[:2] + 19, CROWN + 17]
def rock(x, y, z): P = np.stack([x.ravel(), y.ravel(), z.ravel()], -1).astype(float); h = np.concatenate([hollow(q) for q in np.array_split(P, 40)]); return np.maximum(-h, h - 3.2).reshape(x.shape)
def rough(x, y, z, d): P = np.stack([x, y, z], -1).astype(float); zs = np.where(near(P, MAIN)[0] < 15, 0, near(P, SIDE)[1]); return np.where(z - zs < 1.3, .10, .8)
v, f = volume(rock, lo, hi, 1.05, rough, cells=(((11, 8, 6), .9), ((5, 4, 3), .6)), seed=5); m = v[f].mean(1); f = f[hollow(m) < 1.5]
m = v[f].mean(1); rim = outer(V(0, 0, 0)); outx = (m - rim) @ V(-.5, .866, 0); e_ = np.linalg.norm(m[:, :2] - V(1, -1), axis=1); f = f[(outx < 1.2) & (e_ > 35.2)]      # open at the hill and at the chimney
v, f = decimate(v, f, min(1, 15000 / len(f))); tn, tf = vnorm(v, f)
if (tf * 0 + 1).sum() and (hollow(v[f].mean(1) + tf * .5) > hollow(v[f].mean(1) - tf * .5)).mean() > .5: f = f[:, ::-1]; tn, tf = vnorm(v, f)
print('tubes', len(f), 'main', round(LM), 'side', round(LS))

# ---------- basalt: only what somebody can see
def quads(vv, t, h, fn): p = fn(vv).reshape(-1, 4, 3); return p, t.reshape(-1, 4)[:, 0], h.reshape(-1, 4)
SETS = {'Wall': (*quads(B['V0'], B['T0'], B['H0'], pipe),), 'Hang': (*quads(B['V1'], B['T1'], B['H1'], pipe),), 'Bal': (*quads(B['V2'], B['T2'], B['H2'], pipe),), 'Step': (*quads(B['V3'], B['T3'], B['H3'], pipe),), 'Over': (*quads(B['V4'], B['T4'], B['H4'], pipe),), 'Front': (*quads(A['V'], A['T'], A['H'], outer),)}
def tris(p): a = np.stack([p[:, [0, 1, 2]], p[:, [0, 2, 3]]], 1).reshape(-1, 3, 3); return a
T = {k: tris(q[0]) for k, q in SETS.items()}; AR = {k: np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) / 2 for k, t in T.items()}
allt = np.concatenate([t[AR[k] > 1e-4] for k, t in T.items()] + [v[f]]); tree = BVHTree.FromPolygons(allt.reshape(-1, 3).tolist(), np.arange(len(allt) * 3).reshape(-1, 3).tolist())
EY = [pol(r, a, z) for z in np.arange(LOW + 5, 62, 12) for r, n in ((3, 1), (17, 5), (29, 8)) for a in np.arange(n) * 6.283 / n + z]; EY += [q + V(0, 0, h) for q in MAIN[::4] for h in (4, 10)]; EYO = [outer(V(x, y, z)) for x in (8, 22, 45) for y in (-45, -18, 0, 18, 45) for z in (5, 16, 40)]
def seen(t, eyes):
    n = np.cross(t[1] - t[0], t[2] - t[0]); n /= np.linalg.norm(n) + 1e-12; L = np.linalg.norm(np.ptp(t, axis=0)); W = ((1/3, 1/3, 1/3), (.9, .05, .05), (.05, .9, .05), (.05, .05, .9)) if L > 3 else ((1/3, 1/3, 1/3),)
    for w in W:
        p = np.array(w) @ t + n * .04
        for e in eyes:
            d = e - p; l = np.linalg.norm(d)
            if d @ n > .02 * l and l < 130 and tree.ray_cast(Q(p), Q(d / l), l - .01)[0] is None: return True
    return False
EY, EYO = np.array(EY), np.array(EYO)
def keep(k):
    t = T[k]; ok = AR[k] > 1e-4; c = t.mean(1); E_ = EYO if k == 'Front' else EY; out_ = np.zeros(len(t), bool)
    for i in np.flatnonzero(ok): n = np.argsort(np.linalg.norm(E_ - c[i], axis=1))[:26]; out_[i] = seen(t[i], E_[np.r_[n, g.integers(0, len(E_), 8)]])
    return out_
eyes_all = {}
def part(name, P, N, mat, col, size=44, **kw):
    c = P.reshape(-1, 3, 3).mean(1)
    for i, idx in enumerate(split(c, np.arange(len(c)), size)): q = (idx[:, None] * 3 + np.arange(3)).ravel(); O.add(f'{name}_{i+1:02d}', P[q], N[q], None if col is None else col[q], None, mat, **kw)
def dim(P, N): # darker where the rock closes in
    d = g.normal(size=(14, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; o = np.empty(len(P)); key = {}
    for i in range(len(P)):
        k_ = tuple(np.round(np.r_[P[i] * 2, N[i] * 3]).astype(int))
        if k_ not in key:
            s = 0.
            for q in d: w = q + N[i] * 1.02; h = tree.ray_cast(Q(P[i] + N[i] * .12), Q(w / (np.linalg.norm(w) + 1e-9)), 12.); s += 1 if h[0] is None else (h[3] / 12) ** .7
            key[k_] = s / 14
        o[i] = key[k_]
    return .42 + .58 * np.clip(o * 1.45, 0, 1)
for k_, (q, tone, hh) in SETS.items():
    ok = keep(k_); t = T[k_][ok]; tn_ = np.repeat(tone, 2)[ok]; n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); n /= np.linalg.norm(n, axis=1)[:, None]; P = t.reshape(-1, 3); N = np.repeat(n, 3, 0); rimlight = .16 * np.repeat(np.abs(n[:, 2]) > .25, 3) * (np.repeat(np.abs(n[:, 2]) < .97, 3)); c = (.52 + .44 * np.repeat(tn_, 3) + rimlight) * dim(P, N); c = np.clip(np.stack([c, c, c * 1.03], -1), 0, 1)
    print(k_, len(q) * 2, '->', len(t)); part('Basalt_' + k_, P, N, 'Basalt', c, 60 if k_ == 'Front' else 42, solid=k_ in ('Wall', 'Front'))
a = tn[f].reshape(-1, 3); b = np.repeat(tf, 3, 0); N = np.where((a * b).sum(1)[:, None] > .6, a * .5 + b * .5, b); N /= np.linalg.norm(N, axis=1)[:, None]; P = v[f].reshape(-1, 3); fl = tf[:, 2] > .75; c = dim(P, N) * (.86 + .2 * noise(P, 6.)); c = np.stack([c] * 3, -1)
for nm, mk in (('Lava_floor', fl), ('Lava_wall', ~fl)): i = (np.flatnonzero(mk)[:, None] * 3 + np.arange(3)).ravel(); part(nm, P[i], N[i], 'Lava', c[i], 50, solid=True)
# the crust over the fire: black plates, each a little tilted, the fire is a plate below them
gx, gy = np.meshgrid(np.arange(-27, 28, 1.5), np.arange(-27, 28, 1.5), indexing='ij'); from scipy.spatial import Voronoi
p = g.uniform(-30, 30, (260, 2)); vo = Voronoi(p); CP = []
for i, q in enumerate(p):
    R = vo.regions[vo.point_region[i]]
    if -1 in R or not R or np.hypot(*q) > 25: continue
    w = vo.vertices[R]
    if np.abs(w - q).max() > 9: continue
    w = w[np.argsort(np.arctan2(*(w - q).T[::-1]))]; w = q + (w - q) * (1 - .32 / np.linalg.norm(w - q, axis=1).mean() - .03); z = LOW + 1.35 + g.uniform(-.12, .12); tl = g.normal(0, .02, 2); top = np.c_[w, z + (w - q) @ tl]; bot = np.c_[q + (w - q) * 1.03, np.full(len(w), LOW + .3)]; m = V(*q, z + .05); k_ = np.roll(np.arange(len(w)), -1); CP += [np.stack([top, top[k_], np.repeat(m[None], len(w), 0)], 1), np.stack([bot, bot[k_], top[k_]], 1), np.stack([bot, top[k_], top], 1)]
t = pipe(np.concatenate(CP).reshape(-1, 3)).reshape(-1, 3, 3); n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); n /= np.linalg.norm(n, axis=1)[:, None]; part('Crust', t.reshape(-1, 3), np.repeat(n, 3, 0), 'Crust', np.full((len(t) * 3, 3), .8), 60, solid=True)
th = np.linspace(0, 2 * math.pi, 25); t = np.array([[V(0, 0, LOW + .75), V(27.5 * math.cos(a), 27.5 * math.sin(a), LOW + .75), V(27.5 * math.cos(b), 27.5 * math.sin(b), LOW + .75)] for a, b in zip(th[:-1], th[1:])]); part('Fire', pipe(t.reshape(-1, 3)), np.tile(V(0, 0, 1), (72, 1)), 'Fire', None, 90, solid=True)

# ---------- what the feet stand on: dark lava between the small columns, whole and even; and a skin of rock behind the wall, so no slit shows the sky
stair = lambda a: np.where(a > 4.75, 0, LOW + 4 + np.clip((a - .77) / 3.98, 0, 1) * (-LOW - 4))
def sheet(name, r0, a, z, r1, mat='Lava', solid=True, down=1.6, skip=None): # a band round the axis: r0(a) inside, r1 outside, z(a, r)
    nr = max(2, int((r1 - 22) / 4)); R_ = np.array([np.linspace(r0(q), r1, nr + 1) for q in a]); A_ = np.repeat(a[:, None], nr + 1, 1); Z_ = z(A_, R_); top = np.stack([R_ * np.cos(A_), R_ * np.sin(A_), Z_], -1); low = top - V(0, 0, down); F = []
    for i in range(len(a) - 1):
        for j in range(nr): t_, l_ = [[G_[i, j], G_[i, j + 1], G_[i + 1, j + 1], G_[i + 1, j]] for G_ in (top, low)]; F += [t_[0], t_[1], t_[2], t_[0], t_[2], t_[3], l_[0], l_[2], l_[1], l_[0], l_[3], l_[2]]
        F += [top[i, 0], top[i + 1, 0], low[i + 1, 0], top[i, 0], low[i + 1, 0], low[i, 0]]
    P = pipe(np.array(F)); n = np.cross(P[1::3] - P[::3], P[2::3] - P[::3]); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; part(name, P, np.repeat(n, 3, 0), mat, np.full((len(P), 3), .62), 42, solid=solid)
sheet('Tread_stair', lambda q: 25.6 + 1.8 * math.sin(q * 3 + 1), np.arange(.77, 4.76, .0475), lambda a, r: stair(a) - .06, 38)
sheet('Tread_foot', lambda q: 18.5, np.arange(.62, 1.16, .05), lambda a, r: LOW + 1.4 + (stair(a) - .1 - LOW - 1.4) * np.clip((r - 18.5) / 7.5, 0, 1), 27.)
sheet('Tread_ledge', lambda q: 27.2 + 1.5 * math.sin(q * 4), np.linspace(4.70, 7.06, 50), lambda a, r: 0 * a - .06, 38)
sheet('Tread_crown', lambda q: 25.4, np.linspace(.93 * math.pi - .62, .93 * math.pi + .62, 28), lambda a, r: 0 * a + CROWN - .06, 42)
for nm, a0, w, z_ in (('a', 1.5, .30, -60.4), ('b', 2.55, .34, -40.9), ('c', 3.65, .32, -20.4)): sheet('Tread_balcony_' + nm, lambda q: 22.4 + 2.5 * ((q - a0) / w) ** 2, np.linspace(a0 - w, a0 + w, 9), lambda a, r: 0 * a + z_ - .06, 27.)
F = []
for a in np.linspace(0, 2 * math.pi, 49)[:-1]:
    for z in np.arange(LOW - 2, 92, 4.):
        c4 = [V(46 * math.cos(q), 46 * math.sin(q), h) for q, h in ((a, z), (a + 2 * math.pi / 48, z), (a + 2 * math.pi / 48, z + 4), (a, z + 4))]
        if hollow(pipe(np.mean(c4, 0))[None])[0] > 2.6: F += [c4[0], c4[2], c4[1], c4[0], c4[3], c4[2]]
P = np.concatenate([pipe(np.array(F)), np.array([q for a in np.linspace(0, 2 * math.pi, 25)[:-1] for q in (V(1, -1, 90), V(1 + 46 * math.cos(a + .2618), -1 + 46 * math.sin(a + .2618), 90), V(1 + 46 * math.cos(a), -1 + 46 * math.sin(a), 90))])]); n = V(1, -1, 0) - P.reshape(-1, 3, 3).mean(1); n[:, 2] = np.where(n[:, 2] < -89.9, -99, 0); n /= np.linalg.norm(n, axis=1)[:, None]; part('Back', P, np.repeat(n, 3, 0), 'Lava', np.full((len(P), 3), .3), 60, solid=True)

# ---------- diamonds
def gems(P, F, tr_): # small ones become plain eight-sided ones, sunk ones go
    P = P.reshape(-1, 44 * 3, 3); F = F.reshape(-1, 44 * 3); o = []
    for p, fc in zip(P, F):
        r = np.linalg.norm(np.ptp(p, axis=0)) / 3.4; c = p.mean(0)
        if r < .16: continue
        if r < 1.15: q = p[:24].reshape(8, 3, 3); m = q.mean(1, keepdims=True); q = (m + (q - m) / .87) / 1.0; o.append((q.reshape(-1, 3), fc[:24], c, r))
        else: o.append((p, fc, c, r))
    return o
G = gems(pipe(B['gP']), B['gF'], tree); GO = gems(outer(A['gP']), A['gF'], tree)
BT = BVHTree.FromPolygons(v.tolist(), f.tolist()); import types
src = open('/mnt/project-files/mines/cave-looks-2jan/src/diamond.py').read(); i = src.index('def octa('); ns = dict(np=np, math=math, V=V, Q=Q, g=g); exec(src[i:src.index('GL=[1.]')], ns); i = src.index('def seam('); exec(src[i:src.index('def stars(')], ns); L = []
for a0, tw in ((1.05, .016), (2.2, -.012), (.18, .004), (2.95, .006)):
    for i in range(0, int(LM) - 3): q = i * .7 * 1.4
    S_ = np.arange(3, LM - 3, .7); at = np.r_[0, np.cumsum(np.linalg.norm(np.diff(MAIN[:, :2], axis=0), axis=1))]; rays = []
    for s in S_:
        j = min(np.searchsorted(at, s) - 1, len(MAIN) - 2); d = MAIN[j + 1] - MAIN[j]; d /= np.linalg.norm(d); sd = V(-d[1], d[0], 0); o_ = MAIN[j] + d * (s - at[j]) + V(0, 0, 5); a = a0 + tw * -s + .14 * math.sin(s * .4); rays.append((o_, sd * math.cos(a) + V(0, 0, math.sin(a))))
    ns['seam'](L, BT, rays, lambda k: .55 + .75 * abs(math.sin(k * 9 + a0)), 3, .5)
at = np.r_[0, np.cumsum(np.linalg.norm(np.diff(SIDE[:, :2], axis=0), axis=1))]; rays = []      # one seam leads down the side tube
for s in np.arange(6, LS - 6, .9): j = min(np.searchsorted(at, s) - 1, len(SIDE) - 2); d = SIDE[j + 1] - SIDE[j]; d /= np.linalg.norm(d); sd = V(-d[1], d[0], 0); a = 1.1 + .9 * math.sin(s * .05); rays.append((SIDE[j] + d * (s - at[j]) + V(0, 0, 4), sd * math.cos(a) + V(0, 0, math.sin(a))))
ns['seam'](L, BT, rays, lambda k: .35 + .5 * abs(math.sin(k * 23)), 2, .4); GT = gems(np.concatenate([q[0] for q in L]), np.concatenate([q[1] for q in L]), BT)
def gempart(name, S, size):
    M = np.array([q[2] for q in S]); w = np.array([len(q[0]) // 3 for q in S])
    def cut(i):
        if w[i].sum() <= 3900 and np.ptp(M[i], axis=0).max() <= size: return [i]
        a = np.ptp(M[i], axis=0).argmax(); l = M[i, a] <= np.median(M[i, a]); return [i] if l.all() else cut(i[l]) + cut(i[~l])
    for j, i in enumerate(cut(np.arange(len(S)))):
        P = np.concatenate([S[k][0] for k in i]); F = np.concatenate([S[k][1] for k in i]); n = np.cross(P[1::3] - P[::3], P[2::3] - P[::3]); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; u = np.c_[np.tile([.2, .8, .5], len(F) // 3) * .9 + .05, np.clip(F, .01, .99)]; O.add(f'{name}_{j+1:02d}', P, np.repeat(n, 3, 0), None, u, 'Gem', solid=name == 'Glow_great'); p = cores([S[k][0] for k in i if S[k][3] > .3]); n = np.cross(p[1::3] - p[::3], p[2::3] - p[::3]); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; len(p) and O.add(f'Core_{name[5:]}_{j+1:02d}', p, np.repeat(n, 3, 0), None, None, 'Core', solid=False)
big = [q for q in G if q[3] > 4]; G = [q for q in G if q[3] <= 4]; gempart('Glow_wall', G, 46); gempart('Glow_tube', GT, 46); gempart('Glow_front', GO, 60); gempart('Glow_great', big, 60); print('gems', len(G), len(GT), len(GO), len(big))

# ---------- the plug: a thin crust that closes the side tube where it meets the way in, in seven pieces that fall when struck
e, zs, t = near(SIDE, MAIN); j = int(np.argmin(np.abs(np.linalg.norm(SIDE[:, :2] - V(1, -1), axis=1) - 61)) if 0 else len(SIDE) - 9); c = SIDE[j]; d = SIDE[j + 1] - SIDE[j - 1]; d[2] = 0; d /= np.linalg.norm(d); sd = V(-d[1], d[0], 0); PL = {}
p = np.stack([g.uniform(-9, 9, 26), g.uniform(-2, 14, 26)], -1); own = cKDTree(np.array([[-3.6, 1.5], [3.4, 1.8], [0, 4.8], [-3.8, 6.4], [3.9, 6.8], [-.4, 10.], [0, .8]])); q0 = np.arange(-7.5, 7.6, .75); z0 = np.arange(-1., 13.1, .75)
for k_ in range(7):
    P = []
    for a in q0[:-1]:
        for b in z0[:-1]:
            if own.query((a + .37, b + .37))[1] != k_: continue
            bump = lambda s, h, w: c + sd * s + V(0, 0, h) + d * (w + .35 * math.sin(s * 1.7 + h) + .3 * math.sin(h * 1.9 + k_)); K = [(a, b), (a + .75, b), (a + .75, b + .75), (a, b + .75)]; f1, f2 = [bump(*q, .7) for q in K], [bump(*q, -.7) for q in K]
            P += [f1[0], f1[2], f1[1], f1[0], f1[3], f1[2], f2[0], f2[1], f2[2], f2[0], f2[2], f2[3]]
            for (i1, i2), nb in (((0, 1), (a, b - .75)), ((1, 2), (a + .75, b)), ((2, 3), (a, b + .75)), ((3, 0), (a - .75, b))):
                if own.query((nb[0] + .37, nb[1] + .37))[1] != k_ or not (-7.5 <= nb[0] < 7.4 and -1 <= nb[1] < 13): P += [f1[i1], f1[i2], f2[i2], f1[i1], f2[i2], f2[i1]]
    P = np.array(P); n = np.cross(P[1::3] - P[::3], P[2::3] - P[::3]); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; PL[k_] = P.mean(0); O.add(f'Move_c{k_}', P, np.repeat(n, 3, 0), np.full((len(P), 3), .7), None, 'Lava', solid=True, move=f'c{k_}')
poses = {}
for k_, m in PL.items(): a = g.uniform(-.5, .5, 3); ry = lambda u: np.eye(3) + u * np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]]); rel = m - c; fall = V(*(rel[:2] * .25 + d[:2] * g.uniform(1, 3)), -rel[2] - 2.6); poses[f'c{k_}'] = [[round(t_, 2), *up(m + fall * q)] + [1, 0, 0, 0, 1, 0, 0, 0, 1] for t_, q in ((0, 0), (.25, .08), (.6, .45), (.95, 1))]

# ---------- ground round the mouth, over the hole the old rocks leave
GX, GY, gz, gz0, gd, gp = [A[k] for k in ('gx', 'gy', 'gz', 'g0', 'gd', 'gp')]; z = np.where(gd > 0, gz0 * ss(14, 2, gd) + gz * ss(2, 14, gd), gz0 - .35); from scipy.ndimage import binary_dilation
ins = (GX < -1) & (gp < 15); use = binary_dilation(gd > 0, np.ones((3, 3)), 1); I = np.arange(GX.size).reshape(GX.shape); q = np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 4); q = q[use.ravel()[q].all(1) & ~((ins.ravel()[q]).any(1) & (z.ravel()[q].min(1) < 19))]; q = q[np.ptp(z.ravel()[q], axis=1) < 7]
gf = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]; gv = outer(np.c_[GX.ravel(), GY.ravel(), z.ravel()]); k_ = np.unique(gf); r = np.full(len(gv), -1); r[k_] = np.arange(len(k_)); gv, gf = gv[k_], r[gf]; n = vnorm(gv, gf)[1]; gf[n[:, 2] < 0] = gf[n[:, 2] < 0][:, ::-1]; n, fn = vnorm(gv, gf); P = gv[gf].reshape(-1, 3); steep = fn[:, 2] < .6
for nm, mk, mt in (('Ground_turf', ~steep, 'Turf'), ('Ground_rock', steep, 'Hill')): i = (np.flatnonzero(mk)[:, None] * 3 + np.arange(3)).ravel(); part(nm, P[i], n[gf].reshape(-1, 3)[i], mt, np.full((len(i), 3), .95), 100, solid=True)

# ---------- air: the hollow in boxes of 4 studs, for who is inside
st = 4; lo4 = np.floor(np.array([-70, -45, -84]) / st) * st; hi4 = np.array([64, 122, 80.]); gr = [np.arange(a, b, st) for a, b in zip(lo4, hi4)]; X = np.stack(np.meshgrid(*gr, indexing='ij'), -1) + st / 2; P = X.reshape(-1, 3); r = np.linalg.norm(P[:, :2] - V(1, -1), axis=1); a_ = (r < 37.5) & (P[:, 2] > LOW - 1) & (P[:, 2] < 66); h = hollow(P); inn = (a_ | (h < 1.2)).reshape(X.shape[:3]); inn &= ~(((X - rim) @ V(-.5, .866, 0)) > -3); AIR = []; free = inn.copy()
for i, j, k_ in np.argwhere(inn):
    if not free[i, j, k_]: continue
    a = i
    while a + 1 < inn.shape[0] and free[a + 1, j, k_]: a += 1
    b = j
    while b + 1 < inn.shape[1] and free[i:a + 1, b + 1, k_].all(): b += 1
    c_ = k_
    while c_ + 1 < inn.shape[2] and free[i:a + 1, j:b + 1, c_ + 1].all(): c_ += 1
    free[i:a + 1, j:b + 1, k_:c_ + 1] = False; x0, y0, z0_ = gr[0][i], gr[1][j], gr[2][k_]; sx, sy, sz = (a - i + 1) * st, (b - j + 1) * st, (c_ - k_ + 1) * st; AIR += [x0, z0_, -(y0 + sy), sx, sz, sy]
# ---------- places: ore beside the way, lamps of fire
ore = []
def vein(o_, dr, zone, hang=False):
    h = tree.ray_cast(Q(o_), Q(dr), 20)
    if h[0] is None: return
    p = np.array(h[0]); dn = tree.ray_cast(Q(p - dr * 1.6 + V(0, 0, 1)), Q((0, 0, -1)), 12)
    if dn[0] is None: return
    ore.append(dict(ore='Diamond', zone=zone, at=up(V(*(p - dr * .9)[:2], dn[0][2])), face=[round(float(-dr[0]), 3), round(float(dr[1]), 3)]))
for s in (26, 52): 
    j = s // 2; d_ = MAIN[j + 1] - MAIN[j]; d_ /= np.linalg.norm(d_); sd_ = V(-d_[1], d_[0], 0)
    for w in (-1, 1): vein(MAIN[j + (w > 0) * 3] + V(0, 0, 3), sd_ * w, 1)
for a in (5.3, 6.5, 4.45, 3.95, 3.3, 2.75, 2.2, 1.7, 1.2): z_ = 0 if a > 4.75 else LOW + 4 + (a - .77) / 3.98 * 74; vein(pol(31, a, z_ + 3), pipe(V(math.cos(a), math.sin(a), 0)) - pipe(V(0, 0, 0)), 1 if a > 4 else 2)
for a in (2.5, 3.35): vein(pol(31, a, CROWN + 3), pipe(V(math.cos(a), math.sin(a), 0)) - pipe(V(0, 0, 0)), 3)
for a in (.3, 5.2, 3.9, 2.2): ore.append(dict(ore='Diamond', zone=3, at=up(pol(17, a, LOW + 1.3)), face=[round(float(-(RP.T @ V(math.cos(a), math.sin(a), 0))[0]), 3), 0.5]))
fix = {}
J = dict(parts=O.parts, poses=poses, groups=dict(plug=[f'c{k_}' for k_ in range(7)]), air=[int(q) for q in AIR], veins=ore, way=[up(q) for q in MAIN[1:]] + [up(pol(32, a, (0 if a > 4.75 else LOW + 4 + (a - .77) / 3.98 * 74))) for a in np.arange(5.9, .8, -.14)], side=[up(q) for q in SIDE], mouth=up(MAIN[2]), axis=up(V(1, -1, 0)), plug=up(c), plugdir=up(d), crown=up(pol(29, 2.45, CROWN)), ledge=up(pol(32, 5.9, 0)), low=LOW)
O.write(os.path.join(out, 'DiamondCave.glb')); json.dump(J, open(os.path.join(out, 'diamond.json'), 'w')); by = {}
for q in O.parts: a = by.setdefault(q['mat'], [0, 0]); a[0] += 1; a[1] += q['tris']
print(by, 'parts', len(O.parts), 'triangles', sum(q['tris'] for q in O.parts), 'air', len(AIR) // 6, 'veins', len(ore)); np.savez(os.path.join(out, 'solid.npz'), **{n_: r_[0] for n_, r_ in O.raw.items()})
from PIL import Image # clear stone: each facet takes one line of this picture, dark in the depth, pale where it catches light; warm below, cold above
y = np.linspace(0, 1, 256)[:, None]; x = np.linspace(0, 1, 64)[None]; st_ = [0, .25, .55, .8, 1]; ramp = lambda c: np.stack([np.interp(y + .10 * np.sin(x * 9 + y * 6), st_, [q[i] for q in c]) for i in range(3)], -1)
Image.fromarray(ramp([(34, 42, 74), (72, 92, 138), (132, 160, 204), (196, 216, 240), (236, 244, 252)]).astype('u1')[::-1]).save(os.path.join(out, 'gem.png')); Image.fromarray(ramp([(6, 8, 20), (20, 30, 62), (66, 92, 150), (150, 184, 232), (214, 230, 255)]).astype('u1')[::-1]).save(os.path.join(out, 'gem-light.png'))
