"""Things worn on the face, each from a people, a city or an order in the sourcebook.

Purpose: the register of face accessories and their shapes. Dependencies: the hair kit (../hair/kit.py), numpy.
API: WEARS[name] = { label, place, line, where, fn }, build(name) -> Piece (one mesh per material), PAINT (colour, roughness, metal, clear).
     objects(name, render) -> Blender objects for the previews.

Space: the hair's (studs round the centre of a 1.2-stud head, -y the face; eyes at x +-.225, z .064, mouth at z -.30).
Everything keeps at least LIFT off the skin, lies under a helm's face opening or is hidden with it, and stays under MAX_TRIS.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hair"))
from kit import at, normal, spline  # noqa: E402

MAX_TRIS = 1600
SHARP = 32
LIFT = .012
EYE = (22.0, .064)  # azimuth and height of the character's left eye
# name: colour, roughness, metal, how clear
PAINT = {
    "gold": ("#c09a4a", .34, .85, 0), "oldgold": ("#96763a", .42, .8, 0), "silver": ("#b9bcc0", .32, .85, 0), "iron": ("#3b3a3e", .45, .75, 0),
    "brass": ("#a98444", .38, .8, 0), "bronze": ("#7c5a36", .42, .75, 0), "verdigris": ("#5f9a86", .6, .35, 0), "copper": ("#c0744a", .4, .7, 0),
    "leather": ("#4a3325", .62, 0, 0), "hop": ("#a3ad5e", .75, 0, 0), "smokeglass": ("#26282c", .10, .1, .12), "sootcloth": ("#4d4b4e", .9, 0, 0), "porcelain": ("#ece7dc", .28, 0, 0), "lapis": ("#2f4a86", .35, 0, 0), "clay": ("#a9764f", .8, 0, 0),
    "tan": ("#6e4d35", .64, 0, 0), "darkleather": ("#2c2320", .6, 0, 0), "wine": ("#6d2430", .85, 0, 0), "bone": ("#d9cfb8", .55, 0, 0),
    "pearl": ("#ece6df", .22, .1, 0), "coral": ("#c06a58", .5, 0, 0), "wood": ("#6a5138", .7, 0, 0), "leaf": ("#5f7a45", .7, 0, 0),
    "roseglass": ("#8c2f3c", .12, 0, .35), "greenglass": ("#5f9a7a", .12, 0, .25), "clearglass": ("#b9cfd0", .08, 0, .6), "white": ("#e4ded0", .5, .1, 0), "moon": ("#c8d4e4", .2, .1, 0),
}


def v(x, y, z):
    return np.array([x, y, z], float)


class Piece:
    def __init__(self):
        self.v, self.f, self.c = {}, {}, {}

    def add(self, mat, verts, faces, shade=1.0):
        V = self.v.setdefault(mat, [])
        F, C = self.f.setdefault(mat, []), self.c.setdefault(mat, [])
        b = len(V)
        V.extend(np.asarray(p, float).tolist() for p in verts)
        F.extend(tuple(i + b for i in f) for f in faces)
        C.extend([shade] * len(verts) if np.isscalar(shade) else list(shade))

    def tris(self):
        return sum(len(f) - 2 for F in self.f.values() for f in F)

    def scale(self, centre, k):
        """Everything made so far, k times as large about centre."""
        c = np.asarray(centre, float)
        for mat, V in self.v.items():
            self.v[mat] = (c + (np.array(V) - c) * k).tolist()

    # ---- plain shapes ------------------------------------------------------------------------
    def tube(self, mat, points, r, n=10, sides=6, r1=None, closed=False, shade=1.0):
        P = spline(points, n) if len(points) > 2 or not closed else np.array(points)
        if closed:
            P = P[:-1]
        n = len(P)
        T = (np.roll(P, -1, 0) - np.roll(P, 1, 0)) if closed else np.gradient(P, axis=0)
        T = T / (np.linalg.norm(T, axis=1)[:, None] + 1e-9)
        up = np.array([.13, .21, .97])
        verts, faces = [], []
        a = np.cross(T[0], up)
        for i in range(n):
            a = a - T[i] * np.dot(a, T[i])
            a /= np.linalg.norm(a) + 1e-9
            b = np.cross(T[i], a)
            R = r if r1 is None else r + (r1 - r) * i / (n - 1)
            verts += [P[i] + (a * math.cos(2 * math.pi * j / sides) + b * math.sin(2 * math.pi * j / sides)) * R for j in range(sides)]
        for i in range(n if closed else n - 1):
            for j in range(sides):
                x, y = i * sides + j, i * sides + (j + 1) % sides
                k = (i + 1) % n * sides
                faces.append((x, y, k + (j + 1) % sides, k + j))
        if not closed:
            faces += [tuple(reversed(range(sides))), tuple(range((n - 1) * sides, n * sides))]
        self.add(mat, verts, faces, shade)

    def disc(self, mat, centre, axis, r, thick, sides=14, dome=0.0, bevel=.18, shade=1.0, up=None, squash=1.0):
        """A coin, lens or stud: flat faces, a cut edge. axis looks outward."""
        c, n, a, b = self._frame(centre, axis, up)
        verts, faces, rings = [], [], []
        for k, (h, q) in enumerate(((-.5, 1), (.5 - bevel, 1), (.5, 1 - bevel * thick / r * 1.2 - .06))):
            rings.append(len(verts))
            verts += [c + n * thick * h + (a * math.cos(2 * math.pi * j / sides) + b * math.sin(2 * math.pi * j / sides) * squash) * r * q for j in range(sides)]
        for k in range(2):
            for j in range(sides):
                x, y = rings[k] + j, rings[k] + (j + 1) % sides
                faces.append((x, y, y + sides, x + sides))
        faces.append(tuple(reversed(range(sides))))
        if dome:
            verts.append(c + n * (thick * .5 + dome))
            faces += [(rings[2] + j, rings[2] + (j + 1) % sides, len(verts) - 1) for j in range(sides)]
        else:
            faces.append(tuple(rings[2] + j for j in range(sides)))
        self.add(mat, verts, faces, shade)

    def hoop(self, mat, centre, axis, r, t, n=16, sides=5, up=None, squash=1.0, shade=1.0):
        c, _, a, b = self._frame(centre, axis, up)
        ring = [c + (a * math.cos(2 * math.pi * j / n) + b * math.sin(2 * math.pi * j / n) * squash) * r for j in range(n)]
        P = np.array(ring)
        verts, faces = [], []
        ax = np.asarray(axis, float) / np.linalg.norm(axis)
        for p in P:
            o = (p - c) / (np.linalg.norm(p - c) + 1e-9)
            verts += [p + (o * math.cos(2 * math.pi * (j + .5) / sides) + ax * math.sin(2 * math.pi * (j + .5) / sides)) * t for j in range(sides)]
        for i in range(n):
            for j in range(sides):
                x, y = i * sides + j, i * sides + (j + 1) % sides
                k = (i + 1) % n * sides
                faces.append((x, k + j, k + (j + 1) % sides, y))
        self.add(mat, verts, faces, shade)

    def bead(self, mat, c, r, stretch=1.0, n=6, m=8, shade=1.0, axis=(0, 0, 1)):
        c, ax, a, b = self._frame(c, axis, None)
        verts, faces = [c + ax * r * stretch], []
        for i in range(1, n):
            p = math.pi * i / n
            verts += [c + ax * math.cos(p) * r * stretch + (a * math.cos(2 * math.pi * j / m) + b * math.sin(2 * math.pi * j / m)) * math.sin(p) * r for j in range(m)]
        verts.append(c - ax * r * stretch)
        for j in range(m):
            faces.append((0, 1 + j, 1 + (j + 1) % m))
            for i in range(n - 2):
                x, y = 1 + i * m + j, 1 + i * m + (j + 1) % m
                faces.append((x, x + m, y + m, y))
            faces.append((1 + (n - 2) * m + j, len(verts) - 1, 1 + (n - 2) * m + (j + 1) % m))
        self.add(mat, verts, faces, shade)

    def shell(self, mat, grid, thick, shade=None):
        """A plate or a cloth with thickness: grid[row][col] = outer points, thick inwards along the head's normal."""
        G = np.array(grid, float)
        R, C = G.shape[:2]
        du, dw = np.gradient(G, axis=1), np.gradient(G, axis=0)
        N = np.cross(du, dw)
        N /= np.linalg.norm(N, axis=2)[..., None] + 1e-9
        mid = G.reshape(-1, 3).mean(0)
        if np.sum(N * (G - np.array([0, .2, mid[2]]))) < 0:
            N = -N
        verts = [*G.reshape(-1, 3), *(G - N * thick).reshape(-1, 3)]
        sh = np.ones((R, C)) if shade is None else np.asarray(shade, float)
        faces, o = [], R * C
        flip = np.dot(np.cross(G[0, 1] - G[0, 0], G[1, 0] - G[0, 0]), N[0, 0]) < 0
        for i in range(R - 1):
            for j in range(C - 1):
                q = (i * C + j, i * C + j + 1, (i + 1) * C + j + 1, (i + 1) * C + j)
                q = tuple(reversed(q)) if flip else q
                faces += [q, tuple(reversed([k + o for k in q]))]
        rim = [(0, j) for j in range(C)] + [(i, C - 1) for i in range(1, R)] + [(R - 1, j) for j in range(C - 2, -1, -1)] + [(i, 0) for i in range(R - 2, 0, -1)]
        for (a, b), (c, d) in zip(rim, rim[1:] + rim[:1]):
            q = (a * C + b, c * C + d, c * C + d + o, a * C + b + o)
            faces.append(q if flip else tuple(reversed(q)))
        self.add(mat, verts, faces, [*sh.ravel(), *(sh.ravel() * .7)])

    @staticmethod
    def _frame(centre, axis, up):
        n = np.asarray(axis, float) / np.linalg.norm(axis)
        up = np.asarray(up if up is not None else ((0, 0, 1) if abs(n[2]) < .8 else (0, 1, 0)), float)
        a = np.cross(up, n)
        a /= np.linalg.norm(a)
        return np.asarray(centre, float), n, a, np.cross(n, a)

    # ---- on the head -------------------------------------------------------------------------
    def strap(self, mat, path, wide=.05, h=.02, thick=.018, n=24, over=.035):
        """A band round the head through (azimuth, height) points."""
        A = np.array(path, float)
        t = np.linspace(0, 1, n)
        k = np.linspace(0, 1, len(A))
        az, z = np.interp(t, k, A[:, 0]), np.interp(t, k, A[:, 1])
        self.shell(mat, [[at(a, zz + s * wide / 2, h + over * smoothstep(38, 62, abs((a + 180) % 360 - 180))) for a, zz in zip(az, z)] for s in (1, -1)], thick)

    def chain(self, mat, points, r=.016, links=14):
        P = spline(points, links)
        for i, p in enumerate(P):
            T = P[min(i + 1, links - 1)] - P[max(i - 1, 0)]
            self.bead(mat, p, r, 1.7, n=3, m=4, axis=T)


