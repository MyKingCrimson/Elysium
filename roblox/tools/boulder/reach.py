"""python3 reach.py MODELS   What of a boulder crab strikes, and when -> src/server/BoulderReach.lua. MODELS: the output of husk.py. Everything is read off the movements themselves, so the unseen hitbox is where the claw, foot or stone is drawn.
A blow is a thick line (studs from the spot on the ground under the crab, forward -Z) that moves with its bones, only over the pictures in which it comes fast enough to hurt."""
import json, pathlib, sys
import numpy as np
SRC = pathlib.Path(sys.argv[1]); OUT = pathlib.Path(__file__).resolve().parents[2] / "src/server/BoulderReach.lua"; C = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0.]]) * 2; STEP, STONE = 3, 6                                            # pictures between two rows: of claws and feet; of stones, whose flight is smooth
num = lambda x: ("%.1f" % x).rstrip("0").rstrip(".").replace("-0", "0") if abs(x) < .05 else ("%.1f" % x).rstrip("0").rstrip(".")


def runs(on, gap=6, least=5):
    f = np.flatnonzero(on); out = []
    for i in f:
        if out and i - out[-1][1] <= gap: out[-1][1] = i
        else: out.append([i, i])
    return [r for r in out if r[1] - r[0] >= least]


text = ""
for name in ("meadow", "shore", "moor", "forest", "basalt", "young"):
    J = json.load(open(SRC / f"{name}.json")); G = json.load(open(SRC / f"game/{name}.json")); raw = (SRC / f"{name}.bin").read_bytes(); NM = [b["n"] for b in J["bones"]]; ix = {n: i for i, n in enumerate(NM)}; HD = np.array([b["h"] for b in J["bones"]], float); k = .35 if name == "young" else 1.
    V = {}
    for p in J["parts"]:
        at = lambda q, t, w: np.frombuffer(raw, t, p["n"] * w, p[q]).reshape(-1, w); P, b = at("P", "f4", 3).astype(float), at("b", "u2", 1).ravel()
        for i in np.unique(b): V[NM[i]] = np.concatenate([V.get(NM[i], np.zeros((0, 3))), P[b == i]])
    W = np.load(SRC / f"game/{name}_Wake.npz")["m"].astype(float); L = np.load(SRC / f"game/{name}_Walk.npz")["m"].astype(float); F = len(W)
    go = lambda M, n, p: (M[:, ix[n], :3, :3] @ np.asarray(p, float) + M[:, ix[n], :3, 3]) @ C.T
    def thick(v, a, b): d = (b - a) / np.linalg.norm(b - a); r = v - a; return float(np.percentile(np.linalg.norm(r - np.outer(r @ d, d), axis=1), 60)) * 2
    blows = []
    def blow(group, r, pts, radius): fr = np.unique(np.r_[np.arange(r[0], r[1], STEP if group[0] in "CNL" else STONE), r[1]]); blows.append((group, fr, [np.concatenate([p[f] for p in pts]) for f in fr], radius))
    speed = lambda q: np.r_[0, np.linalg.norm(np.diff(q, axis=0), axis=1)] * 60
    for s in "LR":                                                                     # claws: the jaw and the finger, each from its joint to its tip
        for n in ("Claw" + s, "Fing" + s):
            a, v = HD[ix[n]], V[n]; tip0 = v[np.argmax(np.linalg.norm(v - a, axis=1))]; A, T = go(W, n, a), go(W, n, tip0); r = min(thick(v, a, tip0), 7 * k)
            for q in runs((speed(T) > 34 * k ** .5) & (T[:, 1] < 34 * k)): blow(("Claw" if n[0] == "C" else "Nip") + s, q, (A, T), r)
    legs = {l["n"]: l for l in J["info"]["legs"]}; walk = ""
    for n, l in legs.items():                                                          # feet: the last piece of the leg, coming down
        knee, tip = HD[ix[n + "_3"]], np.array(l["j"][3], float); A, T = go(W, n + "_3", knee), go(W, n + "_3", tip); r = min(thick(V[n + "_3"], knee, tip), 5 * k)
        low = T[:, 1] < 1.2                                                            # while it wakes: a foot that was up comes to the ground
        for f in np.flatnonzero(low[1:] & ~low[:-1]) + 1:
            if T[max(f - 40, 0):f, 1].max() > 3 * k: blow(n, [max(f - 14, 0), min(f + 3, F - 1)], (A, T), r)
        off = next(f["off"] for f in G["feet"] if f["n"] == n); A, T = go(L, n + "_3", knee), go(L, n + "_3", tip); sw = G["sw"]; ph = np.linspace(sw * .62, sw + .02, 7); fr = ((ph - off) % 1) / G["reps"] * len(L)
        def at_(q, f): i = int(f) % len(q); u = f % 1; return q[i] * (1 - u) + q[(i + 1) % len(q)] * u
        walk += f"\t\t\t{n} = {{ radius = {num(r)}, {{ " + "; ".join(", ".join([num(round(x, 1)) for x in np.r_[at_(A, f), at_(T, f)]]) for f in fr).replace("; ", " }, { ") + " } },\n"
    for n in NM:                                                                       # stones flying off
        if not n.startswith("Crust") or n not in V: continue
        v = V[n]; size = np.ptp(v, 0); M = W[:, ix[n]]
        if np.abs(M[-1, :2, 3]).max() < 1e-4 and np.allclose(M[-1, :3, :3], np.eye(3)): continue    # the torn ring only comes up
        c = v.mean(0); ax = np.linalg.svd(v - c, full_matrices=False)[2][0]; e = np.percentile((v - c) @ ax, [12, 88]); a, b = c + ax * e[0], c + ax * e[1]; A, T = go(W, n, a), go(W, n, b); r = float(np.median(np.sort(size)[:2])) * .8; mid = (A + T) / 2
        big = np.prod(size) > 260 * k ** 3 and size.max() > 8 * k
        if r < .5 * k: continue
        for q in runs((speed(mid) > 16 * k ** .5) & (np.linalg.norm(mid - mid[0], axis=1) > 2.5 * k), 4, 5): blow(("Slab" if big else "Rubble"), q, (A, T), min(r, 6 * k))
    blows.sort(key=lambda q: q[1][0]); text += f"\t{name.title()} = {{\n\t\tWake = {{\n"
    for g, fr, rows, r in blows: text += f'\t\t\t{{ by = "{g}", step = {STEP if g[0] in "CNL" else STONE}, from = {fr[0]}, to = {fr[-1]}, radius = {num(r)}, {{ ' + " }, { ".join(", ".join(num(x) for x in q) for q in rows) + " } },\n"
    text += f"\t\t}},\n\t\tFirst = {num(ph[0] / 1 * 100)} / 100, Last = {num(ph[-1] * 100)} / 100,\n\t\tWalk = {{\n{walk}\t\t}},\n\t}},\n"
    from collections import Counter; print(name, len(blows), "blows", dict(Counter(b[0][:4] for b in blows)), "claws", [(b[0], int(b[1][0]), int(b[1][-1]), round(b[3], 1)) for b in blows if b[0][:2] == "Cl"])
OUT.write_text(f"""--!strict
-- Purpose: the unseen hitboxes of the boulder crabs: claws, feet and flying stones, picture by picture, where they are drawn.
-- Dependencies: none. Made by tools/boulder/reach.py from the movements; do not edit.
-- Public: BoulderReach[crab] = {{ Wake = {{ {{ by, step, from, to (pictures of the clip Wake), radius, rows every `step` pictures (the last one at `to`) }} }}, First, Last (shares of a leg's turn), Walk[leg] = {{ radius, 7 rows from First to Last }} }}; a row is
--   the two ends of a thick line: x, y, z, x, y, z, studs from the spot on the ground under the crab, forward -Z.
local BoulderReach: {{ [string]: {{ Wake: {{ any }}, First: number, Last: number, Walk: {{ [string]: any }} }} }} = {{
{text}}}

return BoulderReach
""")
print(OUT.stat().st_size, "bytes")
