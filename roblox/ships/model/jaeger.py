"""Purpose: builds the Jaeger, the bone-ribbed working ship of Siren's End, and paints its textures.
Dependencies: numpy, Pillow, bpy (only for the shade baked into the vertices and the export).
Public: python3 jaeger.py <out folder> [oak]  ->  jaeger.glb, tex/*.png, jaeger.json (counts and pivots), jaeger-fits.glb (the parts that can be fitted).
"oak" builds the Onsrun white-oak on the same lines (whiteoak.glb): all timber, no bone, because bone means Siren's End.

Ship space as in ShipConfig: X starboard, Y up from the waterline, Z aft, one unit = one stud.
"""
import json, math, os, shutil, sys
import numpy as np

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
OAK = "oak" in sys.argv[2:]
NAME = "whiteoak" if OAK else "jaeger"
os.makedirs(OUT + "/tex", exist_ok=True)
rng = np.random.default_rng(7)
V = lambda *a: np.array(a, float)


class Mesh:
    """Triangles with their own corners (flat planes) or shared smoothing left to `smooth`."""

    def __init__(self, name, tex, smooth=30):
        self.name, self.tex, self.smooth = name, tex, smooth
        self.v, self.f, self.uv = [], [], []
        self.pivot = V(0, 0, 0)

    def quadgrid(self, pts, uv, flip=False, closed=False):
        """pts: [rows][cols] of points; uv the same shape."""
        base = len(self.v)
        r, c = len(pts), len(pts[0])
        for row in pts:
            self.v.extend([V(*p) for p in row])
        idx = lambda i, j: base + i * c + (j % c if closed else j)
        for i in range(r - 1):
            for j in range(c if closed else c - 1):
                q = [idx(i, j), idx(i, j + 1), idx(i + 1, j + 1), idx(i + 1, j)]
                jj = j + 1
                t = [uv(i, j), uv(i, jj), uv(i + 1, jj), uv(i + 1, j)]
                if flip:
                    q, t = q[::-1], t[::-1]
                self.f.append(q)
                self.uv.append(t)

    def poly(self, pts, uvs):
        base = len(self.v)
        self.v.extend([V(*p) for p in pts])
        self.f.append(list(range(base, base + len(pts))))
        self.uv.append(uvs)

    def outward(self, first):
        """Turn the faces added since `first` so that they look out of the piece they close."""
        fs = self.f[first:]
        mid = np.mean([self.v[i] for f in fs for i in f], axis=0)
        vol = 0.0
        for f in fs:
            a = self.v[f[0]] - mid
            for i in range(1, len(f) - 1):
                vol += np.dot(a, np.cross(self.v[f[i]] - mid, self.v[f[i + 1]] - mid))
        if vol < 0:
            self.f[first:] = [f[::-1] for f in fs]
            self.uv[first:] = [t[::-1] for t in self.uv[first:]]

    def facing(self, first, want):
        """Turn an open sheet, as a whole, towards want(point)."""
        tot = 0.0
        for f in self.f[first:]:
            p = [self.v[i] for i in f]
            for i in range(1, len(p) - 1):
                tot += np.dot(np.cross(p[i] - p[0], p[i + 1] - p[0]), V(*want(p[0])))
        if tot < 0:
            self.f[first:] = [f[::-1] for f in self.f[first:]]
            self.uv[first:] = [t[::-1] for t in self.uv[first:]]

    def box(self, c, size, rot=None, s=0.12):
        """Oriented box; uv by size so the grain keeps one scale."""
        first = len(self.f)
        c, h = V(*c), V(*size) / 2
        R = np.eye(3) if rot is None else rot
        for ax in range(3):
            for sg in (-1, 1):
                a, b = (ax + 1) % 3, (ax + 2) % 3
                n = np.zeros(3); n[ax] = sg * h[ax]
                ua = np.zeros(3); ua[a] = h[a]
                ub = np.zeros(3); ub[b] = h[b]
                q = [n - ua - ub, n + ua - ub, n + ua + ub, n - ua + ub]
                if sg < 0:
                    q = q[::-1]
                # grain along the longer side
                la, lb = 2 * h[a], 2 * h[b]
                t = [(0, 0), (la, 0), (la, lb), (0, lb)] if la >= lb else [(0, 0), (0, la), (lb, la), (lb, 0)]
                if sg < 0:
                    t = t[::-1]
                o = rng.random(2)
                self.poly([c + R @ p for p in q], [(x * s + o[0], y * s + o[1]) for x, y in t])
        self.outward(first)

    def tube(self, path, radii, sides=8, flat=1.0, up=(0, 1, 0), s=0.1, cap=True, twist=0.0):
        """Swept tube; flat < 1 squeezes it across `up` cross tangent."""
        P = [V(*p) for p in path]
        n = len(P)
        first = len(self.f)
        rings, L = [], 0.0
        lens = [0.0]
        for i in range(1, n):
            L += np.linalg.norm(P[i] - P[i - 1]); lens.append(L)
        for i in range(n):
            t = P[min(i + 1, n - 1)] - P[max(i - 1, 0)]
            t /= np.linalg.norm(t) + 1e-9
            a = np.cross(t, V(*up)); a /= np.linalg.norm(a) + 1e-9
            b = np.cross(a, t)
            r = radii[i] if hasattr(radii, "__len__") else radii
            rings.append([P[i] + r * (math.cos(k / sides * 2 * math.pi + twist) * a * flat + math.sin(k / sides * 2 * math.pi + twist) * b) for k in range(sides)])
        self.quadgrid(rings, lambda i, j: (lens[i] * s, j / sides * max(1, round(np.max(radii) * 6.28 * s * 2))), closed=True)
        if cap:
            for ring, fl in ((rings[0], False), (rings[-1], True)):
                q = ring[::-1] if fl else ring
                self.poly(q, [(0.5 + 0.2 * math.cos(k), 0.5 + 0.2 * math.sin(k)) for k in range(sides)])
        self.outward(first)

    def loft(self, rings, s=0.08, capends=True, flip=False):
        n = len(rings[0])
        first = len(self.f)
        self.quadgrid(rings, lambda i, j: (i * s * 3, j / n * 2), closed=True, flip=flip)
        if capends:
            self.poly(rings[0][::-1] if flip else rings[0], [(0.5, 0.5)] * n)
            self.poly(rings[-1] if flip else rings[-1][::-1], [(0.5, 0.5)] * n)
        self.outward(first)


