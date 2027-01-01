"""The ways that join the mines to the sea below: the Drowned Stair (Hearthholm Delve) and the long gallery (Coal Cave).
Each has a bend that the Passage service holds twice, once above and once below. z up, studs, every way starts at 0,0,0 and runs along +x.
    python3 bends.py stair | gallery | run     writes WORK/<dir>/out for game.py
    python3 bends.py neck | mouth              cuts the first stretch into the rock of the Delve / the Coal Cave (out/rock_joined.npz)"""
import json, math, os, sys
import numpy as np
WORK = '/tmp'; V = lambda *a: np.array(a, float); ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def legs(start, head, L, drop):                 # a way of straight legs with short round corners: [(length, turn in degrees after it)]
    p, h, P = np.array(start, float), math.radians(head), [np.array(start, float)]
    for l, t in L:
        n = max(2, int(l / 1.)); d = V(math.cos(h), math.sin(h), 0)
        for _ in range(n): p = p + d * l / n; P.append(p.copy())
        k = max(1, int(abs(t) / 9)); a = math.radians(t) / k
        for _ in range(k if t else 0): h += a; p = p + V(math.cos(h), math.sin(h), 0) * 5.2 * abs(a); P.append(p.copy())
    P = np.array(P); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[:, :2], axis=0), axis=1))]; P[:, 2] += np.interp(s, *zip(*drop)) if callable(getattr(drop, '__iter__', None)) and drop else 0
    return P


STAIR = legs((0, 0, 0), 0, [(16, 88), (13, -88), (16, -84), (14, 84), (17, 84), (14, -90), (15, -80), (15, 88), (17, -82), (15, 80), (20, 0)], [(0, 0), (14, 0), (218, -82), (300, -82)])
GALLERY = legs((0, 0, 0), 0, [(22, 74), (19, -82), (20, -76), (19, 84), (20, 78), (19, -84), (20, -72), (19, 78), (22, 0)], [(0, 0), (300, 0)])
RUN = legs((0, 0, 0), 0, [(28, 13), (26, -13), (26, 0)], [(0, 0), (300, 0)])
NECK = np.array([V(80, -94, -116), V(92, -94, -117), V(104, -95, -113), V(118, -99, -99), V(132, -106, -84), V(146, -115, -70), V(157, -124, -57), V(165, -131, -55), V(168, -141, -56), V(168, -152, -56)])
AME = np.array([V(-72, -156, 35), V(-64, -156, 34.6), V(-55, -155, 33.5), V(-47, -149, 32), V(-43, -139, 30), V(-46, -127, 27), V(-54, -115, 24), V(-62, -103, 20.5), V(-65, -90, 17), V(-62, -77, 13.5), V(-55, -65, 10.5), V(-49, -53, 8), V(-49, -40, 5.5), V(-53, -28, 3.5), V(-54, -16, 1.8), V(-48, -6, 0.6), V(-37, -1, 0.2), V(-28, 0, 0), V(-14, 0, 0), V(-4, 0, 0)])      # from the end of the standing entrance down into the ridge, to the crack
RUBY = np.array([V(*p) for p in ((-120, -86, 66), (-120, -74, 65), (-124, -62, 61.6), (-133, -51, 57.4), (-146, -43, 52.8), (-160, -36, 48.2), (-172, -26, 43.6), (-179, -12, 38.9), (-180, 4, 34), (-174, 18, 29.4), (-163, 28, 24.9), (-149, 33, 20.4), (-135, 31, 16.1), (-126, 23, 12.4), (-123, 12, 8.8), (-120, 5, 6), (-114, 2.6, 2.6), (-108, 3, .4), (-100, 4.6, 0), (-94, 4.4, 0))])      # from the end of the standing entrance down to the foot of the crack
SLOPE = np.array([V(*p) for p in ((-58, -57, 54.5), (-58, -44, 53.5), (-60, -30, 50.5), (-68, -14, 45), (-82, -2, 39), (-98, 2, 33.5), (-114, -1, 28), (-128, -9, 22), (-138, -20, 16.5), (-143, -33, 11), (-144, -42, 7), (-139, -48, 3.5), (-131, -47, 1.2), (-124, -41, .2), (-117, -36, 0), (-111, -34.7, 0))])      # the Delve's rails, from the end of the passage behind Hearthholm's mine door down to the old tunnel
MOUTH = np.array([V(30, -42, -190), V(30, -56, -190), V(31, -70, -190.6), V(32, -82, -192), V(32, -92, -192)])


