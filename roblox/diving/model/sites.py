"""The eight dive sites. Every maker returns {part name: [Mesh]} in the site's own space (y = 0 is its floor) and stands where DiveSites.lua puts finds, air and eels."""
import math, os
import numpy as np
from figure import devotee
from finds import FINDS, amphora, cask
from sculpt import Clay
from kit import Mesh, _ico, box, fan, join, lathe, load, noise, outward, quads, ribbon, rng, rock, rot, scatter, tube, tuft

SHIPS = os.environ.get("SHIP_MODELS", "/mnt/project-files/ships/model")
WEED = [(.56, .62, .42), (.70, .66, .40), (.46, .56, .46), (.62, .48, .38)]
CORAL = [(.80, .46, .40), (.84, .68, .44), (.56, .50, .62), (.60, .66, .52), (.90, .82, .72)]


def ship(name, drop=()):
    s = load(f"{SHIPS}/{name}.glb"); return {k: v for k, v in s.items() if not any(k.startswith(d) for d in drop)}


def broken(m, z0, sign, seed):
    """One end of a ship, torn off near z0: every plank breaks in its own place."""
    tear = noise(np.c_[np.floor(m.P[:, 0] / 1.1) * 3.1, np.floor(m.P[:, 1] / 1.25) * 2.7 + seed, m.P[:, 2] * 0], 2.2, 1) * 6.5 + noise(m.P + seed, 1.2, 1) * 1.1
    return m.clip((m.P[:, 2] - z0 - tear) * sign)


def holes(m, spots):
    v = np.full(len(m.P), 9.0)
    for (x, y, z), r in spots:
        d = np.linalg.norm((m.P - [x, y, z]) * [.55, 1, 1], axis=1) - r * (1 + .4 * noise(np.floor(m.P / .9) * 1.7, 1.5, 1)); v = np.minimum(v, d)
    return m.clip(v)


def grow(parts, n, seed, kinds=("barnacle", "weed", "coral"), low=-99, size=1.0, up=.25):
    """Life on what is already there: picks faces, sets a cluster on each."""
    solid = [m for m in parts if m.mat in ("wood_hull", "wood_deck", "bone", "stone", "iron", "clay")]; P = np.concatenate([m.P for m in solid]).reshape(-1, 3, 3); N = np.concatenate([m.N for m in solid])[::3]
    A = np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1); g = np.random.default_rng(seed); w = A * (P[:, :, 1].mean(1) > low) * np.where(N[:, 1] > up, 1, .25); out = []
    for i in g.choice(len(P), n, p=w / w.sum()):
        b = g.dirichlet([1, 1, 1]); p = b @ P[i]; nrm = N[i] * (1 if N[i][1] > -.1 else -1); k = kinds[g.integers(len(kinds))]; s = size * g.uniform(.6, 1.5)
        if k == "weed":
            out.append(tuft(5, 2.6 * s, .5, .34, WEED[g.integers(4)], g.normal(0, .15, 2), int(g.integers(1e6)), 3).move(p))
        elif k == "coral" and nrm[1] > 0:
            c = CORAL[g.integers(5)]
            out.append(fan(2.6 * s, c, int(g.integers(1e6)), 3, "coral", g.uniform(.4, .8)).move(p, rot(g.uniform(0, 360))) if g.random() < .5 else rock((.9 * s, .7 * s, .8 * s), 1, .3, "coral", c, int(g.integers(99))).move(p))
        else:
            for _ in range(4):
                q = p + g.normal(0, .55, 3) * s; q -= nrm * ((q - p) @ nrm); out.append(rock(.2 * s + .16, 0, .2, "shell", (.95, .92, .86)).move(q))
    return out


def mounds(n, r, seed, near=(), h=(.8, 2.4), mat="silt", keep=0):
    """Drifts of sand whose rim runs out below the floor, so that nobody sees where one begins."""
    g = np.random.default_rng(seed); out = []; t, a = np.meshgrid(np.linspace(0, 1, 7), np.linspace(0, 2 * math.pi, 21), indexing="ij")
    for i in range(n):
        x, z = near[i % len(near)] if len(near) else (0, 0); b = g.uniform(0, 6.283); d = keep + g.uniform(0, r); s = g.uniform(9, 17); k = g.uniform(.5, .85); H = g.uniform(*h) * .95; q = g.uniform(0, 50)
        rim = 1 + .28 * noise(np.stack([np.cos(a) + q, np.sin(a), a * 0], 2).reshape(-1, 3), .9, 2).reshape(a.shape); y = H * (1 - t ** 2) ** 2 * (1 + .35 * noise(np.stack([t * np.cos(a) * 2 + q, t * np.sin(a) * 2, a * 0], 2).reshape(-1, 3), 1.0, 2).reshape(a.shape)) - .55 * t ** 3
        P = np.stack([np.cos(a) * t * s * rim, y, np.sin(a) * t * s * k * rim], 2); m = outward(quads(P, 6, 20, None, mat), True).move((x + math.cos(b) * d, 0, z + math.sin(b) * d), rot(g.uniform(0, 360))); m.U = m.P[:, ::2] / 22
        out.append(m)
    return out


def rocks(spots, seed, mat="stone", C=(.8, .82, .78)):
    g = np.random.default_rng(seed); return [rock((s * g.uniform(.8, 1.2), s * g.uniform(.6, 1), s * g.uniform(.8, 1.2)), 2, .42, mat, C, int(g.integers(99)), .5).move((x, s * .25, z), rot(g.uniform(0, 360))) for x, z, s in spots]


def garden(n, area, seed, h=3.2, clear=()):
    P, g = scatter(n, area, seed); out = []
    for x, z in P:
        if any((x - a) ** 2 + (z - b) ** 2 < r * r for a, b, r in clear): continue
        k = .6 + .8 * g.random(); out.append(tuft(8, h * k, .9, .34, WEED[g.integers(4)], g.normal(0, .12, 2), int(g.integers(1e6)), 3).move((x, -.1, z)))
    return out


def kelp(spots, seed, h=34):
    """Long straps that stand to the light; the drawing code sways them."""
    g = np.random.default_rng(seed); out = []
    for x, z in spots:
        for _ in range(3):
            H = h * g.uniform(.6, 1.1); n = 9; k = np.linspace(0, 1, n); a = g.uniform(0, 6.28); w = g.uniform(1, 3)
            p = np.c_[x + g.normal(0, .7) + math.cos(a) * w * k ** 1.5 + np.sin(k * 7 + a) * .8 * k, H * k, z + g.normal(0, .7) + math.sin(a) * w * k ** 1.5 + np.cos(k * 6 + a) * .8 * k]
            c = np.array(WEED[g.integers(2)]); s = tube(p, .13, .07, 3, "weed", c * .8, cap=False); s.C *= (.4 + .7 * np.clip(s.P[:, 1:2] / H, 0, 1)); out.append(s)
            for i in range(1, n):
                for sd in (1, -1):
                    b = a + sd * g.uniform(.6, 2.0) + i; L = 2.4 + 2.6 * math.sin(k[i] * 3.0); q = p[i]; e = np.linspace(0, 1, 5)
                    l = ribbon(q + np.c_[math.cos(b) * L * e, 1.1 * np.sin(e * 2.9) - .5 * e, math.sin(b) * L * e], 1.0, "weed", None, .08, (.3 * math.cos(b + 1.5), 1, .3 * math.sin(b + 1.5))); l.C = c * g.uniform(.8, 1.25) * (.45 + .7 * k[i]) * np.ones((len(l.P), 1)); out.append(l)
    return out


def jaeger():
    """A ship of Siren's End, bone on black wood, broken over a reef. The stern stands, the bow lies on its side, the main mast bridges the gap."""
    s = ship("jaeger", ("Sail", "Furled", "Pennant", "Bolt", "RibBow", "Rope", "MainRope", "MainMast", "MainYards", "MainIron", "Lamp")); K = np.array([-.55, 0, 0]); out = {}
    hull = [m for n in ("Hull", "Deck", "Bone", "Iron", "Glow") for m in (s[n] if isinstance(s[n], list) else [s[n]])]
    hull = [m if m.mat != "glow" else Mesh(m.P, m.N, m.U, (.25, .3, .3), "glow") for m in hull]
    masts = lambda m, cut: m.clip(np.where(np.abs(m.P[:, 0]) < 9, cut - m.P[:, 1] - noise(m.P * [1, 0, 1], .5, 1) * 2, 99))
    wood = lambda m: Mesh(m.P, m.N, m.U, m.C * (.86, .9, .82), m.mat) if m.mat.startswith("wood") else m
    stern = [holes(broken(wood(m), 3, 1, 4), [((-12, 2, 18), 3.6), ((12.5, 6, 30), 2.6), ((11, 0, 12), 3.0)]) for m in hull]
    stern = [m.clip(33 - m.P[:, 1] - noise(m.P * [1, 0, 1], .5, 1) * 2) for m in stern]
    A = rot(-4, 5, 9); out["Stern"] = [m.move((1.5, 3.2, 5), A) for m in stern if m.tris]
    bow = [holes(broken(wood(m), -6, -1, 9), [((-13, 5, -26), 4.2), ((0, -5, -20), 3.4), ((9, 10, -34), 2.4)]) for m in hull]
    bow = [m.clip(41 - m.P[:, 1] - noise(m.P * [1, 0, 1], .5, 1) * 2) for m in bow]
    B = rot(24, -3, -58); out["Bow"] = [m.move((-13, 9.5, -9), B) for m in bow if m.tris]
    mast = [m for n in ("MainMast", "MainIron", "MainYards") for m in (s[n] if isinstance(s[n], list) else [s[n]])] if "MainMast" in s else []
    full = load(f"{SHIPS}/jaeger.glb"); mast = [full[n].clip(full[n].P[:, 1] - 19 - noise(full[n].P, .6, 1) * 1.5) for n in ("MainMast", "MainIron", "MainYards")]
    out["Mast"] = [m.move((0, -19, -5.5)).move((6, 10, 3), rot(-62, 0, 0) @ rot(0, -101, 0)) for m in mast]
    ropes = []
    for a, b, sag in [((8, 13, 0), (30, 5, -16), 5), ((-8, 15, 40), (-24, .4, 46), 3), ((-14, 14, -40), (-2, .4, -46), 4), ((26, 7, -13), (22, .3, -2), 2), ((3, 24, 42), (-9, 16, 14), 3)]:
        k = np.linspace(0, 1, 10)[:, None]; ropes.append(tube(np.array(a) * (1 - k) + np.array(b) * k - [0, 1, 0] * (np.sin(k * math.pi) * sag), .16, .13, 5, "rope", (.8, .86, .7), cap=False))
    canvas = []
    for x, z, w, h, yaw in [(20, -9, 11, 9, -62), (34, -15, 8, 7, -62)]:
        n = 9; u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n), indexing="ij"); P = np.stack([(u - .5) * w, -v * h * (.6 + .4 * np.abs(np.sin(u * 7))), np.sin(u * 5 + v * 3) * 1.1 * v], 2).reshape(-1, 3)
        m = quads(P, n - 1, n - 1, np.stack([u, v], 2), "canvas"); m = m.move((x, 8.6, z), rot(yaw)); t = noise(m.P, 1.6, 2); canvas.append(m.clip(t + .42).tint((.62, .68, .60)))
    out["Rigging"] = ropes + canvas
    ribs = []  # what the reef tore out of her: planks, bone ribs, casks, ballast
    P, g = scatter(46, ((-26, 26), (-22, 12)), 31)
    for x, z in P:
        ribs.append(box(g.uniform(3, 8), .28, g.uniform(.7, 1.2), "wood_hull", .06, np.array((.62, .6, .52)) * g.uniform(.7, 1.1)).move((x, g.uniform(.05, .5), z), rot(g.uniform(0, 360), g.uniform(-9, 9), g.uniform(-14, 14))))
    for i, (x, z, a) in enumerate([(-9, 1, 10), (-4, -2, -14), (9, -3, 22), (13, 3, -8)]):
        t = np.linspace(.15, 1.75, 9); ribs.append(tube(np.c_[np.cos(t) * 8 - 3, np.sin(t) * 9.5 - 1, t * 0], .75, .32, 7, "bone").move((x, 0, z), rot(a + 180 * (i % 2), 6, 0)))
    for x, z in [(6, -5), (9, 1), (-3, 7)]: ribs += [m.move((x, .8, z), rot(g.uniform(0, 360), 90, 0)) for m in cask(.9)]
    out["Debris"] = ribs
    stone = rocks([(-3, -5, 6), (3, -9, 4.5), (-10, -3, 3.5), (12, -8, 3), (-24, -24, 6), (28, 14, 5), (30, 20, 3), (-26, 34, 5), (-30, 30, 3), (22, -40, 6), (8, -52, 4)], 5)
    out["Reef"] = stone + mounds(13, 9, 6, [(9, 30), (-12, 28), (3, 52), (-20, -30), (-8, -48), (10, 8), (-14, 10)])
    life = grow(out["Stern"], 70, 1, low=3) + grow(out["Bow"], 60, 2, low=3) + grow(out["Mast"], 16, 3, ("weed", "barnacle"), size=1.2) + grow(stone, 46, 4, size=1.3)
    out["Life"] = life + garden(80, ((-46, 46), (-60, 62)), 8, 3.4, [(0, 0, 9), (2, 30, 12)])
    out["Kelp"] = kelp([(-34, -20), (-37, -14), (-31, -9), (36, 26), (40, 31), (33, 34), (26, -48), (31, -52), (-30, 52), (-36, 47)], 2, 36)
    return out



