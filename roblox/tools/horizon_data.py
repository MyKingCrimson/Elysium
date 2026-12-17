"""Writes roblox/src/shared/HorizonData.lua from the map remake's heightplan.json.

Usage: python3 roblox/tools/horizon_data.py <heightplan.json> [out.lua]

The horizon ring (HorizonRing.lua) paints the far land from this coarse height map. Cells
are CELL studs; each holds the HIGHEST height of the plan's cells inside it, so ridges and
peaks keep their outline. Heights are packed two characters per cell (base 64, whole studs,
offset by OFFSET) into one string, decoded once on the client.
"""
import json
import sys

import numpy as np

CELL = 200
OFFSET = 512
ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"


def main(src, out):
    d = json.load(open(src))
    h = np.array(d["heights"], np.float32).reshape(d["h"], d["w"])
    c = d["cfg"]
    k = CELL // c["cell"]
    rows, cols = h.shape[0] // k, h.shape[1] // k
    pooled = h[: rows * k, : cols * k].reshape(rows, k, cols, k).max(axis=(1, 3))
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
-- API: the table below; HorizonRing decodes Heights (two base-64 characters per cell, row by row).
return {{
	Cell = {CELL}, -- studs per cell
	X0 = {c["x0"]}, -- world X of the first column
	Z0 = {c["z0"]}, -- world Z of the first row
	Width = {cols},
	Height = {rows},
	Offset = {OFFSET}, -- subtracted after decoding
	Alphabet = "{ALPHABET}",
	Heights = [[
{body}]],
}}
"""
    with open(out, "w") as f:
        f.write(lua)
    print(out, cols, rows, len(lua), "bytes; height", pooled.min(), pooled.max())


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "roblox/src/shared/HorizonData.lua")
