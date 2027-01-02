#!/usr/bin/env python3
"""Planting plan for one stretch of the Old War Wood: the pattern for all six woods.

    python wood_stretch.py <near.json> <plan.json>
near.json = what already stands there: [[name, x, y, z, sizeX, sizeY, sizeZ], ...] read from the saved playtest file.
The plan is a baked list: the drawing and the installer read the same one. Dense by the path, simple behind it.
"""
import json, math, random, sys

# the middle of the new winding path, from the leaning stones to past the shield oak (map thread: OldWarWoodPath.lua, every second point)
WAY = [(-6790.0, -2202.7), (-6798.9, -2194.6), (-6806.6, -2185.3), (-6814.0, -2175.5), (-6822.6, -2167.1), (-6831.8, -2159.3), (-6841.9, -2152.7), (-6851.9, -2145.9), (-6861.1, -2138.2), (-6870.2, -2130.4), (-6879.3, -2122.5), (-6888.4, -2114.7), (-6897.4, -2106.8), (-6906.4, -2098.8), (-6915.4, -2090.9), (-6924.3, -2082.9), (-6933.2, -2074.8), (-6942.0, -2066.7), (-6950.9, -2058.6), (-6959.7, -2050.4), (-6968.6, -2042.4), (-6977.5, -2034.3), (-6986.4, -2026.3), (-6995.4, -2018.3), (-7004.5, -2010.5), (-7013.7, -2002.8), (-7022.8, -1995.0), (-7032.1, -1987.4), (-7041.5, -1980.0), (-7050.9, -1972.6), (-7055.6, -1968.8)]
SIZE = dict(ForestOak1=(27, 29, 32), ForestOak2=(40, 41, 29), ForestOak3=(34, 47, 46), ForestOak4=(26, 25, 27), ForestOak5=(34, 47, 34), ForestOak6=(24, 27, 26), ForestOak7=(28, 35, 31), Birch=(21.2, 42.1, 17.6), BigBirch=(35.8, 70.8, 29.6), BigOak1=(69.6, 95.6, 82.5),
            FallenLog=(32.7, 10.6, 8.1), Stump1=(5.3, 3.7, 5.3), Bush=(10, 5.3, 6.7), Fern=(5.4, 1.8, 5.5), Thicket=(21.2, 7, 10.5), MossRock=(11.6, 5.6, 8.9), BankStone=(2.9, 1.4, 2.2), Litter0=(20.6, .5, 10.5), Litter1=(18.7, .5, 10.7), Litter2=(14.3, .5, 11.8), Drift0=(14.4, 2, 7.5),
            Drift1=(13.4, 2, 7.2), MossPad0=(4.8, 1, 3.2), MossPad1=(3.8, 1, 3.3), PathRoot0=(12, 1.6, 5.5), PathRoot1=(12, 1.6, 6), Caps1=(5.3, 1.6, 2.9), Caps2=(4.9, 1.7, 2.9))
LEN = [math.dist(a, b) for a, b in zip(WAY, WAY[1:])]
LONG = sum(LEN)


def at(s, d=0.0):  # s studs along the path, d to its left (+) or right (-)
    i = 0
    while i < len(LEN) - 1 and s > LEN[i]: s -= LEN[i]; i += 1
    (ax, az), (bx, bz) = WAY[i], WAY[i + 1]; ux, uz = (bx - ax) / LEN[i], (bz - az) / LEN[i]
    return ax + ux * s + uz * d, az + uz * s - ux * d


def off(x, z):  # the way back: (s, d)
    best = None; run = 0
    for (a, b), l in zip(zip(WAY, WAY[1:]), LEN):
        ux, uz = (b[0] - a[0]) / l, (b[1] - a[1]) / l; t = (x - a[0]) * ux + (z - a[1]) * uz; c = min(max(t, 0), l)
        q = math.hypot(x - a[0] - ux * c, z - a[1] - uz * c)
        if best is None or q < best[0]: best = (q, run + t, (x - a[0]) * uz - (z - a[1]) * ux)
        run += l
    return best[1], best[2]


