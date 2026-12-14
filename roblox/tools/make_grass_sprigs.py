#!/usr/bin/env python3
"""Builds the grass sprig meshes used by GrassSystem (ReplicatedStorage.GrassSprigs).

    python3 roblox/tools/make_grass_sprigs.py

Writes roblox/assets/grass/sprig1..3.obj. A sprig is nine short blades standing
close together in a clump. Each blade is a tapered strip of three segments that curves
outward, with both sides modelled (Roblox does not draw back faces). The mesh
fills a 1 x 1 x 1 box with the roots on the bottom face, so GrassSystem can
scale it with MeshPart.Size and hinge it at the root. About 90 triangles each.
"""
import math
import os
import random

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "grass")
BLADES = 9
SEGMENTS = 3


def blade(rng, index):
    """Rows of (left, right) points from root to tip; the tip row is one point twice."""
    yaw = (index + rng.random() * 0.7) / BLADES * math.tau
    out = (math.cos(yaw), math.sin(yaw))  # the way this blade leans
    side = (-out[1], out[0])
    spread = 0.34 * math.sqrt(rng.random())  # roots are spread over the clump, not on one point
    root = (out[0] * spread, out[1] * spread)
    height = 0.62 + 0.38 * rng.random()
    reach = 0.08 + 0.14 * rng.random()  # how far the tip ends from the root
    width = 0.13 + 0.07 * rng.random()
    rows = []
    for step in range(SEGMENTS + 1):
        t = step / SEGMENTS
        bend = reach * t * t  # curves outward more towards the tip
        cx, cz = root[0] + out[0] * bend, root[1] + out[1] * bend
        half = width * (1 - t) ** 0.85 / 2
        y = height * (1 - (1 - t) ** 1.15) if t < 1 else height
        rows.append(((cx - side[0] * half, y, cz - side[1] * half), (cx + side[0] * half, y, cz + side[1] * half)))
    return rows


def sprig(seed):
    rng = random.Random(seed)
    vertices, faces = [], []
    for index in range(BLADES):
        rows = blade(rng, index)
        base = len(vertices)
        for left, right in rows:
            vertices.extend([left, right])
        for step in range(SEGMENTS):
            a, b, c, d = base + step * 2, base + step * 2 + 1, base + step * 2 + 2, base + step * 2 + 3
            last = step == SEGMENTS - 1
            tris = [(a, b, c)] if last else [(a, b, c), (b, d, c)]
            for tri in tris:
                faces.append(tri)
                faces.append(tri[::-1])  # the other side
    # fit to the unit box: x and z centred, roots at y = -0.5
    xs, ys, zs = zip(*vertices)
    sx, sz = max(xs) - min(xs), max(zs) - min(zs)
    scale = 1 / max(sx, sz)
    cx, cz = (max(xs) + min(xs)) / 2, (max(zs) + min(zs)) / 2
    top = max(ys)
    return [((x - cx) * scale, y / top - 0.5, (z - cz) * scale) for x, y, z in vertices], faces


def main():
    os.makedirs(OUT, exist_ok=True)
    for number, seed in enumerate([5, 17, 29], start=1):
        vertices, faces = sprig(seed)
        path = os.path.join(OUT, "sprig%d.obj" % number)
        with open(path, "w", encoding="utf-8") as f:
            f.write("# Elysium grass sprig %d: %d blades, %d triangles\no Sprig%d\n" % (number, BLADES, len(faces), number))
            for v in vertices:
                f.write("v %.5f %.5f %.5f\n" % v)
            for a, b, c in faces:
                f.write("f %d %d %d\n" % (a + 1, b + 1, c + 1))
        print("wrote", path, len(vertices), "vertices", len(faces), "triangles")


if __name__ == "__main__":
    main()
