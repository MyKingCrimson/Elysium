#!/usr/bin/env python3
"""Map-scale preview of how the biome grass blends across the remade world.

    python3 roblox/tools/grass/crossing.py <heightplan.json> <out_dir>

Writes:
  world-blend.jpg   top-down map of the expected grass colour everywhere (sea blue, bare rock/snow grey),
                    with the walk routes drawn on it
  walk-<name>.jpg   a walk across biome borders: the same 28 x 28 stud patch of grass rendered every few
                    hundred studs along a route on the real map (heights, rivers and region palettes)

Ports GrassBiomes.sample (regions, height, rivers, ground kind) and the map builder's ground facets
(lowpoly-build: 90-stud facets, grass / earth / upland / rock / snow / sand by height and noise).
Forests are not in the height plan, so the forest set only shows where a route passes a forest marked here.
math.noise is replaced by a smooth value noise, so patch shapes differ from the game; sizes and bands match.
"""
import json
import math
import os
import random
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import preview as P  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))


def ss(a, b, v):
    q = min(1, max(0, (v - a) / (b - a)))
    return q * q * (3 - 2 * q)


N = P.vnoise

REGIONS = [  # GrassBiomes.Regions / lowpoly-build BIOMES
    (-6213, 1651, 2720, "Causse", "8D8F5C", "82855A", "9B8B62"),
    (-12480, -6400, 3680, "Coast", "6E8468", "617A60", "6A6252"),
    (-17223, -4866, 2080, "Coast", "6A7D6A", "5E7262", "5F5A50"),
    (-14746, 6724, 2080, "Coast", "708660", "647A56", "6B604C"),
    (-11993, 10174, 4160, "Lush", "6F8F58", "62824F", "70603F"),
    (1534, 6458, 2080, "Lush", "7E9060", "718457", "786548"),
    (4090, -3450, 2080, "Heath", "7F8A66", "737E5E", "7A6A52"),
    (6560, 9760, 3680, "Ash", "9A9484", "8C8678", "7A7468"),
    (11954, 8022, 2400, "Marsh", "5F7560", "546B5A", "4F5244"),
]
C = {k: P.hexc(v) for k, v in dict(grass="75855A", grass2="67774F", upland="8A8C5C", dry="9A9164", earth="75614A", sand="B5A98E",
                                   rock="736B60", snow="DEDFDC", ash="504945").items()}


