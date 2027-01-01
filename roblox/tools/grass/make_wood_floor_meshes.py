#!/usr/bin/env python3
"""Small plants for the floors of the five woods (GrassWoodFloor), made the same way as the meadow's weeds.

New shapes: LaceFern, LaceFernFar, PaleCaps, Bilberry, BilberryFar, Ivy, Shoots.
Shapes named Game_... are only stand-ins for pictures: the woods already have those models (Plants folders: Bell, Caps,
Drift, Litter, MossPad). Never upload them.
"""
import math
import random

from make_meadow_meshes import Weed, mix, unit

TAU = math.tau
UP = (0, 1, 0)


def rgb(r, g, b):
    return (r / 255, g / 255, b / 255)


def dim(col, k):
    return tuple(v * k for v in col)


def lacefern(seed):
    """Each side leaf stands apart from the next, so light and ground show between them."""
    m, r, far = Weed(seed), random.Random(seed + 1), Weed.lite
    fronds, pairs = (6, 6) if far else (9, 13)
    for k in range(fronds):
        a, reach, h = k * TAU / fronds + r.uniform(-.3, .3), r.uniform(1.25, 1.95), r.uniform(.85, 1.5)
        c, s, bow = math.cos(a), math.sin(a), r.uniform(-.35, .35)
        at = lambda t: (c * reach * t - s * bow * t * t, h * math.sin(t * 2.45) ** .9 + .05, s * reach * t + c * bow * t * t)
        col = rgb(136, 178, 108) if k % 4 else rgb(162, 186, 110)
        if not far:
            m.stem(at(0), at(.5), .05, rgb(96, 88, 58))
            m.stem(at(.48), at(1), .035, col)
        for i in range(pairs):
            t = .16 + .82 * i / pairs
            p, step = at(t), .82 / pairs
            q = at(min(1, t + step * (.95 if far else .62)))  # the gap is the rest of the step
            w = .46 * math.sin(math.pi * min(1, t + .10) ** .75) ** .8 * (1.0 if i % 2 else .9) + .03
            for side in (1, -1):
                f = .30 * w
                tip = (p[0] - s * side * w + c * f, p[1] - .16 * w - .05, p[2] + c * side * w + s * f)
                n = unit((c * .2 - s * side * .35, 1, s * .2 + c * side * .35))
                m.both((p, UP, dim(col, .66 + .3 * t)), (tip, n, dim(col, .84 + .22 * t)), (q, UP, dim(col, .66 + .3 * t)))
        e, g = at(.93), at(1.0)
        m.both((e, UP, col), ((g[0] + c * .1, g[1] - .03, g[2] + s * .1), UP, dim(col, 1.1)), ((e[0] - s * .04, e[1], e[2] + c * .04), UP, col))
    return m.done()


def palecaps(seed):
    """A handful of small pale bells on thin stalks, no two the same height."""
    m, r = Weed(seed), random.Random(seed + 1)
    for k in range(7):
        a, d, h = k * 2.4, .16 * math.sqrt(k) + .05, r.uniform(.34, .82)
        x, z = math.cos(a) * d * 1.5, math.sin(a) * d * 1.5
        top = (x + r.uniform(-.1, .1), h, z + r.uniform(-.1, .1))
        m.stem((x, 0, z), (top[0], top[1] + .04, top[2]), .05, rgb(204, 194, 170), .7)
        w, n = r.uniform(.13, .22), 7
        rim, mid = rgb(202, 190, 162), rgb(226, 218, 196)
        rings = []
        for rad, up, c in ((1, -.02, dim(rim, .86)), (.78, .10, rim), (.40, .19, mid)):
            rings.append([((top[0] + math.cos(i / n * TAU) * w * rad, top[1] + up * w / .17, top[2] + math.sin(i / n * TAU) * w * rad), unit((math.cos(i / n * TAU) * .6, .9, math.sin(i / n * TAU) * .6)), c) for i in range(n)])
        for one, two in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                m.tri(one[i], two[i], one[j])
                m.tri(one[j], two[i], two[j])
        tip = ((top[0], top[1] + .22 * w / .17, top[2]), UP, rgb(196, 168, 124))
        for i in range(n):
            m.tri(rings[-1][i], tip, rings[-1][(i + 1) % n])
            m.tri(rings[0][(i + 1) % n], ((top[0], top[1] + .02, top[2]), (0, -1, 0), rgb(150, 134, 108)), rings[0][i])  # underneath
    return m.done()