def fine(P, st=.7):
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; u = np.linspace(0, s[-1], int(s[-1] / st) + 1); return np.stack([np.interp(u, s, P[:, k]) for k in range(3)], 1), u


def tube(P, w, h, seed=5, ends=(1, 1), st=1., beds=False):
    """a way broken into the rock: w (half) and h wide and high, numbers or [(studs along, value)]"""
    from scipy.spatial import cKDTree; from scipy.ndimage import gaussian_filter; from skimage.measure import marching_cubes
    L, u = fine(P); lo, hi = L.min(0) - [16, 16, 6], L.max(0) + [16, 16, 26]; X, Y, Z = [np.arange(a, b, st) for a, b in zip(lo, hi)]; x, y, z = np.meshgrid(X, Y, Z, indexing='ij')
    dd, i = cKDTree(L * [1, 1, .6]).query(np.stack([x, y, (z - 1.5) * .6], -1), workers=4); q = L[i]; s = u[i]; f = lambda k: np.interp(s, *zip(*k)) if isinstance(k, list) else k; W, H = f(w), f(h)
    T = np.gradient(L, axis=0); T /= np.linalg.norm(T[:, :2], axis=1)[:, None] + 1e-9; al = ((x - q[..., 0]) * T[i, 0] + (y - q[..., 1]) * T[i, 1]); lat = np.hypot(x - q[..., 0], y - q[..., 1]); dz = z - q[..., 2]
    d = np.maximum(np.maximum(lat - W - .35 * np.sin(x * .5 + y * .4 + z * .7) + np.maximum(0, dz - H * .5) * (.25 if beds else .6), dz - H - .5 * np.sin(x * .4 + y * .3)), -dz); amp = np.where(dz < 1.3, .13, .85)
    for e, k, sg in ((ends[0], 0, -1), (ends[1], len(L) - 1, 1)):                     # an open end is cut straight across
        if e: n = T[k] * [1, 1, 0]; o = ((x - L[k][0]) * n[0] + (y - L[k][1]) * n[1]) * sg; m = np.abs(s - u[k]) < 14; d = np.where(m, np.maximum(d, o + .01), d); amp = np.where(m & (np.abs(o) < 1.2), 0, amp)
    return skin(d, amp, X, Y, Z, lo, st, seed, beds, L, T, ends)


