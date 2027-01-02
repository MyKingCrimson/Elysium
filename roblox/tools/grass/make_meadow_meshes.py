#!/usr/bin/env python3
"""Grass meshes v4, the meadow: slim blades that all lean downwind, dark at the root and light at the tip.

    python3 roblox/tools/grass/make_meadow_meshes.py [out.json]

Shapes (each one MeshPart, exactly 1 x 1 x 1 so MeshPart.Size sets its size; the wind blows to +x):
  Clump1..3   24 curved blades, about 2.6 studs wide: moves every frame near the player
  Tuft1..2    the same with straight blades, a third of the triangles: from about 26 studs out
  Sward1..2   150 blades, about 6 studs wide: the thick cover under the clumps and out to the middle distance
  Stand1..2   26 seed stalks with pale golden heads and 20 leaves, about 4 studs wide: the tall patches
  Broad1..2   120 wide blades, about 11 studs wide: the middle distance
  Horizon1..2 130 ragged blades, 34 studs wide: from there to the horizon, never moves

Weeds (own colours in the vertices, Part.Color stays near white): Dock, Thistle, Nettle, Parsley, Bracken,
Bramble, Dandelion, Mullein, Poppy; and Lawn1..2, short even turf with clover for kept places.

Ground in use (GrassGround): Trodden1..2, Joint, Wallweed, Reed, ReedFar, Cattail, Sedge, Lily.

Colour is in the vertices (root to tip, a little different per blade) and multiplies Part.Color, so depth
costs nothing. Normals point up, so grass and ground take the same light.
Writes JSON for meadow_preview.py: { name: { v, n, c, tris } } with flat triangle lists.
"""
import json
import math
import random
import sys

ROOT = (0.36, 0.42, 0.34)
DEEP = (0.17, 0.23, 0.17)  # the near tufts: dark at the root, so the lit tips carry the green
TIP = (1.0, 1.0, 0.92)
HEAD = (1.0, 0.93, 0.74)


def mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def unit(v):
    n = math.sqrt(sum(c * c for c in v)) or 1
    return tuple(c / n for c in v)


class Mesh:
    def __init__(self):
        self.t = []  # triangles of (position, normal, colour)

    def tri(self, *corners):
        self.t.append(corners)

    def blade(self, x, z, h, w, lean, turn, tone, bend=True, tip=TIP, both=True, root=ROOT):
        """lean: studs the tip reaches out (dx, dz); turn: the way its flat side faces."""
        sx, sz = math.cos(turn) * w / 2, math.sin(turn) * w / 2
        n0 = unit((lean[0] * 0.2, 0.9, lean[1] * 0.2))
        n1 = unit((lean[0] * 0.35 + math.sin(turn) * 0.18, 1, lean[1] * 0.35 - math.cos(turn) * 0.18))
        def col(t):
            return tuple(c * tone for c in mix(root, tip, t))
        a, b = ((x - sx, 0, z - sz), n0, col(0)), ((x + sx, 0, z + sz), n0, col(0))
        top = ((x + lean[0], h, z + lean[1]), n1, col(1))
        faces = [(a, b, top)]
        if bend:
            mx, mz, mh = x + lean[0] * 0.34, z + lean[1] * 0.34, h * 0.6
            c, d = ((mx - sx * .8, mh, mz - sz * .8), n1, col(.62)), ((mx + sx * .8, mh, mz + sz * .8), n1, col(.62))
            faces = [(a, b, d), (a, d, c), (c, d, top)]
        for f in faces:
            self.tri(*f)
            if both:
                self.tri(*f[::-1])

    def mat(self, rng, r, y, n, tone):
        """A ragged dark leaf litter just over the ground: what you see between the blades is shade, not bare soil."""
        ring = []
        for i in range(n):
            a = (i + rng.uniform(-.3, .3)) / n * math.tau
            k = r * (rng.uniform(.86, 1) if i % 2 else rng.uniform(.62, .8))
            ring.append((k * math.cos(a), y * .75, k * math.sin(a)))
        for i in range(n):
            self.tri(*[(q, (0, 1, 0), tone) for q in ((0, y, 0), ring[(i + 1) % n], ring[i])])

    def done(self):
        """Stretches the mesh to exactly 1 x 1 x 1 (roots at the bottom) and returns flat lists."""
        ps = [c[0] for t in self.t for c in t]
        ex, ez = [max(max(abs(p[k]) for p in ps) * 2 for k in (0, 2))] * 2 if isinstance(self, Weed) else [max(abs(p[k]) for p in ps) * 2 for k in (0, 2)]
        top = max(p[1] for p in ps)
        v, n, c = [], [], []
        for t in self.t:
            for p, q, k in t:
                v += [round(p[0] / ex, 4), round(p[1] / top, 4), round(p[2] / ez, 4)]
                n += [round(a, 3) for a in q]
                c += [round(min(1, a), 3) for a in k]
        return dict(v=v, n=n, c=c, tris=len(self.t), size=[round(max(ex, ez), 3), round(top, 3)])


