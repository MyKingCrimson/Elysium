"""Turn the Aster Eve world map image into map data for the Roblox builder.

Reads static/aster-eve-map.jpg, traces land, water and biomes from its colours (with
region hints where colours alone are ambiguous), builds a height field, flattens
ground for towns and roads, carves rivers, and writes roblox/map/src/MapData.lua.

Run from the repo root:  python3 roblox/map/tools/prep_map.py
Needs numpy, scipy and Pillow. Deterministic (fixed seed).
Set MAP_PREVIEW=path.png to also write a top-down biome preview.

Positions below are in percent of the map image (x from the left, y from the top);
sizes and widths are in studs.
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
IMG = os.path.join(ROOT, "static", "aster-eve-map.jpg")
OUT = os.path.join(ROOT, "roblox", "map", "src", "MapData.lua")
PREVIEW = os.environ.get("MAP_PREVIEW")

CELL = 64           # studs between height samples
NX, NZ = 512, 384   # cells: the world is 32,768 x 24,576 studs
SX, SZ = NX * CELL / 100, NZ * CELL / 100   # studs per percent of the image, x and y
SEED = 7

# ---------------------------------------------------------------- image
src = Image.open(IMG).convert("RGB")
small = np.asarray(src.resize((NX + 1, NZ + 1), Image.BOX)).astype(np.float32)
R, G, B = small[..., 0], small[..., 1], small[..., 2]
LUM = (R + G + B) / 3
PX = np.linspace(0, 100, NX + 1)[None, :].repeat(NZ + 1, 0)
PY = np.linspace(0, 100, NZ + 1)[:, None].repeat(NX + 1, 1)


def noise(scale_studs, octaves=4, seed=0):
    """Smooth fractal noise in 0..1; scale = size of the biggest features in studs."""
    r = np.random.default_rng(SEED + seed)
    s = max(1.5, scale_studs / CELL)
    out = np.zeros((NZ + 1, NX + 1), np.float32)
    amp, tot = 1.0, 0.0
    for _ in range(octaves):
        gh, gw = int((NZ + 1) / s) + 4, int((NX + 1) / s) + 4
        g = r.random((gh, gw)).astype(np.float32)
        up = ndi.zoom(g, ((NZ + 1 + 3 * s) / gh, (NX + 1 + 3 * s) / gw), order=3)
        out += amp * up[: NZ + 1, : NX + 1]
        tot += amp
        amp *= 0.5
        s = max(1.0, s / 2)
    out /= tot
    return (out - out.min()) / (out.max() - out.min())


def ridged(scale_studs, octaves=4, seed=0, sharp=1.0):
    return (1 - np.abs(noise(scale_studs, octaves, seed) * 2 - 1)) ** sharp


# region edges wobble so neighbouring regions never meet in straight lines
WX = PX + (noise(5000, 3, 11) - 0.5) * 5
WY = PY + (noise(5000, 3, 12) - 0.5) * 5


def box(x0, y0, x1, y1, warp=True):
    X, Y = (WX, WY) if warp else (PX, PY)
    return (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1)


def ellipse_d(cx, cy, rx, ry):
    return np.sqrt(((PX - cx) / rx) ** 2 + ((PY - cy) / ry) ** 2)


def ellipse(cx, cy, rx, ry):
    return ellipse_d(cx, cy, rx, ry) <= 1


def polyline_dist(pts):
    """Distance in studs from every vertex to a polyline given in percent."""
    d = np.full(PX.shape, 1e9, np.float32)
    px, py = PX * SX, PY * SZ
    for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
        ax, ay, bx, by = x0 * SX, y0 * SZ, x1 * SX, y1 * SZ
        vx, vy = bx - ax, by - ay
        t = np.clip(((px - ax) * vx + (py - ay) * vy) / (vx * vx + vy * vy), 0, 1)
        d = np.minimum(d, np.hypot(px - (ax + t * vx), py - (ay + t * vy)))
    return d


def point_dist(px_, py_):
    return np.hypot((PX - px_) * SX, (PY - py_) * SZ)


def smooth_mask(m, sigma):
    return ndi.gaussian_filter(m.astype(np.float32), sigma)


# ---------------------------------------------------------------- colour classes from the image
water = (B > R + 6) & (G > R + 4) & (LUM < 175)
veg = (B < 0.62 * G) & ~water                 # grass and trees are yellow-green with little blue
dark_veg = veg & (LUM < 62)
orange = (R > 160) & (G > 60) & (B < 70) & (R > G * 1.3)
pinkish = (R > G + 25) & (B > G - 10) & (R > 100)
redwine = (R > G + 22) & (R > 95)
bright = LUM > 150

# ---------------------------------------------------------------- land and water
for b in [box(0, 38, 20, 66, False), box(84, 72, 100, 80, False), box(0, 22, 4, 30, False)]:
    water |= b & ~ellipse(12.5, 73, 5.5, 6.5)  # sea labels drawn over the water
water &= ~(box(19, 0, 57, 11) & ~(B > R + 30))   # Beleth's snow forest along the top edge
land = ~water
lab, n = ndi.label(~land)
sizes = ndi.sum(np.ones_like(lab), lab, range(n + 1))
for k in range(1, n + 1):  # snow peaks read as water: fill small inland "lakes"
    comp = lab == k
    edge = comp[0].any() or comp[-1].any() or comp[:, 0].any() or comp[:, -1].any()
    if not edge and sizes[k] < 600:
        land |= comp
lab, n = ndi.label(land)
sizes = ndi.sum(np.ones_like(lab), lab, range(n + 1))
for k in range(1, n + 1):  # specks in the sea (letters, dotted routes), but keep the islets
    if sizes[k] < 9:
        land[lab == k] = False
land = ndi.binary_opening(ndi.binary_closing(land, iterations=1), iterations=1)
land |= ellipse(6.2, 33.5, 2.0, 2.6)                       # StormWall's rock
land |= ellipse(12.5, 73, 3.2, 4.2)                        # the Bound Isle
land |= ellipse(88.7, 36.2, 1.1, 1.3)                      # the island at the end of the ferry route

# the Sunless Sea, traced from the dark crater on the map
dark = (LUM < 60) & ~veg & box(57, 30, 96, 71, False)
dark = ndi.binary_opening(ndi.binary_closing(dark, iterations=3), iterations=2)
lab, n = ndi.label(dark)
sizes = ndi.sum(np.ones_like(lab), lab, range(n + 1))
sunless = lab == int(np.argmax(sizes[1:]) + 1)
sunless = ndi.binary_fill_holes(ndi.binary_dilation(sunless, iterations=1))
land &= ~sunless

# ---------------------------------------------------------------- biomes
# g grass, f wood, n boreal forest, p snow forest, w wine fields, b beach, m Colum rock,
# v volcanic rock, l lava, k Amaria rock, j Amaria valley, r Amaria bloom, d glass desert,
# a ash waste, h Kairos green, q Bound Isle jungle, x storm rock, o sea, s sunless sea
vegs = smooth_mask(veg, 1.2) > 0.5
dvegs = smooth_mask(dark_veg, 1.2) > 0.45
biome = np.full(land.shape, "g", dtype="<U1")
biome[dvegs] = "f"
biome[box(17, 8, 60, 15) & dvegs] = "n"
biome[box(17, 0, 58, 9)] = "p"
biome[box(0, 12, 28, 40) & (LUM < 80)] = "f"
wine = box(24, 45, 42, 60) & redwine
biome[ndi.binary_closing(wine, iterations=2) & box(24, 45, 42, 60)] = "w"

colum_zone = box(23, 9, 63, 29) & ~box(56, 0, 100, 22)
colum = colum_zone & ~vegs
colum = ndi.binary_opening(colum, iterations=1)
biome[colum] = "m"
volc_zone = box(56, 0, 93, 33) & ~box(17, 0, 57, 16)
biome[volc_zone & ~vegs] = "v"
lava = volc_zone & orange
biome[ndi.binary_dilation(lava, iterations=1) & volc_zone] = "l"

amaria = box(12, 70, 54, 100) & ~box(37, 86, 52, 100)
biome[amaria & ~vegs] = "k"
valley_zone = amaria & ((ellipse_d(33, 82, 12, 7) + (noise(1500, 3, 21) - 0.5) * 0.5 < 1) | vegs)
biome[valley_zone] = "j"
bloom = valley_zone & (ndi.binary_closing(pinkish, iterations=1) | (noise(900, 3, 22) > 0.66))
# round the bloom patches off so they read as meadows, not pixel blocks
bloom = valley_zone & (ndi.gaussian_filter(bloom.astype(float), 2.0) > 0.45)
biome[bloom] = "r"
desert = (box(0, 75, 16, 100) | (box(37, 86, 52, 100) & (LUM > 120))) & land
biome[desert] = "d"
wastes = box(50, 70, 79, 100) & ~box(37, 86, 52, 100)
biome[wastes & ~vegs] = "a"
biome[wastes & vegs] = "h"
kairos = box(77, 68, 100, 98)
biome[kairos & vegs] = "h"
biome[kairos & ~vegs] = "a"
biome[ellipse(12.5, 73, 6, 7)] = "q"
biome[ellipse(6.2, 33.5, 3, 3.5)] = "x"
biome[ellipse(88.7, 36.2, 1.5, 1.8)] = "x"

# ---------------------------------------------------------------- heights (studs)
dist_land = ndi.distance_transform_edt(land) * CELL   # inland distance
dist_sea = ndi.distance_transform_edt(~land) * CELL
n_big, n_mid, n_small = noise(2600, 4, 1), noise(900, 4, 2), noise(260, 3, 3)
r_big = ridged(1800, 4, 4, 1.6)
r_mid = ridged(700, 3, 5, 1.3)

h = 4 + np.minimum(dist_land, 640) * 0.035 + n_big * 46 + n_mid * 22 + n_small * 5
h += np.where(box(0, 0, 60, 15), (15 - np.minimum(WY, 15)) * 16, 0)       # Beleth rises north

# mountains follow the drawn mountains: blur the masks into smooth intensities
Mm = smooth_mask(biome == "m", 2.2) ** 1.1
Mv = smooth_mask(np.isin(biome, ["v", "l"]), 2.2)
Mk = smooth_mask(biome == "k", 2.0)
h += Mm * (200 + 760 * r_big * (0.45 + 0.55 * n_mid) + 160 * r_mid)
h += Mv * (160 + 420 * r_mid + 260 * n_mid)
for cx, cy, rad, ht in [(66, 9, 4.5, 760), (73, 14, 5.5, 900), (80, 8, 4.5, 700), (70, 22, 4, 620), (84, 18, 4, 560)]:
    d = ellipse_d(cx, cy, rad * 0.75, rad)
    h += np.clip(1 - d, 0, 1) ** 1.3 * ht - np.clip(1 - d / 0.22, 0, 1) * ht * 0.32
    biome[(d < 0.22) & np.isin(biome, ["v", "l"])] = "l"
h += Mk * (160 + 560 * r_big * (0.5 + 0.5 * n_mid))
valley = np.isin(biome, ["j", "r"])
h = np.where(valley, h * 0.55 + 24, h)
h = np.where(biome == "a", h * 0.7 + 60 * r_mid, h)
dune = np.sin((PX * SX * 0.9 + PY * SZ * 0.45) / 260 + n_mid * 7) * 0.5 + 0.5
h = np.where(biome == "d", 8 + dune * 26 + n_big * 30, h)
h = np.where(biome == "q", h + 80 * n_mid + 50 * r_mid, h)
h = np.where(biome == "x", h + 110 * n_small, h)

# sea cliffs where the map draws them: the Orchard's east coast and the south shore by Lumengard
cliff = (box(47, 36, 62, 72) | box(27, 60, 41, 68)) & land
h += np.where(cliff, np.clip(dist_land / CELL, 0, 1.5) * 26, 0)

h = ndi.gaussian_filter(h, 0.8)
h += (n_small - 0.5) * np.where(np.isin(biome, ["m", "v", "k"]), 60, 6)

coast = land & ndi.binary_dilation(~land & ~sunless, iterations=1)
mild = np.isin(biome, ["g", "f", "w", "n", "h", "q"]) & ~cliff
biome[coast & mild] = "b"
h = np.where(biome == "b", np.minimum(h, 3 + dist_land * 0.03), h)

h = np.where(land, np.maximum(h, 1.5), -6 - np.minimum(dist_sea / CELL, 10) * 6)
h = np.where(sunless, -12 - np.minimum(dist_sea / CELL, 6) * 8, h)
biome[~land] = "o"
biome[sunless] = "s"


def world(px, py):
    return round((px / 100 - 0.5) * NX * CELL, 1), round((py / 100 - 0.5) * NZ * CELL, 1)


# ---------------------------------------------------------------- places
# Positions are read off the map image. size = radius in studs.
# walls: a ring wall with gatehouses where roads arrive.
LOCATIONS = [
    # name, kind, x%, y%, style, radius, walls
    ("Auramvale", "city", 40.0, 45.6, "grand", 620, True),
    ("Astorre City", "city", 36.7, 26.5, "mountain", 380, True),
    ("Vessina Sangrata", "city", 34.2, 55.6, "gothic", 480, True),
    ("Lumengard", "city", 43.3, 66.7, "fortress", 460, True),
    ("Arrendell", "city", 53.9, 71.9, "elven", 400, False),
    ("Hearthholm", "settlement", 42.6, 56.5, "hearth", 170, False),
    ("PC Settlement", "settlement", 32.5, 65.9, "village", 200, False),
    ("Brewham", "town", 33.3, 39.6, "village", 280, False),
    ("Siren's End", "city", 60.4, 38.3, "bones", 340, False),
    ("AshenFell", "town", 57.3, 15.2, "basalt", 260, False),
    ("Houlgate", "town", 19.3, 17.5, "nordic", 220, True),
    ("Dalbry", "town", 16.5, 28.7, "nordic", 240, True),
    ("Axholm", "town", 19.2, 36.7, "nordic", 230, True),
    ("Coppmansthorpe", "stronghold", 31.0, 7.0, "nordic", 220, True),
    ("Yaegnte", "camps", 46.0, 10.5, "camp", 260, False),
    ("Onsrun", "town", 57.0, 9.0, "basalt", 230, False),
    ("StormWall", "city", 6.2, 33.5, "storm", 260, True),
    ("The Bound Isle", "island", 12.5, 72.8, "golem", 300, False),
    ("The City of Kairos", "city", 80.4, 77.2, "obsidian", 420, True),
    # drawn on the map but not named there: placeholder names
    ("Orchard Watchfort", "fort", 44.4, 54.0, "fort", 150, True),
    ("East Orchard Hamlet", "hamlet", 53.9, 40.7, "village", 150, False),
    ("Riverside Hamlet", "hamlet", 48.9, 48.9, "village", 150, False),
]

ROADS = [
    ("The Gilded Path", "gilded", [(36.7, 27.5), (37.6, 30.5), (39.2, 33.3), (40.0, 38.9), (40.0, 44.0),
                                   (41.1, 49.6), (41.6, 53.0), (41.9, 56.5), (41.7, 61.5), (42.2, 64.4), (43.3, 66.4)]),
    ("Brewham Road", "dirt", [(33.3, 39.6), (36.0, 41.5), (38.5, 43.6), (40.0, 45.0)]),
    ("Wine Road", "dirt", [(40.0, 46.0), (37.5, 50.5), (35.2, 54.0), (34.2, 55.6)]),
    ("Settlement Road", "dirt", [(32.5, 65.9), (35.0, 64.6), (38.5, 65.0), (41.3, 66.5), (43.3, 66.7)]),
    ("Vessina South Road", "dirt", [(34.2, 55.6), (33.8, 60.0), (32.9, 63.5), (32.5, 65.9)]),
    ("Arrendell Road", "dirt", [(43.3, 66.7), (47.0, 67.8), (50.5, 69.5), (53.9, 71.9)]),
    ("East Road", "dirt", [(40.0, 45.6), (44.0, 44.5), (48.5, 42.0), (52.0, 40.8), (53.9, 40.7)]),
    ("Riverside Road", "dirt", [(41.1, 49.6), (45.0, 49.5), (48.9, 48.9)]),
    ("Watchfort Lane", "dirt", [(41.6, 53.0), (43.0, 53.6), (44.4, 54.0)]),
    ("Siren Road", "dirt", [(53.9, 40.7), (56.5, 39.8), (60.4, 38.3)]),
    ("Northwest Road", "dirt", [(36.7, 26.5), (31.0, 25.5), (25.5, 22.0), (19.3, 17.5)]),
    ("Coast Road", "dirt", [(19.3, 17.5), (17.0, 23.0), (16.5, 28.7), (18.0, 33.0), (19.2, 36.7)]),
    ("Axholm Road", "dirt", [(19.2, 36.7), (24.0, 37.0), (28.5, 38.5), (33.3, 39.6)]),
    ("Ameria's Passage", "pass", [(24.0, 82.0), (19.5, 84.5), (15.0, 87.0), (10.0, 89.5), (5.0, 91.5)]),
]

RIVERS = [
    ("River of Wine", "wine", [(39.0, 50.2), (36.5, 51.2), (33.5, 52.3), (30.5, 53.4), (28.0, 54.3), (26.0, 55.3), (24.0, 56.5)]),
    ("Colum Falls River", "fresh", [(52.0, 22.5), (52.8, 25.0), (53.4, 27.5), (53.8, 29.5)]),
]

# single landmarks: name, kind, x%, y%, radius
LANDMARKS = [
    ("The Colum Falls", "waterfall", 53.4, 27.0, 120),
    ("The Ash Pyramid", "pyramid", 65.0, 84.5, 160),
    ("The Neck", "marker", 46.0, 95.0, 60),
    ("River's Fortune", "marker", 47.5, 85.0, 60),
    ("Ameria's Passage Gate", "passgate", 19.5, 84.5, 80),
    ("Ferry Isle", "ruin", 88.7, 36.2, 120),
]
FERRY = [(60.4, 38.3), (64.0, 35.5), (68.0, 34.0), (72.0, 33.6), (76.0, 33.8), (80.0, 34.5), (84.0, 35.3), (88.0, 36.0)]

town_mask = np.zeros(land.shape, bool)
for name, kind, px, py, style, size, walls in LOCATIONS:
    d = point_dist(px, py)
    inner = d <= size + 60
    target = max(float(np.median(h[inner])), 8.0)
    if style == "mountain":
        target = min(target, 220.0)
    w = np.clip((size + 260 - d) / 200, 0, 1)
    h = h * (1 - w) + target * w
    land |= inner
    town_mask |= d <= size + 40
    biome[inner & np.isin(biome, ["o", "s", "b", "m", "k", "v", "l"])] = "g" if style not in ("basalt", "obsidian", "storm") else "x"
for name, kind, px, py, size in LANDMARKS:
    if kind in ("pyramid", "passgate"):
        d = point_dist(px, py)
        w = np.clip((size + 200 - d) / 200, 0, 1)
        h = h * (1 - w) + float(np.median(h[d <= size])) * w

road_mask = np.zeros(land.shape, bool)
for name, kind, pts in ROADS:
    d = polyline_dist(pts)
    road_mask |= d < 60
    blurred = ndi.gaussian_filter(h, 2.0 if kind != "pass" else 3.5)
    w = np.clip(1 - d / (90 if kind != "pass" else 160), 0, 1) * (0.9 if kind != "pass" else 0.97)
    h = h * (1 - w) + blurred * w
    if kind == "pass":
        h = np.where(d < 120, np.minimum(h, ndi.gaussian_filter(h, 5) * 0.75), h)
for name, kind, pts in RIVERS:
    d = polyline_dist(pts)
    w = np.clip(1 - d / 150, 0, 1)
    blurred = ndi.gaussian_filter(h, 3)
    h = h * (1 - w) + (blurred - 9 * np.clip(1 - d / 60, 0, 1)) * w
    if kind == "wine":
        biome[(d < 80) & land & (biome != "w")] = "w"
h = np.where(land, np.maximum(h, 1.5), np.minimum(h, -3))
# the falls: a sheer drop from the Colum shelf down to the bay
fd = point_dist(53.4, 27.0)
h = np.where((fd < 220) & land, np.maximum(h, 160 * np.clip(1 - (PY - 26.2) / 1.2, 0, 1) + 4), h)

# ---------------------------------------------------------------- write
ALPH = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
H_OFF, H_STEP = 120.0, 0.5


def enc_heights(a):
    q = np.clip(np.round((a + H_OFF) / H_STEP), 0, 4095).astype(int).ravel()
    al = np.array(list(ALPH), dtype=object)
    return "".join((al[q >> 6] + al[q & 63]).tolist())


def chunk(s, n=256):
    return "\n".join(s[i:i + n] for i in range(0, len(s), n))


corners = np.stack([biome[:-1, :-1], biome[:-1, 1:], biome[1:, :-1], biome[1:, 1:]], -1)
cell_b = np.empty((NZ, NX), dtype="<U1")
for z in range(NZ):
    for x in range(NX):
        c = list(corners[z, x])
        lc = [k for k in c if k not in "os"]
        if len(lc) >= 2:
            c = lc
        cell_b[z, x] = max(set(c), key=c.count)
# cells where players walk most (towns, roads) keep full 64-stud detail
detail = ndi.binary_dilation(town_mask | road_mask, iterations=2)
detail_cells = detail[:-1, :-1] | detail[1:, 1:]


def lua_str(s):
    return "[[\n" + chunk(s) + "\n]]"


def lua_pts(pts):
    return ", ".join("{%s, %s}" % world(px, py) for px, py in pts)


def gates_for(px, py, size):
    """Angles (radians, atan2 of z and x) at which roads leave a place."""
    out = []
    for name, kind, pts in ROADS:
        for a, b in ((0, 1), (-1, -2)):
            ex, ey = pts[a]
            if np.hypot((ex - px) * SX, (ey - py) * SZ) < size * 1.2:
                nx_, ny_ = pts[b]
                out.append(float(np.arctan2((ny_ - py) * SZ, (nx_ - px) * SX)))
        for k in range(1, len(pts) - 1):  # roads that pass through
            ex, ey = pts[k]
            if np.hypot((ex - px) * SX, (ey - py) * SZ) < size * 0.6:
                for nb in (pts[k - 1], pts[k + 1]):
                    out.append(float(np.arctan2((nb[1] - py) * SZ, (nb[0] - px) * SX)))
    ded = []
    for g in out:
        if all(abs(((g - o + np.pi) % (2 * np.pi)) - np.pi) > 0.35 for o in ded):
            ded.append(round(g, 3))
    return ded


L = ["-- Generated by roblox/map/tools/prep_map.py from static/aster-eve-map.jpg. Do not edit by hand.",
     "return {",
     f"\tcell = {CELL}, nx = {NX}, nz = {NZ},",
     f"\theightOffset = {H_OFF}, heightStep = {H_STEP},",
     "\tlocations = {"]
for name, kind, px, py, style, size, walls in LOCATIONS:
    wx, wz = world(px, py)
    g = ", ".join(str(a) for a in gates_for(px, py, size))
    L.append(f'\t\t{{ name = "{name}", kind = "{kind}", style = "{style}", x = {wx}, z = {wz}, size = {size}, '
             f'walls = {"true" if walls else "false"}, gates = {{ {g} }} }},')
L.append("\t},")
L.append("\tlandmarks = {")
for name, kind, px, py, size in LANDMARKS:
    wx, wz = world(px, py)
    L.append(f'\t\t{{ name = "{name}", kind = "{kind}", x = {wx}, z = {wz}, size = {size} }},')
L.append("\t},")
L.append("\troads = {")
for name, kind, pts in ROADS:
    L.append(f'\t\t{{ name = "{name}", kind = "{kind}", points = {{ {lua_pts(pts)} }} }},')
L.append("\t},")
L.append("\trivers = {")
for name, kind, pts in RIVERS:
    L.append(f'\t\t{{ name = "{name}", kind = "{kind}", points = {{ {lua_pts(pts)} }} }},')
L.append("\t},")
L.append(f"\tferry = {{ {lua_pts(FERRY)} }},")
wa, wb = world(37.4, 71.7), world(46.8, 72.3)
L.append(f"\twall = {{ from = {{{wa[0]}, {wa[1]}}}, to = {{{wb[0]}, {wb[1]}}}, height = 150 }},")
L.append("\tbiome = " + lua_str("".join(cell_b.ravel())) + ",")
L.append("\tdetail = " + lua_str("".join(np.where(detail_cells, "1", "0").ravel())) + ",")
L.append("\theight = " + lua_str(enc_heights(h)) + ",")
L.append("}")
with open(OUT, "w") as f:
    f.write("\n".join(L) + "\n")
print("wrote", OUT, os.path.getsize(OUT), "bytes; land cells", int(((cell_b != "o") & (cell_b != "s")).sum()),
      "detail cells", int(detail_cells.sum()))

if PREVIEW:
    pal = {"g": (110, 150, 70), "f": (60, 110, 50), "n": (40, 80, 55), "w": (150, 40, 50), "b": (220, 200, 150),
           "p": (200, 215, 220), "m": (130, 120, 110), "v": (60, 55, 55), "l": (255, 110, 20), "k": (120, 95, 80),
           "j": (90, 120, 60), "r": (210, 100, 170), "d": (225, 205, 160), "a": (85, 85, 85), "h": (60, 90, 55),
           "q": (70, 140, 80), "x": (110, 110, 130), "o": (40, 100, 130), "s": (10, 10, 15)}
    img = np.array([[pal[c] for c in row] for row in cell_b], np.float32)
    hc = (h[:-1, :-1] + h[1:, 1:]) / 2
    gy, gx = np.gradient(hc)
    img *= np.clip(1 + (gx - gy) * 0.012, 0.55, 1.35)[..., None]
    img[road_mask[:-1, :-1]] = (235, 200, 60)
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).resize((NX * 2, NZ * 2), Image.NEAREST).save(PREVIEW)
