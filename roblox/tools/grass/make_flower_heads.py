#!/usr/bin/env python3
"""Draws the small wild flowers that stand in the grass (they replace the coloured cubes of GrassSystem).

    python3 roblox/tools/grass/make_flower_heads.py      (needs bpy) writes roblox/assets/grass_flowers.fbx

Five kinds, one MeshPart each: head on a thin stalk, Y up. All colours are vertex colours (petals in the kind's PETAL
colour, green stalk, gold heart), so Part.Color stays near white and only shifts the shade a little: dyeing the whole
part would dye the stalk too. Normals lean up, so a flower takes the light of the grass it stands in.
"""
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "grass_flowers.fbx")
WHITE, SHADE, DEEP = (1, 1, 1), (0.88, 0.88, 0.9), (0.72, 0.7, 0.76)
GOLD, LEAF, STALK = (0.96, 0.74, 0.24), (0.5, 0.62, 0.36), (0.5, 0.6, 0.35)
FIXED = {GOLD, LEAF, STALK, (0.93, 0.72, 0.26), (1, 0.93, 0.8)}  # everything else is petal and takes PETAL
# a little softer than the Alchemy flowers, so those stay the ones that call you over
PETAL = {"FlowerDaisy": (0.95, 0.94, 0.89), "FlowerCup": (0.91, 0.79, 0.42), "FlowerPink": (0.88, 0.58, 0.66),
         "FlowerCorn": (0.53, 0.64, 0.87), "FlowerSpike": (0.72, 0.56, 0.8)}
SCALE = 1.4  # drawn sizes below are for a 0.6 stud head
STEM = 0.7  # studs of stalk under a head


class Shape:
    def __init__(self):
        self.v, self.c, self.f = [], [], []

    def tri(self, a, b, c, col, both=True):
        cols = col if isinstance(col[0], tuple) else (col, col, col)
        for pts, cc in (((a, b, c), cols), ((c, b, a), cols[::-1])) if both else (((a, b, c), cols),):
            n = len(self.v)
            self.v += [tuple(p) for p in pts]
            self.c += [tuple(k) for k in cc]
            self.f.append((n, n + 1, n + 2))

    def stalk(self, top=0.0, r=0.028, bend=0.05):
        """Three-sided, a little bent, ending under the head."""
        rings = [(0, top), (bend, top - STEM * 0.5), (0, top - STEM)]
        for (x0, y0), (x1, y1) in zip(rings, rings[1:]):
            for i in range(3):
                a, b = i * math.tau / 3, (i + 1) * math.tau / 3
                p = [(x + r * math.cos(t), y, r * math.sin(t)) for x, y, t in ((x0, y0, a), (x0, y0, b), (x1, y1, b), (x1, y1, a))]
                self.tri(p[0], p[1], p[2], STALK, False)
                self.tri(p[0], p[2], p[3], STALK, False)

    def heart(self, r, y, h, sides=5, col=GOLD):
        for i in range(sides):
            a, b = i * math.tau / sides, (i + 1) * math.tau / sides
            self.tri((0, y + h, 0), (r * math.cos(b), y, r * math.sin(b)), (r * math.cos(a), y, r * math.sin(a)), col, False)

    def petals(self, n, r0, r1, wide, y0, y1, crease, tip=None, turn=0.0, at=0.62, y_mid=None, col=WHITE):
        """n creased petals from radius r0 to r1; wide = half width at share `at`; tip = notch depth (None: pointed)."""
        for i in range(n):
            a = turn + i * math.tau / n
            d, s = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))

            def p(r, w, y):
                return (d[0] * r + s[0] * w, y, d[1] * r + s[1] * w)
            rm = r0 + (r1 - r0) * at
            ym = y0 + (y1 - y0) * at if y_mid is None else y_mid
            root, left, right = p(r0, 0, y0), p(rm, -wide, ym + crease), p(rm, wide, ym + crease)
            if tip is None:
                end = p(r1, 0, y1)
                self.tri(root, left, end, (SHADE, col, col))
                self.tri(root, end, right, (SHADE, col, col))
            else:
                end = p(r1 - tip, 0, y1)
                self.tri(root, left, end, (SHADE, col, col))
                self.tri(root, end, right, (SHADE, col, col))
                self.tri(left, p(r1, -wide * 0.62, y1 + crease * 0.6), end, col)
                self.tri(end, p(r1, wide * 0.62, y1 + crease * 0.6), right, col)


def daisy():
    s = Shape()
    s.petals(9, 0.05, 0.31, 0.066, 0.0, -0.05, 0.02, at=0.6, y_mid=0.045)
    s.heart(0.095, 0.0, 0.06, 6)
    s.stalk()
    return s


def cup():  # buttercup, rockrose, globeflower
    s = Shape()
    s.petals(5, 0.03, 0.25, 0.15, -0.06, 0.12, 0.02, tip=0.02, at=0.62)
    s.heart(0.07, -0.02, 0.07, 5, (0.93, 0.72, 0.26))
    s.stalk(-0.05)
    return s


