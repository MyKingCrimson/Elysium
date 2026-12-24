#!/usr/bin/env python3
"""Before/after of the grass flowers at game scale: cubes against the drawn heads (make_flower_heads.py).

    python3 roblox/tools/grass/flower_heads_preview.py <out_dir> <view> <before|after>      view: meadow, border, heath, close
"""
import colorsys
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carpet_preview as C  # noqa: E402
import make_flower_heads as H  # noqa: E402

HEADS = {n: (np.array(v), np.array(c), np.array(nn), np.array(f), size, head) for n, (v, c, nn, f, size, head) in H.built().items()}


def shape_for(c):  # mirror of GrassSystem Cover.headFor
    h, s, v = colorsys.rgb_to_hsv(*np.clip(c, 0, 1))
    h *= 360
    if s < 0.07:
        return "FlowerDaisy"
    if h < 75:
        return "FlowerCup"
    if h < 250:
        return "FlowerCorn"
    return "FlowerSpike" if h < 320 else "FlowerPink"


def head(F, at, colour, yaw, eye, scale=1.0, tilt=0.42):
    kind = shape_for(colour)
    v, c, nn, f, size, top = HEADS[kind]
    tint = 1 + (np.clip(colour / np.array(H.PETAL[kind]), 0.7, 1) - 1) * 0.6  # Part.Color
    ct, st = math.cos(tilt), math.sin(tilt)
    p = v * scale - np.array([0, top * scale, 0])  # the head's centre sits on the point
    p = np.stack([p[:, 0], p[:, 1] * ct - p[:, 2] * st, p[:, 1] * st + p[:, 2] * ct], 1)
    cs, sn = math.cos(yaw), math.sin(yaw)
    p = np.stack([p[:, 0] * cs - p[:, 2] * sn, p[:, 1], p[:, 0] * sn + p[:, 2] * cs], 1) + at
    tri = p[f]
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    n = n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)
    seen = np.einsum("ij,ij->i", n, eye - tri.mean(1)) > 0
    m = nn[f]
    m = np.stack([m[..., 0], m[..., 1] * ct - m[..., 2] * st, m[..., 1] * st + m[..., 2] * ct], -1)
    m = np.stack([m[..., 0] * cs - m[..., 2] * sn, m[..., 1], m[..., 0] * sn + m[..., 2] * cs], -1)
    lit = C.AMB * (0.8 + 0.2 * m[..., 1]) + C.DIF * np.clip(m @ C.SUN, 0, None)
    F.v.append(tri[seen].reshape(-1, 3))
    F.c.append((c[f][seen] * tint * lit[seen][..., None]).reshape(-1, 3))
    F.parts += 1
    F.tris += len(f)


def main():
    out, view, tag = sys.argv[1:4]
    os.makedirs(out, exist_ok=True)
    close = view == "close"
    sets, here, up, back, down = (["Lush"], (22, 30), 4.6, 9, 0.42) if close else C.VIEWS[view]
    world = C.World(sets, path=not close)
    eye = np.array([here[0] - back * .3, world.at(here[0] - back * .3, here[1] - back)[0] + up, here[1] - back])
    look = eye + np.array([0.3, -down, 1.0]) * 50
    F = C.Field()
    count = [0, 0]
    C.P.PATCHES = tag == "after"
    if tag == "after":
        cube = F.box

        def box(c, size, col, count_=False, **kw):
            if kw.get("count") or count_:
                yaw = (c[0] * 12.9898 + c[2] * 78.233) % math.tau
                before = F.tris
                head(F, np.array(c) + (0, 0.1, 0), np.array(col), yaw, eye, (0.68, 0.78, 0.87, 0.95)[int(yaw * 613) % 4])
                count[0] += 1
                count[1] += F.tris - before
            else:
                cube(c, size, col)
        F.box = box
    C.sprigs(world, F, C.NEW, here, eye, True)
    C.carpet(world, F, C.NEW, here, eye)
    if not close:
        F.box = C.Field.box.__get__(F)
        F.figure(here[0], world.at(*here)[0], here[1])
    print("%s %s: %d parts, %d triangles, flower heads %d with %d triangles" % (view, tag, F.parts, F.tris, *count), flush=True)
    C.draw(world, F, eye, look, os.path.join(out, "%s-%s.png" % (view, tag)))


if __name__ == "__main__":
    main()
