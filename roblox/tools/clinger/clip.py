#!/usr/bin/env python3
"""python3 clip.py SCENE.json GEO.json [fed]   How deep each part of the clinger goes into whoever is there and into the floor, and clingers into each other; worst first.
With `fed` GEO.json is the fed body and only its frames count. Legs and feelers may go in by about their own thickness (they grip)."""
import json, sys
import numpy as np
d, g = json.load(open(sys.argv[1])), json.load(open(sys.argv[2]))
g = g.get("Body") or g
V = np.array(g["v"]).reshape(-1, 3); si = np.array(g["si"]).reshape(-1, 4); sw = np.array(g["sw"]).reshape(-1, 4)
SIZE = dict(R=(2, .4, 1), W=(2, 1.6, 1), N=(1.2, 1.2, 1.2), RS=(1, 1.17, 1), RE=(1, 1.05, 1), RW=(1, .3, 1), RH=(1, 1.22, 1), RK=(1, 1.19, 1), RA=(1, .3, 1))
for k in "SEWHKA": SIZE["L" + k] = SIZE["R" + k]
ORDER = ["R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA"]
def mat(q):
    w, x, y, z = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)], [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)], [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]])
names, piv = d["names"], d["pivots"]
owner = [g["bones"][k] for k in si[np.arange(len(V)), sw.argmax(1)]]
kind = np.array([o.rstrip("LeftRigh").rstrip("0123456789") if o.startswith(("Leg", "Feeler")) else o for o in owner])
worst = {}
def note(k, v, f):
    if v > worst.get(k, (.01,))[0]: worst[k] = (float(v), f)
for f in range(0, len(d["frames"]), 2):
    F = np.array(d["frames"][f][:-3], float).reshape(-1, 7)
    for c in range(d["copies"]):
        if d["show"][f][c] > 0 or (d["fed"][f][c] > 0) != (sys.argv[3:] == ["fed"]): continue
        P = np.zeros_like(V)
        for b, name in enumerate(g["bones"]):
            row = F[15 + c * len(names) + names.index(name)]
            w = (sw * (si == b)).sum(1)
            if w.any(): P += w[:, None] * ((V - piv[name]) @ mat(row[3:]).T + row[:3])
        for k in set(kind): note(k + " in the floor", -P[kind == k, 1].min(), f)
        for i, key in enumerate(ORDER):
            q = np.abs((P - F[i, :3]) @ mat(F[i, 3:])); deep = (np.array(SIZE[key]) / 2 - q).min(1)
            for k in set(kind): note(f"{k} in {key}", deep[kind == k].max(), f)
    for i, key in enumerate(ORDER):
        h = np.array(SIZE[key]) / 2; low = F[i, 1] - np.abs(mat(F[i, 3:])[1]) @ h
        note(f"{key} of the sleeper in the floor", -low, f) if F[i, 1] > -20 else 0
    low = min(F[i, 1] - np.abs(mat(F[i, 3:])[1]) @ (np.array(SIZE[k]) / 2) for i, k in enumerate(ORDER))
    if F[0, 1] > -20: note("the person above the floor", low, f)
for k, (v, f) in sorted(worst.items(), key=lambda x: -x[1][0]): print(f"{v:.3f}  {k}  (frame {f})")