def pink():  # campion, sea pink: five notched petals
    s = Shape()
    s.petals(5, 0.03, 0.29, 0.11, 0.0, 0.05, 0.03, tip=0.09, at=0.66, y_mid=0.07)
    s.heart(0.05, 0.0, 0.05, 5, (1, 0.93, 0.8))
    for i in range(3):  # calyx
        a, b = i * math.tau / 3, (i + 1) * math.tau / 3
        s.tri((0.06 * math.cos(a), -0.01, 0.06 * math.sin(a)), (0.06 * math.cos(b), -0.01, 0.06 * math.sin(b)), (0, -0.17, 0), LEAF, False)
    s.stalk(-0.08)
    return s


def corn():  # cornflower, gentian: a fringed ring round a dark heart
    s = Shape()
    s.petals(7, 0.04, 0.27, 0.075, 0.0, 0.13, 0.0, tip=0.07, at=0.6)
    s.petals(5, 0.0, 0.13, 0.04, 0.02, 0.15, 0.0, turn=0.4, col=DEEP)
    s.heart(0.075, 0.0, -0.15, 4, LEAF)
    s.stalk(-0.1)
    return s


def spike():  # heather, thyme, loosestrife, bluebell: florets up a stalk
    s = Shape()
    for k in range(6):
        y, r = -0.04 - k * 0.085, 0.075 + 0.021 * min(k, 4)
        for i in range(3):
            a = k * 1.1 + i * math.tau / 3
            d, t = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
            w = 0.055
            root, out = (0, y + 0.05, 0), (d[0] * r, y - 0.02, d[1] * r)
            l, q = (d[0] * r * 0.7 - t[0] * w, y + 0.045, d[1] * r * 0.7 - t[1] * w), (d[0] * r * 0.7 + t[0] * w, y + 0.045, d[1] * r * 0.7 + t[1] * w)
            s.tri(root, l, out, (DEEP, WHITE, WHITE))
            s.tri(root, out, q, (DEEP, WHITE, SHADE))
    s.heart(0.045, 0.0, 0.1, 3, SHADE)
    s.stalk(-0.02, bend=0.03)
    return s


SHAPES = {"FlowerDaisy": daisy, "FlowerCup": cup, "FlowerPink": pink, "FlowerCorn": corn, "FlowerSpike": spike}


def built():
    """name -> (verts with the box centred on 0, colours, normals, faces, size, height of the head's centre above the box's)"""
    out = {}
    for name, fn in SHAPES.items():
        s = fn()
        dye = PETAL[name]
        cols = [c if c in FIXED else tuple(a * b for a, b in zip(c, dye)) for c in s.c]
        s.v = [tuple(k * SCALE for k in v) for v in s.v]
        normals = []
        for a, b, c in s.f:
            p, q, r = (s.v[k] for k in (a, b, c))
            u, w = [q[k] - p[k] for k in range(3)], [r[k] - p[k] for k in range(3)]
            n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
            m = math.sqrt(sum(k * k for k in n)) or 1
            n = [n[0] / m * 0.55, abs(n[1] / m) * 0.55 + 0.7, n[2] / m * 0.55]
            m = math.sqrt(sum(k * k for k in n))
            normals += [tuple(k / m for k in n)] * 3
        lo = [min(v[k] for v in s.v) for k in range(3)]
        hi = [max(v[k] for v in s.v) for k in range(3)]
        mid = [(a + b) / 2 for a, b in zip(lo, hi)]
        out[name] = ([tuple(v[k] - mid[k] for k in range(3)) for v in s.v], cols, normals, s.f, [b - a for a, b in zip(lo, hi)], -mid[1])
    return out


def main():
    import bpy
    import numpy as np
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, (v, c, nn, f, size, head) in built().items():
        me = bpy.data.meshes.new("FL_" + name)
        me.from_pydata([(x, -z, y) for x, y, z in v], [], f)
        corner = np.empty(len(me.loops), np.int64)
        me.loops.foreach_get("vertex_index", corner)
        col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        col.data.foreach_set("color_srgb", np.concatenate([np.array(c)[corner], np.ones((len(corner), 1))], 1).astype(np.float32).ravel())
        me.normals_split_custom_set([(nn[k][0], -nn[k][2], nn[k][1]) for k in corner])
        ob = bpy.data.objects.new("FL_" + name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
        print("%-12s %3d triangles, size %.3f %.3f %.3f, head %.3f" % (name, len(f), *size, head))
    # one FBX unit reads as 100 studs in Studio (as roblox/models/hair/export.py found)
    bpy.ops.export_scene.fbx(filepath=OUT, use_selection=True, mesh_smooth_type="FACE", bake_space_transform=True,
                             add_leaf_bones=False, colors_type="SRGB", global_scale=0.01)
    print("wrote", OUT, os.path.getsize(OUT), "bytes")


if __name__ == "__main__":
    main()
