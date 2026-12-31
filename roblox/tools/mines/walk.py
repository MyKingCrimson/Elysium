"""walks every way over the unseen ground alone, with a body of 2 x 5 studs: names holes, steps too high and narrow spots.   python3 walk.py <mine> [...]"""
import bpy, sys, json, os, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
OUT = os.environ.get('OUT', '/mnt/project-files/mines/game')
for m in sys.argv[1:]:
    s = next(x for x in os.listdir(f'{OUT}/{m}') if x.endswith('.glb'))[:-4]; J = json.load(open(f'{OUT}/{m}/{s}.json')); d = json.load(open(f'{OUT}/{m}/{s}.solid.json')); V, F = [], []
    for t in d['tris']:
        if len(t) > 10 and t[10]: continue
        F.append([len(V), len(V) + 1, len(V) + 2]); V += [t[1:4], t[4:7], t[7:10]]
    for b in d['boxes']:
        if b[1]: continue
        c, R, z = np.array(b[3:6]), np.array(b[6:15]).reshape(3, 3), np.array(b[15:18]) / 2; n = len(V); V += [(c + R @ (z * [i, j, k])).tolist() for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]; F += [[n + q for q in f] for f in ((0, 1, 3), (0, 3, 2), (4, 7, 5), (4, 6, 7), (0, 5, 1), (0, 4, 5), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3))]
    T = BVHTree.FromPolygons(V, F)
    for name, w in J['ways'].items():
        w = np.array(w, float).reshape(-1, 3); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(w, axis=0), axis=1))]; Q = np.array([[np.interp(u, L, w[:, i]) for i in range(3)] for u in np.arange(0, L[-1], 1.)]); hole, step, tight, last = [], [], [], None
        for q in Q:
            r = T.ray_cast(Vector(q + [0, 3, 0]), Vector((0, -1, 0)), 9)
            tag = '%d,%d,%d' % tuple(q)
            if r[0] is None: hole.append(tag); last = None; continue
            y = r[0].y
            if last is not None and y - last > 2.2: step.append(tag)
            last = y
            if any(T.find_nearest(Vector((q[0], y + h, q[2])))[3] < 1. for h in (2.6, 3.6, 4.4)): tight.append(tag)
        print(f'{s:16s}{name:14s} {len(Q):4d} m, hole {len(hole)} {hole[:3]}{hole[-1:]}  step {len(step)} {step[:4]}  tight {len(tight)} {tight[:4]}')
