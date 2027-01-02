"""The Platinum Cave, "The Scales": great stones that stand on needles and tip under weight, as pieces for Roblox.   python3 scales.py <land heights .npz> <out folder>

Here: studs from the mine's own zero, x = into the mountain, y north, z up; the zero stands in the world at (1448, 349.4, -6280), half a turn round.
outer(): the drawing's frame of the mouth (x out of the cliff). plan(): the hall, its middle at (88, 0), the way in at 208 degrees; the route is drawn with the way in at 180.
Writes PlatinumCave.glb, platinum.json and solid.npz (walk_scales.py walks it). Look: project folder mines/cave-looks-2jan/platinum-1 to -3, approved 2 January 2027.
"""
import sys, json, os, math, numpy as np
from scipy.ndimage import binary_dilation, distance_transform_edt
from scipy.interpolate import RegularGridInterpolator as RG
from scipy.spatial import ConvexHull
from game import Out, decimate, split, vnorm, occlusion, noise, up
from mathutils.bvhtree import BVHTree
from mathutils import Vector as Q
sys.path.insert(0, '/mnt/project-files/mines/cave-looks-2jan/src'); from look import volume
land, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True); g = np.random.default_rng(21); O = Out(); V = lambda *a: np.array(a, float); FA = float(os.environ.get('FAST', 1))
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)); unit = lambda a: a / np.linalg.norm(a)
outer = lambda p: (lambda p: np.stack([.2 - .5 * p[..., 0] - .866 * p[..., 1], 1.3 + .866 * p[..., 0] - .5 * p[..., 1], p[..., 2]], -1))(np.asarray(p, float))
inner = lambda e, n: (-.5 * (e - .2) + .866 * (n - 1.3), -.866 * (e - .2) - .5 * (n - 1.3))                            # back into the mouth's frame
ROT = math.radians(28); CR, SR = math.cos(ROT), math.sin(ROT); MID = V(88, 0, 0); plan = lambda p: (lambda p: np.stack([88 + CR * p[..., 0] - SR * p[..., 1], SR * p[..., 0] + CR * p[..., 1], p[..., 2]], -1))(np.asarray(p, float))
pol = lambda r, a, z: plan(V(r * math.cos(math.radians(a)), r * math.sin(math.radians(a)), z)); TAU = 2 * math.pi
LOW, WATER, TOP, R0 = -61., -50., 104., 39.
# ---------- the route: shelves on the wall (from, to in degrees, inner edge, height) and stones (one end, other end, half width, thickness)
SHELF = dict(door=(158, 208, 29.3, 0.), low=(38, 82, 29.9, 2.), mid=(124, 161, 26.6, 10.1), top=(274, 310, 24.8, 19.2), sill=(252, 274, 24.8, 15.3))
STONES = dict(one=((-26.3, 8.2, 0.), (6.3, 4.2, -5.9), 5., 3.1), two=((11.6, .2, -6.), (20.4, 19.6, 2.), 4.6, 2.8), three=((7., 26.6, 2.), (-17.4, 17.6, 10.1), 4.4, 2.6), four=((-22., 9.6, 10.1), (9., -21.2, 19.2), 4.8, 3.2))
LAST = ((-3.6, -24.4, 19.2), (-24.2, -7.4, .7), 2.7, 2.3)                                                          # hangs over the edge of the highest shelf; laden it tips down to the way in
SP0, SP1, SPR = 207., 470., 31.                                                                                    # the climb out of the water: a ledge round the wall, from SP1 (under water) up to SP0
def spiral(a): u = np.clip((a - SP0) / (SP1 - SP0), 0, 1); return -.2 - 57. * u                                    # height of the ledge at plan angle a
MAIN = np.array([(*outer(V(x, 1.5, 0))[:2],) for x in np.arange(16, -34, -3.)] + [(19.5, -34.5), (24.5, -35.6), (29.5, -33.6), (35, -29.6), (41, -25.6), (47, -22), (53, -18.6), (57.5, -16.2)])
for _ in range(2): MAIN[17:-1] = (MAIN[16:-2] + 2 * MAIN[17:-1] + MAIN[18:]) / 4
def near(P):
    a, b = MAIN[:-1], MAIN[1:]; d = b - a; ln = np.linalg.norm(d, axis=1); at = np.r_[0, np.cumsum(ln)]; best = np.full(len(P), 1e9); s = np.zeros(len(P))
    for i in range(len(a)): t = np.clip(((P[:, :2] - a[i]) @ d[i]) / ln[i] ** 2, 0, 1); q = np.linalg.norm(P[:, :2] - a[i] - t[:, None] * d[i], axis=1); m = q < best; best[m] = q[m]; s[m] = (at[i] + t * ln[i])[m]
    return best, s
LM = np.linalg.norm(np.diff(MAIN, axis=0), axis=1).sum()
def tube(P): # minus = air of the way in
    d, s = near(P); k = ss(44, 56, s); z = P[:, 2]; w = 7.2 + .5 * np.sin(s * .4) + .8 * k; h = 17 - 2. * k + np.sin(s * .5); a = (np.sqrt((d / w) ** 2 + (np.maximum(z - 2, 0) / h) ** 2) - 1) * 7; a = np.maximum(a, .012 * d ** 2 - z); return np.where(s < 50, np.maximum(a, 50 - s), a)
