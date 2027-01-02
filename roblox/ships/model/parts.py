"""Purpose: the ship parts one sees from another ship: the prizes cut from leviathans, and the gear a yard bolts on. Each changes her outline, not only her numbers.
Dependencies: game.py, yard.py, meshkit.py, finish.py (bpy).
Public: python3 parts.py <out folder> <ship,ship...> -> <ship>-parts.glb; parts(id) -> Ship with meshes Fit_<part id>, Fit_<part id>Dark, Fit_<part id>Glow as in game.fits. Worked from the hull lines, so every ship gets all of them.
"""
import math
import os
import re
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


def dab(m, n0, hue):
    """Colours for the corners added since n0: hue(number, point) -> one tone or three."""
    d = m.__dict__.setdefault("dab", []); d += [(1, 1, 1)] * (n0 - len(d))
    for i in range(n0, len(m.v)): h = hue(i - n0, m.v[i]); d.append((h, h, h) if np.isscalar(h) else tuple(h))


def water(id):
    """Where the sea stands on her, in ship lines (ShipConfig: sit, draft)."""
    name = dict(skiff="Skiff", coaster="Coaster", bellboat="BellTender", cutter="StormCutter", lifter="Lifter", cog="Cog", longship="Longship", whiteoak="WhiteOak", ironside="Ironside", jaeger="Jaeger", bulwark="Bulwark", deepmaw="Deepmaw")[id]
    cfg = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ShipConfig.lua")).read(); h = cfg[cfg.index("\n\t%s = {" % name):].split("\n\t}")[0]
    return float(re.search(r"\bsit = (-?[\d.]+)", h).group(1)) * float(re.search(r"\bdraft = ([\d.]+)", h).group(1)) / fleet.FLEET[id][6]


SHELLS = ((.36, .026, .022, (1.25, 1.18, 1.04)), (.22, .008, .052, (.86, .94, .88)), (.48, .016, .016, (1.10, .92, .74)), (.30, .030, .036, (1.0, 1.06, 1.10)))  # dome, ribs, growth steps, colour: scallop, oyster, cockle, old grey fan


def shell(m, p, T, w, h, kind, rnd, bite=0.0):
    """One sea shell lying on a hull, its hinge forward, its lip aft and lifted over the next. Returns a point of its back: (along 0..1, across -1..1) -> place."""
    dome, rib, step, hue = SHELLS[kind]; C, R = (13, 7); tone = .78 + .3 * rnd.random(); lip = 1 - .10 * rnd.random(C) - np.where(rnd.random(C) < .22, .16 * rnd.random(C), 0); at = rnd.integers(3, C - 3)
    if bite: lip[at - 1:at + 2] -= np.array((.6, 1, .5)) * bite
    def on(r, j):
        t = (j / (C - 1) * 2 - 1); a = t * 1.30; q = r * lip[int(round(j))]
        up = w * (dome * math.sin(min(1, q * 1.05) * 2.5) * (1 - .45 * t * t) + rib * (1 if round(j) % 2 else -1) * q - step * ((q * 4.5) % 1) + .14 * q)
        return p + T @ V(max(.02, up), h * .56 * q ** .8 * math.sin(a) / math.sin(1.30), w * (-.5 + q * (.25 + .78 * math.cos(a * .9))))
    rows = [[on(r, j) for j in range(C)] for r in np.linspace(.04, 1, R)]; rows.append([q - T @ V(.10 * w, 0, .05 * w) for q in rows[-1]]); n0, v0 = len(m.f), len(m.v)
    m.quadgrid(rows, lambda i, j: (j * .05, i * .07)); m.facing(n0, lambda q: T @ V(1, 0, 0))
    def tint(i, q): r, j = divmod(i, C); t = tone * (.55 + .5 * r / R) * (.80 if r % 2 else 1.06) * (1.0 if j % 2 else .74) * (1.25 if r == R - 1 else .5 if r == R else 1); return [t * c for c in hue]
    dab(m, v0, tint); return on


