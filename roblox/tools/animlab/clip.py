#!/usr/bin/env python3
"""What passes through what, measured on recorded frames:  python3 clip.py MODELS.json a.json [b.json ...] [-v]
For every move: the frames in which the weapon, a shield, a forearm or a hand sinks into the body,
and the deepest pair in studs. MODELS.json comes from models.luau, the records from moves.luau."""
import json, sys
import numpy as np
P = dict(R=(2, .4, 1), W=(2, 1.6, 1), N=(1.2, 1.2, 1.2), S=(1, 1.17, 1), E=(1, 1.05, 1), H=(1, .3, 1), T=(1, 1.22, 1), K=(1, 1.19, 1), A=(1, .3, 1))
ORDER = ["R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA"]
SIZE = [P["R"], P["W"], P["N"]] + [P["S"], P["E"], P["H"]] * 2 + [P["T"], P["K"], P["A"]] * 2
I = {k: i for i, k in enumerate(ORDER)}
NAME = dict(R="hips", W="torso", N="head", RS="r.upper arm", RE="r.forearm", RW="r.hand", LS="l.upper arm", LE="l.forearm", LW="l.hand",
            RH="r.thigh", RK="r.shin", RA="r.foot", LH="l.thigh", LK="l.shin", LA="l.foot")
EPS = 0.1  # a graze nobody sees

def rot(q):
    w, x, y, z = np.moveaxis(q, -1, 0)
    return np.stack([1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w), 2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w), 2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)], -1).reshape(q.shape[:-1] + (3, 3))
def euler(r):
    a, b, c = np.radians(r)
    X = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]]); Y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]]); Z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return X @ Y @ Z
MESH = dict(Sword=[(.34, 3.1, .08, 0, 1.9, 0), (1, .14, .2, 0, .25, 0), (.2, 1, .2, 0, -.4, 0)], Dagger=[(.24, 1.15, .06, 0, .85, 0), (.2, .6, .2, 0, -.1, 0)],
            Spear=[(.15, 8, .15, 0, .6, 0), (.34, .8, .08, 0, 4.7, 0)], Greataxe=[(.17, 5.2, .17, 0, .6, 0), (1.9, 1.1, .08, 0, 2.75, 0)])
def cloud(models, name):
    pts = []
    boxes = [((b[:3]), b[3:], (0, 0, 0)) for b in MESH.get(name, [])] or [(b["s"], b["p"], b["r"]) for b in models.get(name, [])]
    for s, p, r in boxes:
        n = [max(2, int(np.ceil(v / .18)) + 1) for v in s]
        g = np.stack(np.meshgrid(*[np.linspace(-v / 2, v / 2, k) for v, k in zip(s, n)], indexing="ij"), -1).reshape(-1, 3)
        pts.append(g @ euler(r).T + np.array(p))
    return np.concatenate(pts) if pts else np.zeros((0, 3))
def limb(key):
    s = np.array(SIZE[I[key]]) - .3  # the rounded core of the limb: blocky shoulders and wrists always touch
    s = np.maximum(s, .05)
    g = np.stack(np.meshgrid(*[np.linspace(-v / 2, v / 2, 4) for v in s], indexing="ij"), -1).reshape(-1, 3)
    return g[g[:, 1] < .05] if key in ("RH", "LH") else g  # a raised thigh always folds against the hips

def depth(world, cf, R, key):  # deepest point of a cloud inside a part, per frame
    d = np.einsum("fpi,fij->fpj", world - cf[:, None, I[key]], R[:, I[key]])
    return np.clip((np.array(SIZE[I[key]]) / 2 - np.abs(d)).min(-1), 0, None).max(-1)

