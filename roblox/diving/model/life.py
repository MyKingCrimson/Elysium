"""What lives in the water: a piece of a school (eight slim fish in one mesh) and a jellyfish in four pieces that move by themselves.
DiveLife gives every piece its size, so the shapes only have to be right among themselves. Snout and fore side look to -Z; the bell's top to +Y."""
import math
import numpy as np
from kit import Mesh, _ico, join, noise, outward, quads, ribbon, tube


def one_fish(size, at, seed):
    """Deep in the shoulder, forked in the tail. Painted in its corners, so that the school's own colour shows through: dark barred back, a bright flank line, pale belly, dark eye; 92 triangles."""
    r = np.random.default_rng(seed + 3)
    z = np.array([-1.0, -.90, -.72, -.45, -.10, .25, .55, .76]); h = np.array([.02, .10, .175, .235, .225, .15, .075, .05]); w = np.array([.01, .055, .085, .10, .092, .062, .03, .014]); a = np.arange(9) / 8 * 2 * math.pi + math.pi / 2
    y0 = np.array([-.02, -.02, -.01, 0, .005, .01, .01, .01]); P = np.stack([np.cos(a)[None] * w[:, None], y0[:, None] + np.sin(a)[None] * h[:, None], np.repeat(z[:, None], 9, 1)], 2); up = np.sin(a)[None] * np.ones((8, 1))
    c = np.select([up > .5, up > -.2, up > -.8], [.46, 1.0, 1.28], 1.42); bar = np.array([.7, .8, .55, 1.05, .72, 1.05, .75, .6])[:, None]; c = np.where(up > -.2, c * bar, c)[..., None] * np.array([1., 1., 1.]); c[..., 2] *= np.where(up < -.2, 1.06, .98)
    out = [quads(P, 7, 8, None, "fish", True, c)]
    def fin(t, k=.62): out.append(Mesh(np.array(t, float), None, None, np.array([[k * 1.1] * 3, [k * .7] * 3, [k] * 3]), "fish", False))
    fin([(0, .03, .70), (0, .31, 1.16), (0, .05, .96)]); fin([(0, -.02, .70), (0, .02, .96), (0, -.28, 1.14)]); fin([(0, .22, -.42), (0, .37, -.12), (0, .20, .02)]); fin([(0, .20, .02), (0, .37, -.12), (0, .13, .38)]); fin([(0, -.16, .10), (0, -.20, .46), (0, -.07, .46)])
    for s in (-1, 1):
        fin([(s * .085, -.05, -.52), (s * .22, -.15, -.22), (s * .09, -.11, -.36)], .8); e = np.array([s * .083, .045, -.80]); out.append(Mesh(np.array([e + (0, .034, 0), e + (s * .012, -.01, -.034), e + (s * .012, -.01, .034)]), None, None, np.full((3, 3), .06), "fish", False))
    return [m.move(at, None, size) for m in out]


def fish():
    return join([m for i, (x, y, z, s) in enumerate([(0, .05, -1.3, 1.0), (.62, -.32, -.2, .86), (-.58, .34, .35, .92), (.12, -.05, 1.45, .8), (1.15, .42, -1.0, .84), (-1.2, -.38, -.75, .88), (1.05, .1, 1.0, .9), (-.95, .62, 1.7, .78)]) for m in one_fish(s, (x, y, z), i)])


def bell():
    """A bowl that glows from inside: brightest in the middle, eight soft veins running down to a clear bright edge."""
    n, k = 32, 8; u, a = np.meshgrid(np.linspace(0, 1, k + 1), np.arange(n + 1) / n * 2 * math.pi, indexing="ij"); rib = (np.array([1, .45, 0, .45])[np.arange(n + 1) % 4])[None]
    th = u * (1.66 + .10 * rib * u ** 3); r = np.sin(th) * (1 + .05 * rib * u); P = np.stack([np.cos(a) * r, np.cos(th), np.sin(a) * r], 2)
    l = .24 + .80 * np.exp(-(u / .42) ** 2) + .46 * (rib - .3) * np.clip((u - .12) / .3, 0, 1) * (1 - .35 * u) + .55 * np.clip((u - .86) / .14, 0, 1); return [quads(P, k, n, None, "glow", True, l[..., None] * np.ones(3))]


