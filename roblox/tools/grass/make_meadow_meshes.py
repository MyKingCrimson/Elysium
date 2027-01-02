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


def field(seed, blades, studs, height, width, reach, bend, both=True, spread=0.8, rough=0.3, root=ROOT):
    rng = random.Random(seed)
    m = Mesh()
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
    """bend = near the player: 34 fine blades in three heights, the outer ones arching over; else 24 straight ones."""
    rng = random.Random(seed)
    m = Mesh()
    for i, (u, x, z) in enumerate(disc(rng, 34 if bend else 24, .95)):
        h = 1.6 * rng.uniform(.62, 1.05) * (1 - .3 * u ** 3)
        if bend and i % 3 == 2:
            h *= .62  # short ones fill the foot
        a = rng.gauss(0, .85)
        r = h * rng.uniform(.25, .62)
        w = rng.uniform(.065, .125) if bend else rng.uniform(.10, .17)
        m.blade(x, z, h, w, (math.cos(a) * r + x * .22, math.sin(a) * r + z * .22), rng.random() * math.tau, rng.uniform(.78, 1), bend)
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
    for i in range(9):
        m.leaf((0, .05, 0), i * 2.4, r.uniform(1.1, 1.7), r.uniform(.5, .72), rgb(104, 138, 66), r.uniform(.35, .7), r.uniform(.3, .6))
    for k in range(2):
        a, h = r.random() * 6.28, r.uniform(2, 2.6)
        top = (math.cos(a) * .4, h, math.sin(a) * .4)
        m.stem((0, 0, 0), top, .1, rgb(150, 96, 62))
        m.column((top[0] * .45, h * .45, top[2] * .45), (top[0] * 1.03, h * 1.04, top[2] * 1.03), .12, rgb(88, 58, 44), rgb(152, 108, 72), rough=.55)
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
    """Fern: a ring of long fronds that rise, arch over and hang, each a tapering feather with a clear outline."""
    m, r = Weed(seed), random.Random(seed + 1)
    far = Weed.lite
    for k in range(7 if far else 10):
        a, reach, h = k * math.tau / (7 if far else 10) + r.uniform(-.22, .22), r.uniform(1.5, 2.25), r.uniform(1.25, 1.95)
        c, s = math.cos(a), math.sin(a)
        at = lambda t: (c * reach * t ** 1.15, h * math.sin(min(1, t) * 2.35) / 1.0 * (1 if t < .67 else 1 - .25 * (t - .67)), s * reach * t ** 1.15)
        col = rgb(98, 136, 62) if k % 5 else rgb(116, 99, 68)
        dim = lambda t: tuple(v * (.55 + .45 * t) for v in col)
        half = lambda t: .50 * math.sin(math.pi * min(1, (t - .12) / .9) ** .62) * (1 - t) ** .45 + .02  # widest low down, drawn out to a point
        n = lambda side: unit((c * .25 - s * side * .4, 1, s * .25 + c * side * .4))
        if far:
            ts = (.10, .38, .70, 1)
            wide = (.05, .44, .40, .02)
            for t0, t1, w0, w1 in zip(ts, ts[1:], wide, wide[1:]):
                p, q = at(t0), at(t1)
                for side in (1, -1):
                    e, f = ((o[0] - s * side * w, o[1] - .08, o[2] + c * side * w) for o, w in ((p, w0), (q, w1)))
                    m.both((p, (0, 1, 0), dim(t0)), (e, n(side), dim(t0)), (q, (0, 1, 0), dim(t1)))
                    if t1 < 1:
                        m.both((e, n(side), dim(t0)), (f, n(side), dim(t1)), (q, (0, 1, 0), dim(t1)))
            continue
        m.stem((0, 0, 0), at(.34), .07, mix(col, rgb(110, 84, 58), .5))
        m.stem(at(.30), at(.74), .05, col)
        N = 9
        for i in range(N):  # the side leaflets: narrow, close together, shorter towards the tip
            t0 = .20 + .78 * i / N
            t1 = t0 + .78 / N * 1.12
            p, q = at(t0), at(min(1, t1))
            w = half((t0 + t1) / 2)
            for side in (1, -1):
                g = .55 * w  # they point forward
                e = (p[0] - s * side * w + c * g, p[1] - .10 - .12 * t0, p[2] + c * side * w + s * g)
                m.both((p, (0, 1, 0), dim(t0)), (e, n(side), dim(min(1, t0 + .35))), (q, (0, 1, 0), dim(t1)))
    return m.done()