def rotx(a): c, s = math.cos(a), math.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def roty(a): c, s = math.cos(a), math.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rotz(a): c, s = math.cos(a), math.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def bez(p, n):
    """Smooth curve through the points (Catmull-Rom)."""
    P = [V(*q) for q in p]
    P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    out = []
    seg = len(P) - 3
    for i in range(n):
        u = i / (n - 1) * seg
        k = min(int(u), seg - 1); u -= k
        a, b, c, d = P[k:k + 4]
        out.append(0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    return out


# ------------------------------------------------------------------ hull shape
HALF = 43.0
DECK, FORE, QUARTER = 8.0, 11.6, 15.4
ZQ, ZF = 24.0, -27.0  # where the raised decks begin


def breadth(s):
    if s < 0:
        return 12.2 * max(0.0, 1 - (-s) ** 2.5) ** 0.78
    return 12.2 * (1 - 0.27 * s ** 2.4)

def keel(s):
    return -6 + (9.0 * max(0, (-s - 0.72) / 0.28) ** 2.2 if s < 0 else 3.4 * max(0, (s - 0.6) / 0.4) ** 2)

def rail(s):
    return 11.6 + (6.4 * (-s) ** 2.3 if s < 0 else 2.4 * s ** 2)

def hullpoint(s, u, out=0.0):
    f = (1 - max(0, 1 - u / 0.56) ** 2.1) ** 0.62 if u < 0.56 else 1 - 0.11 * ((u - 0.56) / 0.44) ** 1.4
    fine = 1 + (1.7 * s * s if s > 0 else 1.2 * s * s)
    x = breadth(s) * f ** fine + out
    y = keel(s) + (rail(s) - keel(s)) * u
    z = HALF * s + (-7.0 * u * max(0, -s) ** 3 if s < 0 else 5.0 * u * max(0, s) ** 3)
    return x, y, z

def inside(z, y):
    """Half breadth of the hull at a world z and height."""
    best = 0
    lo, hi = -1.0, 1.0
    for _ in range(30):
        m = (lo + hi) / 2
        u = np.clip((y - keel(m)) / (rail(m) - keel(m)), 0, 1)
        if hullpoint(m, u)[2] < z: lo = m
        else: hi = m
    u = np.clip((y - keel(lo)) / (rail(lo) - keel(lo)), 0, 1)
    return hullpoint(lo, u)[0]


hull = Mesh("Hull", "wood_hull", 25)
deck = Mesh("Deck", "wood_deck", 20)
bone = Mesh("Bone", "bone", 50)
iron = Mesh("Iron", "iron", 35)
rope = Mesh("Rope", "rope", 60)
glow = Mesh("Glow", "glow", 20)
trim = hull if OAK else bone  # rails, yards, brackets, lanterns, wheel

STR = 11  # strakes, each lapping over the one below
S = np.concatenate([np.linspace(-1, -0.72, 7), np.linspace(-0.64, 0.8, 15), [0.9, 1.0]])
for side in (1, -1):
    for k in range(STR):
        u0, u1 = k / STR, (k + 1) / STR
        rows = []
        for (u, o) in ((u0, 0.0 if k == 0 else -0.05), (u0, 0.30), (u1, 0.02)):
            row = []
            for s in S:
                x, y, z = hullpoint(s, u, 0)
                x += o * min(1, breadth(s) / 3)
                row.append((side * x, y, z))
            rows.append(row)
        vr = rng.random()
        n0 = len(hull.f)
        hull.quadgrid(rows, lambda i, j, k=k, vr=vr: (S[j] * HALF * 0.055 + vr, (k * 0.25 + (0 if i < 2 else 0.24)) % 1 + 0.0), flip=(side < 0))
        hull.facing(n0, lambda p: (side, -.2, 0))
    # wales: two heavier belts
    for u, w in ((0.60, 0.55), (0.985, 0.6)):
        path = [(side * (hullpoint(s, u)[0] + 0.22), hullpoint(s, u)[1], hullpoint(s, u)[2]) for s in S]
        hull.tube(path, w, 4, 0.75, twist=math.pi / 4)

# stern castle walls and the transom
SC = np.linspace(0.555, 1.0, 7)
def castle(s):  # wall top: steps up to the quarterdeck rail and a little higher aft
    return 18.6 + 2.4 * ((s - 0.555) / 0.445) ** 2
for side in (1, -1):
    for k in range(4):
        rows = []
        for (a, o) in ((k / 4, 0.26), ((k + 1) / 4, 0.0)):
            row = []
            for s in SC:
                x, y, z = hullpoint(s, 1.0)
                yy = y + (castle(s) - y) * a
                row.append((side * (x - 0.7 * a * (yy - y) / 6 + o), yy, z + 0.25 * (yy - y) * max(0, s) ** 3))
            rows.append(row)
        n0 = len(hull.f)
        hull.quadgrid(rows, lambda i, j, k=k: (SC[j] * 2.4 + k * .3, k * 0.25 + i * 0.24), flip=(side < 0))
        hull.facing(n0, lambda p: (side, 0, 0))
    path = [(side * (hullpoint(s, 1)[0] - 0.7), castle(s) + 0.1, hullpoint(s, 1)[2] + 0.25 * (castle(s) - rail(s)) * s ** 3) for s in SC]
    hull.tube(path, 0.6, 4, 1.0, twist=math.pi / 4)
    # inner face of the castle wall
    rows = [[(side * (hullpoint(s, 1)[0] - 1.5), y0, hullpoint(s, 1)[2] - 0.4) for s in SC] for y0 in (QUARTER, 19.0)]
    n0 = len(hull.f)
    hull.quadgrid(rows, lambda i, j: (SC[j] * 2.4, i * 0.5), flip=(side > 0))
    hull.facing(n0, lambda p: (-side, 0, 0))
tr = [(hullpoint(1, u)) for u in np.linspace(0, 1, 8)]
top = (hullpoint(1, 1)[0] - 0.7, castle(1.0), hullpoint(1, 1)[2] + 0.25 * (castle(1) - rail(1)))
half = [(x, y, z) for x, y, z in tr] + [top]
rows = [[(-x, y, z), (-x * 0.5, y, z + 0.5), (0, y, z + 0.7), (x * 0.5, y, z + 0.5), (x, y, z)] for x, y, z in half]
n0 = len(hull.f)
hull.quadgrid(rows, lambda i, j: (j * 0.5, i * 0.25), flip=True)
hull.facing(n0, lambda p: (0, 0, 1))
ztr = lambda y: float(np.interp(y, [p[1] for p in half], [p[2] for p in half]))

# decks, bulwark inner faces, bulkheads
def deckstrip(z0, z1, y, n, inset=0.7):
    zs = np.linspace(z0, z1, n)
    rows = []
    for z in zs:
        b = max(0.05, inside(z, y) - inset)
        rows.append([(b * k, y + 0.25 * (1 - k * k), z) for k in (-1, -0.5, 0, 0.5, 1)])
    n0 = len(deck.f)
    deck.quadgrid(rows, lambda i, j: (rows[i][min(j, 4)][0] * 0.125, zs[i] * 0.05), flip=False)
    deck.facing(n0, lambda p: (0, 1, 0))
    for side in (1, -1):
        inner = [[(side * max(0.05, inside(z, y) - inset), y, z) for z in zs],
                 [(side * max(0.05, inside(z, rail(np.clip(z / HALF, -1, 1)) - .1) - inset), rail(np.clip(z / HALF, -1, 1)) - 0.1, z) for z in zs]]
        n0 = len(hull.f)
        hull.quadgrid(inner, lambda i, j: (zs[j] * 0.055, i * 0.5), flip=(side > 0))
        hull.facing(n0, lambda p: (-side, 0, 0))
deckstrip(ZF, ZQ, DECK, 12)
deckstrip(-46.5, ZF, FORE, 7)
b = inside(ZQ, DECK) - 0.7
zs = np.linspace(ZQ, 47.6, 6)
rows = [[((inside(min(z, 46), 13) - 1.2) * k, QUARTER, z) for k in (-1, -.5, 0, .5, 1)] for z in zs]
n0 = len(deck.f)
deck.quadgrid(rows, lambda i, j: (rows[i][min(j, 4)][0] * 0.125, zs[i] * 0.05))
deck.facing(n0, lambda p: (0, 1, 0))
n0 = len(hull.f)
hull.poly([(-b, DECK, ZQ), (-b, QUARTER, ZQ), (b, QUARTER, ZQ), (b, DECK, ZQ)], [(0, 0), (0, .75), (1.4, .75), (1.4, 0)])
hull.facing(n0, lambda p: (0, 0, -1))
bf = inside(ZF, DECK) - 0.7
n0 = len(hull.f)
hull.poly([(bf, DECK, ZF), (bf, FORE, ZF), (-bf, FORE, ZF), (-bf, DECK, ZF)], [(0, 0), (0, .4), (1.4, .4), (1.4, 0)])
hull.facing(n0, lambda p: (0, 0, 1))
hull.box((0, QUARTER + .1, ZQ), (2 * b + .4, .7, .7)); hull.box((0, FORE + .1, ZF), (2 * bf + .4, .6, .6))
hull.box((0, DECK + 3, ZQ - .15), (3.4, 6, .3)); glow.box((0, DECK + 4.6, ZQ - .34), (1.5, 1.1, .1))
# stairs, both sides
for side in (1, -1):
    for i in range(7):
        hull.box((side * 6.4, DECK + 0.55 + i * 1.05, ZQ - 6.6 + i * 1.0), (4.2, 0.35, 1.25))
    for i in range(4):
        hull.box((side * 5.6, DECK + 0.45 + i * 0.85, ZF + 3.6 - i * 0.95), (3.8, 0.35, 1.2))
# rails of small bones along the quarterdeck front
for x in np.arange(-3.6, 3.7, 1.2):
    trim.tube([(x, QUARTER, ZQ + .3), (x, QUARTER + 1.6, ZQ + .3), (x, QUARTER + 3.0, ZQ + .3)], [.3, .16, .3], 6)
trim.tube([(-4.2, QUARTER + 3.1, ZQ + .3), (0, QUARTER + 3.25, ZQ + .3), (4.2, QUARTER + 3.1, ZQ + .3)], .28, 6)

# ------------------------------------------------------------------ ribs: the whale that carries the hull
RIBS = [] if OAK else [z / HALF for z in range(-32, 33, 8)]  # one between every two ports
for n, s in enumerate(RIBS):
    for side in (1, -1):
        pts, rad = [], []
        big = 1 - 0.28 * abs(s + 0.05) ** 1.5
        for u in np.linspace(0.16, 1.0, 8):
            x, y, z = hullpoint(s, u)
            pts.append((side * (x + 0.55), y, z)); rad.append(0.66 + 0.42 * math.sin(u * 2.2))
        x, y, z = hullpoint(s, 1.0)
        if s > 0.5:  # beside the castle they lie closer and end at its rail
            free = [(1.1, 3.4, .2), (0.7, 6.4, .6), (-.6, 9.0, 1.2)]
        else:
            free = [(1.5, 2.6, .1), (1.7, 5.2, .5), (0.7, 7.9, 1.1), (-1.5, 9.9 * big + .4, 2.0)]
        for (dx, dy, dz) in free:
            pts.append((side * (x + dx), y + dy * big, z + dz))
        rad += list(np.linspace(1.12, 0.16, len(free)))
        cur = bez(pts, 17)
        r = np.interp(np.linspace(0, 1, 17), np.linspace(0, 1, len(rad)), rad) * (0.86 + .1 * big)
        r = r * (1 + 0.05 * np.sin(np.arange(17) * 2.1 + n))
        trim.tube(cur, list(r), 7, 1.25, up=(side, 0, 0), s=0.07)
        # iron straps that pin the rib to the wale
        x, y, z = hullpoint(s, 0.60)
        iron.box((side * (x + .95), y, z), (1.0, .75, 3.1)); 
        x, y, z = hullpoint(s, 0.985)
        iron.box((side * (x + 1.05), y, z), (1.1, .6, 3.0))

# ------------------------------------------------------------------ prow: a dwarf whale's skull, long jawed, that is also the ram
def ring(z, y, w, h, n=12, top=1.0, sq=2.4, dy=0):
    out = []
    for k in range(n):
        a = 2 * math.pi * k / n
        c, si = math.cos(a), math.sin(a)
        x = w * math.copysign(abs(c) ** (2 / sq), c)
        yy = h * math.copysign(abs(si) ** (2 / sq), si)
        if yy > 0: yy *= top
        out.append((x, y + yy + dy * abs(c), z))
    return out
# cranium wraps the stem head, the beak runs forward and dips, then lifts at the tip
if not OAK:
    sk = [(-40.5, 13.6, 5.0, 3.6, 1.2), (-44.0, 14.4, 5.9, 4.3, 1.45), (-48.0, 14.7, 5.6, 4.0, 1.4), (-51.5, 14.0, 4.1, 2.9, 1.1), (-55.0, 13.0, 2.7, 1.9, .8),
          (-59.5, 12.2, 1.95, 1.35, .75), (-64.0, 12.0, 1.45, 1.05, .8), (-68.0, 12.5, 1.0, .8, .9), (-70.6, 13.2, .42, .4, 1)]
    trim.loft([ring(z, y, w, h, 14, tp) for z, y, w, h, tp in sk], flip=False)
    for side in (1, -1):
        # brow ridge, eye hollow with a small dark red lamp behind it, cheek arch, lower jaw, teeth
        trim.tube(bez([(side * 3.2, 19.6, -42.5), (side * 5.6, 18.6, -45.6), (side * 5.6, 17.0, -49.4), (side * 3.0, 15.6, -53.4), (side * 1.4, 14.2, -58)], 10), [.6, 1.25, 1.15, .7, .3, .3, .28, .2, .2, .1][:10], 7)
        iron.loft([[(side * (5.05 + dx), 15.0 + 1.55 * math.sin(a), -47.6 + 1.9 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 9)[:-1]] for dx in (-.2, .62)], flip=side < 0)
        glow.loft([[(side * (5.6 + dx), 15.0 + .5 * math.sin(a), -47.6 + .5 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 7)[:-1]] for dx in (0, .14)], flip=side < 0)
        trim.tube(bez([(side * 6.3, 13.6, -41.5), (side * 7.0, 12.0, -45), (side * 6.0, 10.9, -49.5), (side * 3.6, 11.6, -53)], 9), [.9, .85, .7, .6, .55, .5, .45, .4, .3], 6)
        jaw = bez([(side * 7.2, 12.6, -39.5), (side * 6.6, 8.2, -43.5), (side * 4.6, 6.6, -50), (side * 2.6, 6.9, -58), (side * 1.0, 8.4, -65)], 15)
        trim.tube(jaw, list(np.interp(np.linspace(0, 1, 15), [0, .15, .5, 1], [1.5, 1.35, .95, .3])), 7, .8)
        for i, t in enumerate(np.linspace(.36, .97, 11)):
            p = jaw[int(t * 14)] * (1 - (t * 14) % 1) + jaw[min(14, int(t * 14) + 1)] * ((t * 14) % 1)
            h = 1.6 - .7 * abs(t - .55)
            trim.tube([p + V(0, .3, 0), p + V(side * .15, h * .6, -.15), p + V(side * .02, h * 1.15, -.5)], [.34, .24, .03], 5)
        for i, t in enumerate(np.linspace(-53, -68.5, 12)):
            w = np.interp(-t, [51.5, 55, 59.5, 64, 68, 70.6], [4.1, 2.7, 1.95, 1.45, 1.0, .42]); y = np.interp(-t, [51.5, 55, 59.5, 64, 68, 70.6], [12.0, 11.7, 11.2, 11.2, 11.9, 12.9])
            trim.tube([(side * w * .8, y + .3, t), (side * w * .84, y - .7, t - .1), (side * w * .7, y - 1.35, t - .45)], [.3, .2, .03], 5)
    # iron collar where the skull is bolted on, and the stem post of vertebrae under it
    for z, r in ((-40.2, 1.0), (-52.6, .72)):
        k = np.interp(-z, [40.5, 44, 48, 51.5, 55], [5.0, 5.9, 5.6, 4.1, 2.7]); h = np.interp(-z, [40.5, 44, 48, 51.5, 55], [3.6, 4.3, 4, 2.9, 1.9]); y = np.interp(-z, [40.5, 44, 48, 51.5, 55], [13.6, 14.4, 14.7, 14, 13.0]); tp = np.interp(-z, [40.5, 44, 48, 51.5, 55], [1.2, 1.45, 1.4, 1.1, .8])
        iron.loft([ring(z - .5, y, k + .28, h + .28, 14, tp), ring(z + .5, y, k + .28, h + .28, 14, tp)], flip=True)
def vertebra(p, d, r, up=V(0, 1, 0), spine=1.8):
    d = d / np.linalg.norm(d)
    a = np.cross(d, up); a /= np.linalg.norm(a) + 1e-9
    trim.tube([p - d * r * .55, p - d * r * .15, p + d * r * .15, p + d * r * .55], [r, r * .78, r * .78, r], 8)
    b2 = np.cross(a, d)
    if spine:
        trim.tube([p + b2 * r * .6, p + b2 * r * (1 + spine * .5) - d * .2, p + b2 * r * (1 + spine) - d * .7], [r * .4, r * .28, r * .08], 5)
        for sd in (1, -1):
            trim.tube([p + a * sd * r * .6, p + a * sd * r * 1.9 + b2 * .1], [r * .35, r * .1], 5)
stem = bez([(0, 10.4, -49.3), (0, 6.0, -46.8), (0, 1.0, -42.6), (0, -3.6, -36.0)], 9)
if OAK:  # a carved stem post that curls over the bow, a bowsprit, frames outside the planking, a pale belt under the ports
    post = bez([(0, -4.5, -35), (0, 3, -44.5), (0, 12, -50), (0, 21, -53), (0, 26, -51), (0, 25.6, -47.6), (0, 23, -47.4)], 19)
    hull.tube(post, list(np.interp(np.linspace(0, 1, 19), [0, .55, .85, 1], [1.5, 1.45, .95, .35])), 6, 1.2, up=(1, 0, 0))
    hull.tube([(0, 13.5, -41), (0, 17.6, -56), (0, 21.0, -70)], [1.0, .8, .4], 7, up=(1, 0, 0))
    for side in (1, -1):
        for z in range(-32, 41, 8):
            pts = [(side * (hullpoint(z / HALF, u)[0] + .3), hullpoint(z / HALF, u)[1], z) for u in np.linspace(.45, 1.0, 6)]
            hull.tube(pts, .42, 4, 1.0, up=(side, 0, 0))
        for u in (.40, .80):
            deck.tube([(side * (hullpoint(q, u)[0] + .3), hullpoint(q, u)[1], hullpoint(q, u)[2]) for q in S], .42, 4, .7, twist=math.pi / 4)
    hull.tube(bez([(0, 20.5, ztr(20) + 1.0), (0, 14.0, ztr(14) + 1.2), (0, 6.0, ztr(6) + 1.2), (0, -1.5, ztr(0) + 1.1)], 9), .7, 4, 1.0, up=(1, 0, 0))
    hull.tube([(-8.6, 21.4, ztr(20) + .9), (0, 22.4, ztr(20) + 1.2), (8.6, 21.4, ztr(20) + .9)], [.5, .9, .5], 5)
for i in range(0 if OAK else 9):
    vertebra(stem[i], stem[min(8, i + 1)] - stem[max(0, i - 1)], 1.0, V(0, 0, -1), 0)
# sternpost: tail vertebrae down to the rudder, a carved fluke over the windows
tail = bez([(0, 21.6, ztr(20) + 1.2), (0, 14.0, ztr(14) + 1.5), (0, 6.0, ztr(6) + 1.5), (0, -1.5, ztr(0) + 1.3)], 11)
for i in range(0 if OAK else 11):
    vertebra(tail[i], tail[min(10, i + 1)] - tail[max(0, i - 1)], 1.05 - .02 * i, V(0, 0, 1), 0)
for side in () if OAK else (1, -1):
    zt = ztr(20) + 1.3
    rows = [[(side * x, y + dy, zt + dz + x * -.1) for x, y in ((0, 21.2), (3.2, 22.6), (6.4, 24.4), (9.4, 27.4))] for dy, dz in ((1.7, 0), (0, .75), (-1.7, 0), (0, -.55))]
    for r_, t_ in zip(range(4), (1.0, 1, 1, 1)):
        for c_ in range(4):
            x, y, z = rows[r_][c_]; m = (21.2, 22.6, 24.4, 27.4)[c_]
            k = (1.0, 1.25, .95, .06)[c_]
            rows[r_][c_] = (x, m + (y - m) * k, z)
    trim.loft([[rows[r_][c_] for r_ in range(4)] for c_ in range(4)], flip=side < 0)
# stern windows: three, dark frames, warm light
for x in (-4.6, 0, 4.6):
    w = 2.5 if x else 2.3
    for sx in ((-1, 1) if x == 0 else (0,)):
        xx = x + sx * 1.95
        ww = 1.5 if x == 0 else w
        tilt = math.atan2(ztr(13.6) - ztr(9.6), 4.0)  # the transom leans out, the windows lean with it
        T = rotx(tilt); c = V(xx, 11.6, ztr(11.6) + .95 - .03 * xx * xx)
        glow.box(c, (ww, 3.4, .3), T)
        for d in (-ww / 2 - .12, 0, ww / 2 + .12): iron.box(c + T @ V(d, 0, .14), (.3 if d else .18, 3.9, .5), T)
        for d in (-1.85, 0, 1.85): iron.box(c + T @ V(0, d, .14), (ww + .4, .26 if d else .18, .5), T)
for y in (9.0, 14.3):  # the gallery's two boards, on small bone brackets
    hull.box((0, y, ztr(y) + .75), (15.4, .55, 1.7))
    for x in (-7, -4.6, -2.4, 2.4, 4.6, 7):
        trim.tube([(x, y - .2, ztr(y) + 1.3), (x, y - 1.1, ztr(y - 1) + .9), (x, y - 1.8, ztr(y - 2) + .4)], [.32, .3, .12], 5)
for side in (1, -1):  # corner posts close the seam between planking and transom
    trim.tube([(side * (x + .1), y, z + .1) for x, y, z in half[2:]], [.35, .5, .6, .65, .65, .6, .45], 6)
rud = [(0, 3.6, ztr(3) + 2.0), (0, -5.6, ztr(-2) + 1.6)]
hull.box((0, -1.0, ztr(0) + 3.6), (.8, 10.4, 4.0)); 
for y in (2.2, -1.2, -4.2): iron.box((0, y, ztr(0) + 3.0), (1.05, .6, 4.6))

# lanterns: dwarf whale oil, dark red, held between two curved bones
def lantern(x, y, z, k=1.0, foot=None):
    if foot:  # the iron arm that carries it out over the stern
        f = V(*foot); e = V(x, y + .2 * k, z)
        iron.tube(bez([f, f + (e - f) * V(.2, .1, .75), f + (e - f) * V(.8, .3, 1.05), e], 8), [.34 * k, .32 * k, .3 * k, .28 * k, .26 * k, .24 * k, .24 * k, .3 * k], 6)
        iron.box(f, (1.1 * k, 1.3 * k, .7 * k))
    for sd in (1, -1):
        trim.tube(bez([(x, y, z), (x + sd * 1.0 * k, y + 1.0 * k, z), (x + sd * 1.05 * k, y + 2.7 * k, z), (x, y + 3.8 * k, z)], 8), [.3 * k, .26 * k, .24 * k, .22 * k, .2 * k, .18 * k, .15 * k, .1 * k], 5)
    iron.loft([[(x + r * math.cos(a), yy, z + r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 7)[:-1]] for yy, r in ((y + .75 * k, .62 * k), (y + 1.0 * k, .62 * k))], flip=True)
    lamp.loft([[(x + r * math.cos(a), yy, z + r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 7)[:-1]] for yy, r in ((y + 1.0 * k, .48 * k), (y + 1.7 * k, .6 * k), (y + 2.4 * k, .4 * k))], flip=True)
    iron.loft([[(x + r * math.cos(a), yy, z + r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 7)[:-1]] for yy, r in ((y + 2.4 * k, .68 * k), (y + 3.0 * k, .12 * k))], flip=True)
lamp = Mesh("Lamp", "glow", 20)
lantern(0, 24.6, ztr(20) + 1.4, 1.5, (0, 20.2, ztr(20) - 1.0))
for sd in (1, -1):
    lantern(sd * 8.0, castle(.98) + .4, 45.5, 1.0, (sd * 7.2, castle(.98) - 1.6, 43.0))

# ------------------------------------------------------------------ wheel, hatches, barrels, rails
trim.tube([(math.cos(a) * 2.5, QUARTER + 3.3 + math.sin(a) * 2.5, 27.8) for a in np.linspace(0, 2 * math.pi, 21)], .26, 6, up=(0, 0, 1), cap=False)
for a in np.arange(0, 2 * math.pi - .01, math.pi / 4):
    d = V(math.cos(a), math.sin(a), 0); c = V(0, QUARTER + 3.3, 27.8)
    trim.tube([c + d * .3, c + d * 1.9, c + d * 3.3], [.2, .13, .2], 5, up=(0, 0, 1))
iron.loft([[(.55 * math.cos(a), QUARTER + 3.3 + .55 * math.sin(a), z) for a in np.linspace(0, 2 * math.pi, 9)[:-1]] for z in (27.3, 28.7)], flip=True)
hull.box((0, QUARTER + 1.7, 27.0), (1.4, 3.4, 1.0)); hull.box((0, QUARTER + .2, 28.6), (3.4, .4, 3.4))
hull.box((0, DECK + .7, -9), (7, 1.0, 8)); iron.box((0, DECK + 1.25, -9), (6, .15, 7))
for i in range(-2, 3):
    hull.box((i * 1.35, DECK + 1.35, -9), (.35, .3, 7)); hull.box((0, DECK + 1.35, -9 + i * 1.5), (6, .3, .35))
hull.box((0, DECK + .7, 14), (6, 1.0, 5.4)); 
def barrel(p, r=.95, h=2.3, lay=None):
    p = V(*p); R = np.eye(3) if lay is None else lay
    rr = [(-.5, .82), (-.28, 1.0), (0, 1.07), (.28, 1.0), (.5, .82)]
    hull.loft([[p + R @ V(r * k * math.cos(a), y * h, r * k * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 11)[:-1]] for y, k in rr], flip=True)
    for y in (-.33, .33):
        iron.loft([[p + R @ V(r * 1.03 * math.cos(a), y * h + d, r * 1.03 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 11)[:-1]] for d in (-.13, .13)], flip=True, capends=False)
for p in ((8.8, DECK + 1.2, 19), (6.6, DECK + 1.2, 20.3), (8.6, DECK + 1.2, 21.4), (-8.6, DECK + 1.2, -23), (-6.5, DECK + 1.2, -24.2)):
    barrel(p)
for i in range(4):  # the oil casks on their slide at the stern
    barrel((-4.8 + i * 3.2, QUARTER + 1.3, 44.6), .95, 2.5, rotz(math.pi / 2))
hull.box((0, QUARTER + .25, 44.6), (13, .3, 1.0))
# rail bows' posts, cleats and shot racks: bolts standing by each port
for z in np.linspace(-17, 17, 5):
    for sd in (1, -1):
        for i in range(4):
            iron.box((sd * 9.6, DECK + 1.4, z + i * .35 - .5), (.13, 2.8, .13))
        hull.box((sd * 9.6, DECK + .3, z), (.7, .6, 1.9))

# ------------------------------------------------------------------ masts, yards, rigging
yards, sails = [], []
# The main mast breaks in a fight (ShipConfig.Hulls.*.mast): all it carries is in meshes of its own that fall with it.
BREAK = 16.5
mainmast = Mesh("MainMast", hull.tex, hull.smooth); mainiron = Mesh("MainIron", iron.tex, iron.smooth); mainrope = Mesh("MainRope", rope.tex, rope.smooth)
mainyards = mainmast if OAK else Mesh("MainYards", trim.tex, trim.smooth)
FIXED, FALLS = (hull, trim, iron, rope), (mainmast, mainyards, mainiron, mainrope)
def onto(at):
    """The next pieces belong to this mast: the main one's fall, the others stay."""
    global hull, trim, iron, rope
    hull, trim, iron, rope = FALLS if at else FIXED
def mast(z, base, h, r, rake, breaks=False):
    ring = lambda k: (0, base + h * k, z + rake * h * k)
    thick = lambda k: r * (1 - .62 * k)
    ks = np.linspace(0, 1, 7)
    if breaks:
        kb = (BREAK - base) / h
        hull.tube([ring(0), ring(kb)], [thick(0), thick(kb)], 9, up=(0, 0, 1), s=.09)
        for i in range(7):  # the torn wood that stays standing, hidden inside the whole mast
            a = i / 7 * 2 * math.pi; q = V(*ring(kb)) + V(.62 * thick(kb) * math.cos(a), -.6, .62 * thick(kb) * math.sin(a))
            hull.tube([q, q + V(.1 * math.cos(a), 1.5 + 1.3 * (i * 3 % 5) / 4, .1 * math.sin(a))], [.26, .03], 4)
        onto(True)
        ks = np.linspace(kb, 1, 6)
    hull.tube([ring(k) for k in ks], [thick(k) for k in ks], 9, up=(0, 0, 1), s=.09)
    for k in (.12, .3, .47, .64, .8):
        y = base + h * k; rr = r * (1 - .62 * k) + .13
        iron.loft([[(rr * math.cos(a), y + d, z + rake * h * k + rr * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 10)[:-1]] for d in (-.3, .3)], flip=True, capends=False)
    onto(False)
    return lambda y: V(0, y, z + rake * (y - base))
M1 = mast(-22, DECK, 58, 1.35, .035)
M2 = mast(4, DECK, 72, 1.55, .05, True)
M3 = mast(33.6 + 2.2, QUARTER, 44, 1.05, .07)

def yard(at, w, lift=.5):
    """A yard made of two long jaw bones lashed at the mast."""
    c = at + V(0, 0, -1.6)
    for sd in (1, -1):
        trim.tube(bez([c + V(-sd * 2.4, -.1, 0), c + V(sd * w * .3, .55 * lift, .1), c + V(sd * w * .7, 1.0 * lift, .35), c + V(sd * w, .7 * lift, .9)], 10), [.35, .55, .62, .6, .56, .5, .42, .34, .25, .12], 7, s=.07)
    for x in (-1.6, -.5, .5, 1.6):
        rope.tube([(x + c[0], c[1] - .75, c[2]), (x + c[0], c[1] + .1, c[2] + .8), (x + c[0], c[1] + .8, c[2])], .16, 4)
    return c

def sail(name, at, wt, wb, h, belly, opens, u0=0.0, emblem=False):
    """One sail hung from its yard. Its pivot is the yard, so setting it is only a scale in Y (drop) and Z (belly)."""
    m = Mesh(name, "canvas", 60)
    onto("Main" in name); c = yard(at, max(wt, 4) * 1.08); onto(False)
    m.pivot = c + V(0, -.5, -.35)
    n, k = 11, 9
    rows = []
    for i in range(k):
        v_ = i / (k - 1); row = []
        w = wt + (wb - wt) * v_
        for j in range(n):
            a = -1 + 2 * j / (n - 1)
            foot = 1.0 - .10 * (1 - a * a) * v_ ** 3  # the foot is cut hollow
            sag = belly * (1 - a * a * .82) * math.sin(min(1, v_ * 1.02) * math.pi * .86) ** .8
            crease = .22 * math.sin(a * 14 + v_ * 3) * (1 - v_) ** 1.5
            row.append(m.pivot + V(a * w * (1 - .035 * math.sin(v_ * math.pi)), -h * v_ * foot + .7 * (abs(a) ** 2) * (1 - v_) * .6, -sag + crease))
        rows.append(row)
    U = lambda i, j: (j / (n - 1) * (.98) + .01, 1 - (i / (k - 1)) * .98 - .01)
    m.quadgrid(rows, U)
    sails.append(dict(mesh=m, name=name, opens=opens, height=h, belly=belly, width=wt))
    if emblem:  # the mark on both faces of the cloth, hair's breadth off it, same outline so that it is set and furled by the same numbers
        e = Mesh("Mark" + name[4:], "emblem", 60); e.pivot = m.pivot.copy(); sails[-1]["mark"] = e
        for d in (-.09, .09): e.quadgrid([[p + V(0, 0, d) for p in r] for r in rows], U, flip=d > 0)
    # the same canvas rolled on the yard, for the furled ship
    f = Mesh("Furled" + name[4:], "canvas", 50)
    f.pivot = m.pivot.copy()
    pts = [m.pivot + V(x * wt, .1 - .5 * abs(math.sin(x * 7)), -.2) for x in np.linspace(-1, 1, 15)]
    f.tube(pts, [.35 + .55 * abs(math.cos(x * 7)) * (1 - .4 * x * x) for x in np.linspace(-1, 1, 15)], 7, s=.06)
    sails[-1]["furled"] = f
sail("SailForeTop", M1(58), 9.4, 12.2, 17, 4.4, (0.0, .34))
sail("SailForeCourse", M1(38.5), 13.0, 14.4, 19, 5.4, (.36, .67))
sail("SailMainTop", M2(68), 10.4, 13.6, 20, 5.0, (0.0, .34))
sail("SailMainCourse", M2(45.5), 14.6, 16.0, 23, 6.6, (.67, 1.0), emblem=not OAK)
sail("SailMainGallant", M2(78), 6.2, 9.0, 8.6, 2.4, (.67, .95))
sail("SailMizzenTop", M3(54), 7.0, 9.6, 14.5, 3.4, (.38, .67))
# forward sails: two fins stretched on the stays between skull and foremast
def fin(name, a, b_, c, opens):
    m = Mesh(name, "canvas", 60); a, b_, c = V(*a), V(*b_), V(*c); m.pivot = a.copy()
    rows = []
    for i in range(7):
        p, q = a + (b_ - a) * i / 6, a + (c - a) * i / 6
        rows.append([p + (q - p) * j / 4 + V(1.7 * math.sin(j / 4 * math.pi) * math.sin(i / 6 * math.pi * .8 + .3) * (i > 0), 0, 0) for j in range(5)])
    m.quadgrid(rows, lambda i, j: (i / 6 * .9 + .05, j / 4 * .9 + .05))
    sails.append(dict(mesh=m, name=name, opens=opens, height=float(b_[1] - a[1]), belly=1.7, width=0))
fin("SailJib", (0, 18.6, -52.5), (0, 55, -25.0), (0, 24, -27.0), (.34, .62))

def line(a, b_, r=.13, sag=0.0, n=2, mesh=None):
    a, b_, mesh = V(*a), V(*b_), mesh or rope
    mesh.tube([a + (b_ - a) * k + V(0, -sag * 4 * k * (1 - k), 0) for k in np.linspace(0, 1, n)], r, 3, cap=False)
for at, foot, top in ((M1, -22, 44), (M2, 4, 52), (M3, 35.8, 46)):
    onto(at is M2)
    for sd in (1, -1):
        feet = []
        for i in range(5):
            z = foot + 1.6 + i * 1.9
            s_ = z / HALF
            y = rail(s_) if foot < 30 else castle(min(1, s_)) + .1
            x = sd * (inside(min(z, 45), 11) + (.7 if foot < 30 else -1.0))
            p, q = V(x, y, z), at(top) + V(sd * .7, 0, .2)
            line(p, q, .15); feet.append((p, q))
            FIXED[2].box(p + V(0, .1, 0), (.55, .8, .55))  # the irons stay on the rail
        for k in np.linspace(.06, .92, 17):  # the ladder steps: sailors and players climb here
            a, b_ = [f[0] + (f[1] - f[0]) * k for f in (feet[0], feet[-1])]
            line(a, b_, .085)
for a, b_ in (((0, 12.6, -66), M1(65)), ((0, 18.6, -51.5), M1(54)), ((0, DECK + 2, -21), M2(62)), ((0, FORE, -30), M2(50)), (M1(63), M2(78)), ((0, DECK + 2, 6), M3(56))):
    onto(any(np.allclose(b_, M2(y)) for y in (62, 50, 78))); line(a, b_, .16, .8, 5)
for at, w, y in ((M1, 14.0, 38.5), (M1, 10, 58), (M2, 15.7, 45.5), (M2, 11.2, 68), (M2, 6.7, 78), (M3, 7.6, 54)):
    onto(at is M2)
    for sd in (1, -1):
        line(at(y) + V(sd * w, .4, -.9), at(y + (9 if y < 60 else 1.8)) + V(0, 0, 0), .1)
        z = at(y)[2] + 17 if at is not M3 else 40.0  # the brace comes down to the rail
        line(at(y) + V(sd * w, .4, -.9), V(sd * inside(z, 11), (rail(z / HALF) if z < 24 else castle(z / HALF)) + .2, z), .1, 1.4, 5)
# crow's nest: a ring of ribs
onto(True)
for a in np.linspace(0, 2 * math.pi, 9)[:-1]:
    c = M2(53.5); d = V(math.cos(a), 0, math.sin(a))
    trim.tube([c + d * 1.2, c + d * 2.9 + V(0, .9, 0), c + d * 2.7 + V(0, 3.6, 0)], [.3, .3, .1], 5)
hull.loft([[M2(53.5) + V(r * math.cos(a), dy, r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 11)[:-1]] for r, dy in ((2.6, -.2), (2.8, .3))], flip=True)
onto(False)
# pennant
pen = Mesh("Pennant", "canvas", 60); pen.pivot = M2(80) + V(0, 0, .3)
pen.quadgrid([[pen.pivot + V(.5 * math.sin(i * 1.1), (1 - i / 7) * (1 if j else -1) * 1.0 - i * .1, i * 1.6) for j in range(2)] for i in range(8)], lambda i, j: (i * .1, .4 + j * .1))

# ------------------------------------------------------------------ rib bow (one mesh, used for every place in the broadside)
bow = Mesh("RibBow", "wood_deck" if OAK else "bone", 50); stock = Mesh("RibBowStock", "wood_hull", 20); bolt = Mesh("Bolt", "iron", 20)
# looks along -X in its own space here: muzzle at -X
stock.box((.6, 0, 0), (6.4, .8, .9)); stock.box((2.6, -.8, 0), (1.6, 1.2, .7))
for sd in (1, -1):
    bow.tube(bez([(-1.8, 0, sd * .3), (-2.5, .1, sd * 1.2), (-2.0, .15, sd * 2.15), (-.8, .15, sd * 2.7)], 9), [.62, .58, .55, .5, .44, .38, .3, .22, .1], 7, up=(0, 1, 0))
    stock.tube([(-.8, .15, sd * 2.65), (1.6, .3, 0)], .1, 3, cap=False)
bolt.tube([(-4.6, .5, 0), (-3.9, .5, 0), (-3.3, .5, 0)], [.02, .42, .2], 5); bolt.tube([(-3.4, .5, 0), (1.4, .5, 0)], .17, 5)
for a in (0, 2.09, 4.19):
    bolt.box((1.0, .5 + .4 * math.cos(a), .4 * math.sin(a)), (1.2, .06 + .5 * abs(math.cos(a)), .06 + .5 * abs(math.sin(a))))
# ports: dark openings with frames, lids lifted
ports = [float(z) for z in np.linspace(-20, 20, 6)]
def port_side(z, y=5.6):
    return inside(z, y)
for z in ports:
    for sd in (1, -1):
        x = port_side(z)
        iron.box((sd * (x + .12), 5.7, z), (.5, 3.2, 4.4))
        for dz in (-2.35, 2.35): hull.box((sd * (x + .3), 5.7, z + dz), (.8, 3.9, .5))
        for dy in (-1.8, 1.8): hull.box((sd * (x + .3), 5.7 + dy, z), (.8, .5, 5.1))
        hull.box((sd * (x + 1.65), 8.35, z), (2.9, .3, 4.3), rotz(sd * .42))

# ------------------------------------------------------------------ textures: hand painted feel, quiet, 512
from PIL import Image, ImageFilter
def noise(n, cell, seed, stretch=(1, 1)):
    r = np.random.default_rng(seed)
    gx, gy = max(1, int(n / cell / stretch[0])), max(1, int(n / cell / stretch[1]))
    g = r.random((gy, gx)); g = np.pad(g, ((0, 1), (0, 1)), mode="wrap")
    y, x = np.mgrid[0:n, 0:n]; fx, fy = x / n * gx, y / n * gy
    i, j = fx.astype(int), fy.astype(int); a, b_ = fx - i, fy - j
    a, b_ = a * a * (3 - 2 * a), b_ * b_ * (3 - 2 * b_)
    return g[j, i] * (1 - a) * (1 - b_) + g[j, i + 1] * a * (1 - b_) + g[j + 1, i] * (1 - a) * b_ + g[j + 1, i + 1] * a * b_
def save(name, rgb): Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/tex/{name}.png")
def mix(a, b_, k): return np.array(a)[None, None] * (1 - k[..., None]) + np.array(b_)[None, None] * k[..., None]
N = 512
yy, xx = np.mgrid[0:N, 0:N] / N
def wood(seed, dark, light, boards, along="x", gap=.05, wear=.35, worn=None):
    u, v_ = (xx, yy) if along == "x" else (yy, xx)
    st = (9, .55) if along == "x" else (.55, 9)
    k = np.floor(v_ * boards).astype(int); fr = v_ * boards - k
    tone = np.random.default_rng(seed).random(boards)[k % boards]
    grain = noise(N, 9, seed + 1, st) * .55 + noise(N, 4, seed + 2, st) * .45
    blot = noise(N, 90, seed + 3)
    t = .30 * tone + .42 * grain + .28 * blot
    c = mix(dark, light, np.clip((t - .2) * 1.35, 0, 1))
    edge = np.minimum(fr, 1 - fr)
    c *= (1 - .62 * np.exp(-(edge / gap) ** 2))[..., None]
    if worn is not None:
        w = np.clip((noise(N, 40, seed + 5, st) - (1 - wear)) * 4, 0, 1) * np.clip(edge * 6, 0, 1)
        c = c * (1 - w[..., None]) + np.array(worn) * w[..., None]
    seam = np.zeros((N, N))
    rs = np.random.default_rng(seed + 9)
    for b_ in range(boards):
        u0 = rs.random(); d = np.abs((u - u0 + .5) % 1 - .5)
        seam = np.maximum(seam, (k == b_) * np.exp(-(d / .004) ** 2))
        for o in (-.012, .012):
            for f_ in (.25, .75):
                dd = np.hypot(((u - u0 - o + .5) % 1 - .5) * 1.0, (v_ * boards - b_ - f_) / boards)
                seam = np.maximum(seam, np.exp(-(dd / .005) ** 2))
    return c * (1 - .6 * seam[..., None])
if OAK: save("wood_hull", wood(11, (.255, .215, .175), (.56, .49, .405), 4, wear=.32, worn=(.66, .60, .52)))
else: save("wood_hull", wood(11, (.135, .105, .095), (.375, .295, .245), 4, wear=.32, worn=(.46, .40, .345)))
save("wood_deck", wood(23, (.245, .195, .150), (.56, .47, .365), 8, along="y", gap=.06, wear=.36, worn=(.66, .60, .50)))
g = noise(N, 14, 31, (4, .8)) * .5 + noise(N, 60, 32) * .5
c = mix((.455, .44, .405), (.80, .785, .745), np.clip(g * 1.5 - .25, 0, 1))
cr = np.abs(noise(N, 34, 33, (3.0, .8)) - .5); c *= (1 - .42 * np.exp(-(cr / .012) ** 2))[..., None]
pits = np.clip((noise(N, 7, 34) - .80) * 7, 0, 1); c *= (1 - .35 * pits[..., None]); save("bone", c)
g = noise(N, 20, 41) * .6 + noise(N, 5, 42) * .4
c = mix((.085, .088, .098), (.27, .27, .285), g); r_ = np.clip((noise(N, 30, 43) - .62) * 4, 0, 1); save("iron", c * (1 - r_[..., None] * .7) + np.array((.33, .18, .11)) * r_[..., None] * .7)
tw = .5 + .5 * np.sin((xx * 40 + yy * 6) * 2 * np.pi); save("rope", mix((.20, .16, .12), (.47, .40, .31), tw * .7 + .3 * noise(N, 20, 51)))
save("glow", mix((1.0, .62, .26), (1.0, .80, .46), noise(N, 90, 61)))
# sail cloth, undyed: the colour (wine for Siren's End) is laid on in the game, ShipConfig.Cloth, so no red picture is ever uploaded
W = 1024
yy2, xx2 = np.mgrid[0:W, 0:W] / W
def up(a): return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((W, W), Image.BICUBIC)) / 255.0
def darker(c, k): c *= (1 - k)[..., None]
line = lambda d, w: np.exp(-(d / w) ** 2)
def weave(pitch, turn=0.0):
    """Threads over and under: crossed, never one direction."""
    a, b_ = xx2 * math.cos(turn) + yy2 * math.sin(turn), yy2 * math.cos(turn) - xx2 * math.sin(turn)
    u, v_ = a * pitch, b_ * pitch; over = (np.floor(u) + np.floor(v_)) % 2
    return np.where(over > 0, np.sin((u % 1) * math.pi), np.sin((v_ % 1) * math.pi)) * (.82 + .18 * over)