class World:
    def __init__(self, plan_path):
        d = json.load(open(plan_path))
        self.W, self.H = d["w"], d["h"]
        self.h = np.array(d["heights"], dtype=float).reshape(self.H, self.W)
        cfg = d["cfg"]
        self.x0, self.z0, self.cell, self.S = cfg["x0"], cfg["z0"], cfg["cell"], cfg["layoutScale"]
        src = open(os.path.join(HERE, "..", "..", "src", "shared", "GrassField.lua")).read()
        self.segs = []
        for hw, pts in re.findall(r"hw = ([\d.]+), pts = \{ ([^}]*) \}", src):
            v = [float(t) for t in pts.split(",")]
            for i in range(0, len(v) - 3, 2):
                self.segs.append((v[i], v[i + 1], v[i + 2], v[i + 3], float(hw)))
        self.segs = np.array(self.segs)

    def height(self, x, z):
        fx, fz = (x / self.S - self.x0) / self.cell, (z / self.S - self.z0) / self.cell
        i, j = int(math.floor(fx)), int(math.floor(fz))
        tx, tz = fx - i, fz - j
        i, j = min(max(i, 0), self.W - 2), min(max(j, 0), self.H - 2)
        h = self.h
        return (h[j, i] * (1 - tx) + h[j, i + 1] * tx) * (1 - tz) + (h[j + 1, i] * (1 - tx) + h[j + 1, i + 1] * tx) * tz

    def bank(self, x, z):
        s = self.segs
        dx, dz = s[:, 2] - s[:, 0], s[:, 3] - s[:, 1]
        t = np.clip(((x - s[:, 0]) * dx + (z - s[:, 1]) * dz) / (dx * dx + dz * dz + 1e-6), 0, 1)
        ex, ez = x - s[:, 0] - dx * t, z - s[:, 1] - dz * t
        beyond = np.sqrt(ex * ex + ez * ez) - s[:, 4]
        return max(0.0, 1 - ss(6, 34, float(beyond.min()))), float(beyond.min())

    def palette(self, x, z):
        g, g2, e, kind, best = C["grass"], C["grass2"], C["earth"], None, 0
        for rx, rz, r, setname, a, b, c in REGIONS:
            d = math.hypot(x - rx, z - rz) / r + N(x / 900, z / 900, 31.7) * 0.36
            w = 1 - ss(0.55, 1.05, d)
            if w > 0:
                g, g2, e = P.lerp(g, P.hexc(a), w), P.lerp(g2, P.hexc(b), w), P.lerp(e, P.hexc(c), w)
        return g, g2, e

    def field(self, x, z):
        """GrassBiomes' base field: the colour the map paints its grass facets at this spot."""
        g, g2, e = self.palette(x, z)
        f = P.lerp(g, g2, ss(-0.3, 0.3, N(x / 150, z / 150, 13.1) * 4))
        f = P.lerp(f, C["upland"], ss(190, 250, self.height(x, z)) * 0.5)
        return P.lerp(f, P.lerp(g, g2, 0.5), 0.45)

    def facet(self, x, z):
        """The ground facet a point stands on: (colour, Ground kind). Facets are 90-stud triangles."""
        G = 90
        gi, gj = math.floor(x / G), math.floor(z / G)
        lower = (x / G - gi) + (z / G - gj) < 1
        mx, mz = (gi + (1 / 3 if lower else 2 / 3)) * G, (gj + (1 / 3 if lower else 2 / 3)) * G
        y = self.height(mx, mz)
        v1, v2 = N(mx / 37, mz / 37, 5.1) * 2, N(mx / 420, mz / 420, 8.8) * 2
        if y < -1:
            return None, "Bed"
        if y > 1500 + v2 * 120:
            return C["snow"], "Snow"
        if y > 800 + v2 * 150:
            return C["rock"], "Rock"
        if y < 5:
            return C["sand"], "Sand"
        g, g2, e = self.palette(mx, mz)
        if y > 215:
            col, kind = (C["dry"], "Earth") if v2 * 2 + v1 > 0.5 else (C["upland"], "Grass")
        else:
            col, kind = (C["earth"], "Earth") if v2 * 2 + v1 * 0.8 > 0.62 else ((C["grass"], "Grass") if v1 > 0 else (C["grass2"], "Grass"))
        if col is C["earth"] or col is C["dry"]:
            col = e
        elif col is C["grass"]:
            col = g
        else:
            col = g2
        f = P.lerp(g, g2, ss(-0.3, 0.3, N(mx / 150, mz / 150, 13.1) * 4))
        f = P.lerp(f, e, ss(0.45, 0.8, v2 * 2))
        f = P.lerp(f, C["upland"], ss(190, 250, y) * 0.5)
        col = P.lerp(f, col, 0.45)
        shade = 1 + (random.Random(int(gi * 7919 + gj * 31 + lower)).random() - 0.5) * 0.13
        return np.clip(col * shade, 0, 1), kind

    def sample(self, x, z, gkind, forest=0.0):
        """Port of GrassBiomes.sample: weights by set name."""
        w = {}
        wander = N(x / 900, z / 900, 31.7) * 0.36 + N(x / 260, z / 260, 47.3) * 0.12
        claimed = 0
        for rx, rz, r, setname, *_ in REGIONS:
            d = math.hypot(x - rx, z - rz) / r + wander
            if d < 1.05:
                rw = 1 - ss(0.55, 1.05, d)
                w[setname] = w.get(setname, 0) + rw
                claimed += rw
        if claimed > 1:
            w = {k: v / claimed for k, v in w.items()}
        else:
            w["Meadow"] = w.get("Meadow", 0) + 1 - claimed

        def blend(name, layer):
            nonlocal w
            if layer <= 0:
                return
            w = {k: v * (1 - layer) for k, v in w.items()}
            w[name] = w.get(name, 0) + layer
        y = self.height(x, z)
        hw = N(x / 700, z / 700, 5.3) * 2
        alpine = ss(520, 780, y + hw * 80)
        upland = ss(170, 330, y + hw * 60) * (1 - alpine)
        blend("Upland", upland * 0.85)
        blend("Alpine", alpine)
        blend("Forest", forest * (1 - alpine * 0.6))
        blend("Bank", self.bank(x, z)[0] * (1 - alpine))
        if gkind == "Sand":
            w = {"Dune": 1.0}
        elif gkind == "Ash":
            blend("Ash", 0.85)
        return {k: v for k, v in w.items() if v > 1e-4}


