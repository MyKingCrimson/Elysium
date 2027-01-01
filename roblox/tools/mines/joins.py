"""The five ways between the mines: each a bend that stands twice (Passage), flooded in its middle, with one shortcut that opens from the far side.
z up, studs; every way starts at 0,0,0 along +x and is described by its plan (legs), its floor, roof, half width and water along the way.
    python3 joins.py <name> [...]     writes WORK/way_<name>/out for game.py"""
import json, math, os, sys
import numpy as np
try: import bpy
except ImportError: pass
from bends import legs, fine, skin, sight, WORK, V, ss
J_ = lambda *L: legs((0, 0, 0), 0, list(L), None)
at_ = lambda k: (lambda s: np.interp(s, *zip(*k)))

# plan; floor, roof and half width along the way; level of the water
PLANS = dict(
    shield=dict(plan=J_((18, 88), (17, -88), (18, -88), (21, 88), (18, 88), (17, -88), (18, -88), (18, 88), (14, 0)), level=-5.,       # Lead to Emerald: wade to the war gate, dive under it
        floor=[(0, 0), (24, 0), (44, -8.2), (80, -8.4), (85, -19), (99, -19), (104, -8.4), (152, -8.2), (176, 0), (999, 0)], roof=[(0, 10), (24, 10), (52, 5), (70, 7), (78, 15), (106, 15), (114, 6), (150, 5), (176, 10), (999, 10)], half=[(0, 5.3), (72, 5.1), (82, 9), (98, 9), (107, 5.1), (999, 5.3)]),
    cistern=dict(plan=J_((18, -88), (17, 88), (17, 88), (16, -88), (25, -88), (18, 88), (18, 88), (18, -88), (18, 0)), level=-3.,       # Emerald to Ruby: a built cistern full of drowned kings
        floor=[(0, 0), (26, 0), (46, -12), (164, -12), (186, 0), (999, 0)], roof=[(0, 10), (30, 10), (80, 8), (98, 13), (132, 13), (152, 8), (186, 10), (999, 10)], half=[(0, 5.3), (92, 5.3), (103, 9.8), (124, 9.8), (135, 5.3), (999, 5.3)]),
    root=dict(plan=J_((18, -88), (17, 88), (18, 88), (15, -88), (24, 88), (18, -88), (17, -88), (18, 88), (16, 0)), level=-4.5,       # Amethyst to Sapphire: under the roots, a raft on a rope
        floor=[(0, 0), (26, 0), (48, -7.6), (97, -7.8), (102, -18), (122, -18), (127, -7.8), (176, -7.6), (198, 0), (999, 0)], roof=[(0, 10), (30, 10), (74, 6), (94, 17), (124, 17), (140, 6), (198, 10), (999, 10)], half=[(0, 5.3), (20, 5.3), (30, 4.9), (62, 4.9), (90, 5.3), (101, 9.5), (122, 9.5), (133, 5.3), (999, 5.3)]),
    needle=dict(plan=J_((18, 88), (16, -88), (18, -84), (16, 84), (27, 88), (16, -88), (20, -88), (18, 88), (18, 0)), level=-4.,       # Coal to Lead: two dives, the mushrooms breathe between them
        floor=[(0, 0), (24, 0), (46, -14), (92, -15), (104, -5.4), (121, -5.4), (130, -15), (160, -15), (184, 0), (999, 0)], roof=[(0, 10), (26, 10), (44, 4), (53, -6.5), (72, -6.5), (80, 6), (100, 15), (130, 15), (140, 8), (160, 8), (184, 10), (999, 10)], half=[(0, 5.3), (93, 5.3), (104, 9.5), (125, 9.5), (136, 5.3), (999, 5.3)]),
    hoist=dict(plan=J_((20, -88), (18, 88), (25, 88), (17, -88), (18, -84), (16, 84), (18, 88), (18, -88), (18, 0)), level=-30.,       # Delve to Amethyst: jump into the well, dive under its sill, come up among the first crystals
        floor=[(0, 0), (64, 0), (68, -42), (88, -42), (116, -42), (150, -24), (999, -24)], roof=[(0, 10), (50, 10), (58, 14), (86, 14), (90, -32.5), (106, -32.5), (112, -18), (150, -14), (999, -14)], half=[(0, 5.3), (46, 5.3), (57, 9.5), (78, 9.5), (89, 5.3), (999, 5.3)]))


# both copies of a way stand on the same grain of the water (4 studs), so its end lies a whole number of cells from its start and the two
# water tables have the same height in a cell: END is the floor at the far end for that (from the heights of the doorways, see cuts.DOORS)
END = dict(shield=.69, cistern=.54, root=.36, needle=-.87, hoist=-24.57)
for n_, K in PLANS.items():
    P, u = fine(np.array(K["plan"]), 1.); e = P[-1, :2]; K['plan'] = P + np.r_[np.round(e / 4) * 4 - e, 0] * ss(16, u[-1] - 16, u)[:, None]; d = END[n_] - K['floor'][-1][1]
    for k in ('floor', 'roof'): K[k] = K[k][:-2] + [(q, h + d) for q, h in K[k][-2:]]


def line(n):                                    # the way as people take it: on the floor, or at the water where it is deep
    K = PLANS[n]; P, u = fine(K['plan'], 1.); P = P.copy(); P[:, 2] = at_(K['floor'])(u); return P


def body(n):                                    # the line people really follow: on the floor, or swimming near the surface where it is deep
    K = PLANS[n]; P, u = fine(K['plan'], 1.); P = P.copy(); F = at_(K['floor'])(u); P[:, 2] = np.maximum(F, np.minimum(K['level'] - 5, at_(K['roof'])(u) - 4)); return fine(P, 6.)[0].tolist()


