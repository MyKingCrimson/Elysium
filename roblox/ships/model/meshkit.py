"""Purpose: the shipwright's bench: triangles, tubes, lofts and smooth curves every ship model is built from.
Dependencies: numpy.
Public: V, Mesh (quadgrid, poly, box, tube, loft, facing, outward), rotx, roty, rotz, bez, rng.
"""
import math
import numpy as np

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
        self.shell(rings, lambda i, j: (lens[i] * s, j / sides * max(1, round(np.max(radii) * 6.28 * s * 2))), (lambda r: [(0.5 + 0.2 * math.cos(k), 0.5 + 0.2 * math.sin(k)) for k in range(sides)]) if cap else None)

    def shell(self, rings, uv, caps=None):
        """Rings of points joined to a closed skin that looks outwards all along, however it bends. caps(ring, i) -> uvs, or None for open ends."""
        n0 = len(self.f)
        self.quadgrid(rings, uv, closed=True)
        mids = [np.mean(r, axis=0) for r in rings]
        k = len(rings[0])
        def turn(fs, want):
            tot = 0.0
            for f in fs:
                p = [self.v[i] for i in self.f[f]]
                for i in range(1, len(p) - 1):
                    tot += np.dot(np.cross(p[i] - p[0], p[i + 1] - p[0]), want(f, p))
            if tot < 0:
                for f in fs: self.f[f], self.uv[f] = self.f[f][::-1], self.uv[f][::-1]
        turn(range(n0, len(self.f)), lambda f, p: np.mean(p, axis=0) - (mids[(f - n0) // k] + mids[(f - n0) // k + 1]) / 2)
        if caps:
            for a, b in ((0, 1), (-1, -2)):
                self.poly(rings[a], caps(rings[a]))
                turn([len(self.f) - 1], lambda f, p: mids[a] - mids[b])

    def loft(self, rings, s=0.08, capends=True, flip=False):
        n = len(rings[0])
        self.shell(rings, lambda i, j: (i * s * 3, j / n * 2), (lambda r: [(0.5, 0.5)] * n) if capends else None)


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
