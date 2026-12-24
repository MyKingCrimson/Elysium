"""Closes the shell of the resting Elder Mind step by step and proves that nothing cuts through it.

Purpose: the check behind "plates never clip" for a shell that slides. Dependencies: bpy (for mathutils), numpy, elder_rest.py.
Usage: python test_shelling.py   21 steps from open to shut; exits 1 if two plates meet, or if anything still shows outside the closed shell.
"""
from __future__ import annotations

import sys
from concurrent.futures import ProcessPoolExecutor

import bpy  # noqa: F401  mathutils comes with it
import numpy as np
from mathutils.bvhtree import BVHTree

import elder_rest as rest
from creature_kit import Mesh

FLOOR = 0.0


def _pieces() -> dict:
    """{name: (points, faces, weights)} of the light meshes."""
    out = {}
    for side in (1, -1):
        for ring in range(rest.RINGS):
            for k in range(rest.PLATES):
                m, name = Mesh(), rest.plate_name(side, ring, k)
                rest.draw_plate(m, False, side, ring, k)
                out[name] = np.array(m.v), m.f, {name: np.ones(len(m.v))}
        m = Mesh()
        rest.draw_hill(m, False, side)
        out[f"Hill{side}"] = np.array(m.v), m.f, rest.weigh_skin(np.array(m.v))
    for cluster in rest.clusters():
        for name, _, draw, weigh, *_ in cluster.jobs("", "Eyes"):
            m = Mesh()
            draw(m, False)
            out[name] = np.array(m.v), m.f, weigh(np.array(m.v))
    for k in range(len(rest.FEELERS)):
        m = Mesh()
        rest.draw_pad(m, False, k)
        out[f"Pad{k + 1}"] = np.array(m.v), m.f, {f"Pad{k + 1}": np.ones(len(m.v))}
    return out


def check(t) -> tuple:
    """(t, plates that meet, share of the hill's faces that fold over, parts that show outside the shell and by how much)."""
    pose = rest.shelling(t)
    now = {name: (rest.posed(v, w, pose), f, v) for name, (v, f, w) in _pieces().items()}
    trees = {name: BVHTree.FromPolygons(v.tolist(), f) for name, (v, f, _) in now.items() if name.startswith(("Plate", "Pad") if t > .5 else "Plate")}  # the lids lie from then on
    boxes = {name: (now[name][0].min(0), now[name][0].max(0)) for name in trees}
    names, meet = list(trees), []
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            if (boxes[a][0] <= boxes[b][1]).all() and (boxes[b][0] <= boxes[a][1]).all():
                hits = [f for f, _ in trees[a].overlap(trees[b]) if max(now[a][0][v][2] for v in now[a][1][f]) > FLOOR]
                if hits:
                    meet.append((a, b, len(hits)))
    turned = total = 0
    for name in ("Hill1", "Hill-1"):
        v, f, before = now[name]
        for face in f:
            n, m = (np.cross(q[face[1]] - q[face[0]], q[face[2]] - q[face[0]]) for q in (v, before))
            total += 1
            turned += n @ m < 0
    out = {}
    for name, (v, _, _) in now.items():
        if name.startswith(("Hill", "Pad", "Around", "Eye")):
            beyond = np.hypot(v[:, 0], v[:, 2]) - rest.dome(v[:, 1]) + rest.UNDER * (rest.PLATES - 1) + rest.THICK  # as far in as the highest plate reaches
            out[name] = round(float(beyond[v[:, 2] > .5].max()), 2)
    return t, meet, turned / total, out


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        results = list(pool.map(check, [k / 20 for k in range(21)]))
    for t, meet, turned, _ in results:
        print(f"{t:.2f} plates that meet: {len(meet)} {meet[:3]} | folded skin {turned:.2%}")
    shown = {name: d for name, d in results[-1][3].items() if d > 0}
    print("in or outside the closed shell:", shown or "nothing", "| closest:", max(results[-1][3].values()))
    sys.exit(bool(shown) or any(meet for _, meet, _, _ in results))
