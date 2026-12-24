"""Packs a creature's wet skin pictures into one small FBX, so that Studio's Import window brings them all in at once with their ids in place.

Purpose: one small square per mesh, called <Mesh>_Skin, that wears <Mesh>_SkinColor.png and <Mesh>_SkinRough.png; install_creatures.lua takes the
pictures over to the filed bodies and clears the squares away.
Dependencies: bpy, creature_kit.py (STUDIO_SCALE), the pictures of wet_skin.py in the model folder.
Usage: python skin_sheets.py <out folder> <model folder> [<model folder> ...]   writes <model folder's name>-skin.fbx for each
"""
from __future__ import annotations

import sys
from pathlib import Path

import bpy

from creature_kit import STUDIO_SCALE

SIDE, GAP = 4, 5  # studs
LIMIT = 20_000_000  # bytes Studio takes for one file


def square(folder: Path, name: str, at: int):
    me = bpy.data.meshes.new(name)
    corners = (0, 0, 0), (1, .1, 0), (1, 0, 1), (0, .1, 1)  # a little bent: a mesh without any depth may be refused
    me.from_pydata([(GAP * at + x * SIDE, y * SIDE, z * SIDE) for x, y, z in corners], [], [(0, 1, 2), (0, 2, 3)])
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", (0, 0, 1, 0, 1, 1, 0, 0, 1, 1, 0, 1))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    for kind, socket in (("Color", "Base Color"), ("Rough", "Roughness")):
        tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(folder / f"{name}{kind}.png"))
        if kind == "Rough":
            tex.image.colorspace_settings.name = "Non-Color"
        mat.node_tree.links.new(tex.outputs[0], shader.inputs[socket])
    me.materials.append(mat)


def main(out: Path, folders: list[Path]) -> None:
    out.mkdir(parents=True, exist_ok=True)
    for folder in folders:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        names = sorted(f.stem.removesuffix("Color") for f in folder.glob("*_SkinColor.png"))
        for at, name in enumerate(names):
            square(folder, name, at)
        target = out / f"{folder.name}-skin.fbx"
        bpy.ops.export_scene.fbx(filepath=str(target), object_types={"MESH"}, bake_space_transform=True, path_mode="COPY", embed_textures=True, global_scale=STUDIO_SCALE)
        assert target.stat().st_size < LIMIT, f"{target} is too big for Studio"
        print(target.name, target.stat().st_size, "bytes:", ", ".join(names))


if __name__ == "__main__":
    main(Path(sys.argv[1]), [Path(f) for f in sys.argv[2:]])