def bilberry(seed):
    """A low cushion: fine twigs, small leaves that turn rust in places, a few dusty blue berries."""
    m, r, far = Weed(seed), random.Random(seed + 1), Weed.lite
    for k in range(13 if far else 22):
        u = math.sqrt((k + .5) / (13 if far else 22))
        a = k * 2.39996
        x, z = math.cos(a) * u * 1.05, math.sin(a) * u * 1.05
        h = (1.0 - .45 * u * u) * r.uniform(.72, 1.1)
        top = (x * 1.28, h, z * 1.28)
        if not far:
            m.stem((x * .7, 0, z * .7), top, .035, rgb(96, 84, 56))
        col = rgb(158, 104, 72) if k % 9 == 4 else mix(rgb(98, 130, 78), rgb(134, 156, 88), r.random())
        for i in range(3 if far else 8):
            t, w = .40 + .60 * i / (2 if far else 7), a + i * 2.4
            L, W = (.40, .30) if far else (.22, .13)
            p = (x * (.7 + .58 * t), h * t, z * (.7 + .58 * t))
            e = (p[0] + math.cos(w) * L, p[1] + .10, p[2] + math.sin(w) * L)
            mx, mz = p[0] + math.cos(w) * L * .5, p[2] + math.sin(w) * L * .5
            l, q = ((mx - math.sin(w) * W * o, p[1] + .09, mz + math.cos(w) * W * o) for o in (.6, -.6))
            lo, hi = dim(col, .42 + .3 * t), dim(col, .72 + .36 * t)
            m.both((p, UP, lo), (l, unit((math.cos(a) * .3, 1, math.sin(a) * .3)), hi), (e, UP, hi))
            m.both((p, UP, lo), (e, UP, hi), (q, unit((math.cos(a) * .3, 1, math.sin(a) * .3)), dim(hi, .9)))
        if k % 6 == 2 and not far:
            m.head((top[0], h * .84, top[2]), .07, .09, rgb(70, 76, 112), rgb(104, 110, 142), 5)
            m.head((top[0], h * .84, top[2]), .07, -.06, rgb(54, 58, 92), n=5)
    return m.done()


def ivy(seed):
    """Runners that creep over the ground and lift their leaves a little, each leaf with three points."""
    m, r = Weed(seed), random.Random(seed + 1)
    far = Weed.lite
    for k in range(7):
        a, reach, bow = k * TAU / 7 + r.uniform(-.3, .3), r.uniform(1.4, 2.3), r.uniform(-.9, .9)
        c, s = math.cos(a), math.sin(a)
        at = lambda t: (c * reach * t - s * bow * t * t, .07 + .05 * math.sin(t * 9 + k), s * reach * t + c * bow * t * t)
        for i in range(0 if far else 3):
            m.stem(at(i / 3), at((i + 1) / 3), .05, rgb(104, 82, 58), .8)
        for i in range(0, 9, 2 if far else 1):
            t = .08 + .1 * i
            p, w = at(t), a + (1 if i % 2 else -1) * r.uniform(.7, 1.3)
            g, L = r.uniform(.16, .42), r.uniform(.30, .44) * (1.4 if far else 1)
            col = mix(rgb(88, 124, 72), rgb(140, 160, 88), r.random()) if (i + k) % 8 else rgb(176, 84, 76)
            o = (p[0] + math.cos(w) * .12, p[1] + g, p[2] + math.sin(w) * .12)
            pt = lambda v, d, y: (o[0] + math.cos(w + v) * L * d, o[1] + y, o[2] + math.sin(w + v) * L * d)
            heart = (pt(0, .28, .05), UP, dim(col, .72))
            rim = [(pt(v, d, y), UP, dim(col, q)) for v, d, y, q in ((-2.5, .34, 0, .8), (-1.15, .82, -.03, 1), (-.5, .55, .02, .95), (0, 1.12, -.07, 1.08), (.5, .55, .02, .9), (1.15, .82, -.03, .95), (2.5, .34, 0, .8))]
            if far: rim = [rim[0], rim[1], rim[3], rim[5], rim[6]]
            for u, v in zip(rim, rim[1:]):
                m.both(heart, u, v)
    return m.done()


