"""Purpose: the leviathan class: a Titan of Siren's End, raised from the skeleton of a slain leviathan, and a ghostwood ship of AshenFell, which never touches the sea.
Dependencies: fleet.py, yard.py, meshkit.py, numpy.
Public: titan(), ghostwood() -> Ship.

From the book: a new house may raise a Titan from the leviathan its founder killed, with a witness (Siren's End). A ghostwood hull takes three families a century and a half,
the frozen heartwood keeps its cold for ever and drives the water away, so she slides on a film of vapour (AshenFell).
"""
import math
import numpy as np
from meshkit import V, bez, rng, rotx, roty, rotz
from yard import PI, Ship, ring
from fleet import BONE, CREAM, FROST, WINE, beak, rib


def titan():
    s = Ship("titan", L=168, B=40, D=23, R=34, sf=22, sa=16, pf=2.6, ea=2.6, eb=.75, rb=.24, stem=((0, 0), (1, 26)), stern=((0, 0), (1, 20)), kup=(26, 10), ub=.5, flare=-.12, fine=(1.1, 1.7))
    s.hull(20, .6, ((.36, 1.3), (.62, 1.4), (.985, 1.5)), 39)
    s.deck(-104, 74, 24, 17, 1.8); s.deck(-172, -104, 38, 8, 1.8); s.bulkhead(-104, 24, 38, 1, inset=2); s.deck(74, 182, 44, 9, 2.4, wall=False); s.bulkhead(74, 24, 44, -1, inset=2.4)
    s.castle(.42, 14, n=9, rows=5, thick=1.4)
    b = BONE(s)
    # her ribs stand over the deck like the arches of a nave; the street runs beneath them
    for z in np.linspace(-96, 66, 13):
        k = 1 - .42 * (abs(z + 10) / 100) ** 2
        g = max(0, (-z - 28) / 68)  # the last ones before the bow spread like the wings of a gate: the sea stands open ahead
        for sd in (1, -1):
            q = z / s.L
            x, y, zz = s.hp(q, 1)
            P = [(sd * (s.hp(q, u)[0] + 1.3), *s.hp(q, u)[1:]) for u in np.linspace(.08, 1, 6)] + [(sd * (x + 6 + 5 * g), y + 17 * k, zz + 1), (sd * (x + 6 + 18 * g), y + 42 * k, zz + 5), (sd * (x - 7 + 38 * g), y + 66 * k, zz + 12), (sd * (x - 26 + 64 * g), y + 80 * k, zz + 20)]
            C = bez(P, 23)
            b.tube(C, [v * (.7 + .3 * k) for v in np.interp(np.linspace(0, 1, 23), [0, .3, .55, .8, 1], [1.5, 3.0, 3.7, 2.8, .25])], 8, 1.3, up=(sd, 0, 0), s=.04)
            for u in (.62, .985): p = s.hp(q, u); s.iron.box((sd * (p[0] + 2.4), p[1], p[2]), (2.8, 2.2, 8))
            if int(z) % 2: s.line(C[17], (sd * (x - 2), y, zz + 13), .2)
    # the skull at the prow: a leviathan's, swept crest and hooked jaws
    beak(s, -160, 38, 3.0, 1.7, horns=False)
    T = lambda x, y, z: V(x, 38 + (y - 13.6) * 3.0, -160 + (z + 40.5) * 3.0)
    for sd in (1, -1):
        for i, (r, back, up) in enumerate(((4.4, .75, 1.5), (3.4, .7, 1.05), (2.6, .65, .66))):  # the crest
            b.tube(bez([T(sd * (4.4 + i * 1.0), 18.4 - i * 1.6, -44 + i), T(sd * (9 + i * 2.2), 19 + 7 * up + i, -40 + i), T(sd * (11.5 + i * 2.6), 19 + 15 * up, -31 + i * 2), T(sd * (11 + i * 3), 19 + 18 * up, -19 * back)], 13), list(np.linspace(r, .1, 13)), 7)
        for i in range(3):  # jointed legs of the mouth, folded back along the hull
            a = T(sd * 6.4, 9 - i * 1.6, -46 + i * 3.4); e = a + V(sd * (15 - i * 2), -6 - i * 3, -10 + i * 7); t = e + V(-sd * 7, -14, -21 + i * 3)
            b.tube([a, (a + e) / 2 + V(sd * 1, 2, 0), e], [1.9, 1.5, 1.7], 6); b.tube(bez([e, e + (t - e) * .5 + V(sd * 3, 1, -4), t], 7), [1.7, 1.4, 1.2, 1.0, .7, .4, .05], 6)
    # masts: vertebrae threaded on iron
    M = []
    for n, (z, y0, h, k) in enumerate(((-122, 38, 150, .95), (-58, 24, 214, 1.15), (18, 24, 238, 1.32), (104, 44, 150, .9))):
        rake = .012 * (n + 1)
        a = lambda y, z=z, y0=y0, rake=rake: V(0, y, z + rake * (y - y0))
        M.append(a)
        # the three before the wheel stand astride the street on two legs that meet under the lowest sail: whoever steers sees through
        join = (92, 110, 108, y0)[n]
        s.wood.tube([a(join + (y0 + h - join) * q) for q in np.linspace(0, 1, 6)], [4.4 * k * (1 - .62 * q) for q in np.linspace((join - y0) / h, 1, 6)], 8, up=(0, 0, 1), s=.09)
        if n < 3:
            for sd in (1, -1):
                leg = lambda q, sd=sd: V(sd * (17 if n == 0 else 23) * (1 - q ** 3.4), y0 + (join + 5 - y0) * q, a(join)[2])
                s.wood.tube([leg(q) for q in np.linspace(0, 1, 7)], [2.5 * k] * 7, 8, up=(0, 0, 1), s=.09)
                for q in np.arange(.07, .95, 6.0 * k / (join - y0)): b.loft([ring(leg(q) + V(0, d * k, 0), 2.6 * k * f, 9) for d, f in ((-2.3, 1.12), (-1.5, 1.42), (1.3, 1.42), (2.2, 1.12))])
        for y in np.arange(join + 2, y0 + h * .62, 6.4 * k):
            r = 4.4 * k * (1 - .62 * (y - y0) / h)
            b.loft([ring(a(y + d * k), r * f, 9) for d, f in ((-2.5, 1.12), (-1.6, 1.42), (1.4, 1.42), (2.4, 1.12))])
        top = y0 + h
        rows = ((17, 24, 28), (25, 33, 36), (34, 40, 42)) if n in (1, 2) else ((17, 24, 26), (24, 30, 32), (30, 33, 34)) if n == 0 else ((17, 24, 28), (24, 29, 32))
        y = top - 6
        for i, (wt, wb, d) in enumerate(rows): s.square("Sail%d%d" % (n, i), a, y, wt * k, wb * k, d * k, 8.5 * k, WINE, yard=b, r=(.7 + .045 * wt) * k); y -= (d + 3.4) * k
        N = a(top - 12 * k); s.wood.loft([ring(N + V(0, d, 0), r * k, 10) for d, r in ((-1, 4), (0, 5), (4.6, 5.6), (4.6, 5), (.6, 4.2))])
        if n < 3: s.shrouds(a, y0 + h * .56, z + 3, 7, 3.4, r=.28, steps=26, spread=2)
        P = a(top); s.cloth("Pennant", WINE).quadgrid([[P + V(.8 * math.sin(i * 1.1), (1 - i / 9) * (1.8 if j else -1.8) - i * .3, 1 + i * 3.4) for j in range(2)] for i in range(10)], lambda i, j: (i * .1, .4 + j * .1))
    for a, y, e in ((M[0], 184, (0, 40, -262)), (M[0], 124, (0, 54, -196)), (M[1], 232, M[0](184)), (M[2], 256, M[1](232)), (M[3], 188, M[2](236))): s.line(a(y), e, .34)
    for n, (y, a_, f) in enumerate(((180, -132, -246), (140, -130, -206))): s.sheet("SailJib%d" % n, [(0, y - 2, -122), (0, y - 3, -121), (0, 58, a_ + 14), (0, 50, f)], (10, 0, 0), WINE)
    # a street on deck: houses between the ribs, a market under awnings, the hall of the house astern
    q = np.random.default_rng(5)
    for i, z in enumerate((-88, -47, -33, 14, 30)):
        for sd in (1, -1):
            w = 11 + 2 * q.random(); s.house(sd * (s.inside(z, 24) - w / 2 - 3.4), z + 2 * sd, w, 12 + 2 * q.random(), 24, 8 + 5 * q.random(), .8, ridge="x" if q.random() < .5 else "z", eave=1.2, chimney=i % 2 == 0)
    for i, z in enumerate((-20, 44)):
        for sd in (1, -1):
            x = sd * (s.inside(z, 24) - 9); s.cloth("Awning", (.52, .16, .17)).quadgrid([[V(x + sd * 6 * (u - .5) * 2, 33 + 2.4 * math.sin(PI * u), z - 7 + v * 14) for u in np.linspace(0, 1, 5)] for v in (0, .5, 1)], lambda i, j: (i * .4, j * .2))
            for dx in (-6, 6):
                for dz in (-7, 7): s.wood.tube([(x + dx, 24, z + dz), (x + dx, 33, z + dz)], .35, 5, up=(1, 0, 0))
            for d in (-4, 0, 4): s.crate((x + d, 24, z + 2), 2.8, d)
    for sd in (1, -1):
        s.stairs(sd * 24, 24, 44, 54, 20, 9); s.stairs(sd * 22, 24, 38, -86, -18, 8)
        s.house(sd * 27, 92, 15, 20, 44, 13, .8, eave=1.6)
        for z in np.linspace(-90, 60, 14): s.bow((sd * 38.4, 29, z + 6), -sd * PI / 2, 1.5, b); s.iron.box((sd * (s.inside(z, 15) + .4), 15, z), (1, 6, 7)); s.glow.box((sd * (s.inside(z, 15) + .9), 15, z), (.5, 2.4, 3.6))
        s.lantern(sd * 26, 86, 186, 4, (sd * 25, 76, 180))
    # the great hall: three storeys, its gable a ribcage, and the watch lantern of the house, seen for miles
    s.house(0, 152, 56, 46, 44, 26, .3, ridge="x", eave=2.2, chimney=True); s.house(0, 158, 38, 32, 74, 17, .5, ridge="x", eave=2); s.house(0, 163, 20, 18, 97, 12, .9, ridge="x", eave=1.6)
    tail = bez([(0, 22, 188), (0, 52, 206), (0, 92, 216), (0, 132, 210), (0, 158, 190), (0, 160, 172)], 25)
    b.tube(tail, list(np.linspace(4.4, 1.2, 25)), 8, up=(1, 0, 0))
    for i, p in enumerate(tail):
        k = 1 - i / 34; d = tail[min(24, i + 1)] - tail[max(0, i - 1)]; d /= np.linalg.norm(d); n = np.cross(V(1, 0, 0), d)
        b.tube([p, p - n * 5 * k, p - n * 11 * k + d * 4 * k], [2.4 * k, 1.6 * k, .08], 5, up=(1, 0, 0))
        for sd in (1, -1): b.tube([p, p + V(sd * 8 * k, 0, 0) + d * 3 * k], [2.0 * k, .1], 5)
    s.lantern(0, 134, 172, 6.4); s.line((0, 160, 172), (0, 155, 172), .5, mesh=s.iron)
    s.windows(27, 9, 5.4, 8); s.windows(39, 9, 5.4, 8, tilt=.2); s.windows(53, 8, 5.0, 7, tilt=.2)
    for z in (-74, -56, 22, 40): s.hatch(z, 24, 12, 9)
    s.wheel(84, 44, 2.2, b); s.rudder(17, 3.2); s.bow((0, 44, -140), 0, 3.2, b)
    for sd in (1, -1): s.bow((sd * 15, 43, -124), 0, 2.4, b)
    s.balusters([(-26, 44, 75), (26, 44, 75)], 4, 2.2, b, .3)
    return s


