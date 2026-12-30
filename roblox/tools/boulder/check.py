"""python3 check.py LOOK.txt MODELS   The poses the game plays (run.py LUAU MAPDIR look > LOOK.txt) against the approved film's own (MODELS/game/clips_ref.npz): how far any joint is off, in studs along the whole chain."""
import json, sys
import numpy as np
from pathlib import Path
SRC = Path(sys.argv[2]); ref = np.load(SRC / "game/clips_ref.npz"); C = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0.]]); got, worst = {}, {}
for l in open(sys.argv[1]):
    if l.startswith("P "): _, w, m, f, n, *v = l.split(); got.setdefault((w, m, int(f)), {})[n] = np.array(v, float)
def mat(q): w, x, y, z = q / np.linalg.norm(q); return np.array([[1-2*(y*y+z*z), 2*(x*y-w*z), 2*(x*z+w*y)], [2*(x*y+w*z), 1-2*(x*x+z*z), 2*(y*z-w*x)], [2*(x*z-w*y), 2*(y*z+w*x), 1-2*(x*x+y*y)]])
for (who, m, f), pose in got.items():
    B = [b for b in json.load(open(SRC / f"{who.lower()}.json"))["bones"] if b["n"] != "Root" and b["n"].startswith("Crust") == (m == "Break")]; ix = {b["n"]: i for i, b in enumerate(B)}; hd = np.array([b["h"] for b in B]) @ C.T * 2
    def chain(R, d):
        W, p = np.zeros((len(B), 3, 3)), np.zeros((len(B), 3))
        for i, b in enumerate(B):
            if b["p"] not in ix: W[i], p[i] = R[i], hd[i] + d[i]
            else: a = ix[b["p"]]; W[i], p[i] = W[a] @ R[i], p[a] + W[a] @ (hd[i] - hd[a] + d[i])
        return p
    k = f"{who}_{m}_"; f = min(f, len(ref[k + "q"]) - 1); R = np.stack([mat(q) for q in ref[k + "q"][f]]); d = ref[k + "d"][f]; G, e = R.copy(), d.copy()
    for n, v in pose.items(): G[ix[n]], e[ix[n]] = v[3:].reshape(3, 3), v[:3]
    off = np.linalg.norm(chain(R, d) - chain(G, e), axis=1); j = off.argmax(); worst[who] = max(worst.get(who, (0, "", "")), (round(float(off[j]), 3), m, B[j]["n"]))
print(len(got), "poses; studs off at most, and where:", worst); assert max(w[0] for w in worst.values()) < .5
