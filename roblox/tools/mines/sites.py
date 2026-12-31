"""Where each mine stands in the game, and how its outside meets the ground there (heights measured by ground/heights.py out of a saved place).
o: the mine's own zero point in world studs. q: quarter turns, as CFrame.Angles(0, q * 90, 0). All other numbers are the mine's own studs, z up.
field: x0, x1, y0, y1 of the ground that is looked up. keep: (x, y, r0, r1), nothing moves within r0 of the opening, from r1 on everything
lies on the game's ground. outline: x0, x1, y0, y1 of the hole cut in the game's ground (cut in the game itself, by install/fit_ground.lua).
open: no ground is added this close to keep's middle (else r0 + 5). wants: which outside triangles are needed at all, the game has its own ground beyond them."""
import numpy as np, math
SITES_ = {
    'emerald': dict(open=36, cap=(54, -17, -6, 16, 17), o=(-6456, 119, -540), q=2, old='EmeraldCave', field=(-90, 130, -90, 90), keep=(-4, 0, 15, 35), outline=(-54, 47, -47, 50), wants=lambda c: c[:, 0] < 32),
    'sapphire': dict(o=(2480, 48, 2260), q=1, field=(-90, 200, -90, 90), keep=(0, 0, 20, 40), outline=(-37, 44, -36, 36), wants=lambda c: c[:, 0] < 52),
    'coal': dict(o=(-11812, 116.5, -4224), q=1, field=(-110, 170, -110, 110), keep=(-8, 0, 30, 58), outline=(-58, 60, -58, 58), wants=lambda c: c[:, 0] < 68),
    'lead': dict(o=(-6424, 118, -2568), q=1, field=(-190, 230, -100, 100), outline=(-150, 190, -76, 66), wants=lambda c: np.ones(len(c), bool), crag=(-64, 181, -66, 57)),    # a rock of its own, its foot in a quarry
    'amethyst': dict(o=(-5220, 162, 4640), q=2, field=(-80, 260, -130, 130), keep=(181, -12, 22, 40), level=33, gone=lambda c: c[:, 0] < -9, outline=(148, 212, -54, 18), wants=lambda c: (c[:, 0] > 142) & (c[:, 1] > -62) & (c[:, 1] < 26)),
}
GROUND = '/mnt/project-files/mines/ground/'
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


