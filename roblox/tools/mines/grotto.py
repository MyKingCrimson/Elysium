"""The Sapphire Cave's new mouth, a blue grotto over the spring, as pieces for Roblox.   python3 grotto.py <dump.npz> <old mine .npz> <out folder>

dump: the drawing (project folder mines/cave-looks-2jan/src/sapphire_mouth.py with DUMP=<file>, view near). old mine: triangles of the mine's first pieces, from its glb.
Writes SapphireMouth.glb and mouth.json. Two kinds of pieces: world = true stands on the map (0 = world 2480, 48, 2260; east, up, south);
the others replace pieces of ServerStorage.MineModels.SapphireCave of the same name (the mine's own studs) because their first stretch makes room for the grotto.
"""
import sys, json, os, math, numpy as np
from scipy.ndimage import binary_dilation, label
from game import cores, Out, decimate, split, vnorm, occlusion, noise, up
from mathutils.bvhtree import BVHTree
from mathutils import Vector as Q
src, oldf, out = sys.argv[1:4]; os.makedirs(out, exist_ok=True); D, M = np.load(src), np.load(oldf); g = np.random.default_rng(4); O = Out(); V = lambda *a: np.array(a, float)
W = lambda p: (lambda p: np.stack([p[..., 1], -p[..., 0], p[..., 2]], -1))(np.asarray(p, float))      # drawing (x out of the hill, y east) -> east, north, up
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)); CUT, OLD = -20.5, 19.
mine = lambda p: np.stack([-p[..., 0], -p[..., 1], p[..., 2]], -1)                                        # drawing -> the mine's east, north, up
S3 = lambda i: (i[:, None] * 3 + np.arange(3)).ravel()
def soft(v, f): n, fn = vnorm(v, f); a = n[f].reshape(-1, 3); b = np.repeat(fn, 3, 0); m = np.where((a * b).sum(1)[:, None] > .55, a * .5 + b * .5, b); return m / (np.linalg.norm(m, axis=1)[:, None] + 1e-9)
def part(name, P, N, mat, col=None, uv=None, size=46, **k):
    c = P.reshape(-1, 3, 3).mean(1)
    for i, idx in enumerate(split(c, np.arange(len(c)), size)): q = S3(idx); O.add(f'{name}_{i+1:02d}', P[q], N[q], None if col is None else col[q], None if uv is None else uv[q], mat, world=True, **k)
flatn = lambda P: (lambda n: np.repeat(n / (np.linalg.norm(n, axis=1)[:, None] + 1e-9), 3, 0))(np.cross(P[1::3] - P[::3], P[2::3] - P[::3]))
# ---- rock of the grotto and the ledges beside it
v, f = decimate(D['v'], D['f'], 15000 / len(D['f'])); c = v[f].mean(1); f = f[(c[:, 0] > CUT) | (c[:, 0] > -32) & (np.hypot(c[:, 1], c[:, 2] + 8.5) > 8.6)]; lv, lf = decimate(D['lv'], D['lf'], 8500 / len(D['lf'])); tr = BVHTree.FromPolygons(np.r_[v, lv].tolist(), np.r_[f, lf + len(v)].tolist())
def shade(v, f, lo): o = occlusion(tr, v, vnorm(v, f)[0], 12., 18); return (lo + (1 - lo) * np.clip(o * 1.5, 0, 1)) * (.9 + .16 * noise(v, 7.))
def stone(name, v, f, lo, size):
    a = shade(v, f, lo); n = vnorm(v, f)[1]; c = v[f].mean(1); N = soft(v, f); grass = (n[:, 2] > .8) & (c[:, 2] > 5); wet = np.repeat(1 - .35 * ss(1.5, -.6, v[f].reshape(-1, 3)[:, 2])[:, None], 3, 1) * V(1, 1, 1); col = np.repeat(a[f].reshape(-1)[:, None], 3, 1)
    for nm, k, mt in ((name, ~grass, 'Rock'), (name + '_turf', grass, 'Turf')): i = np.flatnonzero(k); len(i) and part(nm, W(v[f[i]].reshape(-1, 3)), W(N[S3(i)]), mt, (col * wet)[S3(i)], size=size, solid=True)
