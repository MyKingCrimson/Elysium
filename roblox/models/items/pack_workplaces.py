"""Packs the finished ore and smithy models for Studio's importer: one file per model, its own pictures inside.

Purpose: the files of build_ores.py and cracks.py hold bare meshes at Blender's size with the pictures beside them; Studio
would bring those in grey and a hundred times too large. The packs are named pack_workplaces_<Model>, which install_workplaces.lua looks for.
Meshes that shine by themselves and the cracks on an ore get no pictures: the installer dresses them.
Dependencies: forge.py, pack.py (STUDIO_SCALE), game_light.py.
Usage: python pack_workplaces.py <folder with the models> <out folder> Model [Model ...]
"""
from __future__ import annotations

import re
import sys
import tempfile
from pathlib import Path

import bpy
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import forge  # noqa: E402
from game_light import relight  # noqa: E402
from pack import STUDIO_SCALE  # noqa: E402

PLAIN = re.compile(r"_(Glow|Heart|Crack|Reach|Loose)$")
NO_METAL = 8  # brightest metalness value (of 255) that still counts as none
VEIN_LIFT = 0.5  # the ores are painted paler than the smithy; a full lift would wash out coal and obsidian
UNLIT = {"VeinCrack"}  # its darkness is the crack, and its edges are see-through


def pack(folder: Path, out: Path, name: str) -> None:
    forge.reset()
    bpy.ops.import_scene.fbx(filepath=str(folder / f"{name}.fbx"))
    objects = [o for o in bpy.data.objects if o.type == "MESH"]
    maps = {c: folder / f"{name}_{c}.png" for c in ("Color", "Roughness", "Metalness", "Normal")}
    skinned = [o for o in objects if not PLAIN.search(o.name)]
    for obj in objects:
        obj.data.materials.clear()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes["Principled BSDF"]
    for channel, socket in (("Color", "Base Color"), ("Roughness", "Roughness"), ("Metalness", "Metallic"), ("Normal", "Normal")):
        path = maps[channel]
        if not path.exists():
            if name not in UNLIT:
                raise SystemExit(f"{path} is missing")
            continue
        if channel == "Metalness" and np.asarray(Image.open(path).convert("L")).max() <= NO_METAL:
            continue
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(path))
        node.image.name = path.stem  # game_light.py finds the pictures by these names
        colour = node.outputs["Color"]
        if channel != "Color":
            node.image.colorspace_settings.name = "Non-Color"
        if channel == "Normal":
            bump = tree.nodes.new("ShaderNodeNormalMap")
            tree.links.new(colour, bump.inputs["Color"])
            colour = bump.outputs["Normal"]
        tree.links.new(colour, bsdf.inputs[socket])
    for obj in skinned:
        obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="SELECT")
    target = out / f"pack_workplaces_{name}.fbx"
    with tempfile.TemporaryDirectory() as work:
        raw = Path(work) / "raw.fbx"
        bpy.ops.export_scene.fbx(filepath=str(raw), use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE", bake_space_transform=True,
                                 add_leaf_bones=False, path_mode="COPY", embed_textures=True, global_scale=STUDIO_SCALE)
        relight(str(raw), str(target), {name: 0 if name in UNLIT else VEIN_LIFT if name.startswith("Vein") else 1})
    print(f"PACKED {name}: {len(objects)} meshes, {len(skinned)} with pictures, {target.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    source, target = Path(sys.argv[1]), Path(sys.argv[2])
    target.mkdir(parents=True, exist_ok=True)
    for model in sys.argv[3:]:
        pack(source, target, model)