def disc(rng, n, r):
    for i in range(n):
        u = math.sqrt((i + 0.5) / n)
        a = i * 2.399963 + rng.uniform(-0.35, 0.35)
        yield u, r * u * math.cos(a), r * u * math.sin(a)


def field(seed, blades, studs, height, width, reach, bend, both=True, spread=0.8, rough=0.3, root=ROOT, mat=False):
    rng = random.Random(seed)
    m = Mesh()
    if mat:
        m.mat(random.Random(seed + 7), studs / 2, .13, 30, (.27, .33, .25))
    waves = [(rng.uniform(.5, 1.1), rng.random() * math.tau, a) for a in (0.4, 1.7, 2.9)]
    for u, x, z in disc(rng, blades, studs / 2 * .94):
        hump = sum(math.sin((x * math.cos(a) + z * math.sin(a)) * f * 6 / studs * 2 + p) for f, p, a in waves) / 3
        h = height * (0.76 + 0.16 * hump + rng.uniform(-rough / 2, rough / 2)) * (1 - 0.28 * u ** 6)
        a = rng.gauss(0, spread)  # downwind, give or take
        r = reach * rng.uniform(0.45, 1.25) * h / height
        m.blade(x, z, h, width * rng.uniform(.75, 1.2), (math.cos(a) * r, math.sin(a) * r), rng.random() * math.tau,
                rng.uniform(.8, 1) if both else rng.uniform(.9, 1), bend, both=both, root=root)
    return m.done()


def clump(seed, bend=True):
    """bend = near the player: 38 fine blades in three heights, the outer ones arching over; else 24 straight ones."""
    rng = random.Random(seed)
    m = Mesh()
    if bend:
        m.mat(random.Random(seed + 7), 1.1, .15, 14, (.25, .31, .23))
    for i, (u, x, z) in enumerate(disc(rng, 38 if bend else 24, 1.05 if bend else .95)):
        h = 1.6 * rng.uniform(.62, 1.05) * (1 - .3 * u ** 3)
        if bend and i % 3 == 2:
            h *= .62  # short ones fill the foot
        a = rng.gauss(0, .85)
        r = h * rng.uniform(.25, .62)
        w = rng.uniform(.065, .125) if bend else rng.uniform(.10, .17)
        m.blade(x, z, h, w, (math.cos(a) * r + x * .22, math.sin(a) * r + z * .22), rng.random() * math.tau, rng.uniform(.8, 1), bend, root=DEEP)
    return m.done()


def stand(seed):
    rng = random.Random(seed)
    m = Mesh()
    for u, x, z in disc(rng, 20, 1.9):  # leaves
        h = 1.7 * rng.uniform(.6, 1)
        a = rng.gauss(0, .8)
        r = h * rng.uniform(.3, .6)
        m.blade(x, z, h, rng.uniform(.13, .19), (math.cos(a) * r, math.sin(a) * r), rng.random() * math.tau, rng.uniform(.62, .85), False)
    for u, x, z in disc(rng, 17, 1.9):  # stalks, each with a slim, ragged, nodding ear
        h = 2.5 * rng.uniform(.74, 1.02)
        a = rng.gauss(0, .5)
        r = h * rng.uniform(.18, .3)
        lx, lz, turn, tone = math.cos(a) * r, math.sin(a) * r, rng.random() * math.tau, rng.uniform(.82, 1)
        m.blade(x, z, h * .9, .045, (lx * .8, lz * .8), turn, tone, False, tip=mix(TIP, HEAD, .4))
        p = (x + lx * .62, h * .7, z + lz * .62)
        q = (x + lx * 1.35, h, z + lz * 1.35)
        n = unit((lx * .3, 1, lz * .3))
        for i in range(5):  # small grains to the left and right in turn, each pointing up along the stalk
            t0, t1 = .1 + i * .17 + rng.uniform(-.04, .04), .1 + i * .17 + rng.uniform(.26, .36)
            side, w = (1 if i % 2 else -1), rng.uniform(.04, .065) * (1 - .1 * i)
            a0, a1 = (tuple(s + (t - s) * v for s, t in zip(p, q)) for v in (t0, t1))
            ox, oz = side * w * math.cos(turn), side * w * math.sin(turn)
            c0, c1 = tuple(k * tone * .72 for k in HEAD), tuple(k * tone * rng.uniform(.85, 1) for k in HEAD)
            f = ((a0, n, c0), ((a0[0] + (a1[0] - a0[0]) * .55 + ox, a0[1] + (a1[1] - a0[1]) * .6, a0[2] + (a1[2] - a0[2]) * .55 + oz), n, c1), (a1, n, c1))
            m.tri(*f)
            m.tri(*f[::-1])
    return m.done()


# ---- weeds: every leaf is a folded diamond (4 triangles seen from both sides), every stem a thin strip -----------------
def rgb(r, g, b):
    return (r / 255, g / 255, b / 255)