def ear(side, z=-.02):
    return at(90 * side, z, .0)


# --------------------------------------------------------------------------------------------- the pieces
def road_coin(p):
    """A worn road-coin on a hoop: a novice's first one, never pressed into the Path."""
    top = at(74, -.08, .02)
    n = normal(top)
    p.disc("oldgold", top, n, .042, .035, sides=8, dome=.01)
    p.hoop("gold", top + n * .03 + v(0, 0, -.085), n, .085, .016, n=14)
    face = v(.72, -.69, 0)
    c = top + n * .055 + v(0, 0, -.30)
    p.disc("oldgold", c, face, .135, .035, sides=14)
    p.hoop("gold", c + face * .016, face, .114, .014, n=14, sides=4)
    t = np.cross(v(0, 0, 1), face)
    p.hoop("iron", c + face * .018, face, .034, .008, n=8, sides=4)  # the hollow worn by thumbs
    for k in range(6):  # the prayer, cut round it in wedges
        a = math.radians(30 + 60 * k)
        d = t * math.cos(a) + v(0, 0, 1) * math.sin(a)
        p.tube("iron", [c + face * .018 + d * .055, c + face * .018 + d * .09], .012, n=2, sides=4, r1=.005)
    p.scale(top, .67)


def rose_glasses(p):
    """Round panes of the coloured glass in Vessina's churches."""
    az, z = EYE
    c = [v(s * .225, -.70, z) for s in (-1, 1)]
    for s, q in zip((-1, 1), c):
        n = v(s * .16, -1, .02)
        p.disc("roseglass", q, n, .135, .016, sides=16)
        p.hoop("iron", q, n, .142, .017, n=18, sides=4)
        p.tube("iron", [q + v(s * .14, .02, .03), at(48 * s, z + .04, .06), at(72 * s, z + .04, .035), at(98 * s, z + .02, .03)], .015, n=8, sides=4)
        p.bead("iron", q + v(s * .145, .01, .03), .026, n=4, m=5)
    p.tube("iron", [c[0] + v(.135, 0, .035), v(0, -.735, z + .075), c[1] + v(-.135, 0, .035)], .016, n=7, sides=4)