broad, mid = up(noise(N, 190, 71)), up(noise(N, 70, 72))
cloth = np.clip(np.floor(xx2 * 6).astype(int), 0, 5); tone = np.array((.50, .62, .44, .58, .40, .56))[cloth]
c = mix((.52, .50, .465), (.86, .83, .765), np.clip(.50 * tone + .55 * broad + .20 * mid - .08, 0, 1))
darker(c, .20 * (1 - weave(128)))
for a, b_, w_ in ((.22, .16, .026), (-.16, .55, .030), (.10, .80, .022)): d = yy2 - a * (xx2 - .5) - b_ - .03 * (mid - .5); darker(c, .07 * line(d, w_)); c *= (1 + .06 * line(d + .04, w_))[..., None]  # soft folds from lying in the locker
def stitches(d, along, w=.0016, n=90): return line(d, w) * ((along * n % 1) < .55)
e = np.abs(xx2 * 6 - np.round(xx2 * 6)) / 6; darker(c, .34 * line(e, .0016)); darker(c, .10 * (e < .010))
for y0 in (.34, .67): darker(c, .28 * line(yy2 - y0, .0016)); darker(c, .09 * (np.abs(yy2 - y0) < .009))
sew = np.maximum(stitches(e - .0085, yy2), np.maximum(stitches(np.abs(yy2 - .34) - .0075, xx2), stitches(np.abs(yy2 - .67) - .0075, xx2)))
for px, py, w_ in ((.70, .73, .15), (.07, .09, .13)):  # square patches of another weave
    inn = (xx2 > px) & (xx2 < px + w_) & (yy2 > py) & (yy2 < py + w_); q = (mix((.60, .575, .53), (.78, .75, .69), broad) * (1 - .30 * (1 - weave(84, .12)))[..., None])
    c[inn] = q[inn]; ed = np.minimum.reduce([np.abs(xx2 - px), np.abs(xx2 - px - w_), np.abs(yy2 - py), np.abs(yy2 - py - w_)]); darker(c, .30 * line(ed, .002) * ((xx2 > px - .006) & (xx2 < px + w_ + .006) & (yy2 > py - .006) & (yy2 < py + w_ + .006)))
    sew = np.maximum(sew, inn * np.maximum(stitches(ed - .010, xx2 + yy2, .002, 60), 0))
