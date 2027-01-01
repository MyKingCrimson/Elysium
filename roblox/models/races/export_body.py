"""Exports the female torso for the game: assets/races/bodies/female_torso.fbx, one mesh per body part and cut,
and src/shared/RaceTorsoData.lua, how far each lies inside the standard box (RaceBodies.sunk).

Usage: python export_body.py   (needs bpy)
Dependencies: bpy, body_shape.py. Meshes Body_<Cut>_UpperTorso and Body_<Cut>_LowerTorso, each centred on its own part;
scale as in export.py, but not turned: Studio's importer turns them itself. In Studio their size must read 2 x 1.6 x 1 and 2 x 0.4 x 1.
"""
from __future__ import annotations

import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import body_shape  # noqa: E402

FBX = HERE.parents[1] / "assets" / "races" / "bodies" / "female_torso.fbx"
DATA = HERE.parents[1] / "src" / "shared" / "RaceTorsoData.lua"
ROWS, COLUMNS = {"UpperTorso": 11, "LowerTorso": 5}, 9
STUDIO_SCALE = 0.01  # Studio reads one FBX unit as 100 studs
SHARP = 50  # degrees between faces that stay a hard edge


def torso_data() -> str:
    lines = ["--!strict", "-- Elysium: how far the female torso lies inside the box of the standard torso part. Written by",
             "-- models/races/export_body.py, never edited by hand. Depends on: nothing. Read by RaceBodies.sunk.",
             "-- [mesh] = { Front, Back, Side }: rows from the bottom up, columns across the face (Side: front to back);",
             "-- shares of the part's depth, for Side of its width.", "return {"]
    for cut in body_shape.CUTS:
        for part in body_shape.PARTS:
            lines.append(f"\tBody_{cut}_{part} = {{")
            for face, rows in body_shape.sunk(part, cut, ROWS[part], COLUMNS).items():
                lines.append(f"\t\t{face} = {{ " + ", ".join("{ " + ", ".join(f"{v:.3f}".rstrip("0").rstrip(".") for v in row) + " }" for row in rows) + " },")
            lines.append("\t},")
    return "\n".join(lines + ["} :: { [string]: { [string]: { { number } } } }"]) + "\n"


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for cut, part in ((c, p) for c in body_shape.CUTS for p in body_shape.PARTS):
        low, high = body_shape.PARTS[part]
        m = body_shape.torso(part, cut)
        me = bpy.data.meshes.new(f"Body_{cut}_{part}")
        me.from_pydata((m.verts - [0, 0, (low + high) / 2]).tolist(), [], m.faces)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([c for face in m.uv for c in face], np.float32).ravel())
        me.shade_smooth()
        me.set_sharp_from_angle(angle=np.radians(SHARP))
        assert not me.validate(), part
        ob = bpy.data.objects.new(me.name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
        print(me.name, "triangles", sum(len(f) - 2 for f in m.faces))
    DATA.write_text(torso_data())
    FBX.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.fbx(filepath=str(FBX), use_selection=True, mesh_smooth_type="FACE", bake_space_transform=True,
                             add_leaf_bones=False, global_scale=STUDIO_SCALE)


if __name__ == "__main__":
    main()
