"""One import file from carved pieces: every model once, upright, with its own colour, normal and packed roughness/metal picture.

Purpose: one drop in Studio's Import window instead of a model and four pictures each. Dependencies: bpy, PIL.
Usage: python3 one_file.py <folder of Name.fbx + Name_*.png> <out.glb> <Name,Name,..> [--turned]. Writes <out>.json too: centre and size of each mesh in Roblox axes.
--turned: the shapes lie half round in the file, because Studio's import turns them half round: for pieces that a script sets down without a turn of its own.
"""
import json
import math
import sys
import tempfile
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix
from PIL import Image


def material(name: str, folder: Path, work: Path):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt, shader = m.node_tree, m.node_tree.nodes["Principled BSDF"]
    rough = Image.open(folder / f"{name}_Roughness.png").convert("L")
    metal = folder / f"{name}_Metalness.png"
    metal = Image.open(metal).convert("L") if metal.exists() else Image.new("L", rough.size, 0)
    packed = work / f"{name}_ORM.png"
    Image.merge("RGB", (Image.new("L", rough.size, 255), rough, metal)).save(packed)

    def picture(path, data):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(path))
        if data:
            t.image.colorspace_settings.name = "Non-Color"
        return t.outputs[0]
    nt.links.new(picture(folder / f"{name}_Color.png", False), shader.inputs["Base Color"])
    bump = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(picture(folder / f"{name}_Normal.png", True), bump.inputs["Color"])
    nt.links.new(bump.outputs[0], shader.inputs["Normal"])
    split = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(picture(packed, True), split.inputs[0])
    nt.links.new(split.outputs[1], shader.inputs["Roughness"])
    nt.links.new(split.outputs[2], shader.inputs["Metallic"])
    return m


def main() -> None:
    folder, out, names = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3].split(",")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    work, book = Path(tempfile.mkdtemp()), {}
    for name in names:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.ops.import_scene.fbx(filepath=str(folder / f"{name}.fbx"))
        parts = [o for o in bpy.context.selected_objects if o.type == "MESH"]
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.parent = None
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        o.name = o.data.name = name
        o.data.materials.clear()
        o.data.materials.append(material(name, folder, work))
        co = np.array([v.co for v in o.data.vertices])
        lo, hi = co.min(0), co.max(0)
        mid, size = (lo + hi) / 2, hi - lo
        o.data.calc_loop_triangles()
        book[name] = {"at": [round(float(v), 4) for v in (mid[0], mid[2], -mid[1])], "size": [round(float(v), 4) for v in (size[0], size[2], size[1])], "triangles": len(o.data.loop_triangles)}
        if "--turned" in sys.argv:
            o.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_yup=True, export_animations=False, export_tangents=False)
    out.with_suffix(".json").write_text(json.dumps(book, indent=1))
    print(json.dumps(book, indent=0), len(book), "models,", sum(b["triangles"] for b in book.values()), "triangles,", round(out.stat().st_size / 1e6, 1), "MB")


main()