c = c * (1 - .55 * sew[..., None]) + np.array((.93, .90, .84)) * .55 * sew[..., None]
hem = np.minimum.reduce([xx2, 1 - xx2, yy2, 1 - yy2]); darker(c, .16 * (hem < .030)); darker(c, .34 * line(hem - .030, .0018))
for k in range(12):  # rope eyelets along the head and the foot
    for y0 in (.016, .984): d = np.hypot(xx2 - (k + .5) / 12, yy2 - y0); darker(c, .80 * np.clip((.0055 - d) / .0015, 0, 1)); c += (np.array((.18, .15, .10)) * line(d - .0085, .0022)[..., None])
save("canvas", c)
if not OAK:  # the house mark, pale paint on nothing: a long beast of the sea from the side, in brush strokes
    from PIL import ImageDraw
    K = 2; im = Image.new("L", (W * K, W * K), 0); dr = ImageDraw.Draw(im); at = lambda p: ((.52 + (p[0] - .52) * .82) * W * K, (.42 + (p[1] - .46) * .82) * W * K)
    def curve(p, n=60):  # through the points
        p = [np.array(p[0])] + [np.array(q) for q in p] + [np.array(p[-1])]; out = []
        for i in range(1, len(p) - 2):
            for t in np.linspace(0, 1, n, endpoint=False): out.append(.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
        return out + [p[-2]]
    def stroke(p, r, ink=255):
        q = curve(p); k = np.interp(np.linspace(0, 1, len(q)), np.linspace(0, 1, len(r)), r)
        for a, r_ in zip(q, k): x, y = at(a); r_ *= .82; dr.ellipse((x - r_ * W * K, y - r_ * W * K, x + r_ * W * K, y + r_ * W * K), fill=ink)
    BACK = [(.315, .455), (.375, .405), (.46, .385), (.55, .425), (.62, .50), (.69, .545), (.765, .525), (.82, .455), (.845, .375)]
    stroke(BACK, (.030, .041, .046, .041, .033, .026, .018, .010, .005))
    stroke([(.33, .44), (.25, .432), (.18, .440), (.125, .475)], (.036, .026, .015, .004)); stroke([(.335, .475), (.265, .512), (.20, .540), (.155, .545)], (.024, .015, .009, .004))  # upper and lower jaw, open
    for x, y in ((.165, .468), (.195, .466), (.225, .464), (.255, .465)): stroke([(x, y - .008), (x + .004, y + .013)], (.0055, .0012))  # teeth
    stroke([(.845, .38), (.815, .325), (.765, .310)], (.006, .015, .002)); stroke([(.845, .38), (.88, .335), (.925, .335)], (.006, .015, .002))  # the fluke
    for a, b_, c_, r_ in (((.375, .39), (.385, .335), (.430, .315), .012), ((.455, .37), (.475, .310), (.525, .300), .014), ((.545, .405), (.575, .355), (.62, .350), .011), ((.625, .48), (.66, .440), (.70, .445), .008)): stroke([a, b_, c_], (r_ * 1.4, r_, .002))  # a torn crest along the back
    stroke([(.35, .455), (.45, .438), (.55, .478), (.64, .552), (.73, .562)], (.001, .0045, .005, .004, .001), 0)  # light along the belly
    stroke([(.405, .45), (.425, .545), (.50, .615)], (.018, .019, .002)); stroke([(.62, .53), (.635, .59), (.685, .625)], (.012, .011, .002))  # fins
    stroke([(.285, .434), (.297, .437)], (.0045, .0065), 0)  # the eye
    mk = np.asarray(im.resize((W, W), Image.LANCZOS)) / 255.0
    dry = up(noise(N, 5, 73, (9, .6))) * .6 + up(noise(N, 40, 74)) * .4  # the bristles leave the cloth bare here and there
    mk = np.clip(mk * 1.15 - np.clip((dry - .52) * 3.2, 0, .85) * .85, 0, 1)
    rgba = np.dstack([np.broadcast_to(np.array((.84, .78, .66)), (W, W, 3)) * (.90 + .10 * broad)[..., None], mk])
    Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), "RGBA").save(f"{OUT}/tex/emblem.png")

