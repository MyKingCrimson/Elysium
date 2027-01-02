"""Clay: solid shapes that flow into each other, for what a lathe or a tube can't make (the giant hands, the beasts).
Needs numpy, scikit-image and Blender's bpy (to thin the skin). Same space as kit.py: x right, y up, z back.
Public: Clay(lo, hi, step).{cone, chain, ball, slab, crease, at, open, hit, skin}, curve."""
import numpy as np
from kit import Mesh, thin


def curve(P, n):
    """A smooth path through rows of any width."""
    P = np.asarray(P, float); k = len(P) - 1; Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); u = np.linspace(0, k, n); i = np.minimum(u.astype(int), k - 1); f = (u - i)[:, None]
    a, b, c, d = Q[i], Q[i + 1], Q[i + 2], Q[i + 3]; return .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)


class Clay:
    def __init__(self, lo, hi, step):
        self.lo = np.array(lo, float); self.h = step; self.X = np.stack(np.meshgrid(*[np.arange(a, b, step, dtype="f") for a, b in zip(lo, hi)], indexing="ij"), -1); self.F = np.full(self.X.shape[:3], 9., "f")

    def mix(self, d, k, cut=False):
        if cut: d = -d
        h = np.maximum(k - np.abs(self.F - d), 0) / k; self.F = np.maximum(self.F, d) + h * h * k * .25 if cut else np.minimum(self.F, d) - h * h * k * .25

    def cone(self, a, b, ra, rb, k=.5, cut=False, squash=(1, 1, 1)):
        q = np.array(squash, "f"); a, b = np.array(a, "f") / q, np.array(b, "f") / q; r = max(ra, rb) * max(squash) + k + self.h * 3; lo = np.minimum(a, b) * q - r; hi = np.maximum(a, b) * q + r
        w = tuple(slice(max(0, int((l - o) / self.h)), max(0, int((u - o) / self.h) + 2)) for l, u, o in zip(lo, hi, self.lo)); X = self.X[w] / q  # only the part of the clay it can touch
        if not X.size: return
        d = b - a; t = np.clip((X - a) @ d / max(d @ d, 1e-9), 0, 1); keep = self.F; self.F = keep[w]; self.mix((np.linalg.norm(X - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)) * min(squash), k, cut); keep[w] = self.F; self.F = keep

    def chain(self, rows, k=.5, cut=False, squash=(1, 1, 1)):
        for p, q in zip(rows[:-1], rows[1:]): self.cone(p[:3], q[:3], p[3], q[3], k, cut, squash)

    def ball(self, c, r, k=.5, R=None, cut=False):
        X = self.X - np.array(c, "f"); X = X if R is None else X @ np.asarray(R, "f"); r = np.array(r, "f") * np.ones(3, "f"); q = np.linalg.norm(X / r, axis=-1); self.mix((q - 1) * r.min() * np.minimum(1, .6 + .4 * q), k, cut)

    def slab(self, c, half, round_, k=.5, R=None, cut=False):
        X = self.X - np.array(c, "f"); X = X if R is None else X @ np.asarray(R, "f"); q = np.abs(X) - np.array(half, "f"); self.mix(np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - round_, k, cut)

    def at(self, p):
        from scipy.ndimage import map_coordinates
        return map_coordinates(self.F, ((np.asarray(p) - self.lo) / self.h).reshape(-1, 3).T, order=1, mode="nearest").reshape(np.shape(p)[:-1])

    def open(self, p, n, reach=(.35, .9, 2.0)):
        """1 = free water in front of the skin, 0 = deep in a fold."""
        return 1 - np.clip(sum(np.clip((d - self.at(p + n * d)) / d, 0, 1.4) * w for d, w in zip(reach, (.30, .36, .34))), 0, 1)

    def hit(self, o, d):
        """Where a line from inside leaves the skin, and which way the skin looks there."""
        o, d = np.asarray(o, float), np.asarray(d, float); d = d / np.linalg.norm(d); t = np.arange(0, 60, self.h * .4); f = self.at(o + d * t[:, None]); p = o + d * t[int(np.argmax(f > 0))]; e = np.eye(3) * self.h; n = np.array([self.at(p + q) - self.at(p - q) for q in e]); return p, n / np.linalg.norm(n)

    def skin(self, faces, mat="stone", smooth=True):
        from skimage.measure import marching_cubes
        v, f, _, _ = marching_cubes(self.F, 0.); v = v * self.h + self.lo; T = v[f]
        if np.einsum("ij,ij->", T[:, 0] - v.mean(0), np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])) < 0: T = T[:, ::-1]
        m = Mesh(T, mat=mat, smooth=True); m = thin(m, faces / m.tris) if faces < m.tris else m; return Mesh(m.P, mat=mat, smooth=smooth)
