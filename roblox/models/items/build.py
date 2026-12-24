"""Builds item models: meshes, baked maps, FBX files and a review sheet.

Purpose: the one entry point of the item workshop.
Dependencies: forge.py and the item files (weapons.py, ...).
Usage: python build.py <module> <out-dir> [--sheet sheet.png] [--tint #RRGGBB] [--only Name,Name]
"""
from __future__ import annotations

import importlib
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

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


def posed_copy(objects, hinge) -> list[bpy.types.Object]:
    """A copy of the item with its hinged piece swung to the open angle."""
    copies = []
    for obj in objects:
        copy = obj.copy()
        copy.data = obj.data.copy()
        bpy.context.scene.collection.objects.link(copy)
        if copy.name.split(".")[0].replace(objects[0].name.split("_")[0], "").startswith("_" + hinge["piece"]):
            pivot = Vector(hinge["pivot"])
            for v in copy.data.vertices:
                v.co = pivot + (Matrix.Rotation(math.radians(hinge["open"]), 3, hinge["axis"]) @ (v.co - pivot))
        copies.append(copy)
    return copies


def park(groups, index: int) -> None:
    """Moves finished items out of reach of the next bake's occlusion."""
    for group in groups:
        for obj in group:
            if abs(obj.location.y) < 1:
                obj.location = (0, 200 * (index + 1) + 20 * groups.index(group), 0)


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
    workshop = getattr(module, "WORKSHOP", forge)  # sculpt.py for modules built with fine detail
    out = Path(sys.argv[2])
    only = option("--only")
    names = only.split(",") if only else list(module.ITEMS)
    tint = tuple(int(option("--tint", STEEL).lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4))
    forge.reset()
    groups = []
    manifest = {}
    hinges = getattr(module, "HINGES", {})
    for i, name in enumerate(names):
        item = workshop.finish(name, module.ITEMS[name]())
        maps = workshop.bake(item, out, getattr(module, "MAP_SIZE", {}).get(name, forge.MAP_SIZE))
        objects = forge.split_meshes(item)
        forge.export(objects, out)
        forge.baked_material(objects, maps, tint)
        print(f"{name}: {forge.triangles(objects)} triangles, {len(objects)} mesh(es)")
        manifest[name] = {"meshes": [o.name for o in objects], "triangles": forge.triangles(objects),
                          "unit": getattr(module, "UNIT_OF", {}).get(name), "hinge": hinges.get(name)}
        groups.append(objects)
        if name in hinges:  # show the moving piece in its second position too
            groups.append(posed_copy(objects, hinges[name]))
        for group in groups[-2:] if name in hinges else groups[-1:]:
            for obj in group:
                obj.parent = None
        park(groups, i)
    (out / f"{sys.argv[1]}.json").write_text(json.dumps(manifest, indent=1))
    sheet = option("--sheet")
    if sheet:
        render_sheet(groups, Path(sheet))


if __name__ == "__main__":
    main()
