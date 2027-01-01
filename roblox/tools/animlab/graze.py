#!/usr/bin/env python3
"""python3 graze.py MODELS.json record.json [LIMIT=0.1]   Takes the last grazes out of a solved film, in place.

Round every frame in which something still sinks in deeper than LIMIT, an elbow or a knee swings about the line from its root to its end
(hands, feet and weapon stay where they are), and if that is not enough the chest leans a little. Eased in and out over ten frames."""
import json, sys
import numpy as np
import clip

WIDE, LIMIT = 10, float(sys.argv[3]) if len(sys.argv) > 3 else 0.1
I, UPPER = clip.I, [clip.I[k] for k in "W N RS RE RW LS LE LW".split()] + [15, 16]
models, path = json.load(open(sys.argv[1])), sys.argv[2]
rec = json.load(open(path))

def turn(v, a):
    v = v / np.linalg.norm(v); K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K
def quat(a, v): return np.r_[np.cos(a / 2), np.sin(a / 2) * v / np.linalg.norm(v)]
def times(a, b):
    w, x, y, z = a; W, X, Y, Z = b
    return np.array([w * W - x * X - y * Y - z * Z, w * X + x * W + y * Z - z * Y, w * Y - x * Z + y * W + z * X, w * Z + x * Y - y * X + z * W])
def swing(f, parts, at, axis, a):
    m, q = turn(axis, a), quat(a, axis)
    for i in parts: f[i, :3] = at + m @ (f[i, :3] - at); f[i, 3:] = times(q, f[i, 3:])
def end(f, key, side):  # the top (1) or bottom (-1) of a limb
    i = I[key]; return f[i, :3] + clip.rot(f[i, 3:])[:, 1] * side * clip.SIZE[i][1] / 2
EDGES = [m[0] for m in rec["marks"]] + [len(rec["frames"]) - 1]


def bent(F, at, how, size):
    G = F.copy()
    for n in range(max(0, at - WIDE), min(len(F), at + WIDE + 1)):
        a, f = np.radians(size) * (0.5 + 0.5 * np.cos(np.pi * (n - at) / WIDE)) * min(1, min(abs(n - b) for b in EDGES) / 4), G[n]  # a clip's first frame stays: that is where the one before it ends
        if how in ("RH", "LH", "RS", "LS"):
            low = how[0] + ("K" if how[1] == "H" else "E")
            p = end(f, how, 1); swing(f, [I[how], I[low]], p, end(f, low, -1) - p, a)
        else:
            m = clip.rot(f[I["R"], 3:]); swing(f, UPPER, end(f, "W", -1), m[:, "xyz".index(how)], a)
    return G
def cost(F):
    o = clip.pairs(models, dict(rec, frames=F.reshape(len(F), -1)))
    for (a, n), (b, _) in zip(rec["marks"], rec["marks"][1:] + [[len(F), ""]]):
        if rec.get("info", {}).get(n, [""])[-1] == "air" and "weapon in floor" in o: o["weapon in floor"][a:b] = 0
    q = np.stack(list(o.values()))
    first = rec["marks"][0][0]; q[:, :first] = 0
    return q

F = np.array(rec["frames"], float).reshape(len(rec["frames"]), 17, 7)
for _ in range(8):
    q = cost(F); over = np.clip(q - LIMIT + 0.005, 0, None); total = over.sum()
    if q.max() <= LIMIT: break
    at = int(q.max(0).argmax()); best = None
    for how in ("RH", "LH", "RS", "LS", "x", "y", "z"):
        for size in (-24, -16, -10, -6, -3, -1.5, 1.5, 3, 6, 10, 16, 24):
            if how in "xyz" and abs(size) > 4: continue
            G = bent(F, at, how, size); c = np.clip(cost(G) - LIMIT + 0.005, 0, None).sum() + abs(size) * (3e-4 if len(how) > 1 else 3e-3)
            if best is None or c < best[0]: best = (c, how, size, G)
    if best[0] >= total: print("left at frame", at, "%.2f" % q.max()); break
    print("frame", at, best[1], best[2], "%.3f -> %.3f" % (total, best[0])); F = best[3]
rec["frames"] = [[round(float(v), 4) for v in f] for f in F.reshape(len(F), -1)]
json.dump(rec, open(path, "w"), separators=(",", ":"))