def dusk_veil(p):
    """A half veil of wine cloth on a silver chain, for the long dusk under Vessina's church glass."""
    rows, cols, folds = 6, 25, 4
    grid, sh = [], []
    for i in range(rows):
        t = i / (rows - 1)
        row, rs = [], []
        for j in range(cols):
            u = j / (cols - 1) * 2 - 1
            edge = -.055 - .035 * math.cos(u * math.pi) * (1 - abs(u))
            low = -.34 - .24 * (1 - smoothstep(.45, 1, abs(u))) - .15 * (1 - smoothstep(.1, .5, abs(u)))  # the sides rise to the ears in one line
            z = edge + (low - edge) * t
            fold = .5 - .5 * math.cos(u * math.pi * folds)
            q = at(u * 78, max(z, -.40), .035 + .05 * t + (.03 + .055 * t) * fold)
            if z < -.40:
                q = q + v(0, 0, z + .40)
            row.append(q)
            rs.append(.58 + .46 * fold)
        grid.append(row)
        sh.append(rs)
    p.shell("wine", grid, .014, sh)
    p.chain("silver", [q + normal(q) * .012 for q in grid[0][::3]], .017, links=33)
    for k in range(folds):  # one weight sewn to the hem at the crest of each fold
        q = grid[-1][3 + 6 * k]
        p.tube("silver", [q + v(0, 0, .025), q + v(0, 0, -.045)], .010, n=2, sides=4)
        p.bead("silver", q + v(0, 0, -.06), .028, 1.4, n=4, m=6)
    for s in (-1, 1):
        q = at(80 * s, -.055, .05)
        p.disc("silver", q, normal(q), .048, .03, sides=8, dome=.012)


