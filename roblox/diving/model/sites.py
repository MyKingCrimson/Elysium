"""The eight dive sites. Every maker returns {part name: [Mesh]} in the site's own space (y = 0 is its floor) and stands where DiveSites.lua puts finds, air and eels."""
import math, os
import numpy as np
from finds import FINDS, amphora, cask
from kit import Mesh, box, fan, join, lathe, load, noise, quads, ribbon, rng, rock, rot, scatter, tube, tuft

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
    g = np.random.default_rng(seed); out = []
    for i in range(n):
        x, z = near[i % len(near)] if len(near) else (0, 0); a = g.uniform(0, 6.283); d = keep + g.uniform(0, r); s = g.uniform(5, 12)
        m = rock((s, g.uniform(*h), s * g.uniform(.5, .9)), 2, .3, mat, None, int(g.integers(99))).move((x + math.cos(a) * d, -.25, z + math.sin(a) * d), rot(g.uniform(0, 360))); out.append(m.clip(m.P[:, 1] + .7))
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


def hulk(name, at, R, floor_cut=-3, scale=1.0, z=None, seed=1, holes_=(), top=30, tint=(.84, .9, .82)):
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


def gardens():
    """Heads of coral in ordered rings on pale sand, and the merfolk's counting stones between them."""
    g = np.random.default_rng(12); out = {}; heads = []; fans = []
    spots = [(30, 48, 4), (-12, -52, 6), (62, 10, 3), (34, 40, 4), (-46, -30, 3), (0, -34, 10), (-36, 6, 8), (52, -12, 7), (24, 26, 5), (-20, 54, 9), (78, 40, 12), (-84, 20, 13), (-60, -58, 9), (40, -66, 11), (6, 76, 8), (-70, 60, 7), (84, -40, 9), (0, -88, 12), (-34, -78, 6)]
    for i, (x, z, h) in enumerate(spots):
        c = np.array(CORAL[i % 5]); r = max(3.4, h * .8)
        heads.append(rock((r, h * .62, r), 3 if h > 9 else 2, .3, "coral", c, i, .55).move((x, h * .40, z), rot(i * 40)))
        for k in range(5): a = k * 1.3 + i; q = r * g.uniform(.3, .55); heads.append(rock((q, q * .8, q), 1, .35, "coral", CORAL[(i + k) % 5], i + k, .6).move((x + math.cos(a) * r, q * .4, z + math.sin(a) * r)))
        for k in range(5): a = g.uniform(0, 6.283); fans.append(fan(g.uniform(2.6, 5.4), CORAL[(i + k) % 5], i * 10 + k, 3, "coral", g.uniform(.4, .75)).move((x + math.cos(a) * r * .75, h * .5, z + math.sin(a) * r * .75), rot(g.uniform(0, 360))))
        for k in range(3):  # tables on a foot
            a = g.uniform(0, 6.283); w = g.uniform(2.4, 4.6); y = g.uniform(1.8, 3.6); d = r + w * .7; heads.append(lathe([(.5, -.4), (.4, y * .6), (w * .5, y * .86), (w, y), (w * 1.02, y + .22), (w * .5, y + .16), (0, y + .1)], 14, "coral", CORAL[(i + 2 * k) % 5], .22).move((x + math.cos(a) * d, 0, z + math.sin(a) * d)))
    k3 = np.random.default_rng(77)
    for a0, a1, R in ((.3, 1.5, 58), (2.3, 3.6, 60), (4.2, 5.3, 56), (1.7, 2.1, 34), (5.6, 6.1, 32)):  # reef walls, open towards the middle
        for a in np.arange(a0, a1, 5.5 / R):
            r = g.uniform(3.4, 5.6); q = R + g.normal(0, 2.2); h = g.uniform(.8, 1.7); x, z = math.cos(a) * q, math.sin(a) * q
            heads.append(rock((r, r * h, r), 3 if k3.random() < .4 else 2, .7, "stone", np.array((.98, .90, .78)) * g.uniform(.75, 1.05), int(g.integers(99)), .6, .11).move((x, r * h * .45, z), rot(g.uniform(0, 360))))
            heads.append(rock((r * .5, r * .45, r * .5), 1, .3, "coral", CORAL[g.integers(5)], int(g.integers(99)), .6).move((x + g.normal(0, 2), r * h * 1.15, z + g.normal(0, 2))))
            for _ in range(3): b = g.uniform(0, 6.283); heads.append(rock((r * .3, r * .24, r * .3), 1, .3, "coral", CORAL[g.integers(5)], int(g.integers(99)), .6).move((x + math.cos(b) * r * .85, r * h * g.uniform(.2, .8), z + math.sin(b) * r * .85)))
            if g.random() < .95: fans.append(fan(g.uniform(3.4, 6.2), CORAL[g.integers(5)], int(g.integers(1e6)), 3, "coral", g.uniform(.3, .7)).move((x, r * h * .9, z), rot(g.uniform(0, 360))))
            if g.random() < .8: fans.append(tuft(9, g.uniform(2.5, 4.4), .7, .55, CORAL[g.integers(5)], (0, 0), int(g.integers(1e6)), 3).move((x + g.normal(0, 3), r * h * .5, z + g.normal(0, 3))))
    out["Coral"] = heads; out["Fans"] = fans; S = []
    for R, n in ((20, 9), (44, 15), (74, 22)):
        for k in range(n):
            a = k / n * 6.283 + R; h = 2.2 + 1.5 * (k % 3 == 0); S.append(box(1.3, h, .8, "stone", .12, (1.05, 1.05, 1.0)).move((math.cos(a) * R, h / 2 - .2, math.sin(a) * R), rot(90 - math.degrees(a), g.normal(0, 5), g.normal(0, 5)))); S.append(rock(.42, 1, .1, "shell", (1.2, 1.18, 1.12)).move((math.cos(a) * R, h + .1, math.sin(a) * R)))
            for j in range(3): S.append(box(.7, .08, .06, "shell", 0, (1.1, 1.1, 1.05)).move((math.cos(a) * (R - .46), h * .75 - j * .3, math.sin(a) * (R - .46)), rot(90 - math.degrees(a))))
    out["CountingStones"] = S
    out["Life"] = garden(120, ((-90, 90), (-90, 90)), 21, 2.4, [(0, 0, 14)]) + grow(S, 20, 6, size=.7); return out


