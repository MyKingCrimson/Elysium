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
OUT = os.path.join(HERE, "..", "..", "assets", "flowers")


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
def stalk(m, base, top, r0, r1, sides=3, bend=(0, 0, 0), segs=3):
    """Tapered prism from base to top, bowed by bend at the middle."""
    pts = []
    for k in range(segs + 1):
        t = k / segs
        p = lerp3(base, top, t)
        bow = 4 * t * (1 - t)
        pts.append((add3(p, (bend[0] * bow, bend[1] * bow, bend[2] * bow)), r0 + (r1 - r0) * t))
    for k in range(segs):
        (pa, ra), (pb, rb) = pts[k], pts[k + 1]
        for s in range(sides):
            a0, a1 = s / sides * math.tau, (s + 1) / sides * math.tau
            q = [
                (pa[0] + math.cos(a0) * ra, pa[1], pa[2] + math.sin(a0) * ra),
                (pa[0] + math.cos(a1) * ra, pa[1], pa[2] + math.sin(a1) * ra),
                (pb[0] + math.cos(a1) * rb, pb[1], pb[2] + math.sin(a1) * rb),
                (pb[0] + math.cos(a0) * rb, pb[1], pb[2] + math.sin(a0) * rb),
            ]
            m.quad(*q, both=False)
            m.quad(q[3], q[2], q[1], q[0], both=False)
    return pts[-1][0]


def leaf(m, root, yaw, length, width, lift=0.35, droop=0.3, segs=3):
    """Lance leaf: rows of (left, right) from root to tip, rising then drooping."""
    out = (math.cos(yaw), 0, math.sin(yaw))
    side = (-out[2], 0, out[0])
    rows = []
    for k in range(segs + 1):
        t = k / segs
        d = length * t
        y = length * (lift * t - droop * t * t)
        half = width / 2 * math.sin(math.pi * min(1, t * 1.15 + 0.05)) if k < segs else 0
        c = (root[0] + out[0] * d, root[1] + y, root[2] + out[2] * d)
        rows.append(((c[0] - side[0] * half, c[1], c[2] - side[2] * half), (c[0] + side[0] * half, c[1], c[2] + side[2] * half)))
    for k in range(segs):
        (a, b), (c, d) = rows[k], rows[k + 1]
        if k == segs - 1:
            m.tri(a, b, c)
        else:
            m.quad(a, b, d, c)


def petal(m, centre, yaw, length, width, tilt, cup=0.0, tip_curl=0.0):
    """Flat petal from the centre outwards, tilted up by tilt (radians); cup bends the edges up."""
    def place(r, s, lift):
        # r along the petal, s across it
        x = r * math.cos(tilt)
        y = r * math.sin(tilt) + lift
        p = (x, y, s)
        return add3(centre, rot_y(p, -yaw))
    w = width / 2
    n0 = place(0, 0, 0)
    m1l = place(length * 0.45, -w, cup * w)
    m1r = place(length * 0.45, w, cup * w)
    m2l = place(length * 0.8, -w * 0.8, cup * w * 0.8 + tip_curl * 0.5)
    m2r = place(length * 0.8, w * 0.8, cup * w * 0.8 + tip_curl * 0.5)
    tip = place(length, 0, tip_curl)
    m.tri(n0, m1l, m1r)
    m.quad(m1l, m2l, m2r, m1r)
    m.tri(m2l, tip, m2r)


def rosette(m, centre, n, length, width, tilt, cup=0.0, curl=0.0, phase=0.0, rng=None):
    for k in range(n):
        j = (rng.random() - 0.5) * 0.25 if rng else 0
        petal(m, centre, phase + k / n * math.tau + j, length * (1 + j * 0.4), width, tilt, cup, curl)


