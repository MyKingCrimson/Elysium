#!/usr/bin/env python3
"""Builds the grass sprig meshes used by GrassSystem (ReplicatedStorage.GrassSprigs).

    python3 roblox/tools/make_grass_sprigs.py

Writes roblox/assets/grass/sprig1..3.obj, tall1..2.obj, clover1..2.obj and the biome kinds
reed1..2, tuft1..2, fern1..2, cushion1..2 (GrassBiomes).
GrassSystem tells the kinds apart by the MeshPart's name (Grass*, Tall*, Clover*, Reed*, Tuft*, Fern*, Cushion*).
A tall sprig is five nodding stalks, each with a feathered plume; a clover sprig is a
low mat of folded three-leaf heads on short stems. A grass sprig is nine short blades standing
close together in a clump. Each blade is a tapered strip of three segments that curves
outward, with both sides modelled (Roblox does not draw back faces). The mesh
fills a 1 x 1 x 1 box with the roots on the bottom face, so GrassSystem can
scale it with MeshPart.Size and hinge it at the root. About 90 triangles each.
"""
import math
import os
import random

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.environ.get("GRASS_OUT") or os.path.join(HERE, "..", "assets", "grass")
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
    """Five meadow stalks that lean and nod, each with a feathered plume, over a few short base blades."""
    rng = random.Random(seed)
    vertices, faces = [], []
    for index in range(5):
        yaw = (index + rng.random() * 0.8) / 5 * math.tau
        out = (math.cos(yaw), math.sin(yaw))
        side = (-out[1], out[0])
        spread = 0.16 * math.sqrt(rng.random())
        height = 0.68 + 0.32 * rng.random()
        reach = 0.16 + 0.2 * rng.random()

        def at(t, across=0.0, drop=0.0):  # a point on the stalk's line; the top nods over
            r = spread + reach * t ** 2.4
            return (out[0] * r + side[0] * across, height * math.sin(t * 1.85) / math.sin(1.571) - drop, out[1] * r + side[1] * across)
        strip(vertices, faces, [(at(0, -0.016), at(0, 0.016)), (at(0.5, -0.011), at(0.5, 0.011)), (at(0.98), at(0.98))])
        for k in range(4):  # the plume: spikelets left and right, smaller to the tip
            t = 0.6 + k * 0.115
            s = 1 if k % 2 else -1
            b = len(vertices)
            vertices.extend([at(t - 0.05), at(t + 0.085), at(t + 0.075, s * (0.085 - k * 0.014), 0.035)])
            both(faces, (b, b + 1, b + 2))
        a2 = yaw + 0.6  # base blade
        o2 = (math.cos(a2), math.sin(a2))
        b = len(vertices)
        vertices.extend([(o2[0] * 0.05 - o2[1] * 0.03, 0, o2[1] * 0.05 + o2[0] * 0.03), (o2[0] * 0.05 + o2[1] * 0.03, 0, o2[1] * 0.05 - o2[0] * 0.03),
                         (o2[0] * 0.24, 0.26 + 0.14 * rng.random(), o2[1] * 0.24)])
        both(faces, (b, b + 1, b + 2))
    return fit(vertices), faces


def clover(seed):
    """Seven short stems, each carrying three round leaves folded a little along the middle."""
    rng = random.Random(seed)
    vertices, faces = [], []
    for index in range(7):
        yaw = (index + rng.random()) / 7 * math.tau
        spread = 0.42 * math.sqrt(rng.random())
        cx, cz = math.cos(yaw) * spread, math.sin(yaw) * spread
        height = 0.5 + 0.45 * rng.random()
        turn = rng.random() * math.tau
        tilt = rng.random() * math.tau  # the whole head leans to one side
        # the stem: one thin upright triangle
        b = len(vertices)
        vertices.extend([(cx - 0.014, 0, cz), (cx + 0.014, 0, cz), (cx, height, cz)])
        both(faces, (b, b + 1, b + 2))
        for leaf in range(3):
            a = turn + leaf / 3 * math.tau
            out = (math.cos(a), math.sin(a))
            side = (-out[1], out[0])
            size = 0.17 + 0.04 * rng.random()
            lean = 0.05 * math.cos(a - tilt)
            b = len(vertices)
            # stem end, cheek, tip, cheek: split down the middle, so each half catches its own light
            vertices.extend([
                (cx, height, cz),
                (cx + out[0] * size * 0.68 - side[0] * size * 0.56, height + 0.09 + lean, cz + out[1] * size * 0.68 - side[1] * size * 0.56),
                (cx + out[0] * size, height - 0.0 + lean * 1.4, cz + out[1] * size),
                (cx + out[0] * size * 0.68 + side[0] * size * 0.56, height + 0.09 + lean, cz + out[1] * size * 0.68 + side[1] * size * 0.56),
            ])
            both(faces, (b, b + 2, b + 1))
            both(faces, (b, b + 3, b + 2))
    return fit(vertices), faces


