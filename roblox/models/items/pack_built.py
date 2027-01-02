"""Packs models that build.py has already built and baked into FBX files for Studio's importer.

Purpose: pack.py bakes everything again; this takes finished meshes and maps as they are, so what goes into the game
is exactly what the approved pictures show. A metalness map that is black all over is left out (fewer uploads, less memory).
Dependencies: forge.py; a folder holding <Model>.fbx and <Model>_<Map>.png per model, and the build manifests (<module>.json).
Usage: python pack_built.py <built-dir> <manifests-dir> <out.fbx> Model [Model ...]
Also writes <out>.manifest.json for write_model_data.py.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import bpy
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import forge  # noqa: E402
from pack import STUDIO_SCALE  # noqa: E402

NO_METAL = 8  # brightest metalness value (of 255) that still counts as none


def entries(folder: Path) -> dict[str, tuple[str, dict]]:
    """{model: (module, its manifest entry)} over every build manifest below the folder; the newest build wins."""
    found: dict[str, tuple[str, dict]] = {}
    for path in sorted(folder.rglob("*.json"), key=lambda p: p.stat().st_mtime):
        for model, entry in json.loads(path.read_text()).items():
            found[model] = (path.stem, entry)
    return found


def main() -> None:
    built, target, names = Path(sys.argv[1]), Path(sys.argv[3]), sys.argv[4:]
    known = entries(Path(sys.argv[2]))
    forge.reset()
    manifest: dict = {}
    for name in names:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=str(built / f"{name}.fbx"))
        objects = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
        for obj in objects:
            obj.data.materials.clear()
        maps = {channel: built / f"{name}_{channel}.png" for channel in ("Color", "Roughness", "Metalness", "Normal")}
        forge.baked_material(objects, maps, tint=None)
        for image in bpy.data.images:
            image.name = Path(image.filepath).stem  # game_light.py finds the maps by these names
        if np.asarray(Image.open(maps["Metalness"]).convert("L")).max() <= NO_METAL:
            for obj in objects:
                nodes = obj.data.materials[0].node_tree
                socket = nodes.nodes["Principled BSDF"].inputs["Metallic"]
                nodes.nodes.remove(socket.links[0].from_node)
                socket.default_value = 0
        module, entry = known[name]
        if sorted(o.name for o in objects) != sorted(entry["meshes"]):
            raise SystemExit(f"{name}: meshes {[o.name for o in objects]} do not match the manifest {entry['meshes']}")
        manifest.setdefault(module, {})[name] = entry
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.fbx(filepath=str(target), use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE", bake_space_transform=True,
                             add_leaf_bones=False, path_mode="COPY", embed_textures=True, global_scale=STUDIO_SCALE)
    target.with_suffix(".manifest.json").write_text(json.dumps(manifest, indent=1))
    print(f"{target.name}: {len(names)} models, {target.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