def shoots(seed):
    """Young shoots round a stump. The middle stays empty: the stump stands there."""
    m, r = Weed(seed), random.Random(seed + 1)
    for k in range(12):
        a, h = k * TAU / 12 + r.uniform(-.2, .2), r.uniform(1.3, 3.1)
        c, s = math.cos(a), math.sin(a)
        foot, top = (c * 1.75, 0, s * 1.75), (c * (1.9 + .16 * h), h, s * (1.9 + .16 * h))
        m.stem(foot, top, .07, rgb(132, 92, 66))
        for i in range(6):
            t = .25 + .15 * i
            p = tuple(u + (v - u) * t for u, v in zip(foot, top))
            m.leaf(p, a + i * 2.4, .72 - .05 * i, .42, mix(rgb(96, 124, 58), rgb(142, 150, 74), t), .25, .22, .7)
    return m.done()


# ---- stand-ins for what the woods already have ---------------------------------------------------------------------
def leaves_on(seed, n, wx, wz, high, cols):
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(n):
        u, a = math.sqrt((i + .5) / n), i * 2.39996
        if i % 4 == 0: u *= r.uniform(.9, 1.3)  # the rim frays out
        x, z = math.cos(a) * u * wx / 2, math.sin(a) * u * wz / 2
        y = high * max(0, 1 - u * u) * .85 + r.uniform(.02, .14)
        w, L, col = r.random() * TAU, r.uniform(.38, .68), dim(r.choice(cols), r.uniform(.72, 1.08))
        up = r.uniform(-.14, .22)
        c, s = math.cos(w) * L, math.sin(w) * L
        p, q = ((x - c, y, z - s), UP, dim(col, .75)), ((x + c, y + up, z + s), UP, col)
        l, k = ((x - s * .5 * o, y + .10, z + c * .5 * o) for o in (1, -1))
        m.both(p, (l, unit((-s * .5, 1, c * .5)), col), q)
        m.both(p, q, (k, unit((s * .5, 1, -c * .5)), dim(col, .86)))
    return m


def boxed(m):
    """Weed.done makes the sides equal; these keep the width and depth they have."""
    d = m.done()
    return d


OAK = [rgb(150, 104, 58), rgb(122, 80, 48), rgb(168, 128, 70), rgb(104, 74, 50)]
WINE = [rgb(138, 66, 60), rgb(112, 54, 56), rgb(156, 92, 66), rgb(108, 72, 56)]


def drift(cols, seed):
    return lambda: boxed(leaves_on(seed, 620, 14, 7.5, 1.7, cols))


def litter(cols, seed):
    return lambda: boxed(leaves_on(seed, 130, 17, 9.5, .12, cols))


def mosspad(seed):
    m, r = Weed(seed), random.Random(seed + 1)
    R, N = 7, 16
    P = lambda i, j: (math.cos(j / N * TAU) * (i / R) * 2.4 * (1 + .12 * math.sin(j * 1.9 + seed)), (1 - (i / R) ** 2.4) * .9 * (1 + .14 * math.sin(i * 2 + j * 1.3)), math.sin(j / N * TAU) * (i / R) * 1.6 * (1 + .12 * math.sin(j * 2.3 + seed)))
    col = lambda i, j: dim(mix(rgb(132, 158, 92), rgb(176, 192, 122), .5 + .5 * math.sin(i * 2.1 + j * 1.7)), 1 - .35 * (i / R) ** 2)
    V = lambda i, j: (P(i, j % N), unit((math.cos(j / N * TAU) * (i / R) ** 1.5, .8, math.sin(j / N * TAU) * (i / R) ** 1.5)), col(i, j % N))
    for i in range(R):
        for j in range(N):
            m.both(V(i, j), V(i + 1, j + 1), V(i + 1, j))
            if i: m.both(V(i, j), V(i, j + 1), V(i + 1, j + 1))
    for i in range(150):  # a soft pile on it
        a, u = i * 2.4, math.sqrt(i / 150) * .92
        x, z, y = math.cos(a) * u * 2.4, math.sin(a) * u * 1.6, (1 - u ** 2.4) * .9
        w = r.random() * TAU
        c = dim(rgb(184, 200, 126), r.uniform(.8, 1.1))
        m.both(((x - math.cos(w) * .05, y - .05, z - math.sin(w) * .05), UP, dim(c, .7)), ((x + math.cos(w) * .05, y - .05, z + math.sin(w) * .05), UP, dim(c, .7)), ((x, y + r.uniform(.1, .2), z), UP, c))
    return m.done()