def hall(n, seed, st=1.):
    from scipy.spatial import cKDTree
    K = PLANS[n]; L, u = fine(K['plan'], .7); F, R, W = at_(K['floor'])(u), at_(K['roof'])(u), at_(K['half'])(u); L = L.copy(); L[:, 2] = F
    lo, hi = np.r_[L[:, :2].min(0) - 17, F.min() - 6], np.r_[L[:, :2].max(0) + 17, R.max() + 6]; X, Y, Z = [np.arange(a, b, st) for a, b in zip(lo, hi)]; x, y, z = np.meshgrid(X, Y, Z, indexing='ij')
    _, i = cKDTree(L[:, :2]).query(np.stack([x[..., 0], y[..., 0]], -1), workers=4); i = np.repeat(i[..., None], len(Z), 2); T = np.gradient(L[:, :2], axis=0); T = np.c_[T / (np.linalg.norm(T, axis=1)[:, None] + 1e-9), np.zeros(len(L))]
    lat = np.hypot(x - L[i, 0], y - L[i, 1]); dz = z - F[i]; h = R[i] - F[i]; s = u[i]; built = .45 if n == 'cistern' else 1.
    d = np.maximum(np.maximum(lat - W[i] - .35 * built * np.sin(x * .5 + y * .4 + z * .7) + np.maximum(0, z - R[i] + h * .35) * .5, z - R[i] - .5 * np.sin(x * .4 + y * .3)), -dz)
    amp = np.where(dz < 1.3, .13, .9 * built)
    for k, sg in ((0, -1), (len(L) - 1, 1)):
        o = ((x - L[k, 0]) * T[k, 0] + (y - L[k, 1]) * T[k, 1]) * sg; m = np.abs(s - u[k]) < 14; d = np.where(m, np.maximum(d, o + .01), d); amp = np.where(m & (np.abs(o) < 1.2), 0, amp)
    return skin(d, amp, X, Y, Z, lo, st, seed, n == 'cistern', L, T, (1, 1))


PATHS = {n: line(n) for n in PLANS}
MID = dict(shield=91, cistern=114, root=109, needle=115, hoist=68)
LADDER = 3.        # studs to the left of the middle, at the end of the planks
WET = (.72, .70, .68); STONE = (.86, .9, .9)


class Lay:
    """places things along a way: (studs along, studs to the left, height)"""
    def __init__(s, n):
        K = PLANS[n]; s.P, s.u = fine(K['plan'], .5); s.K = K; s.end = s.u[-1]; s.level = K['level']; r = np.load(f'{WORK}/way_{n}/out/rock.npz')
        from mathutils import Vector as Q; from mathutils.bvhtree import BVHTree; s.Q = Q; s.tr = BVHTree.FromPolygons(r['v'].tolist(), r['f'].tolist())
    def c(s, a): return np.array([np.interp(a, s.u, s.P[:, k]) for k in (0, 1)] + [0.])
    def way(s, a): d = (s.c(a + .6) - s.c(a - .6)); return d / np.linalg.norm(d)
    def side(s, a): d = s.way(a); return V(-d[1], d[0], 0)
    def at(s, a, lat=0, z=0): return s.c(a) + s.side(a) * lat + V(0, 0, z)
    def floor(s, a): return float(at_(s.K['floor'])(a))
    def ray(s, p, d, far=40):
        h = s.tr.ray_cast(s.Q(p), s.Q(d), far); return (None, None) if h[0] is None else (np.array(h[0]), np.array(h[1]))
    def ground(s, p): h = s.ray(p, (0, 0, -1)); return h[0] if h[0] is not None else np.array(p)
    def wall(s, a, sg, z): return s.ray(s.at(a, 0, z), s.side(a) * sg)