def bramble(seed):
    """Bramble: a few long canes arching low over the ground, small leaves in threes, dark berries."""
    m, r = Weed(seed), random.Random(seed + 1)
    far = Weed.lite
    for k in range(6):
        a, reach, h = k * 1.05 + r.uniform(-.3, .3), r.uniform(1.7, 2.9), r.uniform(.7, 1.35)
        c, s = math.cos(a), math.sin(a)
        bow = r.uniform(-.5, .5)
        at = lambda t: (c * reach * t - s * bow * t * t, h * (4 * t * (1 - t)) ** .8 * (1 - .25 * t) + .06, s * reach * t + c * bow * t * t)
        for i in range(4):
            m.stem(at(i / 4), at((i + 1) / 4), .075, rgb(124, 74, 62), .85)
        for i in range(6):
            t = .14 + i * .155
            p, col = at(t), (rgb(78, 112, 56) if (i + k * 2) % 7 else rgb(118, 92, 58))
            way = a + (i % 2 * 2 - 1) * .95
            for j in ((0,) if far else (-1, 0, 1)):  # three leaflets on one stalk, the middle one longest
                w, l = way + j * 1.05, (.46 if j == 0 else .34) * (1.5 if far else 1)
                m.both((p, (0, 1, 0), tuple(v * .7 for v in col)),
                       ((p[0] + math.cos(w + .42) * l * .62, p[1] + .10, p[2] + math.sin(w + .42) * l * .62), unit((-math.sin(w) * .3, 1, math.cos(w) * .3)), col),
                       ((p[0] + math.cos(w) * l, p[1] + .05, p[2] + math.sin(w) * l), (0, 1, 0), col))
                m.both((p, (0, 1, 0), tuple(v * .7 for v in col)),
                       ((p[0] + math.cos(w) * l, p[1] + .05, p[2] + math.sin(w) * l), (0, 1, 0), col),
                       ((p[0] + math.cos(w - .42) * l * .62, p[1] + .10, p[2] + math.sin(w - .42) * l * .62), unit((math.sin(w) * .3, 1, -math.cos(w) * .3)), tuple(v * .88 for v in col)))
        if k % 2 == 0 and not far:
            p = at(.86)
            m.head((p[0], p[1] + .02, p[2]), .10, .17, rgb(52, 30, 58), rgb(92, 56, 92), 4)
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
    for i in range(8):
        m.leaf((0, .05, 0), i * 2.4, r.uniform(.9, 1.3), .42, rgb(148, 162, 118), .4, .35, .7)
    m.stem((0, 0, 0), (.1, 3.5, 0), .16, rgb(140, 152, 104))
    m.column((.045, 1.5, 0), (.1, 3.55, 0), .17, rgb(150, 116, 48), rgb(230, 200, 98), rough=.5, bud=rgb(146, 154, 92))
    return m.done()


def poppy(seed):
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(6):
        m.leaf((0, .05, 0), i * 2.4, r.uniform(.5, .9), .16, rgb(108, 134, 82), .5, .2)
    for k in range(5):  # tall enough that the stems stand clear of the grass
        a, h, d = k * 2.4, r.uniform(1.9, 2.7), .3 + .09 * k
        p = (math.cos(a) * d, h, math.sin(a) * d)
        m.stem((0, 0, 0), p, .1, rgb(134, 154, 96), .75)
        m.stem(p, (0, 0, 0), .075, rgb(134, 154, 96), 1)  # and one that is widest under the flower
        m.cup(p, .17, .19, rgb(206, 74, 54), rgb(70, 34, 36))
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
        out["Sward%d" % (i + 1)] = field(421 + i, 150, 6.2, 1.25, .2, .5, False)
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
