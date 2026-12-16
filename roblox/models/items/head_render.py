"""Close-up of helms on a bare R15 head and shoulders, for judging faces and hoods.

Purpose: the full-body sheet shows a helm at a few dozen pixels; this one fills
the frame with the head, turned three-quarters, so muzzles, ears and visors can be judged.
Dependencies: bpy, forge.py, mannequin.py (bake + material helpers), the armour modules.
Usage: python head_render.py <out-dir> <sheet.png> Helm[:#tint] ...
"""
from __future__ import annotations

import math
import os
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).parent))
import armour_forged  # noqa: E402
import armour_hide  # noqa: E402
import armour_lore  # noqa: E402
import armour_styles  # noqa: E402
import forge  # noqa: E402
import mannequin  # noqa: E402

SPACING = 3.2  # studs between heads
TURN = float(os.environ.get("HEAD_TURN", 35))  # degrees the heads are turned towards the camera's right (0 = front, 90 = side)
LOOK_DOWN = float(os.environ.get("HEAD_LOOK_DOWN", 14))  # degrees the camera looks down, so a crown's shape shows
SAMPLES = int(os.environ.get("HEAD_SAMPLES", 48))  # low is enough for a silhouette sheet


def main() -> None:
    out, sheet = Path(sys.argv[1]), Path(sys.argv[2])
    specs = sys.argv[3:]
    forge.reset()
    skin = bpy.data.materials.new("Skin")
    skin.use_nodes = True
    skin.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = tuple((c / 255) ** 2.2 for c in mannequin.SKIN) + (1,)
    cloth = bpy.data.materials.new("Shirt")
    cloth.use_nodes = True
    cloth.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.12, 0.1, 0.09, 1)
    modules = (armour_forged, armour_styles, armour_hide, armour_lore)
    for i, spec in enumerate(specs):
        name, _, colour = spec.partition(":")
        tint = tuple((int((colour or "#80878F").lstrip("#")[k:k + 2], 16) / 255) ** 2.2 for k in (0, 2, 4))
        module = next(m for m in modules if name in m.ITEMS)
        item = forge.finish(name, module.ITEMS[name]())
        maps = forge.bake(item, out, getattr(module, "MAP_SIZE", {}).get(name, forge.MAP_SIZE))
        meshes = forge.split_meshes(item)
        forge.baked_material(meshes, maps, tint)
        x = i * SPACING
        group = []
        for mesh in meshes:
            mesh.scale = (1.2, 1.2, 1.2)
            mesh.location = (0, 0, 0)
            group.append(mesh)
        bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=1, vertices=24, location=(0, 0, 0))
        head = bpy.context.active_object
        head.scale = (1.2 * 0.98, 1.2 * 0.98, 1.2 * 0.98)
        head.data.materials.append(skin)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, -1.4))
        torso = bpy.context.active_object
        torso.scale = (2.0, 1.0, 1.6)
        torso.data.materials.append(cloth)
        group += [head, torso]
        pivot = bpy.data.objects.new(f"Pivot{i}", None)
        bpy.context.scene.collection.objects.link(pivot)
        for obj in group:
            obj.parent = pivot
        pivot.location = (x, 0, 0)
        pivot.rotation_euler = (0, 0, math.radians(TURN))
    scene = bpy.context.scene
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    width = SPACING * len(specs)
    cam.data.ortho_scale = width
    scene.render.resolution_x = 700 * len(specs)
    scene.render.resolution_y = int(scene.render.resolution_x * 3.2 / width)
    cam.location = (width / 2 - SPACING / 2, -40, 0.25 + 40 * math.tan(math.radians(LOOK_DOWN)))
    cam.rotation_euler = (math.radians(90 - LOOK_DOWN), 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle = 2.2, math.radians(12)
    sun.rotation_euler = (math.radians(55), 0, math.radians(-30))
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.39, 0.35, 1)
    scene.world = world
    scene.render.film_transparent = True
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = True
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = str(sheet)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