ang = lambda x, y: np.degrees(np.arctan2(y, x))
VN = ((273, 33, .34, 24, 5.2), (232, 16, .42, 18, 3.2), (95, -10, .5, 22, 3.4), (58, 17, -.45, 20, 3.), (150, 24, -.5, 20, 3.2), (330, -28, .3, 26, 3.4), (20, 50, -.3, 26, 3.), (118, -38, .25, 16, 2.6)) # seams: angle, height, climb, half length, half width
def hvein(x, y, z):
    th = np.arctan2(y, x); o = 0 * x
    for a0, z0, sl, l, w in VN: s_ = (np.mod(th - math.radians(a0) + math.pi, TAU) - math.pi) * R0; zc = z0 + sl * s_ + 2.2 * np.sin(s_ * .17 + z0) + np.sin(s_ * .43); ww = w * (.65 + .35 * np.sin(s_ * .23 + z0 * 2)) * np.sqrt(np.clip(1 - (s_ / l) ** 2, 0, 1)) + .01; o = np.maximum(o, ss(1.25, .55, np.abs(z - zc) / ww) * (np.abs(s_) < l))
    return o
def walk(x, y): # the heights one walks on at a plan place: list of (height, how far inside that shelf)
    a = ang(x, y); r = np.hypot(x, y); o = []
    for a0, a1, r0, z in SHELF.values(): m = (a0 + a1) / 2; q = np.abs(np.mod(a - m + 180, 360) - 180); o.append((z + 0 * r, np.minimum(r - r0 - .5 * np.sin(a * .21), ((a1 - a0) / 2 - q) * math.pi / 180 * r), 9.))
    b = np.mod(a - SP0, 360) + SP0; o.append((spiral(b), np.minimum(r - SPR + .5 * np.sin(a * .17), np.minimum(b - SP0 + 2, SP1 - b) * math.pi / 180 * r), 6.)); return o
def sweep(x, y, z): # plan frame: how far from everything the stones pass through while they tip (minus = inside)
    o = np.full(np.shape(x), 9.)
    for a, b, w, t, le, back in [(*q, None, None) for q in STONES.values()] + [(*LAST, (7.5, 2, -4, -10, -16, -22, -28, -36), BACK)]:
        a, b = V(*a), V(*b); l = np.linalg.norm(b - a); ux, uy = (b - a)[:2] / np.linalg.norm((b - a)[:2])
        if back is None: c = (a + b) / 2; l0 = l1 = l / 2; m = abs(math.degrees(math.asin((b[2] - a[2]) / l))) + .6; le = np.linspace(-m, m, 7)
        else: c, l0, l1, w = a, back, l - .6, w - .5
        h, v_, k = (x - c[0]) * ux + (y - c[1]) * uy, -(x - c[0]) * uy + (y - c[1]) * ux, z - c[2]; near_ = np.abs(h) < max(l0, l1) + 9
        for q in np.radians(le): X_, Z_ = h * math.cos(q) + k * math.sin(q), -h * math.sin(q) + k * math.cos(q); o = np.where(near_, np.minimum(o, np.maximum(np.maximum(X_ - l1, -l0 - X_), np.maximum(np.abs(v_) - w * 1.2, np.maximum(Z_ - 1.2, -Z_ - t * 1.2)))), o)
    return o
BACK = 4.8; GAP = 2.2
def hall(x, y, z): # plan frame. minus = stone
    r = np.hypot(x, y); th = np.arctan2(y, x); q = (z + .15 * x) / 6.; st = 1.8 * np.sin(np.floor(q) * 2.1 + th * 1.5) + .9 * ss(0, .3, q - np.floor(q)); R = R0 + 1.6 * np.sin(th * 3 + 1) + 1.1 * np.sin(th * 7 + z * .05) + st - .0035 * np.maximum(z - 20, 0) ** 2
    R = R + 4.5 * ss(183, 188, np.mod(np.degrees(th), 360)) * ss(214, 208, np.mod(np.degrees(th), 360)) * ss(2, 8, z) * ss(30, 24, z); w = walk(x, y); free = np.zeros(np.shape(x), bool)
    for h, ins, _ in w: free = free | ((z > h - 1) & (z < h + 9) & (ins > -2))
    R = np.where(free, np.maximum(R, 38.6), R); d = np.minimum(np.minimum(R - r, z - LOW), TOP - .012 * r * r - z)
    d = d - 1.9 * hvein(x, y, z) * (r > 24) * ~free
    for h, ins, thick in w: d = np.minimum(d, np.maximum(np.maximum(-ins, z - h), h - thick * (.45 + .11 * np.maximum(ins, 0)) - z))
    return np.maximum(d, np.minimum(GAP - sweep(x, y, z), 3))
def quiet(x, y, z, d): # feet need whole ground: no breaks on what one walks on
    k = np.ones(np.shape(x))
    for h, ins, _ in walk(x, y): k = np.where((z > h - 1.6) & (z < h + 8) & (ins > -.6), np.where(z < h + 1.6, .07, .45), k)
    return 1.15 * np.where(sweep(x, y, z) < 4.5, np.minimum(k, .3), k)