# -------------------------------------------------------------------------------------------------------------------- ghostwood
RISE = 3.2  # how high her lowest plank rides above the water

def ghostwood():
    """No keel, no strakes nailed to frames: a few dozen planks, each bent by three lifetimes, that sweep the whole length of her and go on past both ends."""
    s = Ship("ghostwood", L=128, B=24, D=-RISE, R=31, sf=22, sa=17, pf=2.4, pa=2.3, ea=2.0, eb=1.0, double=True, ra=1.9, rb=.95, stem=((0, 0), (1, 16)), stern=((0, 0), (1, 14)),
             kup=(17, 15), kb=(.25, .3), ub=.78, bp=1.7, bq=.8, flare=.06, fine=(.5, .5))
    g = s.m("Ghostwood", "ghostwood", 42)
    N, q0 = 11, np.random.default_rng(8)
    S = np.linspace(-.985, .985, 41)
    ends = []
    for sd in (1, -1):
        for k in range(N):
            u0, u1 = k / N - .012, (k + 1) / N + .004
            hi = k / (N - 1)
            mid = [V(sd * s.hp(q, (u0 + u1) / 2)[0], *s.hp(q, max(0, (u0 + u1) / 2))[1:]) for q in S]
            half = [V(*s.hp(q, min(1, u1))) - V(*s.hp(q, max(0, u0))) for q in S]
            half = [V(sd * h[0], h[1], h[2]) * .5 for h in half]
            # past the bow every plank goes on: the upper ones rise and curl over like a breaking wave, the lower ones feather out along the stem
            long_ = 16 + 62 * hi ** 1.5
            f0 = mid[0]; d0 = (mid[0] - mid[2]); d0 /= np.linalg.norm(d0)
            a0 = math.atan2(d0[1], -d0[2]); ex = []
            p = f0.copy(); a = a0
            for i in range(1, 15):
                t = i / 14; a = a0 + (2.0 * hi ** 1.2 + .25) * t ** 1.6 + .18 * hi
                p = p + V(-sd * abs(p[0]) * .18 + sd * .10 * (1 - hi), math.sin(a), -math.cos(a)) * long_ / 14 * V(1 / (long_ / 14), 1, 1); ex.append(p.copy())
            # past the stern they spread like the feathers of a wing
            b0 = mid[-1]; d1 = mid[-1] - mid[-3]; d1 /= np.linalg.norm(d1); c0 = math.atan2(d1[1], d1[2]); st = []; p = b0.copy(); l2 = 14 + 50 * hi ** 1.2
            for i in range(1, 13):
                t = i / 12; c = c0 + (.95 * hi + .1) * t ** 1.3
                p = p + V(sd * (.35 + 1.0 * (1 - hi)) * t, math.sin(c) * l2 / 12, math.cos(c) * l2 / 12); st.append(p.copy())
            path = ex[::-1] + mid + st
            w = [np.linalg.norm(half[0]) * (1 - (i / 14) ** 2.8 * .93) * (1 + .35 * hi * math.sin(PI * i / 15)) for i in range(14, 0, -1)] + [np.linalg.norm(h) for h in half] + [np.linalg.norm(half[-1]) * (1 - (i / 12) ** 1.8 * .96) for i in range(1, 13)]
            hv = [half[0] / np.linalg.norm(half[0])] * 14 + [h / np.linalg.norm(h) for h in half] + [half[-1] / np.linalg.norm(half[-1])] * 12
            # the breadth of the plank is carried along its bend from amidships, so that it never turns over where the ends curl
            along = [path[min(i + 1, len(path) - 1)] - path[max(0, i - 1)] for i in range(len(path))]
            along = [q / np.linalg.norm(q) for q in along]
            wide = [None] * len(path)
            for i in range(14, 14 + len(mid)):
                h = hv[i] - along[i] * np.dot(hv[i], along[i]); wide[i] = h / np.linalg.norm(h)
            for order in (range(13, -1, -1), range(14 + len(mid), len(path))):
                for i in order:
                    h = wide[i + (1 if i < 14 else -1)]; h = h - along[i] * np.dot(h, along[i]); wide[i] = h / np.linalg.norm(h)
            rows, U, L = [], [], 0
            for i, (c, r, t, h) in enumerate(zip(path, w, along, wide)):
                n = np.cross(t, h) * -sd
                th = .8 + .35 * hi
                rows.append([c + h * r + n * .05, c + h * r * .5 + n * th, c - h * r * .6 + n * (th + .35), c - h * r + n * .45, c - h * r * .9 - n * .25, c + h * r * .9 - n * .35])
                L += np.linalg.norm(path[i] - path[max(0, i - 1)]); U.append(L)
            sh = rng.random()
            g.shell(rows, lambda i, j: (U[i] * .014 + sh, (k % 4) * .25 + (j / 6) * .24), lambda r: [(.5, .5)] * 6)
            ends.append((ex[-1], st[-1]))
    D0, D1, D2 = 27.5, 35, 38  # main deck, foredeck, hall deck: from the main deck you lean on the rail and see the water
    # the cold of the heartwood shows in the joints below, where the vapour is born
    seam = s.m("Seam", "glow", 40, (.62, .90, 1.0))
    for sd in (1, -1):
        for k in range(1, 6):
            u = k / N
            seam.tube([V(sd * (s.hp(q, u)[0] + 1.35), *s.hp(q, u)[1:]) for q in np.linspace(-.90 + .05 * k, .90 - .05 * k, 34)], .42, 4, up=(0, 1, 0))
    # inside: a dark wall and a broad rail to lean on, so that the pale planks frame the deck
    for sd in (1, -1):
        Q = np.linspace(-.9, .52, 30); y0 = lambda z: D0 if -88 < z < 58 else D1
        rows = [[V(sd * max(.1, s.inside(p[2], y0(p[2])) - 1.4), y0(p[2]), p[2]) for p in (s.hp(q, 1) for q in Q)], [V(sd * max(.1, p[0] - 1.5), max(p[1] - .4, y0(p[2]) + .2), p[2]) for p in (s.hp(q, 1) for q in Q)]]
        n0 = len(s.planks.f); s.planks.quadgrid(rows, lambda i, j: (Q[j] * 7, i)); s.planks.facing(n0, lambda p: (-sd, 0, 0))
        g.tube([V(sd * (s.hp(q, 1)[0] - .7), s.hp(q, 1)[1] + .5, s.hp(q, 1)[2]) for q in np.linspace(-.9, .9, 38)], 1.0, 6, .6, up=(0, 1, 0), s=.03)
    # decks: dark ashwood, so that the pale planks glow against it
    dk = s.planks
    s.deck(-88, 58, D0, 15, 1.4, wall=False); s.deck(-122, -88, D1, 5, 1.0, wall=False); s.deck(58, 124, D2, 8, .9, wall=False)
    for z, y0, y1, f in ((-88, D0, D1, 1), (58, D0, D2, -1)):
        b_ = s.inside(z, y0) - 1.2; n0 = len(dk.f); dk.poly([(-b_, y0, z), (-b_, y1, z), (b_, y1, z), (b_, y0, z)], [(0, 0), (0, 1), (4, 1), (4, 0)]); dk.facing(n0, lambda p: (0, 0, f))
    for sd in (1, -1): s.stairs(sd * 13, D0, D2, 45, 13, 7, dk); s.stairs(sd * 9, D0, D1, -78, -10, 6, dk)
    ir = s.iron
    # three living trunks for masts: roots grip the deck, bare crowns hold the sails
    q = np.random.default_rng(12)
    for n, (z, y0, h, k) in enumerate(((-58, D0, 138, .92), (2, D0, 176, 1.12), (73, D2, 128, .86))):
        C = bez([(0, y0 - 1, z), (0, y0 + h * .3, z - 5 * k), (0, y0 + h * .65, z - 1 * k), (0, y0 + h, z + 15 * k)], 15)
        g.tube(C, [k * r for r in np.interp(np.linspace(0, 1, 15), [0, .06, .2, .7, 1], [4.6, 3.3, 2.7, 1.7, .3])], 9, up=(0, 0, 1), s=.03)
        for a in np.linspace(0, 2 * PI, 8)[:-1]:  # roots
            d = V(math.cos(a), 0, math.sin(a)); g.tube(bez([C[0] + V(0, 6 * k, 0) + d * 2 * k, C[0] + V(0, 2.2, 0) + d * 5 * k, C[0] + V(0, .9, 0) + d * (9 + 3 * q.random()) * k], 7), [1.5 * k, 1.3 * k, 1.1 * k, .9 * k, .7 * k, .45 * k, .1], 5)
        # one tall sail like a wing: branches of the trunk itself are its battens
        A = lambda t: C[0] * (1 - 0) * 0 + np.array([np.interp(t, np.linspace(0, 1, 15), [c[i] for c in C]) for i in range(3)])
        R = 9; rows = []
        for i in range(R):
            t = 1 - i / (R - 1) * .80; p = A(t); reach = (46 * math.sin(PI * min(1, (1 - t) * 1.02 + .10)) ** .72 + 3) * k
            lift = 15 * k * (t - .25)
            row = [p + V(6.5 * k * math.sin(PI * min(1, v * 1.04)) * math.sin(PI * (i + .8) / (R + .6)), lift * v ** 1.5, 1.6 * k + reach * v) for v in np.linspace(0, 1, 9)]
            rows.append(row)
            if i: g.tube(row, [k * r for r in np.linspace(.95, .10, 9)], 5, up=(1, 0, 0), s=.03)
        fine = []
        for i in range(R - 1):
            for m_ in range(3 if i < R - 2 else 4):
                w_ = m_ / 3; fine.append([a_ * (1 - w_) + b_ * w_ + V(0, 0, -(.9 + 2.2 * v) * k * math.sin(PI * w_)) for v, (a_, b_) in zip(np.linspace(0, 1, 9), zip(rows[i], rows[i + 1]))])
        s.cloth("SailWing%d" % n, FROST, "frostcloth").quadgrid(fine, lambda i, j: (j / 8 * .96 + .02, 1 - i / (len(fine) - 1) * .96 - .02))
        for i in range(7):  # the bare crown, forward of the trunk
            t = .70 + .29 * i / 6; p = A(t); d = V((q.random() - .5) * 9, 9 + 5 * q.random(), -9 - 5 * q.random() + i * 1.4) * k * (1.15 - .1 * i)
            B = bez([p, p + d * .5 + V(0, -1.5, -1.5) * k, p + d], 6); g.tube(B, [k * r for r in (.7, .6, .48, .36, .22, .04)], 5, s=.03)
            for w_ in (2, 3): e = B[w_] + V((q.random() - .5) * 5, 5, -2) * k; g.tube([B[w_], (B[w_] + e) / 2 + V(0, -.6, -.4) * k, e], [.3 * k, .22 * k, .03], 4)
        for sd in (1, -1):
            for dz in (-9, 8): s.line(A(.62), (sd * (s.inside(z + dz, 29) - .4), s.rail(np.clip((z + dz) / 128, -1, 1)) - .4, z + dz), .17)
    # halls that grow out of the deck: arched branches with panes of ice-clear horn between them
    pane = s.m("Panes", "glow", 30, (.62, .86, .92))
    def hall(Z, half, y0, rise):
        arch = {1: [], -1: []}
        for i, z in enumerate(Z):
            b_, top = half(z), y0 + rise * (1 - .30 * (2 * i / (len(Z) - 1) - 1) ** 2)
            for sd in (1, -1):
                P = [(sd * b_, y0 - .6, z), (sd * b_ * 1.05, y0 + rise * .48, z), (sd * b_ * .62, top - rise * .15, z + 1), (0, top, z + 2)]
                g.tube(bez(P, 9), list(np.linspace(.065 * rise, .034 * rise, 9)), 6, up=(0, 0, 1), s=.03)
                arch[sd].append([p - V(sd * .3, .3, 0) for p in bez(P, 7)])
        for sd in (1, -1):
            n0 = len(pane.f); pane.quadgrid(arch[sd], lambda i, j: (i * .3, j * .2)); pane.facing(n0, lambda p: (sd, .5, 0))
        ridge = [p[-1] + V(0, .6, 0) for p in arch[1]]; g.tube([ridge[0] - V(0, -2.4, 4), *ridge, ridge[-1] + V(0, 2.4, 4)], [.1] + [.05 * rise] * len(ridge) + [.1], 5, up=(1, 0, 0), s=.03)
    hall(np.linspace(78, 116, 6), lambda z: s.inside(z, D2) - 4.5, D2, 17)
    hall(np.linspace(-27, -9, 4), lambda z: 6.4, D0, 9.5)
    ir.tube([(3, D0 + 6, -11), (3, D0 + 14, -11)], .6, 6, up=(0, 0, 1)); s.glow.box((0, D0 + 1.2, -18), (2.4, 1.2, 2.4))
    # the wall of names at the front of the hall deck: the families who bent her, and room for those to come
    for x in np.arange(-7.5, 8, 2.5):
        g.box((x, (D0 + D2) / 2 + .2, 57.4), (2.1, D2 - D0 - 1.2, .5))
        for k in range(9):
            w_ = .8 + q0.random() * .7
            ir.box((x - .75 + w_ / 2, D2 - 1.6 - k * .92, 57.1), (w_, .16, .12))
    # what a crew leaves about
    for p in ((-15, D0 + 1.2, -40), (-13.2, D0 + 1.2, -41.6), (-15.4, D0 + 1.2, -43.2), (14.5, D0 + 1.2, 34), (12.6, D0 + 1.2, 35.4)): s.barrel(p)
    for i, p in enumerate(((13.5, D0, -36), (12, D0, -39.5), (13.2, D0 + 2.2, -37.4), (-15.5, D0, 26), (-13.6, D0, 28.6))): s.crate(p, 2.2, i * .8)
    for x, z in ((-7, -48), (8, 12), (-9, 10), (7, -66)):
        for k in range(3): s.rope.tube([V(x, D0 + .4 + k * .32, z) + V(math.cos(a) * (1.7 - k * .2), 0, math.sin(a) * (1.7 - k * .2)) for a in np.linspace(0, 2 * PI, 11)], .19, 4, cap=False)
    s.balusters([(-7, D2, 58.4), (7, D2, 58.4)], 2.6, 1.6, g, .16)
    for sd in (1, -1): s.balusters([(sd * (s.inside(z, D2) - 1.6), D2, z) for z in (60, 68, 76, 84, 92)], 2.6, 1.8, g, .16)
    # iron of the volcano: black bands with the names of the families, and cages for the cold lamps
    for sd in (1, -1):
        for u, t in ((.74, .5),): ir.tube([V(sd * (s.hp(q_, u)[0] + 1.9), *s.hp(q_, u)[1:]) for q_ in np.linspace(-.92, .92, 40)], t, 4, .6, twist=PI / 4)
        for z in np.linspace(-84, 84, 9):
            q_ = z / 128; ir.tube([V(sd * (s.hp(q_, u)[0] + 1.75), *s.hp(q_, u)[1:]) for u in np.linspace(.2, 1.0, 12)], .7, 4, .7, up=(sd, 0, 0), twist=PI / 4)
        for z in (-70, -30, 28, 66): s.lantern(sd * (s.inside(z, 30) + 2.8), s.rail(z / 128) - 4.6, z, 1.5, (sd * (s.inside(z, 30) - .4), s.rail(z / 128) + .6, z))
        for z in np.linspace(-40, 40, 5): s.bow((sd * 19.5, D0 + 3.2, z), -sd * PI / 2, 1.2, g)
    s.wheel(61.5, D2, 1.1, g); s.hatch(-41, D0, 9, 8); s.hatch(30, D0, 8, 8)
    P, Q = ends[N - 1]  # the lamp in the curl of the bow
    s.lantern(0, P[1] - 13, P[2] + 1, 3.0); s.line(P * V(0, 1, 1), (0, P[1] - 3, P[2] + 1), .2, mesh=ir)
    dk.tex = "ashdeck"; dk.uv = [[(u * 1.0, v * .8) for u, v in f] for f in dk.uv]
    return s