def ball(m, centre, r, rings=3, sides=6, squash=1.0, spike=0.0, rng=None):
    """Low-poly sphere; spike pushes alternate vertices out (thistle heads)."""
    pts = []
    for i in range(rings + 1):
        lat = math.pi * i / rings - math.pi / 2
        row = []
        for s in range(sides):
            lon = s / sides * math.tau + (0.5 * math.tau / sides if i % 2 else 0)
            rr = r * (1 + (spike if (i + s) % 2 and 0 < i < rings else 0))
            row.append((centre[0] + math.cos(lat) * math.cos(lon) * rr, centre[1] + math.sin(lat) * rr * squash, centre[2] + math.cos(lat) * math.sin(lon) * rr))
        pts.append(row)
    for i in range(rings):
        for s in range(sides):
            a, b = pts[i][s], pts[i][(s + 1) % sides]
            c, d = pts[i + 1][(s + 1) % sides], pts[i + 1][s]
            m.quad(a, b, c, d, both=False)
            m.quad(d, c, b, a, both=False)


def bell(m, mouth, length, radius, n=5, flare=0.35):
    """Hanging bell: n petals from the top point flaring down and out."""
    top = add3(mouth, (0, length, 0))
    for k in range(n):
        a0, a1 = k / n * math.tau, (k + 1) / n * math.tau
        am = (a0 + a1) / 2
        p0 = add3(mouth, (math.cos(a0) * radius, 0, math.sin(a0) * radius))
        p1 = add3(mouth, (math.cos(a1) * radius, 0, math.sin(a1) * radius))
        lip = add3(mouth, (math.cos(am) * radius * (1 + flare), -length * 0.18, math.sin(am) * radius * (1 + flare)))
        m.tri(top, p0, p1)
        m.tri(p0, lip, p1)


# ---------------------------------------------------------------- flowers
def leaves_round(stem, rng, root, n, length, width, lift=0.3, droop=0.4, y0=0.0):
    for k in range(n):
        leaf(stem, add3(root, (0, y0 + rng.random() * 0.05, 0)), k / n * math.tau + rng.random() * 0.5, length * (0.8 + rng.random() * 0.4), width, lift, droop)


def marigold(rng):  # Wayside Marigold: orange-gold ray flower, the Gilded Path's verges
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    leaves_round(stem, rng, (0, 0, 0), 5, 0.55, 0.16)
    heads = [((0, 0, 0), 1.25), ((0.25, 0, 0.12), 0.95), ((-0.18, 0, -0.2), 0.8)]
    for (ox, _, oz), h in heads:
        top = stalk(stem, (ox * 0.3, 0, oz * 0.3), (ox, h, oz), 0.035, 0.025, bend=(ox * 0.3, 0, oz * 0.3))
        rosette(bloom, top, 11, 0.22, 0.09, 0.25, cup=0.15, rng=rng)
        rosette(bloom, add3(top, (0, 0.02, 0)), 8, 0.15, 0.08, 0.45, phase=0.3, rng=rng)
        ball(heart, add3(top, (0, 0.03, 0)), 0.07, squash=0.6)
    return stem, bloom, heart


def rainbell(rng):  # Rainbell: blue nodding bells, Orchard meadows after the steady rain
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    leaves_round(stem, rng, (0, 0, 0), 4, 0.5, 0.08, lift=0.6, droop=0.5)
    for k in range(2):
        a = k * 2.4
        base = (math.cos(a) * 0.05, 0, math.sin(a) * 0.05)
        top = stalk(stem, base, (math.cos(a) * 0.3, 1.3 - k * 0.2, math.sin(a) * 0.3), 0.03, 0.02, bend=(-math.cos(a) * 0.15, 0, -math.sin(a) * 0.15))
        for b in range(4):
            t = 0.55 + b * 0.13
            p = lerp3(base, top, t)
            hang = add3(p, (math.cos(a + b) * 0.12, -0.08, math.sin(a + b) * 0.12))
            stalk(stem, p, add3(hang, (0, 0.1, 0)), 0.012, 0.01, segs=1)
            bell(bloom, hang, 0.17, 0.07, n=5)
            ball(heart, add3(hang, (0, -0.01, 0)), 0.02, rings=2, sides=4)
    return stem, bloom, heart