class Weed(Mesh):
    """lite = the version for further away: every other leaf, wider and flat, and simpler stems and flowers."""
    lite = False

    def __init__(self, seed):
        super().__init__()
        self.rng = random.Random(seed)
        self.leaves = 0

    def both(self, a, b, c):
        self.tri(a, b, c)
        self.tri(c, b, a)

    def leaf(self, at, way, length, width, col, rise=.3, droop=.25, dark=.6):
        """A leaf from point `at` in direction `way` (angle), rising then drooping, creased along the middle."""
        self.leaves += 1
        if self.lite:
            if self.leaves % 2 == 0:
                return
            width *= 1.7
        c, s = math.cos(way), math.sin(way)
        x, y, z = at
        mid = (x + c * length * .5, y + rise * length, z + s * length * .5)
        end = (x + c * length, y + (rise - droop) * length, z + s * length)
        w = width / 2
        l, r = ((mid[0] - s * w * k, mid[1] + w * .25, mid[2] + c * w * k) for k in (1, -1))
        n = lambda k: unit((-s * k * .35 + c * .1, 1, c * k * .35 + s * .1))
        lo, hi = tuple(v * dark for v in col), col
        if self.lite:
            a, b = (l, n(1), tuple(v * .8 for v in col)), (r, n(-1), tuple(v * .8 for v in col))
            self.both((at, (0, 1, 0), lo), a, b)
            self.both(a, (end, (0, 1, 0), hi), b)
            return
        p, m, q = (at, (0, 1, 0), lo), (mid, (0, 1, 0), tuple(v * .82 for v in col)), (end, (0, 1, 0), hi)
        for v, k in ((l, 1), (r, -1)):
            e = (v, n(k), hi)
            self.both(p, m, e)
            self.both(m, q, e)

    def strap(self, at, way, length, width, col, rise, fall, belly=.45, curl=0.0, dark=.5, rows=5):
        """A real leaf: it rises, bends over and hangs, folded along its rib, widest at `belly`, with a point."""
        rows = 3 if self.lite else rows
        ribs, prev = [], None
        for i in range(rows + 1):
            t = i / rows
            a = way + curl * t
            d = length * t * (1 - .12 * t)
            x, z = at[0] + math.cos(a) * d, at[2] + math.sin(a) * d
            y = at[1] + length * (rise * t * 2 - (rise + fall) * t * t)
            w = width / 2 * (math.sin(math.pi * min(1, t / belly) / 2) if t < belly else math.cos(math.pi / 2 * (t - belly) / (1 - belly)) ** .8)
            w = max(w, width * .07 * (1 - t))
            k = dark + (1 - dark) * min(1, t * 1.6)
            s = (-math.sin(a), math.cos(a))
            edge = [((x + s[0] * w * e, y + w * .38, z + s[1] * w * e), unit((-s[0] * e * .45 + math.cos(a) * .15, 1, -s[1] * e * .45 + math.sin(a) * .15)),
                     tuple(v * k * (1.06 if e > 0 else .86) for v in col)) for e in (1, -1)]
            now = ((x, y, z), (0, 1, 0), tuple(v * k * .8 for v in col)), edge
            if prev:
                for e in (0, 1):
                    self.both(prev[0], prev[1][e], now[0])
                    if i < rows:
                        self.both(prev[1][e], now[1][e], now[0])
            prev = now

    def stalk(self, pts, w0, w1, col, dark=.55):
        """A bent stalk through the points, two crossed ribbons that grow thinner."""
        n = len(pts) - 1
        for i in range(n):
            a, b = pts[i], pts[i + 1]
            u, v = w0 + (w1 - w0) * i / n, w0 + (w1 - w0) * (i + 1) / n
            lo, hi = (tuple(c * (dark + (1 - dark) * k / n) for c in col) for k in (i, i + 1))
            for ox, oz in ((.5, .2),) if self.lite else ((.5, .2), (-.2, .5)):
                q = lambda p, w, s, c: ((p[0] + ox * w * s, p[1], p[2] + oz * w * s), (0, 1, 0), c)
                self.both(q(a, u, -1, lo), q(a, u, 1, lo), q(b, v, 1, hi))
                self.both(q(a, u, -1, lo), q(b, v, 1, hi), q(b, v, -1, hi))

    def bloom(self, at, r, col, heart, petals=5, lift=.35, tilt=(0, 0), ruffle=.12):
        """An open flower of round petals: a shallow bowl, darker towards the heart."""
        x, y, z = at
        a0, lite = self.rng.random() * math.tau, self.lite
        petals = max(4, petals - 2) if lite else petals
        def pt(a, d, h):
            dx, dz = math.cos(a) * d, math.sin(a) * d
            return (x + dx, y + h + dx * tilt[0] + dz * tilt[1], z + dz)
        up, half = (0, 1, 0), math.pi / petals
        for i in range(petals):
            a, k = a0 + i * 2 * half, self.rng.uniform(.86, 1)
            hi, lo = tuple(v * k for v in col), tuple(v * .62 for v in col)
            h = r * lift
            l, m1, rr = (pt(a + s * half * 1.06, r * .8, h * .8 + self.rng.uniform(-1, 1) * ruffle * r) for s in (-1, 0, 1))
            tl, tr = (pt(a + s * half * .55, r * (1 + self.rng.uniform(-.06, .06)), h * 1.25) for s in (-1, 1))
            c = ((x, y, z), up, lo)
            m1 = pt(a, r * .78, h * .55)
            self.both(c, (l, up, tuple(v * .86 for v in hi)), (m1, up, hi))
            self.both(c, (m1, up, hi), (rr, up, tuple(v * .92 for v in hi)))
            if not lite:
                self.both((l, up, hi), (tl, up, hi), (m1, up, hi))
                self.both((tl, up, hi), (tr, up, hi), (m1, up, hi))
                self.both((tr, up, hi), (rr, up, hi), (m1, up, hi))
        self.head((x, y + r * .1, z), r * .3, r * .2, heart, n=6)

    def stem(self, a, b, w, col, dark=.6):
        for ox, oz in ((w * .7, 0),) if self.lite else ((w / 2, 0), (0, w / 2)):
            n = (0, 1, 0)
            lo = tuple(v * dark for v in col)
            p, q = ((a[0] - ox, a[1], a[2] - oz), n, lo), ((a[0] + ox, a[1], a[2] + oz), n, lo)
            self.both(p, q, (b, n, col))

    def head(self, at, r, h, col, top=None, n=5):
        """A flower: a low cone with its point up (or down when h < 0)."""
        n = min(n, 4) if self.lite else n
        x, y, z = at
        a0 = self.rng.random() * math.tau
        rim = [((x + math.cos(a0 + i / n * math.tau) * r, y, z + math.sin(a0 + i / n * math.tau) * r), (0, 1, 0), col) for i in range(n)]
        tip = ((x, y + h, z), (0, 1, 0), top or col)
        for i in range(n):
            self.both(rim[i], rim[(i + 1) % n], tip)

    def column(self, a, b, r, lo, hi, rough=.3, bud=None):
        """A closed flower spike from a to b: one skin with a bumpy outline, thickest low down, pointed at the top."""
        rows, n = (4, 4) if self.lite else (12, 6)
        rings = []
        for i in range(rows):
            u = i / (rows - 1)
            at = tuple(p + (q - p) * u * .94 for p, q in zip(a, b))
            wide = r * (.62 + .38 * math.sin(min(1, u * 2.6) * math.pi / 2)) * (1 - .72 * u ** 1.7)
            ring = []
            for k in range(n):
                w = (k + .5 * (i % 2)) / n * math.tau
                bump = wide * (1 + self.rng.uniform(-rough, rough))
                c = mix(lo, hi, self.rng.random())
                if bud and u > .8:
                    c = mix(c, bud, .75)
                ring.append(((at[0] + math.cos(w) * bump, at[1] + self.rng.uniform(-.03, .03), at[2] + math.sin(w) * bump), unit((math.cos(w) * .5, 1, math.sin(w) * .5)), c))
            rings.append(ring)
        tip = (b, (0, 1, 0), bud or hi)
        for one, two in zip(rings, rings[1:]):
            for k in range(n):
                j = (k + 1) % n
                self.tri(one[k], two[k], one[j])
                self.tri(one[j], two[k], two[j])
        for k in range(n):
            self.tri(rings[-1][k], tip, rings[-1][(k + 1) % n])

    def cup(self, at, r, h, col, heart, n=5):
        """An open flower: petals rise from the stalk to a wide rim that is a little uneven, with a dark heart."""
        n = 4 if self.lite else n
        x, y, z = at
        a0 = self.rng.random() * math.tau
        deep = tuple(v * .72 for v in col)

        def ring(rad, up, turn=0.0):
            return [(x + math.cos(a0 + (i + turn) / n * math.tau) * rad, y + up, z + math.sin(a0 + (i + turn) / n * math.tau) * rad) for i in range(n)]
        foot, rim = ring(r * .34, 0), ring(r, h, .5)
        up = (0, 1, 0)
        for i in range(n):
            j = (i + 1) % n
            self.both((foot[i], up, deep), (foot[j], up, deep), (rim[i], up, col))
            self.both((foot[j], up, deep), (rim[j], up, col), (rim[i], up, col))
        self.head((x, y + h * .3, z), r * .42, h * .2, heart, n=4)