# ------------------------------------------------------------------ fitted parts (CompanyData.Parts and the leviathans' ten): one mesh each, written to their own file
# All share the bone or iron picture and get their colour from the vertices, so they need no uploads of their own.
fits = []
def fit(id, tint, tex="bone", smooth=40):
    m = Mesh("Fit_" + id, tex, smooth); m.tint = tint; fits.append(m); return m
def skin(m, u0, u1, s0, s1, out, cols=36, rows=5, edge=0.0, seed=1):
    """A sheet laid on the hull between two strake heights; edge: how unevenly it is cut."""
    q = np.random.default_rng(seed)
    for side in (1, -1):
        cut = q.random(cols) * edge
        g = [[(side * (hullpoint(s, u0 + (u1 - u0) * k / (rows - 1) + (cut[j] if k == 0 else 0))[0] + (out if 0 < k < rows - 1 else .12)), *hullpoint(s, u0 + (u1 - u0) * k / (rows - 1) + (cut[j] if k == 0 else 0))[1:])
              for j, s in enumerate(np.linspace(s0, s1, cols))] for k in range(rows)]
        n0 = len(m.f); m.quadgrid(g, lambda i, j: (j * .12, i * .2)); m.facing(n0, lambda p, side=side: (side, 0, 0))
def oval(m, c, r, n, out, depth=.35, k=12, face=None):
    """A domed plate at c, standing on the normal n."""
    n = V(*n) / np.linalg.norm(n); a = np.cross(n, V(0, 1, 0)); a /= np.linalg.norm(a) + 1e-9; b = np.cross(a, n); c = V(*c) + n * out
    m.loft([[c + n * d + a * r[0] * w * math.cos(t) + b * r[1] * w * math.sin(t) for t in np.linspace(0, 2 * math.pi, k + 1)[:-1]] for d, w in ((-.3, 1.0), (depth * .55, .9), (depth * .92, .5), (depth, .06))])
