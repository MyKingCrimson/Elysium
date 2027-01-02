"""python3 check.py LOOK.txt REF.npz BONES.json   The poses the game plays (run.py LUAU look) against the film's own: how far any joint is off, in degrees and studs along the whole chain."""
import sys, json, numpy as np
ref = np.load(sys.argv[2]); B = json.load(open(sys.argv[3])); ix = {b["n"]: i for i, b in enumerate(B)}; pa = [ix[b["p"]] if b["p"] else -1 for b in B]
C = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0.]]); hd = np.array([b["h"] for b in B]) @ C.T / .717
got = {}
for l in open(sys.argv[1]):
    if l.startswith("P "): _, m, f, n, *v = l.split(); got.setdefault((m, int(f)), {})[n] = np.array(v, float)
def mat(q): w, x, y, z = q / np.linalg.norm(q); return np.array([[1-2*(y*y+z*z), 2*(x*y-w*z), 2*(x*z+w*y)], [2*(x*y+w*z), 1-2*(x*x+z*z), 2*(y*z-w*x)], [2*(x*z-w*y), 2*(y*z+w*x), 1-2*(x*x+y*y)]])
def chain(R, d):
    W = np.zeros((len(B), 3, 3)); p = np.zeros((len(B), 3))
    for i, a in enumerate(pa):
        if a < 0: W[i], p[i] = R[i], hd[i] + d[i]
        else: W[i], p[i] = W[a] @ R[i], p[a] + W[a] @ (hd[i] - hd[a] + d[i])
    return p
worst = {}
for (m, f), pose in got.items():
    R = np.stack([mat(q) for q in ref[m + "_q"][f]]); d = ref[m + "_d"][f].copy(); G, e = R.copy(), d.copy()
    for n, v in pose.items(): G[ix[n]], e[ix[n]] = v[3:].reshape(3, 3), v[:3]
    off = np.linalg.norm(chain(R, d) - chain(G, e), axis=1); k = off.argmax(); worst[m] = max(worst.get(m, (0, "")), (round(float(off[k]), 2), B[k]["n"]))
print("studs off at most, and where:", worst)
