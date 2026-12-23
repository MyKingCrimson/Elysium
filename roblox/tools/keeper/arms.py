#!/usr/bin/env python3
"""python3 arms.py SCENE.json GEO.json [STEP] : do the long arms go through the creature's own head, neck or trunk?

Measures from the middle line of each arm (from the second piece on) to the rest of the skin. Prints the worst frames: how deep (9 = its middle line goes through), which piece, near
which bone. Needs bpy (for mathutils) and numpy."""
import json, sys
import bpy  # noqa: F401  mathutils comes with it
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
RADIUS = .19
d, geo = json.load(open(sys.argv[1])), json.load(open(sys.argv[2]))
step = int(sys.argv[3]) if len(sys.argv) > 3 else 2
F = np.array(d["frames"])[:, :-3].reshape(len(d["frames"]), -1, 7)
G, N = geo["Body"], d["names"]
v, sw, si = np.array(G["v"]).reshape(-1, 3), np.array(G["sw"]).reshape(-1, 4), np.array(G["si"]).reshape(-1, 4)
main = si[np.arange(len(si)), sw.argmax(1)]
other = np.array([not b.startswith(("Arm", "Grip", "Spare", "Tail")) for b in G["bones"]])
faces = np.array(G["i"]).reshape(-1, 3); faces = faces[other[main[faces]].all(1)]
used, faces = np.unique(faces, return_inverse=True); faces = faces.reshape(-1, 3)
v, sw, si, main = v[used], sw[used], si[used], main[used]
ids, piv = np.array([N.index(b) for b in G["bones"]]), np.array([d["pivots"][b] for b in G["bones"]])


def mats(q):
    w, x, y, z = q.T
    return np.stack([1-2*(y*y+z*z), 2*(x*y-w*z), 2*(x*z+w*y), 2*(x*y+w*z), 1-2*(x*x+z*z), 2*(y*z-w*x), 2*(x*z-w*y), 2*(y*z+w*x), 1-2*(x*x+y*y)], 1).reshape(-1, 3, 3)


out = []
for f in range(0, len(F), step):
    p, r = F[f, 15 + ids, :3], mats(F[f, 15 + ids, 3:])
    w = np.einsum("nk,nkij,nkj->ni", sw, r[si], v[:, None] - piv[si]) + np.einsum("nk,nki->ni", sw, p[si])
    tree = BVHTree.FromPolygons(w.tolist(), faces.tolist())
    for side in ("Left", "Right"):
        line = [F[f, 15 + N.index(f"Arm{side}{k}"), :3] for k in range(1, 8)]
        for k in range(1, 6):
            way = Vector(line[k + 1] - line[k]); start = Vector(line[k]) + way * (.35 if k == 1 else 0)
            _, _, i, _ = tree.ray_cast(start, way.normalized(), way.length * (.65 if k == 1 else 1))
            if i is not None: out.append((9, f, f"Arm{side}{k + 1}", G["bones"][main[faces[i][0]]]))  # 9 = right through
            for u in np.linspace(.35 if k == 1 else 0, 1, 7):
                q, _, i, e = tree.find_nearest(Vector(line[k] + (line[k + 1] - line[k]) * u))
                out.append((RADIUS - e, f, f"Arm{side}{k + 1}", G["bones"][main[faces[i][0]]]))
seen = set()
for x in sorted(out, reverse=True):
    if x[2:] in seen or x[0] < .03: continue
    seen.add(x[2:]); print("%.2f studs, frame %d, %s in %s" % x, ", %d frames" % (step * len({o[1] for o in out if o[2:] == x[2:] and o[0] > .03})))
    if len(seen) > 11: break
