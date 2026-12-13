"""Builds item models: meshes, baked maps, FBX files and a review sheet.

Purpose: the one entry point of the item workshop.
Dependencies: forge.py and the item files (weapons.py, ...).
Usage: python build.py <module> <out-dir> [--sheet sheet.png] [--tint #RRGGBB] [--only Name,Name]
"""
from __future__ import annotations

import importlib
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
import forge  # noqa: E402

SHEET_WIDTH_PX = 2000
SHEET_GAP = 0.5  # studs between items
SHEET_TURN = 28  # degrees each item is turned from face-on, to show its depth
STEEL = "#B9BCC0"  # preview tint of the neutral metal


def option(flag: str, default: str | None = None) -> str | None:
    return sys.argv[sys.argv.index(flag) + 1] if flag in sys.argv else default


def bounds(objects) -> tuple[Vector, Vector]:
    corners = [obj.matrix_world @ Vector(c) for obj in objects for c in obj.bound_box]
    return (Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners))),
            Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners))))


def render_sheet(groups: list[list[bpy.types.Object]], path: Path) -> None:
    scene = bpy.context.scene
    cursor, top = 0.0, 0.0
    for objects in groups:
        for obj in objects:
            obj.location = (0, 0, 0)
            obj.rotation_euler = (0, 0, math.radians(SHEET_TURN))
        bpy.context.view_layer.update()
        low, high = bounds(objects)
        for obj in objects:
            obj.location = (cursor - low.x, 0, -low.z)
        cursor += high.x - low.x + SHEET_GAP
        top = max(top, high.z - low.z)
    width = cursor - SHEET_GAP
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    scene.render.resolution_x = SHEET_WIDTH_PX
    scene.render.resolution_y = int(SHEET_WIDTH_PX * (top + 0.6) / (width + 0.6))
    cam.data.ortho_scale = width + 0.6
    cam.location = (width / 2, -40, top / 2)
    cam.rotation_euler = (math.radians(90), 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.color, sun.data.angle = 1.6, (1.0, 0.95, 0.88), math.radians(12)
    sun.rotation_euler = (math.radians(55), 0, math.radians(-40))  # upper left, as the thumbnails are lit
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    background = world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (0.42, 0.39, 0.35, 1)  # warm and dark, the colour of old paper
    background.inputs["Strength"].default_value = 1.0
    scene.world = world
    scene.render.film_transparent = True
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    module = importlib.import_module(sys.argv[1])
    out = Path(sys.argv[2])
    only = option("--only")
    names = only.split(",") if only else list(module.ITEMS)
    tint = tuple(int(option("--tint", STEEL).lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4))
    forge.reset()
    groups = []
    for i, name in enumerate(names):
        item = forge.finish(name, module.ITEMS[name]())
        maps = forge.bake(item, out, getattr(module, "MAP_SIZE", {}).get(name, forge.MAP_SIZE))
        objects = forge.split_tinted(item)
        forge.export(objects, out)
        forge.baked_material(objects, maps, tint)
        print(f"{name}: {forge.triangles(objects)} triangles, {len(objects)} mesh(es)")
        for obj in objects:
            obj.location = (0, 200 * (i + 1), 0)  # out of reach of the next bake's occlusion
        groups.append(objects)
    sheet = option("--sheet")
    if sheet:
        render_sheet(groups, Path(sheet))


if __name__ == "__main__":
    main()