def strip(vertices, faces, rows):
    """A tapered strip from rows of (left, right) points; the last row may be one point twice."""
    base = len(vertices)
    for left, right in rows:
        vertices.extend([left, right])
    for step in range(len(rows) - 1):
        a, b, c, d = base + step * 2, base + step * 2 + 1, base + step * 2 + 2, base + step * 2 + 3
        both(faces, (a, b, c))
        if step < len(rows) - 2 or rows[-1][0] != rows[-1][1]:
            both(faces, (b, d, c))


def arched_blade(root, out, height, reach, width, droop, segments=4):
    """Rows of a blade that rises, arches outward and lets its tip fall by droop (share of its height)."""
    side = (-out[1], out[0])
    rows = []
    for step in range(segments + 1):
        t = step / segments
        r = reach * t ** 1.4
        y = height * (math.sin(t * math.pi * 0.5) - droop * t ** 3)
        cx, cz = root[0] + out[0] * r, root[1] + out[1] * r
        half = width * (1 - t) ** 0.8 / 2 if t < 1 else 0
        rows.append(((cx - side[0] * half, y, cz - side[1] * half), (cx + side[0] * half, y, cz + side[1] * half)))
    return rows


def reed(seed):
    """Riverbank reeds: five long narrow leaves, one of them snapped over, and two cattails."""
    rng = random.Random(seed)
    vertices, faces = [], []
    for index in range(5):
        yaw = (index + rng.random() * 0.8) / 5 * math.tau
        out = (math.cos(yaw), math.sin(yaw))
        spread = 0.13 * math.sqrt(rng.random())
        root = (out[0] * spread, out[1] * spread)
        bent = index == 4
        strip(vertices, faces, arched_blade(root, out, (0.7 if bent else 0.76) + 0.22 * rng.random(), 0.42 if bent else 0.14 + 0.14 * rng.random(), 0.07, 0.62 if bent else 0.1 * rng.random(), 3))
    for index in range(2):
        yaw = rng.random() * math.tau
        out = (math.cos(yaw), math.sin(yaw))
        top = 1.0 if index == 0 else 0.84
        lean = 0.06 + 0.07 * rng.random()

        def at(t):
            return (out[0] * (0.03 + lean * t * t), top * t, out[1] * (0.03 + lean * t * t))
        foot, end = at(0), at(1)
        b = len(vertices)  # stem and the bare spike above the head: one long thin triangle
        vertices.extend([(foot[0] - out[1] * 0.016, 0, foot[2] + out[0] * 0.016), (foot[0] + out[1] * 0.016, 0, foot[2] - out[0] * 0.016), end])
        both(faces, (b, b + 1, b + 2))
        # the head: a closed three-sided sausage, drawn from outside only
        rows = []
        for t, r in ((0.68, 0.042), (0.88, 0.047)):
            c = at(t)
            rows.append([(c[0] + math.cos(q / 3 * math.tau) * r, c[1], c[2] + math.sin(q / 3 * math.tau) * r) for q in range(3)])
        b = len(vertices)
        vertices.extend(rows[0] + rows[1] + [at(0.92), at(0.64)])
        for q in range(3):
            n = (q + 1) % 3
            faces.extend([(b + n, b + q, b + 3 + q), (b + n, b + 3 + q, b + 3 + n), (b + 3 + n, b + 3 + q, b + 6), (b + q, b + n, b + 7)])
    return fit(vertices), faces