def king(D, B, p, yaw, h, seed, broken=False):    # a tall still figure in a long robe, hands folded on a sword; worn by water
    g = np.random.default_rng(seed); k = h / 11.; c, n = math.cos(yaw), math.sin(yaw); f, r = V(c, n, 0), V(-n, c, 0); t = lambda: np.array([.86, .88, .86]) * g.uniform(.86, 1.06)
    D.beam(B, p - f * 1.9 * k + V(0, 0, .5 * k), p + f * 1.9 * k + V(0, 0, .5 * k), 3.9 * k, 1.2 * k, t=t(), c=.14, seg=1)
    def ring(z, a, b): return [p + V(0, 0, z * k) + f * a * k * math.cos(w) + r * b * k * math.sin(w) * (1 + .05 * math.sin(5 * w + seed)) for w in np.arange(12) * math.pi / 6]
    R = [ring(*q) for q in ((1., 1.35, 1.75), (2.2, 1.15, 1.5), (4.6, .95, 1.22), (6.2, .85, 1.12), (7.5, .98, 1.5), (8.3, .9, 1.62), (8.75, .55, .95), (8.95, .3, .36))]
    for a, b in zip(R[:-1], R[1:]):
        for i in range(12): j = (i + 1) % 12; B.quad([a[i], a[j], b[j], b[i]], [(i / 6, 0), ((i + 1) / 6, 0), ((i + 1) / 6, .4), (i / 6, .4)], t() * (.9 if i % 2 else 1.))
    if not broken:
        q = p + V(0, 0, 8.8 * k) + f * .12 * k; D.lathe(B, q, [(.34 * k, 0), (.62 * k, .35 * k), (.72 * k, .95 * k), (.6 * k, 1.5 * k), (.02, 1.75 * k)], 9, t()); D.lathe(B, q + V(0, 0, 1.15 * k), [(.66 * k, 0), (.8 * k, .06 * k), (.82 * k, .36 * k), (.5 * k, .5 * k), (.02, .62 * k)], 9, t())
        for w in np.arange(9) * 2 * math.pi / 9: o = q + V(0, 0, 1.45 * k) + (f * math.cos(w) + r * math.sin(w)) * .76 * k; D.beam(B, o, o + V(0, 0, (.95 if w == 0 else .6) * k) + (f * math.cos(w) + r * math.sin(w)) * .1 * k, .3 * k, .16 * k, f * -math.sin(w) + r * math.cos(w), t(), seg=1, taper=.25)      # the crown's points
        D.beam(B, q + f * .6 * k + V(0, 0, 1.12 * k), q + f * .82 * k + V(0, 0, .55 * k), .2 * k, .24 * k, (c, n, 0), t() * 1.1, seg=1); [D.beam(B, q + f * .62 * k + r * .12 * k * sg + V(0, 0, 1.14 * k), q + f * .48 * k + r * .5 * k * sg + V(0, 0, 1.1 * k), .16 * k, .22 * k, t=t() * 1.1, seg=1) for sg in (-1, 1)]
        D.beam(B, q + f * .45 * k + V(0, 0, .6 * k), q + f * .62 * k - V(0, 0, 1.3 * k), .75 * k, .4 * k, (c, n, 0), t(), seg=1, taper=.45)
    for sg in (-1, 1): a = p + V(0, 0, 7.9 * k) + r * 1.5 * k * sg; e = p + V(0, 0, 5.9 * k) + r * 1.45 * k * sg + f * .7 * k; D.beam(B, a, e, .85 * k, .9 * k, t=t(), seg=1); D.beam(B, e, p + V(0, 0, 5.7 * k) + f * 1.5 * k + r * .2 * sg * k, .7 * k, .7 * k, t=t(), seg=1)
    D.beam(B, p + f * 1.55 * k + V(0, 0, 1.2 * k), p + f * 1.55 * k + V(0, 0, 6. * k), .5 * k, .2 * k, (c, n, 0), t(), seg=1); D.beam(B, p + f * 1.55 * k + V(0, 0, 5.4 * k) - r * .9 * k, p + f * 1.55 * k + V(0, 0, 5.4 * k) + r * .9 * k, .28 * k, .28 * k, t=t(), seg=1)


def crystal(T, c0, ax, l, r, g):                  # as in the Amethyst Cave: dark at the root, bright at the point
    ax = ax / np.linalg.norm(ax); a = np.cross(ax, [.1, 0, 1.]); a /= np.linalg.norm(a); b = np.cross(ax, a); ring = lambda z, r: [c0 + ax * z + (a * math.cos(t) + b * math.sin(t)) * r for t in np.arange(6) * math.pi / 3]; lo, hi, tip = ring(0, r * .8), ring(l * .78, r), c0 + ax * l
    for m in range(6):
        n = (m + 1) % 6
        for q, w in (((lo[m], lo[n], hi[n]), (0, 0, .78)), ((lo[m], hi[n], hi[m]), (0, .78, .78)), ((hi[m], hi[n], tip), (.78, .78, 1))): k = np.cross(q[1] - q[0], q[2] - q[0]); k /= np.linalg.norm(k) + 1e-9; T.P.append(np.array(q)); T.N.append(np.array([k] * 3)); T.U.append(np.zeros((3, 2))); T.T.append(np.array([(e, 0, 0) for e in w]))


def shroom(B, x, y, h, r, z0, g, n=18):           # the mushrooms of the Coal Cave's lowest hall, smaller
    lean = g.uniform(-.08, .08, 2) * h; ph = g.uniform(0, 6, 4); top = V(x + lean[0], y + lean[1], z0 + h); K = []; m = 8; nn = 9
    for j in range(m + 1): u = (j / m) ** 1.7; rad = r * .13 * (1 + 1.4 * (1 - u) ** 4 + .5 * u ** 5); c = V(x + lean[0] * u ** 1.6, y + lean[1] * u ** 1.6, z0 - 1. + (h + 1.) * u); K.append([c + V(math.cos(a), math.sin(a), 0) * rad * (1 + .1 * math.sin(3 * a + ph[0])) for a in np.arange(nn) * 2 * math.pi / nn])
    for j in range(m):
        for i in range(nn): k = (i + 1) % nn; B.quad([K[j][i], K[j][k], K[j + 1][k], K[j + 1][i]], [(0, 0)] * 4, (0, 0, 0))
    wav = lambda a: 1 + .05 * math.sin(3 * a + ph[1]) + .035 * math.sin(7 * a + ph[2]); R = [(.13, 0., 1), (.45, .035, 1), (.78, -.02, 1), (.98, -.10, 1), (1., -.085, 2), (.95, .02, 2), (.75, .15, 2), (.42, .26, 2), (.0, .31, 2)]
    Q_ = [[top + V(math.cos(a) * q * r * (wav(a) if q > .3 else 1), math.sin(a) * q * r * (wav(a) if q > .3 else 1), zz * r) for a in np.arange(n) * 2 * math.pi / n] for q, zz, _ in R]
    for j in range(len(R) - 1):
        t = R[j + 1][2] if R[j][2] == 2 else 1
        for i in range(n): k = (i + 1) % n; B.quad([Q_[j][i], Q_[j][k], Q_[j + 1][k], Q_[j + 1][i]], [(0, 0)] * 4, (t, 0, 0), True)
    return dict(p=[float(k) for k in top - V(0, 0, r * .25)], r=float(r), s=False)