CELLS = (((14, 14, 5), 1.1), ((7, 7, 2.8), .7), ((3.4, 3.4, 1.6), .35))
# hall and way in are one hollow: sampled in the plan frame, the tube turned into it
unplan = lambda P: np.stack([CR * (P[..., 0] - 88) + SR * P[..., 1], -SR * (P[..., 0] - 88) + CR * P[..., 1], P[..., 2]], -1)
def room(x, y, z):
    P = plan(np.stack([x.ravel(), y.ravel(), z.ravel()], -1)); m = (P[:, 0] < 62) & (P[:, 2] > -5) & (P[:, 2] < 24); t = np.full(len(P), 20.); t[m] = np.concatenate([tube(q) for q in np.array_split(P[m], 20)]); h = hall(x, y, z).ravel(); return np.maximum(h, -t).reshape(x.shape)
v, f = volume(room, (-84, -48, LOW - 3), (47, 47, TOP + 4), 1.3 * FA, lambda x, y, z, d: np.where(x < -42, np.where(z < 1.4, .08, .9), quiet(x, y, z, d)), cells=CELLS, seed=17, tilt=.14)
c = v[f].mean(1); n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); edge = (c[:, 0] < -83.4) | (np.abs(c[:, 1]) > 47.5) | (c[:, 2] > TOP + 3.6) | (c[:, 2] < LOW - 2.6) | (c[:, 0] > 46.6); f = f[~edge]; v = plan(v); print('hall', len(f))
v, f = decimate(v, f, min(1, 46000 / len(f))); c = v[f].mean(1); cs = near(c)[1]; f = f[~((np.hypot(c[:, 0] - 88, c[:, 1]) > 48) & (cs < 51))]
# ---------- the cliff outside: the head of a ravine, and the gap in it
LH = np.load(land); LX, LZ, LA = 1448 - LH['xs'], -(-6280 - LH['zs']) * 1., LH['H'] - 349.4                            # mine's x; its y north = world z + 6280 ... half a turn
e_, n_ = np.meshgrid(LX, LZ, indexing='xy'); hole = np.isnan(LA); ox, oy = inner(e_, n_)
fill = LA.copy(); fill[(ox > 34) & (np.abs(oy + 5) < 62) & (LA < 150)] = np.nan; ix = distance_transform_edt(np.isnan(fill), return_indices=True)[1]; k = np.isnan(fill); fill = fill[tuple(ix)]                  # the plateau, drawn on forward to the brow of the cliff
for _ in range(1500): a = np.pad(fill, 1, 'edge'); fill = np.where(k, (a[:-2, 1:-1] + a[2:, 1:-1] + a[1:-1, :-2] + a[1:-1, 2:]) / 4, fill)
def look_up(F): a = np.argsort(LZ), np.argsort(LX); G = RG((LZ[a[0]], LX[a[1]]), F[a[0]][:, a[1]], bounds_error=False, fill_value=None); return lambda x, y: (lambda p: G(np.stack([p[..., 1], p[..., 0]], -1)))(outer(np.stack([x, y, 0 * x], -1)))
brow, rim = look_up(fill), look_up(distance_transform_edt(hole) * 2.); WAY = lambda x: -2 - 15 * ss(8, 46, x) * ss(95, 60, x)
fl = lambda x: -.3 - np.maximum(np.asarray(x, float) - 15, 0) * .80 * ss(11, 17, x)
def mvein(x, y, z): yc = np.where(z < 33, 1.5 + .2 * z + (9.2 - .2 * np.maximum(z, 0)) + 1.2 + .5 * np.sin(z * .9), 1.5 + .2 * z + 2.2 * np.sin(z * .21) + 2.5); return ss(1.5, .35, np.abs(y - yc) / (1.15 + .3 * np.sin(z * .33 + 1))) * ss(-22, -14, x) * ss(92, 60, z) * ss(-1, 2, z)
def cliff(x, y, z):
    q = (z + .18 * x + .10 * y) / 5.5; lay = q - np.floor(q); step = 1.5 * np.sin(np.floor(q) * 2.3) + .7 * ss(0, .25, lay); fr = -4 + .0125 * np.maximum(np.abs(y - 2) - 8, 0) ** 2 + 1.9 * np.sin(y * .16 + z * .03) - .07 * np.minimum(z, 150) + step; d = x - fr
    fold = np.maximum(np.abs(x - (9.5 - .16 * z + .10 * (y + 15))) - (4.4 - .022 * z), np.maximum(np.abs(y + 17 - .10 * z) - (7.5 - .05 * z), z - 64 + 1.2 * np.abs(y + 17))); d = np.minimum(d, fold)
    w = 9.8 - .20 * np.maximum(z, 0) + 1.1 * np.sin(z * .4); gap = np.maximum(np.abs(y - 1.5 - .20 * z) - w, np.maximum(np.maximum(-.3 - z, x - 16), -42 - x)); return np.maximum(np.maximum(d, -gap), z - brow(x, y) + .8) - 1.1 * mvein(x, y, z)