def arms(k):
    """One of three pieces: four broad frilled arms in the middle, eight threads at the rim; each piece paler and thinner than the one above."""
    out = []; y = np.linspace(.5, -.5, 5); fall = 1 - .26 * k
    for i in range(4): b = i * 1.571 + k * .3; out.append(ribbon(np.c_[np.cos(b) * .2 + .05 * np.sin(y * 9 + i), y, np.sin(b) * .2 + .05 * np.cos(y * 8 + i)], .26 * fall, "glow", np.full(3, (1.1, .75, .5)[k]), .8))
    for i in range(8): b = i * .785 + .2; q = .5 - .05 * k; out.append(ribbon(np.c_[np.cos(b) * q + .03 * np.sin(y * 7 + i * 2), y, np.sin(b) * q + .03 * np.cos(y * 6 + i)], .035, "glow", np.full(3, .6 * fall), 1.0))
    return join(out)


# The large ones, a file of their own (Beasts.glb). All pieces of an animal are modelled where they sit on it, so together they are whole at rest; HINGES says about which point each one turns
# (DiveLife turns them). Colours sit in the corners: back dark, belly pale, so it melts into the water from above and from below.

def loft(z, w, top, low, y=0, sides=14, tone=None, power=1.0):
    """A body along z: half width, height above and below its middle line at each z. tone(P, up) -> colours."""
    z, w, top, low = (np.asarray(q, float) for q in (z, w, top, low)); y = np.zeros(len(z)) + y; a = np.arange(sides + 1) / sides * 2 * math.pi; c, s = np.cos(a), np.sin(a)
    c, s = np.sign(c) * np.abs(c) ** power, np.sign(s) * np.abs(s) ** power
    P = np.stack([c[None] * w[:, None], y[:, None] + np.where(s > 0, s[None] * top[:, None], s[None] * low[:, None]), np.repeat(z[:, None], sides + 1, 1)], 2); P[:, -1] = P[:, 0]
    return outward(quads(P, len(z) - 1, sides, None, "fish", True, tone(P, np.repeat(s[None], len(z), 0))))


def two(back, belly, at=-.1, soft=.35, marks=None):
    def f(P, up):
        k = np.clip((up - at) / soft + .5, 0, 1)[..., None]; c = np.array(belly) * (1 - k) + np.array(back) * k
        return c * marks(P)[..., None] if marks else c
    return f


def plate(outline, thick, back, belly, marks=None, fine=2):
    """A flat limb: outline = rows of (front, back) points along its length; thick in the middle, sharp at the rim."""
    o = np.asarray(outline, float); a = np.arange(len(o)); a2 = np.linspace(0, len(o) - 1, (len(o) - 1) * fine + 1); o = np.stack([np.stack([np.interp(a2, a, o[:, i, j]) for j in range(3)], 1) for i in range(2)], 1)
    k = np.array([0, .12, .3, .5, .7, .88, 1]); h = np.array([0, .62, .92, 1, .88, .5, 0]); f, b = o[:, 0], o[:, 1]; n = len(o); out = []
    t = np.linspace(1, .12, n)[:, None] * thick
    for side, col in ((1, back), (-1, belly)):
        P = f[:, None] * (1 - k[None, :, None]) + b[:, None] * k[None, :, None]; P[..., 1] += side * h[None] * t * (1 if side > 0 else .6)
        c = np.array(col) * (marks(P)[..., None] if marks and side > 0 else np.ones((n, 7, 1))); m = quads(P, n - 1, 6, None, "fish", True, c * np.ones(3)); up = (m.N[:, 1] * side).sum() >= 0
        if not up: i = np.arange(len(m.P)).reshape(-1, 3)[:, ::-1].ravel(); m = Mesh(m.P[i], -m.N[i], m.U[i], m.C[i], "fish")
        out.append(m)
    return join(out)[0]


mirror = lambda m: Mesh((m.P * (-1, 1, 1)).reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3), (m.N * (-1, 1, 1)).reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3), m.U.reshape(-1, 3, 2)[:, ::-1].reshape(-1, 2), m.C.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3), m.mat)
eyes = lambda x, y, z, r: [Mesh(_ico(1) * r + (s * x, y, z), None, None, np.full(3, .05), "fish", True) for s in (1, -1)]


