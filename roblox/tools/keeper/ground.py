#!/usr/bin/env python3
"""python3 ground.py SCENE.json GEO.json [STEP]: how near each part of a Keeper without a sleeper comes to the ground, and how high it stands (studs)."""
import json, re, sys
import numpy as np
from parts import skin
d, mesh = json.load(open(sys.argv[1])), skin(sys.argv[2])
step = int(sys.argv[3]) if len(sys.argv) > 3 else 3
F = np.array(d["frames"])[::step, 15 * 7:-3].reshape(-1, len(d["names"]), 7)
v, sw, si = (np.array(mesh[k]).reshape(-1, n) for k, n in (("v", 3), ("sw", 4), ("si", 4)))
at = [d["names"].index(b) for b in mesh["bones"]]
w, x, y, z = np.moveaxis(F[:, :, 3:], 2, 0)
up = np.stack([2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)], 2)  # the row of each turn that gives the height
high = np.zeros((len(F), len(v)))
for k, bone in enumerate(mesh["bones"]):
    weight = (sw * (si == k)).sum(1)
    use = weight > 0
    high[:, use] += weight[use] * ((v[use] - d["pivots"][bone]) @ up[:, at[k]].T + F[:, at[k], 1]).T
kind = [re.sub(r"(Left|Right)?\d*(Tip)?$", "", mesh["bones"][k]) if not mesh["bones"][k].startswith("Plate") else mesh["bones"][k] for k in si[np.arange(len(v)), sw.argmax(1)]]
for name in sorted(set(kind)):
    h = high[:, [k == name for k in kind]]
    low, f = h.min(1), h.min(1).argmin()
    print(f"{name:14} lowest {low[f]:6.2f} (frame {f * step}), mostly {np.median(low):5.2f}; highest {h.max():5.2f}, mostly {np.median(h.max(1)):5.2f}")
