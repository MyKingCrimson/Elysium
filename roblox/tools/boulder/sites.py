"""python3 -I sites.py MAPDIR   Where the six boulder crabs lie in the real map and how each goes to the sea -> roblox/src/shared/BoulderSites.lua and MAPDIR/sites.json.
MAPDIR: height.npz, grid.npz and routes.py, read from a copy of the place file. A way keeps clear of everything built, bends no tighter than the crab can turn, follows the ground
smoothed over the crab's own width, and goes down in open water until nothing of it shows."""
import json, os, pathlib, sys
import numpy as np
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter, map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
ROOT = pathlib.Path(__file__).resolve().parents[2]; os.chdir(sys.argv[1])
X0, Z0 = -19504., -14904.
SITES = dict(meadow=(-7936, -3384, 44, 46), shore=(-8608, 1976, 40, 40), moor=(-7808, -12680, 40, 34), forest=(-8832, 56, 48, 46), basalt=(2768, -9976, 44, 46), young=(-7440, 5080, 15, 15))  # x, z, radius of its hole, how far its ground is smoothed
NAMES = dict(meadow="Brewham", shore="Vessina", moor="Coppmansthorpe", forest="OldWarWood", basalt="AshenFell", young="Hearthholm")
SINK, STEP = 105., 24.
g = np.load("grid.npz"); h, occ, sea = g["h"], g["occ"], g["ocean"]; k = 2; G2 = 32.
H, O, S = h[::k, ::k], edt(~occ)[::k, ::k] * 16., sea[::k, ::k]; wet = (h < 1)[::k, ::k]; OPEN = edt(S) * G2; g0, g1 = np.gradient(gaussian_filter(np.where(H < -500, -45, H), .7), G2); STEEP = np.where(S, 0, np.hypot(g0, g1)); NZ, NX = H.shape
fine = np.load("height.npz")["H"]; fine = np.where(fine < -500, -45, fine)


def route(x, z, leg):
    j, i = int(round((z - Z0) / G2)), int(round((x - X0) / G2)); W = 150; z0, z1, x0, x1 = max(j - W, 0), min(j + W, NZ), max(i - W, 0), min(i + W, NX)
    hh, o, w, s, op = (a[z0:z1, x0:x1] for a in (H, O, wet, S, OPEN)); nz, nx = hh.shape; ids = np.arange(nz * nx).reshape(nz, nx); R, Cc, V = [], [], []
    pen = np.where(o < leg, 1 + (leg - o) / leg * 60, 1) + np.where(w & ~s, 2, 0) + np.where(s & (op < 70), 1.5, 0)
    st = STEEP[z0:z1, x0:x1]; pen = pen * (1 + np.minimum((st / .42) ** 4, 25))                                    # not along a steep hillside either
    for dz, dx in ((0, 1), (1, 0), (1, 1), (1, -1), (1, 2), (2, 1), (2, -1), (1, -2)):
        a = (slice(0, nz - dz), slice(max(0, -dx), nx - max(0, dx))); b = (slice(dz, nz), slice(max(0, dx), nx + min(0, dx))); L = np.hypot(dx, dz) * G2; sl = np.abs(hh[a] - hh[b]) / L; sl = np.where(s[a] & s[b], 0, sl); c = L * (pen[a] + pen[b]) / 2 * (1 + (sl / .35) ** 3 + np.where(sl > .6, 40, 0))
        for q, t in ((a, b), (b, a)): R.append(ids[q].ravel()); Cc.append(ids[t].ravel()); V.append(c.ravel())
    M = coo_matrix((np.concatenate(V), (np.concatenate(R), np.concatenate(Cc))), (nz * nx,) * 2).tocsr(); src = ids[j - z0, i - x0]; d, pr = dijkstra(M, indices=src, return_predecessors=True)
    for need in (230, 160, 110, 70):
        cand = np.where((s & (op >= need)).ravel(), d, 1e18)
        if cand.min() < 1e17: break
    P = [cand.argmin()]
    while P[-1] != src: P.append(pr[P[-1]])
    P = np.array(P[::-1]); y, xx = P // nx, P % nx
    return np.c_[X0 + (xx + x0) * G2, Z0 + (y + z0) * G2], need


def resample(P, step):
    L = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; n = max(int(round(L[-1] / step)), 2); t = np.linspace(0, L[-1], n + 1); return np.c_[np.interp(t, L, P[:, 0]), np.interp(t, L, P[:, 1])], L[-1]


