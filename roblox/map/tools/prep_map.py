"""Turn the Aster Eve world map image into map data for the Roblox builder.

Reads static/aster-eve-map.jpg, works out land, water and biomes on a grid,
builds a height field, flattens ground for towns and roads, and writes
roblox/map/src/MapData.lua (a ModuleScript the builder reads).

Run from the repo root:  python3 roblox/map/tools/prep_map.py
Needs numpy, scipy and Pillow. The output is deterministic (fixed seed).
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
IMG = os.path.join(ROOT, "static", "aster-eve-map.jpg")
OUT = os.path.join(ROOT, "roblox", "map", "src", "MapData.lua")
PREVIEW = os.environ.get("MAP_PREVIEW")  # optional path for a top-down preview png

CELL = 48          # studs between height samples
NX, NZ = 341, 256  # cells; the world is NX*CELL by NZ*CELL studs (16368 x 12288)
SEED = 7
rng = np.random.default_rng(SEED)

# ---------------------------------------------------------------- image
im = np.asarray(Image.open(IMG).convert("RGB")).astype(np.float32)
IH, IW, _ = im.shape
# average the image down to one colour per vertex (NX+1 by NZ+1)
small = np.asarray(Image.fromarray(im.astype(np.uint8)).resize((NX + 1, NZ + 1), Image.BOX)).astype(np.float32)
R, G, B = small[..., 0], small[..., 1], small[..., 2]
LUM = (R + G + B) / 3

# percent coordinates of every vertex
PX = np.linspace(0, 100, NX + 1)[None, :].repeat(NZ + 1, 0)
PY = np.linspace(0, 100, NZ + 1)[:, None].repeat(NX + 1, 1)


def box(x0, y0, x1, y1, warp=True):
    """Rectangle in percent; its edges are wobbled by noise so regions do not meet in straight lines."""
    X, Y = (WX, WY) if warp else (PX, PY)
    return (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1)


def ellipse(cx, cy, rx, ry):
    return ((PX - cx) / rx) ** 2 + ((PY - cy) / ry) ** 2 <= 1


def ellipse_d(cx, cy, rx, ry):
    return np.sqrt(((PX - cx) / rx) ** 2 + ((PY - cy) / ry) ** 2)


def polyline_dist(pts):
    """Distance (in percent units, x scaled to y) from each vertex to a polyline."""
    d = np.full(PX.shape, 1e9, np.float32)
    ax = 100.0 / 100.0
    for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
        vx, vy = x1 - x0, y1 - y0
        L2 = vx * vx + vy * vy
        t = np.clip(((PX - x0) * vx + (PY - y0) * vy) / L2, 0, 1)
        dx = PX - (x0 + t * vx)
        dy = PY - (y0 + t * vy)
        d = np.minimum(d, np.sqrt((dx * ax) ** 2 + dy ** 2))
    return d


def noise(scale, octaves=4, seed=0):
    """Smooth fractal noise in 0..1 on the vertex grid; scale = feature size in vertices."""
    r = np.random.default_rng(SEED + seed)
    out = np.zeros((NZ + 1, NX + 1), np.float32)
    amp, tot = 1.0, 0.0
    s = scale
    for _ in range(octaves):
        gh, gw = int((NZ + 1) / s) + 3, int((NX + 1) / s) + 3
        g = r.random((gh, gw)).astype(np.float32)
        up = ndi.zoom(g, ((NZ + 1 + 2 * s) / gh, (NX + 1 + 2 * s) / gw), order=3)
        out += amp * up[: NZ + 1, : NX + 1]
        tot += amp
        amp *= 0.5
        s = max(1.0, s / 2)
    out /= tot
    out = (out - out.min()) / (out.max() - out.min())
    return out


n_low = noise(40, 4, 1)
n_mid = noise(14, 4, 2)
n_fine = noise(5, 3, 3)
ridged = 1 - np.abs(noise(10, 4, 4) * 2 - 1)
ridged2 = 1 - np.abs(noise(6, 3, 5) * 2 - 1)
WX = PX + (noise(18, 3, 11) - 0.5) * 6
WY = PY + (noise(18, 3, 12) - 0.5) * 6

# ---------------------------------------------------------------- land / water
water = (B > R + 6) & (G > R + 4) & (LUM < 175)
# map labels drawn over the sea read as land: clear them
for b in [box(0, 38, 20, 66), box(84, 72, 100, 80), box(0, 22, 4, 30)]:
    water |= b & ~ellipse(12.5, 73, 5.5, 6.5)
water &= ~box(19, 0, 57, 11, warp=False)   # the snow forest along Beleth's top edge
land = ~water
# snow peaks read as water: fill small lakes inside the land
lab, n = ndi.label(~land)
sizes = ndi.sum(np.ones_like(lab), lab, range(n + 1))
for k in range(1, n + 1):
    comp = lab == k
    touches = comp[0].any() or comp[-1].any() or comp[:, 0].any() or comp[:, -1].any()
    if not touches and sizes[k] < 260:
        land |= comp
# remove specks of "land" in the sea (text, dotted ship routes) but keep real islets
lab, n = ndi.label(land)
sizes = ndi.sum(np.ones_like(lab), lab, range(n + 1))
for k in range(1, n + 1):
    if sizes[k] < 5:
        land[lab == k] = False
land = ndi.binary_closing(land, iterations=1) | land
land = ndi.binary_opening(land, iterations=1)
# hand-placed islands the image does not show clearly
land |= ellipse(6.2, 33.5, 2.0, 2.6)          # StormWall's rock
land |= ellipse(12.5, 73, 4.2, 5.0) & ~water | ellipse(12.5, 73, 3.0, 4.0)  # the Bound Isle

# the Sunless Sea: a dark crater sea
sunless = ellipse(75.5, 57, 15.5, 15.5)
land &= ~sunless

# ---------------------------------------------------------------- biomes
# codes: g grass, f forest, w wine fields, b beach, p snow pine (Beleth), m mountain (Colum),
# v volcanic rock, l lava, k Amaria mountains, j Amaria valley, r Amaria bloom, d glass desert,
# a ash waste, h Kairos green, q Bound Isle jungle, x storm rock, o ocean, s sunless sea
biome = np.full(land.shape, "g", dtype="<U1")

dark_green = (LUM < 72) & (G >= R * 0.85)
biome[dark_green] = "f"
beleth_w = box(0, 12, 28, 40)
biome[beleth_w & (LUM < 80)] = "f"
biome[box(0, 0, 58, 13)] = "p"
wine = box(24, 45, 42, 60) & (R > G + 22) & (R > 95)
wine = ndi.binary_closing(wine, iterations=2) & box(24, 45, 42, 60)
biome[wine] = "w"

colum_ridge = [(20, 24), (25, 21.5), (31, 20), (38, 18.5), (45, 19), (52, 18), (57, 20), (61, 24)]
colum_d = polyline_dist(colum_ridge)
colum = colum_d < 6 + (noise(8, 3, 13) - 0.5) * 3
biome[colum] = "m"

volc_d = ellipse_d(74, 13, 17, 16)
volc = (volc_d < 1) & ~colum
biome[volc] = "v"
lava = volc & (R > 165) & (G > 70) & (B < 70)
lava = ndi.binary_dilation(lava, iterations=1) & volc
biome[lava] = "l"

amaria_ring = [(17, 84), (21, 78), (28, 74), (36, 73.5), (44, 74.5), (49, 79), (50, 86), (47, 93), (41, 98)]
amaria_d = polyline_dist(amaria_ring)
valley = ellipse_d(34, 85, 12, 9) + (n_mid - 0.5) * 0.5 < 1
biome[box(14, 72, 52, 100)] = "k"
biome[valley] = "j"
bloom = valley & ((noise(6, 3, 14) > 0.64) | ((R > G + 25) & (B > G - 5)))
biome[bloom] = "r"

desert = (box(0, 76, 17, 100) | (box(37, 88, 51, 100) & (LUM > 120))) & ~valley
biome[desert] = "d"
wastes = box(49, 70, 79, 100) & ~box(37, 88, 51, 100)
biome[wastes & ~(box(49, 70, 56, 76))] = "a"
biome[box(76, 70, 100, 98)] = "h"
biome[ellipse(12.5, 73, 6, 7)] = "q"
biome[ellipse(6.2, 33.5, 3, 3.5)] = "x"

# beaches: land next to open water, in the mild regions only
coast = land & ndi.binary_dilation(~land & ~sunless, iterations=1)
mild = np.isin(biome, ["g", "f", "w", "p", "h", "q"])
biome[coast & mild] = "b"

# ---------------------------------------------------------------- heights
dist_land = ndi.distance_transform_edt(land)       # in vertices, inland distance
dist_sea = ndi.distance_transform_edt(~land)       # seaward distance

h = np.zeros(land.shape, np.float32)
coast_ramp = np.minimum(dist_land, 12) * 2.2
h += 3 + coast_ramp + n_low * 30 + n_mid * 14

# Beleth rises toward the snow
h += np.where(box(0, 0, 60, 14), (14 - np.minimum(PY, 14)) * 9, 0)

# the Colum: a ridge with peaks
colum_w = np.clip(1 - colum_d / 8, 0, 1) ** 1.4
h += colum_w * (220 + 650 * ridged * (0.55 + 0.45 * n_mid) + 120 * ridged2)

# volcanoes: cones over the lava fields
volc_w = np.clip(1 - volc_d, 0, 1) ** 0.8
h += volc_w * (120 + 260 * ridged2 + 140 * n_mid)
for cx, cy, rad, ht in [(66, 9, 4.5, 520), (73, 14, 5.5, 640), (80, 8, 4.5, 480), (70, 22, 4, 420), (83, 18, 4, 380)]:
    d = ellipse_d(cx, cy, rad * 0.75, rad)
    cone = np.clip(1 - d, 0, 1) ** 1.3 * ht
    crater = np.clip(1 - d / 0.22, 0, 1) * ht * 0.35
    h += cone - crater
    biome[(d < 0.22) & volc] = "l"

# Amaria: a mountain ring around a sunken valley
amaria_w = np.clip(1 - amaria_d / 7, 0, 1) ** 1.2 * box(12, 70, 54, 100)
h += amaria_w * (140 + 380 * ridged * (0.5 + 0.5 * n_mid))
h = np.where(valley, h * 0.45 + 18, h)

# the Wastes: spiky ash ridges; the desert: long dunes
h = np.where(biome == "a", h * 0.6 + 40 * ridged2, h)
dune = (np.sin((PX * 1.6 + PY * 0.8) * 1.3 + n_mid * 6) * 0.5 + 0.5)
h = np.where(biome == "d", 6 + dune * 18 + n_low * 22, h)
h = np.where(biome == "q", h + 50 * n_mid + 30 * ridged2, h)
h = np.where(biome == "x", h + 70 * n_fine, h)
h = np.where(biome == "b", np.minimum(h, 3 + dist_land * 1.5), h)

# smooth biome seams, then add back fine relief
h = ndi.gaussian_filter(h, 0.9)
h += (n_fine - 0.5) * np.where(np.isin(biome, ["m", "v", "k"]), 40, 6)

# sea floor
sea_floor = -6 - np.minimum(dist_sea, 10) * 6
h = np.where(land, np.maximum(h, 1.5), sea_floor)
h = np.where(sunless, -10 - np.minimum(dist_sea, 6) * 8, h)
biome[~land] = "o"
biome[sunless] = "s"


def to_grid(px, py):
    return px / 100 * NX, py / 100 * NZ


def world(px, py):
    gx, gz = to_grid(px, py)
    return round((gx - NX / 2) * CELL, 1), round((gz - NZ / 2) * CELL, 1)


# ---------------------------------------------------------------- places
# Map positions are read off the map image (percent of width / height).
# style picks the builder's town recipe; size is a radius in studs.
LOCATIONS = [
    ("Auramvale", "city", 40.0, 45.6, "grand", 300),
    ("Astorre City", "city", 36.7, 26.5, "mountain", 200),
    ("Vessina Sangrata", "city", 34.2, 55.6, "gothic", 230),
    ("Lumengard", "city", 43.3, 66.7, "fortress", 240),
    ("Arrendell", "city", 53.9, 71.9, "elven", 200),
    ("Hearthholm", "settlement", 42.6, 56.5, "hearth", 110),
    ("PC Settlement", "settlement", 32.5, 65.9, "village", 110),
    ("Brewham", "town", 33.3, 39.6, "village", 150),
    ("Siren's End", "city", 60.4, 38.3, "bones", 180),
    ("AshenFell", "town", 57.3, 15.2, "basalt", 150),
    ("Houlgate", "town", 19.3, 17.5, "nordic", 130),
    ("Dalbry", "town", 16.5, 28.7, "nordic", 140),
    ("Axholm", "town", 19.2, 36.7, "nordic", 140),
    ("Coppmansthorpe", "stronghold", 31.0, 7.0, "nordic", 140),
    ("Yaegnte", "camps", 46.0, 10.5, "camp", 120),
    ("Onsrun", "town", 57.0, 9.0, "basalt", 130),
    ("StormWall", "city", 6.2, 33.5, "storm", 120),
    ("The Bound Isle", "island", 12.5, 72.8, "golem", 150),
    ("The City of Kairos", "city", 80.4, 77.2, "obsidian", 200),
]

ROADS = [
    ("The Gilded Path", "gilded", [(36.7, 27.5), (37.6, 30.5), (39.2, 33.3), (40.0, 38.9), (40.0, 44.0),
                                   (41.1, 49.6), (41.6, 53.0), (41.9, 56.5), (41.7, 61.5), (42.2, 64.4), (43.3, 66.4)]),
    ("Brewham Road", "dirt", [(33.3, 39.6), (36.0, 41.5), (38.5, 43.6), (40.0, 45.0)]),
    ("Wine Road", "dirt", [(40.0, 46.0), (37.5, 50.5), (35.2, 54.0), (34.2, 55.6)]),
    ("Settlement Road", "dirt", [(32.5, 65.9), (35.0, 64.6), (38.5, 65.0), (41.3, 66.5), (43.3, 66.7)]),
    ("Vessina South Road", "dirt", [(34.2, 55.6), (33.8, 60.0), (32.9, 63.5), (32.5, 65.9)]),
    ("Arrendell Road", "dirt", [(43.3, 66.7), (47.0, 67.8), (50.5, 69.5), (53.9, 71.9)]),
    ("East Road", "dirt", [(40.0, 45.6), (44.0, 44.5), (48.5, 42.0), (52.0, 40.0)]),
    ("Northwest Road", "dirt", [(36.7, 26.5), (31.0, 25.5), (25.5, 22.0), (19.3, 17.5)]),
    ("Coast Road", "dirt", [(19.3, 17.5), (17.0, 23.0), (16.5, 28.7), (18.0, 33.0), (19.2, 36.7)]),
    ("Axholm Road", "dirt", [(19.2, 36.7), (24.0, 37.0), (28.5, 38.5), (33.3, 39.6)]),
]

RIVERS = [
    ("River of Wine", "wine", [(39.0, 50.2), (36.5, 51.2), (33.5, 52.3), (30.5, 53.4), (28.0, 54.3), (26.0, 55.3), (24.0, 56.5)]),
]

# flatten ground under towns (keep them above the sea) and along roads
for name, kind, px, py, style, size in LOCATIONS:
    gx, gz = to_grid(px, py)
    rad = size / CELL + 1.5
    yy, xx = np.mgrid[0:NZ + 1, 0:NX + 1]
    d = np.sqrt((xx - gx) ** 2 + (yy - gz) ** 2)
    inner = d <= rad
    if not inner.any():
        continue
    target = float(np.median(h[inner]))
    target = max(target, 6.0)
    if style == "mountain":
        target = min(target, 140.0)
    w = np.clip((rad + 3 - d) / 3, 0, 1)
    h = h * (1 - w) + target * w
    land |= inner
    biome[inner & np.isin(biome, ["o", "s", "b"])] = "g"

road_mask = np.zeros(land.shape, bool)
for name, kind, pts in ROADS:
    d = polyline_dist(pts)
    near = d < 0.9
    road_mask |= near
    blurred = ndi.gaussian_filter(h, 2.5)
    w = np.clip(1 - d / 0.9, 0, 1) * 0.85
    h = h * (1 - w) + blurred * w
for name, kind, pts in RIVERS:
    d = polyline_dist(pts)
    w = np.clip(1 - d / 1.1, 0, 1)
    blurred = ndi.gaussian_filter(h, 3)
    h = h * (1 - w) + (blurred - 7 * np.clip(1 - d / 0.45, 0, 1)) * w
    biome[(d < 0.6) & land & (biome != "w")] = "w"
h = np.where(land, np.maximum(h, 1.5), h)
h = np.where(land, h, np.minimum(h, -3))

# ---------------------------------------------------------------- write
ALPH = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
H_OFF, H_STEP = 120.0, 0.5   # stored value = (h + H_OFF) / H_STEP, 0..4095


def enc_heights(a):
    q = np.clip(np.round((a + H_OFF) / H_STEP), 0, 4095).astype(int)
    out = []
    for v in q.ravel():
        out.append(ALPH[v >> 6] + ALPH[v & 63])
    return "".join(out)


def chunk(s, n=200):
    return "\n".join(s[i:i + n] for i in range(0, len(s), n))


# biome per cell = majority of its 4 corner vertices (prefer land)
cell_b = np.empty((NZ, NX), dtype="<U1")
corners = np.stack([biome[:-1, :-1], biome[:-1, 1:], biome[1:, :-1], biome[1:, 1:]], -1)
for z in range(NZ):
    for x in range(NX):
        c = list(corners[z, x])
        landc = [k for k in c if k not in "os"]
        if len(landc) >= 2:
            c = landc
        cell_b[z, x] = max(set(c), key=c.count)

biome_s = "".join(cell_b.ravel())
height_s = enc_heights(h)


def lua_str(s):
    return "[[\n" + chunk(s) + "\n]]"


lines = ["-- Generated by roblox/map/tools/prep_map.py from static/aster-eve-map.jpg. Do not edit by hand.",
         "return {",
         f"\tcell = {CELL}, nx = {NX}, nz = {NZ},",
         f"\theightOffset = {H_OFF}, heightStep = {H_STEP},",
         "\tlocations = {"]
for name, kind, px, py, style, size in LOCATIONS:
    wx, wz = world(px, py)
    lines.append(f'\t\t{{ name = "{name}", kind = "{kind}", style = "{style}", x = {wx}, z = {wz}, size = {size} }},')
lines.append("\t},")
lines.append("\troads = {")
for name, kind, pts in ROADS:
    ws = ", ".join("{%s, %s}" % world(px, py) for px, py in pts)
    lines.append(f'\t\t{{ name = "{name}", kind = "{kind}", points = {{ {ws} }} }},')
lines.append("\t},")
wa, wb = world(37.4, 71.7), world(46.8, 72.3)
lines.append(f"\twall = {{ from = {{{wa[0]}, {wa[1]}}}, to = {{{wb[0]}, {wb[1]}}}, height = 110 }},")
lines.append("\trivers = {")
for name, kind, pts in RIVERS:
    ws = ", ".join("{%s, %s}" % world(px, py) for px, py in pts)
    lines.append(f'\t\t{{ name = "{name}", kind = "{kind}", points = {{ {ws} }} }},')
lines.append("\t},")
lines.append("\tbiome = " + lua_str(biome_s) + ",")
lines.append("\theight = " + lua_str(height_s) + ",")
lines.append("}")
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w") as f:
    f.write("\n".join(lines) + "\n")
print("wrote", OUT, os.path.getsize(OUT), "bytes;", "land cells", int((cell_b != "o").sum() - (cell_b == "s").sum()))

if PREVIEW:
    pal = {"g": (110, 150, 70), "f": (60, 110, 50), "w": (150, 40, 50), "b": (220, 200, 150), "p": (200, 215, 220),
           "m": (130, 120, 110), "v": (60, 55, 55), "l": (255, 110, 20), "k": (120, 95, 80), "j": (90, 120, 60),
           "r": (210, 100, 170), "d": (225, 205, 160), "a": (85, 85, 85), "h": (60, 90, 55), "q": (70, 140, 80),
           "x": (110, 110, 130), "o": (40, 100, 130), "s": (10, 10, 15)}
    img = np.array([[pal[c] for c in row] for row in cell_b], np.float32)
    hc = (h[:-1, :-1] + h[1:, 1:]) / 2
    gy, gxx = np.gradient(hc)
    shade = np.clip(1 + (gxx - gy) * 0.02, 0.55, 1.35)[..., None]
    img = img * shade
    img[road_mask[:-1, :-1]] = (235, 200, 60)
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).resize((NX * 3, NZ * 3), Image.NEAREST).save(PREVIEW)
