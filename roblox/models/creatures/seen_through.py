"""Looks at a TiledBody from all sides and finds every spot where one plate cuts through another.

Purpose: proof that plates stay apart in any pose. On a closed skin a ray from outside enters, leaves, enters again; where layers have crossed it
first meets an inside, or enters twice in a row. Hidden touches deep under a plate do not count, because nobody can see them.
Dependencies: bpy (for mathutils), numpy. Public API: Looker(rows, columns, plate).look(points) -> [(share of rays, plate, plate), ...]
"""
from __future__ import annotations

import collections
import math

import bpy  # noqa: F401 pylint: disable=unused-import  mathutils comes with it
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

NEAR = .35  # studs between two entries that still count as one plate inside another
SKIP = 1e-4


class Looker:
    def __init__(self, plate: np.ndarray, views=12, across=110):
        rows, cols = plate.shape
        a = np.arange((rows - 1) * cols).reshape(rows - 1, cols)
        b = a - np.arange(cols) + (np.arange(cols) + 1) % cols
        self.faces = np.concatenate([np.stack([a, b, b + cols], -1).reshape(-1, 3), np.stack([a, b + cols, a + cols], -1).reshape(-1, 3)])
        n, ring = plate.size, np.arange(cols)  # both ends are closed towards the middle of their ring, as TiledBody.draw does
        on = (ring + 1) % cols
        self.faces = np.concatenate([self.faces, np.stack([0 * ring + n, on, ring], -1), np.stack([n - cols + ring, n - cols + on, 0 * ring + n + 1], -1)])
        self.plate = np.append(plate.ravel(), (-1, -1))[self.faces].max(1)
        self.ways = []
        for k in range(views):  # spread evenly over a sphere, as on a sunflower
            z = 1 - (2 * k + 1) / views
            w = k * 2.39996
            r = math.sqrt(1 - z * z)
            self.ways.append(np.array((r * math.cos(w), r * math.sin(w), z)))
        self.across = across

    def look(self, points: np.ndarray, sign=1, name=None) -> list:
        flat = np.concatenate([points.reshape(-1, 3), points[0].mean(0)[None], points[-1].mean(0)[None]])
        tree = BVHTree.FromPolygons(flat.tolist(), self.faces.tolist())
        middle = (flat.max(0) + flat.min(0)) / 2
        far = np.linalg.norm(flat - middle, axis=1).max()
        grid = np.linspace(-far, far, self.across)
        bad, seen, spots = collections.Counter(), 0, collections.defaultdict(list)
        for way in self.ways:
            side = np.cross(way, (0, 0, 1.0))
            side /= np.linalg.norm(side)
            up = np.cross(side, way)
            ray = Vector(way)
            for s in grid:
                for t in grid:
                    if s * s + t * t > far * far:
                        continue
                    start = Vector(middle - way * (far + 1) + side * s + up * t)
                    p, n, i, d = tree.ray_cast(start, ray)
                    if i is None:
                        continue
                    seen += 1
                    if n.dot(ray) * sign > 0:
                        key = int(self.plate[i]) if name is None else name(i), None
                        bad[key] += 1
                        spots[key].append(tuple(p))
                        continue
                    q, m, j, e = tree.ray_cast(p + ray * SKIP, ray)
                    if j is not None and m.dot(ray) * sign < 0 and e < NEAR and self.plate[i] != self.plate[j]:
                        key = int(self.plate[i]), int(self.plate[j])
                        bad[key] += 1
                        spots[key].append(tuple(p))
        return [(c / seen, *k, np.mean(spots[k], 0).round(2).tolist()) for k, c in bad.most_common()]