def cells(P, size, seed, edge=.12, dark=.45):
    """Plates or spots: dark lines where two of them meet."""
    g = np.random.default_rng(seed); q = P.reshape(-1, 3); lo, hi = q.min(0) - size, q.max(0) + size; n = np.maximum(1, ((hi - lo) / size).astype(int)); C = np.stack(np.meshgrid(*[np.arange(k) for k in n], indexing="ij"), -1).reshape(-1, 3) * size + lo + g.uniform(0, size * .8, (int(np.prod(n)), 3))
    d = np.sort(np.linalg.norm(q[:, None] - C[None], axis=2), axis=1); return (dark + (1 - dark) * np.clip((d[:, 1] - d[:, 0]) / (size * edge), 0, 1)).reshape(P.shape[:-1])


def shell():
    """The turtle's back: a high dome of thirteen plates with dark seams between them, and a pale scalloped rim."""
    wide = lambda z: 1.75 * (1 + .058 * z) ; up = lambda x, z: 1.10 * np.clip(1 - (x / wide(z)) ** 2 - (z / 2.25) ** 2, 0, 1) ** .46 + .10 * np.exp(-(x / .2) ** 2) * np.clip(1 - (z / 2.1) ** 2, 0, 1)
    seeds = np.array([(0, -1.75), (0, -.95), (0, -.05), (0, .85), (0, 1.65)] + [(s * w, z) for s in (1, -1) for z, w in ((-1.30, .95), (-.48, 1.12), (.42, 1.12), (1.25, .95))]); a = np.arange(40) / 40 * 2 * math.pi; rim = np.stack([np.cos(a) * wide(np.sin(a) * 2.25) * .93, np.sin(a) * 2.25 * .93], 1); out = []
    for k, c in enumerate(seeds):
        p = [tuple(q) for q in rim]
        for o in np.delete(seeds, k, 0):  # cut away what lies nearer to a neighbour
            n, m = o - c, (o + c) / 2; q = []
            for u, v in zip(p, p[1:] + p[:1]):
                du, dv = np.dot(np.subtract(u, m), n), np.dot(np.subtract(v, m), n)
                if du <= 0: q.append(u)
                if (du < 0 < dv) or (dv < 0 < du): q.append(tuple(np.add(u, np.multiply(np.subtract(v, u), du / (du - dv)))))
            p = q
        e = [];
        for u, v in zip(p, p[1:] + p[:1]):
            t = max(1, round(float(np.hypot(*np.subtract(v, u))) / .28)); e += [np.add(u, np.multiply(np.subtract(v, u), w / t)) for w in range(t)]
        e = np.array(e + e[:1]); mid = e[:-1].mean(0); rows = []; tone = .85 + .3 * ((k * 7) % 5) / 4
        for f, h, col in ((1, -.03, (.05, .05, .035)), (.93, .03, (.13, .13, .07)), (.80, .06, (.20, .20, .105)), (.42, .085, (.25, .225, .11)), (.0, .10, (.30, .235, .10))):
            q = mid + (e - mid) * f; rows.append((np.stack([q[:, 0], up(q[:, 0], q[:, 1]) + h, q[:, 1]], 1), np.tile(np.array(col) * (tone if h > 0 else 1), (len(e), 1))))
        out.append(outward(quads(np.array([r[0] for r in rows]), 4, len(e) - 1, None, "fish", True, np.array([r[1] for r in rows]))))
    a = np.arange(49) / 48 * 2 * math.pi; P = []; C = []
    for f, h, col in ((.88, .42, (.10, .10, .06)), (.97, .27, (.26, .25, .15)), (1.05, .06, (.42, .39, .25)), (1.0, -.07, (.40, .38, .25))):
        w = f * (1 + .03 * np.cos(a * 12) * (f > 1)); P.append(np.stack([np.cos(a) * wide(np.sin(a) * 2.25) * w, h + 0 * a, np.sin(a) * 2.25 * w], 1)); C.append(np.array(col) * (.72 + .28 * np.clip(np.cos(a * 12) * 2 + .8, -1, 1))[:, None])
    return join(out + [outward(quads(np.array(P), 3, 48, None, "fish", True, np.array(C)))])[0]


