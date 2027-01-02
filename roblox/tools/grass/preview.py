#!/usr/bin/env python3
"""Offline preview of the biome grass (GrassBiomes sets on the GrassSystem sprig meshes).

    python3 roblox/tools/grass/preview.py <out_dir>

Writes sets.jpg (one tile per grass set) and blend-*.jpg (long strips where one biome turns into the
next, with the same mix maths as GrassBiomes.sample / pick / kindOf). A flat-shaded painter's
renderer (numpy + Pillow): it shows shapes, colours, density and how borders mix, not Roblox lighting.
The set table below mirrors roblox/src/shared/GrassBiomes.lua: keep them in step when tuning.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MESHES = os.path.join(HERE, "..", "..", "assets", "grass")


def hexc(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def rgb(r, g, b):
    return np.array([r, g, b]) / 255


# --- mirrors GrassBiomes.SETS ------------------------------------------------------------------
SETS = {
    "Meadow": dict(Tint=rgb(117, 133, 90), TintK=0, Density=1, Height=1, Kinds=None, Flowers=None),
    "Lush": dict(Tint=rgb(92, 150, 66), TintK=0.22, Density=1, Height=1.18, Kinds=[("Grass", .5), ("Tall", .36), ("Clover", .14)],
                 Flowers=(0.075, [rgb(246, 232, 120), rgb(250, 250, 244), rgb(236, 120, 150), rgb(130, 170, 240), rgb(250, 170, 90)])),
    "Causse": dict(Tint=rgb(168, 160, 96), TintK=0.34, Density=0.82, Height=0.86, Straw=0.5,
                   Kinds=[("Grass", .45), ("Tall", .16), ("Clover", .05), ("Tuft", .34)],
                   Flowers=(0.05, [rgb(176, 128, 196), rgb(240, 212, 92), rgb(248, 246, 236)])),
    "Coast": dict(Tint=rgb(92, 132, 108), TintK=0.3, Density=0.92, Height=0.76, Kinds=[("Grass", .7), ("Clover", .16), ("Tuft", .14)],
                  Flowers=(0.045, [rgb(236, 160, 190), rgb(248, 248, 242)])),
    "Heath": dict(Tint=rgb(120, 124, 88), TintK=0.3, Density=0.86, Height=0.8, Kinds=[("Grass", .32), ("Tuft", .3), ("Cushion", .38)],
                  Flowers=(0.13, [rgb(176, 110, 172), rgb(150, 94, 160), rgb(198, 140, 196)])),
    "Ash": dict(Tint=rgb(148, 144, 126), TintK=0.55, Density=0.3, Height=0.72, Straw=0.2, Kinds=[("Grass", .28), ("Tuft", .72)],
                Flowers=(0.008, [rgb(226, 224, 214)])),
    "Marsh": dict(Tint=rgb(76, 110, 82), TintK=0.34, Density=1, Height=1.12, Kinds=[("Grass", .48), ("Tall", .2), ("Reed", .32)],
                  Flowers=(0.03, [rgb(238, 206, 70), rgb(246, 246, 236)])),
    "Upland": dict(Tint=rgb(148, 148, 92), TintK=0.28, Density=0.86, Height=0.86, Straw=0.35, Kinds=[("Grass", .46), ("Tuft", .34), ("Cushion", .2)],
                   Flowers=(0.04, [rgb(246, 232, 120), rgb(250, 250, 244), rgb(196, 140, 230)])),
    "Alpine": dict(Tint=rgb(108, 130, 90), TintK=0.3, Density=0.5, Height=0.56, Kinds=[("Grass", .15), ("Tuft", .25), ("Cushion", .6)],
                   Flowers=(0.09, [rgb(246, 246, 240), rgb(86, 116, 222), rgb(244, 220, 96)])),
    "Forest": dict(Tint=rgb(66, 110, 66), TintK=0.4, Density=0.66, Height=1, Kinds=[("Grass", .42), ("Clover", .18), ("Fern", .4)],
                   Flowers=(0.03, [rgb(118, 128, 222), rgb(246, 246, 240)])),
    "Bank": dict(Tint=rgb(82, 124, 78), TintK=0.3, Density=1, Height=1.18, Kinds=[("Grass", .45), ("Tall", .15), ("Reed", .4)],
                 Flowers=(0.04, [rgb(238, 206, 70), rgb(204, 160, 222)])),
    "Dune": dict(Tint=rgb(172, 168, 118), TintK=0.55, Density=0.15, Height=1, Straw=0.3, Kinds=[("Tuft", 1)], Flowers=None),
}
# ground under each set (the map's palettes) and its Ground kind
GROUND = {
    "Meadow": (hexc("75855A"), "Grass"), "Lush": (hexc("6F8F58"), "Grass"), "Causse": (hexc("8D8F5C"), "Grass"),
    "Coast": (hexc("6E8468"), "Grass"), "Heath": (hexc("7F8A66"), "Grass"), "Ash": (hexc("9A9484"), "Ash"),
    "Marsh": (hexc("5F7560"), "Grass"), "Upland": (hexc("8A8C5C"), "Grass"), "Alpine": (hexc("8A8C5C"), "Grass"),
    "Forest": (hexc("75614A"), "Earth"), "Bank": (hexc("6F7F56"), "Grass"), "Dune": (hexc("B5A98E"), "Sand"),
}
SIZES = {  # GrassSystem CFG.Sprigs
    "Grass": ((0.9, 1.6), (1.4, 2.2)), "Tall": ((1.5, 2.3), (0.7, 1.1)), "Clover": ((0.3, 0.5), (1.2, 1.9)),
    "Reed": ((1.7, 2.6), (0.9, 1.3)), "Tuft": ((0.7, 1.2), (1.2, 1.8)), "Fern": ((1.1, 1.7), (1.6, 2.4)), "Cushion": ((0.5, 0.8), (1.4, 2.0)),
}
STRAW = rgb(196, 182, 112)
MEADOW_FLOWERS = [rgb(246, 232, 120), rgb(250, 250, 244), rgb(196, 140, 230), rgb(236, 120, 150), rgb(130, 170, 240)]
DENSITY = 160 / 256  # High: 160 attempts per 16 x 16 chunk


def load_obj(path):
    vs, fs = [], []
    for line in open(path):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            vs.append([float(x) for x in p[1:4]])
        elif p[0] == "f":
            fs.append([int(x) - 1 for x in p[1:4]])
    return np.array(vs), np.array(fs)


MESH = {}
for kind, names in {"Grass": ["sprig1", "sprig2", "sprig3"], "Tall": ["tall1", "tall2"], "Clover": ["clover1", "clover2"],
                    "Reed": ["reed1", "reed2"], "Tuft": ["tuft1", "tuft2"], "Fern": ["fern1", "fern2"], "Cushion": ["cushion1", "cushion2"]}.items():
    MESH[kind] = [load_obj(os.path.join(MESHES, n + ".obj")) for n in names]


import colorsys


def vnoise(x, z, seed):
    """Smooth value noise in about -0.5..0.5 (a stand-in for Roblox's math.noise)."""
    def h(i, j):
        n = math.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453
        return n - math.floor(n) - 0.5
    i, j = math.floor(x), math.floor(z)
    fx, fz = x - i, z - j
    ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
    a, b, c, d = h(i, j), h(i + 1, j), h(i, j + 1), h(i + 1, j + 1)
    return (a + (b - a) * ux) + ((c + (d - c) * ux) - (a + (b - a) * ux)) * uz


def tint2(t):
    hh, ss_, vv = colorsys.rgb_to_hsv(*t)
    return np.array(colorsys.hsv_to_rgb((hh - 0.03) % 1, min(1, ss_ * 0.85), min(1, vv * 1.12)))


def ssf(a, b, v):
    q = min(1, max(0, (v - a) / (b - a)))
    return q * q * (3 - 2 * q)


def lerp(a, b, t):
    return a + (b - a) * t


def mix_props(weights, gkind, x=0, z=0):
    density = sum(w * SETS[n]["Density"] for n, w in weights.items())
    height = sum(w * SETS[n]["Height"] for n, w in weights.items())
    vary = min(1, max(0, vnoise(x / 38, z / 38, 61.9) * 1.2 + 0.5))
    tk, t, base = 0, np.zeros(3), np.zeros(3)
    for n, w in weights.items():
        s = SETS[n]
        if FIELD_FN is not None and n not in LAYERS:
            base += w * FIELD_FN(x, z)
        else:
            base += w * SET_GROUND[n]
        if s["Tint"] is not None:
            tt = lerp(s["Tint"], tint2(s["Tint"]), vary)
            tk += w * s["TintK"]
            t += w * s["TintK"] * tt
    if gkind == "Earth":
        density *= 0.85
    return density, height, (t / tk if tk > 1e-4 else None), tk, base


SET_GROUND = {"Meadow": rgb(117, 133, 90), "Lush": rgb(111, 143, 88), "Causse": rgb(141, 143, 92), "Coast": rgb(110, 132, 104), "Heath": rgb(127, 138, 102), "Ash": rgb(154, 148, 132), "Marsh": rgb(95, 117, 96), "Upland": rgb(138, 140, 92), "Alpine": rgb(124, 138, 96), "Forest": rgb(92, 112, 76), "Bank": rgb(111, 127, 86), "Dune": rgb(181, 169, 142)}
FIELD_FN = None  # crossing.py sets this to the map's grass colour field (x, z -> colour)
LAYERS = {"Alpine", "Forest", "Bank", "Dune"}
BASE_PULL = {"Grass": 0.25, "Earth": 0.86, "Ash": 0.86, "Sand": 0.9}


def pick(weights, roll):
    acc = 0
    for n, w in weights.items():
        acc += w
        if roll < acc:
            return n
    return "Meadow"


PATCHES = False  # flowers in loose patches (GrassSystem CFG.FlowerPatch) instead of spread evenly


def perlin(x, z, seed):
    """Gradient noise with the spread of Roblox's math.noise."""
    def g(i, j, dx, dz):
        n = math.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453
        a = (n - math.floor(n)) * math.tau
        return math.cos(a) * dx + math.sin(a) * dz
    i, j = math.floor(x), math.floor(z)
    fx, fz = x - i, z - j
    ux, uz = (t * t * t * (t * (t * 6 - 15) + 10) for t in (fx, fz))
    return lerp(lerp(g(i, j, fx, fz), g(i + 1, j, fx - 1, fz), ux), lerp(g(i, j + 1, fx, fz - 1), g(i + 1, j + 1, fx - 1, fz - 1), ux), uz)


def patch(x, z):  # mirror of Cover.patch
    return 5 * ssf(0.13, 0.26, perlin(x / 13, z / 13, 31.7))


def flower_kind(x, z, n, roll):  # mirror of Cover.flowerKind, counted from 0
    i = math.floor(x / 28 + perlin(x / 19, z / 19, 12.3))
    j = math.floor(z / 28 + perlin(x / 19, z / 19, 45.6))
    h = math.sin(i * 127.1 + j * 311.7) * 43758.5453 % 1
    if roll < 0.28:
        h = h * 97 % 1
    return math.floor(h * n) % n


def blade(rng, x, z, weights, ground, gkind):
    """One attempt, following GrassSystem.growMore; returns (kind, h, w, yaw, colour, flower) or None."""
    hs, ws = SIZES["Grass"]
    h = hs[0] + (hs[1] - hs[0]) * rng.random() ** 1.4
    w = ws[0] + (ws[1] - ws[0]) * rng.random()
    yaw = rng.random() * math.tau
    phase = rng.random() * math.tau
    shade = 0.86 + rng.random() * 0.26
    warm = rng.random()
    flower_roll = rng.random()
    lush = min(1, max(0, (math.sin(x * 0.11) * math.cos(z * 0.09)) * 0.7 + 0.5))
    h *= 1 + 0.3 * lush
    w *= 1 + 0.25 * lush
    kind_roll, size_roll, width_roll = rng.random(), rng.random(), rng.random()
    density, hmul, tint, tk, basefield = mix_props(weights, gkind, x, z)
    clump = vnoise(x / 9, z / 9, 73.1) * 0.64
    drift = 0.2 + 1.9 * ssf(-0.15, 0.4, vnoise(x / 22, z / 22, 88.7))
    if (yaw * 7.3891) % 1 >= density:
        return None
    set_name = pick(weights, (phase * 5.1371) % 1)
    s = SETS[set_name]
    kind = "Grass"
    if s["Kinds"]:
        acc = 0
        roll = min(0.999, max(0, kind_roll + clump))
        for k, share in s["Kinds"]:
            acc += share
            if roll < acc:
                kind = k
                break
    else:
        if lush > 0.7 and kind_roll < 0.4:
            kind = "Tall"
        elif lush < 0.32 and kind_roll < 0.45:
            kind = "Clover"
    if kind != "Grass":
        hs, ws = SIZES[kind]
        h = hs[0] + (hs[1] - hs[0]) * size_roll
        w = ws[0] + (ws[1] - ws[0]) * width_roll
    h *= hmul
    w *= 0.85 + 0.15 * hmul
    base = lerp(ground, basefield, BASE_PULL.get(gkind, 0.22))
    c = lerp(base, rgb(190, 200, 110), 0.04 + warm * 0.14)
    if tint is not None:
        c = lerp(c, tint, min(0.85, tk))
    c = np.minimum(1, c * shade)
    straw = s.get("Straw")
    if kind == "Tall":
        c = lerp(c, STRAW, straw if straw else 0.3)
    elif kind in ("Clover", "Fern"):
        deepen = 0.12 if kind == "Clover" else 0.08
        c = lerp(c, c * np.array([0.6, 0.85, 0.6]), deepen * 4)
    elif kind == "Tuft":
        c = lerp(c, STRAW, straw if straw else 0.35)
    elif kind == "Reed":
        c = lerp(c, c * np.array([0.8, 0.95, 0.75]), 0.4)
    flower = None
    if s["Flowers"]:
        lst, chance = s["Flowers"][1], s["Flowers"][0] * drift
    else:
        lst, chance = MEADOW_FLOWERS, 0.045 if set_name == "Meadow" else 0
    if PATCHES:
        chance = min(0.5, chance * patch(x, z))
    if flower_roll < chance:
        flower = lst[flower_kind(x, z, len(lst), warm) if PATCHES else int(warm * 997) % len(lst)]
    return kind, h, w, yaw, c, flower, int(phase * 997)


class Scene:
    def __init__(self):
        self.tris, self.cols = [], []

    def add_sprig(self, kind, pos, h, w, yaw, col, variant, lean):
        vs, fs = MESH[kind][variant % len(MESH[kind])]
        v = vs.copy()
        v[:, 1] = (v[:, 1] + 0.5) * h
        v[:, 0] *= w
        v[:, 2] *= w
        c, s = math.cos(yaw), math.sin(yaw)
        x, z = v[:, 0] * c - v[:, 2] * s, v[:, 0] * s + v[:, 2] * c
        # wind lean towards +x, hinged at the root
        cl, sl = math.cos(lean), math.sin(lean)
        x, y = x * cl + v[:, 1] * sl, -x * sl + v[:, 1] * cl
        v = np.stack([x + pos[0], y + pos[1], z + pos[2]], 1)
        self.tris.append(v[fs])
        self.cols.append(np.repeat(col[None], len(fs), 0))
        return v[:, 1].max(), v[np.argmax(v[:, 1])]

    def add_flower(self, tip, col, size=0.3):
        o = np.array(tip)
        d = size / 2
        P = [o + [d, 0, 0], o + [-d, 0, 0], o + [0, d, 0], o + [0, -d, 0], o + [0, 0, d], o + [0, 0, -d]]
        F = [(0, 2, 4), (4, 2, 1), (1, 2, 5), (5, 2, 0), (0, 4, 3), (4, 1, 3), (1, 5, 3), (5, 0, 3)]
        self.tris.append(np.array([[P[a], P[b], P[c]] for a, b, c in F]))
        self.cols.append(np.repeat(col[None], 8, 0))

    def add_quad(self, a, b, c, d, col):
        self.tris.append(np.array([[a, b, c], [a, c, d]]))
        self.cols.append(np.array([col, col]))

    def render(self, eye, target, size=(1600, 900), fov=50, ss=2, sky=(rgb(150, 190, 222), rgb(226, 232, 230)), ground_first=None):
        W, H = size[0] * ss, size[1] * ss
        img = Image.new("RGB", (W, H))
        dr = ImageDraw.Draw(img)
        for yy in range(H):  # sky gradient
            t = yy / H
            col = lerp(sky[0], sky[1], t)
            dr.line([(0, yy), (W, yy)], fill=tuple(int(v * 255) for v in col))
        T = np.concatenate(self.tris)
        C = np.concatenate(self.cols)
        eye, target = np.array(eye, float), np.array(target, float)
        fwd = target - eye
        fwd /= np.linalg.norm(fwd)
        right = np.cross([0, 1, 0], fwd)
        right /= np.linalg.norm(right)
        up = np.cross(fwd, right)
        rel = T - eye
        cx, cy, cz = rel @ right, rel @ up, rel @ fwd
        keep = (cz > 0.3).all(1)
        cx, cy, cz, Tk, C = cx[keep], cy[keep], cz[keep], T[keep], C[keep]
        f = (H / 2) / math.tan(math.radians(fov) / 2)
        px = W / 2 + cx / cz * f
        py = H / 2 - cy / cz * f
        n = np.cross(Tk[:, 1] - Tk[:, 0], Tk[:, 2] - Tk[:, 0])
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        sun = np.array([0.45, 0.8, 0.35])
        sun /= np.linalg.norm(sun)
        lit = 0.62 + 0.42 * np.abs(n @ sun)
        # a little darker towards the roots (grass self-shadow), lighter at the tips
        yl = Tk[:, :, 1].mean(1) - Tk[:, :, 1].min(1)
        depth = cz.mean(1)
        fog = np.clip((depth - 25) / 140, 0, 0.55)[:, None]
        col = C * lit[:, None]
        col = lerp(col, sky[1][None], fog)
        order = np.argsort(-depth)
        for i in order:
            pts = [(px[i, 0], py[i, 0]), (px[i, 1], py[i, 1]), (px[i, 2], py[i, 2])]
            dr.polygon(pts, fill=tuple(int(min(1, v) * 255) for v in col[i]))
        return img.resize(size, Image.LANCZOS)


def ground_tiles(scene, x0, x1, z0, z1, colour_at, step=2.0):
    for x in np.arange(x0, x1, step):
        for z in np.arange(z0, z1, step):
            c = colour_at(x + step / 2, z + step / 2)
            scene.add_quad([x, 0, z], [x + step, 0, z], [x + step, 0, z + step], [x, 0, z + step], c)


def grow(scene, rng, x0, x1, z0, z1, weights_at, ground_at, lean=math.radians(7)):
    n = int((x1 - x0) * (z1 - z0) * DENSITY)
    for _ in range(n):
        x, z = x0 + rng.random() * (x1 - x0), z0 + rng.random() * (z1 - z0)
        ground, gkind = ground_at(x, z)
        if gkind in ("Bare",):
            continue
        b = blade(rng, x, z, weights_at(x, z), ground, gkind)
        if not b:
            continue
        kind, h, w, yaw, c, flower, variant = b
        top, tip = scene.add_sprig(kind, (x, -0.15, z), h, w, yaw, c, variant, lean * (0.7 + 0.6 * rng.random()))
        if flower is not None:
            scene.add_flower(tip, flower)


def font(size):
    for p in ["/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf", "/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf"]:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def label(img, text, xy, size=30):
    d = ImageDraw.Draw(img)
    f = font(size)
    x, y = xy
    d.text((x + 2, y + 2), text, font=f, fill=(20, 17, 15))
    d.text((x, y), text, font=f, fill=(232, 221, 200))


def tile(name, seed):
    rng = random.Random(seed)
    sc = Scene()
    g, gk = GROUND[name]
    ground_tiles(sc, -14, 14, -6, 22, lambda x, z: g * (0.95 + 0.05 * math.sin(x * 0.7 + z)))
    grow(sc, rng, -14, 14, -6, 22, lambda x, z: {name: 1.0}, lambda x, z: (g, gk))
    img = sc.render((0, 5.2, -12), (0, 0.6, 8), size=(560, 380), fov=52)
    label(img, name if name != "Bank" else "Riverbank", (14, 10), 28)
    return img


def strip(names, seed, length=120, out=None):
    """A long field where each set gives way to the next over a wide band (the GrassBiomes region blend)."""
    rng = random.Random(seed)
    sc = Scene()
    k = len(names)
    seg = length / k

    def weights_at(x, z):
        wobble = math.sin(z * 0.13 + x * 0.02) * 4
        pos = (x + wobble) / seg - 0.5
        i = int(math.floor(pos))
        t = pos - i
        t = t * t * (3 - 2 * t)
        a, b = names[max(0, min(k - 1, i))], names[max(0, min(k - 1, i + 1))]
        if a == b:
            return {a: 1.0}
        return {a: 1 - t, b: t}

    def ground_at(x, z):
        w = weights_at(x, z)
        col = sum(GROUND[n][0] * v for n, v in w.items())
        gk = max(w.items(), key=lambda kv: kv[1])[0]
        return col, GROUND[gk][1]

    ground_tiles(sc, -30, length + 30, -12, 46, lambda x, z: ground_at(x, z)[0], step=2.5)
    grow(sc, rng, -30, length + 30, -12, 46, weights_at, ground_at)
    img = sc.render((length / 2, 6.5, -16), (length / 2, 0, 26), size=(1800, 640), fov=64)
    label(img, "  \u2192  ".join(n if n != "Bank" else "Riverbank" for n in names) + "   (left to right, each melting into the next)", (24, 16), 30)
    return img


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    names = list(SETS.keys())
    tiles = [tile(n, 1000 + i) for i, n in enumerate(names)]
    tw, th = tiles[0].size
    sheet = Image.new("RGB", (tw * 4 + 50, th * 3 + 40), (20, 17, 15))
    for i, t in enumerate(tiles):
        sheet.paste(t, (10 + (i % 4) * (tw + 10), 10 + (i // 4) * (th + 10)))
    sheet.save(os.path.join(out, "sets.jpg"), quality=90)
    print("sets.jpg")
    strip(["Meadow", "Forest", "Bank", "Marsh"], 7).save(os.path.join(out, "blend-lowland.jpg"), quality=90)
    print("blend-lowland.jpg")
    strip(["Lush", "Meadow", "Causse", "Upland", "Alpine"], 11).save(os.path.join(out, "blend-highland.jpg"), quality=90)
    print("blend-highland.jpg")
    strip(["Coast", "Heath", "Ash", "Dune"], 13).save(os.path.join(out, "blend-coast.jpg"), quality=90)
    print("blend-coast.jpg")


if __name__ == "__main__":
    main()