def plan(near):
    r = random.Random(3112); rows = []; trunks = []; low = []
    for n, x, y, z, a, b, c in near:
        if n in ("Trunk", "Birch", "BigBirch", "WarTree0", "WarTree1", "WarTree2", "LeanStone0"): trunks.append((x, z, 11 if n != "LeanStone0" else 6))
        elif n in ("LaidArms", "NestHelmet", "MossRock", "Bush", "Thicket") or n.startswith("Bend"): low.append((x, z, 6))
    # the glade: one gap in the wood, on the sunny side, that draws the eye on
    gs, gd, gr = 205, 46, 30

    def add(folder, kind, s, d, k, yaw=None, lean=0.0, to=0.0, solid=0.0, tint=1.0, lay=False):
        x, z = at(s, d)
        rows.append(dict(f=folder, k=kind, x=round(x, 1), z=round(z, 1), s=round(k, 2), yaw=round(r.uniform(0, math.tau) if yaw is None else yaw, 2), lean=round(lean, 2), to=round(to, 2), solid=round(solid, 1), tint=round(tint, 2), h=round(SIZE.get(kind, (0, 0, 0))[1] * k, 2), lay=lay, along=round(s, 1), side=round(d, 1)))

    # every find is seen from the path some 40 studs before it: nothing leafy stands in that line
    FINDS = [(292, 20), (207, 8), (122, -8), (152, -10), (266, -10), (96, 12)]

    def hides(s, d):
        for fs, fd in FINDS:
            t = (s - fs + 42) / 42
            if 0 < t < 1.04 and abs(d - fd * t) < 7.5 and (d > 0) == (fd > 0): return True
        return False

    def free(s, d, q, lows=False):
        x, z = at(s, d)
        return all(math.hypot(x - a, z - b) > c + q for a, b, c in trunks + (low if lows else []))

    def tree(kind, s, d, k, **o):
        x, z = at(s, d); trunks.append((x, z, 5 + 6 * k if kind != "Birch" else 3)); add("Wood" if kind.startswith("Forest") else "Look", kind, s, d, k, **o)

    # 1 landmark things, one to find in each view
    tree("Birch", 96, 12.5, 1.05, yaw=.4, lean=.5, to=-1, solid=1.6)                   # the bent birch that leans over the path
    for i, (a, b, k) in enumerate([(0, 0, 1.5), (.7, 1.2, 1.25), (-.8, 1.0, 1.1), (.1, .4, 1.0)]): add("Look", "BankStone", 152 + a, -10 + b, k, yaw=i * 1.3)  # foot of the cairn
    for i, (k, h) in enumerate([(1.05, 1.5), (.8, 2.7), (.6, 3.6), (.4, 4.3)]): add("Look", "BankStone", 152, -9.4, k, yaw=i * 2.1); rows[-1]["up"] = h
    low.append((*at(152, -9.5), 7))
    # 2 the great oaks right at the path: every 27 to 34 studs, the two sides out of step, so the crowns meet overhead
    for side, s in ((1, 24), (-1, 40)):
        while s < LONG - 8:
            d = side * r.uniform(12.5, 17); kind = r.choice(["ForestOak3", "ForestOak5", "ForestOak2"])
            if free(s, d, 5) and not (side > 0 and abs(s - gs) < 16): tree(kind, s, d, r.uniform(1.3, 1.65) if kind != "ForestOak2" else r.uniform(1.45, 1.7), solid=4.4, tint=r.uniform(.86, 1.02))
            s += r.uniform(27, 34)
    # leaning old ones, caught by their neighbours
    for s, d, w in ((82, 27, 1), (168, -28, -1), (238, -31, 1)):
        if free(s, d, 2): tree("ForestOak5", s, d, 1.0, lean=.38, to=w, solid=0, tint=.85)
    # 3 to 4: three rows behind them, simpler and simpler; the last is only a wall of trunks in the mist
    for lo, hi, n, kinds, a, b in ((26, 44, 29, ("ForestOak1", "ForestOak7", "ForestOak5"), 1.5, 2.0), (46, 72, 36, ("ForestOak7", "ForestOak4", "ForestOak2"), 1.5, 2.0), (74, 110, 40, ("ForestOak1", "ForestOak5"), 1.6, 2.1)):
        for _ in range(n):
            for _ in range(60):
                s, d = r.uniform(-25, LONG + 75), r.choice((-1, 1)) * r.uniform(lo, hi)
                if math.hypot(s - gs, d - gd) > gr and free(s, d, 6):
                    k = r.choice(kinds); tree(k, s, d, r.uniform(a, b) * (.82 if k == "ForestOak5" or k == "ForestOak2" else 1), solid=4 if hi < 50 else 0, tint=r.uniform(.8, 1)); break
    # 5 the young ones between them, reaching for light: birches and slim oaks, some of them leaning
    for i in range(46):
        for _ in range(60):
            s, d = r.uniform(4, LONG - 4), r.choice((-1, 1)) * (9.5 + 34 * r.random() ** 1.3)
            if i % 3 == 0 and abs(d) < 19: continue  # a young oak is a ball of leaves: never in a player's face
            if not hides(s, d) and free(s, d, 1.5) and all(math.hypot(at(s, d)[0] - a, at(s, d)[1] - b) > c for a, b, c in low):
                if i % 3: tree("Birch", s, d, r.uniform(.24, .62), lean=r.uniform(0, .2), to=r.uniform(-1, 1), solid=0)
                else: tree("ForestOak6", s, d, r.uniform(.3, .62), lean=r.uniform(0, .1), to=r.uniform(-1, 1), tint=r.uniform(.95, 1.1))
                break
    # 6 the fallen and the leaning
    for s, d, k, yaw in ((64, -22, .85, .35), (128, 24, 1.0, -.5), (178, -20, .8, .3), (238, 30, 1.05, .9), (300, -27, .9, 1.9)):
        add("Look", "FallenLog", s, d, k, yaw=yaw, solid=9, lay=True); low.append((*at(s, d), 8)); a = r.uniform(0, 6)
        for i in range(3): add("Plants", ("Caps1", "Caps2", "Fern")[i], s + math.cos(a + i * 2) * 7, d + math.sin(a + i * 2) * 5, r.uniform(.7, 1.1))
        add("Look", "Stump1", s + math.cos(yaw) * 20 * k, d + math.sin(yaw) * 20 * k, r.uniform(1.1, 1.7))
    # 7 at the foot of every trunk near the path: moss, roots, drifted leaves, a fern in the angle
    feet = [q for q in rows if q["k"].startswith("ForestOak") and abs(q["side"]) < 46 and q["s"] > 1]
    for q in feet:
        n = abs(q["side"]) < 24
        for i in range(5 if n else 2):
            a = r.uniform(0, math.tau); w = 4.5 * q["s"] * r.uniform(.9, 1.5); kind = r.choice(["MossPad0", "MossPad1", "Fern", "Fern", "Bush"] if n else ["Fern", "Bush"])
            s, d = q["along"] + math.cos(a) * w, q["side"] + math.sin(a) * w
            if abs(d) > 7.5: add("Plants", kind, s, d, r.uniform(.8, 1.3) if kind != "Bush" else r.uniform(.45, .8), lay=kind.startswith("Moss"))
        if n: add("Plants", r.choice(["Drift0", "Drift1"]), q["along"] + r.uniform(-4, 4), q["side"] + 5.5 * (1 if q["side"] > 0 else -1), r.uniform(.7, 1))
    # 8 the layer at a player's height: bushes and thickets in groups, closed on the shade side, open now and then
    for i in range(34):
        for _ in range(50):
            s, side = r.uniform(0, LONG), r.choice((-1, 1)); d = side * (11 + 32 * r.random() ** 1.2)
            if not hides(s, d) and free(s, d, -2, True) and math.hypot(s - gs, d - gd) > gr * .8:
                if i % 3 == 0: add("Plants", "Thicket", s, d, r.uniform(.6, .95)); low.append((*at(s, d), 7))
                for _ in range(r.randint(1, 3)): add("Plants", "Bush", s + r.uniform(-6, 6), max(8.5, abs(d + r.uniform(-4, 4))) * side, r.uniform(.6, 1.35))
                low.append((*at(s, d), 5)); break
    # far underwood: a dark hem between the trunks, so no bare horizon shows below the crowns
    for i in range(44): add("Plants", "Thicket" if i % 3 else "Bush", r.uniform(-30, LONG + 90), r.choice((-1, 1)) * r.uniform(50, 118), r.uniform(1.0, 1.5) if i % 3 else r.uniform(1.4, 2.1))
    for i in range(7): add("Plants", "Thicket", LONG + 95 + r.uniform(-12, 12), (i - 3) * 17 + r.uniform(-4, 4), r.uniform(1.1, 1.5))
    # 9 stones, leaves on the floor, ferns in sweeps
    for i in range(16):
        s, d = r.uniform(5, LONG - 5), r.choice((-1, 1)) * r.uniform(9, 40)
        if free(s, d, -4, True): add("Look", "MossRock", s, d, r.uniform(.3, .9), lay=True); add("Plants", "Fern", s + 3, d + 3, r.uniform(.8, 1.2))
    for i in range(38):
        s, d = r.uniform(0, LONG), r.choice((-1, 1)) * r.uniform(8, 46); add("Plants", r.choice(["Litter0", "Litter1", "Litter2"]), s, d, r.uniform(.6, 1), lay=True)
    for i in range(20):
        s, d = r.uniform(4, LONG - 4), r.choice((-1, 1)) * r.uniform(10, 38)
        for _ in range(r.randint(3, 6)): add("Plants", "Fern", s + r.gauss(0, 5), max(7.5, abs(d + r.gauss(0, 4))) * (1 if d > 0 else -1), r.uniform(.8, 1.7))
    for i in range(12): add("Plants", "Fern", 292 + r.uniform(-17, 9), 9.5 + r.uniform(0, 4), r.uniform(.9, 1.6))  # round the shield oak
    for s, d, k in ((52, 7, .8), (118, -7, .9), (171, 6.5, .7), (229, -6.5, .9), (290, 7, .8)): add("Plants", "PathRoot0", s, d, k, lay=True)
    # 10 light falling through the holes in the crowns (copies of the wood's own Sunbeam)
    for s, d in ((46, 9), (66, -3), (92, 14), (118, -9), (160, 6), (205, 14), (212, 44), (276, -4), (286, 11), (318, -5)): add("Light", "Sunbeam", s, d, 1)
    def clear(q):  # nothing solid within 6 studs of the middle: horses pass here
        k, s = q["k"], q["s"]; d = abs(off(q["x"], q["z"])[1])
        if k == "Sunbeam": return True
        if k == "FallenLog": return min(abs(off(*at(q["along"] + math.cos(q["yaw"]) * w * 16 * s, q["side"] + math.sin(q["yaw"]) * w * 16 * s))[1]) for w in (-1, -.5, 0, .5, 1)) > 6.5 + 3 * s
        return d > (6.5 + 5 * s if k == "MossRock" else 6.5 + 1.5 * s if k in ("BankStone", "Stump1") else 7 + 3 * s if k == "Bush" else 7 + 8 * s if k == "Thicket" else 8.5 if k == "Birch" or k.startswith("Forest") else 5)
    return [q for q in rows if clear(q) and not (q["k"] in ("Bush", "Thicket") and hides(q["along"], q["side"]))]


if __name__ == "__main__":
    near = json.load(open(sys.argv[1])); rows = plan(near); json.dump(rows, open(sys.argv[2], "w"))
    import collections
    c = collections.Counter(q["k"] for q in rows); print(len(rows), "pieces over", round(LONG), "studs;", dict(c.most_common()))
    for w in (0, 20, 46, 74): print("trunks beyond", w, sum(1 for q in rows if q["solid"] or q["k"].startswith("Forest") if abs(q["side"]) >= w))