out, rows = {}, ""
for name, (x, z, hole, wide) in SITES.items():
    P, need = route(x, z, 95 if name != "young" else 45); big = name != "young"
    P, _ = resample(np.vstack([[x, z], P[1:]]), 8.); n = 14 if big else 7
    def bend(P): Q, L = resample(P, 24. if big else 12.); T = np.diff(Q, axis=0); a = np.unwrap(np.arctan2(T[:, 1], T[:, 0])); return (L / len(T)) / max(np.abs(np.diff(a)).max(), 1e-6)
    for _ in range(400):                                                                        # no bend tighter than its legs allow
        for _ in range(n): P[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4
        if bend(P) > (95 if big else 40): break
    P, L = resample(P, STEP if big else 12.)
    sm = gaussian_filter(fine, wide / 8 * .55); at = lambda q: map_coordinates(sm, [(q[:, 1] - Z0) / 8, (q[:, 0] - X0) / 8], order=1)
    y = at(P); T = np.gradient(P, axis=0); T /= np.hypot(*T.T)[:, None]; side = np.c_[-T[:, 1], T[:, 0]]                                  # to its right
    fall = np.clip((at(P - side * wide / 2) - at(P + side * wide / 2)) / wide, -.32, .32); inwater = map_coordinates(S.astype(float), [(P[:, 1] - Z0) / G2, (P[:, 0] - X0) / G2], order=1) > .5
    first = int(np.argmax(inwater)); ln = len(P); u = np.clip((np.arange(ln) - first) / max(ln - 1 - first, 1), 0, 1); y = y * (1 - u) + (-(SINK if big else 40.)) * u * u * (u > 0) + y * 0; y = np.minimum.accumulate(np.where(u > 0, y, 1e9)) * (u > 0) + np.where(u > 0, 0, y); fall *= 1 - u
    i, j = (x - X0) / 8, (z - Z0) / 8; y0 = float(map_coordinates(fine, [[j], [i]], order=1)[0]); e = np.exp(-np.arange(ln) * (STEP if big else 12) / 60.); y += (y0 - y[0]) * e
    hd = np.unwrap(np.arctan2(T[:, 1], T[:, 0])); ds = L / (ln - 1); radius = 1 / max(np.abs(np.gradient(hd)).max() / ds, 1e-6); o = map_coordinates(O, [(P[:, 1] - Z0) / G2, (P[:, 0] - X0) / G2], order=1)
    print(f"{name:7} way {L:6.0f} studs, {ln:3} points, tightest bend {radius:5.0f}, steepest {np.abs(np.diff(y) / ds)[:first].max():.2f}, falls {np.abs(fall).max():.2f}, clear of things {o[int(100/ds):first].min():.0f}, in the sea from {first * ds:.0f}, open water {need}")
    who = name.title(); out[name] = dict(at=[x, y0, z], hole=hole, way=np.c_[P[:, 0], y, P[:, 1], fall].round(2).tolist(), sea=float(first * ds))
    rows += f'\t{NAMES[name]} = {{\n\t\tkind = "Boulder{who}", hole = {hole}, sea = {first * ds:.0f},\n\t\tway = {{ ' + ", ".join("{ %s }" % ", ".join("%g" % round(v, 1 if q < 3 else 2) for q, v in enumerate(r)) for r in np.c_[P[:, 0], y, P[:, 1], fall]) + " },\n\t},\n"
json.dump(out, open("sites.json", "w"))
(ROOT / "src/shared/BoulderSites.lua").write_text(f"""--!strict
-- Purpose: where the six boulder crabs sleep in the world, and the road each takes to the sea.
-- Dependencies: none. Made by tools/boulder/sites.py from the map; do not edit. Move a crab there, not here.
-- Public: Places[name] = {{ kind, hole (radius of the pit it leaves), sea (studs until it is in the water), way = {{ {{ x, y, z, fall to its right }} }} }} (the first point is where it sleeps); Who[kind] = its name in BoulderClips.
local BoulderSites = {{}}

BoulderSites.Who = {{ {", ".join(f'Boulder{n.title()} = "{n.title()}"' for n in SITES)} }} :: {{ [string]: string }}

BoulderSites.Places = {{
{rows}}} :: {{ [string]: {{ kind: string, hole: number, sea: number, way: {{ {{ number }} }} }} }}

return BoulderSites
""")