def titan_hook(p):
    """A ring of cured leviathan bone through the nose, as the shipwrights of Siren's End give each other."""
    c = v(0, -.632, -.205)
    pts = [c + v(math.sin(a) * .105, -.035 + .012 * math.cos(a), -math.cos(a) * .10 + .02) for a in np.linspace(-2.45, 2.45, 13)]
    p.tube("bone", pts[:7], .012, n=9, sides=6, r1=.033)
    p.tube("bone", pts[6:], .033, n=9, sides=6, r1=.012)
    for s in (-1, 1):
        q = c + v(s * .042, -.036, -.072)
        p.hoop("bronze", q, v(1, 0, .45 * s), .038, .010, n=8, sides=4)
    p.scale(v(0, -.60, -.165), .75)


def tide_chain(p):
    """Three pearls and one piece of coral across the brow: a gift from Thalassys to a guest who asked with respect."""
    line = [at(a, z, .035) for a, z in ((-74, .22), (-50, .245), (-26, .225), (0, .185), (26, .225), (50, .245), (74, .22))]
    p.chain("silver", line, .015, links=33)
    for a, z, r in ((-27, .20, .052), (0, .165, .066), (27, .20, .052)):
        q = at(a, z, .05)
        p.bead("pearl", q, r, n=7, m=10)
        p.bead("silver", q + v(0, .004, r + .004), .017, n=4, m=6)
    c = at(0, .10, .05)
    p.tube("coral", [c + v(0, 0, .01), c + v(.008, -.012, -.05), c + v(0, -.008, -.12)], .026, n=6, sides=6, r1=.011)
    p.tube("coral", [c + v(.004, -.008, -.03), c + v(.045, -.012, -.075)], .016, n=3, sides=5, r1=.008)
    p.tube("coral", [c + v(.0, -.008, -.05), c + v(-.04, -.012, -.10)], .016, n=3, sides=5, r1=.008)
    for s in (-1, 1):
        q = at(75 * s, .22, .03)
        p.disc("silver", q, normal(q), .036, .025, sides=8, dome=.01)


def storm_patch(p):
    """A StormWall captain's eye patch: boiled leather, a rim of green copper, the rod that takes the lightning."""
    az, z = EYE
    c = at(az, z, 0)
    rows = 7
    grid, sh = [], []
    for i in range(rows):
        t = i / (rows - 1) * 2 - 1
        half = .165 * math.sqrt(max(.10, 1 - abs(t) ** 2.6)) * (1.0 if t < 0 else 1 - .18 * t)
        row = []
        for j in range(9):
            u = j / 8 * 2 - 1
            a = az + math.degrees(math.atan2(u * half, .6)) * 1.12
            bulge = .05 * (1 - u * u) * (1 - t * t)
            row.append(at(a, z - .015 - t * .165, .03 + bulge))
        grid.append(row)
        sh.append([.9 + .12 * (1 - abs(j / 4 - 1)) for j in range(9)])
    p.shell("leather", grid, .03, sh)
    rim = [grid[0][j] for j in range(0, 9, 2)] + [grid[i][8] for i in range(1, rows - 1)] + [grid[-1][j] for j in range(8, -1, -2)] + [grid[i][0] for i in range(rows - 2, 0, -1)]
    rim.append(rim[0])
    p.tube("verdigris", [q + normal(q) * .006 for q in rim], .016, n=29, sides=5, closed=True)
    # the forked rod
    n = normal(c)
    side = np.cross(v(0, 0, 1), n)
    o = at(az, z - .015, .10)
    pts = [(.03, .115), (-.035, .01), (.035, .0), (-.02, -.115)]
    for a, b in zip(pts, pts[1:]):
        p.tube("copper", [o + side * a[0] + v(0, 0, a[1]), o + side * b[0] + v(0, 0, b[1])], .020, n=2, sides=4)
    p.scale(at(az, z, .02), .8)
    # over the brow on one side, under the ear on the other
    p.strap("darkleather", [(az + 10, z + .08), (62, z + .17), (100, .20), (150, .16), (180, .12)], wide=.055, n=14)
    p.strap("darkleather", [(az - 11, z + .09), (-12, .27), (-50, .33), (-100, .28), (-180, .12)], wide=.055, n=16)


