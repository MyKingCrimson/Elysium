"""Purpose: the parts every ship of the fleet is put together from: hull lines, planking, decks, masts, sails, rigging, houses, lanterns.
Dependencies: meshkit.py, numpy.
Public: Ship(name, **lines) with .hull, .deck, .bulkhead, .house, .mast, .square, .sheet, .shrouds, .line, .oars, .lantern, .barrel, .wheel, .windows, .ribs, .meshes; and for the game (game.py): .falling(), .turning(name, at), .sails, .post, .places.

Ship space as in ShipConfig: X starboard, Y up from the waterline, Z aft, one unit = one stud.
"""
import math
from contextlib import contextmanager
import numpy as np
from meshkit import Mesh, V, bez, rng, rotx, roty, rotz

PI = math.pi


def ring(c, r, n=8, axis="y", sy=1.0):
    """A circle of points round c, standing on an axis."""
    out = []
    for a in np.linspace(0, 2 * PI, n + 1)[:-1]:
        p, q = r * math.cos(a), r * math.sin(a) * sy
        out.append(V(*c) + (V(p, 0, q) if axis == "y" else V(p, q, 0) if axis == "z" else V(0, p, q)))
    return out


class Ship:
    LINES = dict(L=20, B=5, D=2, R=3, sf=2, sa=1, pf=2.3, pa=2.0, ea=2.5, eb=.78, ra=2.4, rb=.27, double=False, ub=.56, bq=.62, bp=2.1, flare=-.11,
                 fine=(1.2, 1.7), brace=.62, kb=(.72, .6), kup=(6, 3), stem=((0, 0), (1, 5)), stern=((0, 0), (1, 3)))

    def __init__(self, name, **k):
        self.name = name
        self.__dict__.update({**self.LINES, **k})
        self.meshes, self.tints = {}, {}
        self.sails, self.places, self.post, self._over = [], {}, None, {}

    def m(self, name, tex, smooth=30, tint=None):
        """The mesh of that name, made the first time it is asked for."""
        name = self._over.get(name, name)
        if name not in self.meshes:
            self.meshes[name] = Mesh(name, tex, smooth)
            if tint is not None:
                self.meshes[name].tint = tint
        return self.meshes[name]

    @contextmanager
    def falling(self):
        """What is drawn in here goes over the side with the broken main mast; its ropes part and are gone."""
        was, self._over = self._over, {"Masts": "MastMain", "Iron": "IronMain", "Rope": "RopeStay"}
        yield
        self._over = was

    @contextmanager
    def turning(self, name, at):
        """What is drawn in here is one mesh that turns about `at`: a tiller, an oar."""
        was, self._over = self._over, {k: name for k in ("Hull", "Deck", "Iron")}
        self.m(name, "wood_deck", 35).pivot = V(*at)
        yield
        self._over = was

    wood = property(lambda s: s.m("Hull", "wood_hull", 25))
    planks = property(lambda s: s.m("Deck", "wood_deck", 20))
    iron = property(lambda s: s.m("Iron", "iron", 35))
    rope = property(lambda s: s.m("Rope", "rope", 60))
    glow = property(lambda s: s.m("Glow", "glow", 20))
    lamp = property(lambda s: s.m("Lamp", "glow", 20))

    # ---------------------------------------------------------------- lines
    def breadth(self, s):
        if s < 0 or self.double:
            a, b = (self.ea, self.eb) if s < 0 else (self.ra, self.rb)
            return self.B * max(0.0, 1 - abs(s) ** a) ** b
        return self.B * (1 - self.rb * s ** self.ra)

    def keel(self, s):
        k, up = (self.kb[0], self.kup[0]) if s < 0 else (self.kb[1], self.kup[1])
        return -self.D + up * max(0, (abs(s) - k) / (1 - k)) ** 2.1

    def rail(self, s):
        return self.R + (self.sf * (-s) ** self.pf if s < 0 else self.sa * s ** self.pa)

    def hp(self, s, u, out=0.0):
        """A point of the outside: s along (-1 bow, 1 stern), u up (0 keel, 1 rail)."""
        f = (1 - max(0, 1 - u / self.ub) ** self.bp) ** self.bq if u < self.ub else 1 + self.flare * ((u - self.ub) / (1 - self.ub)) ** 1.4
        x = self.breadth(s) * f ** ((1 + self.fine[int(s > 0)] * s * s) if f < 1 else 1) + out
        prof = self.stem if s < 0 else self.stern
        dz = float(np.interp(u, [p[0] for p in prof], [p[1] for p in prof]))
        return x, self.keel(s) + (self.rail(s) - self.keel(s)) * u, self.L * s + (-dz if s < 0 else dz) * abs(s) ** 3

    def inside(self, z, y):
        """Half breadth at a place along her and a height."""
        lo, hi = -1.0, 1.0
        u = lambda m: float(np.clip((y - self.keel(m)) / (self.rail(m) - self.keel(m)), 0, 1))
        for _ in range(24):
            mid = (lo + hi) / 2
            if self.hp(mid, u(mid))[2] < z: lo = mid
            else: hi = mid
        return self.hp(lo, u(lo))[0]

    def aft(self, y):
        """Where the stern is at a height."""
        k = float(np.clip((y - self.keel(1)) / (self.rail(1) - self.keel(1)), 0, 1.6))
        return self.hp(1, min(k, 1))[2] + max(0, k - 1) * 2

    # ---------------------------------------------------------------- hull and decks
    def hull(self, strakes=9, lap=.22, wales=((.60, .45), (.985, .5)), n=24, mesh=None, paint=None, trim=(1, .97, .88), band=(), tone=None):
        """paint: the picture on her planks, tone: its colour where the picture is the pale one; trim: the colour of her rim; band: the strakes painted like the rim."""
        self.paint, body = paint, mesh or (self.m("HullPaint", paint, 25, tone) if paint else self.wood)
        rim = self.m("HullTrim", "paintpale", 25, trim) if paint else body
        S = np.sin(np.linspace(-PI / 2, PI / 2, n)) * .5 + np.linspace(-1, 1, n) * .5
        for side in (1, -1):
            for k in range(strakes):
                w = rim if k in band else body
                u0, u1, r = k / strakes, (k + 1) / strakes, rng.random()
                rows = []
                for u, o in ((u0, 0 if k == 0 else -.05), (u0, lap), (u1, .02)):
                    rows.append([(side * (self.hp(s, u)[0] + o * min(1, self.breadth(s) / (self.B * .25))), *self.hp(s, u)[1:]) for s in S])
                n0 = len(w.f)
                w.quadgrid(rows, lambda i, j, k=k, r=r: (S[j] * self.L * .055 + r, k * .25 + (0 if i < 2 else .24)))
                w.facing(n0, lambda p: (side, -.2, 0))
            for u, t in wales:
                (rim if u > .9 else body).tube([(side * (self.hp(s, u)[0] + t * .4), *self.hp(s, u)[1:]) for s in S], t, 4, .75, twist=PI / 4)
        self.S = S
        if not self.double:
            pts = [self.hp(1, u) for u in np.linspace(0, 1, 8)]
            rows = [[(x * q, y, z + (.5 if q else .8) * (1 - abs(q))) for q in (-1, -.5, 0, .5, 1)] for x, y, z in pts]
            n0, w = len(body.f), body
            w.quadgrid(rows, lambda i, j: (j * .5, i * .25))
            w.facing(n0, lambda p: (0, 0, 1))
        w = self.wood
        # keel, stem and sternpost in one line
        P = [(0, *self.hp(-1, u)[1:]) for u in (1, .7, .4, .15)] + [(0, self.keel(s) - .1, self.L * s) for s in (-.9, -.6, 0, .6, .9)] + [(0, *self.hp(1, u)[1:]) for u in (.1, .4, .7, 1)]
        w.tube(P, max(.28, self.B * .05), 4, 1.0, up=(1, 0, 0), twist=PI / 4)

    def deck(self, z0, z1, y, n=9, inset=.55, wall=True):
        """A deck between two places, with the inside of the bulwark standing on it."""
        zs, d = np.linspace(z0, z1, n), self.planks
        yy = y if callable(y) else (lambda z: y)
        rows = [[(max(.05, self.inside(z, yy(z)) - inset) * k, yy(z) + .02 * self.B * (1 - k * k), z) for k in (-1, -.5, 0, .5, 1)] for z in zs]
        n0 = len(d.f)
        d.quadgrid(rows, lambda i, j: (rows[i][min(j, 4)][0] * .125, zs[i] * .05))
        d.facing(n0, lambda p: (0, 1, 0))
        if wall:
            for side in (1, -1):
                top = [self.rail(float(np.clip(z / self.L, -1, 1))) - .08 for z in zs]
                rows = [[(side * max(.05, self.inside(z, yy(z)) - inset), yy(z), z) for z in zs], [(side * max(.05, self.inside(z, t) - inset), max(t, yy(z)), z) for z, t in zip(zs, top)]]
                n0 = len(self.wood.f)
                self.wood.quadgrid(rows, lambda i, j: (zs[j] * .055, i * .5))
                self.wood.facing(n0, lambda p: (-side, 0, 0))

    def bulkhead(self, z, y0, y1, face=-1, door=True, inset=.6):
        b, w = self.inside(z, y0) - inset, self.wood
        n0 = len(w.f)
        w.poly([(-b, y0, z), (-b, y1, z), (b, y1, z), (b, y0, z)], [(0, 0), (0, (y1 - y0) * .1), (b * .2, (y1 - y0) * .1), (b * .2, 0)])
        w.facing(n0, lambda p: (0, 0, face))
        w.box((0, y1 + .1, z), (2 * b + .4, .6, .6))
        if door:
            w.box((0, y0 + 3, z + face * .15), (3.4, 6, .3))
            self.glow.box((0, y0 + 4.6, z + face * .34), (1.5, 1.1, .1))

    def castle(self, s0, h, y1=None, s1=1.0, n=7, rows=4, lean=.7, thick=.5):
        """The planked walls that raise the stern (or, s0 negative, the bow) by h."""
        C = np.linspace(s0, s1, n)
        for side in (1, -1):
            for k in range(rows):
                g = []
                for a, o in ((k / rows, .22), ((k + 1) / rows, 0)):
                    g.append([(side * (self.hp(s, 1)[0] - lean * a + o), self.rail(s) + h * a, self.hp(s, 1)[2] + (.3 * h * a * max(0, s) ** 3 if s > 0 else -.2 * h * a * abs(s) ** 3)) for s in C])
                n0 = len(self.wood.f)
                self.wood.quadgrid(g, lambda i, j, k=k: (C[j] * self.L * .055, k * .25 + i * .24))
                self.wood.facing(n0, lambda p: (side, 0, 0))
            top = [(side * (self.hp(s, 1)[0] - lean), self.rail(s) + h, self.hp(s, 1)[2] + (.3 * h * max(0, s) ** 3 if s > 0 else -.2 * h * abs(s) ** 3)) for s in C]
            self.wood.tube(top, thick, 4, 1, twist=PI / 4)
            g = [[(p[0] - side * .6, p[1] - y, p[2]) for p in top] for y in (0, h)]
            n0 = len(self.wood.f)
            self.wood.quadgrid(g, lambda i, j: (C[j] * 2.4, i * .5))
            self.wood.facing(n0, lambda p: (-side, 0, 0))
        if s1 == 1.0 and not self.double:
            x, y, z = self.hp(1, 1)
            n0 = len(self.wood.f)
            self.wood.quadgrid([[(q * (x - lean * a), y + h * a, z + .3 * h * a + .5 * (1 - abs(q))) for q in (-1, -.5, 0, .5, 1)] for a in (0, .5, 1)], lambda i, j: (j * .5, i * .5))
            self.wood.facing(n0, lambda p: (0, 0, 1))
            self.wood.tube([(q * (x - lean + .2), y + h + .4 * (1 - q * q), z + .3 * h + .5 * (1 - abs(q))) for q in (-1, -.5, 0, .5, 1)], thick * 1.2, 4, 1, twist=PI / 4)

    def windows(self, y, n, w, h, z=None, span=None, tilt=.2, frame=None, glow=None, asleep=()):
        """A row of lit windows across the stern."""
        x0 = span or self.inside(self.L * .98, y) * .78
        fr, gl = frame or self.iron, glow or self.glow
        for i in range(n):
            x = 0 if n == 1 else -x0 + 2 * x0 * i / (n - 1)
            c, T = V(x, y, (z if z is not None else self.aft(y) + .75)), rotx(tilt)
            (self.m("DarkGlass", "painttar", 20, (.34, .42, .52)) if i in asleep else gl).box(c, (w, h, .3), T)
            for d in (-w / 2, 0, w / 2): fr.box(c + T @ V(d, 0, .14), (.12 * w if d else .07 * w, h * 1.12, .4), T)
            for d in (-h / 2, 0, h / 2): fr.box(c + T @ V(0, d, .14), (w * 1.14, .08 * h, .4), T)

    def house(self, x, z, w, d, y, h, roof=1.0, tex=None, lit=(1, 1, 1, 1), ridge="z", eave=.8, chimney=False):
        """A house on deck: walls, corner posts, windows, a pitched roof. ridge: the way its ridge runs."""
        q = self.wood
        q.box((x, y + h / 2, z), (w, h, d), s=.1)
        for sx in (-1, 1):
            for sz in (-1, 1): q.box((x + sx * w / 2, y + h / 2, z + sz * d / 2), (.6, h + .2, .6))
        r = self.m("Roof", tex or "wood_deck", 20)
        W, D = (w, d) if ridge == "z" else (d, w)
        for sd in (1, -1):
            a = [(sd * (W / 2 + eave), y + h - .2, -D / 2 - eave), (0, y + h + roof * W / 2, -D / 2 - eave), (0, y + h + roof * W / 2, D / 2 + eave), (sd * (W / 2 + eave), y + h - .2, D / 2 + eave)]
            if ridge == "x": a = [(p[2], p[1], p[0]) for p in a]
            a = [V(x + p[0], p[1], z + p[2]) for p in a]
            up = V(0, .35, 0)
            r.loft([[p + up * 2 for p in a], a])
        # gables
        for e in (-1, 1):
            g = [(-W / 2, y + h, e * D / 2), (W / 2, y + h, e * D / 2), (0, y + h + roof * W / 2, e * D / 2)]
            if ridge == "x": g = [(p[2], p[1], p[0]) for p in g]
            n0 = len(q.f)
            q.poly([V(x + p[0], p[1], z + p[2]) for p in g], [(0, 0), (1, 0), (.5, .6)])
            q.facing(n0, lambda p, e=e: (0, 0, e) if ridge == "z" else (e, 0, 0))
        for on, (dx, dz) in zip(lit, ((1, 0), (-1, 0), (0, 1), (0, -1))):
            if on:
                along = d if dx else w
                k = max(1, int(along / 7))
                for i in range(k):
                    o = (i + .5 - k / 2) * along / k
                    c = (x + dx * (w / 2 + .05) + (0 if dx else o), y + h * .56, z + dz * (d / 2 + .05) + (o if dx else 0))
                    self.glow.box(c, (.2 if dx else 1.7, 2.2, 1.7 if dx else .2))
                    self.wood.box((c[0], c[1] - 1.3, c[2]), (.7 if dx else 2.3, .3, 2.3 if dx else .7)); self.wood.box((c[0], c[1] + 1.3, c[2]), (.6 if dx else 2.3, .3, 2.3 if dx else .6))
        if chimney: self.iron.tube([(x + w * .25, y + h, z), (x + w * .25, y + h + roof * W / 2 + 3, z)], .7, 6, up=(0, 0, 1))

    def stairs(self, x, y0, y1, z, dz, w=4, mesh=None):
        n = max(2, int((y1 - y0) / 1.05))
        for i in range(n): (mesh or self.wood).box((x, y0 + (i + .5) * (y1 - y0) / n, z + dz * (i + .5) / n), (w, .35, abs(dz) / n + .3))

    def balusters(self, pts, h=3.0, step=1.6, mesh=None, r=.16):
        """A rail on posts along a line of points."""
        t = mesh or self.wood
        P = [V(*p) for p in pts]
        for a, b in zip(P[:-1], P[1:]):
            k = max(1, int(np.linalg.norm(b - a) / step))
            for i in range(k): q = a + (b - a) * i / k; t.tube([q, q + V(0, h, 0)], r, 4, up=(1, 0, 0), cap=False)
        t.tube([p + V(0, h, 0) for p in P], r * 1.7, 4, twist=PI / 4)

    # ---------------------------------------------------------------- masts, sails, rigging
    def mast(self, z, y0, h, r, rake=.04, mesh=None, x=0, bands=5, xrake=0, breaks=None):
        """breaks: how far above its foot it snaps; the stump under that stays."""
        w = mesh or self.m("Masts", "wood_hull", 40)
        at = lambda y: V(x + xrake * (y - y0), y, z + rake * (y - y0))
        b = (breaks or 0) / h
        w.tube([at(y0 + h * k) for k in np.linspace(b, 1, 6)], [r * (1 - .62 * k) for k in np.linspace(b, 1, 6)], 8, up=(0, 0, 1), s=.09)
        if breaks:
            q = self.m("Stump", "wood_hull", 40)
            q.tube([at(y0), at(y0 + breaks)], [r, r * (1 - .62 * b)], 8, up=(0, 0, 1), s=.09)
            for i in range(6):  # torn wood, hidden inside the mast until it goes
                a = i * 1.05; d = V(math.cos(a), 0, math.sin(a)) * r * .55; q.tube([at(y0 + breaks - r) + d, at(y0 + breaks + r * (1.2 + .9 * (i * 7 % 3))) + d * .7], [r * .3, .01], 3, up=(1, 0, 0), cap=False)
            self.post = dict(z=float(at(y0 + breaks)[2]), foot=y0 + breaks, top=y0 + h)
        for k in np.linspace(.12, .8, bands):
            y, rr = y0 + h * k, r * (1 - .62 * k) * 1.09
            self.iron.loft([ring(at(y - r * .2), rr, 8), ring(at(y + r * .2), rr, 8)], capends=False)
        return at

    def spar(self, a, b, r, mesh=None):
        a, b = V(*a), V(*b)
        (mesh or self.m("Masts", "wood_hull", 40)).tube([a + (b - a) * k for k in np.linspace(0, 1, 5)], [r * q for q in (.5, .9, 1, .85, .4)], 6, up=(0, 0, 1) if abs(b[1] - a[1]) + abs(b[0] - a[0]) > abs(b[2] - a[2]) else (1, 0, 0))

    def cloth(self, name, tint=(1, 1, 1), tex="canvas"):
        return self.m(name, tex, 60, tint)

    def square(self, name, at, y, wt, wb, h, belly, tint=(1, 1, 1), r=None, yard=None, tex="canvas", brace=None, opens=None):
        """A sail hung under its yard, which is braced round to the wind."""
        r = r or .035 * wt + .12
        T, foot = roty(self.brace if brace is None else brace), at(y)
        c = V(0, 0, -r * 2.2 - .3)
        put = lambda q: foot + T @ q
        ym = yard or self.m("Masts", "wood_hull", 40)
        ym.tube([put(c + V(x * wt * 1.08, .04 * wt * (x * x) * -1, abs(x) * .04 * wt)) for x in np.linspace(-1, 1, 7)], [r * q for q in (.45, .75, .95, 1.1, .95, .75, .45)], 6, up=(0, 0, 1))
        m, p = self.cloth(name, tint, tex), c + V(0, -r, -r * .4)
        n, k, rows = 11, 8, []
        for i in range(k):
            v = i / (k - 1)
            w = wt + (wb - wt) * v
            rows.append([put(p + V(a * w * (1 - .035 * math.sin(v * PI)), -h * v * (1 - .10 * (1 - a * a) * v ** 3), -belly * (1 - a * a * .82) * math.sin(min(1, v * 1.02) * PI * .86) ** .8 + .016 * wt * math.sin(a * 14 + v * 3) * (1 - v) ** 1.5)) for a in np.linspace(-1, 1, n)])
        m.quadgrid(rows, lambda i, j: (j / (n - 1) * .98 + .01, 1 - i / (k - 1) * .98 - .01))
        if opens: self.sails.append(dict(name=name, head=(rows[0][0], rows[0][-1]), opens=opens, falls="MastMain" in self._over.values(), tint=tint, tex=tex, drop=h, belly=T @ V(0, 0, -belly), grid=(k, n)))
        return put(c)

    def sheet(self, name, corners, belly=(1, 0, 0), tint=(1, 1, 1), rows=8, cols=8, battens=0, br=.2, tex="canvas", bow=(0, 0, 0, 0), bmesh=None, opens=(0, 1)):
        """A sail between four corners: head fore, head aft, foot aft, foot fore. bow: how far each edge (head, leech, foot, luff) swells out."""
        A, B, C, D = [V(*c) for c in corners]
        b = V(*belly)
        self.sails.append(dict(name=name, head=(A, B), opens=opens, falls="MastMain" in self._over.values(), tint=tint, tex=tex, drop=float(np.linalg.norm(D - A)), belly=b, grid=(rows, cols)))
        g = []
        def out(p, q):
            d = (q - p) / (np.linalg.norm(q - p) + 1e-9)
            return V(0, d[2], -d[1])
        for i in range(rows):
            v, row = i / (rows - 1), []
            for j in range(cols):
                u = j / (cols - 1)
                p = (A * (1 - u) + B * u) * (1 - v) + (D * (1 - u) + C * u) * v
                p = p + b * math.sin(PI * u ** .8) * math.sin(PI * (v * .86 + .07))
                p = p + out(A, B) * bow[0] * math.sin(PI * u) * (1 - v) + out(B, C) * bow[1] * math.sin(PI * v) * u + out(C, D) * bow[2] * math.sin(PI * u) * v + out(D, A) * bow[3] * math.sin(PI * v) * (1 - u)
                row.append(p)
            g.append(row)
        self.cloth(name, tint, tex).quadgrid(g, lambda i, j: (j / (cols - 1) * .96 + .02, 1 - i / (rows - 1) * .96 - .02))
        if battens:
            for i in range(0, rows, max(1, (rows - 1) // battens)):
                (bmesh or self.m("Masts", "wood_hull", 40)).tube(g[i], br, 5, up=(1, 0, 0))
        return g

    def line(self, a, b, r=.1, sag=0.0, n=2, mesh=None):
        a, b = V(*a), V(*b)
        (mesh or self.rope).tube([a + (b - a) * k + V(0, -sag * 4 * k * (1 - k), 0) for k in np.linspace(0, 1, n if sag else 2)], r, 3, cap=False)

    def shrouds(self, at, top, z, n=4, gap=1.7, y=None, r=.12, steps=12, spread=0, up=.6, x0=0, x=None, reach=None):
        # x, y: where the feet stand when it is not her side; reach: height between two ratlines instead of their number
        for sd in (1, -1):
            feet = []
            for i in range(n):
                zz = z + i * gap
                s = float(np.clip(zz / self.L, -1, 1))
                yy = y if y is not None else self.rail(s)
                p = V(x0 + sd * (x if x is not None else self.inside(zz, min(yy, self.rail(s) - .1)) + spread), yy, zz)
                q = at(top) + V(sd * up, 0, .2)
                self.line(p, q, r)
                feet.append((p, q))
                was, self._over = self._over, {}  # bolted to the hull: they stay when the mast goes
                self.iron.box(p + V(0, .1, 0), (4 * r, 6 * r, 4 * r)); self._over = was
            h = feet[0][1][1] - feet[0][0][1]
            for k in np.arange(reach, .95 * h, reach) / h if reach else np.linspace(.06, .92, steps):
                a, b = [f[0] + (f[1] - f[0]) * k for f in (feet[0], feet[-1])]
                self.line(a, b, r * .55)

    # ---------------------------------------------------------------- what a shipwright and a crew leave on a hull
    def at(self, a, u, sd=1, out=0.0):
        """A place on her side and how a thing lies there: x away from her, y up along her side, z along her."""
        p = V(*self.hp(a, u)); f = V(*self.hp(a + .01, u)) - p; f /= np.linalg.norm(f); up = V(*self.hp(a, u + .03)) - p; up /= np.linalg.norm(up); n = np.cross(up, f); n /= np.linalg.norm(n)
        if n[0] < 0: n = -n
        F = V(sd, 1, 1); n, up, f = n * F, up - f * np.dot(up, f), f * F; up = up / np.linalg.norm(up) * F; f = np.cross(n, up)
        return p * F + n * out, np.array([n, up, f]).T

    def moulding(self, u, r, mesh=None, s0=-.97, s1=.97, out=.1):
        """A thick rope or a rounded moulding all along her side."""
        m = mesh or self.rope
        for sd in (1, -1): m.tube([self.at(a, u, sd, out)[0] for a in np.linspace(s0, s1, 22)], r, 5, up=(0, 1, 0))

    def dentils(self, u, n, size, mesh, s0=-.9, s1=.92, out=.12):
        """A carved row of blocks along her side."""
        for sd in (1, -1):
            for a in np.linspace(s0, s1, n): p, R = self.at(a, u, sd, out); mesh.box(p, size, R)

    def scales(self, u, n, k, mesh, s0=-.9, s1=.92, out=.1):
        """A carved row of overlapping leaves: each a lens standing off the plank."""
        for sd in (1, -1):
            for a in np.linspace(s0, s1, n):
                p, R = self.at(a, u, sd, out); mesh.loft([[p + R @ V(h, k * y * .5 * e, k * z * e) for y, z in ((1, .1), (.35, .75), (-.6, .8), (-1.1, 0), (-.6, -.55), (.35, -.5))] for h, e in ((-.08, 1), (.13 * k, .5))])

    def scroll(self, r, w, turns=1.35, tip=None, mesh=None, back=.25):
        """The stem runs up and rolls over like a fern."""
        x, y, z = self.hp(-1, 1); c = V(0, y + r * .75, z + r * back); P = [V(0, y - .5, z - .05)]
        for q in np.linspace(0, 1, 15): e = r * (1 - .80 * q); t = -PI * .75 - q * turns * 2 * PI; P.append(c + V(0, math.sin(t) * e, math.cos(t) * e))
        (mesh or self.wood).tube(P, [w] + list(np.linspace(w, w * .42, 15)), 6, 1.15, up=(1, 0, 0))
        if tip: tip.loft([ring(c + V(x, 0, 0), q, 8, "x") for x, q in ((-w * 1.15, r * .1), (-w * .9, r * .28), (w * .9, r * .28), (w * 1.15, r * .1))])

    def swags(self, u, n, drop, r=.06, s0=-.8, s1=.85):
        """A grab line hung in loops round her, for whoever is in the water."""
        S = np.linspace(s0, s1, n + 1)
        for sd in (1, -1):
            for a, b in zip(S[:-1], S[1:]): self.rope.tube([self.at(a + (b - a) * q, u, sd, .22)[0] - V(0, 4 * drop * q * (1 - q), 0) for q in np.linspace(0, 1, 6)], r, 4, cap=False)
            for a in S: self.iron.box(self.at(a, u, sd, .18)[0], (.2, .22, .16))

    def fender(self, a, r=.5, drop=1.4, sd=1, u=.98):
        """A ball of old rope between her side and the quay."""
        p = self.at(a, u, sd, r * .9)[0]; q = p - V(0, drop, 0); self.line(p - V(sd * r, -.1, 0), q, r * .16)
        self.rope.loft([ring(q + V(0, h * r, 0), r * k, 8) for h, k in ((1.1, .25), (.8, .72), (0, 1), (-.8, .72), (-1.1, .2))])

    def mended(self, spots, tint=(.50, .47, .44)):
        """New planks over old holes: (along, up, length, side). Bare weathered wood on paint, four nails each."""
        w = min(.40, .13 + .028 * self.B); m = self.m("Mended", "wood_deck", 25, tint)
        for i, (a, u, l, sd) in enumerate(spots):
            d = l * .8 / self.L; g = [[(lambda p, R: p + R @ V(o, h * w, 0))(*self.at(q, u, sd, .0)) for q in np.linspace(a - d, a + d, 7)] for o, h in ((-.05, -1), (.13, -.96), (.13, .96), (-.05, 1))]
            n0 = len(m.f); m.quadgrid(g, lambda i, j: (i * .1, j * l * .05)); m.facing(n0, lambda p, sd=sd: (sd, 0, 0))
            for q in (a - d * .85, a + d * .85):
                p, R = self.at(q, u, sd, .14)
                for h in (-.55 * w, .55 * w): self.iron.box(p + R @ V(0, h, 0), (.1, .13, .13), R)

    def plates(self, spots, k=1.0):
        """Iron over the worst places, riveted at the edges."""
        for a, u, w, h, sd in spots:
            p, R = self.at(a, u, sd, .2); self.iron.box(p, (.2 * k, h, w), R)
            for y in (-.4, .4):
                for z in np.linspace(-.42, .42, max(3, int(w / 1.1))): self.iron.box(p + R @ V(.14 * k, y * h, z * w), (.16 * k, .2 * k, .2 * k), R)

    def anchor(self, a, k=1.0, sd=1, u=.9, turn=.5):
        """Catted at the bow, flukes up, its cable running in over the rail."""
        self.__dict__.setdefault("catted", []).append((a, k, sd)); p, R = self.at(a, u, sd, .45 * k); R = R @ rotx(turn); q = lambda y, z: p + R @ V(0, y * k, z * k)
        self.iron.tube([q(1.1, 0), q(-1.9, 0)], .15 * k, 5, up=(1, 0, 0)); self.iron.tube([q(-1.0, -1.35), q(-1.75, -.8), q(-2.0, 0), q(-1.75, .8), q(-1.0, 1.35)], [.06 * k, .15 * k, .19 * k, .15 * k, .06 * k], 5, up=(1, 0, 0)); self.wood.box(q(.85, 0), (.34 * k, .34 * k, 2.3 * k), R)
        self.rope.tube([q(1.1, 0), p + V(-sd * .3 * k, 1.9 * k, .4 * k), p + V(-sd * 1.6 * k, 1.6 * k, 1.4 * k)], .11 * k, 5, cap=False)

    def coil(self, p, r=1.0, n=3, t=.16):
        for i in range(n): self.rope.tube([V(*p) + V(math.cos(q) * r, t + i * t * 1.75, math.sin(q) * r) for q in np.linspace(0, 2 * PI, 12)], t, 4, up=(0, 1, 0), cap=False)

    def fan(self, y, r, mesh, n=9, out=.35, z=None):
        """Carved on the transom: blades spread round a boss, like a scallop."""
        c = V(0, y, (self.aft(y) if z is None else z) + out)
        for t in np.linspace(.06, PI - .06, n):
            d, e = V(math.cos(t), math.sin(t), 0), V(-math.sin(t), math.cos(t), 0); w = r * 1.35 / n
            mesh.loft([[c + d * q * r + e * w * k * s + V(0, 0, h) for s, h in ((-1, -.2), (-.5, .16), (.5, .16), (1, -.2))] for q, k in ((.2, .35), (.7, .95), (.95, .9), (1.04, .3))])
        mesh.loft([ring(c + V(0, 0, h), r * q, 9, "z") for h, q in ((-.2, .25), (.2, .25), (.32, .1))])

    # ---------------------------------------------------------------- fittings
    def lantern(self, x, y, z, k=1.0, foot=None, cage=None):
        ir = self.iron
        if foot is not None:
            f, e = V(*foot), V(x, y + 3.4 * k, z)
            ir.tube(bez([f, f + (e - f) * V(.2, .6, .2) + V(0, 1.5 * k, 0), e + V(0, .9 * k, 0), e], 8), [.34 * k, .3 * k, .28 * k, .25 * k, .22 * k, .2 * k, .18 * k, .16 * k], 5, up=(1, 0, 0))
        c = V(x, y, z)
        ir.loft([ring(c + V(0, .5 * k, 0), .75 * k, 6), ring(c + V(0, .8 * k, 0), .8 * k, 6)])
        self.lamp.loft([ring(c + V(0, .8 * k, 0), .55 * k, 6), ring(c + V(0, 1.7 * k, 0), .72 * k, 6), ring(c + V(0, 2.6 * k, 0), .5 * k, 6)])
        ir.loft([ring(c + V(0, 2.6 * k, 0), .85 * k, 6), ring(c + V(0, 3.4 * k, 0), .12 * k, 6)])
        for a in np.arange(0, 2 * PI - .01, PI / 3 * 2): d = V(math.cos(a), 0, math.sin(a)); (cage or ir).tube([c + d * .7 * k + V(0, .6 * k, 0), c + d * .85 * k + V(0, 1.7 * k, 0), c + d * .65 * k + V(0, 2.7 * k, 0)], .09 * k, 4, up=(0, 0, 1) if abs(d[2]) < .7 else (1, 0, 0))

    def barrel(self, p, r=.95, h=2.3, lay=None):
        p, R = V(*p), np.eye(3) if lay is None else lay
        self.wood.loft([[p + R @ q for q in ring((0, y * h, 0), r * k, 9)] for y, k in ((-.5, .82), (-.28, 1), (0, 1.07), (.28, 1), (.5, .82))])
        for y in (-.33, .33): self.iron.loft([[p + R @ q for q in ring((0, y * h + d, 0), r * 1.04, 9)] for d in (-.13, .13)], capends=False)

    def crate(self, p, s=2.2, turn=0.0):
        self.planks.box(V(*p) + V(0, s / 2, 0), (s, s, s), roty(turn))
        for d in (-1, 1): self.wood.box(V(*p) + V(0, s / 2 + d * s * .42, 0), (s * 1.06, s * .12, s * 1.06), roty(turn))

    def wheel(self, z, y, k=1.0, mesh=None, x=0):
        t = mesh or self.wood
        c = V(x, y + 3.3 * k, z)
        t.tube([c + V(math.cos(a), math.sin(a), 0) * 2.3 * k for a in np.linspace(0, 2 * PI, 19)], .24 * k, 6, up=(0, 0, 1), cap=False)
        for a in np.arange(0, 2 * PI - .01, PI / 4): d = V(math.cos(a), math.sin(a), 0); t.tube([c + d * .3 * k, c + d * 1.8 * k, c + d * 3.1 * k], [.18 * k, .12 * k, .18 * k], 5, up=(0, 0, 1))
        self.wood.box((x, y + 1.6 * k, z - .8 * k), (1.3 * k, 3.2 * k, .9 * k))

    def hatch(self, z, y, w=6, d=6, x=0):
        self.wood.box((x, y + .5, z), (w, 1.0, d))
        self.iron.box((x, y + 1.05, z), (w * .86, .12, d * .86))
        for i in range(-2, 3):
            self.wood.box((x + i * w * .19, y + 1.15, z), (.3, .3, d * .9)); self.wood.box((x, y + 1.15, z + i * d * .19), (w * .9, .3, .3))

    def oars(self, zs, y, out, r=.13, dip=-.6, sweep=0.0):
        for z in zs:
            for sd in (1, -1):
                b = self.inside(z, y)
                a, e = V(sd * (b - 1.6), y + 1.0, z), V(sd * (b + out), dip, z + sweep)
                self.planks.tube([a, a + (e - a) * .8, e], [r, r, r], 5, up=(0, 0, 1))
                self.planks.box(a + (e - a) * .93, (out * .2, .12, r * 6), rotz(math.atan2(e[1] - a[1], e[0] - a[0])))

    def rudder(self, w, t=.7, top=.62, rise=0):
        """Hung on the sternpost and following its line."""
        U = np.linspace(.03, top, 5)
        g = [V(0, *self.hp(1, u)[1:]) + V(0, 0, self.B * .05) for u in U]
        self.wood.loft([[p + V(x * t / 2, 0, dz) for x, dz in ((-1, 0), (1, 0), (.6, w * k), (-.6, w * k))] for p, k in zip(g, (1.0, 1.05, .95, .7, .42))])
        for p, k in zip(g[1:4], (1.05, .95, .7)): self.iron.box(p + V(0, 0, w * k * .45), (t * 1.4, .5, w * k))

    def bow(self, p, yaw, k=1.0, limb=None):
        """A great bow on a stock, looking along its yaw (0 = ahead)."""
        R, p = roty(yaw), V(*p)
        self.wood.box(p, (.9 * k, .8 * k, 6.4 * k), R)
        self.wood.tube([p + R @ V(0, -3 * k, .8 * k), p], .4 * k, 6, up=(1, 0, 0))
        l = limb or self.m("Limbs", "wood_deck", 40)
        for sd in (1, -1):
            l.tube([p + R @ (V(*q) * k) for q in bez([(sd * .3, 0, -2.4), (sd * 1.4, .1, -3.1), (sd * 2.5, .15, -2.5), (sd * 3.1, .15, -1.2)], 8)], [k * q for q in (.55, .5, .46, .42, .36, .3, .2, .1)], 6)
            self.line(p + R @ V(sd * 3.05 * k, .15 * k, -1.2 * k), p + R @ V(0, .3 * k, 1.4 * k), .07 * k)
        self.iron.tube([p + R @ V(0, .55 * k, -4.6 * k), p + R @ V(0, .55 * k, 1.2 * k)], [.1 * k, .1 * k], 5, up=(1, 0, 0))

    def grow(self, k):
        """Her whole body k times as large; people stay as they are."""
        for m in self.meshes.values(): m.v, m.pivot = [p * k for p in m.v], m.pivot * k
        for s in self.sails: s["head"], s["drop"] = tuple(p * k for p in s["head"]), s["drop"] * k
        self.places = {n: V(*p) * k for n, p in self.places.items()}
        if self.post: self.post = {n: q * k for n, q in self.post.items()}
        self.size = k
        return self

    def total(self):
        return sum(len(f) - 2 for m in self.meshes.values() for f in m.f)
