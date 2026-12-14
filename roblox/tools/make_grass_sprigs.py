#!/usr/bin/env python3
"""Builds the grass sprig meshes used by GrassSystem (ReplicatedStorage.GrassSprigs).

    python3 roblox/tools/make_grass_sprigs.py

Writes roblox/assets/grass/sprig1..3.obj, tall1..2.obj and clover1..2.obj.
GrassSystem tells the kinds apart by the MeshPart's name (Grass*, Tall*, Clover*).
A tall sprig is five thin stalks, each with a seed head; a clover sprig is a
low mat of three-leaf heads on short stems. A grass sprig is nine short blades standing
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


def fit(vertices):
    """Fits points to the unit box: x and z centred, roots at y = -0.5."""
    xs, ys, zs = zip(*vertices)
    scale = 1 / max(max(xs) - min(xs), max(zs) - min(zs))
    cx, cz = (max(xs) + min(xs)) / 2, (max(zs) + min(zs)) / 2
    top = max(ys)
    return [((x - cx) * scale, y / top - 0.5, (z - cz) * scale) for x, y, z in vertices]


def both(faces, tri):
    faces.append(tri)
    faces.append(tri[::-1])


def tall(seed):
    """Five thin stalks that lean a little, each ending in a diamond seed head."""
    rng = random.Random(seed)
    vertices, faces = [], []
    for index in range(5):
        yaw = (index + rng.random() * 0.8) / 5 * math.tau
        out = (math.cos(yaw), math.sin(yaw))
        side = (-out[1], out[0])
        spread = 0.2 * math.sqrt(rng.random())
        height = 0.7 + 0.3 * rng.random()
        reach = 0.1 + 0.16 * rng.random()
        width = 0.035
        base = len(vertices)
        for step in range(3):  # the stalk: two segments
            t = step / 2 * 0.8
            cx, cz = out[0] * (spread + reach * t * t), out[1] * (spread + reach * t * t)
            vertices.extend([(cx - side[0] * width, height * t, cz - side[1] * width), (cx + side[0] * width, height * t, cz + side[1] * width)])
        for step in range(2):
            a = base + step * 2
            both(faces, (a, a + 1, a + 2))
            both(faces, (a + 1, a + 3, a + 2))
        # the seed head: a diamond across the stalk's top, and a second one turned a quarter
        hx, hz = out[0] * (spread + reach * 0.75), out[1] * (spread + reach * 0.75)
        for axis in (side, out):
            b = len(vertices)
            fat = 0.07
            vertices.extend([
                (hx, height * 0.76, hz),
                (hx - axis[0] * fat, height * 0.86, hz - axis[1] * fat),
                (hx + axis[0] * fat, height * 0.86, hz + axis[1] * fat),
                (hx + out[0] * reach * 0.2, height, hz + out[1] * reach * 0.2),
            ])
            both(faces, (b, b + 2, b + 1))
            both(faces, (b + 1, b + 2, b + 3))
    return fit(vertices), faces


def clover(seed):
    """Seven short stems, each carrying three round leaves that lie almost flat."""
    rng = random.Random(seed)
    vertices, faces = [], []
    for index in range(7):
        yaw = (index + rng.random()) / 7 * math.tau
        spread = 0.42 * math.sqrt(rng.random())
        cx, cz = math.cos(yaw) * spread, math.sin(yaw) * spread
        height = 0.55 + 0.45 * rng.random()
        turn = rng.random() * math.tau
        # the stem: one thin upright triangle
        b = len(vertices)
        vertices.extend([(cx - 0.02, 0, cz), (cx + 0.02, 0, cz), (cx, height, cz)])
        both(faces, (b, b + 1, b + 2))
        for leaf in range(3):
            a = turn + leaf / 3 * math.tau
            out = (math.cos(a), math.sin(a))
            side = (-out[1], out[0])
            size = 0.13 + 0.04 * rng.random()
            b = len(vertices)
            # a kite: stem end, two cheeks, a tip that dips a little
            vertices.extend([
                (cx, height, cz),
                (cx + out[0] * size * 0.6 - side[0] * size * 0.55, height + 0.03, cz + out[1] * size * 0.6 - side[1] * size * 0.55),
                (cx + out[0] * size * 0.6 + side[0] * size * 0.55, height + 0.03, cz + out[1] * size * 0.6 + side[1] * size * 0.55),
                (cx + out[0] * size, height - 0.02, cz + out[1] * size),
            ])
            both(faces, (b, b + 2, b + 1))
            both(faces, (b + 1, b + 2, b + 3))
    return fit(vertices), faces


def write(name, title, vertices, faces):
    path = os.path.join(OUT, name + ".obj")
    with open(path, "w", encoding="utf-8") as f:
        f.write("# Elysium %s: %d triangles\no %s\n" % (name, len(faces), title))
        for v in vertices:
            f.write("v %.5f %.5f %.5f\n" % v)
        for a, b, c in faces:
            f.write("f %d %d %d\n" % (a + 1, b + 1, c + 1))
    print("wrote", path, len(vertices), "vertices", len(faces), "triangles")


def main():
    os.makedirs(OUT, exist_ok=True)
    for number, seed in enumerate([5, 17, 29], start=1):
        write("sprig%d" % number, "Grass%d" % number, *sprig(seed))
    for number, seed in enumerate([41, 53], start=1):
        write("tall%d" % number, "Tall%d" % number, *tall(seed))
    for number, seed in enumerate([67, 79], start=1):
        write("clover%d" % number, "Clover%d" % number, *clover(seed))


if __name__ == "__main__":
    main()