def turtle_body():
    skin = lambda P: cells(P, .30, 3, .3, .6)
    belly = loft([-2.15, -1.9, -1, 0, 1, 1.9, 2.3], [.3, 1.05, 1.62, 1.72, 1.5, .8, .1], [.1] * 7, [.05, .3, .46, .5, .42, .22, .02], 0, 16, two((.30, .30, .20), (.78, .74, .56), -.3))
    neck = loft([-1.6, -1.95, -2.25, -2.5, -2.75, -3.05, -3.3, -3.5], [.62, .55, .52, .60, .64, .56, .36, .08], [.44, .40, .40, .48, .52, .42, .22, .04], [.36, .34, .33, .38, .40, .34, .22, .06], [.12, .16, .22, .28, .30, .27, .20, .15], 16, two((.30, .36, .25), (.80, .78, .62), -.15, .3, skin))
    back = plate([[(.75, -.02, 1.45), (.35, -.02, 2.0)], [(1.35, -.10, 1.95), (.75, -.10, 2.55)], [(1.65, -.20, 2.65), (1.05, -.20, 3.0)], [(1.50, -.26, 3.15), (1.30, -.26, 3.2)]], .10, (.30, .36, .25), (.72, .70, .54), skin)
    tail = loft([2.1, 2.5, 2.9], [.2, .12, .02], [.12, .08, .02], [.12, .08, .02], -.05, 8, two((.30, .34, .24), (.7, .68, .52)))
    return [shell(), belly, neck, back, mirror(back), tail, *eyes(.55, .40, -2.98, .11)]


def turtle_flipper():  # long and swept back, like a wing
    return [plate([[(1.15, .04, -1.55), (1.15, .04, -.65)], [(2.0, .0, -1.62), (1.95, .0, -.62)], [(3.0, -.05, -1.18), (2.75, -.05, -.28)], [(3.85, -.10, -.42), (3.45, -.10, .22)], [(4.35, -.12, .42), (4.05, -.12, .62)], [(4.45, -.12, .95), (4.40, -.12, .97)]], .13, (.28, .34, .24), (.74, .72, .56), lambda P: cells(P, .42, 8, .22, .5))]


RAY, UNDER = (.15, .20, .235), (.74, .80, .80)
def shoulder(P):
    """Two pale wings painted on the dark back, behind the head."""
    x, z = np.abs(P[..., 0]), P[..., 2]; d = np.abs(z + 1.35 - .42 * x) - .34 * np.clip(1.25 - x * .28, .1, 1); return 1 + .85 * np.clip(.5 - d / .3, 0, 1) * np.clip((x - .25) / .5, 0, 1) * np.clip((3.6 - x) / 1.2, 0, 1)


def ray_body():
    z = np.array([-2.35, -2.2, -1.9, -1.6, -1.3, -1, -.6, 0, .6, 1.1, 1.6, 2.4, 2.9]); g = lambda *v: np.interp(z, [-2.35, -2.2, -1.6, -.6, .6, 1.6, 2.4, 2.9], v)
    body = loft(z, g(.75, .92, 1.12, 1.25, 1.15, .75, .34, .08), g(.10, .26, .46, .56, .46, .28, .15, .05), g(.08, .20, .32, .36, .28, .17, .10, .04), 0, 18, two(RAY, UNDER, -.12, .25, lambda P: np.where(P[..., 1] > .1, shoulder(P), 1)), .9)
    horn = tube([(.72, .02, -2.1), (.92, -.05, -2.75), (.72, -.14, -3.2)], .19, .07, 6, "fish", (.16, .22, .28)); tail = tube([(0, .05, 2.6), (0, .10, 4.4), (0, .02, 6.4), (0, .12, 8.2)], .10, .015, 5, "fish", (.13, .18, .23))
    fin = Mesh(np.array([(0, .16, 1.9), (0, .62, 2.55), (0, .10, 2.75)], float), None, None, np.tile(RAY, (3, 1)), "fish", False); return [body, horn, mirror(horn), tail, fin, *eyes(1.0, .12, -1.85, .11)]