def dock(seed):  # broad leaves on the ground, a rusty seed spike
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(6 if Weed.lite else 9):
        m.strap((0, .04, 0), i * 2.4, r.uniform(1.2, 1.9), r.uniform(.5, .68), mix(rgb(84, 118, 58), rgb(118, 140, 70), r.random()), r.uniform(.45, .8), r.uniform(.05, .25), .42, r.uniform(-.3, .3))
    for k in range(2 if Weed.lite else 3):
        a, h = k * 2.2 + r.random(), r.uniform(1.9, 2.6)
        at = lambda t: (math.cos(a) * .45 * t * t, h * t, math.sin(a) * .45 * t * t)
        m.stalk([at(0), at(.5), at(.9)], .08, .05, rgb(128, 92, 60))
        m.column(at(.42), at(1.04), .1, rgb(84, 52, 40), rgb(146, 98, 64), rough=.6)
    return m.done()


def thistle(seed):
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(7):
        m.leaf((0, .05, 0), i * 2.4, r.uniform(1.0, 1.5), .42, rgb(118, 142, 100), .3, .3)
    for k in range(3):
        a, h = k * 2.1 + r.random(), r.uniform(1.9, 2.9)
        top = (math.cos(a) * .5, h, math.sin(a) * .5)
        m.stem((0, 0, 0), top, .1, rgb(112, 136, 96))
        for i in range(5):
            t = .25 + i * .15
            m.leaf((top[0] * t, h * t, top[2] * t), a + i * 2.4, 1.0 - i * .12, .26, rgb(124, 148, 104), .45, .1)
        m.head(top, .13, -.2, rgb(110, 128, 92))
        m.head((top[0], top[1] + .22, top[2]), .2, -.24, rgb(176, 96, 176), rgb(128, 70, 140))
    return m.done()