def bell(seed):
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(16):
        m.leaf((math.cos(i * 2.4) * .8, 0, math.sin(i * 2.4) * .8), i * 2.4 + 1, r.uniform(.9, 1.4), .12, rgb(78, 108, 60), .55, .35)
    for k in range(13):
        a, d, h = k * 2.4, .42 * math.sqrt(k), r.uniform(1.2, 2.0)
        x, z = math.cos(a) * d, math.sin(a) * d
        way = r.random() * TAU
        c, s = math.cos(way), math.sin(way)
        top = (x + c * .42, h, z + s * .42)
        m.stem((x, 0, z), (x + c * .08, h * .75, z + s * .08), .05, rgb(92, 112, 76))
        m.stem((x + c * .08, h * .75, z + s * .08), top, .04, rgb(92, 104, 92))
        for i in range(6):
            t = .5 + i * .1
            p = (x + c * (.08 + .34 * t * t) + r.uniform(-.06, .06), h * (.66 + .34 * t) - .05, z + s * (.08 + .34 * t * t) + r.uniform(-.06, .06))
            m.head((p[0], p[1] - .2, p[2]), .085, .2, rgb(128, 124, 176), rgb(98, 96, 150), 5)
    return m.done()


def bellfar(seed):
    """The woods' own bluebells (Bell1) seen from further off: a drooping violet spray on each stalk, little else."""
    m, r = Weed(seed), random.Random(seed + 1)
    for i in range(7):
        m.leaf((math.cos(i * 2.4) * .8, 0, math.sin(i * 2.4) * .7), i * 2.4 + 1, r.uniform(.8, 1.2), .2, rgb(78, 108, 60), .55, .35)
    for k in range(11):
        a, d, h = k * 2.4, .44 * math.sqrt(k), r.uniform(1.3, 1.85)
        x, z, way = math.cos(a) * d, math.sin(a) * d * .9, r.random() * TAU
        c, s = math.cos(way), math.sin(way)
        low, top, tip = (x, h * .45, z), (x + c * .12, h, z + s * .12), (x + c * .44, h * .76, z + s * .44)
        light, deep = rgb(106, 102, 154), rgb(78, 76, 128)
        m.both((low, UP, deep), (top, UP, light), (tip, UP, light))
        m.both(((x - s * .15, h * .74, z + c * .22), UP, deep), ((x + s * .15, h * .74, z - c * .22), UP, deep), (top, UP, light))
        m.both(((x - .05, 0, z), UP, rgb(70, 92, 58)), ((x + .05, 0, z), UP, rgb(70, 92, 58)), (top, UP, rgb(92, 112, 76)))
    return m.done()


def caps(seed):
    m, r = Weed(seed), random.Random(seed + 1)
    for k in range(6):
        a, d, h = k * 2.4, .55 * math.sqrt(k), r.uniform(.5, 1.25)
        x, z, w = math.cos(a) * d * 1.3, math.sin(a) * d, r.uniform(.32, .6)
        m.stem((x, 0, z), (x, h, z), .18, rgb(190, 172, 140), .75)
        m.cup((x, h + .02, z), w, -.06, rgb(128, 92, 66), rgb(150, 120, 86), 8)
        m.head((x, h - .04, z), w, .34, rgb(108, 66, 42), rgb(146, 96, 62), 9)
    return m.done()


NEW = ("LaceFern", "LaceFernFar", "PaleCaps", "Bilberry", "BilberryFar", "Ivy", "IvyFar", "Shoots", "ShootsFar", "WoodBellFar")


def build():
    out, Weed.lite = {}, False  # the meadow leaves it on
    for name, make, seed in (("LaceFern", lacefern, 701), ("PaleCaps", palecaps, 711), ("Bilberry", bilberry, 721), ("Ivy", ivy, 731), ("Shoots", shoots, 741)):
        out[name] = make(seed)
    Weed.lite = True
    out["LaceFernFar"], out["BilberryFar"], out["IvyFar"], out["ShootsFar"] = lacefern(701), bilberry(721), ivy(731), shoots(741)
    out["WoodBellFar"] = bellfar(771)
    Weed.lite = False
    for name, make in (("Game_Drift", drift(OAK, 751)), ("Game_DriftWine", drift(WINE, 752)), ("Game_Litter", litter(OAK, 753)), ("Game_LitterWine", litter(WINE, 754)),
                       ("Game_MossPad", lambda: mosspad(761)), ("Game_Bell", lambda: bell(771)), ("Game_Caps", lambda: caps(781))):
        out[name] = make()
    return out


if __name__ == "__main__":
    for k, m in build().items():
        print("%-16s %4d triangles  %s" % (k, m["tris"], m["size"]))