class Fit:
    """lays the outside of a mine on the game's ground; what lies under the rock stays where it is"""
    def __init__(s, name, full):
        from mathutils import Vector as Q
        s.S = SITES_[name]; G = np.load(GROUND + name + '.npz'); s.G = G['x'], G['y'], G['h']; s.full, s.Q = full, Q

    def ground(s, x, y):
        X, Y, H = s.G; u = np.clip((x - X[0]) / 4, 0, len(X) - 1.001); v = np.clip((y - Y[0]) / 4, 0, len(Y) - 1.001); i, j = u.astype(int), v.astype(int); a, b = u - i, v - j
        return H[i, j] * (1 - a) * (1 - b) + H[i + 1, j] * a * (1 - b) + H[i, j + 1] * (1 - a) * b + H[i + 1, j + 1] * a * b

    def own(s, x, y, nudge=(0, 1.5, 4, 8)):     # the height of the mine's own outside there; at its edge a step inwards, never the halls below
        out = np.full(len(x), np.nan); kx, ky = s.S.get('keep', (60, 0))[:2]; lv = s.S.get('level', 30 if 'crag' in s.S else 0); near = 45 if 'crag' in s.S else 26
        for i, (a, b) in enumerate(zip(x, y)):
            r = math.hypot(a - kx, b - ky) + 1e-6
            for n in nudge:
                t = max(0, 1 - n / r); h = s.full.ray_cast(s.Q((float(kx + (a - kx) * t), float(ky + (b - ky) * t), 300)), s.Q((0, 0, -1)), 700)
                if h[0] is not None and abs(h[0].z - lv) < near: out[i] = h[0].z; break
        return out

    def rim(s, x, y):                           # a crag comes down to the game's ground along its edges, but for the quarry in front of it
        x0, x1, y0, y1 = s.S['crag']; e = np.minimum.reduce([x1 - x, y - y0, y1 - y]) - 4.5 - 3 * np.sin(x * .13 + y * .05) - 2 * np.sin(x * .29 + 2 + y * .21) - 1.5 * np.sin(y * .37); w = ss(30, 5, e); m = w > 0; d = np.zeros(len(x))
        if m.any(): o = s.own(x[m], y[m]); k = s.ground(x[m], y[m]) - .3 - 1.2 * (e[m] < 4) - o; d[m] = np.where(np.isnan(o), 0, w[m] * np.minimum(0, k) + ss(16, 5, e[m]) * np.maximum(0, k))
        return d

    def quarry(s, st=4.):                       # the open floor before the rock and the cart road that comes down to it
        x0, x1, y0, y1 = s.S['outline']; far = s.S['crag'][0]; X = np.arange(x0 - 7, far + 9, st); Y = np.arange(y0 - 7, y1 + 7 + st, st); A, B = np.meshgrid(X, Y, indexing='ij'); x, y = A.ravel(), B.ravel(); g = s.ground(x, y)
        w = 2.1 + .5 * np.sin(x * .21 + 1) * np.sin(y * .27) * ss(-68, -74, x) + .1 * ss(-72, -66, x) - 1.4 * ss(-58, -55, x); up = ss(-98, -150, x); gate = s.ground(np.array([-150.]), np.array([0.]))[0]; mid = 5 * np.sin((x + 98) / 17) * ss(-98, -120, x); half = 8 + 15 * ss(-112, -92, x) - 5 * ss(-84, -70, x); steep = 1.7 + 9 * ss(-76, -69, x)
        side = np.maximum(0, np.abs(y - mid) - half + 2.2 * np.sin(x * .37 + y * .11)); z = w * (1 - up) + gate * up + np.where(side > 0, np.minimum(side * steep, 40), 0) + 1.3 * np.sin(x * .5) * np.sin(y * .44) * ss(0, 5, side); out = np.maximum.reduce([x0 - x, y0 - y, y - y1])
        z = np.minimum(z, g) - np.where(out > -5, np.clip((out + 5) * .06, 0, 1.6), 0); n = len(Y); f = np.array([t for i in range(len(X) - 1) for j in range(n - 1) for a in [i * n + j] for t in ((a, a + n, a + n + 1), (a, a + n + 1, a + 1))])
        v = np.c_[x, y, z]; c = v[f].mean(1); top = c[:, 2] > s.ground(c[:, 0], c[:, 1]) - 1.6; low = side[f].max(1) < 1.2; return v, f, dict(Turf=top & ~low, Floor=low, Land=~top & ~low)

    def foot(s, st=4.):                         # turf round the foot of the crag, so that rock and grass meet in a crooked line
        x0, x1, y0, y1 = s.S['outline']; a, b, c, d = s.S['crag']; X = np.arange(a, x1 + 7 + st, st); Y = np.arange(y0 - 7, y1 + 7 + st, st); A, B = np.meshgrid(X, Y, indexing='ij'); x, y = A.ravel(), B.ravel(); n = len(Y)
        out = np.maximum.reduce([x - x1, y0 - y, y - y1]); z = s.ground(x, y) - np.where(out > -5, np.clip((out + 5) * .06, 0, 1.6), 0); e = np.minimum.reduce([b - x, y - c, d - y])
        f = np.array([t for i in range(len(X) - 1) for j in range(n - 1) for q in [i * n + j] if e[[q, q + 1, q + n, q + n + 1]].min() < 13 + 9 * ss(-28, -46, x[q]) for t in ((q, q + n, q + n + 1), (q, q + n + 1, q + 1))]); v = np.c_[x, y, z]
        E = np.sort(np.r_[f[:, :2], f[:, 1:], f[:, [2, 0]]], 1); E, k = np.unique(E, axis=0, return_counts=True); E = E[(k == 1) & (out[E].max(1) < -2)]; m = len(v)      # its inner edge goes down into the rock
        low = v - [0, 0, 1] * np.maximum(9, z - 1.5)[:, None] * (x < -24)[:, None] - [0, 0, 5]; w = np.r_[np.c_[E, E[:, 1] + m], np.c_[E[:, 0], E[:, 1] + m, E[:, 0] + m]]; v = np.r_[v, low]
        for ya, yb in ((y0, -28.5), (15.2, y1)):  # and behind the end of the quarry's walls, across to the rock
            Y = np.linspace(ya, yb, 9); g = s.ground(Y * 0 + a + 3, Y) - .5; m = len(v); i = np.arange(8); v = np.r_[v, np.c_[Y * 0 + a + 3, Y, g], np.c_[Y * 0 + a + 3, Y, Y * 0]]; w = np.r_[w, np.c_[i, i + 1, i + 10] + m, np.c_[i, i + 10, i + 9] + m]
        return v, f, np.r_[w, w[:, ::-1]]

    def shift(s, x, y):
        if 'crag' in s.S: return s.rim(x, y)
        kx, ky, r0, r1 = s.S['keep']; r = np.hypot(x - kx, y - ky); x0, x1, y0, y1 = s.S['outline']; out = np.maximum.reduce([x0 - x, x - x1, y0 - y, y - y1])
        w = ss(r0, r1, r) * (out < 30); m = w > 0; d = np.zeros(len(x))
        if m.any(): o = s.own(x[m], y[m]); d[m] = np.where(np.isnan(o), 0, w[m] * (s.ground(x[m], y[m]) - o))
        return d - np.where((out > -5) & (out < 30), np.clip((out + 5) * .06, 0, 1.6), 0)

    def wants(s, c):                            # the mine's own turf ends a little way under the game's ground
        x0, x1, y0, y1 = s.S['outline']; return s.S['wants'](c) & (np.maximum.reduce([x0 - c[:, 0], c[:, 0] - x1, y0 - c[:, 1], c[:, 1] - y1]) < 5)

    def verts(s, v, top=4.):                    # rock: only what looks at the sky
        v = np.array(v, float); o = s.own(v[:, 0], v[:, 1]); m = v[:, 2] > np.nan_to_num(o, nan=1e9) - top; v[m, 2] += s.shift(v[m, 0], v[m, 1]); return v

    def skirt(s, st=5.):                        # ground of the mine's own where its turf does not reach the edge of the cut
        x0, x1, y0, y1 = s.S['outline']; X = np.arange(x0 - 7, x1 + 7 + st, st); Y = np.arange(y0 - 7, y1 + 7 + st, st); A, B = np.meshgrid(X, Y, indexing='ij'); x, y = A.ravel(), B.ravel()
        o = s.own(x, y, (0,)); miss = ((np.isnan(o) | ~s.wants(np.c_[x, y, x * 0])) & (np.hypot(x - s.S['keep'][0], y - s.S['keep'][1]) > s.S.get('open', s.S['keep'][2] + 5))).reshape(A.shape);
        out = np.maximum.reduce([x0 - x, x - x1, y0 - y, y - y1]); v = np.c_[x, y, s.ground(x, y) - np.where(out > -5, np.clip((out + 5) * .06, 0, 1.6), 0)]; n = len(Y); f = []
        for i in range(len(X) - 1):
            for j in range(n - 1):
                if miss[i:i + 2, j:j + 2].any(): a = i * n + j; f += [(a, a + n, a + n + 1), (a, a + n + 1, a + 1)]
        return v, np.array(f, int).reshape(-1, 3)

    def hem(s, st=4.):                          # an upright strip of earth right under the edge of the cut: no gap shows where the mine and the ground part in height
        x0, x1, y0, y1 = s.S['outline']; e = .4; L = lambda a, b: np.linspace(a, b, int(abs(b - a) / st) + 2)[:-1]; a, b, c, d = x0 - e, x1 + e, y0 - e, y1 + e
        x = np.r_[L(a, b), np.full(len(L(c, d)), b), L(b, a), np.full(len(L(d, c)), a)]; y = np.r_[np.full(len(L(a, b)), c), L(c, d), np.full(len(L(b, a)), d), L(d, c)]
        g = s.ground(x, y); o = s.own(x, y, (0, 1.5)); m = np.where(np.isnan(o), g - 6, o + s.shift(x, y)); m = np.clip(m, g - 14, g + 4); up = np.maximum(g, m) - .5; lo = np.minimum(g - 6, m) - 2; n = len(x)
        i = np.arange(n); j = (i + 1) % n; f = np.r_[np.c_[i, j, j + n], np.c_[i, j + n, i + n]]; return np.r_[np.c_[x, y, up], np.c_[x, y, lo]], np.r_[f, f[:, ::-1]]

    def cap(s):                                 # a hole to the sky that now lies deep under the game's hill: a vault of earth over it, full of the great tree's glowing leaves
        x, y, z, r, h = s.S['cap']; rng = np.random.default_rng(5); A = np.linspace(0, 2 * np.pi, 21)[:-1]; T = np.linspace(0, np.pi / 2, 7)[:-1]
        v = np.array([(x + r * math.cos(t) * math.cos(a) * k, y + r * math.cos(t) * math.sin(a) * k, z + h * math.sin(t)) for i, t in enumerate(T) for a in A for k in [1 + .16 * rng.random() * (i > 0)]] + [(x, y, z + h)]); f = []
        for i in range(6):
            for j in range(20):
                a, b = i * 20 + j, i * 20 + (j + 1) % 20; f += [(a, b + 20, b), (a, a + 20, b + 20)] if i < 5 else [(a, 120, b)]
        roots, leaves = [], []
        for _ in range(9):                      # roots out of the vault, reaching for the edge
            a = rng.random() * 6.283; q = [np.array([x + math.cos(a + t * .5) * r * (.25 + .75 * t), y + math.sin(a + t * .5) * r * (.25 + .75 * t), z + (h - 1.5) * math.cos(t * 1.5) - 1.2]) for t in np.linspace(0, 1, 6)]
            for p0, p1, w0, w1 in zip(q, q[1:], np.linspace(1.3, .5, 6), np.linspace(1.3, .5, 6)[1:]):
                d = (p1 - p0) / np.linalg.norm(p1 - p0); u = np.cross(d, [.3, .2, 1]); u /= np.linalg.norm(u); w = np.cross(d, u); R0, R1 = [[c + (u * math.cos(k * 1.2566) + w * math.sin(k * 1.2566)) * m for k in range(5)] for c, m in ((p0, w0), (p1, w1))]
                roots += [t for k in range(5) for t in (R0[k], R1[k], R1[(k + 1) % 5], R0[k], R1[(k + 1) % 5], R0[(k + 1) % 5])]
        for _ in range(170):
            a, e = rng.random() * 6.283, math.asin(.25 + .75 * rng.random()); m = .72 + .2 * rng.random(); c = np.array([x + r * math.cos(e) * math.cos(a) * m, y + r * math.cos(e) * math.sin(a) * m, z + h * math.sin(e) * m]); u, w = np.linalg.qr(rng.normal(size=(3, 2)))[0].T; n = .8 + 1.1 * rng.random()
            q = [c - u * n, c + w * n * .45, c + u * n, c - w * n * .45]; leaves += [q[i] for i in (0, 1, 2, 0, 2, 3, 2, 1, 0, 3, 2, 0)]
        return dict(Land=v[np.array(f)].reshape(-1, 3), Root=np.array(roots), FoliageGlow=np.array(leaves))

    def things(s, P, name=''):                           # every loose piece rides on the ground under its middle
        from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
        k, iv = np.unique(np.round(P * 500).astype('i8'), axis=0, return_inverse=True); f = iv.reshape(-1, 3); n = len(k)
        lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (n, n)))[1][iv.ravel()]; N = lab.max() + 1; c = np.bincount(lab, minlength=N)
        mid = np.stack([np.bincount(lab, P[:, i], N) / c for i in range(3)], 1); low = np.full(N, 1e9); np.minimum.at(low, lab, P[:, 2]); size = np.zeros(N); np.maximum.at(size, lab, np.hypot(*(P[:, :2] - mid[lab][:, :2]).T))
        o = s.own(mid[:, 0], mid[:, 1]); out = low > np.nan_to_num(o, nan=1e9) - 6; d = np.zeros(N); d[out] = s.shift(mid[out, 0], mid[out, 1]); big = size > 26
        P = P.copy(); q = ~big[lab]; P[q, 2] += d[lab][q]; return P, (s.wants(mid)[lab] | ~out[lab]) & ~(s.S['gone'](mid)[lab] if 'gone' in s.S and name != 'neck' else False)