def nettle(seed):
    m, r = Weed(seed), random.Random(seed + 1)
    for k in range(6):
        a, d, h = k * 2.4, .12 + .11 * k, r.uniform(1.5, 2.3)
        x, z = math.cos(a) * d, math.sin(a) * d
        top = (x * 1.35, h, z * 1.35)
        m.stem((x, 0, z), top, .08, rgb(92, 112, 62))
        for i in range(4):
            t = .3 + i * .22
            for s in (0, math.pi):
                m.leaf((x * (1 + .35 * t), h * t, z * (1 + .35 * t)), k + i * 1.57 + s, 1.0 - i * .13, .55, rgb(70, 116, 60), .12, .38)
    return m.done()


def parsley(seed):  # white umbels: spokes spread from the top of the stalk, a small dome of flowers on each
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(6):
        m.leaf((0, .1, 0), i * 2.4, r.uniform(.8, 1.2), .4, rgb(108, 146, 82), .5, .3)
    for k in range(3):
        a, h = k * 2.1 + r.random(), r.uniform(2.1, 3.0)
        fork = (math.cos(a) * .42, h * .8, math.sin(a) * .42)
        m.stem((0, 0, 0), fork, .13, rgb(126, 152, 92))
        for i in range(5):
            b, d = a + i * math.tau / 5, .3
            p = (fork[0] + math.cos(b) * d, h + (.07 if i % 2 else 0), fork[2] + math.sin(b) * d)
            m.stem(fork, p, .06, rgb(132, 156, 100), .85)
            m.head(p, .16, .13, rgb(188, 198, 166), rgb(234, 234, 220), 5)
    return m.done()


def bracken(seed):
    """Fern: long fronds that rise, arch over and hang; each side carries tapering leaflets, longest low down."""
    m, r = Weed(seed), random.Random(seed + 1)
    far = Weed.lite
    K = 8
    for k in range(K):
        a, reach, h = k * math.tau / K + r.uniform(-.22, .22), r.uniform(1.6, 2.2), r.uniform(1.3, 1.9)
        if k % 3 == 0:
            reach, h = reach * .7, h * 1.15
        c, s = math.cos(a), math.sin(a)
        at = lambda t: (c * reach * t ** 1.25, h * (1.9 * t - 1.25 * t * t) / .72, s * reach * t ** 1.25)
        col = mix(rgb(74, 112, 52), rgb(118, 144, 70), r.random()) if k != 4 else rgb(142, 112, 66)
        dim = lambda t, e=1.0: tuple(v * (.5 + .5 * t) * e for v in col)
        long = lambda t: .62 * (1 - t) ** .75 * min(1, t * 4) + .03
        if not far:
            m.stalk([at(i / 4 * .98) for i in range(5)], .06, .015, mix(col, rgb(110, 84, 58), .5), .7)
        N = 4 if far else 11
        for i in range(N):
            t = .14 + .84 * i / N
            p, step = at(t), .84 / N
            q = at(min(1, t + step * (1 if far else .8)))
            w = long(t + step * .3)
            for e in (1, -1):
                tip = (p[0] - s * e * w + c * .4 * w, p[1] - .2 * w - .02, p[2] + c * e * w + s * .4 * w)
                n = unit((c * .25 - s * e * .3, 1, s * .25 + c * e * .3))
                m.both((p, (0, 1, 0), dim(t, .75)), (tip, n, dim(min(1, t + .4))), (q, (0, 1, 0), dim(t, .95)))
        # the point of the frond
        p, q = at(.96), at(1.06)
        m.both(((p[0] - s * .04, p[1], p[2] + c * .04), (0, 1, 0), col), (q, (0, 1, 0), col), ((p[0] + s * .04, p[1], p[2] - c * .04), (0, 1, 0), col))
    return m.done()