def parts(id):
    s, o = lines(id), Ship(id); o.L, k, rnd = s.L, s.B / 5.2, np.random.default_rng(7)
    fit = lambda n, tint, tex="iron", smooth=30: o.m("Fit_" + n, tex, smooth, tint)
    stem = lambda u, d=0.0: V(0, *s.hp(-1, u)[1:]) + V(0, 0, -d)
    side = lambda a, u, sd, out=0.0: s.at(a, u, sd, out)
    # ---- cut from leviathans
    sea = water(id); level = lambda a, y: float(np.clip((y - s.keel(a)) / (s.rail(a) - s.keel(a)), 0, 1)); flag = lambda T: np.array([T[:, 0], T[:, 1], T[:, 2] * np.sign(T[2, 2])]).T  # the last axis always runs aft
    hooks = [(a, 1.5 * q / s.L) for a, q, sd in getattr(s, "catted", [])]; free = lambda a0, a1: all(a1 < a - w or a0 > a + w for a, w in hooks)
    m, b, e = fit("ShoreShellPlating", (1, 1, 1), "oldbone", 38), fit("ShoreShellPlatingDark", (.62, .58, .58)), fit("ShoreShellPlatingEdge", (.92, .90, .82), "oldbone", 30)  # Kishar: shells as broad as a door, tiled from bow to stern, clamped and roped on
    n = 9 if s.L > 20 else 6; step = 1.86 / n
    wl = level(0, sea)
    for row, (u, out) in enumerate(((wl + .30 * (1 - wl), .02), (wl + .70 * (1 - wl), .20))):
        for sd in (1, -1):
            holes = []
            for j in range(n + 1):
                a = .92 - step * (j + .5 * row); big = .86 + .30 * rnd.random(); kind = int(rnd.integers(4)); w, h = step * s.L * 1.42 * (.92 + .16 * rnd.random()), (s.rail(a) - s.keel(a)) * min(max(.36, .54 * (1 - wl)) * big, (1.03 - u) / .56)
                if a < -.95 or (row and not free(a - step * .12, a + step * .12)): continue
                p, T = side(a, u + .03 * (rnd.random() - .5), sd, out * k); T = flag(T) @ rotx(.16 * (rnd.random() - .5)) @ roty(-.09); on = shell(m, p, T, w, h, kind, rnd, .30 * (rnd.random() < .3)); holes.append(on(.30, 6) + T @ V(.05 * k, 0, 0))
                q = [on(.34, 1), on(.32, 4), on(.32, 8), on(.34, 11)]; b.tube([q[0] - T @ V(.3 * k, 0, 0)] + [x + T @ V(.06 * k, 0, 0) for x in q] + [q[3] - T @ V(.3 * k, 0, 0)], .15 * k, 4, 1.7, up=tuple(T @ V(1, 0, 0)), twist=PI / 4)
                for x in q[1:3]: b.box(x + T @ V(.14 * k, 0, 0), (.24 * k,) * 3, T)
                if rnd.random() < .5:
                    c = (.5 + .3 * rnd.random(), 2 + 7 * rnd.random())
                    for _ in range(6): x = on(min(.93, c[0] + .22 * (rnd.random() - .5)), c[1] + 2.5 * rnd.random()); r = (.15 + .15 * rnd.random()) * k; e.loft([[x + T @ V(y * r, f * r * math.cos(t), f * r * math.sin(t)) for t in np.arange(5) * 1.2566] for y, f in ((-.4, 1.1), (1.0, .55), (.55, .30))])
            for x, y in zip(holes, holes[1:]): e.tube([x, (x + y) / 2 - V(0, .35 * k, 0) + V(sd * .25 * k, 0, 0), y], .07 * k, 4, up=(0, 1, 0))
    m, b = fit("DrownedBell", (.56, .78, .68), "copper", 40), fit("DrownedBellDark", (.50, .42, .36), "wood_hull")  # a city's bell in a yoke over her bow
    z = -s.L * .74; foot = s.rail(-.74); x = s.inside(z, foot - .2); K = 2.1 * k; c = V(0, foot + 2.35 * K, z)
    m.loft([ring(c + V(0, y * .62 * K, 0), r * .62 * K, 14) for y, r in ((.1, .05), (.05, .55), (-.35, .80), (-1.1, .92), (-1.7, 1.16), (-2.0, 1.42), (-2.15, 1.48), (-2.05, 1.25))])
    for y, r in ((-.5, .86), (-1.55, 1.12)): m.loft([ring(c + V(0, (y + d) * .62 * K, 0), (r + .07) * .62 * K, 14) for d in (-.07, .07)], capends=False)
    m.tube([c + V(0, -.5 * K, 0), c + V(0, -1.5 * K, 0)], [.07 * K, .15 * K], 6, up=(1, 0, 0))
    for sd in (1, -1): b.tube([V(sd * x, foot - .5, z), V(sd * x * .92, foot + 1.5 * K, z), V(sd * x * .55, foot + 2.55 * K, z)], [.20 * K, .18 * K, .15 * K], 4, up=(0, 0, 1), twist=PI / 4); [b.tube([V(sd * x * .94, foot + 1.3 * K, z), V(sd * s.inside(z + e, foot) * .96, foot - .2, z + e)], .11 * K, 4, up=(1, 0, 0), twist=PI / 4) for e in (-1.3 * K, 1.3 * K)]
    b.tube([V(-x * .7, foot + 2.55 * K, z), V(x * .7, foot + 2.55 * K, z)], .2 * K, 4, up=(0, 1, 0), twist=PI / 4)
    m, b = fit("SilentTusk", (1, .97, .97), "oldbone", 40), fit("SilentTuskDark", (.66, .62, .62))  # Shaqum: one of its own sickles, black, a row of teeth along the inside, torn out with the root
    P = bez([stem(.74, -.6 * k), stem(.52, 1.3 * k), stem(.33, 4.6 * k), stem(.36, 8.2 * k), stem(.66, 10.9 * k), stem(1.0, 11.9 * k) + V(0, .9 * k, 0)], 22); num = len(P); F = np.linspace(0, 1, num); R = [1.18 * k * (1 - f ** 2.2) ** .8 + .02 for f in F]; I = []; n0 = len(m.v); G = []
    for i, p in enumerate(P):
        t = P[min(i + 1, num - 1)] - P[max(i - 1, 0)]; t /= np.linalg.norm(t); up = np.cross(t, V(1, 0, 0)); up *= np.sign(up[1]) or 1; I.append(up); r = R[i] * (1 + .03 * math.sin(i * 2.1))
        G.append([p + V(x * r, 0, 0) + up * y * r for x, y in ((0, -1.05), (.62, -.84), (.84, -.25), (.58, .42), (.16, .98), (-.16, .98), (-.58, .42), (-.84, -.25), (-.62, -.84))])
    m.loft(G); dab(m, n0, lambda i, q: [c * (1 + .9 * max(0, F[min(i // 9, num - 1)] - .80) / .2) * (1.35 if i % 9 in (4, 5) else .8 if i % 9 in (0, 1, 8) else 1) for c in (.235, .20, .20)])
    at = lambda f: (lambda i, g: (P[i] * (1 - g) + P[i + 1] * g, I[i], R[i] * (1 - g) + R[i + 1] * g, (P[i + 1] - P[i]) / np.linalg.norm(P[i + 1] - P[i])))(min(num - 2, int(f * (num - 1))), f * (num - 1) - min(num - 2, int(f * (num - 1))))
    for j, f in enumerate(np.linspace(.34, .93, 13)):  # long and short by turns, hooked towards the point
        p, up, r, t = at(f); l = (1.75 if j % 3 == 0 else 1.05 if j % 3 == 1 else 1.35) * k * (1.15 - .55 * f); p = p + up * r * .8; n0 = len(m.v)
        m.tube([p, p + up * l * .5 - t * l * .10, p + up * l * .85 + t * l * .12, p + up * l + t * l * .38], [.34 * l, .24 * l, .12 * l, .01], 5, .7, up=(1, 0, 0)); dab(m, n0, lambda i, q: [c * (.30 + .24 * min(3, i // 5)) for c in (1, .95, .88)])
    for j in range(9):  # the torn root, in rags round the socket's mouth
        a = j * PI * 2 / 9; p, up, r, t = at(.20); q = V(math.cos(a), 0, 0) * r * .9 + up * math.sin(a) * r * 1.05; l = (.9 + .9 * rnd.random()) * k; n0 = len(m.v); m.tube([p + q - t * .5 * k, p + q * 1.12 + t * l * .5, p + q * 1.02 + t * l], [.34 * k, .24 * k, .02], 4, .55, up=tuple(q)); dab(m, n0, lambda i, q: (.34, .27, .25))
    for f, w, r_ in ((.055, .55, 1.50), (.115, .42, 1.36), (.185, .30, 1.34)):  # a heavy socket: three forged hoops, eight-sided, and the sleeve between them
        p, up, r, t = at(f); b.loft([[p + t * d * k + (V(math.cos(a), 0, 0) + up * math.sin(a)) * r * r_ * g for a in np.arange(8) * PI / 4 + PI / 8] for d, g in ((-w, .96), (-w * .8, 1.06), (w * .8, 1.06), (w, .96))]); [b.box(p + (V(math.cos(a), 0, 0) + up * math.sin(a)) * r * r_ * 1.05, (.30 * k,) * 3) for a in np.arange(4) * PI / 2 + PI / 4]
    p0, up, r, _ = at(.02); p1, up1, r1, _ = at(.20); b.loft([[p + (V(math.cos(a), 0, 0) + q * math.sin(a)) * w * 1.24 for a in np.arange(8) * PI / 4 + PI / 8] for p, q, w in ((p0, up, r), (p1, up1, r1))])
    for sd in (1, -1):
        for u, a1 in ((.56, -.66), (.80, -.58)):  # straps running back along the bow, bolted through the ribs
            p, _, r, _ = at(.10); Q = [p + V(sd * r * 1.3, (u - .66) * 2.2 * k, 0)] + [side(a, u, sd, .14 * k)[0] for a in np.linspace(-.955, a1, 7)]; b.tube(Q, [.30 * k] * 7 + [.18 * k], 4, .5, up=(0, 1, 0), twist=PI / 4)
            for q in Q[2:]: b.box(q + V(sd * .16 * k, 0, 0), (.26 * k,) * 3)
    m, b = fit("StandingTooth", STONE, "bone", 25), fit("StandingToothDark", (.8, .78, .78))  # Labbu: a stone with an edge, bolted where the stem was
    top, low = (stem(.60, 1.3 * k) if id == 'jaeger' else stem(1.0, .1 * k) + V(0, 2.9 * k, -.4 * k)), stem(.10, .2 * k); Q = [low + (top - low) * t + V(0, 0, -math.sin(t * PI) * 1.5 * k) for t in (0, .2, .45, .7, .88, 1)]
    m.loft([[p + V(x * w * k, y_ * .1, zz * w * k) for x, zz, y_ in ((-.95, .7, 0), (-1.02, -.5, 1), (-.16, -1.75, 0), (.16, -1.8, 1), (1.05, -.45, 0), (.9, .7, 1))] for p, w in zip(Q, (.7, 1.05, 1.18, 1.05, .78, .34))])
    for t, w in ((.32, 1.14), (.62, 1.12)): p = low + (top - low) * t + V(0, 0, -math.sin(t * PI) * 1.5 * k); b.loft([[p + V(x * w * k * 1.05, d * k, zz * w * k * 1.05) for x, zz in ((-.95, .9), (-1.02, -.5), (-.16, -1.78), (.16, -1.82), (1.05, -.45), (.9, .9))] for d in (-.16, .16)], capends=False)
    m, b = fit("CoilKeel", (1, 1, 1), "oldbone", 40), fit("CoilKeelDark", (.62, .58, .58))  # Lotan: one length of its body wound round the hull: along her side, down under the keel, up on the other side
    turns = 4; num = 150; wet = level(0, sea); top = lambda a: level(a, sea) + (1 - level(a, sea)) * (.44 if id in ("longship", "skiff") else .58); P = []; U = []
    for i in range(num):
        g = i / (num - 1); ph = (g * turns + .12) * PI; c = math.cos(ph); a = -.80 + 1.60 * (g + .0 * math.sin(2 * ph)); u = .02 + (top(a) - .02) * abs(c) ** .50; p, T = side(a, u, 1 if c > 0 else -1, .72 * k); p[1] -= .35 * k * (1 - abs(c)) ** 2; P.append(p); U.append(T @ V(.75, .66, 0) if abs(c) > .2 else V(0, -1, 0))
    P = np.array(P); [P.__setitem__(slice(1, -1), (P[:-2] + 2 * P[1:-1] + P[2:]) / 4) for _ in range(2)]; R = [.98 * k * min(1, (i + 2) / 9) ** .6 * min(1, (num - i) / 56) ** .75 for i in range(num)]; n0, S = len(m.v), 12
    m.tube(P, [r * (1.05 if i % 2 else .96) for i, r in enumerate(R)], S, up=(.05, .08, 1))
    def skin(i, q): r_, c = divmod(i, S); back = np.dot(q - P[min(r_, num - 1)], U[min(r_, num - 1)]) / R[min(r_, num - 1)]; w = float(np.clip((back + .55) * 1.1, 0, 1)); t = (1.18 if (r_ // 2 + c) % 2 else .80) * (.74 if r_ % 2 == 0 else 1.06) * (.8 if q[1] < sea else 1); return [t * (x * (1 - w) + y * w) for x, y in zip((.74, .70, .56), (.25, .37, .33))]
    dab(m, n0, skin)
    for i in range(6, num - 8, 2):  # the plates of its back, one over the next, and torn spines of its crest
        t = P[i + 1] - P[i - 1]; t /= np.linalg.norm(t); d = U[i] - t * np.dot(U[i], t); d /= np.linalg.norm(d) + 1e-9; x = np.cross(t, d); r = R[i]; c = P[i] + d * r * .93; n0 = len(m.v)
        m.loft([[c + d * h * r + x * y * r * f + t * z * r * f for y, z in ((0, -.9), (.62, -.3), (.5, .5), (0, 1.15), (-.5, .5), (-.62, -.3))] for h, f in ((-.1, 1), (.16, .82), (.24, .3))]); dab(m, n0, lambda i, q: [c * (.8, 1.15, 1.35)[min(2, i // 6)] for c in (.20, .30, .28)])
        if i % 4 == 0: l = r * (.7 + .6 * rnd.random()); n0 = len(m.v); m.tube([c, c + d * l * .6 + t * l * .3, c + d * l + t * l * .95], [.26 * r, .15 * r, .01], 4, .6, up=tuple(x)); dab(m, n0, lambda i, q: [c * (.5 + .4 * (i // 4)) for c in (.62, .66, .56)])
    for g in range(turns + 1):  # an iron yoke over the crown of each wind
        i = round(((g - .12) / turns) * (num - 1))
        if not 4 < i < num - 9: continue
        t = P[i + 1] - P[i - 1]; t /= np.linalg.norm(t); d = U[i] - t * np.dot(U[i], t); d /= np.linalg.norm(d); x = np.cross(t, d); r = R[i] * 1.22; b.tube([P[i] + (x * math.cos(a) * 1.05 + d * (math.sin(a) * 1.18 - .1)) * r for a in np.linspace(-.25, PI + .25, 9)], .20 * k, 4, 1.8, up=tuple(t), twist=PI / 4)
        for q in (1, -1): b.box(P[i] + (x * q * 1.15 - d * .45) * r, (.55 * k,) * 3)
    m, b = fit("WhirlKeel", (1.0, .80, .74), "finskin", 40), fit("WhirlKeelDark", (.62, .58, .58))  # Labbu: torn fins on bony rays, rooted in her ribs where the water runs
    for sd in (1, -1):
        for a, big in ((-.06, .85), (.50, 1.15)):
            u = level(a, sea + .75 * k); p, T = side(a, u, sd, -.15 * k); T = flag(T); O, A = V(sd, 0, 0), V(0, 0, 1); l = 6.4 * k * big; rays = 8; C = rays * 2 - 1; torn = [1.0 if not j % 2 else .80 + .16 * rnd.random() for j in range(C)]; torn[3 + 4 * int(big > 1)] = .42; torn[11] *= .8
            def on(j, f, lift=0.0): t = j / (C - 1); f_ = f * torn[j]; root = p + A * (t - .5) * 3.4 * k * big; L_ = l * (.62 + .38 * math.sin(.5 + t * 2.3)); w_ = .15 + 1.05 * t; return root + (O * math.cos(w_) + A * math.sin(w_)) * L_ * f_ + V(0, .55 * k * big * math.sin(f_ * 2.3) - .62 * k * big * f_ * f_ + lift + (.10 * k if j % 2 else 0) * f_, 0)
            for f in (1, -1): n0, v0 = len(m.f), len(m.v); m.quadgrid([[on(j, r, f * .05 * k) for j in range(C)] for r in np.linspace(0, 1, 7)], lambda i, j: (i * .16, j * .07)); m.facing(n0, lambda q, f=f: (0, f, 0)); dab(m, v0, lambda i, q: [c * (.62 + .85 * (i // C) / 6) for c in (1, .97, .93)])
            for j in range(0, C, 2): n0 = len(m.v); Q = [on(j, r) for r in (0, .25, .5, .75, 1, 1.13 + .1 * rnd.random())]; m.tube(Q, [w * k * big for w in (.34, .24, .18, .13, .08, .01)], 5, up=(0, 1, 0)); dab(m, n0, lambda i, q: (.55 + .11 * (i // 5)))
            n0 = len(m.v); m.tube([p + A * z * k * big + O * x * k + V(0, y * k, 0) for z, x, y in ((-2.7, -.1, .1), (-1.7, .35, .15), (0, .6, .15), (1.7, .4, .1), (3.0, -.1, 0))], [w * k * big for w in (.15, .62, .82, .66, .12)], 7, up=(0, 1, 0)); dab(m, n0, lambda i, q: (.62, .58, .58))
            for z in (-1.5, 0, 1.5): c = p + A * z * k * big; b.tube([c + O * x * k * big + V(0, y * k * big, 0) for x, y in ((-.1, 1.45), (.45, 1.15), (1.15, .25), (1.0, -.35))], [.2 * k, .3 * k, .3 * k, .2 * k], 4, .45, up=(0, 0, 1), twist=PI / 4); b.box(c + O * .32 * k + V(0, 1.28 * k * big, 0), (.3 * k,) * 3)
    m = fit("ShellRudder", (.86, .70, .58), "bone", 35)  # Nuru: a fan of shell behind the stern, taller than her rail
    p0 = V(0, *s.hp(1, .18)[1:]) + V(0, 0, .5 * k); G = []
    for j, t in enumerate(np.linspace(-.28, 1.32, 11)):
        l = (3.1 + 2.5 * math.sin(max(0, t) * 1.9)) * k; e = V(0, math.sin(t), math.cos(t)); G.append([p0 + e * l * f + V((.22 if j % 2 else -.22) * k * f, 0, 0) for f in (0, .35, .7, .93, 1.0)]); m.tube([G[-1][0], G[-1][2], G[-1][4] + e * .25 * k], [.16 * k, .13 * k, .05 * k], 5, up=(1, 0, 0))
    for f in (1, -1): n0 = len(m.f); m.quadgrid([[q + V(f * .09 * k, 0, 0) for q in r] for r in G], lambda i, j: (j * .3, i * .25)); m.facing(n0, lambda q, f=f: (f, 0, 0))
    if id == "deepmaw":  # a tail is in the way: a smaller fan on either side of it
        v, f, uv, n = [(p - p0) * .8 + p0 for p in m.v], list(m.f), list(m.uv), len(m.v); m.v = [p + V(.52 * s.B, 1.2 * k, -.8 * k) for p in v] + [p + V(-.52 * s.B, 1.2 * k, -.8 * k) for p in v]; m.f = f + [[i + n for i in q] for q in f]; m.uv = uv + uv; m.dab = (d_ := [*getattr(m, "dab", []), *[(1, 1, 1)] * (n - len(getattr(m, "dab", [])))]) + d_
    # ---- gear from a yard
    m, b = fit("BoardingBridge", (1.3, 1.12, .9), "wood_deck", 20), fit("BoardingBridgeDark", (.9, .87, .87))  # two gangways that stand like drawbridges and drop on a neighbour's rail
    stand, hang = [], [w for w in ready(id).meshes.values() if w.f and w.name.startswith(("Sail", "Rope", "Mast")) and not w.name.startswith("RopeNet")]
    for w in hang:  # what swings or hangs above her deck; the bridges stand where they are furthest from it
        for f in w.f: c_ = [w.v[i] for i in f]; stand += [c_[i] * (1 - t) + c_[(i + 1) % len(c_)] * t for i in range(len(c_)) for t in np.linspace(0, 1, 2 + int(np.linalg.norm(c_[i] - c_[(i + 1) % len(c_)]) / 1.2))[:-1]]
    solid = [q for w in ready(id).meshes.values() if w not in hang and not w.name.startswith(("Oar", "Rope", "Furled")) for q in [*w.v, *(np.mean([w.v[i] for i in f], 0) for f in w.f)]]; G_ = fleet.FLEET[id][6]
    stand = np.array(stand + [q for q in solid if q[1] / G_ > s.rail(float(np.clip(q[2] / G_ / s.L, -1, 1))) + 1.3 * k]) / G_; stand = stand[(stand[:, 1] > s.rail(0) - .5 * k) & (stand[:, 0] > getattr(s, "twin", 0))]; stand[:, 0] -= getattr(s, "twin", 0)
    def room(a):
        foot = V(s.hp(a, 1)[0] + .1 * k, s.rail(a) + .15 * k, s.L * a); return min([99] + [float(np.linalg.norm(stand - (foot + V(.30 + .0 * t, .954, 0) * 7.6 * k * t + V(0, 0, z * k)), axis=1).min()) for t in (.1, .3, .5, .7, .9, 1) for z in (-1.4, -.5, .5, 1.4)]) if len(stand) else 99
    seat = max((a for a in np.linspace(-.66, .62, 27) if free(a - 1.3 * k / s.L, a + 1.3 * k / s.L)), key=lambda a: min(room(a), 1.8 * k) - .6 * k * abs(a + .25)); print(id, "bridges at", round(float(seat), 2), "room", round(room(seat) * fleet.FLEET[id][6], 2), "studs")
    for sd in (1, -1):
        a = seat; foot = V(sd * (s.hp(a, 1)[0] + .1 * k), s.rail(a) + .15 * k, s.L * a); l, w = 7.6 * k, 1.15 * k; d = V(sd * .30, .954, 0); u_ = V(d[1], -d[0], 0)
        for j in range(4): m.box(foot + d * l / 2 + V(0, 0, (j - 1.5) * w * .52), (.16 * k, l, w * .47), np.array([u_, d, (0, 0, 1)]).T)
        for t in (.06, .30, .55, .80, .97): b.box(foot + d * l * t, (.3 * k, .22 * k, w * 2.3), np.array([u_, d, (0, 0, 1)]).T)
        for zz in (-.7, 0, .7): tip = foot + d * l * .95 + V(0, 0, zz * w); b.tube([tip, tip + u_ * sd * .55 * k, tip + u_ * sd * 1.5 * k], [.17 * k, .13 * k, .01], 4, up=(0, 0, 1))
        for zz in (-1.15, 1.15): b.tube([foot + d * l * .78 + V(0, 0, zz * w), V(sd * (s.hp(a, 1)[0] - 2.4 * k), s.rail(a) + .1, s.L * a + zz * w)], .05 * k, 3, up=(0, 0, 1)); m.tube([foot + V(-sd * .2 * k, -.9 * k, zz * w), foot + V(-sd * .2 * k, 1.5 * k, zz * w)], .2 * k, 4, up=(0, 0, 1), twist=PI / 4)
    m, b = fit("WaveBoard", (1, .95, .88), "wood_deck", 20), fit("WaveBoardDark", (.66, .62, .62))  # a breakwater in a V over the whole foredeck: what comes over the bow is thrown off both sides
    full = ready(id).meshes["Deck"]; D = np.array([np.mean([full.v[i] for i in f], 0) for f in full.f]) / fleet.FLEET[id][6]; za, zb = -.74 * s.L, -.46 * s.L; near = D[(D[:, 2] > za) & (D[:, 2] < zb) & (abs(D[:, 0] - getattr(s, "twin", 0)) < s.B * .7)]
    y0 = float(np.median(near[:, 1])) - .1 if len(near) and id != "ironside" else s.rail(-.6) - .6 * k; hi = max(3.0 * k, s.rail(-.60) - y0 + 1.5 * k)
    if id == "ironside": y0 += 1.9 * k; hi = 2.6 * k  # over her roof
    for sd in (1, -1):
        A, B_ = V(0, y0, za), V(sd * s.inside(zb, min(y0 + hi * .5, s.rail(-.46))) * .97, y0, zb); d = (B_ - A) / np.linalg.norm(B_ - A); nrm = np.cross(d, V(0, 1, 0)); nrm *= -np.sign(nrm[2]); lean = lambda y: V(0, y, 0) + nrm * .30 * y; rows = 6
        for j in range(rows):
            lo, up = [hi * (j + e) / rows for e in (.03, .97)]; cut = .02 * rnd.random(); E = A + (B_ - A) * (1 - cut); n0 = len(m.v); m.loft([[q + lean(lo), q + lean(up), q + lean(up) - nrm * .22 * k, q + lean(lo) - nrm * .22 * k] for q in [A + (E - A) * t for t in np.linspace(0, 1, 6)]])
            dab(m, n0, lambda i, q, j=j: [c * ((.42 + .09 * j) if i % 4 < 2 else .8) * (1.0 + .5 * (j >= rows - 2 and i % 4 < 2) * (.5 + .5 * math.sin(i * 1.7 + j))) for c in (.92, .98, 1.0)])  # wet and dark below, dried salt above
        b.tube([A + lean(hi * 1.02), B_ + lean(hi * 1.02)], .24 * k, 4, up=(0, 1, 0), twist=PI / 4)
        for t in (.10, .36, .62, .90): q = A + (B_ - A) * t; b.tube([q + lean(hi * .9) - nrm * .3 * k, q - nrm * hi * .75], .15 * k, 4, up=(1, 0, 0), twist=PI / 4); b.tube([q + lean(0) + nrm * .06 * k, q + lean(hi) + nrm * .06 * k], .15 * k, 4, 1.5, up=tuple(d), twist=PI / 4); [b.box(q + lean(hi * y) + nrm * .2 * k, (.24 * k,) * 3) for y in (.25, .75)]
    b.tube([V(0, y0 - .1 * k, za - .1 * k), V(0, y0 + hi * 1.18, za - .42 * hi)], [.34 * k, .26 * k], 4, up=(1, 0, 0), twist=PI / 4)
    m, b, g = fit("OilKettle", (.92, .60, .40), "copper", 40), fit("OilKettleDark", (.9, .87, .87)), fit("OilKettleGlow", (1.0, .16, .07), "glow", 20)  # whale oil on the boil
    r = min(1.15 * k, s.B * .30); c = spot(id, r * 1.15, 3.6 * r, -.55, .45, .45) + V(0, .1, 0); q = lambda y, w, num=14: ring(c + V(0, y * r, 0), w * r, num)
    m.loft([q(.55, .30), q(.62, .72), q(.95, 1.0), q(1.45, 1.05), q(1.8, .88), q(1.86, 1.0), q(1.98, 1.0), q(1.98, .82), q(1.80, .80)]); g.loft([q(1.76, .80), q(1.78, .1)]); g.loft([q(.10, .55, 8), q(.34, .40, 8), q(.46, .1, 8)])
    b.loft([q(0, 1.05), q(.12, 1.05), q(.12, .6)]); [b.tube([c + V(math.cos(t), 0, math.sin(t)) * r * 1.08, c + V(math.cos(t), 0, math.sin(t)) * r * 1.0 + V(0, 1.5 * r, 0)], .09 * r, 4, up=(0, 0, 1) if abs(math.sin(t)) < .7 else (1, 0, 0)) for t in np.arange(4) * PI / 2 + PI / 4]
    b.loft([q(1.2, 1.09), q(1.32, 1.11)], capends=False); b.loft([q(2.75, 1.05), q(3.1, .5), q(3.5, .2), q(4.2, .18)]); [b.tube([c + V(x * r, .0, 0), c + V(x * r * .8, 2.8 * r, 0)], .09 * r, 4, up=(0, 0, 1)) for x in (-1.25, 1.25)]
    o.places["kettle"] = c + V(0, 1.9 * r, 0)
    m, b = fit("ThornRail", (1, .96, .9), "oldbone", 30), fit("ThornRailDark", (.62, .58, .58))  # a hedge of black thorn bound under her rail, points out and down: nobody climbs here
    for sd in (1, -1):
        for o_ in (0, PI): Q = [side(a, .90, sd, (.30 + .24 * math.cos(a * 26 + o_)) * k)[0] + V(0, .26 * k * math.sin(a * 26 + o_), 0) for a in np.linspace(-.90, .93, 44)]; n0 = len(m.v); m.tube(Q, [(.25 + .05 * math.sin(i * 2.3)) * k for i in range(44)], 5, up=(0, 1, 0)); dab(m, n0, lambda i, q: [c * (.30 if (i // 5) % 3 else .22) for c in (1, .84, .72)])
        a = -.88
        while a < .91:
            for row in range(2):
                p, T = side(a + row * .012, .91 - .05 * row, sd, .25 * k); T = flag(T); l = (1.5 + 2.1 * rnd.random() ** 1.6 + .5 * (1 - row)) * k; d = T @ V(1, (-.15 if row == 0 else -.75) - .45 * rnd.random(), .7 * (rnd.random() - .5)); d /= np.linalg.norm(d); w = (.15 + .05 * l / k) * k; n0 = len(m.v)
                m.tube([p, p + d * l * .35 + V(0, .07 * l, 0), p + d * l * .66 + V(0, .05 * l, 0), p + d * l - V(0, .06 * l, 0)], [w, w * .70, w * .42, .01], 5, up=(0, 0, 1)); dab(m, n0, lambda i, q: [c * (.26, .32, .66, 1.3)[min(3, i // 5)] for c in (1, .93, .84)])
            a += (.8 + .9 * rnd.random()) * k / s.L
        for a in np.linspace(-.82, .86, 7): p, T = side(a, .90, sd, .3 * k); b.tube([p + T @ V(x * k, y * k, 0) for x, y in ((-.35, .75), (.35, .6), (.45, -.5), (-.3, -.7))], .17 * k, 4, 1.6, up=(0, 0, 1), twist=PI / 4)
    m, b = fit("WetHides", (.46, .36, .28), "canvas", 50), fit("WetHidesDark", (.7, .6, .5), "rope", 50); m.flat = True  # raw hides over the rail, kept wet: fire finds nothing to hold on to
    n = 9 if s.L > 20 else 6; runs = [(-.90, .86)]  # fore and aft of her anchor, never over it
    for a, w in hooks: runs = [q for x0, x1 in runs for q in ((x0, min(x1, a - w)), (max(x0, a + w), x1)) if q[1] - q[0] > .07]
    for j, (a0, a1) in enumerate([(x0 + (x1 - x0) * (i + .05) / c_, x0 + (x1 - x0) * (i + .95) / c_) for x0, x1 in runs for c_ in [max(1, round((x1 - x0) * n / 1.66))] for i in range(c_)]):
        cut = rnd.random(6) * .10
        for sd in (1, -1):
            g_ = [[side(a, 1 - (1 - max(.52, .58 + cut[c_] - .05 * math.sin(c_ / 5 * PI))) * r_, sd, (.34 + .16 * math.sin(r_ * 2.6) + .08 * math.sin(c_ * 2.2 + j)) * k)[0] + V(0, (.14 - .10 * math.sin(c_ / 5 * PI)) * k * (1 - r_), 0) for c_, a in enumerate(np.linspace(a0, a1, 6))] for r_ in (0, .2, .45, .7, 1)]
            for f in (1, -1): n0 = len(m.f); m.quadgrid([[q_ - V(sd * .04 * k * (f < 0), 0, 0) for q_ in r_] for r_ in g_], lambda i, c_: (c_ * .2, i * .22)); m.facing(n0, lambda q_, f=f, sd=sd: (sd * f, 0, 0))
            for c_ in (0, 2, 3, 5): b.tube([g_[0][c_] + V(0, -.1 * k, 0), g_[0][c_] + V(-sd * .7 * k, .05 * k, 0)], .05 * k, 4, up=(0, 1, 0))
    if getattr(s, "twin", 0):  # two hulls: on both, what stands on a deck only on one
        for m in o.meshes.values():
            if "Kettle" in m.name: continue
            v, f, uv, n = list(m.v), list(m.f), list(m.uv), len(m.v); m.v = [p + V(s.twin, 0, 0) for p in v] + [p - V(s.twin, 0, 0) for p in v]; m.f = f + [[i + n for i in q] for q in f]; m.uv = uv + uv; m.dab = (d_ := [*getattr(m, "dab", []), *[(1, 1, 1)] * (n - len(getattr(m, "dab", [])))]) + d_
    return o.grow(fleet.FLEET[id][6])


if __name__ == "__main__":
    import json
    import finish
    out = sys.argv[1]; tex = finish.pictures(out)
    for id in sys.argv[2].split(","):
        o = parts(id); o.name = id + "-parts"; print(id, finish.write(o, out, tex), {n: [round(float(q), 2) for q in p] for n, p in o.places.items()})
