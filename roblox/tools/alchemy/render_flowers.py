#!/usr/bin/env python3
"""Renders the Alchemy flower roster sheet with Blender (pip bpy), Cycles CPU.

    python3 roblox/tools/alchemy/render_flowers.py [out.jpg]

Each flower stands on a small patch of its biome's ground with grass sprigs around it,
flat-shaded like the game. Colours are the in-game MeshPart colours (FLOWER_COLOURS);
they also go into the game's FlowerData.
"""
import json
import math
import os
import random
import sys

import bpy
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..", "..", "assets")
FLOWERS = os.environ.get("FLOWERS_IN") or os.path.join(ASSETS, "flowers")
GRASS = os.path.join(ASSETS, "grass")
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/flowers/sheet.jpg"
ONLY = os.environ.get("ONLY")

sys.path.insert(0, HERE)
from flower_palette import ROSTER  # noqa: E402


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def srgb_to_lin(c):
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def mat(name, colour, emit=0.0, rough=0.8):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    lin = srgb_to_lin(hexc(colour))
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = rough
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*lin, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


def load_obj(path, name):
    verts, faces, seen = [], [], set()
    for line in open(path):
        if line.startswith("v "):
            verts.append(tuple(float(x) for x in line.split()[1:4]))
        elif line.startswith("f "):
            f = tuple(int(x.split("/")[0]) - 1 for x in line.split()[1:4])
            # the game meshes model both sides as two faces; Cycles draws one face from both sides,
            # and the twin facing the other way renders black, so keep one of each pair
            key = tuple(sorted(f))
            if key in seen:
                continue
            seen.add(key)
            faces.append(f)
    me = bpy.data.meshes.new(name)
    # OBJ is Y-up (Roblox); Blender is Z-up
    me.from_pydata([(x, -z, y) for x, y, z in verts], [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def place(ob, size, offset, scale, at, yaw):
    ob.scale = (size[0] * scale, size[2] * scale, size[1] * scale)
    ox, oy, oz = offset
    c, s = math.cos(yaw), math.sin(yaw)
    x, z = ox * c - oz * s, ox * s + oz * c
    ob.location = (at[0] + x * scale, at[1] - z * scale, at[2] + oy * scale)
    ob.rotation_euler = (0, 0, yaw)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 520, 520
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (*srgb_to_lin(hexc("#cfd8e3")), 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    sc.world = world
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.2
    sun.angle = math.radians(8)
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
    bpy.context.collection.objects.link(so)
    cam = bpy.data.cameras.new("cam")
    cam.lens = 50
    co = bpy.data.objects.new("cam", cam)
    bpy.context.collection.objects.link(co)
    sc.camera = co
    return sc, co


def render_one(key, info, meta, path):
    sc, cam = reset()
    rng = random.Random(key)
    h = max(p["size"][1] + p["offset"][1] - p["size"][1] / 2 for p in meta.values()) * info["scale"]
    # ground disc
    bpy.ops.mesh.primitive_cylinder_add(vertices=9, radius=1.6, depth=0.1, location=(0, 0, -0.05))
    g = bpy.context.active_object
    g.data.materials.append(mat("ground", info["ground"], rough=1))
    # grass sprigs around
    gm = mat("grass", info["grass"])
    sprigs = [os.path.join(GRASS, n) for n in ("sprig1.obj", "sprig2.obj", "sprig3.obj")]
    for k in range(90):
        a = rng.random() * math.tau
        r = 0.35 + math.sqrt(rng.random()) * 1.2
        ob = load_obj(sprigs[k % 3], "g%d" % k)
        s = 0.22 + rng.random() * 0.16
        ob.scale = (s * 0.9, s * 0.9, s)
        ob.location = (math.cos(a) * r, math.sin(a) * r, s / 2)
        ob.rotation_euler = (0, 0, rng.random() * math.tau)
        ob.data.materials.append(gm)
    # the flower: two plants
    for n, (at, yaw, sc_) in enumerate([((0.0, 0.0, 0.0), 0.3, 1.0), ((0.75, 0.45, 0.0), 2.1, 0.8)]):
        for part, p in meta.items():
            ob = load_obj(os.path.join(FLOWERS, "%s_%s.obj" % (key, part)), "%s%d" % (part, n))
            place(ob, p["size"], p["offset"], info["scale"] * sc_, at, yaw)
            emit = info.get("glow", {}).get(part, 0)
            ob.data.materials.append(mat(part + str(n), info[part.lower()], emit=emit))
    # camera: three-quarter view framing the plant
    tz = h * 0.5
    d = max(2.6, h * 2.1) * float(os.environ.get("CLOSE", 1))
    cam.location = (d * 0.6, -d * 0.75, tz + d * 0.62)
    look = (0.25, 0.1, tz * float(os.environ.get("AIM", 0.85)))
    dx, dy, dz = look[0] - cam.location[0], look[1] - cam.location[1], look[2] - cam.location[2]
    cam.rotation_euler = (math.atan2(math.hypot(dx, dy), -dz), 0, math.atan2(dy, dx) - math.pi / 2)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    meta = json.load(open(os.path.join(FLOWERS, "flowers.json")))
    tmp = os.environ.get("TMP_OUT", "/tmp/flowers")
    os.makedirs(tmp, exist_ok=True)
    keys = [k for k in ROSTER if (not ONLY or k in ONLY.split(",")) and (ONLY or not ROSTER[k].get("rare"))]
    for key in keys:
        render_one(key, ROSTER[key], meta[key], os.path.join(tmp, key + ".png"))
    cols, cell = 5, 360
    rows = math.ceil(len(keys) / cols)
    sheet = Image.new("RGB", (cols * cell, rows * (cell + 54)), (28, 24, 22))
    d = ImageDraw.Draw(sheet)
    try:
        f1 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", 19)
        f2 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 13)
    except OSError:
        f1 = f2 = ImageFont.load_default()
    for i, key in enumerate(keys):
        im = Image.open(os.path.join(tmp, key + ".png")).convert("RGB").resize((cell, cell))
        x, y = (i % cols) * cell, (i // cols) * (cell + 54)
        sheet.paste(im, (x, y))
        info = ROSTER[key]
        d.text((x + 10, y + cell + 5), info["name"], fill=(236, 226, 205), font=f1)
        d.text((x + 10, y + cell + 30), "%s  ·  Alchemy %d  ·  %s" % (info["biome"], info["level"], info["grade"]), fill=(190, 178, 160), font=f2)
    sheet.save(OUT, quality=90)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
