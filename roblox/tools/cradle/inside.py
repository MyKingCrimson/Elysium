#!/usr/bin/env python3
"""python3 inside.py SCENE.json GEO.json [STEP] : how near the hood, the tail and the unborn come to the clear skin (studs, + is on the right side), and how deep her skin goes into the floor.
GEO.json: tools/keeper/geo.cjs with MODEL=Cradle (Tail Front Head Brood Larva Veil)."""
import json, sys
import numpy as np
D, G = json.load(open(sys.argv[1])), json.load(open(sys.argv[2])); step = int(sys.argv[3]) if len(sys.argv) > 3 else 1
g = D["groups"][0]; names, first = g["names"], 105 * D["men"]
def turn(q):
    w, x, y, z = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)], [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)], [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]])
def skin(mesh, F):
    m = G[mesh]; v = np.array(m["v"]).reshape(-1, 3); si, sw = np.array(m["si"]).reshape(-1, 4), np.array(m["sw"]).reshape(-1, 4)
    out = np.zeros_like(v); w = sw / sw.sum(1)[:, None]
    for b, name in enumerate(m["bones"]):
        q = F[first + 7 * names.index(name):][:7]; at = (v - g["pivots"][name]) @ turn(q[3:]).T + q[:3]
        out += at * (w * (si == b)).sum(1)[:, None]
    return out
owner = {m: np.array(G[m]["bones"])[np.array(G[m]["si"]).reshape(-1, 4)[:, 0]] for m in G}
worst = {}
for f in range(0, len(D["frames"]), step):
    F = np.array(D["frames"][f]); veil = skin("Veil", F); mid = (veil.max(0) + veil.min(0)) / 2
    way = veil - mid; far = np.linalg.norm(way, axis=1); way /= far[:, None]
    def out(p):  # studs outside the veil: against its nearest point in the same direction
        d = p - mid; r = np.linalg.norm(d, axis=1); return r - far[np.argmax((d / r[:, None]) @ way.T, 1)]
    head, larva, tail, front, brood = (skin(m, F) for m in ("Head", "Larva", "Tail", "Front", "Brood"))
    unborn = np.array([n.startswith(("Larva", "Curl", "Crown", "Scale", "Bud")) for n in owner["Larva"]])
    cups = np.array([n.endswith("D") for n in owner["Larva"]])
    lash = np.array([n.startswith("Lash") for n in owner["Brood"]])
    for k, x in {"hood outside": out(head).min(), "body outside": min(out(tail).min(), out(front).min()), "brood outside": out(brood[~lash]).min(), "unborn inside": -out(larva[unborn]).max(), "cups off the skin at most": -np.abs(out(larva[cups])).max(),
                 "hood over the unborn": min(np.linalg.norm(head[::7][:, None] - larva[unborn][::9][None], axis=2).min(1)), "floor": min(tail[:, 1].min(), front[:, 1].min())}.items():
        if k not in worst or x < worst[k][0]: worst[k] = (x, f)
    if f == 0: print("at first:", {k: round(float(v[0]), 2) for k, v in worst.items()})
print("nearest:", {k: (round(float(x), 2), f) for k, (x, f) in worst.items()})