def thistle(rng):  # Vintner's Thistle: purple thistle of the Vessina causse
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(6):
        leaf(stem, (0, 0.02, 0), k / 6 * math.tau + rng.random() * 0.4, 0.55, 0.22, 0.25, 0.35)
    for (ox, oz, h) in [(0, 0, 1.4), (0.22, -0.1, 1.1), (-0.15, 0.2, 0.95)]:
        top = stalk(stem, (0, 0, 0), (ox, h, oz), 0.045, 0.03, sides=4, bend=(ox * 0.4, 0, oz * 0.4))
        for k in range(2):
            leaf(stem, lerp3((0, 0, 0), (ox, h, oz), 0.45 + k * 0.2), rng.random() * math.tau, 0.25, 0.1, 0.1, 0.3)
        ball(heart, add3(top, (0, 0.06, 0)), 0.1, rings=3, sides=7, squash=0.9, spike=0.35)  # green spiny cup
        for k in range(14):  # purple tuft on top
            a = k / 14 * math.tau
            p0 = add3(top, (math.cos(a) * 0.04, 0.12, math.sin(a) * 0.04))
            p1 = add3(top, (math.cos(a) * 0.11, 0.3, math.sin(a) * 0.11))
            bloom.tri(p0, p1, add3(p1, (math.cos(a + 1.6) * 0.035, 0.0, math.sin(a + 1.6) * 0.035)))
    return stem, bloom, heart


def duskrose(rng):  # Duskrose: wine-red rose of Vessina that opens after sunset
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    top = stalk(stem, (0, 0, 0), (0.08, 1.35, 0.05), 0.035, 0.028, bend=(0.1, 0, -0.06))
    for k in range(5):
        p = lerp3((0, 0, 0), top, 0.2 + k * 0.14)
        leaf(stem, p, k * 2.3, 0.28, 0.14, 0.2, 0.25)
    for layer, (n, ln, w, tilt) in enumerate([(5, 0.24, 0.2, 0.35), (5, 0.19, 0.17, 0.85), (4, 0.13, 0.13, 1.15)]):
        rosette(bloom, add3(top, (0, 0.02 + layer * 0.035, 0)), n, ln, w, tilt, cup=0.45, curl=-0.03, phase=layer * 0.6, rng=rng)
    ball(heart, add3(top, (0, 0.1, 0)), 0.05, rings=2, sides=5, squash=1.3)
    for k in range(5):  # sepals
        petal(stem, add3(top, (0, -0.02, 0)), k / 5 * math.tau + 0.3, 0.12, 0.05, -0.5)
    return stem, bloom, heart


def bonebell(rng):  # Bonebell heather: bone-white bell heather of Siren's End
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(7):
        a = k / 7 * math.tau + rng.random() * 0.5
        base = (math.cos(a) * 0.06, 0, math.sin(a) * 0.06)
        h = 0.7 + rng.random() * 0.35
        top = stalk(stem, base, (math.cos(a) * 0.35, h, math.sin(a) * 0.35), 0.025, 0.012, sides=3, bend=(-math.cos(a) * 0.1, 0.05, -math.sin(a) * 0.1))
        for b in range(5):
            t = 0.45 + b * 0.11
            p = lerp3(base, top, t)
            # needle leaves
            leaf(stem, p, a + b * 1.7, 0.08, 0.03, 0.6, 0.0, segs=1)
            hang = add3(p, (math.cos(a + b * 2.1) * 0.05, -0.03, math.sin(a + b * 2.1) * 0.05))
            bell(bloom, hang, 0.07, 0.035, n=4, flare=0.2)
        ball(heart, top, 0.02, rings=2, sides=4)
    return stem, bloom, heart