def bramble(seed):
    """Bramble: long canes arching over each other, leaves in threes all along them, pale flowers and dark berries."""
    m, r = Weed(seed), random.Random(seed + 1)
    far = Weed.lite
    for k in range(7):
        a, reach, h = k * .9 + r.uniform(-.3, .3), r.uniform(1.6, 2.7), r.uniform(.9, 1.6)
        c, s = math.cos(a), math.sin(a)
        bow = r.uniform(-.6, .6)
        at = lambda t: (c * reach * t - s * bow * t * t, h * (4 * t * (1 - t)) ** .8 * (1 - .25 * t) + .05, s * reach * t + c * bow * t * t)
        m.stalk([at(i / (3 if far else 6)) for i in range(4 if far else 7)], .07, .035, rgb(116, 72, 60), .7)
        for i in range(4 if far else 8):
            t = .1 + i * (.24 if far else .115)
            p = at(t)
            col = mix(rgb(62, 96, 48), rgb(104, 130, 64), r.random()) if (i + k * 2) % 9 else rgb(146, 82, 54)
            way = a + (i % 2 * 2 - 1) * r.uniform(.6, 1.2)
            for j in ((0,) if far else (-1, 0, 1)):
                w, l = way + j * 1.0, (.62 if j == 0 else .46) * (1.35 if far else 1)
                x, y, z = p[0] + math.cos(way) * .08, p[1] + .04, p[2] + math.sin(way) * .08
                up, o = (0, 1, 0), lambda ang, d, hh: (x + math.cos(ang) * d, y + hh, z + math.sin(ang) * d)
                lo, tip = ((x, y, z), up, tuple(v * .6 for v in col)), (o(w, l, -.04), up, col)
                rib = (o(w, l * .5, .03), up, tuple(v * .78 for v in col))
                for e in (1, -1):
                    side = (o(w + e * .52, l * .58, .1), unit((-math.sin(w) * e * .35, 1, math.cos(w) * e * .35)), tuple(v * (1.05 if e > 0 else .88) for v in col))
                    if far:
                        m.both(lo, side, tip)
                    else:
                        m.both(lo, side, rib)
                        m.both(rib, side, tip)
        if not far:
            p = at(.8)
            if k % 3 == 0:
                m.bloom((p[0], p[1] + .1, p[2]), .15, rgb(232, 216, 220), rgb(206, 190, 120), 5, .3)
            elif k % 3 == 1:
                for j in range(3):
                    q = (p[0] + r.uniform(-.1, .1), p[1] + .03 + .05 * j, p[2] + r.uniform(-.1, .1))
                    m.head(q, .075, .11, rgb(40, 26, 50), rgb(84, 52, 88), 5)
                    m.head(q, .075, -.07, rgb(40, 26, 50), n=5)
    return m.done()


def dandelion(seed):
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(8):
        m.leaf((0, .03, 0), i * 2.4, r.uniform(.5, .8), .17, rgb(96, 136, 58), .15, .12)
    for k in range(4):
        a, h = k * 1.7, r.uniform(.6, 1.0)
        p = (math.cos(a) * .28, h, math.sin(a) * .28)
        m.stem((0, 0, 0), p, .05, rgb(150, 160, 104))
        if k < 3:
            m.head(p, .19, .06, rgb(232, 190, 62), rgb(246, 214, 96), 6)
        else:
            m.head(p, .2, .2, rgb(226, 226, 218), n=6)
            m.head(p, .2, -.16, rgb(206, 206, 200), n=6)
    return m.done()


def mullein(seed):  # one tall yellow candle over woolly leaves
    m, r = Weed(seed), random.Random(seed + 1)
    lite = Weed.lite
    for i in range(6 if lite else 10):
        k = i / 10
        m.strap((0, .04 + .3 * k, 0), i * 2.4, r.uniform(1.15, 1.5) * (1 - .35 * k), .46, mix(rgb(122, 142, 104), rgb(156, 166, 126), r.random()), .5 + .5 * k, .1, .5, r.uniform(-.2, .2), .5)
    at = lambda t: (.14 * t * t, 3.5 * t, .05 * t)
    m.stalk([at(0), at(.35), at(.7)], .15, .1, rgb(132, 146, 102))
    for i in range(0 if lite else 5):  # small leaves climb the stalk
        m.strap(at(.14 + i * .07), i * 2.4 + 1, .62 - i * .07, .22, rgb(138, 154, 112), .55, .1)
    m.column(at(.42), at(1.02), .12, rgb(112, 118, 66), rgb(158, 152, 84), rough=.4, bud=rgb(140, 150, 92))
    for i in range(9 if lite else 34):  # open flowers up the candle, most of them low
        t = .44 + .44 * (i / (9 if lite else 34)) ** 1.1
        p, a = at(t), i * 2.4
        d = .13 * (1 - .5 * (t - .44))
        q = (p[0] + math.cos(a) * d, p[1], p[2] + math.sin(a) * d)
        w = r.uniform(.1, .135) * (1.6 if lite else 1)  # four petals that face outward and a little up
        out = lambda s, y, f: (q[0] - math.sin(a) * s * w + math.cos(a) * f * w, q[1] + y * w, q[2] + math.cos(a) * s * w + math.sin(a) * f * w)
        n, gold, deep = unit((math.cos(a) * .6, 1, math.sin(a) * .6)), rgb(238, 204, 92), rgb(196, 136, 50)
        rim = [out(s, y, .35) for s, y in ((1, .2), (.35, 1), (-.7, .8), (-1, -.2), (-.3, -1), (.7, -.75))]
        for j in range(6):
            m.both((q, n, deep), (rim[j], n, gold), (rim[(j + 1) % 6], n, gold))
    return m.done()


