#!/usr/bin/env python3
"""Grass meshes v3: soft shading for every sprig, and the carpet patches (GrassCarpet).

    python3 roblox/tools/grass/make_grass_v3.py

Writes roblox/assets/grass_v3.obj (one Import 3D): objects V3_sprig1 .. V3_cushion2 (the 15 sprigs of
roblox/assets/grass with normals added) and V3_carpet1..2 / V3_carpetfar1..2.

Why normals: a blade shaded by its own flat faces is lighter or darker than the ground at random, so a
field looks speckled and stands off the ground. Here every blade is lit almost like the ground under it
(normals point up, leaning a little outward), so grass and ground take the same light and melt together.

A carpet patch is one mesh of many single-triangle blades on a 1 x 1 footprint, about 1 high, roots at
the bottom. carpet1..2 are drawn about 6 studs wide (140 blades), carpetfar1..2 about 9 (110 wider blades).
One moving part then covers what took 15 to 40 sprigs.
"""
import math
import os
import random

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..", "..", "assets")
SPRIGS = ["sprig1", "sprig2", "sprig3"] + [k + n for k in ("tall", "clover", "reed", "tuft", "fern", "cushion") for n in "12"]
LEAN_OUT = 0.55  # how far normals tip outward at a sprig's rim
ROOT_UP = 0.42  # how far a root's normal points up (tips: 1): roots catch less light, which reads as depth


def unit(v):
    n = math.sqrt(sum(c * c for c in v))
    return tuple(c / n for c in v)


def read(path):
    verts, faces = [], []
    for line in open(path, encoding="utf-8"):
        p = line.split()
        if p and p[0] == "v":
            verts.append(tuple(float(c) for c in p[1:4]))
        elif p and p[0] == "f":
            faces.append(tuple(int(c.split("/")[0]) - 1 for c in p[1:4]))
    return verts, faces


def dome(verts):
    return [unit((x * 2 * LEAN_OUT, ROOT_UP + (1 - ROOT_UP) * min(1, (y + 0.5) * 1.5), z * 2 * LEAN_OUT)) for x, y, z in verts]


def carpet(seed, blades, width, studs):
    """blades: count; width: a blade's root width in studs; studs: the patch's drawn width."""
    rng = random.Random(seed)
    w = width / studs
    verts, normals, faces = [], [], []
    # height drifts over the patch in soft humps, so it does not look mown
    waves = [(rng.uniform(3, 6) * math.cos(a), rng.uniform(3, 6) * math.sin(a), rng.random() * math.tau) for a in (0.4, 1.7, 2.9)]
    for i in range(blades):
        # golden-angle disc: even cover, no rows; the rim is ragged and lower, so neighbours interlock
        u = math.sqrt((i + 0.5) / blades)
        a = i * 2.399963 + rng.uniform(-0.3, 0.3)
        r = 0.46 * u + rng.uniform(-0.02, 0.02)
        x, z = r * math.cos(a), r * math.sin(a)
        hump = sum(math.sin(x * p + z * q + s) for p, q, s in waves) / 3
        h = (0.72 + 0.16 * hump + rng.uniform(-0.14, 0.16)) * (1 - 0.3 * u ** 6)
        yaw = rng.random() * math.tau
        side = (math.cos(yaw) * w / 2, math.sin(yaw) * w / 2)
        lean = rng.random() * math.tau
        reach = rng.uniform(0.1, 0.42) / studs
        b = len(verts)
        verts += [(x - side[0], 0.0, z - side[1]), (x + side[0], 0.0, z + side[1]),
                  (x + math.cos(lean) * reach, h, z + math.sin(lean) * reach)]
        root = unit((math.cos(lean) * 0.42, ROOT_UP + 0.1, math.sin(lean) * 0.42))
        normals += [root, root, unit((math.cos(lean) * 0.4, 1.0, math.sin(lean) * 0.4))]
        faces += [(b, b + 1, b + 2), (b + 2, b + 1, b)]
    top = max(v[1] for v in verts)
    # exactly 1 x 1 x 1: MeshPart.Size stretches the box of the mesh, so pin its corners down with the outermost blades
    ex, ez = max(abs(v[0]) for v in verts), max(abs(v[2]) for v in verts)
    return [(x / ex / 2, y / top - 0.5, z / ez / 2) for x, y, z in verts], normals, faces


def build():
    out = []
    for name in SPRIGS:
        verts, faces = read(os.path.join(ASSETS, "grass", name + ".obj"))
        out.append((name, verts, dome(verts), faces))
    for name, seed, blades, width, studs in (("carpet1", 211, 140, 0.3, 6.2), ("carpet2", 223, 140, 0.3, 6.2),
                                             ("carpetfar1", 227, 110, 0.46, 9.2), ("carpetfar2", 229, 110, 0.46, 9.2)):
        out.append((name, *carpet(seed, blades, width, studs)))
    return out


def main():
    lines, base = ["# Elysium grass v3 (roblox/tools/grass/make_grass_v3.py)"], 0
    for name, verts, normals, faces in build():
        lines += ["o V3_" + name, "g V3_" + name]
        lines += ["v %.5f %.5f %.5f" % v for v in verts]
        lines += ["vn %.4f %.4f %.4f" % n for n in normals]
        lines += ["f " + " ".join("%d//%d" % (i + 1 + base, i + 1 + base) for i in f) for f in faces]
        base += len(verts)
        print("%-12s %4d triangles" % (name, len(faces)))
    with open(os.path.join(ASSETS, "grass_v3.obj"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
