#!/usr/bin/env python3
"""python3 collar.py SCENE.json GEO.json [FROM TO] : does the sleeper's head show through the folds that close round it?

From the middle of the head a ray goes out through every spot of its surface; where it meets no skin beyond that spot but did meet it before,
the head stands out of the collar. Prints the worst frames: studs, spots. Needs bpy (for mathutils) and numpy."""
import json, sys
import bpy  # noqa: F401  mathutils comes with it
import numpy as np
from parts import skin
from mathutils import Vector
from mathutils.bvhtree import BVHTree
d, G = json.load(open(sys.argv[1])), skin(sys.argv[2])
F = np.array(d["frames"])[:, :-3].reshape(len(d["frames"]), -1, 7)
v, sw, si = np.array(G["v"]).reshape(-1, 3), np.array(G["sw"]).reshape(-1, 4), np.array(G["si"]).reshape(-1, 4)
ids = np.array([d["names"].index(b) for b in G["bones"]])
fold = np.array([b.startswith(("Fold", "Head", "Half", "Eye", "Crown")) for b in G["bones"]])
faces = np.array(G["i"]).reshape(-1, 3)
faces = faces[(fold[si[np.arange(len(si)), sw.argmax(1)]])[faces].all(1)]
used, faces = np.unique(faces, return_inverse=True); faces = faces.reshape(-1, 3)
v, sw, si = v[used], sw[used], si[used]
piv = np.array([d["pivots"][b] for b in G["bones"]])


def mats(q):
    w, x, y, z = q.T
    return np.stack([1-2*(y*y+z*z), 2*(x*y-w*z), 2*(x*z+w*y), 2*(x*y+w*z), 1-2*(x*x+z*z), 2*(y*z-w*x), 2*(x*z-w*y), 2*(y*z+w*x), 1-2*(x*x+y*y)], 1).reshape(-1, 3, 3)


g = np.linspace(-.57, .57, 9)
spots = np.array([(x, y, z) for x in g for y in g for z in g if max(abs(x), abs(y), abs(z)) > .56])
a, b = (int(sys.argv[3]), int(sys.argv[4])) if len(sys.argv) > 4 else (0, len(F))
out = []
for f in range(a, b, 5):
    p, r = F[f, 15 + ids, :3], mats(F[f, 15 + ids, 3:])
    w = np.einsum("nk,nkij,nkj->ni", sw, r[si], v[:, None] - piv[si]) + np.einsum("nk,nki->ni", sw, p[si])
    hp, hr = F[f, 2, :3], mats(F[f, 2, 3:][None])[0]
    tree = BVHTree.FromPolygons(((w - hp) @ hr).tolist(), faces.tolist())
    worst, count, where = 0, 0, None
    for s in spots:
        size = np.linalg.norm(s); far = 0
        o, way = Vector((0, 0, 0)), Vector(s / size)
        q, _, _, e = tree.ray_cast(o, way)
        while q is not None: far += e + 1e-3; q, _, _, e = tree.ray_cast(Vector(way * far), way)
        if 0 < far < size and s[1] < .5:
            count += 1
            if size - far > worst: worst, where = size - far, s
    out.append((worst, count, f, where))
for w, c, f, s in sorted(out, key=lambda x: -x[0])[:5]: print(f"{w:.2f} studs, {c} spots, frame {f}, at {np.round(s, 2) if s is not None else ''}")
print(sum(o[0] > .02 for o in out), "of", len(out), "frames")
