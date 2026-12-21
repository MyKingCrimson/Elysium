#!/usr/bin/env python3
"""Builds the Alchemy flower meshes (low-poly, flat, both sides modelled like the grass sprigs).

    python3 roblox/tools/alchemy/make_flowers.py

Every flower is a few parts that take one colour each, so Roblox can tint them with
MeshPart.Color like the grass: Stem (stalk and leaves), Bloom (petals), Heart (centre,
seed head or glow). Each part is written as its own OBJ, scaled into a unit box, and
roblox/assets/flowers/flowers.json keeps each part's size and its centre offset from the
flower's root (studs, root on the ground at 0,0,0), so the game can put the parts back
together. Sizes are in studs at scale 1 (a Roblox character is about 5 studs tall).
"""
import json
import math
import os
import random

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("FLOWERS_OUT") or os.path.join(HERE, "..", "..", "assets", "flowers")


class Mesh:
    def __init__(self):
        self.v, self.f = [], []

    def tri(self, a, b, c, both=True):
        i = len(self.v)
        self.v += [a, b, c]
        self.f.append((i, i + 1, i + 2))
        if both:
            self.f.append((i, i + 2, i + 1))

    def quad(self, a, b, c, d, both=True):
        self.tri(a, b, c, both)
        self.tri(a, c, d, both)

    def add(self, other):
        base = len(self.v)
        self.v += other.v
        self.f += [(a + base, b + base, c + base) for a, b, c in other.f]


def rot_y(p, a):
    c, s = math.cos(a), math.sin(a)
    return (p[0] * c + p[2] * s, p[1], -p[0] * s + p[2] * c)


