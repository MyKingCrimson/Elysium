"""Sample batch of detailed item models: arming sword, iron pickaxe, steel helm, copper ore.

Purpose: the first four items built with forge.py, for the owner's review.
Dependencies: forge.py. Usage: python sample_batch.py <out-dir> [--render sheet.png]
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
import forge  # noqa: E402


def ripple(z0: float, z1: float, radius: float, turns: int, depth: float = 0.007) -> list[tuple[float, float]]:
    """A wrapped grip: one ridge per turn of the cord or strap."""
    steps = turns * 2
    return [(radius + (depth if i % 2 else -depth), z0 + (z1 - z0) * i / steps) for i in range(steps + 1)]


def arming_sword():
    w, t, f, d = 0.15, 0.04, 0.045, 0.022  # half width, half thickness, fuller half width and depth
    section = [(-w, 0), (-f, -t), (0, -t + d), (f, -t), (w, 0), (f, t), (0, t - d), (-f, t)]
    blade = forge.sweep("Blade", "Steel", section,
                        [(0, 0, z) for z in (0.3, 1.4, 2.5, 2.95, 3.22, 3.4)],
                        [(1, 1), (0.93, 1), (0.84, 0.95), (0.66, 0.8), (0.36, 0.6), (0, 0)])
    guard = forge.sweep("Guard", "Iron", [(-0.06, -0.055), (0.06, -0.055), (0.06, 0.055), (-0.06, 0.055)],
                        [(x, 0, 0.3 + 0.1 * (x / 0.62) ** 2) for x in (-0.62, -0.5, -0.25, 0, 0.25, 0.5, 0.62)],
                        [(0.8, 1.25), (1.1, 1.1), (0.9, 0.9), (1.15, 1.25), (0.9, 0.9), (1.1, 1.1), (0.8, 1.25)],
                        side=(0, 1, 0))
    grip = forge.lathe("Grip", "Leather", [(0.07, -0.72)] + ripple(-0.7, 0.24, 0.088, 9) + [(0.075, 0.26)], 12, squash=0.8)
    pommel = forge.place(forge.lathe("Pommel", "Iron", [(0, -0.07), (0.1, -0.065), (0.17, -0.03), (0.17, 0.03), (0.1, 0.065), (0, 0.07)], 14),
                         at=(0, 0, -0.86), rot=(90, 0, 0))
    return forge.finish("ArmingSword", [blade, guard, grip, pommel])


def iron_pickaxe():
    haft = forge.lathe("Haft", "Timber", [(0.085, -1.7), (0.11, -1.66), (0.1, -1.3), (0.085, -0.3), (0.085, 0.9), (0.095, 1.32), (0.08, 1.36)], 10, squash=0.78)
    wrap = forge.lathe("Wrap", "Leather", [(0.09, -1.56)] + ripple(-1.55, -0.95, 0.112, 7) + [(0.09, -0.94)], 10, squash=0.8)
    xs = [-1.25, -1.05, -0.7, -0.3, 0, 0.3, 0.7, 1.05, 1.22]
    head = forge.sweep("Head", "Iron", [(-0.085, -0.085), (0.085, -0.085), (0.085, 0.085), (-0.085, 0.085)],
                       [(x, 0, 1.14 - 0.3 * (x / 1.2) ** 2) for x in xs],
                       [(0, 0), (0.4, 0.4), (0.8, 0.85), (1.15, 1.2), (1.5, 1.7), (1.15, 1.2), (0.85, 0.8), (1.0, 0.35), (1.15, 0.1)],
                       side=(0, 1, 0))
    collar = forge.lathe("Collar", "Iron", [(0.13, 0.9), (0.17, 0.94), (0.17, 1.0), (0.13, 1.02)], 10, squash=0.85)
    return forge.finish("IronPickaxe", [haft, wrap, head, collar])


def steel_helm():
    dome_profile = [(0.6, -0.42), (0.645, -0.4), (0.64, 0), (0.63, 0.25), (0.585, 0.5), (0.48, 0.72), (0.31, 0.88), (0.12, 0.965), (0, 0.98)]
    dome = forge.lathe("Dome", "Steel", dome_profile, 24)
    brow = forge.lathe("Brow", "Iron", [(0.62, -0.09), (0.672, -0.075), (0.672, 0.075), (0.62, 0.09)], 24)
    rim = forge.lathe("Rim", "Iron", [(0.6, -0.44), (0.662, -0.43), (0.662, -0.36), (0.6, -0.35)], 24)
    parts = [dome, brow, rim]
    strap = [(-0.045, -0.012), (0.045, -0.012), (0.045, 0.012), (-0.045, 0.012)]
    for i in range(4):
        band = forge.sweep(f"Band{i}", "Iron", strap, [(0, -(r + 0.012), z) for r, z in dome_profile[2:-1]] + [(0, 0, 0.995)], side=(1, 0, 0))
        parts.append(forge.place(band, rot=(0, 0, 45 + 90 * i)))
    nasal = forge.sweep("Nasal", "Iron", [(-0.05, -0.016), (0.05, -0.016), (0.05, 0.016), (-0.05, 0.016)],
                        [(0, -0.68, 0.06), (0, -0.7, -0.15), (0, -0.705, -0.45), (0, -0.69, -0.72)],
                        [(1, 1), (0.9, 1), (0.95, 1), (1.35, 0.9)], side=(1, 0, 0))
    parts.append(nasal)
    for i in range(12):
        a = math.radians(15 + 30 * i)
        rivet = forge.lathe(f"Rivet{i}", "Brass", [(0, -0.02), (0.028, -0.008), (0.028, 0.008), (0, 0.02)], 6)
        parts.append(forge.place(rivet, at=(0.672 * math.cos(a), 0.672 * math.sin(a), 0), rot=(0, 90, math.degrees(a))))
    parts.append(forge.place(forge.lathe("Finial", "Brass", [(0.07, 0), (0.08, 0.03), (0.04, 0.07), (0.055, 0.11), (0, 0.15)], 10), at=(0, 0, 0.97)))
    return forge.finish("SteelHelm", parts)


def copper_ore():
    lump = forge.rock("Lump", "Rock", (0.6, 0.5, 0.45), seed=3, rough=0.5, detail=3)
    parts = [lump]
    for i, (at, r) in enumerate([((0.3, -0.36, 0.12), 0.2), ((-0.28, -0.38, 0.0), 0.16), ((0.0, -0.3, 0.33), 0.13)]):
        nugget = forge.rock(f"Nugget{i}", "Copper", (r, r * 0.7, r * 0.8), seed=10 + i, rough=0.6, detail=2)
        parts.append(forge.place(nugget, at=at, rot=(20 * i, 35 * i, 50)))
    return forge.finish("CopperOre", parts, seams={"Lump": "Copper"})


BUILDERS = [arming_sword, iron_pickaxe, steel_helm, copper_ore]
# how each stands on the sheet: (rotation in degrees, x position)
POSES = {"ArmingSword": ((0, 35, 0), -3.0), "IronPickaxe": ((0, -35, 0), -0.6), "SteelHelm": ((0, 0, 25), 1.9), "CopperOre": ((-15, 0, 20), 4.2)}


def render_sheet(items, path: Path) -> None:
    scene = bpy.context.scene
    for item in items:
        rot, x = POSES[item.name]
        item.rotation_euler = [math.radians(a) for a in rot]
        if item.name in ("SteelHelm", "CopperOre"):
            item.scale = (1.5, 1.5, 1.5)
        item.location = (0, 0, 0)
        bpy.context.view_layer.update()
        corners = [item.matrix_world @ Vector(c) for c in item.bound_box]
        centre = sum(corners, Vector()) / 8
        item.location = (x - centre.x, 0, 1.0 - centre.z)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 10.2
    cam.location = (0.6, -20, 3.1)
    cam.rotation_euler = (math.radians(84), 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 1.6
    sun.data.color = (1.0, 0.95, 0.88)
    sun.data.angle = math.radians(12)
    sun.rotation_euler = (math.radians(55), 0, math.radians(-40))  # upper left, as the thumbnails are lit
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    background = world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (0.42, 0.39, 0.35, 1)  # warm and dark, the colour of old paper
    background.inputs["Strength"].default_value = 0.8
    scene.world = world
    for at, power in (((-6, -6, 7), 600), ((8, -4, 3), 220)):  # broad soft lights so metal has something to reflect
        lamp = bpy.data.objects.new("Lamp", bpy.data.lights.new("Lamp", "AREA"))
        lamp.data.energy, lamp.data.size = power, 6
        lamp.location = at
        lamp.rotation_euler = (Vector((0.6, 0, 1.0)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(lamp)
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = 1800, 900
    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    out = Path(sys.argv[1])
    forge.reset()
    items = []
    for i, build in enumerate(BUILDERS):
        item = build()
        maps = forge.bake(item, out)
        forge.export(item, out)
        forge.baked_material(item, maps)
        print(item.name, forge.triangles(item), "triangles")
        item.location = (100 * (i + 1), 0, 0)  # out of the way of the next bake's occlusion
        items.append(item)
    if "--render" in sys.argv:
        render_sheet(items, Path(sys.argv[sys.argv.index("--render") + 1]))


if __name__ == "__main__":
    main()
