"""Bakes the seabed and the distance to the shore for the sea's code, and the new tidal ground for the map.

Usage: python3 make_sea_field.py <ground20.npy> <heightplan.json> <config.json> <out dir for Lua> <out dir for data>
ground20.npy: tallest ElysiumMap.Ground surface per 20 studs, from x -24600, z -18800 (-999 = no ground there).
config.json: SeaConfig as JSON (tools/config_json.luau). Writes SeaBedData.lua, SeaShoreData.lua and bed20.npy.
"""
import json
import sys

import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom

X0, Z0, C = -24600, -18800, 20
A64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"


def noise(shape, size, seed):
    r = np.random.default_rng(seed).random((int(shape[0] / size) + 4, int(shape[1] / size) + 4))
    z, x = np.mgrid[0 : shape[0], 0 : shape[1]] / size
    return map_coordinates(r, [z + 1, x + 1], order=3, mode="nearest") * 2 - 1


def smooth(a):
    a = np.clip(a, 0, 1)
    return a * a * (3 - 2 * a)


def route(near, item, far):
    """Points every 40 studs from the shore next to the place out to `far` studs from land."""
    gz, gx = np.gradient(gaussian_filter(near, 8))
    row, col = (item["z"] - Z0) / C - 0.5, (item["x"] - X0) / C - 0.5
    line = []
    for _ in range(400):
        at = lambda a: float(map_coordinates(a, [[row], [col]], order=1, mode="nearest")[0])
        s = at(near)
        if s > -20:
            line.append((X0 + (col + 0.5) * C, Z0 + (row + 0.5) * C))
        if s > far:
            break
        dz, dx = at(gz), at(gx)
        m = max(float(np.hypot(dz, dx)), 1e-6)
        row, col = row + dz / m * 2, col + dx / m * 2
    return line


def main(ground, plan, config, lua, data):
    g = np.load(ground)
    d = json.load(open(plan))
    cfg = json.load(open(config))
    p = np.array(d["heights"], np.float32).reshape(d["h"], d["w"])
    zz, xx = np.mgrid[0 : g.shape[0], 0 : g.shape[1]]
    x, z = X0 + (xx + 0.5) * C, Z0 + (zz + 0.5) * C
    k = d["cfg"]["layoutScale"]  # the plan's grid is drawn before the world was scaled down
    p20 = map_coordinates(p, [(z / k - Z0) / 100, (x / k - X0) / 100], order=1, mode="constant", cval=-320)
    # Outside the built ground the plan's land does not exist in the game.
    bed = np.where(g > -900, g, np.where(p20 < 0, p20, np.where(np.abs(x) < 19400, 60, -250)))
    land = bed >= 0
    sd = np.where(land, -distance_transform_edt(land), distance_transform_edt(~land)) * C
    near = gaussian_filter(sd, 3)
    soft = gaussian_filter(sd, 6)
    # new tidal ground
    mask = np.zeros_like(bed)
    width = np.full_like(bed, 900.0)
    for b in cfg["Beaches"]:
        m = 1 - smooth((np.hypot(x - b["x"], z - b["z"]) - b["r"]) / 500)
        width = np.where(m > mask, b["w"], width)
        mask = np.maximum(mask, m)
    s = near * 1000 / width
    n1, n2, n3 = noise(bed.shape, 22, 1), noise(bed.shape, 9, 2), noise(bed.shape, 4, 3)
    flat = np.where(s < 70, 3.2 - s / 15, -1.47 - (s - 70) / 37)
    flat = np.where(s > 1000, flat - ((s - 1000) / 9), flat)
    calm = smooth(s / 160)
    flat += calm * (1.3 * np.sin(s / 62 + 2.5 * n1) + 0.5 * n3)
    creek = 1 - smooth(np.abs(n2 + 0.35 * n1) / 0.13)
    flat -= creek * 3.2 * smooth((s - 60) / 250) * (1 - smooth((s - 900) / 150))
    reef = smooth((n1 * 0.6 + n2 * 0.7 - 0.28) / 0.12) * smooth((s - 380) / 160) * (1 - smooth((s - 930) / 120))
    flat += reef * (3.4 + 1.2 * n3)
    flat = np.where(mask > 0.02, flat - (1 - mask) * 40, -999)
    # ships keep a deep way in; it follows the slope of the shore distance
    routes = []
    for item in cfg["Channels"]:
        line = route(near, item, 1400)
        d2 = np.min([np.hypot(x - a, z - b) for a, b in line], axis=0)
        in_way = 1 - smooth((d2 - item["width"] / 2 + 12) / 24)
        flat = np.where(flat > -900, flat + (np.minimum(flat, item["y"]) - flat) * in_way, flat)
        routes.append((item, line))
    made = (flat > bed) & (near > -30) & (near < 1400) & (flat > -90)
    out = np.where(made, np.maximum(bed, flat), bed).astype(np.float32)
    np.savez_compressed(f"{data}/bed20.npz", bed=out, made=made, reef=(reef * made).astype(np.float32), shore=near.astype(np.float32))
    # bed: 100-stud cells, one character, fine near the surface: h = 24 - (v/63)^2 * 344
    grid = lambda q: float(map_coordinates(out, [[(q[1] - Z0) / C - 0.5], [(q[0] - X0) / C - 0.5]], order=1)[0])
    json.dump([{"name": r[0]["name"], "width": r[0]["width"], "points": [[round(float(q[0])), round(grid(q), 1), round(float(q[1]))] for q in r[1]]}
               for r in routes], open(f"{data}/channels.json", "w"))
    k = 5
    H, W = bed.shape[0] // k, bed.shape[1] // k
    b100 = out[: H * k, : W * k].reshape(H, k, W, k).mean((1, 3))
    v = np.clip(np.round(np.sqrt(np.clip((24 - b100) / 344, 0, 1)) * 63), 0, 63).astype(int)
    write(f"{lua}/SeaBedData.lua", "height of the seabed (and of the first land) per 100 studs", 100, W, H,
          "".join(A64[i] for i in v.ravel()), "one character v per cell: height = 24 - (v / 63)^2 * 344")
    # shore: 200-stud cells, two characters, 2-stud steps, offset 400
    s200 = soft[5::10, 5::10]
    q = np.clip(np.round((s200 + 400) / 2), 0, 4095).astype(int)
    write(f"{lua}/SeaShoreData.lua", "distance to the shore per 200 studs (sea positive)", 200, q.shape[1], q.shape[0],
          "".join(A64[i >> 6] + A64[i & 63] for i in q.ravel()), "two characters v per cell: distance = v * 2 - 400")
    print("bed cells", W, H, "shore cells", q.shape[1], q.shape[0], "new ground km2-ish cells", int(made.sum()))


def write(path, what, cell, w, h, text, code):
    body = "\n".join(text[i : i + 400] for i in range(0, len(text), 400))
    open(path, "w").write(f"""--!strict
-- Purpose: {what} (generated by roblox/sea/tools/make_sea_field.py, do not edit).
-- Dependencies: none. Public: the table below; SeaField decodes Text ({code}).
return {{
	Cell = {cell},
	X0 = {X0},
	Z0 = {Z0},
	Width = {w},
	Height = {h},
	Text = [[
{body}]],
}}
""")


main(*sys.argv[1:])