stone('Rock_grotto', v, f, .45, 26); stone('Rock_ledge', lv, lf, .5, 60)
P = D['RP']; part('Rock_loose', W(P), flatn(W(P)), 'Rock', np.full((len(P), 3), .92), size=90, solid=True)
P = D['steps'].reshape(-1, 4, 3)[:24]; P = P[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3); m = P.reshape(4, -1, 3).mean(1)[:, None]; w = W(P); n = flatn(w); bad = ((P.reshape(4, -1, 3) - m).reshape(-1, 3) * np.stack([-n[:, 1], n[:, 0], n[:, 2]], -1)).reshape(-1, 3, 3).sum((1, 2)) < 0; w = w.reshape(-1, 3, 3); w[bad] = w[bad][:, ::-1]; w = w.reshape(-1, 3); part('Step', w, flatn(w), 'Rock', np.full((len(w), 3), 1.), size=90, solid=True)
# ---- old mine: its first stretch gives way, the throat begins behind the arch
new = {}
for k, keep in (('Rock_01', lambda c: c[:, 0] > OLD), ('Floor_02', lambda c: c[:, 0] > 15), ('Crystal_gem_01', lambda c: c[:, 0] > 18), ('Crystal_gem_02', lambda c: c[:, 0] > 18)):
    P, N, C = (M[f'{k}|{q}'] for q in 'PNC'); i = np.flatnonzero(keep(P.reshape(-1, 3, 3).mean(1))); O.add(k, P[S3(i)], N[S3(i)], C[S3(i)], None, 'Mine', world=False, solid=not k.startswith('Cry')); new[k] = P[S3(i)]
GR = BVHTree.FromPolygons(v.tolist(), f.tolist()); q = np.concatenate([new['Rock_01'], new['Floor_02'], M['OldStone_cut_01|P']]); OR = BVHTree.FromPolygons(q.tolist(), np.arange(len(q)).reshape(-1, 3).tolist()); R1, R2 = [], []
for a in np.linspace(0, 2 * math.pi, 49)[:-1]:                     # a collar closes the ring between the grotto's tunnel and the throat
    d = V(0, math.cos(a), math.sin(a)); h = GR.ray_cast(Q((CUT + .9, 0, -8.5)), Q(d)); R1.append(V(CUT + .9, 0, -8.5) + d * ((h[3] or 5.9) + .5)); h = OR.ray_cast(Q((OLD + 1.4, 0, -9.2)), Q((0, -d[1], d[2]))); R2.append(V(-OLD - 1.4, 0, -9.2) + d * ((h[3] if h[0] else 6.5) + .25))
R1, R2 = np.array(R1), np.array(R2); mid = (R1 + R2) / 2 + V(-.6, 0, 0); F = []
for A_, B_ in ((R1, mid), (mid, R2)):
    for i in range(48): j = (i + 1) % 48; F += [A_[i], B_[i], B_[j], A_[i], B_[j], A_[j]]
F = np.array(F); n = flatn(F); t = F.reshape(-1, 3, 3); fl = ((t.mean(1) - V(-10, 0, -8.5)) * n[::3]).sum(1) > 0; t[fl] = t[fl][:, ::-1]; F = t.reshape(-1, 3); F2 = np.r_[F, t[:, ::-1].reshape(-1, 3) + V(-.05, 0, 0)]; part('Rock_collar', W(F2), flatn(W(F2)), 'Rock', np.full((len(F2), 3), .5), size=90, solid=True)
# ---- sapphires, each one of eight painted columns
P, t, tone, el, er, n = (D[k] for k in ('P', 't', 'tone', 'el', 'er', 'n')); at = np.r_[0, np.cumsum(n)]; C = []
for j in range(len(n)):
    s = slice(at[j], at[j + 1]); q = P[s]; L = np.linalg.norm(np.ptp(q, axis=0))
    if L < .8: continue
    col = int(tone[at[j]] * 7.99); w = el[s] / (el[s] + er[s] + 1e-6); C.append((W(q), np.c_[(col + .03 + .94 * w) / 8, .012 + .976 * np.clip(t[s], 0, 1)], W(q.mean(0)), L))
