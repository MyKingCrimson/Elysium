"""Exports the female torso for the game: assets/races/bodies/female_torso.fbx, one mesh per body part and cut.

Usage: python export_body.py   (needs bpy)
Dependencies: bpy, body_shape.py. Meshes Body_<Cut>_UpperTorso and Body_<Cut>_LowerTorso, each centred on its own part;
axes and scale as in export.py. In Studio their size must read 2 x 1.6 x 1 and 2 x 0.4 x 1.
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
STUDIO_SCALE = 0.01  # Studio reads one FBX unit as 100 studs
SHARP = 50  # degrees between faces that stay a hard edge


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for cut, part in ((c, p) for c in body_shape.CUTS for p in body_shape.PARTS):
        low, high = body_shape.PARTS[part]
        m = body_shape.torso(part, cut)
        me = bpy.data.meshes.new(f"Body_{cut}_{part}")
        me.from_pydata(((m.verts - [0, 0, (low + high) / 2]) * [-1, -1, 1]).tolist(), [], m.faces)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array([c for face in m.uv for c in face], np.float32).ravel())
        me.shade_smooth()
        me.set_sharp_from_angle(angle=np.radians(SHARP))
        assert not me.validate(), part
        ob = bpy.data.objects.new(me.name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
        print(me.name, "triangles", sum(len(f) - 2 for f in m.faces))
    FBX.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.fbx(filepath=str(FBX), use_selection=True, mesh_smooth_type="FACE", bake_space_transform=True,
                             add_leaf_bones=False, global_scale=STUDIO_SCALE)


if __name__ == "__main__":
    main()