def wall_guard(p):
    """The lower face of a paladin of the Wall, white enamel edged in gold: breath goes out through it and nothing comes in."""
    rows, cols = 6, 17
    grid = []
    for i in range(rows):
        t = i / (rows - 1)
        row = []
        for j in range(cols):
            u = j / (cols - 1) * 2 - 1
            a = u * 84
            ridge = max(0.0, 1 - abs(u) * 4.2)
            hi = -.10 + .055 * ridge + .05 * smoothstep(.55, 1, abs(u))
            lo = -.555 + .13 * smoothstep(.45, 1, abs(u))
            z = hi + (lo - hi) * t
            row.append(at(a, z, .05 + .075 * ridge * (1 - .35 * t) + .02 * (1 - abs(u))))
        grid.append(row)
    p.shell("white", grid, .03)
    edge = [q + normal(q) * .006 for q in grid[0]]
    p.tube("gold", edge, .017, n=30, sides=5)
    p.tube("gold", [q + normal(q) * .006 for q in grid[-1]], .017, n=30, sides=5)
    p.tube("gold", [grid[i][cols // 2] + v(0, -.004, 0) for i in range(rows)], .013, n=8, sides=5)
    for s in (-1, 1):  # breathing slits
        for k in range(3):
            a0, a1 = 15 + k * 9, 19.5 + k * 9
            p.tube("iron", [at(s * a0, -.24 - .01 * k, .095 - .012 * k), at(s * a1, -.40 - .005 * k, .092 - .012 * k)], .014, n=3, sides=4)
        q = at(80 * s, -.16, .055)
        p.disc("gold", q, normal(q), .062, .035, sides=8, dome=.014)
        p.strap("darkleather", [(84 * s, -.14), (120 * s, -.10), (180 * s, -.08)], wide=.06, n=9)


def smoothstep(a, b, x):
    t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def physician_mask(p):
    """What the physicians of the Third Ring wear: a leather mask with a ridged nose, panes of green glass, a drum of herbs to breathe through."""
    z = EYE[1]
    def octagon(y, w, h, zc):
        return [v(math.cos(a) * w, y, zc + math.sin(a) * h) for a in np.linspace(0, 2 * math.pi, 9)[:-1] + math.pi / 8]
    # the muzzle: dark leather in firm facets, a step, then the drum
    loops = [octagon(-.56, .34, .235, -.27), octagon(-.72, .275, .20, -.285), octagon(-.80, .215, .175, -.30), octagon(-.80, .185, .15, -.30)]
    verts = [q for ring in loops for q in ring]
    p.add("darkleather", verts, [(i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) * 8 + (j + 1) % 8, (i + 1) * 8 + j) for i in range(3) for j in range(8)], [.95] * 8 + [1.15] * 16 + [.8] * 8)
    axis = v(0, -1, -.16)
    p.disc("bronze", v(0, -.90, -.315), axis, .185, .24, sides=8, bevel=.12)
    p.hoop("brass", v(0, -.83, -.305), axis, .19, .024, n=8, sides=4)
    p.disc("iron", v(0, -1.022, -.335), axis, .125, .02, sides=8)
    for k in range(-1, 2):
        p.tube("brass", [v(k * .062, -1.045, -.245), v(k * .062, -1.03, -.43)], .016, n=2, sides=4)
    # the face: one piece from the brow down round the muzzle, folded to a ridge over the nose
    rows = ((.245, 58), (.14, 66), (.03, 69), (-.09, 65), (-.21, 58), (-.33, 50), (-.45, 40))
    lift = (.02, .055, .10, .14, .13, .06, 0)
    turn = (-1, -.8, -.6, -.42, -.24, -.1, 0, .1, .24, .42, .6, .8, 1)
    grid = [[at(u * w, zz, .035 + .02 * (1 - abs(u)) + k * max(0, 1 - abs(u) / .24)) for u in turn] for (zz, w), k in zip(rows, lift)]
    p.shell("tan", grid, .03, [[(1.0 if abs(u) < .05 else .82 if abs(u) < .3 else .95) - .03 * i for u in turn] for i in range(7)])
    for row in (grid[0], [g[0] for g in grid], [g[-1] for g in grid]):
        p.tube("darkleather", [q + normal(q) * .006 for q in row], .02, n=12, sides=4)
    for s in (-1, 1):
        c, n = v(s * .235, -.70, z), v(s * .25, -1, 0)
        p.disc("bronze", c, n, .14, .07, sides=12)
        p.disc("greenglass", c + n * .034, n, .105, .02, sides=12, dome=.025)
        p.hoop("brass", c + n * .04, n, .118, .018, n=12, sides=4)
        p.strap("darkleather", [(60 * s, .06), (110 * s, .06), (181 * s, .06)], wide=.10, n=10, over=.012, thick=.026)
        q = at(74 * s, .06, .035)
        p.disc("brass", q, normal(q), .062, .03, sides=4)


def grown_band(p):
    """A shoot of Arrendell's trained wood, grown round the brow and still in leaf."""
    over = lambda a: .035 + .085 * smoothstep(28, 62, abs(a))  # outside the hair at the sides
    a0 = [at(a, .235 + .022 * math.sin(math.radians(a * 5)), over(a)) for a in np.linspace(-180, 180, 25)]
    a1 = [at(a, .235 - .022 * math.sin(math.radians(a * 5)), over(a) + .005) for a in np.linspace(-180, 180, 25)]
    p.tube("wood", a0, .025, n=41, sides=5)
    p.tube("wood", a1, .019, n=41, sides=5, shade=.82)
    def leaf(az, z, tilt, size):
        q = at(az, z, over(az) + .02)
        n = normal(q)
        t = np.cross(v(0, 0, 1), n)
        d = t * math.sin(tilt) + v(0, 0, 1) * math.cos(tilt)
        w = np.cross(n, d)
        tip, mid = q + d * size + n * .03, q + d * size * .48 + n * .035
        verts = [q, mid + w * size * .33, tip, mid - w * size * .33, mid + n * .018, mid - n * .02]
        p.add("leaf", verts, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)], [.7, .95, 1.1, .95, .85, .6])
    for k, (az, up, s) in enumerate(((-68, 1, .19), (-54, -1, .15), (-40, 1, .22), (-25, 1, .16), (27, 1, .17), (40, -1, .15), (50, 1, .22), (66, 1, .18), (100, 1, .15), (-100, 1, .15), (140, 1, .14), (-140, 1, .14))):
        leaf(az, .24 + .02 * up, (.75 if az > 0 else -.75) + (0 if up > 0 else (1.5 if az > 0 else -1.5)), s)
    q = at(0, .235, .05)  # the seer's three stones
    for x, r in ((0, .036), (-.085, .024), (.085, .024)):
        c = at(math.degrees(math.atan2(x, .6)), .235, .062)
        p.bead("moon", c, r, n=5, m=8, axis=(0, -1, 0))