def dam(D, B, W, s, z0, z1, half, hole, g, open_=None):    # dressed stones across the way; hole: half width, from, to; under it or open_ stays free as well
    h = 1.9
    for j, z in enumerate(np.arange(z0, z1, h)):
        x = -half - g.uniform(0, 1.8)
        while x < half:
            l = g.uniform(2.3, 3.8); a, b = x, x + l; x = b; m = z + h / 2
            cut = [(-hole[0], hole[0])] if hole[1] < m < hole[2] else []
            for lo, hi in ([(a, b)] if not cut else [(a, min(b, -hole[0])), (max(a, hole[0]), b)]):
                if hi - lo > .35: o = g.uniform(-.12, .12); D.beam(B, W.at(s + o, lo + .03, m), W.at(s + o, hi - .03, m), 2.6, h - .06, t=D.tint(.86, .14, STONE), c=.14, seg=1)


def furnish(n):
    sys.path.insert(0, f'{WORK}/coal'); import delve as D
    W = Lay(n); g = np.random.default_rng(40 + len(n)); T = {k: D.Bag() for k in ('wood', 'iron', 'cut', 'rope', 'bronze', 'statue', 'root', 'mush', 'gem', 'glow')}; lamps, glow, mush = [], [], []; c = MID[n]; wl = W.level
    from bends import cage
    def lamp(a, sg, e=.5, z=None):
        h = W.wall(a, sg, W.floor(a) + 7.2 if z is None else z)[0]
        if h is None: return
        d = W.side(a) * sg; q = h - d * 1.7; D.beam(T['wood'], h + d * .9, h - d * 2.1, .32, .32, t=D.tint(.7, .1, WET)); q = q - [0, 0, 1.15]; lamps.append(dict(p=[float(k) for k in q], e=e))
        D.lathe(T['iron'], q + V(0, 0, .62), [(.5, 0), (.42, .12), (.08, .45), (.05, .7)], 8); D.lathe(T['iron'], q - V(0, 0, .75), [(.0, 0), (.5, .0), (.5, .14), (.4, .16)], 8); cage(D, T['iron'], q)
    def frame(a, w=4.7, h=8.6, B='wood', th=.95):
        z = W.floor(a); k = lambda: D.tint(.7, .14, WET) if B == 'wood' else D.tint(.86, .12, STONE); j = .35 if B == 'wood' else 0
        for sg in (-1, 1): D.beam(T[B], W.at(a, w * sg, z - .6), W.at(a, (w - j) * sg, z + h), th, th, t=k())
        D.beam(T[B], W.at(a, -w - .5, z + h + th * .45), W.at(a, w + .5, z + h + th * .45), th * 1.1, th * 1.1, t=k())
    ends = (.6, W.end - .6); lamp(13, 1); lamp(W.end - 13, -1)
    def needle(a, lat, up, l, r, B='cut'):        # dripstone: hangs, stands, or both
        z = W.floor(a); p = W.at(a, lat, z + 3); q = W.ray(p, (0, 0, 1 if up else -1))[0]
        if q is None: return
        sg = -1 if up else 1; w = 1 if up else .8; pr = [(r * 1.5, -1.), (r * 1.05, .06 * l), (r * .74, .25 * l), (r * .5 * w, .5 * l), (r * .3, .75 * l), (.03, l)]; k = g.uniform(-.05, .05, 2); D.lathe(T[B], q, pr, 9, D.tint(.84, .1, (.93, .97, .95)), axis=(k[0], k[1], sg), rad=1)
    if n == 'shield':
        for a in ends: frame(a, B='cut', th=1.5)
        for a in (24, 46, 62, 122, 140, 160, 178, 200): frame(a + g.uniform(-1, 1), h=8.4 + g.uniform(-.3, .2) if W.floor(a) > -6 else 9.6)
        dam(D, T['cut'], W, c, -20, 15.5, 11.5, (5.2, -20, 6.4), g)
        for sg in (-1, 1): D.beam(T['cut'], W.at(c, sg * 5.9, -19.6), W.at(c, sg * 5.9, 7.2), 3.3, 1.5, t=D.tint(.95, .05, STONE), c=.2, seg=6)
        D.beam(T['cut'], W.at(c, -7.4, 7.3), W.at(c, 7.4, 7.3), 3.4, 2.1, t=D.tint(.98, .05, STONE), c=.25, seg=4)
        def shield(p, no, r, kite):
            no = no / np.linalg.norm(no); t = D.tint(1., .2); D.lathe(T['bronze' if not kite else 'wood'], p, [(r * .2, -.05), (r, -.05), (r * 1.02, .12), (r * .9, .16), (r * .55, .34), (r * .22, .42)], 14, t, axis=no); D.lathe(T['bronze'], p + no * .36, [(r * .3, 0), (r * .24, .2), (.02, .36)], 10, t * 1.1, axis=no); D.lathe(T['iron'], p + no * .05, [(r * 1.0, 0), (r * 1.09, .08), (r * 1.0, .16)], 14, (1, 1, 1), axis=no)
        for i, (a, sg, z) in enumerate([(a, sg, z + g.uniform(-.5, .5)) for a in (80, 84.5, 97.5, 102) for sg in (-1, 1) for z in (.6, 6.2)] + [(112, 1, 0), (70, -1, 0), (66, 1, 1), (116, -1, 0), (130, 1, 0), (148, -1, 0)]):
            h, no = W.wall(a, sg, z)
            if h is not None: no = no * [1, 1, .3]; no /= np.linalg.norm(no); no = no if no @ (W.at(a, 0, z) - h) > 0 else -no; shield(h + no * .22, no, g.uniform(1.25, 1.75), i % 3 == 1)
        for sg in (-1, 1): d = W.way(c); shield(W.at(c, 0, 11.2) + d * sg * 1.7, d * sg, 2.3, False)
        for a, lat in ((76, 2.), (73, -2.5), (110, 1.5), (113, -2), (126, 2.4), (58, -2.)):                 # fallen ones on the floor, and spears
            p = W.ground(W.at(a, lat, W.floor(a) + 3)); shield(p + V(0, 0, .25), V(*g.normal(0, .25, 2), 1.), 1.4, a % 2 == 0); D.beam(T['wood'], p + V(-2.5, -1, .3), p + V(3.5, 1.6, .6 + g.uniform(0, 1.6)), .2, .2, t=D.tint(.7), seg=1)
        for a, lat, z, e in ((98, 0, 3, .6), (122, 1, 0, .4)): glow.append((W.at(a, lat, z).tolist(), e, [126, 200, 130]))
        lamp(70, 1, .8)
        for i, (a, sg) in enumerate(((100, 1), (104, -1), (112, -1), (120, 1), (128, -1))):                  # green stones on the Emerald side: the light that is seen through the gate
            h, no = W.wall(a, sg, g.uniform(-3, 3)); [crystal(T['gem'], h - W.side(a) * sg * -.4 + V(*g.normal(0, .5, 3)), -W.side(a) * sg + V(*g.normal(0, .5, 3)) + [0, 0, .4], g.uniform(1.4, 2.8), g.uniform(.25, .45), g) for _ in range(4)] if h is not None else 0
    elif n == 'cistern':
        for a in ends: frame(a, 4.9, 8.8, 'cut', 1.5)
        for a in (28, 44, 60, 76, 90, 138, 152, 166, 182, 206): frame(a, 4.9 if a < 80 or a > 145 else 5.2, (9. if W.floor(a) > -3 else 17.5 if 84 < a < 145 else 16), 'cut', 1.35)
        for a in (102, 110, 118, 126): [D.beam(T['cut'], W.at(a, 8.6 * sg, -12.6), W.at(a, 8.6 * sg, 13.5), 2.1, 2.1, t=D.tint(.86, .1, STONE), c=.25, seg=8) for sg in (-1, 1)]; D.beam(T['cut'], W.at(a, -9.5, 11.2), W.at(a, 9.5, 11.2), 2., 2.2, t=D.tint(.9, .1, STONE), c=.25, seg=6)
        k = 0
        for a in (106, 114, 122):
            for sg in (-1, 1): k += 1; s_ = W.side(a) * -sg; king(D, T['statue'], W.ground(W.at(a, 6.1 * sg, -8)) - V(0, 0, .2), math.atan2(s_[1], s_[0]) + g.uniform(-.06, .06), 17.2 if k != 4 else 15.5, k, k == 4)
        d = W.way(c); [king(D, T['statue'], W.ground(W.at(a, lat, -8)) - V(0, 0, .2), math.atan2(s_[1], s_[0]), 11.2, 20 + i) for i, (a, lat, s_) in enumerate(((66, 0, 0), (158, 0, 0))) for s_ in [W.way(a) * (-1 if i == 0 else 1)] for lat in (3.6,)]
        f = W.ground(W.at(118, 1.2, -8)); D.lathe(T['statue'], f + V(0, 0, .5), [(.05, -.8), (.75, -.5), (.85, .2), (.7, .9), (.02, 1.3)], 9, (.85, .88, .86), axis=(1, .3, .25))      # the head that is missing
        for s in np.arange(27, 46, 1.9):
            for a in (s, W.end - s - 2): z = max(W.floor(a), W.floor(a + 1.9)) - .45; D.beam(T['cut'], W.at(a + .95, -4.6, z), W.at(a + .95, 4.6, z), 2.4, 1., t=D.tint(.85, .12, STONE), c=.16, seg=2)
        for a, sg in ((96, 1), (132, -1), (114, 1)): lamp(a, sg, .0)
        for a in (100, 128): glow.append((W.at(a, 0, 7).tolist(), .6, [255, 176, 112]))
        for a in (104, 124):                                                          # two lamps on chains over the water
            p = W.at(a, 0, 5.2); top = W.ray(p, (0, 0, 1))[0]; D.beam(T['iron'], p + V(0, 0, 1.3), top + V(0, 0, .5), .12, .12, (1, 0, 0), (1, 1, 1), seg=1); lamps.append(dict(p=[float(q) for q in p], e=.8)); D.lathe(T['iron'], p + V(0, 0, .62), [(.5, 0), (.42, .12), (.08, .45), (.05, .7)], 8); D.lathe(T['iron'], p - V(0, 0, .75), [(.0, 0), (.5, .0), (.5, .14), (.4, .16)], 8); cage(D, T['iron'], p)
    elif n == 'root':
        for i in range(20):                                                          # roots come through the roof, hang into the water and go on through the wall
            a = g.uniform(30, 190) if i > 11 else g.uniform(97, 122); sg = -1 if i % 2 else 1; w = 10 if 97 < a < 122 else 6; top = float(at_(W.K['roof'])(a)); f = W.floor(a); r = g.uniform(.35, .8) * (1.7 if i < 5 else 1)
            lat0, lat1 = w * sg * g.uniform(.55, .95), w * sg * g.uniform(.75, 1.15); q = [W.at(a + t * g.uniform(-5, 5), lat0 + (lat1 - lat0) * t + 1.1 * math.sin(t * 7 + i), top + 1.5 + (f - 2 - top) * t) for t in np.linspace(0, 1, 11)]; D.tubep(T['root'], q, np.linspace(r * 1.3, r * .55, 11), D.tint(.9, .15, (.92, .82, .76)), 7)
        for a in ends + (16, 34, 52, 76, 150, 172, 196, W.end - 16):                      # roots hold these tunnels up instead of timber
            z = W.floor(a); r = g.uniform(.5, .8); q = [W.at(a + .8 * math.sin(t * 9 + a), -5.3 * math.cos(t * math.pi) * (1 + .1 * math.sin(a + t * 5)), z - .8 + 10. * math.sin(t * math.pi) ** .62) for t in np.linspace(0, 1, 15)]; D.tubep(T['root'], q, r * (1.25 - .5 * np.sin(np.linspace(0, math.pi, 15))), D.tint(.9, .12, (.92, .82, .76)), 7)
        for a, r in ((99, 1.5), (112, 1.15), (120, 1.7)):                                # the arches one swims under
            q = [W.at(a + 2.5 * math.sin(t * 3), 11.5 * math.cos(t * math.pi) * -1, -5 + (14 if a != 112 else 11) * math.sin(t * math.pi)) for t in np.linspace(0, 1, 17)]; D.tubep(T['root'], q, r * (1 + .25 * np.cos(np.linspace(0, 6.28, 17))), (.92, .8, .72), 9)
        for i in range(26): a = g.uniform(97, 123); lat = g.uniform(-8, 8); p = W.ray(W.at(a, lat, 2), (0, 0, 1))[0]; l = g.uniform(3, 9); p is not None and D.tubep(T['root'], [p + V(.25 * math.sin(j * 1.3 + i), .25 * math.cos(j + i), .6 - l * j / 6) for j in range(7)], np.linspace(.16, .04, 7), (.8, .72, .62), 4)
        for a, lat, h, r in ((92, 3.4, 4.6, 2.3), (89, 3., 2.6, 1.3), (128, -3.4, 5.4, 2.7), (133, 3.4, 3.2, 1.6), (62, -3.4, 3.4, 1.7), (166, 3.2, 3.6, 1.8)): p = W.ground(W.at(a, lat, W.floor(a) + 3)); mush.append(shroom(T['mush'], p[0], p[1], h, r, p[2], g)); glow.append(((np.array(mush[-1]['p']) + [0, 0, -.5]).tolist(), .5 * r / 2, [110, 196, 190]))
        for a, sg in ((100, 1), (107, -1), (116, 1), (124, -1), (140, 1), (150, -1)):
            h, no = W.wall(a, sg, g.uniform(-2, 3)); [crystal(T['gem'], h + W.side(a) * sg * .4 + V(*g.normal(0, .5, 3)), -W.side(a) * sg + V(*g.normal(0, .5, 3)) + [0, 0, .4], g.uniform(1.4, 2.8), g.uniform(.22, .42), g) for _ in range(4)] if h is not None else 0
        glow += [(W.at(123, 0, 2).tolist(), .65, [110, 150, 236]), (W.at(104, 0, 6).tolist(), .5, [140, 130, 214])]
        for sg in (-1, 1): D.beam(T['wood'], W.at(122.6, 3.6 * sg, -18.5), W.at(122.6, 3.6 * sg, wl + 3.4), .9, .9, t=D.tint(.75, .1, WET))
        D.beam(T['wood'], W.at(122.9, -4.4, wl + .1), W.at(122.9, 4.4, wl + .1), .8, .8, t=D.tint(.8, .1, WET))
    elif n == 'needle':
        for a in (ends[0], 12, 24, W.end - 24, W.end - 12, ends[1]): frame(a)
        for i in range(44):
            a = [g.uniform(99, 128), g.uniform(30, 96), g.uniform(130, 196)][i % 3]; big = 99 < a < 128; lat = g.uniform(3.2, 8.5 if big else 4.6) * g.choice((-1, 1)); up = i % 4 != 0
            if 50 < a < 75 and up: continue
            needle(a, lat, up, g.uniform(3, 11 if big else 5.5) * (1 if up else .62), g.uniform(.5, 1.15))
        for a, lat in ((108, 0), (118, -5)): top = W.ray(W.at(a, lat, 2), (0, 0, 1))[0]; f = W.ground(W.at(a, lat, 2)); D.lathe(T['cut'], f, [(2.1, -1), (1.3, 2), (.7, .45 * (top[2] - f[2])), (.95, .7 * (top[2] - f[2])), (1.9, top[2] - f[2] + 1)], 11, D.tint(.84, .08, (.93, .97, .95)), rad=1) if a != 108 else None
        for a, lat, h, r in ((105, 5, 8.5, 4.2), (110, -5.5, 6.2, 3.1), (120, 4.6, 7.2, 3.6), (113, 6.6, 3.6, 1.8), (107, -2.9, 2.4, 1.2), (123, -3.5, 3., 1.5), (116, 2.6, 2., 1.)): p = W.ground(W.at(a, lat, 2)); mush.append(shroom(T['mush'], p[0], p[1], h, r, p[2], g, 24)); r > 1.4 and glow.append(((np.array(mush[-1]['p']) + [0, 0, -.6]).tolist(), .35 + r * .17, [92, 214, 170]))
        dam(D, T['cut'], W, 146, -9.4, 10, 7.5, (2.6, -5.2, 4.4), g); D.beam(T['wood'], W.at(146, -3.2, 4.7), W.at(146, 3.2, 4.7), 2.8, .8, t=D.tint(.8, .1, WET), seg=2); [D.beam(T['wood'], W.at(147.5, 3. * sg, -5.4), W.at(147.5, 3. * sg, 8.5), .7, .7, t=D.tint(.8, .1, WET)) for sg in (-1, 1)]; D.beam(T['wood'], W.at(147.5, -3.4, 7.6), W.at(147.5, 3.4, 7.6), .8, .8, t=D.tint(.8, .1, WET)); D.beam(T['cut'], W.at(146, -6.5, -9.4), W.at(146, 6.5, -9.4), 2.8, 1.2, t=D.tint(.86, .1, STONE), seg=3)
        for a, lat in ((150.5, 0), ): D.beam(T['wood'], W.at(a - 2., -3.4, wl + .4), W.at(a - 2., 3.4, wl + .4), 2.6, .4, t=D.tint(.8, .1, WET), seg=2); lamp(154, 1, 1.); lamp(139, -1, .9); glow.append((W.at(114, 1, 9).tolist(), .45, [92, 214, 170]))
    else:
        for a in (ends[0], 14, 28, 42, W.end - 28, W.end - 14, ends[1]): frame(a)
        for sg in (-1, 1): D.beam(T['wood'], W.at(60, 2.8 * sg, -1), W.at(60, 2.6 * sg, 10.5), .95, .95, t=D.tint(.75, .1, WET)); D.beam(T['wood'], W.at(60, 2.6 * sg, 9.6), W.at(70.5, 2.6 * sg, 9.6), .7, .9, t=D.tint(.75, .1, WET)); D.beam(T['wood'], W.at(60.4, 2.7 * sg, 3.), W.at(67, 2.6 * sg, 9.2), .55, .55, t=D.tint(.75, .1, WET))
        D.beam(T['wood'], W.at(69.6, -3.4, 9.7), W.at(69.6, 3.4, 9.7), 1., 1., t=D.tint(.8, .1, WET)); D.lathe(T['wood'], W.at(57.4, -2., 3.2), [(.02, 0), (.9, 0), (.9, 4), (.02, 4)], 10, (.8, .74, .66), axis=W.side(57)); [D.beam(T['wood'], W.at(57.4, 2.3 * sg, -.6), W.at(57.4, 2.3 * sg, 4.4), .7, .7, t=D.tint(.75, .1, WET)) for sg in (-1, 1)]
        for q in np.arange(-1.1, 1.2, .74): D.beam(T['wood'], W.at(59, LADDER + q, -.2), W.at(69.3, LADDER + q, -.2), .7, .36, t=D.tint(.85, .14, WET), seg=4)      # planks out to the rope ladder
        for a in (64.5, 68.6): D.beam(T['wood'], W.at(a, LADDER - 1.5, -.6), W.wall(a, 1, -.6)[0] + W.side(a), .5, .5, t=D.tint(.75, .1, WET), seg=2)
        D.tubep(T['rope'], [W.at(57.6, 0, 4.1), W.at(63, 0, 7.6), W.at(69.6, 0, 10.3)], .11, (.42, .36, .26), 5); lamp(54, -1, .6); lamp(76, -1, 1.1, -19); lamp(82, 1, .8, -24)      # somebody kept two lamps burning down the well: one sees where the jump ends
        for i in range(11):                                                           # the first violet stones, more and more of them on the way up
            a = 86 + i * 12.; sg = -1 if i % 2 else 1; h, no = W.wall(a, sg, W.floor(a) + g.uniform(3, 7.5))
            if h is None: continue
            for j in range(3 + i // 2): l = g.uniform(1.3, 2.7) * (1 + i * .1); crystal(T['glow' if j % 3 == 0 else 'gem'], h + W.side(a) * sg * .5 + V(*g.normal(0, .6, 3)), -W.side(a) * sg * g.uniform(.5, 1.1) + V(*g.normal(0, .5, 3)) + [0, 0, .5], l, l * g.uniform(.14, .2), g)
            glow.append(((h - W.side(a) * sg * 2.2).tolist(), (.22 + .03 * i), [176, 112, 236]))
        needle_ = [needle(g.uniform(62, 78), g.uniform(5, 8) * g.choice((-1, 1)), True, g.uniform(3, 8), g.uniform(.5, 1.)) for _ in range(9)]
    return {k: b.arr() for k, b in T.items() if b.P}, lamps, glow, mush


def turn(a, side):                              # turning about the axis that points to the left of the way
    from scipy.spatial.transform import Rotation; return Rotation.from_rotvec(np.array(side) * a).as_matrix()


def moves(n):
    """what people move there: (pieces, poses). Every piece is modelled where it stands shut, about its own origin"""
    sys.path.insert(0, f'{WORK}/coal'); import delve as D; from bends import fine as _
    W = Lay(n); c = MID[n]; g = np.random.default_rng(5); B = {k: D.Bag() for k in ('wood', 'iron', 'rope', 'bronze')}; o = W.at(c, 0, 0); I3 = np.eye(3); up = lambda h, T, o: [(T * u, o + [0, 0, h * u], I3) for u in (0, .25, .5, .75, 1.)]
    if n == 'shield':
        for x in np.arange(-4.5, 4.6, 1.5): D.beam(B['bronze'], W.at(c, x, -11.3 + (1.2 if abs(x) < 1 else 0)) - o, W.at(c, x, 6.2) - o, .55, .55, W.way(c), D.tint(.95, .1), seg=5)
        for z in (-9., -5.6, -2.2, 1.2, 4.6): D.beam(B['bronze'], W.at(c, -5.1, z) - o, W.at(c, 5.1, z) - o, .45, .85, t=D.tint(.9, .1), seg=5)
        D.lathe(B['bronze'], W.at(c, 0, .6) - o - W.way(c) * .2, [(.1, .1), (2.3, .1), (2.35, .35), (1.3, .65), (.5, .9), (.02, 1.)], 16, (1, 1, 1), axis=W.way(c)); out = dict(gate=up(14.6, 4., o))
    elif n == 'cistern':
        s = W.side(W.end - 20); o, o2 = [W.at(a, 4.4, W.floor(a) + 3.6) for a in (W.end - 20, 20)]; D.lathe(B['iron'], V(0, 0, 0), [(.3, -1.5), (.3, .4), (.5, .45), (.02, .7)], 8, axis=-s)      # one wheel at each end, on one shaft
        ring = [(W.way(W.end - 20) * math.cos(a) + V(0, 0, 1) * math.sin(a)) * 1.7 for a in np.linspace(0, 2 * math.pi, 15)]; D.tubep(B['iron'], ring, .2, (1, 1, 1), 6); [D.beam(B['iron'], V(0, 0, 0), ring[i], .24, .24, t=(1, 1, 1), seg=1) for i in (0, 3, 6, 9, 12)]; out = {k: [(0, q, I3)] + [(3. * u, q, turn(-7. * u, s)) for u in np.linspace(.1, 1, 10)] for k, q in (('wheel', o), ('wheel2', o2))}
    elif n == 'root':
        d, s = W.way(c), W.side(c)                                                # the raft lies along -d from its hinge; shut it stands on end against the far post
        for i, x in enumerate(np.arange(-2.5, 2.6, 1.)): D.beam(B['wood'], s * x - d * g.uniform(.2, .6), s * x - d * g.uniform(21, 22.2), .95, .9, t=D.tint(.85, .16, WET), seg=5, c=.25)
        for x in (1.6, 8, 14.5, 20.6): D.beam(B['wood'], -s * 3. - d * x + V(0, 0, .55), s * 3. - d * x + V(0, 0, .55), .6, .35, t=D.tint(.7, .1, WET), seg=2); [D.tubep(B['rope'], [s * q - d * (x - .5) + V(0, 0, .2), s * q - d * x + V(0, 0, .85), s * q - d * (x + .5) + V(0, 0, .2)], .1, (.5, .42, .3), 5) for q in (-2, 0, 2)]
        o = W.at(122.2, 0, W.level - .05); R = lambda a: turn(a, s); out = dict(raft=[(t, o, R(a)) for t, a in ((0, 1.44), (.5, 1.38), (1., 1.15), (1.4, .8), (1.8, .32), (2.05, -.05), (2.3, .05), (2.6, 0.))])
    elif n == 'needle':
        o = W.at(147.1, 0, 0); [D.beam(B['wood'], W.at(147.1, -2.9, z) - o, W.at(147.1, 2.9, z) - o, .5, 1.22, t=D.tint(.8, .14, WET), seg=2) for z in np.arange(-4.9, 4.9, 1.24)]; [D.beam(B['iron'], W.at(146.75, x, -5.4) - o, W.at(146.75, x, 5.) - o, .16, .5, W.side(146), (1, 1, 1), seg=3) for x in (-1.9, 1.9)]; D.beam(B['rope'], W.at(147.1, 0, 4.8) - o, W.at(147.1, 0, 8.2) - o, .2, .2, (1, 0, 0), (.45, .38, .28), seg=2); out = dict(board=up(7.6, 3., o))
    else:
        a = 70.6; o = W.at(a, LADDER, 9.4); n_ = 38.5
        for sg in (-1, 1): D.tubep(B['rope'], [W.at(a, .95 * sg + .05 * math.sin(z), 0) - W.at(a, 0, 0) - V(0, 0, z) for z in np.linspace(0, n_, 14)], .13, (.5, .42, .3), 5)
        for z in np.arange(1.2, n_, 1.5): D.beam(B['wood'], W.at(a, -1.15, 0) - W.at(a, 0, 0) - V(0, 0, z), W.at(a, 1.15, 0) - W.at(a, 0, 0) - V(0, 0, z), .3, .24, t=D.tint(.85, .15, WET), seg=1)
        out = dict(ladder=[(0, o + [0, 0, 44.], I3), (.35, o + [0, 0, 41.], I3), (.9, o + [0, 0, 28.], I3), (1.4, o + [0, 0, 9.], I3), (1.65, o, I3), (1.8, o + [0, 0, .5], I3), (2., o, I3)])
    return {k: {m: b.arr() for m, b in B.items() if b.P} for k in out}, out


if __name__ == '__main__':
    import bpy
    for n in sys.argv[1:] or PLANS:
        v, f = hall(n, 20 + list(PLANS).index(n)); d = f'{WORK}/way_{n}'; os.makedirs(d + '/out', exist_ok=True); np.savez(d + '/out/rock.npz', v=v, f=f); L = line(n); e = L[-1] - L[-4]
        print(n, len(f), 'triangles; end', L[-1].round(1), 'heading', e.round(2)); k = sight(v, f, L); print('   TOO FAR' if k > 45 and n != 'hoist' else '   fine')
        st, lamps, glow, mush = furnish(n); np.savez(d + '/out/static.npz', **{f'{k}|{i}': a for k, q in st.items() for i, a in enumerate(q)})
        q = body(n); json.dump(dict(dyn={}, lamps=lamps, glow=glow, mush=mush, path=q), open(d + '/out/scene.json', 'w')); print('   ', {k: len(a[0]) // 3 for k, a in st.items()})
