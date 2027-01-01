"""Purpose: the ship parts one sees from another ship: the prizes cut from leviathans, and the gear a yard bolts on. Each changes her outline, not only her numbers.
Dependencies: game.py, yard.py, meshkit.py, finish.py (bpy).
Public: python3 parts.py <out folder> <ship,ship...> -> <ship>-parts.glb; parts(id) -> Ship with meshes Fit_<part id>, Fit_<part id>Dark, Fit_<part id>Glow as in game.fits. Worked from the hull lines, so every ship gets all of them.
"""
import math
import sys
import numpy as np
import fleet
from game import lines, ready
from meshkit import V, bez, rotx, roty
from yard import PI, Ship, ring

SHELL, PALE, STONE, EEL, TIMBER = (.80, .80, .66), (1.25, 1.28, 1.26), (.74, .76, .74), (.50, .58, .52), (.74, .58, .44)


def spot(id, r, high, z0, z1, wide=0.0):
    """The freest place on her deck for a thing so broad and high: middle first. Everything in ship lines."""
    full, k = ready(id).meshes, fleet.FLEET[id][6]; s = lines(id)
    P = np.concatenate([np.array([np.mean([m.v[i] for i in f], 0) for f in m.f] + list(m.v)) for n, m in full.items() if m.f and not n.startswith(("Sail", "Furled", "Rope"))]) / k
    deck = np.array([np.mean([full["Deck"].v[i] for i in f], 0) for f in full["Deck"].f]) / k; best = None
    for z in np.linspace(z0, z1, 13) * s.L:
        for x in sorted({0.0, *(q * s.B for q in np.linspace(-wide, wide, 7))}, key=abs):
            under = deck[(abs(deck[:, 2] - z) < s.L * .12) & (abs(deck[:, 0] - x) < s.B * .6)]
            if not len(under): continue
            y = float(np.median(under[:, 1])); d = P - (x, y, z); n = int(((abs(d[:, 0]) < r) & (abs(d[:, 2]) < r) & (d[:, 1] > .35) & (d[:, 1] < high)).sum()); cost = n * 10 + abs(x) * .5 + abs(z / s.L - (z0 + z1) / 2)
            if best is None or cost < best[0]: best = (cost, x, y, z, n)
    print(id, "place", [round(float(q), 2) for q in best[1:]]); return V(*best[1:4])