def loupe(p):
    """A naturalist's loupe from Auramvale: one glass for the wing, a second that folds down for the vein."""
    az, z = EYE
    c, n = at(-21, z, .035), v(-.14, -1, 0)  # close against the eye: from the side it must not float
    p.disc("clearglass", c, n, .135, .016, sides=16, dome=.02)
    p.hoop("brass", c, n, .145, .024, n=16, sides=5)
    p.hoop("bronze", c + n * .05, n, .125, .012, n=16, sides=4)
    # the second glass, folded up on its hinge
    h = c + v(-.10, -.03, .145)
    d = v(-.03, -.05, .195)
    p.bead("bronze", h, .03, n=4, m=6)
    p.tube("brass", [h, h + d * .45], .013, n=2, sides=4)
    p.disc("greenglass", h + d * 1.0, v(-.1, -1, .45), .085, .014, sides=12, dome=.012)
    p.hoop("brass", h + d * 1.0, v(-.1, -1, .45), .092, .015, n=12, sides=4)
    # the arm and the band
    p.tube("brass", [c + v(-.14, .02, .02), at(-46, .10, .04), at(-62, .14, .04)], .016, n=6, sides=4)
    q = at(-64, .15, .035)
    p.disc("bronze", q, normal(q), .05, .035, sides=8, dome=.01)
    p.strap("leather", [(-64, .15), (-30, .275), (0, .30), (40, .27), (100, .20), (180, .15), (296, .15)], wide=.06, n=30)


def hop_sprig(p):
    """A sprig off the best bine in Brewham, tucked behind the ear."""
    stem = [at(98, -.02, .03), at(88, .10, .075), at(74, .20, .10), at(60, .25, .10)]
    p.tube("wood", stem, .014, n=9, sides=5, r1=.009)
    for az, z, size, lean in ((58, .20, .085, -.02), (71, .11, .075, .01), (80, .235, .06, .02)):
        top = at(az, z, .11)
        for k in range(4):  # a cone: four crowns of scales, each a little narrower
            q = size * (.78, 1.0, .88, .55)[k]
            c = top + v(0, 0, -size * .46 * k)
            ring = [c + v(math.cos(a) * q * .55, math.sin(a) * q * .55, size * .32) for a in np.linspace(0, 2 * math.pi, 7)[:-1] + .5 * k]
            tips = [c + v(math.cos(a) * q, math.sin(a) * q, -size * .42) for a in np.linspace(0, 2 * math.pi, 7)[:-1] + .5 * k + math.pi / 6]
            p.add("hop", ring + tips + [c + v(0, 0, -size * .8)], [f for j in range(6) for f in ((j, 6 + j, (j + 1) % 6), ((j + 1) % 6, 6 + j, 6 + (j + 1) % 6), (6 + j, 12, 6 + (j + 1) % 6))], [.62] * 6 + [1.1 - .06 * k] * 6 + [.6])
        p.tube("wood", [top + v(0, 0, size * .2), at(az + 3, z + .06, .095)], .008, n=2, sides=4)
    for az, z, tilt, size in ((92, .13, .5, .24), (66, .27, -1.0, .22)):
        q = at(az, z, .10)
        n = normal(q)
        t = np.cross(v(0, 0, 1), n)
        d = t * math.sin(tilt) + v(0, 0, 1) * math.cos(tilt)
        w = np.cross(n, d)
        edge = [q, q + d * size * .35 + w * size * .42, q + d * size * .55 + w * size * .20, q + d * size, q + d * size * .55 - w * size * .20, q + d * size * .35 - w * size * .42]
        mid = q + d * size * .42 + n * .03
        p.add("leaf", edge + [mid, mid - n * .045], [(i, (i + 1) % 6, 6) for i in range(6)] + [((i + 1) % 6, i, 7) for i in range(6)], [.75, 1, .85, 1.1, .85, 1, .9, .6])


def forge_goggles(p):
    """Smoked glass in iron cups: what the dwarves of Astorre wear in front of forges that never go cold."""
    z = EYE[1]
    for s in (-1, 1):
        c, n = v(s * .235, -.655, z), v(s * .22, -1, 0)
        p.disc("tan", c, n, .185, .09, sides=8, bevel=.1)
        p.disc("iron", c + n * .05, n, .165, .10, sides=8, bevel=.2)
        p.disc("smokeglass", c + n * .10, n, .118, .02, sides=8, dome=.018)
        p.hoop("bronze", c + n * .108, n, .128, .017, n=8, sides=4)
        t = np.cross(v(0, 0, 1), n) / np.linalg.norm(n)
        for a in (0, 1, 2, 3):
            q = math.pi / 4 + a * math.pi / 2
            p.bead("bronze", c + n * .09 + (t * math.cos(q) + v(0, 0, 1) * math.sin(q)) * .150, .017, n=4, m=5)
        p.strap("leather", [(38 * s, z), (90 * s, .08), (181 * s, .09)], wide=.12, n=11, over=.012, thick=.026)
        q = at(70 * s, .075, .035)
        p.disc("bronze", q, normal(q), .06, .03, sides=4)
    p.tube("iron", [v(-.075, -.72, z + .02), v(0, -.735, z + .035), v(.075, -.72, z + .02)], .026, n=5, sides=4)


