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
        ex, ez = (max(abs(p[k]) for p in ps) * 2 for k in (0, 2))
        top = max(p[1] for p in ps)
        v, n, c = [], [], []
        for t in self.t:
            for p, q, k in t:
                v += [round(p[0] / ex, 4), round(p[1] / top, 4), round(p[2] / ez, 4)]
                n += [round(a, 3) for a in q]
                c += [round(min(1, a), 3) for a in k]
        return dict(v=v, n=n, c=c, tris=len(self.t))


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
    rng = random.Random(seed)
    m = Mesh()
    for u, x, z in disc(rng, 24, .95):
        h = 1.6 * rng.uniform(.62, 1.05) * (1 - .3 * u ** 3)
        a = rng.gauss(0, .85)
        r = h * rng.uniform(.25, .62)
        m.blade(x, z, h, rng.uniform(.10, .17), (math.cos(a) * r + x * .22, math.sin(a) * r + z * .22), rng.random() * math.tau, rng.uniform(.78, 1), bend)
    return m.done()


def stand(seed):
    rng = random.Random(seed)
    m = Mesh()
    for u, x, z in disc(rng, 20, 1.9):  # leaves
        h = 1.7 * rng.uniform(.6, 1)
        a = rng.gauss(0, .8)
        r = h * rng.uniform(.3, .6)
        m.blade(x, z, h, rng.uniform(.13, .19), (math.cos(a) * r, math.sin(a) * r), rng.random() * math.tau, rng.uniform(.62, .85), False)
    for u, x, z in disc(rng, 26, 1.9):  # stalks, each with a nodding head
        h = 2.5 * rng.uniform(.74, 1.02)
        a = rng.gauss(0, .5)
        r = h * rng.uniform(.18, .3)
        lx, lz, turn, tone = math.cos(a) * r, math.sin(a) * r, rng.random() * math.tau, rng.uniform(.82, 1)
        m.blade(x, z, h * .9, .06, (lx * .8, lz * .8), turn, tone, False, tip=mix(TIP, HEAD, .6))
        p = (x + lx * .62, h * .7, z + lz * .62)
        q = (x + lx * 1.35, h, z + lz * 1.35)
        mid = tuple(s + (t - s) * .4 for s, t in zip(p, q))
        n = unit((lx * .3, 1, lz * .3))
        w = .085
        ox, oz = (w * math.cos(turn), w * math.sin(turn))
        c0, c1 = tuple(k * tone * .8 for k in HEAD), tuple(k * tone for k in HEAD)
        l, k = (mid[0] - ox, mid[1], mid[2] - oz), (mid[0] + ox, mid[1], mid[2] + oz)
        for f in (((p, n, c0), (k, n, c1), (l, n, c1)), ((l, n, c1), (k, n, c1), (q, n, c1))):
            m.tri(*f)
            m.tri(*f[::-1])
    return m.done()


def build():
    out = {}
    for i in range(3):
        out["Clump%d" % (i + 1)] = clump(401 + i)
    for i in range(2):
        out["Tuft%d" % (i + 1)] = clump(411 + i, False)
        out["Sward%d" % (i + 1)] = field(421 + i, 150, 6.2, 1.25, .2, .5, False)
        out["Stand%d" % (i + 1)] = stand(431 + i)
        out["Broad%d" % (i + 1)] = field(441 + i, 120, 11.5, 1.6, .5, .7, False)
        out["Horizon%d" % (i + 1)] = field(451 + i, 130, 36, 2.0, 2.8, 1.2, False, both=False, rough=.4, root=(.66, .7, .62))
    return out


if __name__ == "__main__":
    M = build()
    for k, m in M.items():
        print("%-10s %4d triangles" % (k, m["tris"]))
    if len(sys.argv) > 1:
        json.dump(M, open(sys.argv[1], "w"))