def crystals(name, S, size):
    c = np.array([q[2] for q in S]); w = np.array([len(q[0]) // 3 for q in S])
    def cut(i):
        if w[i].sum() <= 3900 and np.ptp(c[i], axis=0).max() <= size: return [i]
        a = np.ptp(c[i], axis=0).argmax(); l = c[i, a] <= np.median(c[i, a]); return [i] if l.all() else cut(i[l]) + cut(i[~l])
    for k, i in enumerate(cut(np.arange(len(S)))):
        p = np.concatenate([S[j][0] for j in i]); O.add(f'Glow_{name}_{k+1:02d}', p, flatn(p), None, np.concatenate([S[j][1] for j in i]), 'Crystal', world=True, solid=False); p = cores([S[j][0] for j in i]); O.add(f'Core_{name}_{k+1:02d}', p, flatn(p), None, None, 'Core', world=True, solid=False)
crystals('grotto', C, 22)
# ---- land: one sheet over the hole, a little under the old land at its rim; and the gap the old shore entrance leaves
GX, GY, gz, g0, gd, gb, rf = (D[k] for k in ('gx', 'gy', 'gz', 'g0', 'gd', 'gb', 'rf')); z = np.where(gd > 0, g0 * ss(9, 1, gd) + gz * ss(1, 9, gd), g0 - .35); use = binary_dilation(gd > 0, np.ones((3, 3)), 2) & (GY < 60) & (GX < 62) & (GX > -20.5)
way = np.interp(GX, np.arange(0, 62, 2.), D['wayy']); e = (ss(4.6, 2.4, np.abs(GY - way) + .7 * np.sin(GX * .6)) * ss(6, 10, GX) - .5); e = np.maximum(np.clip(e, -.5, .5), np.clip((2.6 - gb) * .3, -.5, .5))
def land(name, X, Y, z, use, earth, rf=None, solid=True):
    I = np.arange(X.size).reshape(X.shape); q = np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 4); q = q[use.ravel()[q].all(1)]
    if rf is not None: q = q[(rf.ravel()[q] > -2.2).any(1)]
    lf = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]; lv = np.c_[X.ravel(), Y.ravel(), z.ravel()]; k = np.unique(lf); r = np.full(len(lv), -1); r[k] = np.arange(len(k)); lv, lf = lv[k], r[lf]; ea = earth.ravel()[k]; n, fn = vnorm(lv, lf); lf[fn[:, 2] < 0] = lf[fn[:, 2] < 0][:, ::-1]; n = vnorm(lv, lf)[0]; a = .55 + .45 * np.clip(occlusion(tr, lv, n, 10., 14) * 1.5, 0, 1); kind = ea[lf].sum(1) > 0
    a = a * (1 - .5 * ss(-.4, -9, lv[:, 2]))
    for nm, m, mt in ((name + '_turf', ~kind, 'Turf'), (name + '_earth', kind, 'Earth')): i = np.flatnonzero(m); len(i) and part(nm, W(lv[lf[i]].reshape(-1, 3)), W(n[lf[i]].reshape(-1, 3)), mt, np.repeat(a[lf[i]].reshape(-1)[:, None], 3, 1), size=100, solid=solid)
    return lv, lf