def breath_cloth(p):
    """The cloth a shipwright of AshenFell ties on before the shift, with a copper clip bent to the nose."""
    rows, cols = 7, 23
    grid, sh = [], []
    for i in range(rows):
        t = i / (rows - 1)
        row, rs = [], []
        for j in range(cols):
            u = j / (cols - 1) * 2 - 1
            a = abs(u)
            hi = -.125 + .045 * max(0, 1 - a * 4) - .05 * smoothstep(.2, .6, a) + .03 * a
            lo = -.52 + .24 * smoothstep(.35, 1, a)
            z = hi + (lo - hi) * t
            nose = .055 * max(0, 1 - a * 5) * max(0, 1 - t * 1.6)
            fold = .5 + .5 * math.cos((t * 3 + a * .5) * 2 * math.pi)
            row.append(at(u * 122, z, .035 + nose + .022 * fold * (1 - .5 * a)))
            rs.append(.66 + .36 * fold)
        grid.append(row)
        sh.append(rs)
    p.shell("sootcloth", grid, .016, sh)
    clip = [at(a, -.092 - .0022 * abs(a), .108 - .0024 * abs(a)) for a in (-19, -10, 0, 10, 19)]
    p.tube("copper", clip, .02, n=9, sides=4)
    for s in (-1, 1):  # to the knot at the back
        p.strap("sootcloth", [(118 * s, -.17), (150 * s, -.14), (178 * s, -.13)], wide=.13, n=6, h=.03, over=.0, thick=.02)
        end = at(180, -.13, .05)
        p.tube("sootcloth", [end, end + v(.07 * s, .05, -.12), end + v(.10 * s, .02, -.30)], .035, n=6, sides=4, r1=.022, shade=.85)
    p.bead("sootcloth", at(180, -.13, .055), .06, .8, n=5, m=6, shade=.8)


def trophy_tooth(p):
    """A tooth of the last worthy opponent, bound in iron, as the Aesir of the Fringe wear it."""
    top = at(82, -.03, .02)
    n = normal(top)
    p.hoop("iron", top + v(0, 0, .02), v(0, 0, 1), .05, .018, n=8, sides=4)
    p.hoop("iron", top + v(0, 0, -.045), v(0, 0, 1), .045, .014, n=8, sides=4)
    c = top + n * .055 + v(0, 0, -.12)
    p.tube("iron", [c + v(0, 0, .055), c + v(0, 0, -.045)], .052, n=2, sides=8)
    p.hoop("bronze", c + v(0, 0, -.045), v(0, 0, 1), .054, .013, n=8, sides=4)
    p.tube("bone", [c + v(0, 0, -.04), c + v(-.005, -.02, -.15), c + v(-.02, -.075, -.25), c + v(-.03, -.15, -.315)], .046, n=8, sides=6, r1=.005)
    for k in (-.4, .4):
        p.tube("bronze", [c + n * .045 + v(0, k * .05, .03), c + n * .05 + v(0, k * .05, -.03)], .008, n=2, sides=4)


def mended_mask(p):
    """A half mask of white porcelain, broken once and mended in gold. Auramvale does not ask who is under it."""
    az0, z0 = EYE
    N = 24
    for s in (-1, 1):
        grid = []
        for k in (0, .5, 1):
            row = []
            for i in range(N + 1):
                a = 2 * math.pi * i / N
                x, y = math.cos(a), math.sin(a)
                m = 3 if x > 0 else 7  # square toward the nose, where the two halves meet
                q = (abs(x) ** m + abs(y) ** m) ** (-1 / m)
                inx, iny = 17.5 * x, .118 * y
                outx = x * q * (24 if x < 0 else 41)
                outy = y * q * (.225 if y > 0 else .205) * (1 - .22 * max(0, -x)) + (.05 * max(0, x) if y > 0 else 0) 
                g = k if k != .5 else .55
                u, w = inx + (outx - inx) * g, iny + (outy - iny) * g
                nose = .075 * max(0, 1 - abs(az0 + u) / 13) * (1 - .4 * smoothstep(.1, .25, w))
                row.append(at(s * (az0 + u), z0 + w, .035 + .022 * (k == .5) + nose))
            grid.append(row)
        p.shell("porcelain", grid, .024, [[.88] * (N + 1), [1.0] * (N + 1), [.94] * (N + 1)])
        p.tube("gold", [q + normal(q) * .004 for q in grid[0]], .010, n=25, sides=4, closed=True)
        p.strap("wine", [(60 * s, .085), (110 * s, .10), (181 * s, .10)], wide=.085, n=9, over=.014)
        end = at(180, .07, .045)  # the ends of the ribbon, flat against the head: they go under longer hair
        p.tube("wine", [end, end + v(.05 * s, .0, -.10), end + v(.09 * s, -.01, -.22)], .026, n=5, sides=4, r1=.02, shade=.85)
    p.bead("wine", at(180, .095, .04), .045, .8, n=5, m=6, shade=.85)
    crack = [(24, .165), (29, .20), (27, .235), (36, .27)], [(27, .235), (22, .275)], [(38, -.03), (46, -.06), (50, -.10)]
    for line in crack:
        p.tube("gold", [at(a, z, .068) for a, z in line], .011, n=2 * len(line), sides=4)