def poppy(seed):
    m, r = Weed(seed), random.Random(seed + 1)
    lite = Weed.lite
    for i in range(6 if lite else 11):
        m.strap((0, .03, 0), i * 2.4, r.uniform(.55, 1.05), .15 if not lite else .24, mix(rgb(88, 116, 70), rgb(122, 144, 88), r.random()), r.uniform(.5, .9), r.uniform(0, .2), .4, r.uniform(-.5, .5))
    for k in range(5):
        a, h, d = k * 2.4 + r.uniform(-.3, .3), r.uniform(1.75, 2.6), .3 + .13 * k
        sway = r.uniform(-.25, .25)
        at = lambda t: (math.cos(a) * d * t ** 1.6 - math.sin(a) * sway * math.sin(t * 3), h * t, math.sin(a) * d * t ** 1.6 + math.cos(a) * sway * math.sin(t * 3))
        pts = [at(0), at(.5), at(1)] if lite else [at(i / 5) for i in range(6)]
        m.stalk(pts, .06, .035, rgb(112, 132, 84))
        if k == 4:  # one still closed, nodding
            p = at(1)
            m.head((p[0], p[1] - .02, p[2]), .085, -.24, rgb(104, 126, 78), rgb(150, 82, 62), 5)
            continue
        m.bloom(at(1), r.uniform(.25, .32), mix(rgb(196, 58, 44), rgb(218, 92, 62), r.random()), rgb(44, 30, 34), 5, .5, (r.uniform(-.35, .35), r.uniform(-.35, .35)))
    return m.done()


# ---- ground in use: camps, streets, water's edge (placed by GrassGround) ----------------------------------------------
def trodden(seed):
    """Grass that boots have pressed flat: blades lie in every direction, a few stand up again. Takes Part.Color."""
    rng = random.Random(seed)
    m = Mesh()
    for u, x, z in disc(rng, 46, 1.45):
        a = rng.random() * math.tau
        up = rng.random() < .2
        h = rng.uniform(.34, .6) if up else rng.uniform(.05, .16)
        r = rng.uniform(.12, .3) if up else rng.uniform(.5, .95)
        m.blade(x, z, h, rng.uniform(.11, .18), (math.cos(a) * r, math.sin(a) * r), a + math.pi / 2, rng.uniform(.62, 1), False, root=(.5, .5, .42))
    return m.done()


def joint(seed):  # what comes up between two stones: a low rosette and a few blades
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(7):
        m.leaf((r.uniform(-.25, .25), .02, r.uniform(-.06, .06)), i * 2.4, r.uniform(.28, .5), .16, rgb(92, 122, 62), .22, .16)
    for i in range(13):
        a, h = r.random() * math.tau, r.uniform(.35, .85)
        m.blade(r.uniform(-.5, .5), r.uniform(-.07, .07), h, .07, (math.cos(a) * h * .45, math.sin(a) * h * .45), r.random() * 3, r.uniform(.8, 1),
                False, tip=rgb(146, 158, 88), root=rgb(58, 74, 42))
    return m.done()


def wallweed(seed):
    """Pellitory and ivy-leaved toadflax at the foot of a wall. The wall stands on the -z side: all of it leans to +z."""
    m, r = Weed(seed), random.Random(seed + 1)
    for k in range(7):
        x, h = -1.05 + k * .35 + r.uniform(-.1, .1), r.uniform(.6, 1.75) * (1 - .3 * abs(k - 3) / 3)
        top = (x + r.uniform(-.3, .3), h, r.uniform(.2, .6))
        m.stem((x, 0, .05), top, .05, rgb(132, 84, 66))
        for i in range(5):
            t = .22 + i * .19
            m.leaf((x + (top[0] - x) * t, h * t, .05 + top[2] * t), math.pi / 2 + (1 if i % 2 else -1) * r.uniform(.5, 1.25), .5 - i * .05, .3,
                   mix(rgb(82, 112, 60), rgb(116, 134, 68), r.random()), .12, .26)
        if k % 3 == 0:
            m.head((top[0], top[1] + .03, top[2]), .1, .1, rgb(178, 150, 196), rgb(226, 206, 120), 5)
    return m.done()


def reed(seed):
    """Common reed, more than a man high: stiff stalks, long leaves all on the lee side, a brown plume."""
    m, r, lite = Weed(seed), random.Random(seed + 1), Weed.lite
    for u, x, z in disc(r, 13, 1.35):
        h, a = r.uniform(4.6, 7.0) * (1 - .22 * u), r.gauss(0, .5)
        reach = h * r.uniform(.06, .16)
        top = (x + math.cos(a) * reach, h, z + math.sin(a) * reach)
        col = mix(rgb(108, 128, 66), rgb(168, 154, 96), r.random() * .8)
        m.stem((x, 0, z), top, .09, col, .5)
        for i in range(5):
            t = .24 + i * .15
            m.leaf((x + (top[0] - x) * t, h * t, z + (top[2] - z) * t), a + r.uniform(-.8, .8), r.uniform(1.3, 2.1), .17, mix(col, rgb(96, 128, 62), .6), .62, .3)
        if r.random() < .75:
            tan = mix(rgb(142, 112, 88), rgb(178, 150, 112), r.random())
            for i in range(3):  # a loose plume, nodding to the lee side
                m.leaf((top[0], h - .1 + i * .16, top[2]), a + (i - 1) * .5, r.uniform(.75, 1.05), .2, tan, .75, .35)
    return m.done()