def wall(L, H, T=1.3, seed=0, gaps=(), top=.35, C=(1, 1, 1), lean=0.0):
    """A stone wall along x, standing on y = 0, laid in courses; gaps = (x0, x1, y0, y1) for doors and windows; its top has fallen unevenly."""
    g = np.random.default_rng(seed + 50); out = []; y = 0.0; row = 0
    while y < H:
        h = g.uniform(1.2, 1.7); x = -L / 2 - (row % 2) * 1.3
        while x < L / 2:
            w = g.uniform(2.2, 3.6); a, b = max(x, -L / 2), min(x + w, L / 2); m = (a + b) / 2; x += w
            crest = H * (1 - top * (.5 + .5 * float(noise(np.array([[m, seed * 9.0, 0]]), 7, 2)[0])) - top * .3 * g.random())
            if y + h / 2 > crest or b - a < .5: continue
            pieces = [(a, b)]
            for x0, x1, y0, y1 in gaps:
                if y0 < y + h / 2 < y1: pieces = [q for p in pieces for q in ((p[0], min(p[1], x0)), (max(p[0], x1), p[1])) if q[1] - q[0] > .35]
            for p, q in pieces: out.append(box(q - p - .07, h - .06, T * g.uniform(.92, 1.08), "stone", .07, np.array(C) * g.uniform(.78, 1.12)).move(((p + q) / 2, y + h / 2, g.normal(0, .04))))
        y += h; row += 1
    for x0, x1, y0, y1 in gaps:
        if y1 < H * .8: out.append(box(x1 - x0 + 1.6, .9, T * 1.12, "stone", .06, np.array(C) * .95).move(((x0 + x1) / 2, y1 + .1, 0)))
    return [m.move(R=rot(0, lean, 0)) for m in out]


def put(parts, at, yaw=0, pitch=0, roll=0):
    R = rot(yaw, pitch, roll); return [m.move(at, R) for m in parts]


def rubble(n, area, seed, C=(.9, .9, .86), size=(1, 2.6)):
    P, g = scatter(n, area, seed); return [box(g.uniform(*size), g.uniform(.7, 1.5), g.uniform(.9, 1.7), "stone", .14, np.array(C) * g.uniform(.75, 1.1)).move((x, .3, z), rot(g.uniform(0, 360), g.uniform(-22, 22), g.uniform(-22, 22))) for x, z in P]


def column(h, r=1.1, broken_=False, C=(1, 1, 1), seed=0):
    out = [box(r * 2.9, .8, r * 2.9, "stone", .04, C).move((0, .4, 0)), lathe([(r * 1.25, .8), (r * 1.3, 1.2), (r, 1.6), (r * .96, h * .5), (r * .86, h)], 12, "stone", C, .05)]
    if broken_:
        out[1] = out[1].clip(h - 1.2 - out[1].P[:, 1] - noise(out[1].P + seed, 1.0, 2) * 2.2); out.append(rock((r * .8, .5, r * .8), 1, .3, "stone", C, seed).move((0, h - 2.4, 0)))
    else:
        out += [lathe([(r * .86, h), (r * 1.25, h + .7), (r * 1.3, h + .9), (0, h + .9)], 12, "stone", C), box(r * 2.9, .6, r * 2.9, "stone", .04, C).move((0, h + 1.2, 0))]
    return out


def street():
    """A lane between two rows of houses, doors open. The tallest gables reach above the water at the ebb."""
    out = {"West": [], "East": []}; W = (.96, .94, .86); g = np.random.default_rng(3)
    for i, (z, tall) in enumerate([(-48, 15), (-24, 25), (4, 13), (24, 27), (47, 14)]):
        for side, x in (("West", -13.0), ("East", 13.0)):
            s = -1 if side == "West" else 1; H = tall if side == "West" else [26, 13, 22, 12, 24][i]; L = 19; D = 17; dz = g.uniform(-1.5, 1.5)
            f = wall(L, H * .82, 1.4, i * 7 + (s > 0), [(-1.9, 1.9, 0, 7), (-7.4, -4.8, 4, 7.6), (4.6, 7.2, 4, 7.6), (-6.6, -4.4, 12, 15.4), (4.4, 6.6, 12, 15.4)], .4, W)
            out[side] += put(f, (x, 0, z + dz), 90)
            for q in (-1, 1): out[side] += put(wall(D, H, 1.3, i * 11 + q + 3 * (s > 0), [(-2, 1, 5, 8.6)] if q > 0 else [], .5, W), (x + s * D / 2, 0, z + dz + q * (L / 2 - .7)), 0)
            out[side] += put(wall(L, H * .5, 1.3, i * 5 + 40 + (s > 0), [(-3, 1, 0, 5)], .8, W), (x + s * D, 0, z + dz), 90)
            for k in range(3): out[side].append(box(16, .55, .6, "wood_hull", .06, (.6, .55, .5)).move((x + s * 8.4, 8.6 - (k == 1) * 2.2, z + dz - 5 + k * 4.6), rot(0, 0, (k == 1) * s * 17)))
            for q in (0, 1): out[side].append(box(1.7, 6.4, .22, "wood_hull", .03, (.55, .62, .6)).move((x + s * (1.4 if q else .9), 3.3, z + dz + (2.0 if q else -2.0)), rot(90 + (62 if q else -48) * s, 0, 3)))
    P = []
    for z in np.arange(-62, 63, 3.1):
        for x in np.arange(-10.5, 11, 3.0):
            if g.random() < .72: P.append(box(2.75, .3, 2.8, "stone", .09, np.array(W) * g.uniform(.62, .95)).move((x + g.normal(0, .12), .02 + g.uniform(-.1, .1), z), rot(g.normal(0, 3), g.normal(0, 2.5), g.normal(0, 2.5))))
    out["Lane"] = P
    a = np.linspace(0, math.pi, 12); arch = [box(1.7, 2.9, 3.0, "stone", .06, W).move((math.cos(t) * 10.4, 12 + math.sin(t) * 9, -64), rot(0, 0, math.degrees(t) - 90) @ rot(0, 0, 90)) for t in a[:-3]]
    out["Arch"] = put(wall(4.4, 13, 3, 71, (), .05, W), (-11, 0, -64)) + put(wall(4.4, 13, 3, 72, (), .05, W), (11, 0, -64)) + arch
    well = [box(1.5, 1.1, .9, "stone", .05, W).move((math.cos(t) * 2.8, .55 + 1.05 * k, 14 + math.sin(t) * 2.8), rot(90 - math.degrees(t))) for k in range(2) for t in np.arange(12) / 12 * 6.283 + k * .26]
    out["Rubble"] = well + rubble(60, ((-30, 30), (-62, 62)), 5, W)
    out["Silt"] = mounds(18, 10, 5, [(-22, -46), (22, 24), (-22, 24), (20, -24), (0, 60), (-6, -30)])
    out["Life"] = grow(out["West"] + out["East"], 170, 9, size=.9) + grow(out["Rubble"], 30, 10) + garden(120, ((-46, 46), (-70, 78)), 11, 3.6, [(0, 0, 7)]) 
    return out


def hulk(name, at, R, floor_cut=-3, scale=1.0, z=None, seed=1, holes_=(), top=30, tint=(1.9, 2.0, 1.9)):
    """A whole ship or one end of it (z = (where, which way)), rotated and sunk in the floor."""
    s = ship(name, ("Sail", "Furled", "Pennant", "Bolt", "RibBow", "Rope", "MainRope", "MainMast", "MainYards", "MainIron", "Lamp", "Glow")); out = []
    for k in s:
        for m in (s[k] if isinstance(s[k], list) else [s[k]]):
            if m.mat == "glow": continue
            if z: m = broken(m, z[0], z[1], seed)
            if holes_: m = holes(m, holes_)
            m = m.clip(top - m.P[:, 1] - noise(m.P * [1, 0, 1], .5, 1) * 2)
            m = Mesh(m.P, m.N, m.U, m.C * (tint if m.mat.startswith("wood") else 1), m.mat).move(at, R, scale); m = m.clip(m.P[:, 1] - floor_cut)
            if m.tris: out.append(m)
    return out