def parts(id):
    s, o = lines(id), Ship(id); o.L, k, rnd = s.L, s.B / 5.2, np.random.default_rng(7)
    fit = lambda n, tint, tex="iron", smooth=30: o.m("Fit_" + n, tex, smooth, tint)
    stem = lambda u, d=0.0: V(0, *s.hp(-1, u)[1:]) + V(0, 0, -d)
    side = lambda a, u, sd, out=0.0: s.at(a, u, sd, out)
    # ---- cut from leviathans
    m = fit("ShoreShellPlating", (.64, .62, .52), "paintpale", 28)  # Kishar: shells as broad as a door, laid like tiles along her side
    n = 11 if s.L > 20 else 7; step = 1.72 / n
    for row, (u, up) in enumerate(((.60, .20), (.84, .17))):
        for j in range(n + row):
            a = -.86 + step * (j + (.5 if not row else 0)); h = (s.rail(a) - s.keel(a)) * up; w = step * s.L * .62
            if abs(a) > .93: continue
            for sd in (1, -1):
                p, T = side(a, u, sd, .06 * k); big = .9 + .2 * rnd.random(); q = np.linspace(0, PI * 2, 11)[:-1]
                edge = lambda f, out: [p + T @ V(out, h * big * f * (math.sin(t) * (1.0 if math.sin(t) > 0 else 1.15)), w * big * f * math.cos(t) * (1 - .22 * math.sin(t))) for t in q]
                m.loft([edge(1.0, 0), edge(1.02, .22 * k), edge(.60, .52 * k), edge(.14, .62 * k)])
                for t in (-1.0, -.35, .35, 1.0): m.tube([p + T @ V(.60 * k, h * .7, 0), p + T @ V(.60 * k, -h * .35 * math.cos(t), w * .55 * math.sin(t)), p + T @ V(.24 * k, -h * 1.12 * math.cos(t), w * 1.0 * math.sin(t))], [.05 * k, .13 * k, .10 * k], 3, up=tuple(T @ V(1, 0, 0)))
    m.uv = [[(.30 + u_ * .002, .545 + v_ * .002) for u_, v_ in t] for t in m.uv]  # a shell has no planks
    m, b = fit("DrownedBell", (.56, .78, .68), "copper", 40), fit("DrownedBellDark", (.50, .42, .36), "wood_hull")  # a city's bell in a yoke over her bow
    z = -s.L * .74; foot = s.rail(-.74); x = s.inside(z, foot - .2); K = 2.1 * k; c = V(0, foot + 2.35 * K, z)
    m.loft([ring(c + V(0, y * .62 * K, 0), r * .62 * K, 14) for y, r in ((.1, .05), (.05, .55), (-.35, .80), (-1.1, .92), (-1.7, 1.16), (-2.0, 1.42), (-2.15, 1.48), (-2.05, 1.25))])
    for y, r in ((-.5, .86), (-1.55, 1.12)): m.loft([ring(c + V(0, (y + d) * .62 * K, 0), (r + .07) * .62 * K, 14) for d in (-.07, .07)], capends=False)
    m.tube([c + V(0, -.5 * K, 0), c + V(0, -1.5 * K, 0)], [.07 * K, .15 * K], 6, up=(1, 0, 0))
    for sd in (1, -1): b.tube([V(sd * x, foot - .5, z), V(sd * x * .92, foot + 1.5 * K, z), V(sd * x * .55, foot + 2.55 * K, z)], [.20 * K, .18 * K, .15 * K], 4, up=(0, 0, 1), twist=PI / 4); [b.tube([V(sd * x * .94, foot + 1.3 * K, z), V(sd * s.inside(z + e, foot) * .96, foot - .2, z + e)], .11 * K, 4, up=(1, 0, 0), twist=PI / 4) for e in (-1.3 * K, 1.3 * K)]
    b.tube([V(-x * .7, foot + 2.55 * K, z), V(x * .7, foot + 2.55 * K, z)], .2 * K, 4, up=(0, 1, 0), twist=PI / 4)
    m, b = fit("SilentTusk", PALE, "bone", 45), fit("SilentTuskDark", (.8, .78, .78))  # Shaqum: a sickle as long as a boat, low over the water and up again
    P = bez([stem(.80, -.5 * k), stem(.50, 1.2 * k), stem(.34, 5.4 * k), stem(.52, 9.0 * k), stem(1.0, 10.4 * k) + V(0, .8 * k, 0)], 15); R = [.95, 1.0, 1.02, 1.0, .96, .9, .83, .75, .66, .56, .46, .35, .24, .13, .02]
    m.tube(P, [r * .92 * k for r in R], 9, 1.25, up=(1, 0, 0))
    for i in (1, 3): b.loft([ring(P[i] + V(0, 0, d * k), 1.12 * k * R[i], 9, axis="z", sy=1.25) for d in (-.22, .22)], capends=False)
    for sd in (1, -1): b.tube([P[3] + V(sd * .7 * k, .3 * k, 0), V(sd * s.hp(-.90, .9)[0], *s.hp(-.90, .9)[1:])], .11 * k, 4, up=(0, 1, 0))
    m, b = fit("StandingTooth", STONE, "bone", 25), fit("StandingToothDark", (.8, .78, .78))  # Labbu: a stone with an edge, bolted where the stem was
    top, low = (stem(.60, 1.3 * k) if id == 'jaeger' else stem(1.0, .1 * k) + V(0, 2.9 * k, -.4 * k)), stem(.10, .2 * k); Q = [low + (top - low) * t + V(0, 0, -math.sin(t * PI) * 1.5 * k) for t in (0, .2, .45, .7, .88, 1)]
    m.loft([[p + V(x * w * k, y_ * .1, zz * w * k) for x, zz, y_ in ((-.95, .7, 0), (-1.02, -.5, 1), (-.16, -1.75, 0), (.16, -1.8, 1), (1.05, -.45, 0), (.9, .7, 1))] for p, w in zip(Q, (.7, 1.05, 1.18, 1.05, .78, .34))])
    for t, w in ((.32, 1.14), (.62, 1.12)): p = low + (top - low) * t + V(0, 0, -math.sin(t * PI) * 1.5 * k); b.loft([[p + V(x * w * k * 1.05, d * k, zz * w * k * 1.05) for x, zz in ((-.95, .9), (-1.02, -.5), (-.16, -1.78), (.16, -1.82), (1.05, -.45), (.9, .9))] for d in (-.16, .16)], capends=False)
    m = fit("CoilKeel", EEL, "bone", 40)  # Lotan: her back under the ship, and its crest up the stem and the stern
    low = bez([(0, s.keel(a) - .35 * k, s.L * a) for a in (-.9, -.5, 0, .5, .9)], 16); m.tube(low, [(.62 + .12 * (i % 2)) * k for i in range(16)], 7, up=(1, 0, 0))
    for a, dir in ((-.52, 1), (.02, -1), (.54, 1)):  # and three coils of it that hold the hull
        for sd in (1, -1):
            P = [side(a + dir * sd * .13 * (u - .5), u, sd, .26 * k)[0] for u in np.linspace(.10, .97, 13)]; P += [P[-1] + V(-sd * .7 * k, .55 * k, 0), P[-1] + V(-sd * 1.7 * k, .35 * k, 0)]; R = [1.05, 1.05, 1.04, 1.02, 1.0, .97, .94, .90, .86, .80, .74, .68, .60, .46, .14]
            m.tube(P, [r * k * (1 + .10 * (i % 2)) for i, r in enumerate(R)], 7, up=(0, 0, 1))
            for i in range(3, 13): d = V(sd, .30, 0); l = (1.7 - .06 * i) * k; m.tube([P[i] + d * .4 * k, P[i] + d * (.4 * k + l * .5) + V(0, .1 * l, 0), P[i] + d * (.4 * k + l) + V(0, .55 * l, 0)], [.30 * k, .17 * k, .01], 4, up=(0, 0, 1))
    m = fit("WhirlKeel", (.62, .44, .42), "bone", 40)  # Labbu: two grooved fins that stand out of the water at her quarters
    for sd in (1, -1):
        for a, big in ((.26, .8), (.62, 1.1)):
            p, T = side(a, .62, sd, -.1 * k); l = 3.6 * k * big; rows = [[p + T @ V(.1 * k + l * (t * .92), l * (.25 * t + .75 * t * t - (j / 8 - .5) * .95 * (1 - t) ** .7), l * ((j / 8 - .5) * 1.25 * (1 - t) ** .7 + .85 * t * t)) + T @ V(0, .09 * k * math.cos(j * 2.4 - t * 5), 0) for j in range(9)] for t in np.linspace(0, 1, 8)]
            for f in (1, -1): n0 = len(m.f); m.quadgrid([[q + T @ V(0, f * .11 * k * (1 - i / 7), 0) for q in r] for i, r in enumerate(rows)], lambda i, j: (j * .25, i * .3)); m.facing(n0, lambda q, f=f, T=T: T @ V(-.5 * f, f, 0))
            for j in (0, 8): m.tube([r[j] for r in rows], [.20 * k * (1 - i / 7.5) for i in range(8)], 4, up=(0, 1, 0))
    m = fit("ShellRudder", (.86, .70, .58), "bone", 35)  # Nuru: a fan of shell behind the stern, taller than her rail
    p0 = V(0, *s.hp(1, .18)[1:]) + V(0, 0, .5 * k); G = []
    for j, t in enumerate(np.linspace(-.28, 1.32, 11)):
        l = (3.1 + 2.5 * math.sin(max(0, t) * 1.9)) * k; e = V(0, math.sin(t), math.cos(t)); G.append([p0 + e * l * f + V((.22 if j % 2 else -.22) * k * f, 0, 0) for f in (0, .35, .7, .93, 1.0)]); m.tube([G[-1][0], G[-1][2], G[-1][4] + e * .25 * k], [.16 * k, .13 * k, .05 * k], 5, up=(1, 0, 0))
    for f in (1, -1): n0 = len(m.f); m.quadgrid([[q + V(f * .09 * k, 0, 0) for q in r] for r in G], lambda i, j: (j * .3, i * .25)); m.facing(n0, lambda q, f=f: (f, 0, 0))
    if id == "deepmaw":  # a tail is in the way: a smaller fan on either side of it
        v, f, uv, n = [(p - p0) * .8 + p0 for p in m.v], list(m.f), list(m.uv), len(m.v); m.v = [p + V(.52 * s.B, 1.2 * k, -.8 * k) for p in v] + [p + V(-.52 * s.B, 1.2 * k, -.8 * k) for p in v]; m.f = f + [[i + n for i in q] for q in f]; m.uv = uv + uv
    # ---- gear from a yard
    m, b = fit("BoardingBridge", (1.3, 1.12, .9), "wood_deck", 20), fit("BoardingBridgeDark", (.9, .87, .87))  # two gangways that stand like drawbridges and drop on a neighbour's rail
    for sd in (1, -1):
        a = -.40; foot = V(sd * (s.hp(a, 1)[0] + .1 * k), s.rail(a) + .15 * k, s.L * a); l, w = 7.6 * k, 1.15 * k; d = V(sd * .30, .954, 0); u_ = V(d[1], -d[0], 0)
        for j in range(4): m.box(foot + d * l / 2 + V(0, 0, (j - 1.5) * w * .52), (.16 * k, l, w * .47), np.array([u_, d, (0, 0, 1)]).T)
        for t in (.06, .30, .55, .80, .97): b.box(foot + d * l * t, (.3 * k, .22 * k, w * 2.3), np.array([u_, d, (0, 0, 1)]).T)
        for zz in (-.7, 0, .7): tip = foot + d * l * .95 + V(0, 0, zz * w); b.tube([tip, tip + u_ * sd * .55 * k, tip + u_ * sd * 1.5 * k], [.17 * k, .13 * k, .01], 4, up=(0, 0, 1))
        for zz in (-1.15, 1.15): b.tube([foot + d * l * .78 + V(0, 0, zz * w), V(sd * (s.hp(a, 1)[0] - 2.4 * k), s.rail(a) + .1, s.L * a + zz * w)], .05 * k, 3, up=(0, 0, 1)); m.tube([foot + V(-sd * .2 * k, -.9 * k, zz * w), foot + V(-sd * .2 * k, 1.5 * k, zz * w)], .2 * k, 4, up=(0, 0, 1), twist=PI / 4)
    m, b = fit("WaveBoard", (.9, .74, .58), "wood_deck", 20), fit("WaveBoardDark", (.9, .87, .87))  # a plough on the foredeck: what comes over the bow is thrown off both sides
    za = -.70 * s.L; hi = 1.9 * k; n0, n1 = len(m.v), len(b.v)
    for sd in (1, -1):
        x = s.inside(za + .22 * s.L, s.rail(-.48)) * .93; A, B_ = V(0, s.rail(-.70) - .5 * k, za), V(sd * x, s.rail(-.48) - .5 * k, za + .22 * s.L)
        for j in range(4): y0, y1 = [hi * 1.25 * (j + e) / 4 for e in (.02, .98)]; lean = lambda y: V(0, y, -.35 * y); m.loft([[A + lean(y0), A + lean(y1), A + lean(y1) + V(0, 0, .2 * k), A + lean(y0) + V(0, 0, .2 * k)], [B_ + lean(y0), B_ + lean(y1), B_ + lean(y1) + V(0, 0, .2 * k), B_ + lean(y0) + V(0, 0, .2 * k)]])
        for t in (.12, .5, .9): p = A + (B_ - A) * t; b.tube([p + V(0, hi * 1.15, -.35 * hi + .1 * k), p + V(0, 0, 1.5 * k)], .13 * k, 4, up=(1, 0, 0), twist=PI / 4); b.tube([p + V(0, 0, -.1 * k), p + V(0, hi * 1.3, -.46 * hi - .08 * k)], .10 * k, 4, up=(1, 0, 0), twist=PI / 4)
    b.tube([V(0, s.rail(-.7) - .6 * k, za - .15 * k), V(0, s.rail(-.7) - .5 * k + hi * 1.45, za - .52 * hi - .12 * k)], .2 * k, 4, up=(1, 0, 0), twist=PI / 4)
    if id == "ironside": [q.__setitem__(slice(a, None), [p + V(0, 2.2 * k, -.06 * s.L) for p in q[a:]]) for q, a in ((m.v, n0), (b.v, n1))]  # over her roof
    m, b, g = fit("OilKettle", (.92, .60, .40), "copper", 40), fit("OilKettleDark", (.9, .87, .87)), fit("OilKettleGlow", (1.0, .16, .07), "glow", 20)  # whale oil on the boil
    r = min(1.15 * k, s.B * .30); c = spot(id, r * 1.15, 3.6 * r, -.55, .45, .45) + V(0, .1, 0); q = lambda y, w, num=14: ring(c + V(0, y * r, 0), w * r, num)
    m.loft([q(.55, .30), q(.62, .72), q(.95, 1.0), q(1.45, 1.05), q(1.8, .88), q(1.86, 1.0), q(1.98, 1.0), q(1.98, .82), q(1.80, .80)]); g.loft([q(1.76, .80), q(1.78, .1)]); g.loft([q(.10, .55, 8), q(.34, .40, 8), q(.46, .1, 8)])
    b.loft([q(0, 1.05), q(.12, 1.05), q(.12, .6)]); [b.tube([c + V(math.cos(t), 0, math.sin(t)) * r * 1.08, c + V(math.cos(t), 0, math.sin(t)) * r * 1.0 + V(0, 1.5 * r, 0)], .09 * r, 4, up=(0, 0, 1) if abs(math.sin(t)) < .7 else (1, 0, 0)) for t in np.arange(4) * PI / 2 + PI / 4]
    b.loft([q(1.2, 1.09), q(1.32, 1.11)], capends=False); b.loft([q(2.75, 1.05), q(3.1, .5), q(3.5, .2), q(4.2, .18)]); [b.tube([c + V(x * r, .0, 0), c + V(x * r * .8, 2.8 * r, 0)], .09 * r, 4, up=(0, 0, 1)) for x in (-1.25, 1.25)]
    o.places["kettle"] = c + V(0, 1.9 * r, 0)
    m, b = fit("ThornRail", (1.0, .84, .66), "wood_hull", 25), fit("ThornRailDark", (.95, .92, .92))  # stakes along her side, shod with iron: nobody climbs here
    for j, a in enumerate(np.linspace(-.80, .84, max(8, int(s.L * .40)))):
        for sd in (1, -1):
            p, T = side(a, .93, sd, -.05 * k); l = (2.9 + .7 * (j % 2)) * k; d = T @ V(.86, .30 + .22 * (j % 2), -.12); d /= np.linalg.norm(d); m.tube([p, p + d * l * .74], [.25 * k, .20 * k], 5, up=(0, 0, 1)); b.tube([p + d * l * .66, p + d * l * .78, p + d * l], [.28 * k, .24 * k, .01], 5, up=(0, 0, 1))
    for sd in (1, -1): m.tube([side(a, .93, sd, .10 * k)[0] for a in np.linspace(-.84, .88, 16)], .16 * k, 4, up=(0, 1, 0), twist=PI / 4)
    m, b = fit("WetHides", (.46, .36, .28), "canvas", 50), fit("WetHidesDark", (.7, .6, .5), "rope", 50); m.flat = True  # raw hides over the rail, kept wet: fire finds nothing to hold on to
    n = 9 if s.L > 20 else 6
    for j in range(n):
        a0, a1 = -.80 + 1.66 * (j + .05) / n, -.80 + 1.66 * (j + .95) / n; cut = rnd.random(6) * .10
        for sd in (1, -1):
            g_ = [[side(a, 1 - (1 - max(.52, .58 + cut[c_] - .05 * math.sin(c_ / 5 * PI))) * r_, sd, (.34 + .16 * math.sin(r_ * 2.6) + .08 * math.sin(c_ * 2.2 + j)) * k)[0] + V(0, (.14 - .10 * math.sin(c_ / 5 * PI)) * k * (1 - r_), 0) for c_, a in enumerate(np.linspace(a0, a1, 6))] for r_ in (0, .2, .45, .7, 1)]
            for f in (1, -1): n0 = len(m.f); m.quadgrid([[q_ - V(sd * .04 * k * (f < 0), 0, 0) for q_ in r_] for r_ in g_], lambda i, c_: (c_ * .2, i * .22)); m.facing(n0, lambda q_, f=f, sd=sd: (sd * f, 0, 0))
            for c_ in (0, 2, 3, 5): b.tube([g_[0][c_] + V(0, -.1 * k, 0), g_[0][c_] + V(-sd * .7 * k, .05 * k, 0)], .05 * k, 4, up=(0, 1, 0))
    if getattr(s, "twin", 0):  # two hulls: on both, what stands on a deck only on one
        for m in o.meshes.values():
            if "Kettle" in m.name: continue
            v, f, uv, n = list(m.v), list(m.f), list(m.uv), len(m.v); m.v = [p + V(s.twin, 0, 0) for p in v] + [p - V(s.twin, 0, 0) for p in v]; m.f = f + [[i + n for i in q] for q in f]; m.uv = uv + uv
    return o.grow(fleet.FLEET[id][6])


if __name__ == "__main__":
    import json
    import finish
    out = sys.argv[1]; tex = finish.pictures(out)
    for id in sys.argv[2].split(","):
        o = parts(id); o.name = id + "-parts"; print(id, finish.write(o, out, tex), {n: [round(float(q), 2) for q in p] for n, p in o.places.items()})
