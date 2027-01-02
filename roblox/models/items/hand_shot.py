"""Weapons in a character's hand, for their size: R15 bodies in the game's measures, mist light.

Dependencies: mannequin.py, studio_shot.py. Usage: python3 hand_shot.py <built> <out.jpg> <Name,Name,..> <Shirt#hex+Pants#hex> [width]
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).parent))
import forge  # noqa: E402
import mannequin as Q  # noqa: E402
import studio_shot as T  # noqa: E402

STEP = 4.3
TILT = {"Gatekey": 9, "Doubletide": 11}  # degrees in the plane of the fist: these reach the ground, so their lower end goes outwards
OUT = {"Gatekey": 10, "Doubletide": 12}  # degrees: and a little forward


def body(x: float, cloth, skin) -> None:
    elbow = Matrix.Translation((x - 1.5, 0, 3.5))
    bend = elbow @ Matrix.Rotation(math.radians(-82), 4, "X") @ elbow.inverted()
    for part, (size, (px, pz)) in Q.BODY.items():
        for side in (-1, 1) if part in Q.SIDED else (1,):
            bpy.ops.mesh.primitive_cube_add(size=1)
            o = bpy.context.active_object
            if part == "Head":
                size = (1.05, 1.05, 1.15)
            else:
                Q.map_box(o, part, side)
            o.matrix_world = Matrix.Translation((x + px * side, 0, pz)) @ Matrix.Diagonal((*[s * 0.96 for s in size], 1))
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
            m = o.modifiers.new("Round", "BEVEL")
            m.width, m.segments = (0.36, 6) if part == "Head" else (0.14, 4)
            bpy.ops.object.shade_smooth()
            o.data.materials.append(skin if part in ("Head", "Hand") else cloth)
            if side < 0 and part in ("LowerArm", "Hand"):
                o.matrix_world = bend @ o.matrix_world


def main() -> None:
    folder, out, names, base = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3].split(","), sys.argv[4]
    width = int(sys.argv[5]) if len(sys.argv) > 5 else 1800
    bpy.ops.wm.read_factory_settings(use_empty=True)
    Q.SKIN = (62, 54, 48)  # what shows between the drawn clothes
    cloth = Q.body_material(base, out.parent)
    skin = bpy.data.materials.new("Skin")
    skin.use_nodes = True
    skin.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.2, 0.13, 0.095, 1)
    for i, name in enumerate(names):
        x = i * STEP
        body(x, cloth, skin)
        bpy.ops.import_scene.fbx(filepath=str(folder / f"{name}.fbx"))
        parts = [o for o in bpy.context.selected_objects if o.type == "MESH"]
        forge.baked_material(parts, {m: folder / f"{name}_{m}.png" for m in ("Color", "Normal", "Roughness", "Metalness")}, None)
        for o in parts:
            o.matrix_world = Matrix.Translation((x - 1.5, -1.14, 3.34)) @ Matrix.Rotation(math.radians(OUT.get(name, 0)), 4, "X") @ Matrix.Rotation(math.radians(TILT.get(name, -14)), 4, "Y") @ Matrix.Rotation(math.radians(200), 4, "Z") @ o.matrix_world
    mid, tall = (len(names) - 1) * STEP / 2 - 1.0, 10.4
    T.stage(mid, 4.5, tall, width, int(width * tall / (STEP * len(names) + 3.4)), 0.05, max(1, STEP * len(names) / tall), turn=16)
    path = out.with_suffix(".png")
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    T.mist(path)


if __name__ == "__main__":
    main()