cv, cf = volume(cliff, (-44, -84, -48), (62, 84, 226), 1.75 * FA, lambda x, y, z, d: np.where((z < .6) & (x < 18), .06, np.where((z < 8) & (x < 14) & (np.abs(y - 1.5 - .2 * z) < 13), .6, 1.5)), cells=(((15, 15, 5.5), 1.1), ((7, 7, 3), .7), ((3.6, 3.6, 1.7), .35)), seed=14, tilt=.14)
c = cv[cf].mean(1); cut = (c[:, 0] < -43) | (np.abs(c[:, 1]) > 83) | (c[:, 2] > 225) | (c[:, 2] < -47) | ((c[:, 0] < -34.5) & (tube(outer(c)) < .5)); cf = cf[~cut]; print('cliff', len(cf)); cv, cf = decimate(cv, cf, min(1, 17000 / len(cf))); c = cv[cf].mean(1); cl = cliff; cO = cv; cv = outer(cv)
# ---------- ground before the mouth, and the slope above it
H0 = look_up(np.where(hole, LA[tuple(distance_transform_edt(hole, return_distances=False, return_indices=True))], LA)); gx, gy = np.meshgrid(np.arange(-76, 100, 2.), np.arange(-90, 91, 2.), indexing='ij')
low = LA.copy(); low[(ox < 40) & (np.abs(oy) < 70)] = np.nan; ix = distance_transform_edt(np.isnan(low), return_indices=True)[1]; k = np.isnan(low); low = low[tuple(ix)]
for _ in range(900): a = np.pad(low, 1, 'edge'); low = np.where(k, (a[:-2, 1:-1] + a[2:, 1:-1] + a[1:-1, :-2] + a[1:-1, 2:]) / 4, low)
LO = look_up(low); d = np.abs(gy - WAY(gx)); base = np.where(gx < 62, np.maximum(fl(gx), -39.), -39.); hg = np.minimum(np.where(d < 9, base, 1e3), base + np.maximum(d - 7, 0) * .9 + 6 * ss(20, 44, d)); gd = rim(gx, gy); old = H0(gx, gy); gul = np.abs(gy - WAY(gx) + 13); hg = np.where((gx > 13), np.minimum(hg, base - 1.6 + np.maximum(gul - 2.4, 0) * 1.3), hg); hg = hg + .5 * np.sin(gx * .23 + 1) * np.sin(gy * .19) * ss(5, 12, d); z = np.where(gd > 0, old * ss(12, 1, gd) + hg * ss(1, 12, gd), old - .35) - .15 * (gx < 3); front = cliff(gx, gy, z) > -2.2
use = binary_dilation(gd > 0, np.ones((3, 3)), 1) & front & (gx > -9); way = ss(5.2, 3.2, d + .8 * np.sin(gx * .5)) * ss(-1, 4, gx)
def grid(X, Y, z, use): I = np.arange(X.size).reshape(X.shape); q = np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 4); q = q[use.ravel()[q].any(1)]; fs = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]; p = np.c_[X.ravel(), Y.ravel(), z.ravel()]; k = np.unique(fs); r = np.full(len(p), -1); r[k] = np.arange(len(k)); fs = r[fs]; p = p[k]; n = vnorm(p, fs)[1]; fs[n[:, 2] < 0] = fs[n[:, 2] < 0][:, ::-1]; return p, fs, k
GV, GF, gk = grid(gx, gy, z, use & (gd > -1)); hb = brow(gx, gy); hz = np.where(gd > 0, hb - .2, old - .35); HV, HF, _ = grid(gx, gy, hz, binary_dilation(gd > 0, np.ones((3, 3)), 1) & (cliff(gx, gy, hz - 1.5) < .4))
GV, HV = outer(GV), outer(HV)
tr = BVHTree.FromPolygons(np.r_[v, cv, GV].tolist(), np.r_[f, cf + len(v), GF + len(v) + len(cv)].tolist())
# ---------- pieces
S3 = lambda i: (np.asarray(i)[:, None] * 3 + np.arange(3)).ravel(); flat = lambda P: (lambda n: np.repeat(n / (np.linalg.norm(n, axis=1)[:, None] + 1e-9), 3, 0))(np.cross(P[1::3] - P[::3], P[2::3] - P[::3]))
def soft(v, f): n, fn = vnorm(v, f); a = n[f].reshape(-1, 3); b = np.repeat(fn, 3, 0); m = np.where((a * b).sum(1)[:, None] > .55, a * .5 + b * .5, b); return m / (np.linalg.norm(m, axis=1)[:, None] + 1e-9)
def part(name, P, N, mat, col=None, size=46, **k):
    c = P.reshape(-1, 3, 3).mean(1)
    for i, idx in enumerate(split(c, np.arange(len(c)), size)): q = S3(idx); O.add(f'{name}_{i+1:02d}', P[q], N[q], None if col is None else col[q], None, mat, **k)
GREY = lambda a, w=V(1, 1, 1): np.repeat(np.clip(a, 0, 1)[:, None], 3, 1) * w
def metal(P): # heavy grey-white metal, hammered by time, a dull gold thread through it, dark with iron where it goes into the rock
    w, q = noise(P, 2.6), noise(P * V(1, 1, .6), 3.4, 3); k = (.74 + .26 * noise(P, 1.3, 5))[:, None] * V(.93, .96, 1.); k = np.where((q > .67)[:, None], V(.66, .54, .30) * (.8 + .4 * w)[:, None], k); return np.clip(k * (1 - .5 * ss(.62, .8, w))[:, None], 0, 1)