def snap(X, Y, z, F): # corners beside the edge of the path move onto it, so that earth and turf meet in a smooth line
    o = [X.copy(), Y.copy(), z.copy()]; G_, best = F.copy(), np.full(F.shape, .5); n_ = F.shape
    for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        I, J_ = np.mgrid[:n_[0], :n_[1]]; i2, j2 = np.clip(I + di, 0, n_[0] - 1), np.clip(J_ + dj, 0, n_[1] - 1); f2 = F[i2, j2]; t = np.abs(F) / (np.abs(F) + np.abs(f2) + 1e-9); k = (F * f2 < 0) & (t <= best); best[k] = t[k]; G_[k] = 0
        for a, b in zip(o, (X, Y, z)): a[k] = (b + (b[i2, j2] - b) * t)[k]
    return *o, G_
LV, LF = land('Ground', *snap(GX, GY, z, e)[:3], use, snap(GX, GY, z, e)[3], rf, solid=False); sv, sf = decimate(LV, LF, 620 / len(LF)); sf = sf[np.linalg.norm(np.cross(sv[sf[:, 1]] - sv[sf[:, 0]], sv[sf[:, 2]] - sv[sf[:, 0]]), axis=1) > .05]  # Roblox's own collision would lay an unseen lid over the pool: this sheet is walked on through thin unseen wedges
# the hill's turf runs on over the back of the rock: on the old slope, or down on the rock where that lies lower
top = np.full(GX.shape, np.nan)
for i, j in np.argwhere((gd > 0) & (GX < -10)): h = GR.ray_cast(Q((GX[i, j] + .01, GY[i, j] + .01, 90)), Q((0, 0, -1))); top[i, j] = h[0][2] if h[0] else np.nan
hill = np.where(np.isnan(top), g0 - .3, np.minimum(g0 - .3, top - .7)); k = (GX < -10) & (~np.isnan(top) | (GX < -19) | (np.abs(GY) > 26)) & binary_dilation(gd > 0, np.ones((3, 3)), 2); land('Hill', GX, GY, hill, k, np.zeros(GX.shape, bool))
d = np.load('/tmp/cv/sa_h.npz'); H = d['H'] - 48; sx, sy = d['zs'] - 2260, d['xs'] - 2480; lab, k = label(np.isnan(H)); sub = lab.copy(); big = [i for i in range(1, k + 1) if (lab == i).sum() > 12 and np.abs(sx[np.where(lab == i)[0]]).min() + np.abs(sy[np.where(lab == i)[1]]).min() > 40]
X2, Y2 = np.meshgrid(sx, sy, indexing='ij'); gap = np.isin(lab, big); print('old shore gap', gap.sum() * 4, 'square studs', [(X2[lab == i].min(), X2[lab == i].max(), Y2[lab == i].min(), Y2[lab == i].max()) for i in big])
if gap.any():
    from scipy.ndimage import distance_transform_edt as DT
    h = H.copy(); ix = DT(np.isnan(H), return_indices=True)[1]; h = h[tuple(ix)]; k = np.isnan(H)
    for _ in range(4000): h[1:-1, 1:-1] = np.where(k[1:-1, 1:-1], (h[:-2, 1:-1] + h[2:, 1:-1] + h[1:-1, :-2] + h[1:-1, 2:]) / 4, h[1:-1, 1:-1])
    edge = np.any([X2 == X2.min(), X2 == X2.max(), Y2 == Y2.min(), Y2 == Y2.max()], 0); rimz = np.where(gap, h + .25 * np.sin(X2 * .21) * np.sin(Y2 * .17) * np.minimum(DT(gap) * .2, 1), h - .35); land('Fill', X2[::2, ::2], Y2[::2, ::2], rimz[::2, ::2], binary_dilation(gap, np.ones((3, 3)), 3)[::2, ::2], np.zeros(X2[::2, ::2].shape, bool))