def side_at(s, u, side):
    p, q = V(*hullpoint(s, u)), V(*hullpoint(s, u + .03)); r = V(*hullpoint(s + .02, u))
    n = np.cross(r - p, q - p); n = n if n[0] > 0 else -n
    return V(side * p[0], p[1], p[2]), V(side * n[0], n[1], n[2])
def bell(m, frame, c, k):
    c = V(*c); leg = (FORE - c[1]) / k
    prof = [(0, .05), (.05, .5), (-.35, .72), (-1.1, .84), (-1.7, 1.08), (-2.0, 1.36), (-2.15, 1.4), (-2.05, 1.2)]
    m.loft([[c + V(r * k * math.cos(a), y * k, r * k * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)[:-1]] for y, r in prof])
    m.tube([c + V(0, -1.2 * k, 0), c + V(0, -2.5 * k, 0)], [.12 * k, .28 * k], 6, up=(1, 0, 0))
    for sd in (1, -1):
        frame.tube(bez([c + V(sd * 2.1 * k, leg * k, 0), c + V(sd * 2.0 * k, -1.6 * k, 0), c + V(sd * 1.2 * k, .2 * k, 0), c + V(0, .55 * k, 0)], 8), [.34 * k, .3 * k, .28 * k, .26 * k, .24 * k, .22 * k, .22 * k, .24 * k], 6, up=(0, 0, 1))
