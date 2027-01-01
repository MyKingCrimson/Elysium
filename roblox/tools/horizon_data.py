"""Writes roblox/src/shared/HorizonData.lua from the map remake's heightplan.json.

Usage: python3 roblox/tools/horizon_data.py <heightplan.json> <biomes.json> [out.lua]

The horizon ring (HorizonRing.lua) paints the far land from this coarse height map. Cells
are CELL studs of the plan. The world was built at cfg.layoutScale of the plan, so a cell covers
CELL * layoutScale studs of the game; biomes.json is in the game's studs. A corner takes the plan's height there, pulled PEAK of the way to the highest height
round it, so summits survive and valleys stay valleys. Lands holds one character per cell: the
index of its country in Theme.Sky.Horizon.Lands (0 = the open country, then biomes.json in order). Heights are packed two characters per cell (base 64, whole studs,
offset by OFFSET) into one string, decoded once on the client.
"""
import json
import sys

import numpy as np

CELL = 200
OFFSET = 512
PEAK = 0.45
ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"


def main(src, biomes, out):
    d = json.load(open(src))
    h = np.array(d["heights"], np.float32).reshape(d["h"], d["w"])
    c = d["cfg"]
    k = CELL // c["cell"]
    scale = c.get("layoutScale", 1)
    cell, x0, z0 = round(CELL * scale), round(c["x0"] * scale), round(c["z0"] * scale)
    rows, cols = h.shape[0] // k, h.shape[1] // k
    at = h[: rows * k : k, : cols * k : k]
    padded = np.pad(h, 1, mode="edge")
    around = np.max([padded[1 + dz : 1 + dz + h.shape[0], 1 + dx : 1 + dx + h.shape[1]] for dz in (-1, 0, 1) for dx in (-1, 0, 1)], axis=0)
    around = around[: rows * k : k, : cols * k : k]
    pooled = np.where(at > 0, at + (around - at) * PEAK, at)
    zs, xs = np.mgrid[0:rows, 0:cols]
    xs, zs = x0 + (xs + 0.5) * cell, z0 + (zs + 0.5) * cell
    lands, near = np.zeros((rows, cols), int), np.ones((rows, cols))
    for i, b in enumerate(json.load(open(biomes))):
        away = np.hypot(xs - b["x"], zs - b["z"]) / b["r"]
        lands = np.where(away < near, i + 1, lands)
        near = np.minimum(near, away)
    land_text = "".join(ALPHABET[i] for i in lands.ravel())
    land_body = "\n".join(land_text[i:i + 200] for i in range(0, len(land_text), 200))
    v = np.clip(np.round(pooled + OFFSET), 0, 4095).astype(int)
    chars = []
    for value in v.ravel():
        chars.append(ALPHABET[value >> 6] + ALPHABET[value & 63])
    packed = "".join(chars)
    lines = [packed[i:i + 200] for i in range(0, len(packed), 200)]
    body = "\n".join(lines)
    lua = f"""--!strict
-- Elysium: Ringbearers — coarse height map of the whole continent for the horizon ring (generated).
-- Dependencies: none. Made by roblox/tools/horizon_data.py from the map remake's heightplan.json.
-- API: the table below; HorizonRing decodes Heights (two base-64 characters per cell, row by row) and Lands (one per cell).
return {{
	Cell = {cell}, -- studs per cell
	X0 = {x0}, -- world X of the first column
	Z0 = {z0}, -- world Z of the first row
	Width = {cols},
	Height = {rows},
	Offset = {OFFSET}, -- subtracted after decoding
	Alphabet = "{ALPHABET}",
	Heights = [[
{body}]],
	Lands = [[
{land_body}]],
}}
"""
    with open(out, "w") as f:
        f.write(lua)
    print(out, cols, rows, len(lua), "bytes; height", pooled.min(), pooled.max())


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "roblox/src/shared/HorizonData.lua")
