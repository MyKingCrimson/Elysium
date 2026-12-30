"""Packs several item models into one FBX with their baked maps embedded.

Purpose: Studio's 3D importer takes one file per dialog; a pack brings in many
models at once, each mesh as a MeshPart with its SurfaceAppearance.
Dependencies: forge.py and the model modules. Public API: command line only.
Usage: python pack.py <out.fbx> <work-dir> module[:Name,Name] [module ...]
Also writes <out>.manifest.json ({module: {model: meshes, triangles, unit, hinge}}) for write_model_data.py.
"""
from __future__ import annotations

import importlib
import json
import sys
from pathlib import Path

import bpy
import bmesh  # noqa: E402  (needs bpy loaded first)

sys.path.insert(0, str(Path(__file__).parent))
import forge  # noqa: E402

STUDIO_SCALE = 0.01  # Studio reads one FBX unit as 100 studs


def mirror(objects: list) -> None:
    """Flips meshes across X for the left side of the body. A MeshPart cannot
    be mirrored in the game, so the left limb needs geometry of its own."""
    for obj in objects:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        for v in bm.verts:
            v.co.x = -v.co.x
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(obj.data)
        bm.free()


def left_copy(objects: list, name: str) -> list:
    copies = []
    for obj in objects:
        copy = obj.copy()
        copy.data = obj.data.copy()
        copy.name = copy.data.name = name + "L" + obj.name[len(name):]
        bpy.context.scene.collection.objects.link(copy)
        copies.append(copy)
    mirror(copies)
    return copies


def main() -> None:
    target, work = Path(sys.argv[1]), Path(sys.argv[2])
    work.mkdir(parents=True, exist_ok=True)
    forge.reset()
    packed = []
    manifest: dict = {}
    for spec in sys.argv[3:]:
        module_name, _, only = spec.partition(":")
        module = importlib.import_module(module_name)
        workshop = getattr(module, "WORKSHOP", forge)  # sculpt.py for modules built with fine detail
        for name in (only.split(",") if only else list(module.ITEMS)):
            item = workshop.finish(name, module.ITEMS[name]())
            maps = workshop.bake(item, work, getattr(module, "MAP_SIZE", {}).get(name, forge.MAP_SIZE))
            objects = forge.split_meshes(item)
            forge.baked_material(objects, maps, tint=None)
            manifest.setdefault(module_name, {})[name] = {"meshes": [o.name for o in objects], "triangles": forge.triangles(objects),
                                                          "unit": getattr(module, "UNIT_OF", {}).get(name), "hinge": getattr(module, "HINGES", {}).get(name)}
            for obj in objects:
                obj.parent = None
                obj.location = (0, 300 + 20 * len(packed), 0)  # away from the next bake; reset before export
            packed.append(objects)
            # Blender +X is the wearer's left. The game puts "<piece>" on the right and "<piece>L" on the left.
            outer_left = getattr(module, "OUTER_LEFT", False)  # limbs modelled as left limbs (the plate.py sets)
            if name in getattr(module, "LEFT_ONLY", ()):
                if not outer_left:
                    mirror(objects)
            elif name in getattr(module, "MIRRORED", ()):
                packed.append(left_copy(objects, name))
                if outer_left:  # the pair changes sides: the copy keeps the left limb, the base becomes the right one
                    mirror(objects)
                    mirror(packed[-1])
    bpy.ops.object.select_all(action="DESELECT")
    for objects in packed:
        for obj in objects:
            obj.location = (0, 0, 0)
            obj.select_set(True)
    bpy.ops.export_scene.fbx(filepath=str(target), use_selection=True, mesh_smooth_type="FACE", bake_space_transform=True,
                             add_leaf_bones=False, path_mode="COPY", embed_textures=True,
                             global_scale=STUDIO_SCALE)
    target.with_suffix(".manifest.json").write_text(json.dumps(manifest, indent=1))
    print(f"{target.name}: {sum(len(o) for o in packed)} meshes from {len(packed)} models")


if __name__ == "__main__":
    main()
