#!/usr/bin/env python3
"""Is the weapon pointed the right way?  python3 aim.py a.json [b.json ...] [-v]   (records from moves.luau)
Measured in the world, step included, while the blow is live and moving:
thrusts: angle between the point and the way it travels, and between the point and straight ahead at the end;
cuts: angle between the edge and the way the blade travels."""
import json, sys
import numpy as np
v = "-v" in sys.argv; T, E, bad = [], [], []
for f in [a for a in sys.argv[1:] if a != "-v"]:
    d = json.load(open(f)); F = np.array(d["frames"]).reshape(len(d["frames"]), -1, 7); at = {n: i for i, n in d["marks"]}
    for m, (a, b, kind, src, *_) in d["info"].items():
        if m.endswith("Air") and kind == "thrust": continue  # recorded without the fall
        if kind == "strike" or src in ("Butt",) or not d["weapon"]: continue
        G = F[:, 16 if src == "L" else 15]; w, x, y, z = G[:, 3:].T
        up = np.stack([2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w)], 1); side = np.stack([1 - 2 * (y * y + z * z), 2 * (x * y + z * w), 2 * (x * z - y * w)], 1)
        tip = G[:, :3] + up * 2.5; s = at[m]; fr = range(max(s + 1, s + int(np.floor(a)) - 1), min(len(F) - 1, s + int(np.ceil(b)) + 1))
        vel = np.array([(tip[i + 1] - tip[i - 1]) / 2 for i in fr]); X = up[list(fr)]; S = side[list(fr)]
        ang = lambda p, q: np.degrees(np.arccos(np.clip((p * q).sum(1) / np.maximum(np.linalg.norm(p, axis=1) * np.linalg.norm(q, axis=1), 1e-6), -1, 1)))
        if kind == "thrust":
            sp = np.linalg.norm(vel, axis=1); e = (ang(X, vel) * sp).sum() / sp.sum(); ahead = float(ang(X, np.tile([0, 0, -1.], (len(X), 1)))[-2]); T.append(e)
            if e > 15 or ahead > 25: bad.append(f"{d['weapon']} {m}: point {e:.0f} off its way, {ahead:.0f} off straight ahead")
        elif d["edge"] in ("single", "double"):
            ac = vel - X * (vel * X).sum(1)[:, None]; sp = np.linalg.norm(ac, axis=1); e = ang(S, ac)
            e = np.minimum(e, 180 - e) if d["edge"] == "double" else e
            live = sp > 0.35 * sp.max(); live[[0, -1]] = False; e = float((e * sp)[live].sum() / sp[live].sum()); E.append(e)
            if e > 15: bad.append(f"{d['weapon']} {m}: edge {e:.0f} off the cut")
print(f"{len(T)} thrusts, point off its way by {np.mean(T or [0]):.1f} degrees on average, worst {max(T or [0]):.0f}; {len(E)} cuts, edge off by {np.mean(E or [0]):.1f}, worst {max(E or [0]):.0f}")
for b in bad: print(" ", b)