# ---- rope, post, lamp, birches
def tube(pts, r, n_=6):
    pts = np.array(pts, float); T = np.gradient(pts, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9; a = np.cross(T, (.3, .9, .2)); a /= np.linalg.norm(a, axis=1)[:, None]; b = np.cross(T, a); rr = np.broadcast_to(r, len(pts)); th = np.arange(n_) * 2 * math.pi / n_; n = a[:, None] * np.cos(th)[:, None] + b[:, None] * np.sin(th)[:, None]; P = pts[:, None] + n * rr[:, None, None]; o, N = [], []
    for i in range(len(pts) - 1):
        for j in range(n_): k = (j + 1) % n_; o += [P[i, j], P[i, k], P[i + 1, k], P[i, j], P[i + 1, k], P[i + 1, j]]; N += [n[i, j], n[i, k], n[i + 1, k], n[i, j], n[i + 1, k], n[i + 1, j]]
    o, N = np.array(o), np.array(N); fn = flatn(o); s = (fn * N).sum(1).reshape(-1, 3).sum(1) < 0; o = o.reshape(-1, 3, 3); N = N.reshape(-1, 3, 3); o[s] = o[s][:, ::-1]; N[s] = N[s][:, ::-1]; return o.reshape(-1, 3), N.reshape(-1, 3)
def things(name, L, mat, col=None, **k): P = np.concatenate([q[0] for q in L]); N = np.concatenate([q[1] for q in L]); part(name, W(P), W(N), mat, col, size=80, **k)
R = D['R']; R = R[R[:, 0] > -19]; things('Rope', [tube(R[::4], .2)], 'Rope', solid=False); things('Post', [tube([V(8.8, -2.6, -1.5), V(8.7, -2.62, 1.2), V(8.75, -2.6, 2.5), V(8.75, -2.6, 2.55)], [.34, .3, .28, .01], 8)], 'Root', np.full((8 * 6 * 3, 3), .8), solid=True)
L_ = D['lamp']; things('Iron', [tube([L_ + V(-1.6, -.5, 3.6), L_ + V(-.6, -.2, 3.4), L_ + V(0, 0, 2.4), L_ + V(0, 0, .9)], .1, 5)] + [tube([L_ + V(0, 0, z0), L_ + V(0, 0, z0 + .2)], .75, 6) for z0 in (.75, -.95)] + [tube([L_ + V(a * .5, b * .5, -.8), L_ + V(a * .5, b * .5, .8)], .07, 4) for a in (-1, 1) for b in (-1, 1)], 'Iron', solid=False)
TR, LP, bark = D['TR'], [], []; from scipy.interpolate import RegularGridInterpolator as RG; gh = RG((GX[:, 0], GY[0]), z, bounds_error=False, fill_value=0)
for i, (x, y) in enumerate(TR):
    h = g.uniform(30, 40); b0 = V(x, y, float(gh((x, y))) - 1); ln = g.normal(0, .05, 2); pts = [b0 + V(ln[0] * q + .5 * math.sin(q * .15 + i), ln[1] * q, q) for q in np.linspace(0, h, 7)]; bark.append(tube(pts, np.linspace(.95, .2, 7), 8))
    for k in range(13):
        q = g.uniform(.42, .97); p = pts[0] + (pts[-1] - pts[0]) * q; a = g.uniform(0, 6.28); l = (1.15 - q) * g.uniform(9, 15); e_ = p + V(math.cos(a) * l, math.sin(a) * l, l * .45); mi = (p + e_) / 2 + V(0, 0, l * .14); bark.append(tube([p, mi, e_], [.22 * (1.2 - q), .13 * (1.2 - q) + .03, .04], 4)); m = 26; LP.append(np.where(g.random((m, 1)) < .7, e_, mi) + g.normal(0, 1, (m, 3)) * l * V(.27, .27, .18))
P = np.concatenate([q[0] for q in bark]); ban = (noise(P * V(1, 1, 3.4), 1.3) > .66) & (P[:, 2] > 0); col = np.where(ban[:, None], V(.34, .31, .30), V(.96, .94, .90)); things('Birch', bark, 'Birch', col, solid=False)
c = np.concatenate(LP); m = len(c); u = g.normal(size=(m, 3)); u /= np.linalg.norm(u, axis=1)[:, None]; w = np.cross(u, g.normal(size=(m, 3))); w /= np.linalg.norm(w, axis=1)[:, None]; s = g.uniform(.75, 1.35, m)[:, None]; q = np.stack([c - u * s, c + w * s * .6, c + u * s, c - w * s * .6], 1); P = np.concatenate([q[:, [0, 1, 2, 0, 2, 3]], q[:, [0, 2, 1, 0, 3, 2]]]).reshape(-1, 3); tn = g.random(m); pal = np.stack([np.interp(tn, [0, .4, .7, 1], [a / 255 for a in k]) for k in ((96, 140, 196, 214), (118, 148, 164, 150), (50, 62, 62, 54))], -1); pal = np.repeat(np.r_[pal, pal], 6, 0); N = flatn(P) * .35 + V(0, 0, .8); N /= np.linalg.norm(N, axis=1)[:, None]; part('Leaf', W(P), W(N), 'Leaf', pal, size=46, solid=False)
# ---- the pool: where water stands in the new bowl (the mine's grid of 4 studs) that the mine does not fill yet
import re
s = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../mines/Data/SapphireCave.lua')).read(); first = [float(q) for q in re.findall(r'-?[\d.]+', re.search(r'level = -0\.5, dry = -50, boxes = \{([^}]*)\}', s)[1])]
have = lambda x, y, z: any(first[i] <= x < first[i] + first[i + 3] and first[i + 1] <= y < first[i + 1] + first[i + 4] and first[i + 2] <= z < first[i + 2] + first[i + 5] for i in range(0, len(first), 6)); allr = BVHTree.FromPolygons(np.r_[v, LV].tolist(), np.r_[f, LF + len(v)].tolist()); B = []
for zc in range(-24, 24, 4):
    for yc in (-4, -8, -12, -16):
        run = None
        for xc in range(-16, 21, 4):
            ok = False
            if xc < 20 and not have(xc + 2, yc + 2, zc + 2):
                for ax_ in (.8, 2., 3.2):
                    for az in (.8, 2., 3.2):
                        for ay in (.8, 2.2, 3.3):
                            sxp, syp, szp = -(xc + ax_), zc + az, yc + ay; b = float(RG((GX[:, 0], GY[0]), gb, bounds_error=False, fill_value=9)((sxp, syp))); ok |= szp < -.5 and b < .8 and szp > float(RG((GX[:, 0], GY[0]), D['gz'], bounds_error=False, fill_value=9)((sxp, syp)))
            if ok: run = xc if run is None else run
            elif run is not None: B += [run, yc, zc, xc - run, 4, 4]; run = None