def barge():
    """A Brewham wine barge, whole, lying over on her side in the silt; the cargo has rolled out of her."""
    h = hulk("whiteoak", (0, 3.6, 4), rot(-6, 2, 24), -2.5, .84, None, 1, [((0, 9, 8), 9), ((-12, 3, 12), 5), ((12, 8, -20), 4)], 24)
    out = {"Hull": h}; g = np.random.default_rng(4); A = []
    for i in range(44):
        x, z = g.normal(-4, 9), g.normal(8, 13); y = .35
        A.append(amphora(g.uniform(.95, 1.25), np.array((1, .98, .94)) * g.uniform(.75, 1.15)).move((x, y, z), rot(g.uniform(0, 360), g.uniform(60, 98), g.uniform(-12, 12))))
    for i in range(12): A.append(amphora(1.15, np.array((1, .96, .9)) * g.uniform(.8, 1.1)).move((-3 + (i % 4) * 1.8, 1.6, 2 + (i // 4) * 1.9), rot(g.uniform(0, 360), g.uniform(-14, 14), 20)))
    out["Cargo"] = A
    m = lathe([(1.1, 0), (1, 16), (.8, 30)], 8, "wood_hull", (.6, .58, .52)).move((14, 4, 2), rot(-70, 78, 0)); out["Spar"] = [m, tube([(12, 6, 4), (20, 2, 18), (22, .4, 28)], .15, .15, 5, "rope", (.7, .76, .62), cap=False)]
    out["Silt"] = mounds(16, 9, 9, [(10, 6), (12, 26), (-14, -8), (-10, 34), (6, -34)])
    st = rocks([(26, -22, 5), (31, -18, 3), (-30, 24, 6), (-24, 32, 3), (22, 40, 4), (-20, -40, 5)], 8); out["Stones"] = st
    out["Life"] = grow(h, 120, 3, low=1) + grow(st, 30, 4, size=1.3) + garden(110, ((-46, 46), (-54, 58)), 13, 3.6, [(-3, 6, 12)])
    out["Kelp"] = kelp([(27, -26), (33, -13), (-33, 28), (-27, 20), (18, 44)], 5, 32); return out


REEF = [(1.20, .46, .36), (1.20, .80, .36), (.74, .52, .86), (.56, .78, .66), (1.25, 1.12, .92), (1.10, .56, .60)]


def staghorn(size, C, seed, stems=7):
    """A thicket of branching coral with pale tips."""
    g = np.random.default_rng(seed); out = []; C = np.array(C)

    def grow_(p, d, L, r, k):
        e = p + d * L; tone = C * (.55 + .28 * k) + (.12 * k if k == 2 else 0); out.append(tube([p, e], r, r * (.72 if k < 2 else .35), 4 if k == 0 else 3, "coral", tone, cap=False))
        if k < 2:
            for _ in range(2 + (g.random() < .4)):
                q = d + g.normal(0, .55, 3); q[1] = abs(q[1]) * .7 + .35; grow_(e, q / np.linalg.norm(q), L * g.uniform(.6, .85), r * .7, k + 1)
    for i in range(stems):
        a = i * 2.4 + g.normal(0, .3); o = g.uniform(.25, 1.0); d = np.array([math.cos(a) * o, g.uniform(.7, 1.1), math.sin(a) * o]); grow_(np.array([math.cos(a), 0, math.sin(a)]) * size * .12 * o, d / np.linalg.norm(d), size * .40, size * .042, 0)
    return join(out)[0]


def shelf(w, C, seed, half=False):
    """A flat table of coral, thin at the rim, dark below; `half` grows out of a wall towards +x."""
    g = np.random.default_rng(seed); q = g.uniform(0, 60); n = 22; T = np.array([0, .35, .7, .93, 1, .9, .5, .12]); Y = np.array([.10, .11, .16, .26, .20, .05, -.10, -.55]) * w * .32
    a = np.linspace(-1.75, 1.75, n + 1) if half else np.linspace(0, 2 * math.pi, n + 1); rim = 1 + .20 * noise(np.stack([np.cos(a) + q, np.sin(a), a * 0], 1), .55, 3)
    P = np.stack([np.stack([np.cos(a) * t * w * rim, y + .02 * w * np.sin(a * 3 + q) * t, np.sin(a) * t * w * rim], 1) for t, y in zip(T, Y)], 0)
    c = np.array([1.12, 1.0, .95, 1.15, 1.25, .5, .4, .35])[:, None, None] * np.array(C) * np.ones((8, n + 1, 3)); return outward(quads(P, 7, n, None, "coral", True, c))


def sponges(size, C, seed, n=6):
    """Open pipes that stand together."""
    g = np.random.default_rng(seed); out = []
    for i in range(n):
        a = i * 2.4; h = size * g.uniform(.5, 1.0); r = size * g.uniform(.10, .16); d = size * .24 * (i > 0); out.append(lathe([(r * .7, -.3), (r * .85, h * .5), (r * 1.15, h), (r * .8, h), (r * .5, h * .7)], 7, "coral", np.array(C) * g.uniform(.8, 1.1), .1).move((math.cos(a) * d, 0, math.sin(a) * d), rot(math.degrees(-a), 0, -g.uniform(4, 16))))
    return join(out)[0]


def crusted(m, seed):
    """Old reef stone under living colour: rose, ochre and violet in broad patches."""
    n = noise(m.P + seed * 7, 3.4, 2); k = np.clip(n * 3.2 - .2, 0, 1)[:, None]; b = np.clip(-n * 3.2 - .5, 0, 1)[:, None]
    m.C = m.C * (1 - k * .8) + np.array(REEF[seed % 6]) * .85 * k * .8; m.C = m.C * (1 - b * .7) + np.array(REEF[(seed + 2) % 6]) * .75 * b * .7; return m


def reef_arch(P, seed):
    """Old reef worn through: broken into firm planes, thick and thin, cracked across, on a broad foot. Returns the stone and how thick it is at every point of the way P."""
    own = np.random.default_rng(seed * 13 + 3); s = np.linspace(0, 1, len(P)); cuts = np.sort(own.uniform(.16, .84, 4)); q = np.sort(np.concatenate([np.linspace(0, 1, 27), *[(c - .012, c, c + .012) for c in cuts]]))
    L = np.stack([np.interp(q, s, P[:, i]) for i in range(3)], 1); foot = np.exp(-(np.minimum(q, 1 - q) / .10) ** 2)
    R = 2.15 * (1 + .95 * foot + .50 * noise(np.c_[q * 7 + seed * 3.3, q * 0, q * 0], 1.0, 2)); L = L + (.9 * np.stack([noise(np.c_[q * 6 + k, q * 0, q * 0], 1.0, 2) for k in (seed * 7.1, seed * 2.9 + 20, seed * 5.7 + 50)], 1)) * (1 - foot)[:, None]
    t = np.gradient(L, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; u = np.cross(t, (0, 0, 1.0)); u /= np.linalg.norm(u, axis=1)[:, None]; w = np.cross(t, u); a = np.arange(15) / 14 * 2 * math.pi
    face = np.sort(own.uniform(-.35, .35, 6) + np.arange(6) * 1.0472); far = own.uniform(.78, 1.08, 6); turn = (own.uniform(-1.2, 1.2) * q)[:, None]  # six flat sides, each its own way out, winding a little
    cut = np.stack([f / np.clip(np.cos(a[None] - b - turn), .25, 1) for b, f in zip(face, far)], 0).min(0) * (1 + .10 * noise(np.stack([np.cos(a)[None] + q[:, None] * 9, np.sin(a)[None] + q[:, None] * 0 + seed, q[:, None] * 5 + a[None] * 0], 2).reshape(-1, 3), .8, 2).reshape(len(q), 15))
    crack = 1 - .24 * np.isin(np.round(q, 6), np.round(cuts, 6))[:, None]; cut = cut * crack; cut[:, -1] = cut[:, 0]
    X = L[:, None] + (R[:, None] * cut)[..., None] * (np.cos(a)[None, :, None] * u[:, None] + np.sin(a)[None, :, None] * w[:, None]); C = np.where(crack < 1, .45, 1.0)[..., None] * np.ones((1, 15, 3))
    m = quads(X, len(q) - 1, 14, None, "stone", False, C); c = (m.P.reshape(-1, 3, 3).mean(1)[:, None] - L[None]); near = L[np.linalg.norm(c, axis=2).argmin(1)]; T = m.P.reshape(-1, 3, 3)
    if (np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) * (T.mean(1) - near)).sum() < 0: m = Mesh(T[:, ::-1].reshape(-1, 3), None, None, m.C.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3), "stone", False)
    return m, lambda k: (np.array([np.interp(s[k], q, L[:, i]) for i in range(3)]), np.interp(s[k], q, R) * .88)


def pearl_shell(seed):
    """A shell a hand wide, open on its stone, with the pearl the merfolk count."""
    out = []; v, a = np.meshgrid(np.linspace(0, 1, 3), np.linspace(0, math.pi, 13), indexing="ij"); wave = 1 + .05 * np.cos(a * 12) * v; x, z = np.cos(a) * v * wave * 1.05, -np.sin(a) * v * wave * 1.15; y = -.42 * (1 - (v ** 2)) * np.sin(a) ** .4
    for up in (0, 1):
        for inside in (0, 1):
            P = np.stack([x, (y + .05 * inside) * (-1 if up else 1), z], 2); m = quads(P, 2, 12, None, "shell", True, np.broadcast_to(np.array((1.30, 1.30, 1.28) if inside else (.62, .64, .66)), (*P.shape[:2], 3)) * (.75 + .3 * v[..., None]))
            T = m.P.reshape(-1, 3, 3); n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 1].sum(); want = (1 if inside else -1) * (-1 if up else 1)
            if n * want < 0: m = Mesh(T[:, ::-1].reshape(-1, 3), None, None, m.C.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3), "shell", True)
            out.append(m.move((0, 0, 0), rot(0, 58, 0)) if up else m)
    return join(out)[0], rock(.30, 1, .02, "shell", (1.6, 1.6, 1.6), seed).move((0, .02, -.72))


def reef_stack(x, z, h, r, seed, g):
    """A pillar of old reef, waisted and ledged, dressed with shelves, fans and thickets."""
    own = np.random.default_rng(seed * 77 + 5); lean = g.normal(0, .10, 2) * h; n, k = 17, 16; a = np.arange(k + 1) / k * 2 * math.pi; ring = np.stack([np.cos(a), np.sin(a)], 1)
    y = np.linspace(0, 1, n) ** .92; y[1:-1] += own.uniform(-.3, .3, n - 2) / n; t = y[:, None]
    line = lambda q: r * (.80 + .75 * np.exp(-q / .13) + .30 * noise(np.stack([q * 2.4 + seed * 3.7, q * 0, q * 0], 1), 1.0, 2))  # a broad foot, then thick and thin without a rhythm
    bend = lambda q: np.stack([lean[0] * q ** 2, lean[1] * q ** 2], 1) + r * .55 * np.stack([noise(np.stack([q * 2 + s, q * 0, q * 0], 1), 1.0, 2) for s in (seed * 5.1, seed * 8.3 + 40)], 1) * (q ** .7)[:, None]
    wide = line(y)[:, None] * np.ones(k + 1)
    for b, m in zip(own.uniform(0, 6.283, 3), (3, 2, 1)): wide *= 1 + (.16 / m ** .5) * np.cos(m * a + b + own.uniform(-1.5, 1.5) * t) * (1.2 - .5 * t)  # buttresses that wind as they climb
    for q in np.sort(own.uniform(.22, .86, 4)):  # ledges: they swell slowly from below, break off sharp above, and only on one side
        far = np.cos(a - own.uniform(0, 6.283)); up = np.where(t < q, np.exp(-((q - t) / .13) ** 2), np.exp(-((t - q) / .035) ** 2)); wide += r * own.uniform(.22, .46) * up * np.clip(far * 1.5 - .15, 0, 1)
    wide *= 1 + .34 * noise(np.stack([ring[None, :, 0] * 1.3 + seed * 9 + t * 0, t * h / r * .75 + ring[None, :, 0] * 0, ring[None, :, 1] * 1.3 + t * 0], 2).reshape(-1, 3), 1.0, 3).reshape(n, k + 1)
    wide[-2] *= .84; wide[-1] *= .42; wide[:, -1] = wide[:, 0]; tall = -.6 + t * (h + .6) + .05 * h * noise(np.stack([ring[None, :, 0] + t * 3, t * 0 + seed + ring[None, :, 0] * 0, ring[None, :, 1] + t * 0], 2).reshape(-1, 3), 1.0, 2).reshape(n, k + 1) * (t > .1); tall[:, -1] = tall[:, 0]
    C = bend(y)[:, None]; P = np.concatenate([x + C[..., :1] + ring[None, :, :1] * wide[..., None], tall[..., None], z + C[..., 1:] + ring[None, :, 1:] * wide[..., None] * .88], 2)
    top = P[-1, :-1].mean(0); w = wide[-1]

    def skin(q, b):  # the point of the stone at that share of the height, in that direction
        c = bend(np.array([q]))[0]; e = np.interp(q, y, [np.interp(b % 6.283, a, row) for row in wide]) * .80; return (x + c[0] + math.cos(b) * e, q * h, z + c[1] + math.sin(b) * e * .88)
    out = [outward(quads(P, n - 1, k, None, "stone")).tint(np.array((1.02, .92, .82)) * g.uniform(.8, 1.05)), rock((w.mean() * 1.5, 1.0, w.mean() * 1.3), 2, .4, "coral", REEF[seed % 6], seed, .5).move(tuple(top - (0, .1, 0)))]
    for i in range(int(3 + h / 3.2)):
        t = .18 + .74 * i / (2 + h / 3.2) + own.uniform(-.04, .04); b = seed + (i % 2) * 2.6 + own.uniform(-.55, .55) + (i % 5 == 4) * 1.6; at = skin(t, b)  # growth keeps to two sides, the rest of the stone stays bare
        if i % 5 != 4: out.append(shelf(g.uniform(2.4, 4.6) * (1.15 - .4 * t) * own.choice((.45, .7, 1, 1.3)), REEF[(seed + i) % 6], seed * 31 + i, True).move(at, rot(-math.degrees(b), own.normal(0, 9), g.uniform(2, 12) + own.normal(0, 6))))
        else: out.append(fan(g.uniform(5, 8), REEF[(seed + i * 2) % 6], seed * 17 + i, 4, "coral", g.uniform(.34, .5)).move(at, rot(-math.degrees(b) + 90, 0, 0)))
    out.append(staghorn(g.uniform(3.0, 4.6), REEF[(seed + 1) % 6], seed + 70, 7).move(tuple(top))); crusted(out[0], seed)
    for i in range(6):  # its foot: fallen blocks grown over
        b = i * 1.05 + seed; q = g.uniform(1.6, 3.4); at = (x + math.cos(b) * r * 1.35, q * .1, z + math.sin(b) * r * 1.2); out.append(crusted(rock((q, q * .8, q), 2, .5, "stone", (1.02, .92, .82), seed + i, .6, .06).move(at), seed + i))
        if i % 3 == 0: out.append(sponges(g.uniform(3, 5.4), REEF[(seed + i) % 6], seed * 7 + i).move((at[0] + math.cos(b) * 1.5, 0, at[2] + math.sin(b) * 1.5)))
        if i % 3 == 1: out.append(staghorn(g.uniform(3.0, 5.0), REEF[(seed + i + 2) % 6], seed * 11 + i, 6).move((at[0] + math.cos(b) * 2, -.1, at[2] + math.sin(b) * 2)))
    return out


GLOW = {"Teal": (.30, 1.0, .88), "Violet": (.66, .50, 1.0), "Rose": (1.0, .42, .62)}


def stand(high, kind, seed):
    """A thicket of thin branches that shines as a whole, about 12 studs wide: the source of a reef's light, still seen as coral from a ship's deck."""
    g = np.random.default_rng(seed); out = []; tone = np.array(GLOW[kind])

    def grow_(p, d, L, r, k):
        e = p + d * L; low = np.clip(np.array([p[1], e[1]]) / high, 0, 1); c = np.stack([np.broadcast_to(tone * (.22 + .78 * t ** 1.3) + .18 * t ** 6, (4 if k == 0 else 3, 3)) for t in low])
        n = 4 if k == 0 else 3; u = np.cross(d, (.3, .1, 1.0)); u /= np.linalg.norm(u); v = np.cross(d, u); a = np.arange(n + 1) / n * 2 * math.pi; R = np.cos(a)[:, None] * u + np.sin(a)[:, None] * v
        out.append(quads(np.stack([p + R * r, e + R * r * (.7 if k < 3 else .3)]), 1, n, None, "glow", True, np.concatenate([c, c[:, :1]], 1)))
        if k < 3:
            for b in range(2 if k else 3):
                q = d * .8 + g.normal(0, .42, 3); q[1] = abs(q[1]) * .8 + .45; grow_(e, q / np.linalg.norm(q), L * g.uniform(.62, .86), r * .7, k + 1)
    for i in range(6):
        a = i * 2.4 + g.normal(0, .25); o = 0 if i == 0 else g.uniform(1.4, 3.4); d = np.array([math.cos(a) * o * .10, 1.0, math.sin(a) * o * .10]); grow_(np.array([math.cos(a) * o, -.4, math.sin(a) * o]), d / np.linalg.norm(d), high * g.uniform(.26, .34) * (1 - .07 * o), .34, 0)
    return join(out)[0]


def stands(places, others, clams, seed):
    """One stand near each of the places, on the clearest ground there. Two in six are violet, as the game paints their light."""
    P = np.concatenate([m.P for m in others]); P = P[P[:, 1] > 1.5]; out = {}; at = []
    for i, (x, z) in enumerate(places):
        kind = "Violet" if i % 3 == 2 else "Teal"; tries = [(x + math.cos(a) * r, z + math.sin(a) * r) for r in (0, 5, 8, 11, 14) for a in np.arange(12) * .5236]
        clear = [np.exp(-(np.hypot(P[:, 0] - a, P[:, 2] - b) / 5) ** 2).sum() + 60 * math.hypot(a - x, b - z) + 1e6 * any(math.hypot(a - c, b - d) < 13 for c, d in clams) for a, b in tries]
        a, b = tries[int(np.argmin(clear))]; high = (20, 17, 22, 16, 19, 18)[i]; m = stand(high, kind, seed + i).move((a, 0, b)); out.setdefault(f"Glow{kind}", []).append(m); at.append((round(a), round(high * .55), round(b), kind))
    return out, at


def polyps(parts, each, seed, stones=(), kinds=("Teal", "Violet"), share=.2, size=.10, near=()):
    """The living light of a reef: one coral in five glows, in two colours a reef; the rest stays a dark shape. Lit rims, tips and beads are parts of their own
    (Neon in the game); a soft halo is painted on whatever stands near. Returns the parts and where the strongest lights are."""
    g = np.random.default_rng(seed); out = {f"Glow{k}": [] for k in GLOW}; spots = []; corals = [m for m in parts if m.mat == "coral" and np.linalg.norm(np.ptp(m.P, axis=0)) > 2.6]
    for m in (corals[i] for i in sorted(g.choice(len(corals), int(len(corals) * share), False))):
        c = m.P.mean(0); d = m.P - c; reach = np.linalg.norm(d * (1, 1.3, 1), axis=1) + d[:, 1] * .6; wide = reach.max(); pick = np.flatnonzero((reach > np.quantile(reach, .60)) & (m.N[:, 1] > -.25))
        kind = next((k for x, _, z, k in near if math.hypot(c[0] - x, c[2] - z) < 24), kinds[int(c[0] * .021 + c[2] * .017 + 40) % 2]); tone = np.array(GLOW[kind])  # neighbours share a colour
        edge = (reach.reshape(-1, 3) > np.quantile(reach, .72)).all(1); T = np.flatnonzero(np.repeat(edge, 3))  # the outermost skin itself: lit rims and tips
        if len(T): out[f"Glow{kind}"].append(Mesh(m.P[T] + m.N[T] * .035, m.N[T], None, tone * (.40 + .6 * np.clip((reach[T] / wide - .72) / .28, 0, 1))[:, None], "glow"))
        for i in g.choice(pick, min(each, len(pick)), False):
            s = size * g.uniform(.6, 1.5); p = m.P[i] + m.N[i] * s * .5; a = np.arange(5) * 1.2566; ring = np.c_[np.cos(a) * s, a * 0, np.sin(a) * s]; q = np.roll(ring, -1, 0); up = np.broadcast_to((0, s * .9, 0), ring.shape)
            out[f"Glow{kind}"].append(Mesh(np.stack([ring, up, q], 1).reshape(-1, 3) + p, None, None, np.tile(tone * g.uniform(.7, 1.1), (15, 1)), "glow", False))
        m.C = m.C * .4 + tone * (.35 + .5 * (reach / wide)[:, None]); spots.append((*c, kind, wide))
    for m in [*parts, *stones]:
        if m.mat not in ("coral", "stone"): continue
        for x, y, z, kind, wide in spots:
            k = np.exp(-(np.linalg.norm(m.P - (x, y, z), axis=1) / (wide * .9 + 1.6)) ** 2)[:, None] * .55
            if k.max() > .03: m.C = m.C * (1 - k * .5) + np.array(GLOW[kind]) * k
    return {k: v for k, v in out.items() if v}, spots


def gardens():
    """What the merfolk tend: pillars, arches and shelves of coral about a ring of pale sand, giant clams between them, and the counting stones."""
    g = np.random.default_rng(12); out = {}; tall, low, fans = [], [], []; clams = [(18, 12), (-26, 30), (44, -34), (-52, -18), (-70, -60), (4, -14)]
    free = lambda x, z, r: all((x - a) ** 2 + (z - b) ** 2 > (r + 7) ** 2 for a, b in clams)
    for i, (x, z, h, r) in enumerate([(34, 30, 19, 4.6), (14, 42, 13, 3.6), (-14, 48, 22, 5.2), (-44, 12, 17, 4.4), (-38, -12, 24, 5.4), (-24, -38, 14, 3.8), (10, -46, 21, 5.0), (30, -50, 12, 3.6), (56, -14, 23, 5.4), (62, 12, 16, 4.2), (30, 66, 17, 4.6), (-56, 48, 19, 5.0), (-88, -10, 21, 5.4), (-42, -74, 20, 5.2), (76, -52, 18, 5.0), (84, 36, 22, 5.6)]):
        tall += reef_stack(x, z, h, r, i + 1, g)
    for i, (x, z, w, h, yaw) in enumerate([(24, 36, 13, 17, -32), (-41, 0, 14, 19, 82), (0, -43, 15, 18, 8), (59, -1, 13, 18, 84)]):  # arches a diver swims through
        t = np.linspace(-.1, math.pi + .1, 17); P = np.c_[np.cos(t) * w, np.sin(t) * h, np.sin(t * 2 + i) * 1.6]; m, on = reef_arch(P, i + 1); m = m.tint((1.0, .9, .8)); crusted(m, i + 3); R = rot(yaw); tall.append(m.move((x, 0, z), R))
        for k in range(7):
            q, thick = on(2 + k * 2); s = q + [0, thick, 0] if .5 < t[2 + k * 2] < 2.6 else q + [np.sign(q[0]) * thick, 0, 0]
            o = staghorn(g.uniform(2.4, 3.8), REEF[(i + k) % 6], 200 + i * 9 + k, 5) if k % 3 == 1 else shelf(g.uniform(2.2, 3.4), REEF[(i + k) % 6], 300 + i * 9 + k) if k % 3 else fan(g.uniform(4, 6), REEF[(i + k) % 6], 400 + i * 9 + k, 4, "coral", .42)
            tall.append(o.move(tuple(s), rot(g.uniform(0, 360))).move((x, 0, z), R))
        own = np.random.default_rng(i + 60)
        for k in range(7):  # shelves in two families, on one flank each
            q, thick = on((3, 12)[k > 3] + k % 4 // 2); side = (1, -1)[(i + (k > 3)) % 2]; tall.append(shelf((3.6, 1.6, 2.5, 1.2, 3.0, 1.5, 2.2)[k], REEF[(i + (k > 3) * 2 + k % 2) % 6], 700 + i * 9 + k, True).move((q[0] + own.normal(0, .4), q[1] - 1.6 + (k % 4) * 1.15, q[2] + side * thick * .75), rot(-90 * side + own.normal(0, 16), own.normal(0, 8), own.uniform(-2, 14))).move((x, 0, z), R))
        for k in range(3): u = w * (-.45 + .45 * k); fans.append(tube([(u, h * .92 * math.sin(math.acos(u / w)) - 1, .4), (u + .3, h * .60, .2), (u + .1, h * (.42 + .1 * k), .6)], .10, .03, 4, "weed", (.9, .72, .5), cap=False).move((x, 0, z), R))
    for i in range(30):  # low growth: tables in tiers, thickets, folded heads
        a = i * 2.39996; d = 21 + 74 * math.sqrt(i / 30); x, z = math.cos(a) * d, math.sin(a) * d
        if not free(x, z, 3): continue
        if i % 3 == 0:
            for k in range(3): w = g.uniform(3.2, 5.4) * (1 - .22 * k); low.append(shelf(w, REEF[(i + k) % 6], 500 + i * 5 + k).move((x + g.normal(0, 1.2), 1.7 + 1.9 * k, z + g.normal(0, 1.2)), rot(g.uniform(0, 360), g.normal(0, 4), g.normal(0, 4))))
            low.append(tube([(x, -.4, z), (x + .2, 5.4, z)], 1.0, .6, 7, "stone", (.8, .72, .66)))
        elif i % 3 == 1:
            for k in range(3): low.append(staghorn(g.uniform(3.4, 6), REEF[(i + k) % 6], 600 + i * 5 + k, 8).move((x + g.normal(0, 3), -.2, z + g.normal(0, 3))))
        else:
            for k in range(4): r = g.uniform(1.0, 2.6); low.append(rock((r, r * .62, r), 2, .22, "coral", REEF[(i + k) % 6], i + k, .55).move((x + g.normal(0, 2.8), r * .25, z + g.normal(0, 2.8))))
            fans.append(fan(g.uniform(8, 12), REEF[(i // 3) % 6], 700 + i, 5, "coral", g.uniform(.34, .48)).move((x, -.2, z), rot(g.uniform(0, 360))))
    out["Reef"] = tall; out["Low"] = low; out["Fans"] = fans; S = []
    for R, n in ((13, 7), (47, 13)):
        for k in range(n):
            a = k / n * 6.283 + R; x, z = math.cos(a) * R, math.sin(a) * R
            if not free(x, z, 0): continue
            yaw = 90 - math.degrees(a); lid, pearl = pearl_shell(k); low_ = .55 + .25 * (k % 3 == 0); face = rot(yaw + g.normal(0, 8), 0, 0); S.append(rock((1.7, .6, 1.5), 1, .16, "stone", (1.0, .98, .92), k + int(R), .7).move((x, low_ - .45, z), face))
            for part in (lid, pearl): S.append(Mesh(part.P * 1.35, part.N, part.U, part.C, part.mat).move((0, low_ + .55, .75)).move((x, 0, z), face))
    out["CountingStones"] = S; out["Silt"] = mounds(14, 16, 33, [(0, 14), (-20, -20), (40, 0), (-50, 30), (30, -70), (0, 70)], (.8, 2.2))
    out["Life"] = garden(90, ((-90, 90), (-90, 90)), 21, 2.4, [(0, 0, 14)]); 
    more, at = stands([(-52, -63), (82, 44), (20, 63), (44, 76), (38, 36), (-52, 46)], tall + low, clams, 90)
    lit, _ = polyps(tall + low + fans, 16, 71, near=at)
    for m in tall + low:  # what stands beside a stand catches its light
        for x, y, z, kind in at: k = (np.exp(-(np.linalg.norm((m.P - (x, y, z)) * (1, .7, 1), axis=1) / 9) ** 2) * .4)[:, None]; m.C = m.C * (1 - k * .5) + np.array(GLOW[kind]) * k
    for k, v in more.items(): lit[k] = lit.get(k, []) + v
    out.update(lit); gardens.glow = at; return out


def limb(rows, sides=9, mat="stone", C=(1, 1, 1), squash=1.0, seed=0, rough=.05):
    """A carved limb along rows of (x, y, z, radius): straight between its joints, as a mason cuts it."""
    q = np.asarray(rows, float); p = q[:, :3]; t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]; u = np.cross(t[0], (.2, .1, .97)); a = np.arange(sides + 1) / sides * 2 * math.pi; R = []
    for i in range(len(q)):
        u = u - t[i] * (u @ t[i]); u /= np.linalg.norm(u); w = np.cross(t[i], u); R.append(p[i] + q[i, 3] * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * w * squash))
    R = np.array(R); k = 1 + rough * noise(R[:, :-1] + seed, 2.0, 2); m = p[:, None]; R[:, :-1] = m + (R[:, :-1] - m) * k[..., None]; R[:, -1] = R[:, 0]
    return outward(quads(R, len(q) - 1, sides, None, mat)).tint(C)


def giant_hand(side, seed, C):
    """One of the two hands that hold the shrine: palm towards who comes, fingers up and closing over it. `side` 1 is the right one, its little finger to the middle."""
    c = Clay((-17, -4, -10), (21, 52, 22), .62); k = 1.6
    c.cone((1, -6, 0), (1, 8, 0), 7.2, 6.6, k, False, (1, 1, .72)); c.slab((0, 15, 0), (7.4, 6.5, 1.6), 2.4, 4.5); c.ball((6.2, 11.5, 2.4), (4.6, 6.4, 3.2), 2.5); c.ball((-6.0, 11, 2.0), (3.6, 6.2, 2.8), 2.5); c.ball((-.5, 15.5, 5.4), (5.4, 6.2, 3.2), 2.4, None, True)  # heel, ball of the thumb, hollow of the palm
    for i, (x, L, r) in enumerate([(-8.0, .76, 2.05), (-2.9, .95, 2.35), (2.6, 1.0, 2.45), (7.9, .90, 2.35)]):
        broke = (side > 0 and i == 1) or (side < 0 and i == 3); q = [(x, 21.5, 0), (x * 1.10, 21.5 + 9.5 * L, 1.0), (x * 1.12, 21.5 + 16.4 * L, 5.4 * L), (x * 1.10, 21.5 + 20.6 * L, 11.4 * L)]
        for j in range(2 if broke else 3): c.cone(q[j], q[j + 1], r * (1 - .09 * j), r * (.93 - .11 * j), .5); c.ball(q[j + 1], r * (1.11 - .1 * j), .4); c.slab(np.array(q[j + 1]) + (0, 0, r * 1.02), (r * 1.1, .16, .5), .1, .25, None, True)
        c.ball((x * 1.05, 22.4, -1.6), 2.1, 1.6)
        if broke: c.slab((x * 1.12, 21.5 + 19 * L, 6 * L), (4, 2.4, 6), .1, .3, rot(12, 24, 14), True)
    c.chain([(8, 9, 1, 3.3), (13.2, 14, 3.4, 2.9), (14.6, 20.5, 6.6, 2.5), (13.6, 25.4, 9.4, 1.9)], 1.6)
    for y, z in ((17.6, 5.4), (12.6, 5.9)): c.cone((-7, y - 1, z), (6, y + 1.4, z + .3), .55, .5, .6, True)  # the lines of the palm
    for y in (3.2, 5.0): c.slab((1, y, 0), (9, .28, 9), .1, .4, None, True)
    g = np.random.default_rng(seed)
    for _ in range(9):  # frost, weight and twelve hundred years: splits that run through the stone, corners gone
        x, y = g.uniform(-9, 9), g.uniform(6, 34); w = np.cumsum(np.c_[g.normal(0, 1.5, 5), g.uniform(1.2, 2.8, 5)], 0); z = [c.hit((x + d[0] * .5, min(y + d[1], 44), 0), (0, 0, 1))[0][2] for d in w]; c.chain([(x + d[0], y + d[1], e, .26) for d, e in zip(w, z)], .1, True)
    for _ in range(12): p, n = c.hit((g.uniform(-8, 8), g.uniform(5, 40), 0), g.normal(0, 1, 3) * (1, .3, 1)); c.slab(p + n * 1.0, (2.4, 2.4, .8), .05, .1, rot(*g.uniform(0, 180, 3)), True)
    m = c.skin(1900); m.P = m.P * (side, 1, 1); m = m if side > 0 else Mesh(m.P.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3), mat="stone", smooth=True)
    m = Mesh(m.P, mat="stone", smooth=False); crack = np.clip(np.abs(noise(m.P + seed, 5.0, 2)) / .07, 0, 1); return [Mesh(m.P, m.N, None, np.array(C) * (.62 + .38 * crack[:, None]) * (.92 + .16 * noise(m.P + 7, 9, 2)[:, None]), "stone")]


def prow(h, seed, C):
    """The stem of a ship, set upright: every ship that came gave one."""
    g = np.random.default_rng(seed); b = g.uniform(.2, .34) * h; t = np.linspace(0, 1, 7); q = np.c_[t * 0, h * t, -b * t ** 2.2]; out = [limb(np.c_[q, 1.15 - .55 * t], 6, "wood_hull", C, .6, seed, .03)]
    n = 7
    for k in range(n):  # what is left of her planks: they leave the stem in a curve, lapped, and break off each in its own place
        y0, y1 = h * (.03 + .115 * k), h * (.03 + .115 * (k + 1.18))
        for s in (1, -1):
            L = h * g.uniform(.16, .46) * (1 - .05 * k); u = np.linspace(0, 1, 5); x = s * (.35 + (1 - np.exp(-u * L / (h * .24))) * h * (.10 + .020 * k)); row = lambda y, o: np.c_[x + s * o, y + u * .4, -b * (y / h) ** 2.2 + u * L]
            out.append(quads(np.stack([row(y0, .16), row(y1, 0)], 1), 4, 1, np.stack([np.c_[u * L / 8, u * 0], np.c_[u * L / 8, u * 0 + .2]], 1), "wood_hull", True).tint(np.array(C) * g.uniform(.78, 1.12)))
    top = [(0, h, -b, .62), (0, h + 1.6, -b - .6, .8), (0, h + 2.6, -b - 1.9, .62), (0, h + 2.3, -b - 3.2, .22)] if seed % 2 else [(0, h, -b, .6), (0, h + 1.3, -b + .4, .7), (0, h + 1.9, -b + 1.6, .5), (0, h + 1.1, -b + 2.2, .3)]
    return out + [limb(top, 6, "wood_hull", np.array(C) * 1.1, .8, seed)]


def skylight(at, seed, h=.5, lit=(1.0, 1.15, 1.25)):
    """A votive lamp: a clay cup, and in it glowing pearls that nobody has taken."""
    return [lathe([(0, 0), (.42, 0), (.30, .16), (.56, h), (.66, h * 1.25), (.56, h * 1.2), (0, h * 1.05)], 9, "clay", (1.0, 1.05, 1.1)).move(at), *[Mesh(_ico(1) * r, None, None, np.tile(np.array(lit) * k, (240, 1)), "glow", True).move((at[0] + x, at[1] + h * 1.05 + r * .7, at[2] + z)) for x, z, r, k in ((0, .02, .26, 1), (.27, .12, .13, .7), (-.2, .24, .10, .6))]]


def bolt_tree(h, seed, lean=(0, 0), lit=(.80, 1.05, 1.25)):
    """Where lightning stood in the sand long enough: a hollow tree of glass, taller than a house, a thread of it still alight inside."""
    g = np.random.default_rng(seed); G = []; L = []
    def go(p, d, r, left, k):
        pts = [p]; n = max(2, int(left / (h * .10)))
        for i in range(n):
            q = d + g.normal(0, .60, 3) * (1, .25, 1); q /= np.linalg.norm(q); p = p + q * left / n; pts.append(p)
            if k < 3 and i < n - 1 and g.random() < (.55, .4, .2)[k] and (k or i > n * .3):
                a = g.uniform(0, 6.283); e = d * .62 + np.array((math.cos(a), .15, math.sin(a))) * .85; go(p, e / np.linalg.norm(e), r * .58 * (1 - i / n * .5), left * g.uniform(.30, .52) * (1 - i / n * .35), k + 1)
        t = np.linspace(0, 1, len(pts)); q = np.array(pts); w = r * (1 - .8 * t); w[1:-1] *= g.uniform(.85, 1.3, len(w) - 2); G.append(limb(np.r_[np.c_[q, w], [[*(q[-1] + (q[-1] - q[-2]) * .45), .02]]], 4, "ice", np.array((.90, 1.02, 1.10)) * g.uniform(.9, 1.15), .7, seed + k, .05))
        L.append(limb(np.c_[q, np.maximum(w * .30, .05)], 4, "glow", lit, 1, seed, .3))
        for _ in range(int(len(pts) * (3.4, 1.4, .5, .2)[min(k, 3)])):  # splinters
            i = int(g.integers(0, len(pts) - 1)); o = g.normal(0, 1, 3) * (1, .5, 1); o /= np.linalg.norm(o); e = q[i] + (q[i + 1] - q[i]) * g.random(); x = np.cross(o, d); x /= np.linalg.norm(x) + 1e-9; z = r * g.uniform(1.6, 4.2); T = np.array([e - x * z * .16, e + x * z * .16, e + o * z + d * z * .6]); G.append(Mesh(np.concatenate([T, T[::-1]]), None, None, np.full((6, 3), 1.15), "ice"))
        if k: L.append(limb([(*(q[-1]), w[-1] * 1.1), (*(q[-1] + (q[-1] - q[-2]) * .5), .02)], 4, "glow", lit))
    go(np.array((0, -1.0, 0)), np.array((lean[0], 1.0, lean[1])), h * .056, h, 0)
    foot = [limb([(0, .1, 0, h * .07), (math.cos(a) * h * .12, .4, math.sin(a) * h * .12, h * .03), (math.cos(a + .5) * h * .22, .1, math.sin(a + .5) * h * .22, .1)], 4, "ice", (.9, 1.0, 1.1), .5, seed + 3, .1) for a in g.uniform(0, 6.283, 7)]
    return G + L + foot


def spawn(r, y, seed, C=(.50, .88, .84)):
    """What breeds in the old vats: a skin of pale light with buds standing up from it."""
    g = np.random.default_rng(seed); out = [lathe([(0, y), (r, y)], 14, "glow", np.array(C) * .34)]
    for _ in range(26):  # slender stalks that open like lilies
        a = g.uniform(0, 6.283); d = r * .82 * math.sqrt(g.random()); q = g.uniform(.5, 1.9); l = g.normal(0, .25, 2); k = np.array(C) * g.uniform(.6, 1.1); x, z = math.cos(a) * d, math.sin(a) * d
        out += [tube([(x, y, z), (x + l[0] * q, y + q, z + l[1] * q)], .07, .04, 4, "glow", k * .45, cap=False), lathe([(.03, 0), (.10, .12), (.26, .30), (.30, .28), (.08, .16), (0, .15)], 6, "glow", k).move((x + l[0] * q, y + q, z + l[1] * q), rot(g.uniform(0, 360), g.uniform(-25, 25), 0))]
    return out


def press():
    """The estate Kishar walked over: a colonnaded court, the great beam press, vats, and the barrel vault of the cellar that held."""
    W = (1.02, .98, .9); out = {}; g = np.random.default_rng(8); V = []; n, rad, spring = 17, 11.6, 6.2
    for j in range(15):  # small stones in turned courses; behind them one dark skin, so no light comes through a joint
        z = -32 + j * 1.95
        for i in range(-1, n):
            a0, a1 = max(0, (i + .5 * (j % 2)) / n), min(1, (i + 1 + .5 * (j % 2)) / n)
            if a1 <= a0: continue
            m = (a0 + a1) / 2 * math.pi
            if j > 11 and .30 < m / math.pi < .86 and g.random() < .55 + .2 * (j - 12): continue
            V.append(box((a1 - a0) * math.pi * rad + .10, 1.2, 2.02, "stone", .045, np.array(W) * g.uniform(.72, 1.08)).move((math.cos(m) * rad, spring + math.sin(m) * rad, z), rot(0, 0, math.degrees(m) - 90)))
    t = np.linspace(0, math.pi, 25); V.append(quads(np.stack([np.stack([np.cos(t) * (rad + .35), spring + np.sin(t) * (rad + .35), np.full(25, z)], 1) for z in (-33, -21, -9.4)], 0), 2, 24, None, "stone").tint((.30, .30, .28)))
    out["Vault"] = V + put(wall(29, 6.6, 1.6, 3, (), .02, W), (-rad, 0, -18.4), 90) + put(wall(29, 6.6, 1.6, 4, (), .02, W), (rad, 0, -18.4), 90) + put(wall(23.5, 19, 1.4, 5, (), .10, W), (0, 0, -33.2))
    T = []  # the press
    for s in (1, -1): T.append(box(1.5, 13, 1.5, "wood_hull", .08, (.62, .55, .48)).move((s * 2.6, 6.4, 14)))
    T += [box(1.9, 1.9, 26, "wood_hull", .12, (.66, .58, .5)).move((0, 9.2, 24), rot(0, 10, 0)), box(7.4, 1.4, 1.7, "wood_hull", .06, (.6, .53, .46)).move((0, 12.6, 14)), lathe([(3.4, 0), (3.6, 1.2), (3.3, 1.2), (3.2, .5), (0, .5)], 16, "stone", W).move((0, 0, 20)), lathe([(2.6, .5), (2.7, 3.4), (0, 3.4)], 14, "wood_hull", (.6, .52, .46)).move((0, 0, 20)), lathe([(.6, 0), (.6, 9)], 8, "wood_hull", (.7, .6, .5)).move((0, 0, 35)), rock((2.6, 1.8, 2.6), 2, .12, "stone", W, 3).move((0, 1.6, 35))]
    out["Press"] = T
    C = []
    for i, (x, z) in enumerate([(-16, -2), (-16, 9), (-16, 20), (-16, 31), (20, -2), (20, 9), (20, 20), (20, 31)]): C += put(column(13 if i % 3 else 7, 1.1, i % 3 == 0, W, i), (x, 0, z))
    for i, (x, z, y) in enumerate([(-21, 26, 40), (27, 15, -70), (12, 40, 15)]): C += put([lathe([(1.0, 0), (.95, 5), (.88, 10)], 12, "stone", W, .05)], (x, 1.0, z), y, 88)
    C += [box(12, 1.6, 2.4, "stone", .08, W).move((20, 15.2, 14.5), rot(90)), box(10, 1.6, 2.4, "stone", .08, W).move((-15, .9, 14), rot(76, 6, 8))]
    out["Court"] = C
    vat = lambda: [lathe([(3.4, 0), (3.6, 3.2), (3.1, 3.2), (3.0, .8), (0, .8)], 18, "stone", np.array(W) * .95, .04)]
    out["Vats"] = put(vat(), (-28, 0, 14)) + put(vat(), (-28, 0, 24)) + put(vat(), (30, 0, 26), 0, 14, 8) + put(wall(34, 9, 1.4, 14, [(-3, 3, 0, 6.5)], .7, W), (-36, 0, 18), 90) + put(wall(30, 8, 1.4, 15, [(4, 8, 2, 5)], .8, W), (34, 0, -8), 96)
    F = []  # one of Kishar's footprints: a crushed bowl with a raised rim, four toes wide
    for k in range(30):
        t = k / 30 * 6.283; r = 21 + 3 * math.sin(t * 4); F.append(rock((g.uniform(2.6, 4.4), g.uniform(1.4, 3.2), g.uniform(2, 3.4)), 1, .4, "stone", np.array((.72, .74, .68)) * g.uniform(.85, 1.1), k).move((58 + math.cos(t) * r, .3, 34 + math.sin(t) * r * .8), rot(-math.degrees(t))))
    out["Footprint"] = F + rubble(46, ((38, 78), (18, 52)), 6, W); st = rubble(50, ((-36, 36), (-34, 44)), 7, W); out["Rubble"] = st
    L = put(spawn(3.0, 2.5, 1), (-28, 0, 14)) + put(spawn(3.0, 2.1, 2), (-28, 0, 24)) + put(spawn(3.0, 2.5, 3), (30, 0, 26), 0, 14, 8); g2 = np.random.default_rng(12)
    for _ in range(17):  # the roof of the cellar is a sky of its own: cold lights in families, one large among many small
        z0 = g2.uniform(-31, -8); a0 = g2.normal(math.pi / 2, .60); most = int(g2.integers(4, 17))
        for k in range(most):
            z = z0 + g2.normal(0, 1.1); a = a0 + g2.normal(0, .085); r = rad - .75; p = np.array((math.cos(a) * r, spring + math.sin(a) * r, z)); s = (g2.uniform(.17, .34) if k == 0 else g2.uniform(.04, .15)); d = (g2.uniform(1.2, 3.4) if k == 0 else g2.uniform(.05, 1.6) * (g2.random() < .6))
            L.append(rock((s, s * 1.25, s), 1 if k == 0 else 0, .1, "glow", np.array((.72, .95, 1.0)) * (1.15 if k == 0 else g2.uniform(.45, .9)), 1).move(p - (0, d, 0)))
            if d > .3: L.append(tube([p, p - (0, d, 0)], .02, .02, 3, "glow", (.28, .40, .42), cap=False))
    out["Living"] = L; A = []; big = np.array(W) * .92  # the colonnade of the great house behind: tall enough to be seen from the court
    for k in range(6):
        x = -45 + k * 18; hgt = (26, 26, 26, 17, 26, 9)[k]; A += put(column(hgt, 1.9, hgt < 26, big, k), (x, 0, -52))
        if k in (0, 1):
            for j in range(9): t = (j + .5) / 9 * math.pi; A.append(box(3.1, 2.3, 3.0, "stone", .08, big * g2.uniform(.85, 1.08)).move((x + 9 + math.cos(t) * 8.4, 27.6 + math.sin(t) * 8.4, -52), rot(0, 0, math.degrees(t) - 90)))
    A += [box(20, 2.6, 3.4, "stone", .1, big).move((36, 28.6, -52), rot(0, 0, -9)), box(17, 2.4, 3.2, "stone", .1, big).move((14, 1.6, -44), rot(28, 0, 11))]; out["House"] = A
    out["Silt"] = mounds(16, 10, 15, [(-28, 6), (16, 40), (-14, -14), (14, -10), (30, 14)], keep=2)
    out["Life"] = grow(out["Vault"] + C + out["Vats"], 90, 17, ("barnacle", "coral", "barnacle"), size=1.1) + grow(F, 24, 18, ("barnacle", "coral")); return out


def tollfleet():
    """Three oak merchants that lightning found: one split along her keel, one on her side, one standing on her bow. Where it struck, the sand is glass."""
    A = hulk("whiteoak", (48, 4.4, -18), rot(14, 3, -16), -2.5, .84, None, 2, [((8, 6, 6), 5), ((-5.5, 10, 4), 6.5), ((-12, 4, 24), 4)], 23)
    B = hulk("whiteoak", (-46, 6.4, 28), rot(-38, -2, 40), -2.5, .84, None, 5, [((0, 9, 0), 8), ((12, 3, -18), 5)], 21)
    C = hulk("whiteoak", (8, 0, 40), rot(105, 38, 14), -99, .84, (4, -1), 6, [((-12, 3, -20), 5)], 40)
    low = min(m.P[:, 1].min() for m in C) + 13; C = [m.move((0, -low, 0)) for m in C]; C = [m.clip(m.P[:, 1] + 2.5) for m in C]  # her bow is thirteen studs in the sand
    out = {"First": A, "Second": B, "Third": C}; G = []; g = np.random.default_rng(31)
    for x, z, h in [(26, 10, 12), (-34, -22, 15), (6, 58, 10), (18, -4, 20), (-8, -10, 8), (30, -40, 9), (-16, 12, 11), (66, 14, 7)]:
        for k in range(4): G.append(fan(h * g.uniform(.45, 1.0), np.array((1.05, 1.18, 1.25)) * g.uniform(.8, 1.1), int(g.integers(1e6)), 3, "glass", g.uniform(.16, .34)).move((x + g.normal(0, 1.4), -.2, z + g.normal(0, 1.4)), rot(g.uniform(0, 360), g.uniform(-12, 12), 0)))
        G.append(rock((h * .3, .5, h * .28), 2, .5, "glass", (.5, .56, .6), int(h)).move((x, .1, z)))
    T = []
    for x, z, h, q, seed in [(43, -14, 46, (.10, -.06), 3), (-30, -30, 34, (-.12, .10), 8), (22, 14, 27, (.05, .16), 11), (-10, 62, 30, (.1, .1), 21), (68, 34, 24, (.15, 0), 33), (-64, 6, 26, (-.1, 0), 41)]: T += put(bolt_tree(h, seed, q), (x, 0, z))
    for k in range(26):  # where it came through her deck: the planks still stand up round it
        a = k / 26 * 6.283 + g.uniform(-.1, .1); r = g.uniform(3.0, 5.2); L = g.uniform(3, 8); T.append(box(.9, .22, L, "wood_deck", .08, np.array((1.7, 1.6, 1.45)) * g.uniform(.7, 1.1)).move((44.4 + math.sin(a) * r, 11.6 + L * .30, -15 + math.cos(a) * r), rot(math.degrees(a), -g.uniform(30, 68), g.uniform(-20, 20))))
    out["StormTrees"] = T; out["StormGlass"] = G; D = []
    P, g = scatter(70, ((-60, 66), (-46, 66)), 41)
    for x, z in P: D.append(box(g.uniform(3, 9), .3, g.uniform(.7, 1.3), "wood_hull", .06, np.array((1.1, 1.05, 1.0)) * g.uniform(.7, 1.1)).move((x, g.uniform(.05, .4), z), rot(g.uniform(0, 360), g.uniform(-7, 7), g.uniform(-12, 12))))
    for x, z, a, p in [(20, 24, 30, 84), (-14, 30, -60, 80), (34, -34, 100, 74)]: D.append(lathe([(1.3, 0), (1.2, 18), (.9, 34)], 8, "wood_hull", (1.2, 1.15, 1.05)).move((x, 1.4, z), rot(a, p, 0)))
    out["Debris"] = D; out["Silt"] = mounds(20, 11, 19, [(50, 0), (-40, 40), (10, 44), (44, -36), (-52, 14)])
    out["Life"] = grow(A + B + C, 120, 23, ("barnacle", "barnacle", "weed"), 1) + garden(60, ((-70, 76), (-60, 70)), 24, 2.6, [(6, 4, 10)]); return out


def longship(L=62, B=7.5, D=6.2, shields=True, seed=0):
    out = []; n = 30; rows = 6; t = np.linspace(-1, 1, n + 1); beam = B * (1 - np.abs(t) ** 2.6) ** .75 + .25; keel = 8.5 * np.abs(t) ** 4.5
    for s in (1, -1):
        for r in range(rows):
            a0, a1 = r / rows, (r + 1.12) / rows; pts = lambda a, o: np.c_[s * (beam * np.sin(a * 1.45) ** .8 + o), keel + D * (1 - np.cos(a * 1.45)) * (1 + .5 * np.abs(t) ** 3), t * L / 2]
            out.append(quads(np.stack([pts(a0 + 1e-3, .16), pts(a1, 0)], 1), n, 1, np.stack([np.c_[t * L / 16, np.full(n + 1, r * .2)], np.c_[t * L / 16, np.full(n + 1, r * .2 + .18)]], 1), "wood_hull", False).tint((.7, .66, .6)))
    out.append(tube(np.c_[t * 0, keel - .1, t * L / 2], .5, .5, 5, "wood_hull", (.55, .5, .46)))
    for k in range(9): z = -22 + k * 5.5; out.append(box(B * 1.86, .35, 1.0, "wood_hull", .03, (.62, .58, .52)).move((0, 3.5, z)))
    for s in (1, -1):
        c = [(0, 8, s * L / 2), (0, 12, s * (L / 2 + 1.5)), (0, 15.5, s * (L / 2 + .5)), (0, 16.8, s * (L / 2 - 2)), (0, 15.6, s * (L / 2 - 3.2)), (0, 14.4, s * (L / 2 - 2.2))]; out.append(tube(c, .7, .22, 6, "wood_hull", (.66, .6, .54)))
        if shields:
            for k in range(8): out += [lathe([(1.7, 0), (1.6, .2), (.5, .3), (.45, .6), (0, .66)], 12, "wood_deck", [(.9, .5, .42), (.7, .74, .72)][k % 2]).move((s * (B * .97), 6.2, -19 + k * 5.4), rot(0, 0, -s * 84))]
    return out


def grave():
    """Longships set down side by side under the ice, crews at their benches in clear ice. Nothing here has rotted."""
    out = {"Ship": put(longship(66, 8, 6.4, True), (0, -1.6, 0))}; out["Others"] = put(longship(50, 6.5, 5.4, False, 2), (34, -2.2, 14), -14, 0, 9) + put(longship(52, 6.5, 5.6, False, 3), (-36, -2.4, -10), 12, 2, -13)
    g = np.random.default_rng(6); F = []; ICE = []
    def sitter(C):  # a cloaked shape, only a shadow inside the ice
        return [lathe([(1.0, 0), (1.05, .8), (.95, 1.9), (.7, 2.7), (.34, 3.0)], 9, "rope", C, .12), rock((.46, .55, .5), 2, .08, "rope", C).move((0, 3.4, -.12))]
    for z in (-16.5, -5.5, 11, 16.5):
        for s in (1, -1): F += put(sitter((.24, .32, .40)), (s * 3.4, 2.2, z), g.uniform(-12, 12), 6); m = rock((2.3, 3.2, 2.2), 2, .22, "ice", (1, 1, 1), int(g.integers(99)), .6).move((s * 3.4, 4.0, z)); ICE.append(m)
    for i, (x, z) in enumerate([(18, -26), (24, -30), (-20, 24), (-26, 30), (16, 38), (-14, -40)]):
        F += put(sitter((.3, .36, .4)), (x, 1.0, z), g.uniform(0, 360)); ICE.append(rock((2.6, 4.6, 2.4), 2, .3, "ice", (1, 1, 1), i, .5).move((x, 3.0, z)))
    P, g = scatter(26, ((-60, 60), (-60, 60)), 9)
    for x, z in P:
        if abs(x) < 13 and abs(z) < 38: continue
        h = g.uniform(3, 11); ICE.append(rock((h * .45, h, h * .4), 1, .45, "ice", (1, 1, 1), int(g.integers(99)), .3).move((x, h * .3, z), rot(g.uniform(0, 360), g.uniform(-16, 16), 0)))
    out["Crew"] = F; out["Ice"] = ICE; S = []
    for k in range(14): a = k / 14 * 6.283; h = g.uniform(6, 11); S.append(box(2.6, h, 1.5, "stone", .35, (.86, .92, .94)).move((math.cos(a) * 52, h / 2 - .6, math.sin(a) * 50), rot(90 - math.degrees(a), g.normal(0, 5), g.normal(0, 5))))
    out["Stones"] = S; out["Snow"] = [m.tint((1.35, 1.42, 1.45)) for m in mounds(22, 14, 44, [(20, 0), (-20, 10), (0, 44), (0, -44), (40, -20), (-40, 30)], (.9, 2.6), "silt", 2)]; return out


def offering():
    """A stepped floor where everything was given: rings of coin, a causeway of pillars, a domed shrine that still holds its air."""
    W = (.86, .9, .96); out = {}; g = np.random.default_rng(15); R = []
    for r, y in ((34, .35), (27, .7), (20, 1.05)):
        n = int(r * 1.5)
        for k in range(n): a = (k + .5) / n * 6.283; R.append(box(4.0, .8, 7.6, "stone", .06, np.array(W) * g.uniform(.8, 1.08)).move((math.sin(a) * (r - 3.4), y - .35, math.cos(a) * (r - 3.4)), rot(math.degrees(a))))
    R.append(lathe([(0, .9), (17, .9), (17.2, .4)], 28, "stone", np.array(W) * .82)); out["Rings"] = R; C = []
    for k in range(6):
        for s in (1, -1): C += put(column([15, 6, 17, 12, 7, 18][(k + (s > 0) * 2) % 6], 1.5, (k + (s > 0)) % 3 == 1, W, k), (s * 14, 0, 36 + k * 11))
    C += put(column(6.4, 2.2, False, W), (40, 0, -44)); out["Pillars"] = C + [box(9, .5, 9.6, "stone", .1, np.array(W) * g.uniform(.75, 1.0)).move((g.normal(0, .3), .05, 38 + k * 10), rot(g.normal(0, 3), g.normal(0, 1.5), g.normal(0, 1.5))) for k in range(7)]
    D = [box(26, 2.0, 22, "stone", .1, W).move((0, 1, -62)), box(20, 2.0, 17, "stone", .1, W).move((0, 3, -63)), box(8, 2.0, 6, "stone", .08, W).move((0, 5, -62))]
    for k in range(8):
        a = (k + .5) / 8 * 6.283
        D += put(column(10, 1.0, False, W, k), (math.sin(a) * 9, 4, -62 + math.cos(a) * 9))
    for j in range(5):
        p0, p1 = j / 5 * 1.45, (j + 1) / 5 * 1.45; n = 18 - 3 * j
        for k in range(n): a = (k + .5 * (j % 2)) / n * 6.283; m = (p0 + p1) / 2; D.append(box(2 * math.pi * 10.4 * math.cos(m) / n * 1.05, 3.3, 1.3, "stone", .06, np.array(W) * g.uniform(.82, 1.06)).move((math.sin(a) * 10.4 * math.cos(m), 16.4 + 10.4 * math.sin(m), -62 + math.cos(a) * 10.4 * math.cos(m)), rot(math.degrees(a), -math.degrees(m), 0)))
    H = (.98, 1.0, 1.04); out["Hands"] = put(giant_hand(1, 61, H), (13.4, 0, -84), -9) + put(giant_hand(-1, 71, H), (-13.4, 0, -84), 9); N = []
    for k in range(9):
        for s in (1, -1): N += put(prow(g.uniform(11, 21), k * 2 + (s > 0), np.array((1.5, 1.45, 1.35)) * g.uniform(.8, 1.1)), (s * (24 + g.uniform(0, 9)), 0, 34 + k * 8.5 + g.uniform(-2, 2)), s * -26 + g.uniform(-14, 14), g.uniform(-4, 9), g.uniform(-7, 7))
    out["Prows"] = N; Q = []
    for k in range(13):
        for s in (1, -1): Q += skylight((s * (5.4 + g.normal(0, .2)), .35, 34 + k * 5.4), k)
    for k in range(16): a = k / 16 * 6.283 + .1; Q += skylight((math.sin(a) * 18.4, 1.45, math.cos(a) * 18.4), k)
    for k in range(9): Q += skylight((-10 + k * 2.5, 2.0, -52.4), k, .5) + skylight((-7 + k * 1.75, 4.0, -55.6), k, .4)
    out["Lamps"] = Q; D.append(lathe([(10.0, 15.2), (11.4, 15.2), (11.4, 16.6), (10.0, 16.6), (10.0, 15.2)], 24, "stone", W).move((0, 0, -62))); D.append(lathe([(2.4, 0), (1.6, 1.2), (0, 1.6)], 10, "stone", W).move((0, 26.3, -62))); out["Shrine"] = D
    S = []
    for x, z, y in [(-22, 0, -90), (22, 0, 90), (-11, 26, -23), (11, 26, 23)]: S += put(devotee(True, "stone", (1.12, 1.12, 1.14)), (x, .8, z), y)
    out["Praying"] = S; O = []
    for i in range(260): a, r = g.uniform(0, 6.283), 17 * math.sqrt(g.random()); O.append(lathe([(0, 0), (.34, 0), (.34, .1), (0, .1)], 6, "silver", np.array((1, .9, .66)) * g.uniform(.6, 1.1)).move((math.cos(a) * r, .93, math.sin(a) * r), rot(g.uniform(0, 360), g.uniform(-14, 14), g.uniform(-14, 14))))
    for i in range(26):  # their points can't stand on stone: most lie, some lean in a hollow of silt
        a, r, big = g.uniform(0, 6.283), g.uniform(17, 31), g.uniform(.8, 1.4); C2 = np.array((.9, .92, .98)) * g.uniform(.7, 1.05); x, z = math.cos(a) * r, math.sin(a) * r
        if i % 3: O.append(amphora(big, C2).move((x, .8 + .72 * big, z), rot(g.uniform(0, 360), g.uniform(94, 99), 0)))
        else: O.append(amphora(big, C2).move((x, .8 - .62 * big, z), rot(g.uniform(0, 360), g.uniform(20, 34), 0))); O.append(rock((1.5 * big, .55 * big, 1.4 * big), 2, .25, "silt", (1, 1, 1), i, .3).move((x, .78, z)))
    for i in range(40): a, r = g.uniform(0, 6.283), g.uniform(20, 33); O += put([m.move(scale=1.1) for m in FINDS["name"]()][:1] + [box(.5, .74, .09, "bone", .03, (1.2, 1.2, 1.15)).move((.3, .9, -.17))], (math.cos(a) * r, .7, math.sin(a) * r), g.uniform(0, 360))
    out["Given"] = O; out["Silt"] = mounds(18, 14, 25, [(38, 0), (-38, 10), (0, -84), (30, -30), (-30, -36), (-20, 70)], keep=3)
    out["Life"] = grow(C + D, 60, 27, ("coral", "barnacle", "barnacle"), size=1.2) + grow(R, 20, 28, ("coral",)); return out



def den(x, z, seed):
    """An eel's burrow: a dark throat in the sand between leaning stones. The body comes up through it, so its depth needs no room in the wreck."""
    g = np.random.default_rng(seed); out = [lathe([(1.25, .22), (1.05, .05), (.7, -.5), (0, -1.2)], 12, "stone", (.10, .11, .12)).move((x, 0, z))]
    for k in range(7):
        a = k / 7 * 6.283 + g.uniform(-.2, .2); s = g.uniform(.8, 1.5); out.append(rock((s, s * g.uniform(.7, 1.5), s * .9), 2, .38, "stone", (.74, .78, .74), int(g.integers(99)), .3).move((x + math.cos(a) * (1.35 + s * .42), .15, z + math.sin(a) * (1.35 + s * .42)), rot(g.uniform(0, 360), g.uniform(-14, 14), 0)))
    return out + [fan(1.9, (.62, .40, .50), seed, 3, "coral", .5).move((x + 2.3, .5, z - 1.2), rot(40)), rock((1.2, .5, 1.0), 1, .3, "silt").move((x - 2.6, 0, z + 1.4))]


DENS = {"Street": [(24, -14)], "Barge": [(-13, 2)], "Gardens": [(40, 52), (-46, -30)], "Jaeger": [(15, -4), (-17, 25)], "Press": [(-28, -8)], "TollFleet": [(30, -26)]}  # DiveSites.eels
SITES = {"Street": street, "Barge": barge, "Jaeger": jaeger, "Gardens": gardens, "Press": press, "TollFleet": tollfleet, "Grave": grave, "Offering": offering}