def cattail(seed):  # bulrush: broad straight blades and the brown cigar
    m, r = Weed(seed), random.Random(seed + 1)
    for u, x, z in disc(r, 20, .8):
        h, a = r.uniform(3.2, 5.2), r.random() * math.tau
        k = h * r.uniform(.08, .3)
        m.blade(x, z, h, .2, (math.cos(a) * k, math.sin(a) * k), r.random() * 3, r.uniform(.8, 1), True, tip=rgb(140, 156, 88), root=rgb(54, 74, 44))
    for k in range(4):
        a, d, h = k * 1.9 + r.random(), r.uniform(.1, .5), r.uniform(4.3, 5.5)
        x, z = math.cos(a) * d, math.sin(a) * d
        top = (x * 1.5, h, z * 1.5)
        m.stem((x, 0, z), top, .08, rgb(134, 140, 84))
        at = lambda t: tuple(p + (q - p) * t for p, q in zip((x, 0, z), top))
        m.lite = True
        m.column(at(.72), at(.93), .17, rgb(76, 48, 34), rgb(104, 68, 46), rough=.06)
        m.lite = False
    return m.done()


def sedge(seed):  # a dense tussock whose blades fall outward on all sides
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(34):
        a, h = i * 2.4 + r.uniform(-.2, .2), r.uniform(.9, 1.9)
        k = h * r.uniform(.45, .95)
        m.blade(math.cos(a) * .16, math.sin(a) * .16, h, .13, (math.cos(a) * k, math.sin(a) * k), a + math.pi / 2, r.uniform(.74, 1), True,
                tip=rgb(134, 148, 80), root=rgb(48, 64, 38))
    return m.done()


def lily(seed):  # floating leaves with a notch, two flowers
    m, r = Weed(seed), random.Random(seed + 1)
    up = (0, 1, 0)
    for u, x, z in disc(r, 11, 2.3):
        w, a0, n = r.uniform(.42, .8), r.random() * math.tau, 8
        c = mix(rgb(62, 92, 58), rgb(110, 124, 66), r.random())
        y = .03 + .015 * r.random()
        ring = [((x + math.cos(a0 + .25 + i / n * 5.8) * w, y + (.05 if i % 3 == 0 else 0), z + math.sin(a0 + .25 + i / n * 5.8) * w), up, c) for i in range(n + 1)]
        for i in range(n):
            m.both(ring[i], ring[i + 1], ((x, y, z), up, tuple(v * .7 for v in c)))
    for k in range(2):
        a = r.random() * math.tau
        p = (math.cos(a) * 1.1, .05, math.sin(a) * 1.1)
        m.cup(p, .34, .24, rgb(236, 226, 214), rgb(226, 186, 84), 7)
    return m.done()



def build():
    out = {}
    for i in range(2):
        out["Trodden%d" % (i + 1)] = trodden(601 + i)
    for make, seed in ((joint, 621), (wallweed, 628), (reed, 642), (cattail, 649), (sedge, 656), (lily, 663)):
        out[make.__name__.capitalize()] = make(seed)
    Weed.lite = True
    out["ReedFar"] = reed(642)
    Weed.lite = False
    for i in range(3):
        out["Clump%d" % (i + 1)] = clump(401 + i)
    for i in range(2):
        out["Tuft%d" % (i + 1)] = clump(411 + i, False)
        out["Sward%d" % (i + 1)] = field(421 + i, 210, 6.2, 1.25, .14, .55, False, root=(.26, .32, .25), mat=True)
        out["Stand%d" % (i + 1)] = stand(431 + i)
        out["Broad%d" % (i + 1)] = field(441 + i, 120, 11.5, 1.6, .5, .7, False)
        out["Horizon%d" % (i + 1)] = field(451 + i, 130, 36, 2.0, 2.8, 1.2, False, both=False, rough=.4, root=(.66, .7, .62))
        out["Lawn%d" % (i + 1)] = field(461 + i, 340, 5.6, .7, .24, .36, False, rough=.24)
    for i, make in enumerate((dock, thistle, nettle, parsley, bracken, bramble, dandelion, mullein, poppy)):
        for Weed.lite in (False, True):
            out[make.__name__.capitalize() + ("Far" if Weed.lite else "")] = make(501 + i * 7)
    return out


if __name__ == "__main__":
    M = build()
    for k, m in M.items():
        print("%-10s %4d triangles" % (k, m["tris"]))
    if len(sys.argv) > 1:
        json.dump(M, open(sys.argv[1], "w"))
