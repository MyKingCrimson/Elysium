"""Dresses a plain R15 mannequin in an armour set, to judge fit and proportion.

Purpose: review renders of unit-space armour stretched onto real body part
sizes, as the game will do. Dependencies: forge.py, build.py, armour_body.py, armour_head.py.
Usage: python mannequin.py <out-dir> <sheet.png> Style[:Helm[:#tint[:FallbackStyle]]] ...
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import armour_body  # noqa: E402
import armour_fantasy  # noqa: E402
import armour_gothic  # noqa: E402
import armour_head  # noqa: E402
import armour_options  # noqa: E402
import build  # noqa: E402
import forge  # noqa: E402

# R15 body parts of a Human: (width, depth, height) in studs and centre (x, z). Sides are mirrored.
BODY = {
    "Head": ((1.2, 1.2, 1.2), (0, 5.3)), "UpperTorso": ((2.0, 1.0, 1.6), (0, 3.9)), "LowerTorso": ((2.0, 1.0, 0.4), (0, 2.9)),
    "UpperArm": ((1.0, 1.0, 1.2), (1.5, 4.1)), "LowerArm": ((1.0, 1.0, 1.05), (1.5, 2.97)), "Hand": ((1.0, 1.0, 0.3), (1.5, 2.3)),
    "UpperLeg": ((1.0, 1.0, 1.2), (0.5, 2.1)), "LowerLeg": ((1.0, 1.0, 1.2), (0.5, 0.9)), "Foot": ((1.0, 1.0, 0.3), (0.5, 0.15)),
}
SIDED = {"UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"}
STEEL = (0.5, 0.53, 0.57)
FIGURE_HEIGHT = 7.0  # studs shown top to bottom
VIEW_TURN = 18  # degrees the camera stands off to the side


def dummy_material() -> bpy.types.Material:
    mat = bpy.data.materials.new("Dummy")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.14, 0.13, 1)
    return mat


def figure(style: str, helm: str | None, out: Path, tint, fallback: str, skin) -> list[bpy.types.Object]:
    """One dressed dummy. A style study only replaces some pieces; the rest come
    from `fallback`. A piece named <Style><Piece>L is worn on the left side only."""
    x, scale, made = 0, 1.0, []
    modules = (armour_fantasy, armour_options, armour_gothic, armour_head, armour_body)
    known = {name for mod in modules for name in mod.ITEMS}
    wanted = []
    for piece, (_, part) in armour_body.PIECES.items():
        name = style + piece if style + piece in known else fallback + piece
        left = name + "L" if name + "L" in known else name
        wanted.append((name, part, (1,) if left != name else ((-1, 1) if part in SIDED else (1,))))
        if left != name:
            wanted.append((left, part, (-1,)))
    if helm:
        wanted.append((helm, "Head", (1,)))
    for name, part, sides in wanted:
        module = next(mod for mod in modules if name in mod.ITEMS)
        item = forge.finish(name, module.ITEMS[name]())
        maps = forge.bake(item, out, getattr(module, "MAP_SIZE", {}).get(name, forge.MAP_SIZE))
        meshes = forge.split_meshes(item)
        forge.baked_material(meshes, maps, tint)
        size, (px, pz) = BODY[part]
        for n, side in enumerate(sides):
            for mesh in meshes:
                copy = mesh if n == 0 else mesh.copy()
                if n > 0:
                    bpy.context.scene.collection.objects.link(copy)
                copy.scale = (size[0] * scale * side, size[1] * scale, size[2] * scale)
                copy.location = (x + px * side * scale, 300, pz * scale)  # parked away from the next bake
                made.append(copy)
    for part, (size, (px, pz)) in BODY.items():
        for side in ((-1, 1) if part in SIDED else (1,)):
            if part == "Head":  # the default R15 head is round
                bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=1, vertices=20, location=(x, 300, pz * scale))
            else:
                bpy.ops.mesh.primitive_cube_add(size=1, location=(x + px * side * scale, 300, pz * scale))
            box = bpy.context.active_object
            box.scale = tuple(s * scale * 0.98 for s in size)
            box.data.materials.append(skin)
            made.append(box)
    return made


def main() -> None:
    out, sheet = Path(sys.argv[1]), Path(sys.argv[2])
    scale = 1.0
    forge.reset()
    skin = dummy_material()
    groups = []
    for i, spec in enumerate(a for a in sys.argv[3:] if not a.startswith("--") and a != str(scale)):
        fields = spec.split(":") + ["", "", ""]
        style, helm, colour, fallback = fields[0], fields[1], fields[2] or "#80878F", fields[3] or "Gothic"
        tint = tuple((int(colour.lstrip("#")[k:k + 2], 16) / 255) ** 2.2 for k in (0, 2, 4))
        groups.append(figure(style, helm or None, out, tint, fallback, skin))
    build.SHEET_TURN = 0
    for i, group in enumerate(groups):  # stand them in a row, turned a little
        for obj in group:
            obj.location.y -= 300
            obj.location.x += i * 4.6
    scene = bpy.context.scene
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    width = 4.6 * len(groups)
    cam.data.ortho_scale = width
    scene.render.resolution_x = 640 * len(groups)
    scene.render.resolution_y = int(scene.render.resolution_x * FIGURE_HEIGHT / width)
    turn = math.radians(VIEW_TURN)
    cam.location = (width / 2 - 2.3 + 40 * math.sin(turn), -40 * math.cos(turn), FIGURE_HEIGHT / 2 - 0.25)
    cam.rotation_euler = (math.radians(90), 0, turn)
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle = 2.0, math.radians(12)
    sun.rotation_euler = (math.radians(55), 0, math.radians(-40))
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.39, 0.35, 1)
    scene.world = world
    scene.render.film_transparent = True
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = str(sheet)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