def stone(name, v, f, lo, size, mat, ore=None, turf=None, **kw):
    a = (lo + (1 - lo) * np.clip(occlusion(tr, v, vnorm(v, f)[0], 14., 18) * 1.5, 0, 1)) * (.9 + .16 * noise(v, 7.)); n = vnorm(v, f)[1]; N = soft(v, f); c = v[f].mean(1); P = v[f].reshape(-1, 3); col = GREY(a[f].reshape(-1)); m = np.zeros(len(f), int)
    if turf is not None: m[turf(c, n)] = 2
    if ore is not None: m[ore(v)[f].mean(1) > .22] = 1
    for k_, nm, mt in ((0, name, mat), (1, name + '_ore', 'Ore'), (2, name + '_turf', 'Turf')):
        i = np.flatnonzero(m == k_)
        if len(i): q = S3(i); part(nm, P[q], flat(P[q]) if k_ == 1 else N[q], mt, metal(P[q]) * (.45 + .55 * col[q]) if k_ == 1 else col[q], size, solid=True, **kw)
ho = lambda p: (lambda q: hvein(*q.T) * (np.hypot(q[:, 0], q[:, 1]) > 27))(unplan(p)); fo = lambda p: mvein(*np.stack([*inner(p[:, 0], p[:, 1]), p[:, 2]], 0))
stone('Rock_hall', v, f, .42, 34, 'Rock', ho); stone('Rock_cliff', cv, cf, .5, 52, 'Cliff', fo, lambda c, n: (n[:, 2] > .86) & (c[:, 2] > 3))
P = HV[HF].reshape(-1, 3); part('Ground_brow', P, vnorm(HV, HF)[0][HF].reshape(-1, 3), 'Turf', GREY(np.full(len(P), .95)), 100, solid=True)
n, fn = vnorm(GV, GF); P = GV[GF].reshape(-1, 3); N = n[GF].reshape(-1, 3); wy = way.ravel()[gk][GF].mean(1) > .5; steep = fn[:, 2] < .62
for nm, m, mt in (('Ground_turf', ~wy & ~steep, 'Turf'), ('Ground_earth', wy, 'Earth'), ('Ground_rock', steep & ~wy, 'Cliff')): i = np.flatnonzero(m); len(i) and part(nm, P[S3(i)], N[S3(i)], mt, GREY(np.full(len(i) * 3, .95)), 100, solid=False)
bed = [decimate(GV, GF, min(1, 560 / len(GF)))]; xs_ = np.arange(4, 63, 3.); bed.append((outer(np.array([(x, WAY(x) + o, float(fl(x)) + .12) for x in xs_ for o in (-4.6, 4.6)])), np.array([t for i in range(len(xs_) - 1) for t in ((2 * i, 2 * i + 2, 2 * i + 1), (2 * i + 1, 2 * i + 2, 2 * i + 3))])))
# steps of fallen slabs up to the mouth
def turn(n): n = unit(n); a = unit(np.cross(n, g.normal(size=3))); return np.stack([a, np.cross(n, a), n])
RP = []
def slabs(c, r, sq):
    p = g.normal(size=(16, 3)); p = p / np.linalg.norm(p, axis=1)[:, None] * r * V(*sq) @ turn(V(*g.normal(0, .06, 2), 1)) + V(*c); o = []
    for a, b, c_ in ConvexHull(p).simplices: q = np.cross(p[b] - p[a], p[c_] - p[a]) @ (p[a] - p.mean(0)); o += [p[a], p[c_], p[b]] if q < 0 else [p[a], p[b], p[c_]]
    return o
def tread(x_): # a flat slab, broken round its edge
    a = np.arange(11) * TAU / 11 + g.uniform(-.2, .2, 11); q = np.stack([2.3 * np.cos(a), 4.9 * np.sin(a)], -1) * g.uniform(.86, 1.1, (11, 1)) + (x_, WAY(x_) + g.normal(0, .35)); z_ = float(fl(x_)) + .1; p = np.r_[np.c_[q, np.full(11, z_)], np.c_[q * 1. + (-.3, 0), np.full(11, z_ - 2.2)]]; o = []
    for a, b, c_ in ConvexHull(p).simplices: n = np.cross(p[b] - p[a], p[c_] - p[a]) @ (p[a] - p.mean(0)); o += [p[a], p[c_], p[b]] if n < 0 else [p[a], p[b], p[c_]]
    return o
STEP = []
for i, x_ in enumerate(np.arange(15.5, 62, 1.75)): STEP += tread(x_)
from scipy.interpolate import griddata
GH = lambda x, y: float(RG((gx[:, 0], gy[0]), z, bounds_error=False, fill_value=-50)((x, y)))
for i in range(90):
    x_, y_ = g.uniform(10, 80), g.normal(-8, 24)
    if abs(y_ - WAY(x_)) < 7.5 or cliff(V(x_), V(y_), V(GH(x_, y_)))[0] < .5: continue
    r = .5 * (8 if i % 11 == 0 else 3) ** g.random(); RP += slabs((x_, y_, GH(x_, y_) + r * .1), r, (1.25, 1, .6))
