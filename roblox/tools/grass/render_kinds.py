#!/usr/bin/env python3
"""Close-up Cycles render of every grass kind, one row per folder given (for before/after sheets).

    python3 roblox/tools/grass/render_kinds.py out.jpg [folder ...]   (default: roblox/assets/grass)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "alchemy"))
import bpy  # noqa: E402
from PIL import Image, ImageDraw, ImageFont  # noqa: E402
from render_flowers import GRASS, load_obj, mat, reset  # noqa: E402

# kind: files, height x width in studs (about what GrassSystem draws), colour, ground
KINDS = [
    ("Grass", 3, 1.25, 1.25, "#75855a", "#7a8a58"), ("Tall", 2, 2.0, 1.1, "#8a8c5c", "#7a8a58"),
    ("Clover", 2, 0.55, 1.4, "#62824f", "#6f8f58"), ("Reed", 2, 2.6, 1.3, "#62824f", "#617a56"),
    ("Tuft", 2, 1.0, 1.4, "#868a58", "#8d8f5c"), ("Fern", 2, 1.1, 1.9, "#4f6f3f", "#5c704c"),
    ("Cushion", 2, 0.6, 1.3, "#737e5e", "#7f8a66"),
]


def shot(folder, kind, n, h, w, col, ground, path):
    sc, cam = reset()
    sc.render.resolution_x = sc.render.resolution_y = 420
    rng = random.Random(kind)
    bpy.ops.mesh.primitive_plane_add(size=40)
    bpy.context.active_object.data.materials.append(mat("ground", ground, rough=1))
    m = mat("g", col)
    spots = [(0, 0)] + [(math.cos(k * 2.4) * (0.75 + 0.2 * k), math.sin(k * 2.4) * (0.75 + 0.2 * k)) for k in range(1, 9)]
    for k, (x, y) in enumerate(spots):
        name = "%s%d.obj" % ("sprig" if kind == "Grass" else kind.lower(), k % n + 1)
        ob = load_obj(os.path.join(folder, name), "o%d" % k)
        s = 1 if k == 0 else 0.8 + rng.random() * 0.4
        ob.scale = (w * s, w * s, h * s)
        ob.location = (x * w, y * w, h * s / 2)
        ob.rotation_euler = (0, 0, rng.random() * math.tau)
        ob.data.materials.append(m)
    d = max(h, w) * 2.6
    cam.location = (d * 0.55, -d * 0.8, h * 0.5 + d * 0.5)
    look = (0, 0, h * 0.4)
    dx, dy, dz = (look[i] - cam.location[i] for i in range(3))
    cam.rotation_euler = (math.atan2(math.hypot(dx, dy), -dz), 0, math.atan2(dy, dx) - math.pi / 2)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    out, folders = sys.argv[1], sys.argv[2:] or [GRASS]
    sheet = Image.new("RGB", (len(KINDS) * 300, len(folders) * 330), (28, 24, 22))
    d = ImageDraw.Draw(sheet)
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 15)
    for r, folder in enumerate(folders):
        for c, (kind, n, h, w, col, ground) in enumerate(KINDS):
            tmp = "/tmp/grass_kind.png"
            shot(folder, kind, n, h, w, col, ground, tmp)
            sheet.paste(Image.open(tmp).convert("RGB").resize((300, 300)), (c * 300, r * 330))
            tris = sum(1 for li in open(os.path.join(folder, "%s1.obj" % ("sprig" if kind == "Grass" else kind.lower()))) if li.startswith("f "))
            d.text((c * 300 + 8, r * 330 + 306), "%s  %d tris" % (kind, tris), fill=(230, 220, 200), font=f)
    sheet.save(out, quality=90)


if __name__ == "__main__":
    main()