def tuft(seed):
    """A dry curled tuft: eleven thin blades that arch out and let their tips fall."""
    rng = random.Random(seed)
    vertices, faces = [], []
    for index in range(11):
        yaw = (index + rng.random() * 0.8) / 11 * math.tau
        out = (math.cos(yaw), math.sin(yaw))
        spread = 0.12 * math.sqrt(rng.random())
        root = (out[0] * spread, out[1] * spread)
        strip(vertices, faces, arched_blade(root, out, 0.6 + 0.4 * rng.random(), 0.3 + 0.18 * rng.random(), 0.06, 0.35 + 0.3 * rng.random(), 3))
    return fit(vertices), faces


def fern(seed):
    """A fern: five fronds arching from the crown, each a rib with eight pairs of pinnae that
    overlap at the base and shrink to the tip."""
    rng = random.Random(seed)
    vertices, faces = [], []
    for index in range(5):
        yaw = (index + rng.random() * 0.5) / 5 * math.tau
        out = (math.cos(yaw), math.sin(yaw))
        side = (-out[1], out[0])
        height = 0.72 + 0.28 * rng.random()
        reach = 0.46 + 0.08 * rng.random()

        def at(t):
            r = reach * t ** 1.25
            return (out[0] * r, height * (math.sin(t * math.pi * 0.62) - 0.42 * t ** 3), out[1] * r)
        w = 0.013
        strip(vertices, faces, [tuple((at(t)[0] + side[0] * q * w * (1 - t), at(t)[1], at(t)[2] + side[1] * q * w * (1 - t)) for q in (-1, 1))
                                for t in (0, 0.35, 0.7, 1)])
        for k in range(8):
            t = 0.24 + k * 0.094
            a, c = at(t - 0.03), at(t + 0.075)
            size = 0.2 * math.sin(math.pi * (0.32 + 0.66 * (k + 0.5) / 8)) ** 0.9
            for sgn in (-1, 1):
                b = len(vertices)
                m = at(min(1, t + 0.1))
                # pinnae sweep forward and their tips hang a little below the rib
                vertices.extend([a, c, (m[0] + side[0] * sgn * size, m[1] - size * 0.3, m[2] + side[1] * sgn * size)])
                both(faces, (b, b + 1, b + 2))
    return fit(vertices), faces


def cushion(seed):
    """A low cushion: twenty-four fine pointed blades fanning out of a dome (heath and alpine)."""
    rng = random.Random(seed)
    vertices, faces = [], []
    for index in range(24):
        yaw = index * 2.39996 + rng.random() * 0.4  # golden-angle spread
        out = (math.cos(yaw), math.sin(yaw))
        side = (-out[1], out[0])
        u = math.sqrt((index + 0.5) / 24)
        r0, r1 = 0.2 * u, 0.2 * u + 0.3 * u
        height = (1 - 0.55 * u * u) * (0.78 + 0.22 * rng.random())
        w = 0.034
        rm = r0 + (r1 - r0) * 0.35
        b = len(vertices)
        # a kite blade: root, two shoulders at a third of the way, tip
        vertices.extend([
            (out[0] * r0, 0, out[1] * r0),
            (out[0] * rm - side[0] * w, height * 0.42, out[1] * rm - side[1] * w),
            (out[0] * rm + side[0] * w, height * 0.42, out[1] * rm + side[1] * w),
            (out[0] * r1, height, out[1] * r1),
        ])
        both(faces, (b, b + 1, b + 2))
        both(faces, (b + 1, b + 3, b + 2))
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
    for number, seed in enumerate([83, 97], start=1):
        write("reed%d" % number, "Reed%d" % number, *reed(seed))
    for number, seed in enumerate([101, 113], start=1):
        write("tuft%d" % number, "Tuft%d" % number, *tuft(seed))
    for number, seed in enumerate([127, 139], start=1):
        write("fern%d" % number, "Fern%d" % number, *fern(seed))
    for number, seed in enumerate([151, 163], start=1):
        write("cushion%d" % number, "Cushion%d" % number, *cushion(seed))


if __name__ == "__main__":
    main()
