"""Which of the hired hands stand in something: python3 clear_places.py <folder of the ships' glb> <list from ShipCrew.places> [hull ...]
A body needs 1.9 x 1.3 studs of free deck up to 5.2 studs; what lies lower than 0.5 is stepped over. Sails are not counted. For a hand in the way: the nearest free places."""
import sys
import numpy as np, trimesh
from waterline import FILES
folder, listing, *only = sys.argv[1:]
rows = [l.rstrip('\n').split('\t') for l in open(listing) if l[:2] in ('P\t', 'M\t', 'F\t')]
SKIP = ('Sail', 'Furled', 'Stump', 'Glow')
def cloud(f):
    s = trimesh.load(f'{folder}/{f}.glb'); P = []
    for n, g in s.geometry.items():
        if n.startswith(SKIP): continue
        t = g.triangles; a = g.area_faces; k = np.maximum(1, np.ceil(a * 14)).astype(int); i = np.repeat(np.arange(len(t)), k); r = np.random.default_rng(1).random((len(i), 2)); m = r.sum(1) > 1; r[m] = 1 - r[m]
        P.append(t[i, 0] + r[:, :1] * (t[i, 1] - t[i, 0]) + r[:, 1:] * (t[i, 2] - t[i, 0]))
    return np.concatenate(P)
def inside(P, x, y, z, yaw):
    d = P - [x, y, z]; c, s = np.cos(yaw), np.sin(yaw); u = d[:, 0] * c - d[:, 2] * s; w = d[:, 0] * s + d[:, 2] * c
    return int(((abs(u) < .95) & (abs(w) < .6) & (d[:, 1] > .55) & (d[:, 1] < 5.2)).sum())
for hull, f in FILES.items():
    if only and hull not in only: continue
    P = cloud(f); low = None
    for r in rows:
        if r[0] != 'P' or r[1] != hull: continue
        x, y, z, yaw = map(float, r[5:9]); Q = P[(abs(P[:, 0] - x) < 9) & (abs(P[:, 2] - z) < 9) & (P[:, 1] > y) & (P[:, 1] < y + 6)]; n = inside(Q, x, y, z, yaw)
        if n < 12 or r[4] in ('row',): continue
        best = []
        for dx in np.arange(-6, 6.1, .5):
            for dz in np.arange(-4, 4.1, .5):
                fl = [g for g in rows if g[0] == 'F' and g[1] == hull and float(g[2]) <= x + dx <= float(g[3]) and float(g[4]) <= z + dz <= float(g[5]) and abs(float(g[6]) - y) < .6]
                if fl and inside(Q, x + dx, y, z + dz, yaw) < 6: best.append((round(float(np.hypot(dx, dz)), 1), round(x + dx, 1), round(z + dz, 1)))
        print(hull, *r[2:9], 'touches', n, 'free:', sorted(best)[:4])