def world_map(world, out, routes, step=48):
    xs = np.arange(-19600, 19700, step)
    zs = np.arange(-15000, 15100, step)
    img = np.zeros((len(zs), len(xs), 3))
    for j, z in enumerate(zs):
        for i, x in enumerate(xs):
            y = world.height(x, z)
            if y < 0:
                img[j, i] = P.rgb(52, 98, 128)
                continue
            col, kind = world.facet(x, z)
            if kind in ("Rock", "Snow", "Bed"):
                img[j, i] = col if col is not None else P.rgb(52, 98, 128)
                continue
            wts = world.sample(x, z, kind)
            P.FIELD_FN = lambda a, b: world.field(a, b)
            density, hmul, tint, tk, base = P.mix_props(wts, kind, x, z)
            c = P.lerp(col, base, P.BASE_PULL.get(kind, 0.22))
            c = P.lerp(c, P.rgb(190, 200, 110), 0.11)
            if tint is not None:
                c = P.lerp(c, tint, min(0.85, tk))
            # bare ground showing between thin grass
            img[j, i] = P.lerp(col, c, min(1, density * 1.1))
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for name, a, b in routes:
        p0 = ((a[0] + 19600) / step, (a[1] + 15000) / step)
        p1 = ((b[0] + 19600) / step, (b[1] + 15000) / step)
        d.line([p0, p1], fill=(236, 70, 60), width=3)
        d.text((p0[0] + 4, p0[1] - 14), name, fill=(255, 255, 255))
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    im.save(out, quality=92)


def walk(world, name, a, b, frames, out, forest_at=None):
    tiles = []
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    for f in range(frames):
        t = f / (frames - 1)
        cx, cz = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        rng = random.Random(9000 + f)
        sc = P.Scene()
        y0 = world.height(cx, cz)

        def ground_at(x, z):
            col, kind = world.facet(cx + x, cz + z)
            return (col if col is not None else P.rgb(70, 60, 50)), kind

        def weights_at(x, z):
            forest = forest_at(cx + x, cz + z) if forest_at else 0
            return world.sample(cx + x, cz + z, world.facet(cx + x, cz + z)[1], forest)

        P.FIELD_FN = lambda x, z: world.field(cx + x, cz + z)
        P.ground_tiles(sc, -14, 14, -6, 22, lambda x, z: ground_at(x, z)[0], step=2)

        def ground_kind(x, z):
            col, kind = ground_at(x, z)
            if kind in ("Rock", "Snow", "Bed"):
                return col, "Bare"
            return col, kind
        P.grow(sc, rng, -14, 14, -6, 22, weights_at, ground_kind)
        img = sc.render((0, 5.2, -12), (0, 0.6, 8), size=(520, 360), fov=52)
        wts = world.sample(cx, cz, world.facet(cx, cz)[1], forest_at(cx, cz) if forest_at else 0)
        top = sorted(wts.items(), key=lambda kv: -kv[1])[:3]
        label = f"{L * t:,.0f} studs  " + " ".join(f"{k} {v:.0%}" for k, v in top if v >= 0.05)
        P.label(img, label, (10, 8), 20)
        P.label(img, f"height {y0:,.0f}", (10, 334), 16)
        tiles.append(img)
    tw, th = tiles[0].size
    cols = 4
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (tw + 8) + 8, rows * (th + 8) + 52), (20, 17, 15))
    P.label(sheet, name + "  (left to right, top to bottom)", (12, 10), 26)
    for i, im in enumerate(tiles):
        sheet.paste(im, (8 + (i % cols) * (tw + 8), 48 + (i // cols) * (th + 8)))
    sheet.save(out, quality=90)


def main():
    world = World(sys.argv[1])
    out = sys.argv[2]
    os.makedirs(out, exist_ok=True)
    routes = [
        ("Vessina causse to the heartland meadow", (-6600, 2600), (-1400, 2600)),
        ("Heartland meadow to Arrendell valley", (-1800, 3600), (1500, 6400)),
        ("Coast turf up into the hills", (-11800, -5200), (-8200, -5200)),
        ("Siren's End heath to the meadow", (4090, -3450), (1200, -2000)),
    ]
    for i, (name, a, b) in enumerate(routes):
        walk(world, name, a, b, 8, os.path.join(out, f"walk-{i + 1}.jpg"))
        print("walk", i + 1)
    world_map(world, os.path.join(out, "world-blend.jpg"), [(str(i + 1), a, b) for i, (n, a, b) in enumerate(routes)], step=64)
    print("world-blend.jpg")


if __name__ == "__main__":
    main()