pth = lambda x, y: up(mine(V(x, y, float(gh((x, y)))))); wy = lambda x: float(np.interp(x, np.arange(0, 62, 2.), D['wayy'])); way_ = [pth(x, wy(x)) for x in (46, 34, 24, 16, 11)]
json.dump(dict(parts=O.parts, ground=[round(float(q), 2) for q in np.stack([W(sv)[:, 0], W(sv)[:, 2], -W(sv)[:, 1]], -1)[sf].ravel()], pool=B, way=way_, lamp=up(W(L_)), pieces=['Rock_01', 'Floor_02', 'Crystal_gem_01', 'Crystal_gem_02']), open(os.path.join(out, 'mouth.json'), 'w')); O.write(os.path.join(out, 'SapphireMouth.glb')); by = {}
for q in O.parts: a = by.setdefault(q['mat'], [0, 0]); a[0] += 1; a[1] += q['tris']
print(by, 'parts', len(O.parts), 'triangles', sum(q['tris'] for q in O.parts), 'largest', max(q['tris'] for q in O.parts), 'pool boxes', len(B) // 6, 'way', way_); np.savez(os.path.join(out, 'solid.npz'), Ground_solid=W(sv[sf].reshape(-1, 3)), **{n_: (r[0] if next(q for q in O.parts if q['name'] == n_)['world'] else np.stack([-r[0][:, 1], r[0][:, 0], r[0][:, 2]], -1)) for n_, r in O.raw.items() if next(q for q in O.parts if q['name'] == n_)['solid']})