def ray_inner():
    return [plate([[(.95, 0, -2.0), (.85, 0, 1.75)], [(1.7, .02, -1.72), (1.6, .02, 1.55)], [(2.5, .03, -1.18), (2.45, .03, 1.35)], [(3.25, .03, -.55), (3.20, .03, 1.20)]], .30, RAY, UNDER, shoulder)]


def ray_outer():
    return [plate([[(3.15, .03, -.64), (3.10, .03, 1.22)], [(4.0, .03, .02), (3.85, .03, 1.20)], [(4.9, .02, .62), (4.65, .02, 1.36)], [(5.7, .02, 1.22), (5.5, .02, 1.62)], [(6.15, .02, 1.75), (6.12, .02, 1.78)]], .11, RAY, UNDER, shoulder)]


DEEP_, PALE_ = (.40, .45, .40), (1.0, 1.0, .88)


def blots(P):
    """Broad painted blotches on back and flanks, none on the belly."""
    n = noise(P * (1, 1.15, .9) + (3.1, 7.7, 1.3), .95, 2); k = np.clip((n - .02) / .07, 0, 1) - .7 * np.clip((-n - .15) / .07, 0, 1); return 1 - .46 * k * np.clip((P[..., 1] + .75) / .5, 0, 1)


def bass_skin(z, *rest, **o):
    """The body, with rows close enough for the blotches to have an edge."""
    q = np.sort(np.concatenate([z, (np.array(z[1:]) + z[:-1]) / 2])); y = o.pop("y", None); return loft(q, *(np.interp(q, z, r) for r in rest), 0 if y is None else np.interp(q, z, y), 22, two(DEEP_, PALE_, -.12, .40, blots))


def bass_eye(x, y, z):
    """A pale ring, a dark middle and a small glint above it."""
    ball = lambda r, d, c, n=1: Mesh(_ico(n) * np.array(r) + (x + d[0], y + d[1], z + d[2]), None, None, np.array(c, float), "fish", True)
    one = [ball((.09, .175, .175), (0, 0, 0), (.62, .62, .48)), ball((.10, .125, .125), (.045, 0, 0), (.03, .04, .05)), ball((.025, .032, .032), (.13, .05, -.045), (1, 1, 1), 0)]; return one + [mirror(m) for m in one]


def fin(a, b, C=(.30, .34, .31), rows=2):
    """A thin fin: foot and rim rows, every second ray a little darker, paler to the rim."""
    a, b = np.asarray(a, float), np.asarray(b, float); n = len(a); t = np.linspace(0, 1, rows + 1)[:, None, None]
    return quads(a[None] * (1 - t) + b[None] * t, rows, n - 1, None, "fish", True, np.array(C) * (.84 + .32 * (np.arange(n) % 2))[None, :, None] * (.85 + .55 * t))


def crest(z):
    """The one fin of its back, from the neck to the tail: a row of spines, then a soft round sail. Front and middle piece each carry their half and meet at the hinge."""
    foot = np.interp(z, [-1.7, -1.3, -.8, .2, .9, 1.4, 1.8, 2.2], [1.22, 1.34, 1.40, 1.36, 1.14, .88, .70, .52]) - .10
    rise = np.interp(z, [-1.7, -1.45, -1.0, -.4, .2, .5, 1.0, 1.5, 1.9, 2.2], [.0, .50, .74, .70, .56, .55, .78, .84, .60, .12]); spine = np.arange(len(z)) % 2; rise = rise * np.where(z < .35, .84 + .16 * (1 - spine), 1)
    return fin(np.c_[z * 0, foot, z], np.c_[z * 0, foot + .10 + rise, z + .12 + .42 * rise])


