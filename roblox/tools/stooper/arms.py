#!/usr/bin/env python3
"""python3 arms.py SCENE.json GEO.json [STEP] : how close does the skin of a long arm come to the skin of the first leg beside it, or to the head?
Studs, over every STEP-th frame (default 3); fails below 0.03. GEO.json: tools/keeper/geo.cjs."""
import json, sys
import numpy as np
from scipy.spatial import cKDTree
D, G, step = json.load(open(sys.argv[1])), json.load(open(sys.argv[2])), int(sys.argv[3]) if len(sys.argv) > 3 else 3
names, men = D["names"], D.get("men", 1)
skin = {}
for q in G.values():
    v, si, sw = np.array(q["v"]).reshape(-1, 3), np.array(q["si"]).reshape(-1, 4), np.array(q["sw"]).reshape(-1, 4)
    main = np.array(q["bones"])[si[np.arange(len(si)), sw.argmax(1)]]
    for limb, starts in {"ArmLeft": ("ArmLeft",), "ArmRight": ("ArmRight",), "LegLeft": ("Leg1Left",), "LegRight": ("Leg1Right",), "Head": ("Head", "Keel", "Knead")}.items():
        pick = np.array([m.startswith(starts) for m in main])
        if pick.any(): skin[limb] = (v[pick], np.vectorize(lambda b, bones=q["bones"]: names.index(bones[b]))(si[pick]), sw[pick])


def pose(limb, frame):
    v, bones, w = skin[limb]
    f = np.array(frame[15 * men * 7:-3]).reshape(-1, 7)
    out = np.zeros_like(v)
    for k in range(4):
        p, (a, b, c, d) = f[bones[:, k], :3], f[bones[:, k], 3:].T
        r = v - np.array([D["pivots"][n] for n in names])[bones[:, k]]
        u = np.stack([b, c, d], 1)
        out += w[:, k:k + 1] * (p + r + 2 * np.cross(u, np.cross(u, r) + a[:, None] * r))
    return out


worst = {}
for i in range(0, len(D["frames"]), step):
    at = {limb: pose(limb, D["frames"][i]) for limb in skin}
    for side in ("Left", "Right"):
        for other in ("Leg" + side, "Head"):
            gap = cKDTree(at[other]).query(at["Arm" + side])[0].min()
            key = f"Arm{side} to {other}"
            if gap < worst.get(key, (9,))[0]: worst[key] = (gap, i)
for key, (gap, i) in worst.items(): print(f"{key}: {gap:.2f} studs at frame {i}")
sys.exit(min(g for g, _ in worst.values()) < 0.03)