def tablet_band(p):
    """Five small tablets of lapis and fired clay on a gilt band. In Babili the wedges say which school you argue for."""
    over = .022
    p.strap("gold", [(-181, .20), (-100, .215), (-50, .23), (0, .235), (50, .23), (100, .215), (181, .20)], wide=.035, h=.02, n=37, over=over)
    for k in range(-2, 3):
        az, big = k * 18.5, 1.0 if k % 2 == 0 else .82
        w, hh = 6.6 * big, .075 * big
        lift = .055 + (over * smoothstep(38, 62, abs(az)))
        mat = "lapis" if k % 2 == 0 else "clay"
        p.shell(mat, [[at(az + u * w, .235 + y * hh, lift + .012 * (1 - abs(u)) * (1 - abs(y))) for u in (-1, 0, 1)] for y in (1, 0, -1)], .04, [[.85, 1, .85], [1, 1.1, 1], [.85, 1, .85]])
        mark = "gold" if mat == "lapis" else "darkleather"
        for dx, dy, tx, ty in ((-.5, .35, .1, .35), (-.3, -.05, .5, -.05), (.0, -.15, .0, -.65)):  # wedges: a head and a tail
            a, b = at(az + dx * w, .235 + dy * hh, lift + .012), at(az + tx * w, .235 + ty * hh, lift + .010)
            p.tube(mark, [a, b], .013 * big, n=2, sides=4, r1=.004)


# free = every new character may pick it; the others are earned.
WEARS = {
    "RoadCoin": dict(label="Road-coin earring", place="The Viatics", where="ear", free=True, fn=road_coin),
    "TitanHook": dict(label="Titan-bone nose ring", place="Siren's End", where="nose", free=True, fn=titan_hook),
    "TideChain": dict(label="Tide-gift brow chain", place="Thalassys", where="brow", fn=tide_chain),
    "GrownBand": dict(label="Grown-wood band", place="Arrendell", where="brow", free=True, fn=grown_band),
    "RoseGlasses": dict(label="Red-glass spectacles", place="Vessina Sangrata", where="eyes", free=True, fn=rose_glasses),
    "StormPatch": dict(label="Captain's eye patch", place="StormWall", where="eyes", free=True, fn=storm_patch),
    "Loupe": dict(label="Naturalist's loupe", place="Auramvale", where="eyes", fn=loupe),
    "DuskVeil": dict(label="Dusk veil", place="Vessina Sangrata", where="mouth", fn=dusk_veil),
    "WallGuard": dict(label="Paladin's face guard", place="Lumengard", where="mouth", fn=wall_guard),
    "PhysicianMask": dict(label="Physician's mask", place="The Third Ring, Kairos", where="mask", fn=physician_mask),
    "HopSprig": dict(label="Hop sprig", place="Brewham", where="ear", fn=hop_sprig),
    "TrophyTooth": dict(label="Trophy tooth", place="The Aesir of the Fringe", where="ear", fn=trophy_tooth),
    "TabletBand": dict(label="Tablet band", place="Babili", where="brow", fn=tablet_band),
    "ForgeGoggles": dict(label="Forge goggles", place="Astorre", where="eyes", fn=forge_goggles),
    "MendedMask": dict(label="Mended half mask", place="Auramvale", where="eyes", fn=mended_mask),
    "BreathCloth": dict(label="Shipwright's breath cloth", place="AshenFell", where="mouth", fn=breath_cloth),
}


def build(name: str) -> Piece:
    p = Piece()
    WEARS[name]["fn"](p)
    return p


def objects(name: str, render):
    import bpy
    out, piece = [], build(name)
    for mat, verts in piece.v.items():
        colour, rough, metal, clear = PAINT[mat]
        me = bpy.data.meshes.new(f"Wear_{name}_{mat}")
        me.from_pydata(verts, [], piece.f[mat])
        me.validate()
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        k = np.clip(np.array(piece.c[mat]), 0, 1.2)
        col.data.foreach_set("color", np.stack([k ** 2.2] * 3 + [np.ones_like(k)], 1).astype(np.float32).ravel())
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(SHARP))
        m = render.material(me.name, render.lin(colour), rough, True, metal)
        if clear:
            m.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 1 - clear
        me.materials.append(m)
        ob = bpy.data.objects.new(me.name, me)
        bpy.context.collection.objects.link(ob)
        out.append(ob)
    print(name, piece.tris())
    return out