for nm, L in (('Rock_step', STEP), ('Rock_loose', RP)): P = outer(np.array(L)); part(nm, P, flat(P), 'Cliff', GREY(np.full(len(P), .92)), 40, solid=True)
# ---------- the scales: each lies here flat, its long side along its own x, its turning point in 0 0 0 (the top of its needle); the game tips it
SL = dict(least=60, cells=(((13, 13, 3.2), .9), ((6, 6, 1.8), .55), ((3., 3., 1.), .28)), tilt=.12); MOVE = {}; poses = {}
def cube(p, s, R): c = np.array([[a, b, d] for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)]) * s * .5 * (1 + g.normal(0, .03, (8, 3))) @ R + p; q = c[[[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]]; return q[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3)
def nugget(p, nn, s, n_): # cubes grown into each other
    o = []
    for k in range(n_): q = s * (1. if k == 0 else g.uniform(.3, .7)); R = turn(nn + g.normal(0, .4, 3)); o.append(cube(p + (V(0, 0, 0) if k == 0 else np.append(g.normal(0, .55, 2), g.uniform(-.1, .4)) * s) @ R, V(q, q, q * g.uniform(.8, 1.2)), R))
    P = np.concatenate(o); m = P.reshape(-1, 36, 3).mean(1); m = np.repeat(m, 36, 0); N = flat(P); bad = ((P - m) * N).sum(1).reshape(-1, 3).sum(1) < 0; t = P.reshape(-1, 3, 3); t[bad] = t[bad][:, ::-1]; return t.reshape(-1, 3)
def slab(name, l0, l1, w, t, seed, heap, hs): # from -l0 to l1
    L = (l0 + l1) / 2; m = (l1 - l0) / 2
    def fn(x, y, z): x = x - m; e = 1 + .16 * np.sin(x * .35 + seed) + .12 * np.sin(x * .9); return np.maximum(np.maximum(np.abs(x) - L + .06 * y * np.sin(seed), np.abs(y) - w * e * (1 - .25 * (np.abs(x) / L) ** 3)), np.maximum(z, -z - t * (1.15 - .6 * (np.abs(x) / L) ** 1.5)))
    sv, sf = volume(fn, (-l0 - 3, -w - 4, -t - 4), (l1 + 3, w + 4, 3), .8, lambda x, y, z, d: np.where(z > -.6, .10, .95), seed=seed, **SL); sv, sf = decimate(sv, sf, min(1, 1500 / len(sf))); nr = vnorm(sv, sf)[1]; c = .74 + .22 * noise(sv, 5.); P = sv[sf].reshape(-1, 3); N = soft(sv, sf); MOVE[name] = P
    O.add(f'Move_{name}', P, N, GREY(c[sf].reshape(-1)) * np.where(np.repeat(nr[:, 2] > .7, 3)[:, None], V(1, .98, .94), V(.82, .84, .9)), None, 'Rock', solid=True, move=name, free=True); P = np.concatenate([nugget(V(x, y, .1), V(0, 0, 1), s, k) for x, y, s, k in heap]); O.add(f'Heap_{name}', P, flat(P), metal(P), None, 'Ore', solid=True, move=name, free=True)
def needle(x, y, z1, r, seed):
    def fn(a, b, z): u = np.clip((z - LOW) / (z1 - LOW), 0, 1); R = r * (1.35 - 1.05 * u + 1.05 * np.maximum(u - .86, 0)) + .5 * np.sin(z * .5 + seed) * ss(0, 6, z1 - z); return np.maximum(np.hypot(a + .8 * np.sin(z * .11 + seed) * ss(0, 20, z1 - z), b + .8 * np.cos(z * .09 + seed) * ss(0, 20, z1 - z)) - R, z - z1)
    nv, nf = volume(fn, (-r * 2 - 3, -r * 2 - 3, LOW - 2), (r * 2 + 3, r * 2 + 3, z1 + 2), 1., lambda x_, y_, z, d: .6 * ss(0, 5, z1 - z), seed=seed, least=8, cells=(((6, 6, 4.5), .9), ((3., 3., 2.2), .5))); nv, nf = decimate(nv, nf, min(1, 800 / len(nf))); nv = plan(nv + V(x, y, 0)); nv[:, 2] += 0; stone(f'Needle_{seed}', nv, nf, .5, 90, 'Rock')
SC = {}
for i, (nm, (a, b, w, t)) in enumerate(STONES.items()):
    a, b = V(*a), V(*b); c = (a + b) / 2; l = np.linalg.norm(b - a) / 2; yaw = math.degrees(math.atan2(*(plan(b) - plan(a))[:2][::-1])); lean = math.degrees(math.asin((b[2] - a[2]) / 2 / l)); hv = (1 if nm == 'one' else -1)     # the metal lies at the end that hangs when nobody is there
    slab(nm, l, l, w, t, 31 + i, [(hv * l * .80, w * .28, 2.6, 5), (hv * l * .66, w * .46, 1.7, 3)], None); needle(c[0], c[1], c[2] - t * .8, 2.7 + .012 * (c[2] - LOW), 31 + i); SC[nm] = dict(at=up(plan(c)), yaw=round(yaw, 3), half=round(l, 2), wide=w, rest=round(lean, 2), heavy=hv)
a, b, w, t = LAST; a, b = V(*a), V(*b); l = np.linalg.norm(b - a); yaw = math.degrees(math.atan2(*(plan(b) - plan(a))[:2][::-1])); slab('last', BACK, l, w, t, 36, [(-3.4, .7, 2.2, 5), (-3.7, -1.4, 1.6, 4)], None); tip = math.degrees(math.asin((b[2] - a[2]) / l)); SC['last'] = dict(at=up(plan(a)), yaw=round(yaw, 3), half=round(l, 2), wide=w, rest=7., tip=round(tip, 2), heavy=-1)
def pose(s, lean): # mine studs, y up: turned round the upright by its yaw, then tipped along its length
    y, b = math.radians(s['yaw']), math.radians(lean); cy, sy, cb, sb = math.cos(y), math.sin(y), math.cos(b), math.sin(b); return [*s['at'], cy * cb, -cy * sb, sy, sb, cb, 0, -sy * cb, sy * sb, cy]
for nm, s in SC.items(): poses[nm] = [[0, *[round(float(q), 5) for q in pose(s, s['rest'])]]]
def drop(u): return 7. + (SC['last']['tip'] - 7.) * u * u * (1 if u < 1 else 1)
poses['last'] = [[round(t_, 2), *[round(float(q), 5) for q in pose(SC['last'], a_)]] for t_, a_ in [(k * .2, drop(k / 14)) for k in range(15)] + [(3.05, SC['last']['tip'] + 2.2), (3.3, SC['last']['tip']), (3.5, SC['last']['tip'] + .7), (3.7, SC['last']['tip'])]]
# great blocks that stand out of the seams
B = BVHTree.FromPolygons(v.tolist(), f.tolist()); L = []
for a0, z0, sl, l, w in VN:
    for k_ in range(4 if w > 5 else 3):
        s_ = g.uniform(-.65, .65) * l; th = math.radians(a0) + s_ / R0; zc = z0 + sl * s_ + 2.2 * math.sin(s_ * .17 + z0) + math.sin(s_ * .43); dr = plan(V(math.cos(th), math.sin(th), 0)) - MID; h = B.ray_cast(Q(MID + V(0, 0, zc)), Q(dr))
        if h[0] is not None and h[3] > 33 and not any(0 < zc - q[0] < 7 and q[1] > 0 for q in walk(33 * np.cos(th), 33 * np.sin(th))): L.append(nugget(np.array(h[0]), -dr + V(0, 0, .25), g.uniform(.9, 1.4) * w * .7, 4))
P = np.concatenate(L); part('Blocks', P, flat(P), 'Ore', metal(P), 60, solid=False)
# ---------- unseen ground under the feet: shelves, ledge, way in
def strip(us, fn, rs): X = np.array([[fn(u, r) for r in rs] for u in us]); I = np.arange(len(us) * len(rs)).reshape(len(us), len(rs)); q = np.stack([I[:-1, :-1], I[1:, :-1], I[1:, 1:], I[:-1, 1:]], -1).reshape(-1, 4); fs = np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]; p = X.reshape(-1, 3); n = vnorm(p, fs)[1]; fs[n[:, 2] < 0] = fs[n[:, 2] < 0][:, ::-1]; return p, fs
def keep(p, fs): return p, fs[sweep(*unplan(p[fs]).reshape(-1, 3).T).reshape(-1, 3).min(1) > .6]
for a0, a1, r0, z_ in SHELF.values(): bed.append(keep(*strip(np.linspace(a0 + .5, a1 - .5, 14), lambda a, r: pol(r, a, z_ - .05), (r0 + .5, r0 + 3, r0 + 6, 41))))
bed.append(strip(np.linspace(SP0 - 1, SP1 - 1, 54), lambda a, r: pol(r, a, float(spiral(a)) - .05), (SPR + .2, 40)))
MI = np.array(MAIN); td = np.gradient(MI, axis=0); td /= np.linalg.norm(td, axis=1)[:, None]; k0 = 4; bed.append(strip(range(k0, len(MI)), lambda i, r: V(*(MI[i] + V(-td[i][1], td[i][0]) * r), .012 * r * r - .1 - (.2 if i < 17 else 0)), (-7, 0, 7)))
OUTER = sum(len(fs) for _, fs in bed[:2]); SOL = np.concatenate([p[fs].reshape(-1, 3) for p, fs in bed])
# ---------- air, water, ore, ways
st = 4; lo4, hi4 = np.array([0, -48, -64.]), np.array([132, 48, 108.]); gr = [np.arange(a, b, st) for a, b in zip(lo4, hi4)]; X = np.stack(np.meshgrid(*gr, indexing='ij'), -1) + st / 2; P = X.reshape(-1, 3); U = unplan(P); r = np.hypot(U[:, 0], U[:, 1]); ins = (r < 38) & (U[:, 2] > LOW - 2) & (U[:, 2] < TOP - 4 - .012 * r * r); T_ = tube(P) < 1.2; ox_ = inner(P[:, 0], P[:, 1]); cu = (ox_[0] < 2) & (ox_[0] > -36) & (np.abs(ox_[1] - 1.5 - .2 * P[:, 2]) < 10 - .2 * P[:, 2]) & (P[:, 2] > -2) & (P[:, 2] < 32)
inn = (ins | T_ | cu).reshape(X.shape[:3]); wet = ((r < 41) & (P[:, 2] < -50)).reshape(inn.shape)
def boxes(m):
    free = m.copy(); o = []
    for i, j, k_ in np.argwhere(m):
        if not free[i, j, k_]: continue
        a, b, c_ = i, j, k_
        while a + 1 < m.shape[0] and free[a + 1, j, k_]: a += 1
        while b + 1 < m.shape[1] and free[i:a + 1, b + 1, k_].all(): b += 1
        while c_ + 1 < m.shape[2] and free[i:a + 1, j:b + 1, c_ + 1].all(): c_ += 1
        free[i:a + 1, j:b + 1, k_:c_ + 1] = False; x0, y0, z0_ = gr[0][i], gr[1][j], gr[2][k_]; sx, sy, sz = (a - i + 1) * st, (b - j + 1) * st, (c_ - k_ + 1) * st; o += [int(q) for q in (x0, z0_, -(y0 + sy), sx, sz, sy)]
    return o