def lamp_at(id, tint, shape, light):
    """A deep-water lantern on an iron arm over the prow; its light is a mesh of its own."""
    m = fit(id, tint, "iron" if shape == "cage" else "bone", 30); g = fit(id + "Light", light, "glow", 20)
    # the arm stands on the snout (the oak's bowsprit), banded to it, passes the forestay on one side and holds the lamp out ahead of her
    foot, c = V(1.0, 18.4, -60.5) if OAK else V(1.0, 12.4, -61.5), V(0, 19, -74)
    m.tube(bez([foot, foot + V(1.6, 9.5, -1.5), c + V(.9, 9.6, 5), c + V(0, 4.2, 0)], 11), [.72, .62, .56, .5, .46, .42, .38, .35, .32, .28, .24], 6, up=(1, 0, 0))
    m.tube([foot + V(-.4, -.9, 0), foot + V(0, 1.6, -.1)], [1.05, .85], 6, up=(1, 0, 0))
    for z in (foot[2] - .9, foot[2] + .9): m.loft([ring(z - .35, foot[1] - (.55 if OAK else .9), 1.25 if OAK else 2.2, 1.25 if OAK else 1.75, 10, 1), ring(z + .35, foot[1] - (.5 if OAK else .8), 1.25 if OAK else 2.35, 1.25 if OAK else 1.9, 10, 1)])
    ringv = lambda y, r, n=8: [c + V(r * math.cos(a), y, r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, n + 1)[:-1]]
    m.loft([ringv(2.6, 1.7), ringv(3.3, 1.5), ringv(4.2, .3)]); m.loft([ringv(-2.0, 1.0), ringv(-1.5, 1.5)])
    g.loft([ringv(-1.5, 1.0), ringv(.4, 1.25), ringv(2.6, 1.05)])
    if shape == "cage":
        for a in np.arange(0, 2 * math.pi - .01, math.pi / 3): d = V(math.cos(a), 0, math.sin(a)); m.tube([c + d * 1.4 + V(0, -1.6, 0), c + d * 1.75 + V(0, .5, 0), c + d * 1.5 + V(0, 2.7, 0)], .15, 5, up=(0, 0, 1) if abs(d[2]) < .7 else (1, 0, 0))
    elif shape == "panes":
        for a in np.arange(0, 2 * math.pi - .01, math.pi / 2): d = V(math.cos(a), 0, math.sin(a)); oval(m, c + d * 1.35 + V(0, .5, 0), (.55, 1.9), d, .1, .25, 10)
    else:
        for i in range(5): m.loft([ringv(-1.7 + i * .95, 1.75 - .12 * i, 10), ringv(-1.5 + i * .95, 1.95 - .12 * i, 10), ringv(-1.3 + i * .95, 1.7 - .12 * i, 10)])
def tusk(m, path, radii, sides, rough=0.0):
    q = np.random.default_rng(4); P = bez(path, 16); r = np.interp(np.linspace(0, 1, 16), np.linspace(0, 1, len(radii)), radii)
    m.tube(P, list(r * (1 + rough * (q.random(16) - .5))), sides, 1.0 if not rough else .8, up=(1, 0, 0))
OLIVE = (.42, .49, .34)
if True:  # placed on the same lines for both hulls
    m = fit("IronBeak", (1.0, .97, .97), "iron", 30)
    if OAK: tusk(m, [(0, 2.0, -43), (0, 3.6, -52), (0, 5.6, -60)], [2.3, 1.9, .15], 4)
    else:
        m.loft([ring(z, y, w, h, 10, tp) for z, y, w, h, tp in ((-58.5, 12.35, 2.45, 1.75, .8), (-61, 12.1, 2.15, 1.6, .85), (-66, 12.2, 1.65, 1.35, .9), (-70, 12.9, 1.15, 1.0, 1), (-77.5, 14.6, .12, .12, 1))])
        for z, w, h in ((-59.6, 2.75, 2.0), (-64, 2.2, 1.7)): m.loft([ring(z - .45, 12.2, w, h, 10, .85), ring(z + .45, 12.2, w, h, 10, .85)])
    for id, tint, path, radii, rough in (("SilentTusk", (1.25, 1.27, 1.27), [(0, -1.5, -36), (0, 1.0, -52), (0, 4.6, -66), (0, 11.0, -80)], [2.6, 2.3, 1.5, .1], 0), ("StandingTooth", (.62, .62, .58), [(0, -.5, -35), (0, 2.6, -52), (0, 6.4, -66)], [3.4, 3.1, 2.4, .7], .3)):
        tusk(fit(id, tint, "bone", 50 if not rough else 15), path, radii, 9 if not rough else 6, rough)
        # an iron collar where it leaves the keel, two bands, and straps back along the stem
        b = fit(id + "Dark", (.34, .31, .31), "iron", 25); P = bez(path, 33); r_ = np.interp(np.linspace(0, 1, 33), np.linspace(0, 1, len(radii)), radii)
        for i, k, wide in ((12, 1.3, 1.5), (15, 1.2, .8), (18, 1.17, .7)):
            u_ = P[i + 1] - P[i]; u_ /= np.linalg.norm(u_); b.tube([P[i] - u_ * wide * .5, P[i] + u_ * wide * .5], [r_[i] * k] * 2, 12, up=(1, 0, 0))
        for side in (1, -1):
            b.tube([P[12] + V(side * r_[12] * 1.1, 0, 0), *[V(side * (hullpoint(z / HALF, u)[0] + .35), *hullpoint(z / HALF, u)[1:]) for z, u in ((-42, .30), (-37, .32), (-31, .33))]], .75, 4, .45, up=(0, 1, 0), twist=math.pi / 4)
    m = fit("PaintedEyes", (1.2, 1.18, 1.1)); p = fit("PaintedEyesDark", (.2, .13, .13))
    for side in (1, -1):
        c, n = side_at(-.655, .76, side); oval(m, c, (2.35, 1.5), n, .5, .12, 16); oval(p, c, (.95, 1.1), n, .75, .12, 12)
    # it bites into the brow of the Jaeger, lashed down; on the oak it hangs under the bowsprit, against the stem
    m = fit("DrakeSkull", (.92, .88, .76), "bone", 45); skull0 = 0
    z0, y0 = (-53, 12.6) if OAK else (-49.5, 19.3)
    m.loft([ring(z0 + dz, y0 + dy, w, h, 10, 1.0) for dz, dy, w, h in ((3, .6, 1.5, 1.2), (.5, .9, 2.3, 1.7), (-2.5, .5, 1.9, 1.3), (-6, -.4, 1.15, .8), (-9, -.7, .75, .6), (-10.4, -.9, .3, .3))])
    for side in (1, -1):
        m.tube(bez([(side * 1.6, y0 + 1.7, z0 + 1), (side * 3.4, y0 + 3.6, z0 + 3), (side * 4.2, y0 + 5.2, z0 + 7.5), (side * 3.4, y0 + 6.6, z0 + 11)], 9), [.8, .72, .64, .55, .46, .36, .26, .16, .05], 6)
        m.tube(bez([(side * 2.0, y0 + .1, z0 + 2), (side * 3.6, y0 + .3, z0 + 5), (side * 4.0, y0 + 1.0, z0 + 8)], 6), [.55, .48, .38, .28, .16, .04], 5)
        m.tube([(side * 1.9, y0 - .6, z0), (side * 1.2, y0 - 2.0, z0 - 4.5), (side * .3, y0 - 2.0, z0 - 9.5)], [.5, .4, .15], 5)
        for i in range(5): m.tube([(side * (1.05 - .1 * i), y0 - 1.0, z0 - 4.6 - i * 1.05), (side * (1.0 - .1 * i), y0 - 1.9, z0 - 4.9 - i * 1.05)], [.2, .02], 4)
    if not OAK:  # down along the slope of the brow
        turn = rotx(-math.radians(23)); at = V(0, y0, z0); m.v = [at + turn @ (V(*q_) - at) for q_ in m.v]
    m = fit("DrakeSkullDark", (.30, .27, .27), "iron", 25)
    for z, y, w, h in ((-46.6, 15.7, 5.2, 5.6), (-53.6, 13.9, 3.4, 2.7)) if not OAK else ((-54.5, 14.0, 2.6, 3.6),): m.loft([ring(z - .45, y, w, h, 12, 1), ring(z + .45, y + (.4 if not OAK else 0), w, h, 12, 1)])
    m = fit("WreckBell", (.50, .45, .33)); bell(m, m, (0, FORE + 5.4, -37.0), 1.25)
    m = fit("DrownedBell", (.44, .43, .33)); bell(m, m, (0, FORE + 11.0, -36.5), 1.9)
    q = np.random.default_rng(9)
    for i in range(16): a, y = q.random() * 6.28, -q.random() * 1.6 - .3; oval(m, V(0, FORE + 11.0, -36.5) + V(math.cos(a) * 1.6, y * 1.9, math.sin(a) * 1.6), (.35 + .3 * q.random(),) * 2, (math.cos(a), .1, math.sin(a)), .05, .35, 6)
    m = fit("IronStrakes", (1.1, 1.05, 1.03), "iron", 25)
    for side in (1, -1):
        for u in (.40, .50, .80):
            m.tube([(side * (hullpoint(s, u)[0] + .42), *hullpoint(s, u)[1:]) for s in np.linspace(-.93, .93, 34)], .62, 4, .45, up=(0, 1, 0), twist=math.pi / 4)
        for z in (-29, -24, -16, -8, 0, 8, 16, 24, 32):
            m.tube([(side * (hullpoint(z / HALF, u)[0] + .5), hullpoint(z / HALF, u)[1], z) for u in np.linspace(.38, .97, 7)], .55, 4, .5, up=(side, 0, 0), twist=math.pi / 4)
    skin(fit("CopperSheath", (.86, .50, .30)), .08, .50, -.9, .95, .40, 40, 6)
    m = fit("HidePlating", OLIVE); skin(m, .26, .545, -.93, .95, .55, 44, 5, .05, 2); skin(m, .83, .955, -.90, .9, .50, 44, 4, .03, 3)
    # shells laid like slates: each hangs from its hinge, the lower edge stands off the hull and covers the hinges of the row below
    m = fit("ShoreShellPlating", (.70, .71, .70), "bone", 20); pale = fit("ShoreShellPlatingEdge", (1.12, 1.10, 1.02), "bone", 20); q = np.random.default_rng(6)
    for side in (1, -1):
        for u0, rows in ((.27, 3), (.80, 2)):
            for row in range(rows):  # from below, so that each covers the one under it
                u, n_ = u0 + row * .095, 15
                for j in range(n_ + row % 2):
                    s_ = -.88 + 1.78 * (j + (0 if row % 2 else .5)) / n_
                    if abs(s_) > .93: continue
                    p, n = side_at(s_, u + .095, side); al = V(*side_at(s_ + .02, u + .095, side)[0]) - p; al /= np.linalg.norm(al); n /= np.linalg.norm(n)
                    dn = V(*side_at(s_, u, side)[0]) - p; dn /= np.linalg.norm(dn); w, l, k_ = 3.5, 3.5 + .5 * q.random(), 8
                    fan = lambda f, lift: [p + n * (lift + (.16 if i % 2 else 0) * f) + (al * math.sin(t) * w * (f if f < .5 else .35 + .65 * f) + dn * (math.cos(t) * .5 + .5) * l * f) for i, t in enumerate(np.linspace(-1.75, 1.75, k_))]
                    a_, b_, e_, c_ = fan(.12, .30), fan(.62, .62), fan(.88, .69), fan(1.0, .72); d_ = [x - n * .34 for x in c_]
                    for part, rows_ in ((m, [a_, b_, e_]), (pale, [e_, d_])):
                        f0 = len(part.f); part.quadgrid(rows_, lambda i, j_: (j_ * .11, i * .16)); part.facing(f0, lambda p_, n=n: n)
    for id, tint, tex in (("ShodRudder", (1.0, .97, .97), "iron"), ("ShellRudder", (.86, .68, .54), "bone")):
        m = fit(id, tint, tex, 35); z = ztr(0) + 3.9
        m.box((0, -1.2, z), (1.15, 9.4, 4.6), s=.06)
        for y in (-5.2, -2.6, 0, 2.4): m.box((0, y, z), (1.6, .8, 5.6), s=.06)
        if tex == "bone":
            for side in (1, -1):
                for y in (-4.4, -1.4, 1.6): oval(m, (side * .6, y, z), (2.5, 1.7), (side, 0, 0), .1, 1.1, 10)
    line_ = lambda d: bez([(0, keel(s) - d, HALF * s) for s in (-.70, -.4, 0, .4, .8, .97)], 24)
    for id, tint, r, tex in (("DeepKeel", (.62, .47, .34), 1.0, "bone"), ("BogOakKeel", (.24, .20, .17), 1.15, "bone")): fit(id, tint, tex, 20).tube(line_(1.0), r, 4, .6, twist=math.pi / 4)
    for id, tint, r in (("CoilKeel", OLIVE, 1.5), ("WhirlKeel", (.60, .42, .42), 1.35)):
        m = fit(id, tint, "bone", 40); P = line_(1.0)
        for i in range(24): oval(m, P[i], (1.5 * r, .8 * r), (0, -1, .25), .1, 1.3 * r, 8)
        m.tube(P, r * .8, 6)
    lamp_at("RedLantern", (.9, .85, .85), "cage", (1.0, .16, .07)); lamp_at("SeamLantern", (.95, 1.12, 1.16), "panes", (.80, 1.35, 2.2)); lamp_at("DrownedLantern", (.98, .82, .62), "shell", (1.0, .95, .75))