def skin(d, amp, X, Y, Z, lo, st, seed, beds, L, T, ends):
    """the blocks and breaks of the rock on a hollow given as distances on a grid"""
    from scipy.spatial import cKDTree; from scipy.ndimage import gaussian_filter; from skimage.measure import marching_cubes
    I = np.argwhere(np.abs(d) < 5); p = np.stack([X[I[:, 0]], Y[I[:, 1]], Z[I[:, 2]]], -1); g = np.random.default_rng(seed); out = np.zeros(len(p)); wob = np.stack([np.sin(p[:, 1] * .21 + p[:, 2] * .13), np.sin(p[:, 2] * .19 + p[:, 0] * .17), np.sin(p[:, 0] * .23 + p[:, 1] * .11)], -1); a, b = p.min(0) - 4, p.max(0) + 4
    for sz, k in (((13, 13, 7), 1.), ((7, 7, 4.4), .7), ((4, 4, 2.7), .34)):
        n = int(np.prod(b - a) / np.prod(sz)); C = g.uniform(a, b, (n, 3)) / sz; e, j = cKDTree(C).query((p + wob) / sz, k=2, workers=4); o = g.uniform(-.32, 1, n); R = g.normal(0, .24, (n, 3))
        A = o[j[:, 0]] + ((p / sz - C[j[:, 0]]) * R[j[:, 0]]).sum(-1); B = o[j[:, 1]] + ((p / sz - C[j[:, 1]]) * R[j[:, 1]]).sum(-1); t = ss(0, .05, e[:, 1] - e[:, 0]); out += k * (A * (.5 + .5 * t) + B * (.5 - .5 * t))
    if beds:                                                                          # flat beds of stone, one a little further out than the next, each broken into blocks
        c = np.cumsum(g.uniform(1.3, 3.6, 90)) + lo[2] - 6; k = np.searchsorted(c, p[:, 2] + .35 * np.sin(p[:, 0] * .11) + .3 * np.sin(p[:, 1] * .13)); a_ = g.uniform(0, 6.28, 91)[k]; j = np.floor((p[:, 0] * np.cos(a_) + p[:, 1] * np.sin(a_)) / g.uniform(5, 13, 91)[k]).astype(int)
        out = .75 + g.uniform(-1, 1, 91)[k] * .75 + g.uniform(-1, 1, (91, 97))[k, j % 97] * .5 + (out - out.mean()) * .22
    d[tuple(I.T)] += (out - .75) * amp[tuple(I.T)]; g_ = gaussian_filter(d, .4); d = np.where(amp > .3, g_, d)
    v, f, _, _ = marching_cubes(d, 0.); v = v * st + lo; f = f[:, ::-1]                 # faces look into the way
    if ends != (1, 1) or True:                                                        # the straight cuts themselves are holes
        c = v[f].mean(1); fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); fn /= np.linalg.norm(fn, axis=1)[:, None] + 1e-9; keep = np.ones(len(f), bool)
        for e, k in ((ends[0], 0), (ends[1], len(L) - 1)):
            if e: n = T[k] * [1, 1, 0]; keep &= ~((np.abs((c - L[k]) @ n) < .75 * st) & (np.abs(fn @ n) > .75) & (np.linalg.norm(c - L[k], axis=1) < 24))
        f = f[keep]
    q = V(*L[len(L) // 2]) + [0, 0, 3]; t = v[f].mean(1); j = np.argmin(np.linalg.norm(t - q, axis=1)); n = np.cross(v[f[j, 1]] - v[f[j, 0]], v[f[j, 2]] - v[f[j, 0]])
    if n @ (q - t[j]) < 0: f = f[:, ::-1]
    return v, f


def sight(v, f, P, most=45.):
    from mathutils import Vector as Q; from mathutils.bvhtree import BVHTree
    t = BVHTree.FromPolygons(v.tolist(), f.tolist()); L, u = fine(P, 2.); far = 0; k = None
    side = np.gradient(L, axis=0)[:, [1, 0, 2]] * [1, -1, 0]; side /= np.linalg.norm(side, axis=1)[:, None]; E = [L + side * a + [0, 0, h] for a in (-3, 0, 3) for h in (2.5, 7.5)]
    ok = np.abs(np.gradient(L[:, 2])) < 2.
    for A in E:
        for B in E:
            for i in range(0, len(L), 2):
                for j in range(i + 8, len(L), 2):
                    d = B[j] - A[i]; l = np.linalg.norm(d)
                    if ok[i] and ok[j] and l > far and t.ray_cast(Q(A[i]), Q(d / l), l)[0] is None: far, k = l, (round(u[i]), round(u[j]))
    print(f'   longest sight {far:.1f} studs, between {k}; way {u[-1]:.0f} studs'); return far


def join(name, new, st=.75, only=None, src='rock', dst='rock_joined'):         # only: where the old rock still counts; the rest of it (an outside the game does not need) goes
    """the new stretch and the old rock open into each other: round the seam both are measured on one grid and drawn again as one skin"""
    from mathutils import Vector as Q; from mathutils.bvhtree import BVHTree; from skimage.measure import marching_cubes
    r = np.load(f'{WORK}/{name}/out/{src}.npz'); old = (r['v'].astype(float), r['f'].astype(int))
    def field(m):
        v, f = m; t = BVHTree.FromPolygons(v.tolist(), f.tolist()); fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); vn = np.zeros_like(v); [np.add.at(vn, f[:, k], fn) for k in range(3)]; vn /= np.linalg.norm(vn, axis=1)[:, None] + 1e-12
        def at(p):                                                                      # studs to the rock, above 0 in the air
            o = np.zeros(len(p))
            for i, q in enumerate(p.tolist()):
                h = t.find_nearest(Q(q)); c = np.array(h[0]); w = 1 / (np.linalg.norm(v[f[h[2]]] - c, axis=1) + .02); n = (vn[f[h[2]]] * w[:, None]).sum(0); o[i] = h[3] * (1 if (q - c) @ n > 0 else -1)
            return o
        return at
    if only: old = (old[0], old[1][only(old[0][old[1]].mean(1))]); full_ = field(old)
    A, B = (lambda p: np.where(only(p), full_(p), -9.)) if only else field(old), field(new); near = lambda v, w: v[((v > w.min(0) - 3) & (v < w.max(0) + 3)).all(1)]
    a, b = near(old[0], new[0]), near(new[0], old[0]); P = np.r_[a[B(a) > -.9], b[A(b) > -.9]]; lo, hi = P.min(0) - 3, P.max(0) + 3
    X, Y, Z = [np.arange(p, q, st) for p, q in zip(lo, hi)]; g = np.stack(np.meshgrid(X, Y, Z, indexing='ij'), -1).reshape(-1, 3); d = np.maximum(A(g), B(g)).reshape(len(X), len(Y), len(Z)); top = np.array([X[-1], Y[-1], Z[-1]])
    v, f, _, _ = marching_cubes(-d, 0.); v = v * st + lo; f = f[:, ::-1]
    i = len(f) // 2; t = v[f]; n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12; k = np.random.default_rng(0).choice(len(f), 60); c = t[k].mean(1) + n[k] * .3
    if (np.maximum(A(c), B(c)) > 0).mean() < .5: f = f[:, ::-1]
    out = lambda m: m[1][~((m[0][m[1]] > lo + .1) & (m[0][m[1]] < top - .1)).all((1, 2))]          # what is left of both outside the grid, with one row of overlap
    fa, fb = out(old), out(new); V_ = np.r_[old[0], new[0], v]; F = np.r_[fa, fb + len(old[0]), f + len(old[0]) + len(new[0])]; np.savez(f'{WORK}/{name}/out/{dst}.npz', v=V_, f=F)
    print(f'   {name}: seam from {lo.round()} to {top.round()}, {len(f)} triangles drawn again; {len(old[1])} + {len(new[1])} to {len(F)}')


ROCK_END = (62 / 128, 70 / 118, 74 / 108)          # the sea's wet rock on top of the Delve's rock colour


def cage(D, iron, q):                             # four thin bars hold the lamp's foot under its cap
    for a in np.arange(4) * math.pi / 2 + .785: d = V(math.cos(a), math.sin(a), 0) * .44; D.beam(iron, q + d + [0, 0, .64], q + d - [0, 0, .7], .07, .07, (1, 0, 0), (1, 1, 1), seg=1, c=.01)


def furnish(kind, P):
    """what people left there: wet old timber, steps, rails; lamps thin out to one in 60 studs"""
    sys.path.insert(0, f'{WORK}/coal'); import delve as D
    L, u = fine(P, .5); at = lambda s: np.array([np.interp(s, u, L[:, k]) for k in range(3)]); way = lambda s: (lambda d: d / np.linalg.norm(d))((at(s + .6) - at(s - .6)) * [1, 1, 0]); g = np.random.default_rng(3); T = {k: D.Bag() for k in ('wood', 'iron', 'cut', 'rope')}; lamps = []
    WET = (.72, .70, .68); end = u[-1]
    def lamp(s, side, h=7.2, wall=4.6):
        p = at(s); d = way(s); n = V(-d[1], d[0], 0) * side; q = p + n * wall + [0, 0, h]; D.beam(T['wood'], q + n * 1.5, q - n * 1.7, .32, .32, t=D.tint(.7, .1, WET)); q = q - n * 1.5 - [0, 0, 1.15]; lamps.append(dict(p=[float(c) for c in q], e=.5))
        D.lathe(T['iron'], q + V(0, 0, .62), [(.5, 0), (.42, .12), (.08, .45), (.05, .7)], 8, (1, 1, 1)); D.lathe(T['iron'], q - V(0, 0, .75), [(.0, 0), (.5, .0), (.5, .14), (.4, .16)], 8, (1, 1, 1)); cage(D, T['iron'], q)
    def frame(s, w, h, lean=0.):
        p = at(s); d = way(s); n = V(-d[1], d[0], 0); a, b = p - n * w, p + n * w; k = lambda: D.tint(.68, .16, WET); D.beam(T['wood'], a - V(0, 0, .6), a + n * .4 + d * lean + V(0, 0, h), .85, .85, t=k()); D.beam(T['wood'], b - V(0, 0, .6), b - n * .4 + d * lean + V(0, 0, h), .85, .85, t=k()); D.beam(T['wood'], a - n * .5 + d * lean + V(0, 0, h + .4), b + n * .5 + d * lean + V(0, 0, h + .4), .95, .95, t=k())
    if kind == 'stair':
        s = 14.                                                                        # worn steps, every one its own stone, some broken off
        while s < end - 6:
            p, q = at(s), at(s + 1.9); d = way(s + .9); n = V(-d[1], d[0], 0); z = max(p[2], q[2])
            if p[2] - q[2] > .15: w = 4.4 + g.uniform(-.35, .25); c = (p + q) / 2; c[2] = z - .5; o = g.uniform(-.3, .3); D.beam(T['cut'], c - n * w + n * o, c + n * w + n * o, 2.5, 1.0, t=D.tint(.85, .14, (.96, .99, 1.)), c=.16, seg=2)
            s += 1.9
        for s, k in ((10, 1), (52, -1), (112, 1), (172, -1), (end - 8, 1)): lamp(s, k)
        for s in (.5, 9.5, end - 10, end - .5): frame(s, 4.25, 8.3)
        for a, b, k in ((20, 88, -1), (128, 196, 1)):                                    # a rope to hold on to
            q = [at(s) + V(-way(s)[1], way(s)[0], 0) * 4.7 * k + V(0, 0, 3.2 - .5 * math.sin((s - a) % 8 / 8 * math.pi)) for s in np.arange(a, b, 2.)]; D.tubep(T['rope'], q, .12, (.42, .36, .26), 5)
            for s in np.arange(a, b, 8.): p = at(s) + V(-way(s)[1], way(s)[0], 0) * 4.9 * k; D.beam(T['iron'], p + V(0, 0, 3.2), p + V(-way(s)[1], way(s)[0], 0) * k * 1.4 + V(0, 0, 3.3), .16, .16, t=(1, 1, 1), seg=1)
    else:
        for s in (.5, end - .5): frame(s, 4.6, 8.4)
        for i, s in enumerate(np.arange(7, end - 3, 13.)): frame(s + g.uniform(-1, 1), 4.6, 8.2 + g.uniform(-.2, .2), g.uniform(-.3, .3))
        for s, k in ([(12, 1), (58, -1), (118, 1), (178, -1)] if kind == 'gallery' else [(40, 1)]): lamp(s, k)
        for k in (-1, 1):
            q = [at(s) + V(-way(s)[1], way(s)[0], 0) * 1.5 * k + V(0, 0, .32) for s in np.arange(0, end + .1, 1.5)]; [D.beam(T['iron'], a, b, .16, .26, t=(1, 1, 1), seg=1, c=.02) for a, b in zip(q[:-1], q[1:])]
        for s in np.arange(.6, end, 2.1):
            if g.random() > .1: p = at(s); n = V(-way(s)[1], way(s)[0], 0); D.beam(T['wood'], p - n * 2.3 + V(0, 0, .1), p + n * 2.3 + V(0, 0, .1), .6, .26, t=D.tint(.62, .2, WET), seg=1)
    if kind == 'stair':                                                                # a collar of rock round the last frame: it shuts the wider tunnel on the Hearth Spur (15.4 wide, 23 high)
        T['collar'] = D.Bag(); e = L[-1]; ys = [-11, -8.6, -6.4, -4.4, -1.5, 1.5, 4.4, 6.4, 8.6, 11]; zs = [-1.5, .9, 3.3, 6, 8.7, 11, 13.6, 16.2, 19, 22, 26.5]; q = {}
        for i, y in enumerate(ys):
            for j, z in enumerate(zs): rim = abs(y) <= 4.4 and z <= 8.7; q[i, j] = e + V(-.35 if rim else -g.uniform(.1, 2.4), y + (0 if rim or abs(y) > 10 else g.uniform(-.7, .7)), z + (0 if rim or j in (0, 10) else g.uniform(-.8, .8)))
        for i in range(len(ys) - 1):
            for j in range(len(zs) - 1):
                if ys[i] >= -4.4 and ys[i + 1] <= 4.4 and zs[j + 1] <= 8.7: continue
                c = np.array(ROCK_END) * g.uniform(.82, 1.08); T['collar'].quad([q[i, j], q[i + 1, j], q[i + 1, j + 1], q[i, j + 1]], [(0, 0), (1, 0), (1, 1), (0, 1)], c)
    return {k: b.arr() for k, b in T.items() if b.P}, lamps


DIRS = dict(stair='bend_stair', gallery='bend_gallery', run='bend_run'); PATHS = dict(stair=STAIR, gallery=GALLERY, run=RUN)
if __name__ == '__main__':
    what = sys.argv[1]
    if what in DIRS:
        P = PATHS[what]; d = f'{WORK}/{DIRS[what]}'; os.makedirs(d + '/out', exist_ok=True); v, f = tube(P, 5.3 if what == 'stair' else 5.8, 10.2 if what == 'stair' else 10., seed=dict(stair=5, gallery=8, run=11)[what])
        if what != 'run' and sight(v, f, P) > 45: print('   TOO FAR: more turning needed')
        st, lamps = furnish(what, P); np.savez(d + '/out/rock.npz', v=v, f=f); np.savez(d + '/out/static.npz', **{f'{k}|{i}': a for k, q in st.items() for i, a in enumerate(q)}); json.dump(dict(dyn={}, lamps=lamps, path=fine(P, 6.)[0].tolist()), open(d + '/out/scene.json', 'w'))
        print(what, len(f), 'raw triangles, ends', P[0].round(1), P[-1].round(1), 'heading at the end', (P[-1] - P[-4]).round(2))
    elif what == 'neck': join('d', tube(NECK, [(0, 13.4), (22, 11.), (44, 6.4), (999, 5.3)], [(0, 20.), (22, 17.), (50, 10.8), (999, 10.2)], seed=6))
    elif what == 'crack':
        v, f = tube(AME, [(0, 5.), (30, 4.6), (110, 4.4), (999, 6.)], [(0, 10.), (100, 9.5), (150, 15.), (999, 26.)], seed=9, ends=(1, 1)); sight(v, f, AME); join('am', (v, f), only=lambda p: p[..., 0] > -9.)
        P, N, U, T = [], [], [], []; g = np.random.default_rng(4); from mathutils import Vector as Q; from mathutils.bvhtree import BVHTree; tr = BVHTree.FromPolygons(v.tolist(), f.tolist()); L, u = fine(AME, .5); lights = []
        for i, s_ in enumerate((34, 62, 84, 103, 120, 134, 146)):                         # the first crystals: single ones, then more, they light the way down
            k = int(s_ / u[-1] * (len(L) - 1)); d = L[k + 1] - L[k]; side = V(-d[1], d[0], 0) * (1 if i % 2 else -1); side /= np.linalg.norm(side); h = tr.ray_cast(Q(L[k] + [0, 0, 1.2 + g.uniform(0, 2)]), Q(side), 30); q = np.array(h[0]); lights.append((q - side * 2.2 + [0, 0, 1.]).round(2).tolist())
            for j in range(2 + i):
                ax = -side * g.uniform(.5, 1.1) + V(*g.normal(0, .55, 3)) + [0, 0, .5]; ax /= np.linalg.norm(ax); l = g.uniform(1.2, 2.6) * (1 + i * .12); r = l * g.uniform(.14, .22); a = np.cross(ax, [0, 0, 1.]); a /= np.linalg.norm(a) + 1e-9; b = np.cross(ax, a); c0 = q + side * .5 + V(*g.normal(0, .5, 3))
                ring = lambda z, r: [c0 + ax * z + (a * math.cos(t) + b * math.sin(t)) * r for t in np.arange(6) * math.pi / 3]; lo, hi, tip = ring(0, r * .8), ring(l * .78, r), c0 + ax * l
                for m in range(6):
                    n_ = (m + 1) % 6
                    for tri, w in (((lo[m], lo[n_], hi[n_]), (0, 0, .78)), ((lo[m], hi[n_], hi[m]), (0, .78, .78)), ((hi[m], hi[n_], tip), (.78, .78, 1))): nn = np.cross(tri[1] - tri[0], tri[2] - tri[0]); nn /= np.linalg.norm(nn) + 1e-9; P += tri; N += [nn] * 3; U += [(0, 0)] * 3; T += [(e, 0, 0) for e in w]
        np.savez(f'{WORK}/am/out/static_neck.npz', **{f'neck|{i}': np.array(a) for i, a in enumerate((P, N, U, T))}); json.dump(lights, open(f'{WORK}/am/out/neck.json', 'w'))
    elif what == 'slope':
        from mathutils import Vector as Q; from mathutils.bvhtree import BVHTree; r = np.load(f'{WORK}/d/out/rock_joined.npz'); t = BVHTree.FromPolygons(r['v'].tolist(), r['f'].tolist()); X, Y = np.arange(-160, 180., 1.), np.arange(-160, 60., 1.)
        hull = np.array([[(lambda h: h[0].z if h[0] else -999.)(t.ray_cast(Q((x + .01, y + .01, 300)), Q((0, 0, -1)))) for y in Y] for x in X])
        inside = lambda p: p[..., 0] > -113
        v, f = tube(SLOPE, [(0, 6.4), (8, 6.2), (16, 5.3), (999, 5.2)], [(0, 11.9), (10, 11.), (999, 9.8)], seed=15); sight(v, f, SLOPE); join('d', (v, f), only=inside, src='rock_joined', dst='rock_slope')
        st, lamps = furnish('gallery', SLOPE[:-1]); T = {'n' + k: b for k, b in st.items()}; from sites import Fit; fit = Fit('delve', None); g = np.random.default_rng(8); import delve as D; B = D.Bag()
        for a in np.arange(0, 6.28, 6.283 / 17):                                          # stones round the wheel's shaft, so nobody walks into it by chance
            r_ = next(q for q in np.arange(9, 24, .5) if all(hull[int(17 + (q + e) * math.cos(a) + 160), int((q + e) * math.sin(a) + 160)] > 40 for e in (0, 1, 2, 3))) + 2.6; c = V(17 + r_ * math.cos(a), r_ * math.sin(a), 0); w = g.uniform(1.5, 2.5); d = V(-math.sin(a), math.cos(a), g.uniform(-.12, .12)); c[2] = fit.ground(c[:1], c[1:2])[0] + g.uniform(.2, .7); D.beam(B, c - d * w, c + d * w, g.uniform(1.7, 2.6), g.uniform(1.8, 3.2), t=D.tint(.9, .12), c=.3, seg=2)
        T['nold'] = B.arr(); np.savez(f'{WORK}/d/out/static_neck.npz', **{f'{k}|{i}': a for k, b in T.items() for i, a in enumerate(b)}); json.dump([q['p'] for q in lamps], open(f'{WORK}/d/out/neck.json', 'w'))
    elif what == 'ruby':
        v, f = tube(RUBY, [(0, 6.2), (200, 5.8), (225, 5.4), (999, 3.8)], [(0, 11.5), (205, 11.), (999, 24.)], seed=12, ends=(1, 1), beds=True); sight(v, f, RUBY); join('ru', (v, f), only=lambda p: p[..., 0] > -107.)
        sys.path.insert(0, f'{WORK}/coal'); import delve as D; L, u = fine(RUBY, .5); T = dict(nwood=D.Bag(), niron=D.Bag()); lights = []; at = lambda s: np.array([np.interp(s, u, L[:, k]) for k in range(3)])
        for i, s_ in enumerate((2, 27, 52, 77, 102, 127, 152, 177, 202, 226)):             # timber sets, every second one carries a lamp under its beam
            p = at(s_); d = at(s_ + .6) - at(s_ - .6); d[2] = 0; d /= np.linalg.norm(d); n = V(-d[1], d[0], 0); w = 4.7; h = 9.; t = lambda: D.tint(.8, .14, (.98, .93, .86))
            for k in (-1, 1): D.beam(T['nwood'], p + n * w * k - V(0, 0, .6), p + n * (w - .35) * k + V(0, 0, h), .95, .95, t=t()); D.beam(T['nwood'], p + n * (w - .3) * k + V(0, 0, h - 2.6), p + n * (w - 2.6) * k + V(0, 0, h - .1), .5, .5, t=t())
            D.beam(T['nwood'], p - n * (w + .9) + V(0, 0, h + .45), p + n * (w + .9) + V(0, 0, h + .45), 1.05, 1.05, t=t())
            if i % 2 and i != 9: continue
            q = p + n * 1.9 * (1 if i % 4 else -1) + V(0, 0, h - 1.55); D.beam(T['niron'], q + V(0, 0, 1.2), q + V(0, 0, 1.9), .1, .1, (1, 0, 0), (1, 1, 1), seg=1, c=.01); lights.append(q.round(2).tolist())
            D.lathe(T['niron'], q + V(0, 0, .62), [(.5, 0), (.42, .12), (.08, .45), (.05, .7)], 8, (1, 1, 1)); D.lathe(T['niron'], q - V(0, 0, .75), [(.0, 0), (.5, .0), (.5, .14), (.4, .16)], 8, (1, 1, 1)); cage(D, T['niron'], q)
        np.savez(f'{WORK}/ru/out/static_neck.npz', **{f'{k}|{i}': a for k, b in T.items() for i, a in enumerate(b.arr())}); json.dump(lights, open(f'{WORK}/ru/out/neck.json', 'w'))
    elif what == 'mouth': join('coal', tube(MOUTH, 5.8, 10., seed=7))