def press():
    """The estate Kishar walked over: a colonnaded court, the great beam press, vats, and the barrel vault of the cellar that held."""
    W = (1.02, .98, .9); out = {}; g = np.random.default_rng(8); a = np.linspace(0, math.pi, 9); V = []
    for j in range(8):
        z = -31 + j * 3.4
        for i in range(8):
            m = (a[i] + a[i + 1]) / 2
            if j > 5 and 2 < i < 7 and g.random() < .7: continue
            V.append(box(4.0, 1.4, 3.3, "stone", .07, np.array(W) * g.uniform(.8, 1.05)).move((math.cos(m) * 9.4, 5 + math.sin(m) * 9.4, z), rot(0, 0, math.degrees(m) - 90)))
    out["Vault"] = V + put(wall(27, 5.2, 1.6, 3, (), .02, W), (-9.4, 0, -19), 90) + put(wall(27, 5.2, 1.6, 4, (), .02, W), (9.4, 0, -19), 90) + put(wall(19, 13, 1.4, 5, (), .12, W), (0, 0, -32.6))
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
    out["Silt"] = mounds(16, 10, 15, [(-28, 6), (16, 40), (-14, -14), (14, -10), (30, 14)], keep=2)
    out["Life"] = grow(out["Vault"] + C + out["Vats"], 90, 17, ("barnacle", "coral", "barnacle"), size=1.1) + grow(F, 24, 18, ("barnacle", "coral")); return out