def thrift(rng):  # Stormthrift: pink pom-poms over a grass cushion, StormWall's cliffs
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(16):
        a = k / 16 * math.tau + rng.random() * 0.3
        leaf(stem, (math.cos(a) * 0.05, 0, math.sin(a) * 0.05), a, 0.3, 0.05, 1.6, 0.9, segs=2)
    for k in range(5):
        a = k / 5 * math.tau + rng.random()
        r = 0.12 + rng.random() * 0.12
        top = stalk(stem, (math.cos(a) * r * 0.3, 0, math.sin(a) * r * 0.3), (math.cos(a) * r, 0.65 + rng.random() * 0.3, math.sin(a) * r), 0.016, 0.012, segs=2)
        ball(bloom, add3(top, (0, 0.06, 0)), 0.085, rings=3, sides=7, spike=0.18)
        ball(heart, add3(top, (0, 0.0, 0)), 0.03, rings=2, sides=4, squash=0.5)
    return stem, bloom, heart


def saltstar(rng):  # Saltstar: white star flowers on the dunes, grey succulent leaves
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(7):
        leaf(stem, (0, 0.02, 0), k / 7 * math.tau, 0.32, 0.11, 0.15, 0.25, segs=2)
    for k in range(4):
        a = k / 4 * math.tau + 0.4
        top = stalk(stem, (0, 0, 0), (math.cos(a) * 0.22, 0.45 + rng.random() * 0.15, math.sin(a) * 0.22), 0.025, 0.02, segs=2)
        rosette(bloom, top, 5, 0.13, 0.06, 0.15, rng=rng)
        ball(heart, add3(top, (0, 0.015, 0)), 0.028, rings=2, sides=5, squash=0.6)
    return stem, bloom, heart


def feymoss(rng):  # Feymoss: the visionary moss of old trunks and shadowed stones (Arrendell's narcotic)
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(9):  # mound of moss lumps
        a = rng.random() * math.tau
        r = math.sqrt(rng.random()) * 0.45
        ball(stem, (math.cos(a) * r, 0.03, math.sin(a) * r), 0.13 + rng.random() * 0.08, rings=2, sides=5, squash=0.45)
    for k in range(22):  # fine fruiting threads with pale glowing tips
        a = rng.random() * math.tau
        r = math.sqrt(rng.random()) * 0.42
        base = (math.cos(a) * r, 0.06, math.sin(a) * r)
        top = add3(base, (rng.uniform(-0.04, 0.04), 0.14 + rng.random() * 0.12, rng.uniform(-0.04, 0.04)))
        stalk(bloom, base, top, 0.008, 0.006, sides=3, segs=1)
        ball(heart, top, 0.022, rings=2, sides=4)
    return stem, bloom, heart


def lantern(rng):  # Aranyi's Lantern: pale lantern flowers of the forest floor
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(3):  # broad heart leaves
        leaf(stem, (0, 0.02, 0), k / 3 * math.tau + 0.3, 0.42, 0.3, 0.2, 0.35)
    for k in range(3):
        a = k / 3 * math.tau + 1.0
        h = 0.75 + k * 0.12
        top = stalk(stem, (0, 0, 0), (math.cos(a) * 0.18, h, math.sin(a) * 0.18), 0.022, 0.015, bend=(math.cos(a) * 0.15, 0.05, math.sin(a) * 0.15))
        hang = add3(top, (math.cos(a) * 0.1, -0.12, math.sin(a) * 0.1))
        stalk(stem, top, add3(hang, (0, 0.12, 0)), 0.012, 0.01, segs=2, bend=(math.cos(a) * 0.04, 0.04, math.sin(a) * 0.04))
        # lantern: five petals closing in to a round shell around a glowing heart
        for j in range(5):
            aa = j / 5 * math.tau
            p0 = add3(hang, (0, 0.11, 0))
            pm = add3(hang, (math.cos(aa) * 0.085, 0.03, math.sin(aa) * 0.085))
            pm2 = add3(hang, (math.cos(aa + math.tau / 5) * 0.085, 0.03, math.sin(aa + math.tau / 5) * 0.085))
            pb = add3(hang, (math.cos(aa + math.tau / 10) * 0.05, -0.07, math.sin(aa + math.tau / 10) * 0.05))
            bloom.tri(p0, pm, pm2)
            bloom.tri(pm, pb, pm2)
        ball(heart, add3(hang, (0, 0.01, 0)), 0.045, rings=2, sides=5)
    return stem, bloom, heart