def pairs(models, d):
    F = np.array(d["frames"]).reshape(len(d["frames"]), 17, 7)
    cf, R = F[..., :3], rot(F[..., 3:])
    out = {}
    def put(name, pts, j):
        return np.einsum("fij,pj->fpi", R[:, j], pts) + cf[:, None, j]
    if d["weapon"]:
        c = cloud(models, d["weapon"])
        w = put("weapon", c, 15)
        cs, sh = None, np.zeros(len(F), bool)
        if d["kind"] == "sheath":  # inside the scabbard it may pass the hip
            u, v = R[:, 15, :, 1], R[:, 16, :, 1]
            sh = (np.einsum("fi,fi->f", u, v) > .97) & (np.linalg.norm(np.cross(cf[:, 15] - cf[:, 16], v), axis=-1) < .5)
        far = w[:, (c[:, 1] > .75) | (c[:, 1] < -1.5)]
        for k in ORDER:
            if k == "RW": continue
            q = depth(far if k in ("RE", "RS") else w, cf, R, k) if k != "LW" else 0 * sh
            q = np.where(sh, 0, q)
            out["weapon in " + NAME[k]] = q
        out["weapon in floor"] = np.where(sh, 0, np.clip(-w[..., 1].min(-1), 0, None))
    if d["kind"] in ("shield", "weapon"):
        c = cloud(models, d["off"]); w = put("off", c, 16)
        for k in ORDER:
            if k in ("LW", "LE") or (k == "LS" and d["kind"] == "shield"): continue
            out[("shield" if d["kind"] == "shield" else "left weapon") + " in " + NAME[k]] = depth(w, cf, R, k)
    for s, t in (("R", "L"), ("L", "R")):
        for j in ("E", "W"):
            w = put("", limb(s + j), I[s + j])
            for k in ("R", "W", "N", "RH", "LH", "RK", "LK", t + "S", t + "E"):
                if j == "W" and k == t + "E" and d.get("two"): continue  # two square hands on one hilt always touch
                out[NAME[s + j] + " in " + NAME[k]] = depth(w, cf, R, k)
            out[NAME[s + j] + " in floor"] = np.clip(-w[..., 1].min(-1), 0, None)
    for a, b in (("RH", "LH"), ("RK", "LK"), ("RA", "LK"), ("LA", "RK"), ("RH", "W"), ("LH", "W"), ("N", "RS"), ("N", "LS")):
        out[NAME[a] + " in " + NAME[b]] = depth(put("", limb(a), I[a]), cf, R, b)
    return out

if __name__ == "__main__":
    if "-t" in sys.argv: i = sys.argv.index("-t"); EPS = float(sys.argv[i + 1]); del sys.argv[i:i + 2]
    v = "-v" in sys.argv; files = [a for a in sys.argv[1:] if a != "-v"]
    models = json.load(open(files[0])); tot = bad = 0; worst = {}
    for f in files[1:]:
        d = json.load(open(f)); o = pairs(models, d); m = d["marks"] + [[len(d["frames"]), ""]]
        for (a, n), (b, _) in zip(m, m[1:]):
            if d.get("info", {}).get(n, [""])[-1] == "air" and "weapon in floor" in o: o["weapon in floor"][a:b] = 0  # recorded without the jump
            hit = {k: ((q[a:b] > EPS).sum(), q[a:b].max(), int(q[a:b].argmax())) for k, q in o.items() if q[a:b].max() > EPS}
            any_ = np.stack([q[a:b] for q in o.values()]).max(0) > EPS
            tot += b - a; bad += any_.sum()
            for k, h in hit.items():
                w = worst.setdefault(k, [0, 0]); w[0] += h[0]; w[1] = max(w[1], h[1])
            if v and hit:
                print(f"{d['weapon'] or 'Fists':10} {n:17} {any_.sum():3}/{b - a:3} " + "; ".join(f"{k} {h[0]}f {h[1]:.2f}@{h[2]}" for k, h in sorted(hit.items(), key=lambda x: -x[1][0] * x[1][1])[:4]))
    print(f"{bad} of {tot} frames clip deeper than {EPS} studs")
    for k, w in sorted(worst.items(), key=lambda x: -x[1][0])[:8]: print(f"  {k:28} {w[0]:5} frames, deepest {w[1]:.2f}")