# ------------------------------------------------------------------ export through Blender: shade baked in the vertices
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_factory_settings(use_empty=True)
solid = [hull, deck, bone, iron, mainmast, mainiron] + ([] if OAK else [mainyards])
allv, allf = [], []
for m in solid:
    b0 = len(allv); allv += [tuple(p) for p in m.v]; allf += [[i + b0 for i in f] for f in m.f]
tree = BVHTree.FromPolygons(allv, allf)
r2 = np.random.default_rng(3); dirs = r2.normal(size=(48, 3)); dirs /= np.linalg.norm(dirs, axis=1)[:, None]
mats, info = {}, dict(meshes={}, ports=ports, portx=[port_side(z) for z in ports], sails=[], total=0,
    mast=dict(pivot=[0, BREAK, round(float(M2(BREAK)[2]), 3)], falls=["MainMast", "MainYards", "MainIron", "MainRope", "Pennant", "SailMain*", "FurledMain*", "MarkMain*"]))
def material(tex):
    if tex in mats: return mats[tex]
    ma = bpy.data.materials.new(tex); ma.use_nodes = True; nt = ma.node_tree
    plain = dict(canvas="ship sail cloth grey", emblem="ship sail emblem sea beast", glow="ship lantern glow", iron="ship rusty iron").get(tex, "ship " + tex.replace("_", " "))  # the file name goes into the model and on to Roblox: say what it is
    os.makedirs(OUT + "/named", exist_ok=True); path = os.path.abspath(f"{OUT}/named/{plain}.png"); shutil.copy(f"{OUT}/tex/{tex}.png", path)
    im = nt.nodes.new("ShaderNodeTexImage"); im.image = bpy.data.images.load(path)
    nt.links.new(im.outputs[0], nt.nodes["Principled BSDF"].inputs["Base Color"]); mats[tex] = ma
    if tex == "emblem": nt.links.new(im.outputs[1], nt.nodes["Principled BSDF"].inputs["Alpha"])
    return ma
def export(m, bake=True, tex=None):
    # weld equal corners so rounded things shade round, split again by angle
    key, idx, vs = {}, [], []
    for p in m.v:
        k = tuple(np.round(p, 3))
        if k not in key: key[k] = len(vs); vs.append(p)
        idx.append(key[k])
    faces, uvs = [], []
    for f, uv in zip(m.f, m.uv):
        q = [idx[i] for i in f]
        keep = [i for i in range(len(q)) if q[i] != q[i - 1]]
        q, t = [q[i] for i in keep], [uv[i] for i in keep]
        if len(set(q)) == len(q) >= 3: faces.append(q); uvs.append(t)
    me = bpy.data.meshes.new(m.name); me.from_pydata([tuple(p - m.pivot) for p in vs], [], faces)
    lay = me.uv_layers.new(name="UVMap"); n = 0
    if len(me.polygons) != len(faces): raise SystemExit("lost faces in " + m.name)
    for po, t in zip(me.polygons, uvs):
        for li, uv in zip(po.loop_indices, t): lay.data[li].uv = uv
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); me.update()
    try: me.set_sharp_from_angle(angle=math.radians(m.smooth))
    except Exception: pass
    col = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
    for po in me.polygons:
        nn = Vector(po.normal)
        for li in po.loop_indices:
            sh = 1.0
            if bake:
                p = Vector(vs[me.loops[li].vertex_index]); c0 = Vector(np.mean([vs[i] for i in po.vertices], axis=0))
                o = p * .9 + c0 * .1 + nn * .12
                hit = tot = 0
                for d in dirs:
                    dv = Vector(d)
                    w = dv.dot(nn)
                    if w <= .05: continue
                    tot += w
                    if tree.ray_cast(o, dv, 9.0)[0] is not None: hit += w
                sh = 1 - .72 * (hit / max(tot, 1e-6)) ** 1.1
            t = getattr(m, "tint", (1, 1, 1))
            col.data[li].color_srgb = tuple(min(1, sh * k) for k in t) + (1,)
    ob = bpy.data.objects.new(m.name, me); ob.location = tuple(m.pivot); bpy.context.collection.objects.link(ob)
    me.materials.append(material(tex or m.tex))
    tris = sum(len(f) - 2 for f in faces); info["meshes"][m.name] = dict(tris=tris, pivot=[round(float(q), 3) for q in m.pivot]); info["total"] += tris
for m in solid:
    if m.f: export(m)
for m in (rope, mainrope, glow, lamp, pen, bow, stock, bolt): export(m, False)
for s_ in sails:
    export(s_["mesh"], False)
    if "mark" in s_: export(s_["mark"], False)
    if "furled" in s_: export(s_["furled"], False)
    info["sails"].append(dict(name=s_["name"], opens=s_["opens"], height=s_["height"], belly=s_["belly"], furled="furled" in s_))
json.dump(info, open(OUT + "/" + NAME + ".json", "w"), indent=1)
bpy.ops.export_scene.gltf(filepath=OUT + "/" + NAME + ".glb", export_format="GLB", export_yup=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
hulltotal = info["total"]
for ob in list(bpy.context.collection.objects): bpy.data.objects.remove(ob)
for m in fits: export(m, not m.name.endswith("Light"))
json.dump({m.name: info["meshes"][m.name]["tris"] for m in fits}, open(OUT + "/" + NAME + "-fits.json", "w"), indent=1)
bpy.ops.export_scene.gltf(filepath=OUT + "/" + NAME + "-fits.glb", export_format="GLB", export_yup=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print({m.name: info["meshes"][m.name]["tris"] for m in fits})
print(hulltotal, {k: v["tris"] for k, v in info["meshes"].items()})