def wineiris(rng):  # Wine Iris: the River of Wine's bank flower, sword leaves
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(6):
        a = k / 6 * math.pi + rng.random() * 0.3
        leaf(stem, (0, 0, 0), a if k % 2 else a + math.pi, 0.85, 0.1, 1.6, 0.9, segs=3)
    for (ox, oz, h) in [(0.03, 0.0, 1.45), (-0.1, 0.08, 1.2)]:
        top = stalk(stem, (0, 0, 0), (ox, h, oz), 0.03, 0.025)
        rosette(bloom, top, 3, 0.26, 0.15, -0.6, cup=0.2, curl=-0.05, rng=rng)  # falls
        rosette(bloom, add3(top, (0, 0.03, 0)), 3, 0.2, 0.11, 1.25, cup=0.4, phase=math.pi / 3, rng=rng)  # standards
        for j in range(3):  # gold beard on each fall
            a = j / 3 * math.tau
            petal(heart, add3(top, (0, 0.01, 0)), a, 0.12, 0.03, -0.35)
    return stem, bloom, heart


def serpentsap(rng):  # Serpent's Sap: the swamp vine that flowers in the deepest warm water
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    # coiling vine rising round an invisible post
    prev = (0.2, 0, 0)
    for k in range(1, 15):
        t = k / 14
        a = t * math.tau * 1.6
        p = (math.cos(a) * 0.2 * (1 - t * 0.35), t * 1.3, math.sin(a) * 0.2 * (1 - t * 0.35))
        stalk(stem, prev, p, 0.04 - t * 0.02, 0.04 - t * 0.022, sides=4, segs=1)
        if k % 3 == 0:
            leaf(stem, p, a + 1.2, 0.26, 0.14, 0.1, 0.4)
        prev = p
    for k, t in enumerate([0.55, 0.8, 1.0]):  # trumpet flowers along the vine
        a = t * math.tau * 1.6
        p = (math.cos(a) * 0.2 * (1 - t * 0.35), t * 1.3, math.sin(a) * 0.2 * (1 - t * 0.35))
        out = (math.cos(a) * 0.2, -0.05, math.sin(a) * 0.2)
        mouth = add3(p, out)
        # trumpet: narrow throat to a wide five-lobed mouth
        for j in range(5):
            aa = j / 5 * math.tau
            aa2 = (j + 1) / 5 * math.tau
            def ring(c, r, ang):
                d = (out[0], 0, out[2])
                ln = math.hypot(d[0], d[2]) or 1
                d = (d[0] / ln, 0, d[2] / ln)
                side = (-d[2], 0, d[0])
                return add3(c, (side[0] * math.cos(ang) * r, math.sin(ang) * r, side[2] * math.cos(ang) * r))
            bloom.quad(ring(p, 0.025, aa), ring(p, 0.025, aa2), ring(mouth, 0.1, aa2), ring(mouth, 0.1, aa))
            lobe = ring(add3(mouth, (out[0] * 0.25, 0, out[2] * 0.25)), 0.15, (aa + aa2) / 2)
            bloom.tri(ring(mouth, 0.1, aa), lobe, ring(mouth, 0.1, aa2))
        ball(heart, add3(mouth, (-out[0] * 0.2, 0, -out[2] * 0.2)), 0.035, rings=2, sides=5)
    return stem, bloom, heart