ore = []
def vein(what, zone, o_, dr):
    h = B.ray_cast(Q(o_), Q(unit(dr)), 16)
    if h[0] is None: print('no wall for ore', o_); return
    p = np.array(h[0]) - unit(dr) * 1.; dn = B.ray_cast(Q(np.array(h[0]) - unit(dr) * 2 + V(0, 0, 1)), Q((0, 0, -1)), 12); z_ = dn[0][2] if dn[0] is not None else o_[2] - 3; dr = unit(dr); ore.append(dict(ore=what, zone=zone, at=up(V(p[0], p[1], z_)), face=[round(float(-dr[0]), 3), round(float(dr[1]), 3)]))
def wall(what, zone, a, z_): d_ = pol(1, a, 0) - MID; vein(what, zone, pol(33, a, z_ + 3), d_)
i = 20; vein('Gold', 1, V(*MI[i], 3), V(-td[i][1], td[i][0], 0)); wall('Gold', 1, 164, 0.)
for w_, a in (('Gold', 250), ('Platinum', 296), ('Gold', 334), ('Gold', 372), ('Platinum', 404), ('Gold', 430)): wall(w_, 1 if a < 300 else 2, a, float(spiral(a)))
for w_, zn, a, z_ in (('Gold', 2, 52, 2.), ('Platinum', 2, 68, 2.), ('Gold', 2, 131, 10.1), ('Platinum', 2, 150, 10.1), ('Platinum', 3, 273, 19.2), ('Platinum', 3, 284, 19.2), ('Platinum', 3, 295, 19.2), ('Gold', 3, 303, 19.2)): wall(w_, zn, a, z_)
falls = [dict(at=up(pol(34.6, a, z_)), foot=up(pol(29.4, a, WATER)), wide=w_) for a, z_, w_ in ((322, 74, 3.4), (18, 84, 2.6))]; zt = float(brow(V(-9), V(-19))[0]); falls.append(dict(at=up(outer(V(-9, -19, min(zt, 150) - 1))), foot=up(outer(V(17, WAY(17) - 13, GH(17, WAY(17) - 13)))), wide=6., out=True))
stream = [up(outer(V(x, WAY(x) - 13, GH(x, WAY(x) - 13) + .5))) for x in np.arange(16, 45, 6.)]
J = dict(outer=OUTER, parts=O.parts, poses=poses, scales=SC, ground=[round(float(q), 2) for q in np.stack([SOL[:, 0], SOL[:, 2], -SOL[:, 1]], -1).ravel()], air=boxes(inn), water=boxes(wet), veins=ore, falls=falls, stream=stream, way=[up(V(*MI[i], 0)) for i in range(5, len(MI), 2)] + [up(pol(33, 190, 0))], climb=[up(pol(34, a, float(spiral(a)))) for a in np.arange(SP1 - 4, SP0, -7)],
    outside=[up(outer(V(x, WAY(x), float(fl(x))))) for x in np.arange(60, 3, -4.)], shelf={k: up(pol(33, (q[0] + q[1]) / 2, q[3])) for k, q in SHELF.items()}, mouth=up(V(*MI[6], 0)))
O.write(os.path.join(out, 'PlatinumCave.glb')); json.dump(J, open(os.path.join(out, 'platinum.json'), 'w')); by = {}
for q in O.parts: a = by.setdefault(q['mat'], [0, 0]); a[0] += 1; a[1] += q['tris']
print(by, 'parts', len(O.parts), 'triangles', sum(q['tris'] for q in O.parts), 'largest', max(q['tris'] for q in O.parts), 'air', len(J['air']) // 6, 'water', len(J['water']) // 6, 'ore', len(ore), 'bed', len(SOL) // 3); print({k: {q: w for q, w in s.items() if q != 'at'} for k, s in SC.items()}, falls)
np.savez(os.path.join(out, 'solid.npz'), Bed=SOL, **{n_: r_[0] for n_, r_ in O.raw.items() if next(q for q in O.parts if q['name'] == n_).get('solid')})
