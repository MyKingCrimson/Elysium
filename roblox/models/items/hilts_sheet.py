"""Renders finished metal weapons (build.py's output folder) as one wall of blades, or their hilts from close by.

Purpose: review pictures without baking again.
Dependencies: forge.py. Usage: python hilts_sheet.py <built-dir> <out.png> wall|hilts <Metal,Metal> <Weapon,Weapon>
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import build  # noqa: E402
import forge  # noqa: E402

STEP = {"wall": 1.1, "hilts": 0.95}  # studs between weapons
WIDE = {"Longsword": 0.2, "Greatsword": 0.42, "Bellbreaker": 0.2, "Ribcleaver": 0.15, "GraveScythe": 1.1, "Battleaxe": 0.55}  # studs of extra room on either side
VIEW = {"wall": (24, 0), "hilts": (35, 32)}  # degrees: turn about the blade, camera above the guard


def main() -> None:
    folder, out, mode, metals, weapons = Path(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4].split(","), sys.argv[5].split(",")
    forge.reset()
    turn, above = VIEW[mode]
    step, x = STEP[mode], 0.0
    for metal in metals:
        for weapon in weapons:
            name = weapon + metal
            bpy.ops.import_scene.fbx(filepath=str(folder / f"{name}.fbx"))
            objects = [o for o in bpy.context.selected_objects if o.type == "MESH"]
            forge.baked_material(objects, {m: folder / f"{name}_{m}.png" for m in ("Color", "Normal", "Roughness", "Metalness")}, (0.72, 0.74, 0.75))
            pivot = bpy.data.objects.new(name, None)
            bpy.context.scene.collection.objects.link(pivot)
            for o in objects:
                o.parent = pivot
            pivot.rotation_euler = (math.radians(above), 0, math.radians(turn)) if mode == "hilts" else (0, 0, math.radians(turn))
            if mode == "hilts":  # lean the blade away first, then show the guard's face
                pivot.rotation_mode = "XYZ"
            wide = WIDE.get(weapon, 0)
            pivot.location = (x + wide, 0, 0)
            x += step + 2 * wide
        x += step * 0.35
    bpy.context.view_layer.update()
    scene = bpy.context.scene
    meshes = [o for o in scene.objects if o.type == "MESH"]
    low, high = build.bounds(meshes)
    if mode == "hilts":
        low.z, high.z = (-1.45, 0.95) if "Bellbreaker" not in weapons else (-1.5, 1.9)
    width, tall = high.x - low.x + 0.5, high.z - low.z + 0.3
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type, cam.data.ortho_scale = "ORTHO", max(width, tall)
    cam.location, cam.rotation_euler = ((low.x + high.x) / 2, -40, (low.z + high.z) / 2), (math.pi / 2, 0, 0)
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.rotation_euler = 4.5, math.radians(12), (math.radians(55), 0, math.radians(-40))
    for o in (cam, sun):
        scene.collection.objects.link(o)
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = 2000, int(2000 * tall / width)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.62, 0.6, 0.57, 1)
    scene.world = world
    scene.render.film_transparent = True  # the world is a bright room the metal mirrors; the sheet adds its own ground
    scene.cycles.samples, scene.cycles.use_denoising = 24, True
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