def bloomdust(rng):  # Bloomdust Lily: opens once a season; its spore is the High Seers' bloomdust
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(5):
        leaf(stem, (0, 0.02, 0), k / 5 * math.tau, 0.6, 0.14, 0.6, 0.55)
    top = stalk(stem, (0, 0, 0), (0.05, 1.55, 0.0), 0.04, 0.03, bend=(0.12, 0, 0))
    rosette(bloom, top, 6, 0.42, 0.14, 0.55, cup=0.3, curl=0.12, rng=rng)
    for k in range(6):  # stamens with dusty heads
        a = k / 6 * math.tau + 0.25
        tip = add3(top, (math.cos(a) * 0.14, 0.3, math.sin(a) * 0.14))
        stalk(stem, top, tip, 0.008, 0.006, segs=1)
        ball(heart, tip, 0.03, rings=2, sides=4, squash=0.7)
    return stem, bloom, heart


def ashbloom(rng):  # Ashbloom: grey lily of the Sunless Wastes with an ember heart; it mourns the jungle
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(4):
        leaf(stem, (0, 0.02, 0), k / 4 * math.tau + 0.4, 0.5, 0.09, 0.15, 0.4)
    top = stalk(stem, (0, 0, 0), (-0.06, 1.05, 0.03), 0.03, 0.022, bend=(0.1, 0, 0))
    # drooping, half-closed head
    rosette(bloom, top, 6, 0.3, 0.1, -0.35, cup=0.25, curl=0.06, rng=rng)
    ball(heart, add3(top, (0, -0.04, 0)), 0.06, rings=2, sides=6)
    return stem, bloom, heart


def frostcap(rng):  # Frostcap: woolly white star of the high pastures and snowline
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(8):
        leaf(stem, (0, 0.02, 0), k / 8 * math.tau, 0.22, 0.07, 0.25, 0.3, segs=2)
    for (ox, oz, h) in [(0, 0, 0.55), (0.15, 0.1, 0.42), (-0.12, 0.13, 0.38)]:
        top = stalk(stem, (0, 0, 0), (ox, h, oz), 0.03, 0.025, segs=2)
        rosette(bloom, top, 8, 0.14, 0.06, 0.12, rng=rng)
        for j in range(5):
            ball(heart, add3(top, (math.cos(j * 1.25) * 0.03, 0.02, math.sin(j * 1.25) * 0.03)), 0.022, rings=2, sides=4)
    return stem, bloom, heart


def felllantern(rng):  # Fell-lantern: green-glowing bulb of the Kairos marsh, lit like the fell-fire
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(5):
        leaf(stem, (0, 0.02, 0), k / 5 * math.tau, 0.45, 0.06, 1.2, 1.0, segs=3)
    for k in range(3):
        a = k / 3 * math.tau + 0.5
        top = stalk(stem, (0, 0, 0), (math.cos(a) * 0.12, 0.9 + k * 0.15, math.sin(a) * 0.12), 0.02, 0.015, bend=(math.cos(a) * 0.1, 0, math.sin(a) * 0.1))
        hang = add3(top, (math.cos(a) * 0.06, -0.14, math.sin(a) * 0.06))
        stalk(stem, top, add3(hang, (0, 0.08, 0)), 0.01, 0.008, segs=1)
        ball(heart, hang, 0.075, rings=3, sides=6, squash=1.25)  # the glowing bulb
        for j in range(4):  # papery hood over it
            petal(bloom, add3(hang, (0, 0.1, 0)), j / 4 * math.tau, 0.11, 0.07, -1.05, cup=0.3)
    return stem, bloom, heart