def add3(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def lerp3(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


# ---------------------------------------------------------------- primitives
# Closed shapes (stalks, balls, bells' outsides) are drawn from outside only; the triangles that
# saves pay for a crease down every petal and leaf, so each catches the light in two tones.
def sub3(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul3(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def unit(a):
    n = math.sqrt(sum(x * x for x in a)) or 1
    return (a[0] / n, a[1] / n, a[2] / n)


def put(dst, src, at, axis=(0, 1, 0), scale=1.0, spin=0.0):
    """Copies src into dst with its up axis turned to `axis`: heads are modelled upright, then aimed."""
    y = unit(axis)
    x = cross(y, (0, 0, 1))
    x = unit(x) if math.sqrt(sum(c * c for c in x)) > 0.05 else (1, 0, 0)
    z = cross(x, y)
    out = Mesh()
    for v in src.v:
        v = rot_y(v, spin)
        out.v.append(add3(at, mul3(tuple(x[i] * v[0] + y[i] * v[1] + z[i] * v[2] for i in range(3)), scale)))
    out.f = list(src.f)
    dst.add(out)


def tube(m, pts, r0, r1, sides=4, cap=True):
    """Tapered stem through pts, its rings square to the path so bends stay smooth."""
    n = len(pts)
    prev, rings = None, []
    for k, p in enumerate(pts):
        d = unit(sub3(pts[min(n - 1, k + 1)], pts[max(0, k - 1)]))
        side = prev or ((1, 0, 0) if abs(d[0]) < 0.8 else (0, 0, 1))
        side = unit(sub3(side, mul3(d, sum(side[i] * d[i] for i in range(3)))))
        prev = side
        up = cross(d, side)
        r = r0 + (r1 - r0) * k / (n - 1)
        rings.append([add3(p, add3(mul3(side, math.cos(a) * r), mul3(up, math.sin(a) * r)))
                      for a in (s / sides * math.tau for s in range(sides))])
    for k in range(n - 1):
        for s in range(sides):
            a, b = rings[k][s], rings[k][(s + 1) % sides]
            c, d = rings[k + 1][(s + 1) % sides], rings[k + 1][s]
            m.quad(a, b, c, d, both=False)
    if cap:
        for s in range(1, sides - 1):
            m.tri(rings[-1][0], rings[-1][s], rings[-1][s + 1], both=False)
    return pts[-1]


def stalk(m, base, top, r0, r1, sides=3, bend=(0, 0, 0), segs=3):
    """Tapered stem from base to top, bowed by bend at the middle."""
    pts = []
    for k in range(segs + 1):
        t = k / segs
        bow = 4 * t * (1 - t)
        pts.append(add3(lerp3(base, top, t), mul3(bend, bow)))
    return tube(m, pts, r0, r1, sides, cap=False)


def on_stalk(base, top, bend, t):
    """A point on a stalk() with this bend, so leaves sit on the stem and not beside it."""
    return add3(lerp3(base, top, t), mul3(bend, 4 * t * (1 - t)))


def crook(m, base, top, yaw, drop, out, r0, r1, sides=3, segs=3, bend=0.08):
    """A stem that rises from base to top, then bows over towards yaw and hangs `drop` below the top.
    Returns the hanging end."""
    d = (math.cos(yaw), 0, math.sin(yaw))
    pts = []
    for k in range(segs + 1):
        t = k / segs
        pts.append(add3(lerp3(base, top, t), mul3(d, -bend * 4 * t * (1 - t))))
    pts.append(add3(top, (d[0] * out * 0.55, out * 0.28, d[2] * out * 0.55)))
    pts.append(add3(top, (d[0] * out, -drop * 0.3, d[2] * out)))
    pts.append(add3(top, (d[0] * out * 1.05, -drop, d[2] * out * 1.05)))
    return tube(m, pts, r0, r1, sides, cap=False)


def leaf(m, root, yaw, length, width, lift=0.35, droop=0.3, segs=3, fold=0.3, belly=0.45, jag=0.0):
    """Lance leaf with a sunk midrib, rising then drooping. belly = where it is widest;
    jag > 0 gives spiny edges (thistles)."""
    out = (math.cos(yaw), 0, math.sin(yaw))
    side = (-out[2], 0, out[0])
    rows = []
    for k in range(segs + 1):
        t = k / segs
        c = (root[0] + out[0] * length * t, root[1] + length * (lift * t - droop * t * t), root[2] + out[2] * length * t)
        u = t / belly * 0.5 if t < belly else 0.5 + (t - belly) / (1 - belly) * 0.5
        half = width / 2 * max(0.14 if k == 0 else 0, math.sin(math.pi * u) ** 0.8)
        if jag and 0 < k < segs:
            half *= 1 + jag if k % 2 else 1 - jag
        up = half * fold * 2
        rows.append((add3(c, add3(mul3(side, -half), (0, up, 0))), c, add3(c, add3(mul3(side, half), (0, up, 0)))))
    for k in range(segs):
        (al, am, ar), (bl, bm, br) = rows[k], rows[k + 1]
        if k == segs - 1:
            m.tri(al, am, bm)
            m.tri(am, ar, bm)
        else:
            m.quad(al, am, bm, bl)
            m.quad(am, ar, br, bm)


def petal(m, centre, yaw, length, width, tilt, cup=0.0, tip_curl=0.0, detail=None, tip=1.0, belly=0.6):
    """Creased petal from the centre outwards, tilted up by tilt (radians). cup lifts the edges,
    tip_curl lifts (or drops) the end. detail 2 has a waist and shoulders, 1 is a four-triangle
    kite for small petals. tip < 1 pulls the point in, for a notched end."""
    if detail is None:
        detail = 2 if length >= 0.2 else 1
    w = width / 2

    def place(r, s, lift):
        n = lift  # lift is measured square to the petal, so cupping works on upright petals too
        x = r * math.cos(tilt) - n * math.sin(tilt)
        y = r * math.sin(tilt) + n * math.cos(tilt)
        return add3(centre, rot_y((x, y, s), -yaw))

    def row(t, half):
        c = tip_curl * t * t
        return place(length * t, -half, cup * half + c), place(length * t, 0, c), place(length * t, half, cup * half + c)
    root = place(0, 0, 0)
    end = place(length * tip, 0, tip_curl)
    if detail == 1:
        l, c, r = row(belly, w)
        m.tri(root, c, l)
        m.tri(root, r, c)
        m.tri(l, c, end)
        m.tri(c, r, end)
        return
    l1, c1, r1 = row(belly * 0.55, w * 0.72)
    l2, c2, r2 = row(min(0.86, belly * 1.25), w)
    m.tri(root, c1, l1)
    m.tri(root, r1, c1)
    m.quad(l1, c1, c2, l2)
    m.quad(c1, r1, r2, c2)
    m.tri(l2, c2, end)
    m.tri(c2, r2, end)


def rosette(m, centre, n, length, width, tilt, cup=0.0, curl=0.0, phase=0.0, rng=None, **kw):
    for k in range(n):
        j = (rng.random() - 0.5) * 0.25 if rng else 0
        petal(m, centre, phase + k / n * math.tau + j, length * (1 + j * 0.4), width, tilt + j * 0.3, cup, curl, **kw)


def lathe(m, at, profile, sides, both=False, twist=0.0):
    """Turned shape: profile is (height, radius) from the bottom up; radius 0 at an end closes it."""
    rows = []
    for i, (y, r) in enumerate(profile):
        if r <= 0:
            rows.append([add3(at, (0, y, 0))])
        else:
            rows.append([add3(at, (math.cos(a) * r, y, math.sin(a) * r))
                         for a in ((s + twist * i) / sides * math.tau for s in range(sides))])
    for lo, hi in zip(rows, rows[1:]):
        for s in range(sides):
            t = (s + 1) % sides
            if len(lo) == 1:
                m.tri(lo[0], hi[s], hi[t], both)
            elif len(hi) == 1:
                m.tri(lo[t], lo[s], hi[0], both)
            else:
                m.tri(lo[t], lo[s], hi[s], both)
                m.tri(lo[t], hi[s], hi[t], both)
    return rows


def ball(m, centre, r, rings=4, sides=6, squash=1.0, spike=0.0, rng=None):
    """Low-poly bead; rings=2 is a gem."""
    prof = []
    for i in range(rings + 1):
        lat = math.pi * i / rings - math.pi / 2
        prof.append((math.sin(lat) * r * squash, 0 if i in (0, rings) else math.cos(lat) * r))
    lathe(m, centre, prof, sides, twist=0.5)


def bell(m, mouth, length, radius, n=5, flare=0.35, fine=True):
    """Hanging bell: a round shoulder, a waist, and n pointed lobes curling out at the mouth."""
    prof = [(0, radius), (length * 0.5, radius * 0.78), (length * 0.86, radius * 0.6), (length, 0)] if fine else \
        [(0, radius), (length * 0.68, radius * 0.72), (length, 0)]
    rows = lathe(m, mouth, prof, n)
    for k in range(n):
        am = (k + 0.5) / n * math.tau
        r = radius * (1 + flare)
        lip = add3(mouth, (math.cos(am) * r, -length * 0.16, math.sin(am) * r))
        m.tri(rows[0][k], rows[0][(k + 1) % n], lip)


# ---------------------------------------------------------------- flowers
def leaves_round(stem, rng, root, n, length, width, lift=0.3, droop=0.4, y0=0.0):
    for k in range(n):
        leaf(stem, add3(root, (0, y0 + rng.random() * 0.05, 0)), k / n * math.tau + rng.random() * 0.5, length * (0.8 + rng.random() * 0.4), width, lift, droop)


def marigold(rng):  # Wayside Marigold: orange-gold ray flower, the Gilded Path's verges
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    leaves_round(stem, rng, (0, 0, 0), 5, 0.5, 0.17, lift=0.6, droop=0.55)
    head_b, head_h = Mesh(), Mesh()
    rosette(head_b, (0, 0, 0), 12, 0.25, 0.1, 0.12, cup=0.35, curl=-0.03, rng=rng, detail=1, belly=0.68)
    rosette(head_b, (0, 0.025, 0), 9, 0.17, 0.09, 0.5, cup=0.35, phase=0.3, rng=rng, detail=1, belly=0.65)
    lathe(head_h, (0, 0.0, 0), [(0.0, 0.055), (0.055, 0.075), (0.085, 0.045), (0.07, 0)], 7, twist=0.5)
    for (ox, oz), h, sc, aim in [((0.02, 0), 1.25, 1.0, (0.25, 1, 0.1)), ((0.3, 0.14), 0.98, 0.88, (0.6, 1, 0.3)), ((-0.24, -0.2), 0.78, 0.74, (-0.6, 1, -0.45))]:
        base = (ox * 0.15, 0, oz * 0.15)
        top = stalk(stem, base, (ox, h, oz), 0.03, 0.02, sides=4, bend=(-ox * 0.35, 0, -oz * 0.35))
        for k in range(2):  # small leaves clasping the stem
            leaf(stem, on_stalk(base, top, (-ox * 0.35, 0, -oz * 0.35), 0.38 + k * 0.24), rng.random() * math.tau, 0.2, 0.07, 0.7, 0.5, segs=2)
        lathe(stem, add3(top, (0, -0.035, 0)), [(-0.02, 0.02), (0.045, 0.06)], 5)  # green cup under the head
        put(bloom, head_b, top, aim, sc, rng.random() * 2)
        put(heart, head_h, top, aim, sc)
    return stem, bloom, heart


def rainbell(rng):  # Rainbell: blue nodding bells, Orchard meadows after the steady rain
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    leaves_round(stem, rng, (0, 0, 0), 5, 0.62, 0.09, lift=0.95, droop=0.9)
    for yaw, h, reach, n in [(0.5, 1.3, 0.42, 6), (2.9, 1.0, 0.34, 5)]:
        d = (math.cos(yaw), 0, math.sin(yaw))
        # the stem bows over under the weight of its bells
        path = [(0, 0, 0)] + [(d[0] * reach * t ** 2.2, h * (math.sin(t * 1.95) / math.sin(1.571)), d[2] * reach * t ** 2.2) for t in (0.25, 0.5, 0.7, 0.85, 1.0)]
        tube(stem, path, 0.028, 0.012, 4)
        side = (-d[2], 0, d[0])
        for b in range(n):  # biggest bells lowest, a closed bud at the tip
            t = 0.36 + 0.64 * b / (n - 1)
            ts = [0, 0.25, 0.5, 0.7, 0.85, 1.0]
            for i in range(5):
                if ts[i] <= t <= ts[i + 1]:
                    p = lerp3(path[i], path[i + 1], (t - ts[i]) / (ts[i + 1] - ts[i]))
            sc = 1.0 - 0.45 * b / (n - 1)
            s = 1 if b % 2 else -1
            hang = add3(p, (d[0] * 0.06 + side[0] * 0.09 * s, -0.24 * sc, d[2] * 0.06 + side[2] * 0.09 * s))
            neck = add3(hang, (0, 0.17 * sc, 0))
            tube(stem, [p, add3(lerp3(p, neck, 0.6), (0, 0.035, 0)), neck], 0.011, 0.014, 3, cap=False)
            if b == n - 1:
                lathe(bloom, hang, [(0.0, 0), (0.06, 0.035), (0.13, 0.02), (0.15, 0)], 5)
            else:
                bell(bloom, hang, 0.19 * sc, 0.066 * sc, n=5, flare=0.65)
                ball(heart, add3(hang, (0, -0.02 * sc, 0)), 0.024 * sc, rings=2, sides=4, squash=1.7)
    return stem, bloom, heart


def thistle(rng):  # Vintner's Thistle: purple thistle of the Vessina causse
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(6):  # spiny rosette
        leaf(stem, (0, 0.02, 0), k / 6 * math.tau + rng.random() * 0.4, 0.55, 0.24, 0.45, 0.45, segs=5, jag=0.35)
    hh, hb = Mesh(), Mesh()
    lathe(hh, (0, 0, 0), [(-0.02, 0.03), (0.05, 0.098), (0.13, 0.085), (0.19, 0.05)], 7, twist=0.5)
    for row, (y, r, ln) in enumerate([(0.03, 0.09, 0.085), (0.1, 0.09, 0.08), (0.165, 0.065, 0.07)]):  # overlapping bracts ending in spines
        for k in range(7):
            a = (k + row * 0.5) / 7 * math.tau
            sp = 0.26
            p = [(math.cos(a + o) * r, y, math.sin(a + o) * r) for o in (-sp, sp)]
            hh.tri(p[1], p[0], (math.cos(a) * (r + ln * 0.62), y + ln * 0.75, math.sin(a) * (r + ln * 0.62)))
    for ring, (n, r0, r1, h) in enumerate([(13, 0.05, 0.15, 0.31), (9, 0.035, 0.085, 0.36), (5, 0.012, 0.03, 0.37)]):  # the brush
        for k in range(n):
            a = (k + ring * 0.4) / n * math.tau + rng.random() * 0.15
            w = math.pi / n * 0.95
            hh2 = h * (0.93 + rng.random() * 0.12)
            hb.tri((math.cos(a - w) * r0, 0.17, math.sin(a - w) * r0), (math.cos(a + w) * r0, 0.17, math.sin(a + w) * r0), (math.cos(a) * r1, hh2, math.sin(a) * r1))
    for (ox, oz, h, sc) in [(0, 0, 1.36, 1.1), (0.27, -0.12, 1.02, 0.9), (-0.2, 0.24, 0.8, 0.78)]:
        top = stalk(stem, (0, 0.0, 0), (ox, h, oz), 0.036, 0.024, sides=4, bend=(ox * 0.3, 0, oz * 0.3))
        for k in range(2):
            leaf(stem, on_stalk((0, 0, 0), top, (ox * 0.3, 0, oz * 0.3), 0.42 + k * 0.24), rng.random() * math.tau, 0.27, 0.12, 0.5, 0.35, segs=3, jag=0.3)
        aim = (ox * 1.2, 1, oz * 1.2)
        put(heart, hh, top, aim, sc)
        put(bloom, hb, top, aim, sc, rng.random())
    return stem, bloom, heart


def duskrose(rng):  # Duskrose: wine-red rose of Vessina that opens after sunset
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    top = stalk(stem, (0, 0, 0), (0.08, 1.32, 0.05), 0.032, 0.024, sides=4, bend=(0.1, 0, -0.06), segs=4)
    for k in range(5):
        p = on_stalk((0, 0, 0), top, (0.1, 0, -0.06), 0.2 + k * 0.14)
        leaf(stem, p, k * 2.3, 0.3, 0.17, 0.45, 0.4, belly=0.4)
    for k in range(4):  # thorns
        p = on_stalk((0, 0, 0), top, (0.1, 0, -0.06), 0.14 + k * 0.2)
        a = k * 2.0 + 1
        stem.tri(add3(p, (0, 0.035, 0)), add3(p, (0, -0.025, 0)), add3(p, (math.cos(a) * 0.075, 0.03, math.sin(a) * 0.075)))
    rose_head(bloom, heart, rng, top, (0.35, 1, 0.1), 1.0)
    for k in range(5):  # sepals
        petal(stem, add3(top, (0, -0.01, 0)), k / 5 * math.tau + 0.3, 0.2, 0.06, -0.35, tip_curl=-0.03, detail=1, belly=0.4)
    return stem, bloom, heart


def rose_head(bloom, heart, rng, at, aim, sc):
    """A rose: outer petals laid open and rolled back, inner ones standing closer round the heart."""
    b, h = Mesh(), Mesh()
    for layer, (n, ln, w, tilt, cup, curl, y) in enumerate([
            (5, 0.29, 0.29, 0.22, 0.3, -0.05, 0.0), (5, 0.25, 0.25, 0.62, 0.45, -0.035, 0.02),
            (4, 0.2, 0.21, 1.0, 0.6, -0.01, 0.035), (3, 0.17, 0.16, 1.3, 0.75, 0.0, 0.05)]):
        rosette(b, (0, y, 0), n, ln, w, tilt, cup=cup, curl=curl, phase=layer * 0.62, rng=rng, detail=2 if layer < 2 else 1, tip=0.95, belly=0.66)
    ball(h, (0, 0.13, 0), 0.042, rings=3, sides=5, squash=1.5)
    put(bloom, b, at, aim, sc)
    put(heart, h, at, aim, sc)


def bonebell(rng):  # Bonebell heather: bone-white bell heather of Siren's End
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(7):
        a = k / 7 * math.tau + rng.random() * 0.5
        h = 0.68 + rng.random() * 0.36
        reach = 0.24 + rng.random() * 0.16
        # wiry sprays that splay from one woody foot
        path = [(math.cos(a) * r, y, math.sin(a) * r) for r, y in ((0.04, 0), (0.04 + reach * 0.22, h * 0.45), (0.04 + reach * 0.62, h * 0.8), (0.04 + reach, h))]
        tube(stem, path, 0.022, 0.008, 3)
        for b in range(5):
            leaf(stem, lerp3(path[0], path[1], 0.3 + b * 0.2) if b < 4 else path[1], a + b * 2.4, 0.09, 0.03, 1.0, 0.3, segs=1)
        for b in range(5):  # bells crowd the top of each spray, smaller to the tip
            t = b / 4
            p = lerp3(path[1], path[2], t * 2) if t <= 0.5 else lerp3(path[2], path[3], t * 2 - 1)
            sc = 1.15 - 0.45 * t
            aa = a + b * 2.4
            hang = add3(p, (math.cos(aa) * 0.05, -0.085 * sc, math.sin(aa) * 0.05))
            bell(bloom, hang, 0.095 * sc, 0.042 * sc, n=4, flare=0.35, fine=False)
            ball(heart, add3(hang, (0, -0.012, 0)), 0.013, rings=2, sides=3, squash=1.6)
        ball(bloom, path[3], 0.022, rings=2, sides=4, squash=1.5)
    return stem, bloom, heart


def thrift(rng):  # Stormthrift: pink pom-poms over a grass cushion, StormWall's cliffs
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(16):  # dense cushion, all combed a little downwind
        a = k * 2.39996
        r = 0.16 * math.sqrt((k + 0.5) / 16)
        leaf(stem, (math.cos(a) * r, 0, math.sin(a) * r), a, 0.27 + rng.random() * 0.08, 0.045, 1.5 - k * 0.03, 0.8, segs=2)
    head, collar = Mesh(), Mesh()
    lathe(head, (0, 0, 0), [(-0.015, 0.055), (0.045, 0.08), (0.09, 0.045), (0.105, 0)], 6, twist=0.5)
    for k in range(16):  # little open florets packed over the dome
        u = (k + 0.5) / 16
        y, a = 1 - u * 1.2, k * 2.39996
        rr = math.sqrt(max(0, 1 - y * y))
        n = (math.cos(a) * rr, y, math.sin(a) * rr)
        c = add3((0, 0.035, 0), mul3(n, 0.078))
        f = Mesh()
        ring = []
        for j in range(6):
            rad = 0.042 if j % 2 == 0 else 0.024
            ring.append((math.cos(j / 6 * math.tau) * rad, 0.024 if j % 2 == 0 else 0.01, math.sin(j / 6 * math.tau) * rad))
        for j in range(3):
            f.tri((0, 0, 0), ring[(j * 2 + 1) % 6], ring[j * 2], both=False)
            f.tri((0, 0, 0), ring[j * 2], ring[(j * 2 - 1) % 6], both=False)
        put(head, f, c, n, 1.0, rng.random())
    for k in range(6):  # papery collar
        petal(collar, (0, 0.0, 0), k / 6 * math.tau, 0.085, 0.07, -0.25, detail=1)
    for k in range(5):
        a = k / 5 * math.tau + rng.random() * 0.6
        r = 0.16 + rng.random() * 0.13
        h = 0.62 + rng.random() * 0.34
        lean = (math.cos(a) * r + 0.07, h, math.sin(a) * r)  # the wind never stops
        top = stalk(stem, (math.cos(a) * r * 0.3, 0, math.sin(a) * r * 0.3), lean, 0.016, 0.011, segs=3, bend=(-0.05, 0, 0))
        aim = (math.cos(a) * 0.3 + 0.25, 1, math.sin(a) * 0.3)
        sc = 0.9 + rng.random() * 0.25
        put(bloom, head, top, aim, sc, rng.random() * 3)
        put(heart, collar, top, aim, sc)
    return stem, bloom, heart


def saltstar(rng):  # Saltstar: white star flowers on the dunes, grey succulent leaves
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for ring, (n, ln, w, lift) in enumerate([(7, 0.34, 0.13, 0.3), (5, 0.22, 0.1, 0.8)]):  # fleshy double rosette
        for k in range(n):
            leaf(stem, (0, 0.02 + ring * 0.02, 0), (k + ring * 0.5) / n * math.tau, ln, w, lift, 0.25, segs=3, fold=0.45, belly=0.62)
    for k in range(4):
        a = k / 4 * math.tau + 0.4
        r = 0.23 + (k % 2) * 0.06
        top = stalk(stem, (0, 0, 0), (math.cos(a) * r, 0.42 + rng.random() * 0.22, math.sin(a) * r), 0.022, 0.016, segs=3, bend=(-math.cos(a) * 0.05, 0.02, -math.sin(a) * 0.05))
        b, h = Mesh(), Mesh()
        rosette(b, (0, 0, 0), 5, 0.16, 0.075, 0.2, cup=0.5, curl=-0.02, rng=rng, detail=1, belly=0.42)
        ball(h, (0, 0.02, 0), 0.026, rings=2, sides=5, squash=0.7)
        for j in range(5):  # stamens
            aa = (j + 0.5) / 5 * math.tau
            h.tri((0, 0.02, 0), (math.cos(aa) * 0.012, 0.03, math.sin(aa) * 0.012), (math.cos(aa) * 0.05, 0.07, math.sin(aa) * 0.05))
        aim = (math.cos(a) * 0.45, 1, math.sin(a) * 0.45)
        put(bloom, b, top, aim, 1.0, k)
        put(heart, h, top, aim)
    return stem, bloom, heart


def feymoss(rng):  # Feymoss: the visionary moss of old trunks and shadowed stones (Arrendell's narcotic)
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    lumps = [((0, 0), 0.3, 0.2), ((0.3, 0.1), 0.2, 0.13), ((-0.22, 0.24), 0.21, 0.14), ((-0.18, -0.25), 0.19, 0.11), ((0.16, -0.28), 0.16, 0.09)]

    def surface(k, u, a):
        (x, z), r, h = lumps[k]
        return (x + math.cos(a) * r * u, h * (1 - u * u) + 0.01, z + math.sin(a) * r * u)
    for (x, z), r, h in lumps:  # soft domes
        lathe(stem, (x, 0, z), [(-0.01, r), (h * 0.62, r * 0.72), (h, 0)], 7, twist=0.5)
    for k in range(96):  # the nap: short upright leaves all over the domes
        i = k % 5 if k % 2 else 0
        u, a = min(0.99, math.sqrt(rng.random()) * 1.08), rng.random() * math.tau
        p = surface(i, u, a)
        n = unit((math.cos(a) * u, 0.9, math.sin(a) * u))
        s = (-math.sin(a) * 0.026, 0, math.cos(a) * 0.026)
        tip = add3(p, mul3(n, 0.085 + rng.random() * 0.05))
        stem.tri(add3(p, s), sub3(p, s), tip)
    for k in range(17):  # fruiting threads that bow over with a glowing capsule
        i = k % 5 if k % 3 else 0
        u, a = math.sqrt(rng.random()) * 0.8, rng.random() * math.tau
        p = surface(i, u, a)
        hgt = 0.17 + rng.random() * 0.16
        d = (math.cos(a), 0, math.sin(a))
        mid = add3(p, (d[0] * 0.02, hgt, d[2] * 0.02))
        end = add3(p, (d[0] * 0.075, hgt * 0.93, d[2] * 0.075))
        tube(bloom, [p, add3(p, (0, hgt * 0.6, 0)), mid, end], 0.008, 0.006, 3, cap=False)
        lathe(heart, end, [(-0.062, 0), (-0.03, 0.026), (0.012, 0)], 5)
    return stem, bloom, heart


def lantern(rng):  # Aranyi's Lantern: pale lantern flowers of the forest floor
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(4):  # broad heart leaves
        leaf(stem, (0, 0.02, 0), k / 4 * math.tau + 0.3, 0.46, 0.32, 0.55, 0.5, segs=4, belly=0.36)
    for k in range(3):
        a = k / 3 * math.tau + 1.0
        h = 0.78 + k * 0.17
        top = (math.cos(a) * 0.12, h, math.sin(a) * 0.12)
        end = crook(stem, (0, 0, 0), top, a, 0.1, 0.17, 0.022, 0.011, sides=4)
        sc = 1.15 - k * 0.1
        L = 0.21 * sc
        at = add3(end, (0, -L, 0))
        # the lantern: a ribbed paper shell, open below, the light hanging in its mouth
        prof = [(L * 0.12, 0.066 * sc), (L * 0.48, 0.094 * sc), (L * 0.82, 0.062 * sc), (L, 0)]
        rows = lathe(bloom, at, prof, 6)
        for j in range(6):
            am = (j + 0.5) / 6 * math.tau
            bloom.tri(rows[0][j], rows[0][(j + 1) % 6], add3(at, (math.cos(am) * 0.105 * sc, -0.035 * sc, math.sin(am) * 0.105 * sc)))
        lathe(heart, at, [(-0.055 * sc, 0), (0.0, 0.04 * sc), (0.05 * sc, 0.028 * sc), (0.075 * sc, 0)], 6)
        for j in range(3):  # sepals at the crown
            petal(stem, end, j / 3 * math.tau + a, 0.085, 0.04, -0.5, detail=1)
    return stem, bloom, heart


def wineiris(rng):  # Wine Iris: the River of Wine's bank flower, sword leaves
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(7):  # a fan of swords
        s = 1 if k % 2 else -1
        a = 0.25 + rng.random() * 0.35 - 0.2 + (0 if s > 0 else math.pi)
        leaf(stem, (s * 0.02 * k, 0, 0.02 * (k % 3)), a, 0.3 + 0.07 * k, 0.1, 3.4 - k * 0.32, 1.1 - k * 0.08, segs=4, fold=0.25, belly=0.3)
    for (ox, oz, h, sc) in [(0.05, 0.0, 1.4, 1.05), (-0.2, 0.12, 1.08, 0.88)]:
        top = stalk(stem, (0, 0, 0), (ox, h, oz), 0.028, 0.02, sides=4, bend=(-ox * 0.3, 0, -oz * 0.3))
        leaf(stem, add3(top, (0, -0.2, 0)), 1.0 + ox * 9, 0.16, 0.08, 1.3, 0.3, segs=2)  # spathe
        b, g = Mesh(), Mesh()
        for j in range(3):
            a = j / 3 * math.tau
            # falls: out from the heart, then folding down into a broad tongue
            petal(b, (0, 0, 0), a, 0.33, 0.21, 0.35, cup=-0.25, tip_curl=-0.3, detail=2, belly=0.62)
            # standards: arch up and lean in over the heart
            petal(b, (math.cos(a + 1.047) * 0.03, 0.01, math.sin(a + 1.047) * 0.03), a + math.pi / 3, 0.31, 0.17, 1.05, cup=0.55, tip_curl=0.1, detail=2, belly=0.6)
            # gold beard down each fall
            d = (math.cos(a), 0, math.sin(a))
            sd = (-d[2] * 0.016, 0, d[0] * 0.016)
            p0, p1 = mul3(d, 0.03), add3(mul3(d, 0.17), (0, 0.045, 0))
            g.tri(add3(p0, sd), sub3(p0, sd), add3(p1, (0, 0.0, 0)))
            for q in range(3):
                c = add3(lerp3(p0, p1, 0.25 + q * 0.3), (0, 0.012, 0))
                g.tri(add3(c, sd), sub3(c, sd), add3(c, (d[0] * 0.015, 0.024, d[2] * 0.015)))
        put(bloom, b, top, (ox * 0.8, 1, oz * 0.8), sc, ox * 7)
        put(heart, g, top, (ox * 0.8, 1, oz * 0.8), sc, ox * 7)
    return stem, bloom, heart


def serpentsap(rng):  # Serpent's Sap: the swamp vine that flowers in the deepest warm water
    stem, bloom, heart = Mesh(), Mesh(), Mesh()

    def coil(t):  # rises round an invisible post, tighter to the top, its head swaying out
        a = t * math.tau * 1.55
        r = 0.25 * (1 - t * 0.5)
        return (math.cos(a) * r, 1.3 * t ** 1.15, math.sin(a) * r), a
    pts = [coil(k / 15)[0] for k in range(16)]
    pts[0] = add3(pts[0], (0.1, 0, -0.16))
    tube(stem, pts, 0.042, 0.012, 5)
    for k in range(6):
        p, a = coil(0.14 + k * 0.13)
        leaf(stem, p, a + (0.5 if k % 2 else -0.4), 0.27 - k * 0.018, 0.17 - k * 0.012, 0.35, 0.6, belly=0.34)
    tip = pts[-1]  # tendril curling off the head
    tube(stem, [tip] + [add3(tip, (0.07 * (1 - math.cos(q * 0.95)) / (1 + q * 0.12), 0.1 * math.sin(q * 0.95) / (1 + q * 0.12) + 0.02 * q, 0.02 * q)) for q in range(1, 7)], 0.012, 0.004, 3)
    b, h = Mesh(), Mesh()
    # trumpet: narrow throat, wide mouth, five broad lobes rolled back
    rows = lathe(b, (0, 0, 0), [(0, 0.024), (0.1, 0.042), (0.19, 0.095)], 5, both=True)
    for j in range(5):
        l, r = rows[2][j], rows[2][(j + 1) % 5]
        am = (j + 0.5) / 5 * math.tau

        def at_rim(rad, y, o):
            return (math.cos(am + o) * rad, y, math.sin(am + o) * rad)
        sl, sm, sr, end = at_rim(0.152, 0.232, -0.5), at_rim(0.14, 0.215, 0), at_rim(0.152, 0.232, 0.5), at_rim(0.205, 0.2, 0)
        rim = lerp3(l, r, 0.5)
        b.quad(l, rim, sm, sl)
        b.quad(rim, r, sr, sm)
        b.tri(sl, sm, end)
        b.tri(sm, sr, end)
    lathe(h, (0, 0.11, 0), [(0, 0.03), (0.06, 0.052), (0.03, 0)], 5)  # dark throat
    lathe(h, (0, 0.13, 0), [(0, 0.01), (0.12, 0.011), (0.15, 0)], 3)  # the fang: a dripping pistil
    for t, sc in ((0.42, 1.05), (0.66, 1.0), (0.9, 0.85)):
        p, a = coil(t)
        aim = (math.cos(a), 0.45, math.sin(a))
        at = add3(p, mul3(unit(aim), 0.03))
        put(bloom, b, at, aim, sc, a)
        put(heart, h, at, aim, sc)
    for t in (0.54, 0.8):  # closed buds
        p, a = coil(t)
        bud = Mesh()
        lathe(bud, (0, 0, 0), [(0, 0.014), (0.09, 0.034), (0.17, 0)], 5)
        put(bloom, bud, p, (math.cos(a), 0.9, math.sin(a)))
    return stem, bloom, heart


def bloomdust(rng):  # Bloomdust Lily: opens once a season; its spore is the High Seers' bloomdust
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(6):
        leaf(stem, (0, 0.02, 0), k / 6 * math.tau, 0.62, 0.15, 0.95, 0.85, segs=4)
    top = stalk(stem, (0, 0, 0), (0.05, 1.5, 0.0), 0.034, 0.024, sides=4, bend=(0.12, 0, 0), segs=4)
    for k in range(3):
        leaf(stem, on_stalk((0, 0, 0), top, (0.12, 0, 0), 0.35 + k * 0.17), k * 2.2, 0.26, 0.07, 0.8, 0.5, segs=2)
    b, h = Mesh(), Mesh()
    rosette(b, (0, 0, 0), 3, 0.47, 0.2, 0.75, cup=0.4, curl=-0.13, rng=rng, belly=0.55)
    rosette(b, (0, 0.015, 0), 3, 0.44, 0.17, 0.95, cup=0.45, curl=-0.12, phase=math.pi / 3, rng=rng, belly=0.55)
    for k in range(6):  # stamens with dusty heads
        a = k / 6 * math.tau + 0.25
        end = (math.cos(a) * 0.15, 0.34, math.sin(a) * 0.15)
        tube(h, [(0, 0.05, 0), (math.cos(a) * 0.06, 0.22, math.sin(a) * 0.06), end], 0.007, 0.006, 3, cap=False)
        ball(h, end, 0.034, rings=2, sides=5, squash=0.7)
    lathe(h, (0, 0.05, 0), [(0, 0.014), (0.36, 0.01), (0.39, 0.028), (0.41, 0)], 4)  # pistil
    put(bloom, b, top, (0.35, 1, -0.15))
    put(heart, h, top, (0.35, 1, -0.15))
    return stem, bloom, heart


def ashbloom(rng):  # Ashbloom: grey lily of the Sunless Wastes with an ember heart; it mourns the jungle
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(5):
        leaf(stem, (0, 0.02, 0), k / 5 * math.tau + 0.4, 0.46, 0.1, 0.55, 0.65, segs=4)
    for yaw, h, sc in ((-0.9, 1.08, 1.0), (2.0, 0.74, 0.66)):
        d = (math.cos(yaw), 0, math.sin(yaw))
        end = crook(stem, (0, 0, 0), (d[0] * 0.08, h, d[2] * 0.08), yaw, 0.06, 0.17 * sc, 0.027, 0.016, sides=4)
        # the bowed, half-closed head, tips curling away from the ember
        b, e = Mesh(), Mesh()
        rosette(b, (0, 0, 0), 3, 0.36, 0.16, 1.12, cup=0.45, curl=-0.13, rng=rng, belly=0.5)
        rosette(b, (0, 0.01, 0), 3, 0.33, 0.14, 1.22, cup=0.5, curl=-0.1, phase=math.pi / 3, rng=rng, belly=0.5)
        lathe(e, (0, 0.06, 0), [(0, 0), (0.07, 0.05), (0.15, 0.036), (0.26, 0)], 6, twist=0.5)
        for j in range(4):  # embers on threads
            a = j / 4 * math.tau + 0.4
            tipp = (math.cos(a) * 0.075, 0.34, math.sin(a) * 0.075)
            e.tri((0.008, 0.15, 0), (-0.008, 0.15, 0), tipp)
            ball(e, tipp, 0.018, rings=2, sides=4)
        aim = (d[0] * 0.75, -0.62, d[2] * 0.75)
        put(bloom, b, end, aim, sc)
        put(heart, e, end, aim, sc)
        lathe(stem, add3(end, (0, -0.015, 0)), [(-0.02, 0), (0.0, 0.032 * sc), (0.035, 0.014)], 4)
    for a, r in ((0.3, 0.3), (2.6, 0.36)):  # fallen petals
        petal(bloom, (math.cos(a) * r, 0.03, math.sin(a) * r), a + 1.1, 0.2, 0.1, 0.05, cup=0.4, detail=1)
    return stem, bloom, heart


def frostcap(rng):  # Frostcap: woolly white star of the high pastures and snowline
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(9):
        leaf(stem, (0, 0.02, 0), k / 9 * math.tau, 0.25, 0.075, 0.55, 0.45, segs=3)
    for (ox, oz, h, sc) in [(0, 0, 0.58, 1.1), (0.21, 0.12, 0.43, 0.95), (-0.17, 0.18, 0.36, 0.85)]:
        top = stalk(stem, (0, 0, 0), (ox, h, oz), 0.026, 0.02, sides=4, segs=2)
        b, g = Mesh(), Mesh()
        for j in range(9):  # felted rays of uneven length, as on edelweiss
            petal(b, (0, 0, 0), j / 9 * math.tau, 0.2 if j % 2 else 0.155, 0.066, 0.1, cup=0.45, tip_curl=-0.02, detail=1, belly=0.4)
        rosette(b, (0, 0.018, 0), 6, 0.105, 0.055, 0.35, cup=0.4, phase=0.3, rng=rng, detail=1, belly=0.45)
        for j in range(6):  # button heads
            r = 0.037 if j else 0
            ball(g, (math.cos(j * 1.2566) * r, 0.035 if j else 0.05, math.sin(j * 1.2566) * r), 0.024, rings=3, sides=5, squash=0.9)
        aim = (ox * 1.2, 1, oz * 1.2)
        put(bloom, b, top, aim, sc)
        put(heart, g, top, aim, sc)
    return stem, bloom, heart


def felllantern(rng):  # Fell-lantern: green-glowing bulb of the Kairos marsh, lit like the fell-fire
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(7):
        leaf(stem, (0, 0.02, 0), k / 7 * math.tau, 0.36 + 0.12 * (k % 2), 0.065, 1.7, 1.45, segs=4)
    for k in range(3):
        a = k / 3 * math.tau + 0.5
        h = 0.82 + k * 0.2
        end = crook(stem, (0, 0, 0), (math.cos(a) * 0.1, h, math.sin(a) * 0.1), a, 0.08, 0.19, 0.02, 0.01, sides=4)
        sc = 1.2 - k * 0.12
        L = 0.25 * sc
        at = add3(end, (0, -L, 0))
        # the glowing bulb: a drop drawn to a point
        lathe(heart, at, [(-0.035 * sc, 0), (L * 0.22, 0.058 * sc), (L * 0.52, 0.074 * sc), (L * 0.85, 0.03 * sc)], 6, twist=0.5)
        # a torn papery husk caging it: ribs run down over the bulb and flick out at the ends
        for j in range(5):
            aa = j / 5 * math.tau + k
            hw = 0.36
            def rib(r, y, o):
                return add3(at, (math.cos(aa + o) * r * sc, y, math.sin(aa + o) * r * sc))
            n0 = add3(end, (0, 0.005, 0))
            l1, c1, r1 = rib(0.082, L * 0.72, -hw), rib(0.098, L * 0.76, 0), rib(0.082, L * 0.72, hw)
            l2, c2, r2 = rib(0.094, L * 0.4, -hw * 0.55), rib(0.11, L * 0.4, 0), rib(0.094, L * 0.4, hw * 0.55)
            tipp = rib(0.135 + 0.02 * (j % 2), -L * 0.05 * (1 + j % 3), 0)
            bloom.tri(n0, l1, c1)
            bloom.tri(n0, c1, r1)
            bloom.quad(l1, l2, c2, c1)
            bloom.quad(c1, c2, r2, r1)
            bloom.tri(l2, tipp, c2)
            bloom.tri(c2, tipp, r2)
    return stem, bloom, heart


# ---------------------------------------------------------------- rare flowers (lore blooms, shown only at high Alchemy)
def ledgerlily(rng):  # Ledger Lily (Thanatos): bone-white trumpet on an ink-black stem; "the door in the dark"
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(4):
        leaf(stem, (0, 0.02, 0), k / 4 * math.tau + 0.3, 0.55, 0.08, 0.9, 0.7)
    top = stalk(stem, (0, 0, 0), (0.04, 1.75, 0.02), 0.035, 0.026, bend=(0.06, 0, 0), segs=4)
    for k in range(3):  # narrow leaves up the stem, like ruled lines
        leaf(stem, on_stalk((0, 0, 0), top, (0.06, 0, 0), 0.3 + k * 0.17), k * 2.1, 0.3, 0.06, 0.5, 0.35, segs=2)
    # trumpet: six long petals, the inner ring tighter, tips curled back
    rosette(bloom, top, 3, 0.46, 0.15, 0.95, cup=0.4, curl=-0.09, rng=rng)
    rosette(bloom, add3(top, (0, 0.02, 0)), 3, 0.42, 0.13, 1.05, cup=0.45, curl=-0.08, phase=math.pi / 3, rng=rng)
    for k in range(6):  # ink stamens: tally strokes standing in the mouth
        a = k / 6 * math.tau
        tip = add3(top, (math.cos(a) * 0.08, 0.34, math.sin(a) * 0.08))
        stalk(heart, add3(top, (0, 0.03, 0)), tip, 0.009, 0.007, segs=1)
        ball(heart, tip, 0.022, rings=2, sides=4, squash=1.6)
    return stem, bloom, heart


def unstillrose(rng):  # Unstill Rose (Lythania, She Who Will Not Sit Still): three heads, each a different stage; its colour never holds
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    heads = [((0.0, 0.0), 1.45, 1.0), ((0.28, 0.12), 1.1, 0.8), ((-0.22, 0.2), 0.85, 0.6)]
    for (ox, oz), h, sc in heads:
        top = stalk(stem, (ox * 0.2, 0, oz * 0.2), (ox, h, oz), 0.035, 0.026, bend=(ox * 0.4, 0, oz * 0.4), segs=3)
        for k in range(3):
            p0 = on_stalk((ox * 0.2, 0, oz * 0.2), top, (ox * 0.4, 0, oz * 0.4), 0.25 + k * 0.2)
            leaf(stem, p0, rng.random() * math.tau, 0.26 * sc + 0.08, 0.13, 0.25, 0.3)
            # thorns
            a = rng.random() * math.tau
            stem.tri(add3(p0, (0, 0.02, 0)), add3(p0, (0, -0.02, 0)), add3(p0, (math.cos(a) * 0.06, 0.03, math.sin(a) * 0.06)))
        rose_head(bloom, heart, rng, top, (ox * 1.4 + 0.1, 1, oz * 1.4), sc * 1.05)
        for k in range(5):
            petal(stem, add3(top, (0, -0.02, 0)), k / 5 * math.tau + 0.3, 0.14 * sc, 0.05, -0.5)
    return stem, bloom, heart


def saltlight(rng):  # Salt-light Anemone (Thalasys): a tide-pool anemone that lives in the spray, salt-light at its tips
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    # the column: a squat barrel on the rock
    lathe(stem, (0, 0, 0), [(-0.02, 0.23), (0.07, 0.17), (0.22, 0.155), (0.315, 0.19), (0.33, 0.15), (0.27, 0)], 8, twist=0.5)
    for k in range(7):  # foot flaring over the rock
        leaf(stem, (0, 0.03, 0), k / 7 * math.tau, 0.28, 0.13, 0.12, 0.2, segs=2)
    # tentacles: two rings of long curling petals
    for ring, (n, ln, tilt, curl, r) in enumerate([(14, 0.55, 0.75, 0.22, 0.13), (10, 0.42, 1.15, 0.18, 0.07)]):
        for k in range(n):
            a = k / n * math.tau + ring * 0.2 + (rng.random() - 0.5) * 0.15
            c = (math.cos(a) * r, 0.32, math.sin(a) * r)
            reach = ln * (0.85 + rng.random() * 0.3)
            petal(bloom, c, a, reach, 0.045, tilt, cup=0.5, tip_curl=curl, detail=2, belly=0.4)
            # glowing tip bead
            along, rise = reach * math.cos(tilt) - curl * math.sin(tilt), reach * math.sin(tilt) + curl * math.cos(tilt)
            tip = (math.cos(a) * (r + along), 0.32 + rise, math.sin(a) * (r + along))
            ball(heart, tip, 0.03, rings=2, sides=4)
    ball(heart, (0, 0.34, 0), 0.08, rings=2, sides=7, squash=0.5)  # the mouth disc
    return stem, bloom, heart


def moonwrit(rng):  # Moonwrit (Aranyi, Vargos): silver night flower of the Beleth woods, open only under the full moon
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(6):
        leaf(stem, (0, 0.02, 0), k / 6 * math.tau, 0.5, 0.12, 0.45, 0.5)
    top = stalk(stem, (0, 0, 0), (-0.05, 1.5, 0.04), 0.03, 0.022, bend=(-0.08, 0, 0.05), segs=4)
    # five long pointed petals flung back like a star, edges cupped: claw-marks in the light
    rosette(bloom, top, 5, 0.5, 0.1, 0.05, cup=0.35, curl=-0.16, rng=rng)
    rosette(bloom, add3(top, (0, 0.03, 0)), 5, 0.26, 0.08, 0.6, cup=0.3, curl=0.0, phase=math.pi / 5, rng=rng)
    ball(heart, add3(top, (0, 0.05, 0)), 0.07, rings=2, sides=6, squash=0.6)
    for k in range(3):  # three silver threads (the moon's three strokes)
        a = k / 3 * math.tau + 0.4
        tip = add3(top, (math.cos(a) * 0.05, 0.28, math.sin(a) * 0.05))
        stalk(heart, top, tip, 0.008, 0.005, segs=1)
    return stem, bloom, heart


def agniswick(rng):  # Agni's Wick: a cup of iron-red petals holding a flame that burns and never consumes it
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(5):
        leaf(stem, (0, 0.02, 0), k / 5 * math.tau + 0.2, 0.42, 0.15, 0.55, 0.6)
    top = stalk(stem, (0, 0, 0), (0.03, 1.2, 0), 0.04, 0.032, bend=(0.05, 0, 0.03), segs=3)
    # a deep tulip cup, petals almost upright, lips flared
    rosette(bloom, top, 6, 0.4, 0.2, 1.15, cup=0.55, curl=-0.08, rng=rng)
    # the flame: a teardrop of three twisted blades
    base = add3(top, (0, 0.12, 0))
    for k in range(3):
        a = k / 3 * math.tau
        p0 = add3(base, (math.cos(a) * 0.06, 0, math.sin(a) * 0.06))
        p1 = add3(base, (math.cos(a + 2.1) * 0.06, 0, math.sin(a + 2.1) * 0.06))
        mid = add3(base, (math.cos(a + 1.0) * 0.08, 0.2, math.sin(a + 1.0) * 0.08))
        tip = add3(base, (math.cos(a + 1.8) * 0.02, 0.48 - k * 0.06, math.sin(a + 1.8) * 0.02))
        heart.tri(p0, p1, mid)
        heart.tri(p0, mid, tip)
        heart.tri(mid, p1, tip)
    ball(heart, add3(base, (0, 0.04, 0)), 0.065, rings=2, sides=6, squash=1.2)
    return stem, bloom, heart


def pactbloom(rng):  # Pact Bloom (Aranyi, Thalasys): green shoot at the edge of the Wastes, sea-blue cups, a pearl heart
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(2):  # two broad first leaves, held up like hands
        leaf(stem, (0, 0.1, 0), k * math.pi + 0.5, 0.42, 0.24, 1.1, 0.8)
    for k in range(4):
        leaf(stem, (0, 0.02, 0), k / 4 * math.tau + 0.2, 0.3, 0.1, 0.3, 0.45, segs=2)
    tops = []
    for k, (h, a) in enumerate([(1.15, 0.0), (0.95, 2.2), (0.8, 4.1)]):
        top = stalk(stem, (0, 0, 0), (math.cos(a) * 0.14 * (k > 0), h, math.sin(a) * 0.14 * (k > 0)), 0.026, 0.017, sides=4, bend=(math.cos(a) * 0.1, 0, math.sin(a) * 0.1), segs=4)
        tops.append(top)
    for k, top in enumerate(tops):
        sc = 1 - k * 0.15
        # a nodding cup: bell facing up and out, the shape of two hands holding the sky
        rosette(bloom, top, 5, 0.26 * sc, 0.2 * sc, 0.88, cup=0.55, curl=0.05, rng=rng, tip=0.94)
        ball(heart, add3(top, (0, 0.15 * sc, 0)), 0.058 * sc, rings=4, sides=6)
        for j in range(4):
            petal(stem, top, j / 4 * math.tau, 0.1 * sc, 0.05, 0.5, detail=1)
    return stem, bloom, heart


def horsemansstep(rng):  # Horseman's Step (Amaria's Horseman of Life): a bloom sprung in a footprint; rot made to heal
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    # the print: a ring of short shoots around an oval
    for k in range(11):
        a = k / 11 * math.tau
        root = (math.cos(a) * 0.32, 0.0, math.sin(a) * 0.45)
        tip = add3(root, (math.cos(a) * 0.04, 0.12 + rng.random() * 0.12, math.sin(a) * 0.04))
        stalk(stem, root, tip, 0.02, 0.01, segs=1)
        leaf(stem, root, a + rng.random(), 0.14, 0.07, 0.6, 0.4, segs=2)
    # healing flowers: small open stars rising inside the print
    for k in range(5):
        a = k / 5 * math.tau + 0.3
        r = 0.05 + (k % 2) * 0.14
        base = (math.cos(a) * r, 0, math.sin(a) * r * 1.3)
        top = stalk(stem, base, add3(base, (math.cos(a) * 0.05, 0.42 + rng.random() * 0.25, math.sin(a) * 0.05)), 0.018, 0.012, segs=3, bend=(0.03, 0, 0.02))
        rosette(bloom, top, 6, 0.15, 0.08, 0.3, cup=0.4, curl=-0.02, rng=rng, belly=0.55)
        ball(heart, add3(top, (0, 0.015, 0)), 0.035, rings=2, sides=5, squash=0.7)
    return stem, bloom, heart


FLOWERS = {
    "WaysideMarigold": marigold,
    "Rainbell": rainbell,
    "VintnersThistle": thistle,
    "Duskrose": duskrose,
    "Bonebell": bonebell,
    "Stormthrift": thrift,
    "Saltstar": saltstar,
    "Feymoss": feymoss,
    "AranyisLantern": lantern,
    "WineIris": wineiris,
    "SerpentsSap": serpentsap,
    "BloomdustLily": bloomdust,
    "Ashbloom": ashbloom,
    "Frostcap": frostcap,
    "FellLantern": felllantern,
    # rare lore blooms
    "LedgerLily": ledgerlily,
    "UnstillRose": unstillrose,
    "SaltlightAnemone": saltlight,
    "Moonwrit": moonwrit,
    "AgnisWick": agniswick,
    "PactBloom": pactbloom,
    "HorsemansStep": horsemansstep,
}


def bounds(m):
    xs, ys, zs = zip(*m.v)
    return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))


def write_obj(path, m, lo, hi):
    size = [max(hi[i] - lo[i], 1e-3) for i in range(3)]
    centre = [(hi[i] + lo[i]) / 2 for i in range(3)]
    with open(path, "w") as f:
        f.write("# Elysium Alchemy flower part, unit box, generated by make_flowers.py\n")
        for v in m.v:
            f.write("v %.5f %.5f %.5f\n" % tuple((v[i] - centre[i]) / size[i] for i in range(3)))
        for a, b, c in m.f:
            f.write("f %d %d %d\n" % (a + 1, b + 1, c + 1))
    return size, centre


def build():
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    for name, fn in FLOWERS.items():
        rng = random.Random(name)
        parts = dict(zip(("Stem", "Bloom", "Heart"), fn(rng)))
        meta[name] = {}
        for part, m in parts.items():
            if not m.v:
                continue
            lo, hi = bounds(m)
            size, centre = write_obj(os.path.join(OUT, "%s_%s.obj" % (name, part)), m, lo, hi)
            meta[name][part] = {"size": [round(s, 4) for s in size], "offset": [round(c, 4) for c in centre], "tris": len(m.f)}
    with open(os.path.join(OUT, "flowers.json"), "w") as f:
        json.dump(meta, f, indent=1)
    return meta


if __name__ == "__main__":
    meta = build()
    for name, parts in meta.items():
        print(name, sum(p["tris"] for p in parts.values()), "tris", {k: v["size"] for k, v in parts.items()})