def tollfleet():
    """Three oak merchants that lightning found: one split along her keel, one on her side, one standing on her bow. Where it struck, the sand is glass."""
    A = hulk("whiteoak", (48, 4.4, -18), rot(14, 3, -16), -2.5, .84, None, 2, [((8, 6, 6), 5), ((0, 10, -10), 6), ((-12, 4, 24), 4)], 23)
    B = hulk("whiteoak", (-46, 6.4, 28), rot(-38, -2, 40), -2.5, .84, None, 5, [((0, 9, 0), 8), ((12, 3, -18), 5)], 21)
    C = hulk("whiteoak", (8, 0, 40), rot(105, 38, 14), -99, .84, (4, -1), 6, [((-12, 3, -20), 5)], 40)
    low = min(m.P[:, 1].min() for m in C) + 13; C = [m.move((0, -low, 0)) for m in C]; C = [m.clip(m.P[:, 1] + 2.5) for m in C]  # her bow is thirteen studs in the sand
    out = {"First": A, "Second": B, "Third": C}; G = []; g = np.random.default_rng(31)
    for x, z, h in [(26, 10, 12), (-34, -22, 15), (6, 58, 10), (18, -4, 20), (-8, -10, 8), (30, -40, 9), (-16, 12, 11), (66, 14, 7)]:
        for k in range(4): G.append(fan(h * g.uniform(.45, 1.0), np.array((1.05, 1.18, 1.25)) * g.uniform(.8, 1.1), int(g.integers(1e6)), 3, "glass", g.uniform(.16, .34)).move((x + g.normal(0, 1.4), -.2, z + g.normal(0, 1.4)), rot(g.uniform(0, 360), g.uniform(-12, 12), 0)))
        G.append(rock((h * .3, .5, h * .28), 2, .5, "glass", (.5, .56, .6), int(h)).move((x, .1, z)))
    out["StormGlass"] = G; D = []
    P, g = scatter(70, ((-60, 66), (-46, 66)), 41)
    for x, z in P: D.append(box(g.uniform(3, 9), .3, g.uniform(.7, 1.3), "wood_hull", .06, np.array((.46, .44, .42)) * g.uniform(.7, 1.1)).move((x, g.uniform(.05, .4), z), rot(g.uniform(0, 360), g.uniform(-7, 7), g.uniform(-12, 12))))
    for x, z, a, p in [(20, 24, 30, 84), (-14, 30, -60, 80), (34, -34, 100, 74)]: D.append(lathe([(1.3, 0), (1.2, 18), (.9, 34)], 8, "wood_hull", (.5, .48, .45)).move((x, 1.4, z), rot(a, p, 0)))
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
        return [lathe([(1.0, 0), (1.05, .8), (.95, 1.9), (.7, 2.7), (.34, 3.0)], 9, "canvas", C, .12), rock((.46, .55, .5), 2, .08, "canvas", C).move((0, 3.4, -.12))]
    for z in (-16.5, -5.5, 11, 16.5):
        for s in (1, -1): F += put(sitter((.32, .38, .42)), (s * 3.4, 2.2, z), g.uniform(-12, 12), 6); m = rock((2.3, 3.2, 2.2), 2, .22, "ice", (1, 1, 1), int(g.integers(99)), .6).move((s * 3.4, 4.0, z)); ICE.append(m)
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
    D.append(lathe([(10.0, 15.2), (11.4, 15.2), (11.4, 16.6), (10.0, 16.6), (10.0, 15.2)], 24, "stone", W).move((0, 0, -62))); D.append(lathe([(2.4, 0), (1.6, 1.2), (0, 1.6)], 10, "stone", W).move((0, 26.3, -62))); out["Shrine"] = D
    S = []
    for x, z, y in [(-22, 0, 90), (22, 0, -90), (-11, 26, 160), (11, 26, -160)]: S += put([m.move(scale=2.6) for m in FINDS["idol"]()], (x, .9, z), y)
    S = [Mesh(m.P, m.N, m.U, m.C * 1.35, "stone" if m.mat in ("lapis", "silver") else m.mat) for m in S]; out["Praying"] = S; O = []
    for i in range(260): a, r = g.uniform(0, 6.283), 17 * math.sqrt(g.random()); O.append(lathe([(0, 0), (.34, 0), (.34, .1), (0, .1)], 6, "silver", np.array((1, .9, .66)) * g.uniform(.6, 1.1)).move((math.cos(a) * r, .93, math.sin(a) * r), rot(g.uniform(0, 360), g.uniform(-14, 14), g.uniform(-14, 14))))
    for i in range(26): a, r = g.uniform(0, 6.283), g.uniform(17, 31); O.append(amphora(g.uniform(.8, 1.4), np.array((.9, .92, .98)) * g.uniform(.7, 1.05)).move((math.cos(a) * r, .8, math.sin(a) * r), rot(g.uniform(0, 360), 84 if i % 3 == 0 else g.uniform(-5, 5), 0)))
    for i in range(40): a, r = g.uniform(0, 6.283), g.uniform(20, 33); O += put([m.move(scale=1.1) for m in FINDS["name"]()][:1] + [box(.5, .74, .09, "bone", .03, (1.2, 1.2, 1.15)).move((.3, .9, -.17))], (math.cos(a) * r, .7, math.sin(a) * r), g.uniform(0, 360))
    out["Given"] = O; out["Silt"] = mounds(18, 14, 25, [(38, 0), (-38, 10), (0, -84), (30, -30), (-30, -36), (-20, 70)], keep=3)
    out["Life"] = grow(C + D, 60, 27, ("coral", "barnacle", "barnacle"), size=1.2) + grow(R, 20, 28, ("coral",)); return out


SITES = {"Street": street, "Barge": barge, "Jaeger": jaeger, "Gardens": gardens, "Press": press, "TollFleet": tollfleet, "Grave": grave, "Offering": offering}