def bass_front():
    head = bass_skin([-3.45, -3.3, -2.9, -2.5, -2.1, -1.7, -1.3, -.8, -.3, .2, .8], [.18, .42, .70, .84, .93, .98, 1.0, .985, .95, .88, .74], [.16, .36, .74, .98, 1.16, 1.29, 1.38, 1.44, 1.46, 1.40, 1.16], [.22, .52, .82, .94, 1.03, 1.09, 1.12, 1.12, 1.10, 1.04, .88], y=[-.22, -.20, -.10, -.03, 0, 0, 0, 0, 0, 0, 0])
    lip = tube([(-.62, -.42, -2.75), (-.44, -.36, -3.25), (0, -.33, -3.56), (.44, -.36, -3.25), (.62, -.42, -2.75)], .11, .11, 6, "fish", (.62, .62, .54))
    side = plate([[(.78, -.22, -1.30), (.78, -.66, -.95)], [(1.12, -.26, -1.02), (1.06, -.82, -.52)], [(1.42, -.36, -.56), (1.30, -.94, -.10)], [(1.60, -.52, -.02), (1.46, -.90, .22)], [(1.62, -.66, .30), (1.58, -.76, .34)]], .09, (.30, .35, .34), (.52, .55, .50), lambda P: .86 + .14 * np.sign(np.sin(P[..., 1] * 16)))
    under = plate([[(.24, -.86, -1.75), (.24, -.92, -1.15)], [(.46, -1.28, -1.45), (.42, -1.26, -.80)], [(.62, -1.62, -.98), (.56, -1.50, -.55)], [(.64, -1.66, -.70), (.62, -1.62, -.56)]], .08, (.34, .39, .37), (.52, .55, .50))
    return [head, lip, crest(np.linspace(-1.7, .2, 13)), side, mirror(side), under, mirror(under), *bass_eye(.735, .42, -2.60)]


def bass_middle():
    body = bass_skin([-.4, .1, .5, .9, 1.4, 1.8, 2.3], [.91, .885, .835, .75, .60, .48, .35], [1.41, 1.405, 1.32, 1.18, .92, .73, .50], [1.05, 1.045, .99, .90, .74, .61, .45]); y = np.linspace(.75, 1.95, 8); k = np.sin(np.linspace(.35, 2.9, 8)) ** .6
    return [body, crest(np.linspace(.2, 2.2, 12)), fin(np.c_[y * 0, np.interp(y, [.75, 1.95], [-.82, -.46]), y], np.c_[y * 0, np.interp(y, [.75, 1.95], [-.95, -.55]) - .72 * k, y + .18 + .42 * k])]


def bass_tail():
    a = np.linspace(-1, 1, 15); stem = bass_skin([1.7, 2.1, 2.5, 2.9], [.46, .41, .27, .12], [.70, .59, .46, .42], [.58, .50, .42, .40]); return [stem, fin(np.c_[a * 0, a * .42, np.full(15, 2.7)], np.c_[a * 0, a * 1.20, 4.18 - .30 * np.abs(a) ** 3], rows=3)]


HINGES = {"TurtleBody": (0, 0, 0), "TurtleFlipper": (1.2, 0, -1.1), "RayBody": (0, 0, 0), "RayInner": (.95, 0, 0), "RayOuter": (3.18, .03, .3), "BassFront": (0, 0, .2), "BassMiddle": (0, 0, .2), "BassTail": (0, 0, 2.1)}
BEASTS = {"TurtleBody": turtle_body, "TurtleFlipper": turtle_flipper, "RayBody": ray_body, "RayInner": ray_inner, "RayOuter": ray_outer, "BassFront": bass_front, "BassMiddle": bass_middle, "BassTail": bass_tail}
for k_ in ("TurtleFlipper", "RayInner", "RayOuter"): BEASTS[k_ + "L"] = lambda f=BEASTS[k_]: [mirror(m) for m in f()]; HINGES[k_ + "L"] = (-HINGES[k_][0], *HINGES[k_][1:])
LIFE = {"Fish": fish, "JellyBell": bell, "JellyArms1": lambda: arms(0), "JellyArms2": lambda: arms(1), "JellyArms3": lambda: arms(2)}


def luau():
    """The table DiveConfig.Beasts wants: size and middle of every piece as Studio will see it, and the point it turns about."""
    for k, f in BEASTS.items():
        P = join(f())[0].P; lo, hi = P.min(0), P.max(0); v = lambda q: "Vector3.new(%s)" % ", ".join(f"{x:.3f}".rstrip("0").rstrip(".") for x in q)
        print(f"\t{k} = {{ size = {v(hi - lo)}, middle = {v((lo + hi) / 2)}, hinge = {v(HINGES[k])} }},")


if __name__ == "__main__": luau()