# ---------------------------------------------------------------- rare flowers (lore blooms, shown only at high Alchemy)
def ledgerlily(rng):  # Ledger Lily (Thanatos): bone-white trumpet on an ink-black stem; "the door in the dark"
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    for k in range(4):
        leaf(stem, (0, 0.02, 0), k / 4 * math.tau + 0.3, 0.55, 0.08, 0.9, 0.7)
    top = stalk(stem, (0, 0, 0), (0.04, 1.75, 0.02), 0.035, 0.026, bend=(0.06, 0, 0), segs=4)
    for k in range(3):  # narrow leaves up the stem, like ruled lines
        leaf(stem, lerp3((0, 0, 0), top, 0.3 + k * 0.17), k * 2.1, 0.3, 0.06, 0.5, 0.35, segs=2)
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
            p0 = lerp3((ox * 0.2, 0, oz * 0.2), top, 0.25 + k * 0.2)
            leaf(stem, p0, rng.random() * math.tau, 0.26 * sc + 0.08, 0.13, 0.25, 0.3)
            # thorns
            a = rng.random() * math.tau
            stem.tri(add3(p0, (0, 0.02, 0)), add3(p0, (0, -0.02, 0)), add3(p0, (math.cos(a) * 0.06, 0.03, math.sin(a) * 0.06)))
        for layer, (n, ln, w, tilt) in enumerate([(6, 0.3, 0.24, 0.3), (5, 0.24, 0.2, 0.75), (5, 0.17, 0.16, 1.05), (4, 0.11, 0.11, 1.3)]):
            rosette(bloom, add3(top, (0, 0.02 + layer * 0.04 * sc, 0)), n, ln * sc, w * sc, tilt, cup=0.5, curl=-0.04, phase=layer * 0.7, rng=rng)
        ball(heart, add3(top, (0, 0.14 * sc, 0)), 0.05 * sc, rings=2, sides=5, squash=1.4)
        for k in range(5):
            petal(stem, add3(top, (0, -0.02, 0)), k / 5 * math.tau + 0.3, 0.14 * sc, 0.05, -0.5)
    return stem, bloom, heart


def saltlight(rng):  # Salt-light Anemone (Thalasys): a tide-pool anemone that lives in the spray, salt-light at its tips
    stem, bloom, heart = Mesh(), Mesh(), Mesh()
    # the column: a squat barrel on the rock
    stalk(stem, (0, 0, 0), (0, 0.32, 0), 0.2, 0.16, sides=7, segs=2, bend=(0, 0.02, 0))
    for k in range(7):  # foot flaring over the rock
        leaf(stem, (0, 0.03, 0), k / 7 * math.tau, 0.26, 0.16, -0.05, 0.15, segs=2)
    # tentacles: two rings of long curling petals
    for ring, (n, ln, tilt, curl, r) in enumerate([(14, 0.55, 0.75, 0.22, 0.13), (10, 0.42, 1.15, 0.18, 0.07)]):
        for k in range(n):
            a = k / n * math.tau + ring * 0.2 + (rng.random() - 0.5) * 0.15
            c = (math.cos(a) * r, 0.32, math.sin(a) * r)
            petal(bloom, c, a, ln * (0.85 + rng.random() * 0.3), 0.05, tilt, cup=0.2, tip_curl=curl)
            # glowing tip bead
            reach = ln * (0.85 + 0.15)
            tip = (math.cos(a) * (r + reach * math.cos(tilt) * 0.95), 0.32 + reach * math.sin(tilt) + curl * 0.9, math.sin(a) * (r + reach * math.cos(tilt) * 0.95))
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
        top = stalk(stem, (0, 0, 0), (math.cos(a) * 0.14 * (k > 0), h, math.sin(a) * 0.14 * (k > 0)), 0.03, 0.022, bend=(math.cos(a) * 0.1, 0, math.sin(a) * 0.1), segs=3)
        tops.append(top)
    for k, top in enumerate(tops):
        sc = 1 - k * 0.15
        # a nodding cup: bell facing up and out, the shape of two hands holding the sky
        rosette(bloom, top, 5, 0.22 * sc, 0.16 * sc, 1.0, cup=0.5, curl=0.05, rng=rng)
        ball(heart, add3(top, (0, 0.08 * sc, 0)), 0.05 * sc, rings=3, sides=6)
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
        top = stalk(stem, base, add3(base, (math.cos(a) * 0.05, 0.42 + rng.random() * 0.25, math.sin(a) * 0.05)), 0.022, 0.016, segs=2, bend=(0.03, 0, 0.02))
        rosette(bloom, top, 6, 0.13, 0.07, 0.2, cup=0.25, curl=0.02, rng=rng)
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
