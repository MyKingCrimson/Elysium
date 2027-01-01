"""Exports the race parts for the game: one FBX with vertex colours, and where each mesh sits.

Usage: python export.py [<Shape>[,<Shape>] <out.fbx>]   (needs bpy; with shapes: only their own new meshes, for a small import; else writes roblox/assets/races/parts/race_parts.fbx and
roblox/tools/races/race-parts.json, which export.cjs puts into RaceLookData.lua)
Dependencies: bpy, race_parts.py. Every mesh is named RacePart_<Shape>_<Channel>, one MeshPart each in Studio; parts
on both forearms have a second, mirrored mesh for the right arm (_R).

Axes, as for the hair (models/hair/export.py): a kit point (x, y, z) sits at (-x, z, y) in the game, and Studio reads
a Blender point (x, y, z) as (x, z, -y), so the meshes are written half a turn round.
Studio's importer of Dec 22 2026 turned them back; RaceBodies.CFG.MeshTurn undoes that.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import race_parts  # noqa: E402

ROBLOX = HERE.parents[1]
FBX = ROBLOX / "assets" / "races" / "parts" / "race_parts.fbx"
DATA = ROBLOX / "tools" / "races" / "race-parts.json"
STUDIO_SCALE = 0.01  # Studio reads one FBX unit as 100 studs
SHARP = 50  # degrees between faces that stay a hard edge
SIDES = {"LowerArms": (("LeftLowerArm", False), ("RightLowerArm", True)), "LeftLowerArm": (("LeftLowerArm", False),)}


def mesh_object(name, part, channel):
    me = bpy.data.meshes.new(name)
    me.from_pydata((np.array(part.v[channel]) * [-1, -1, 1]).tolist(), [], part.f[channel])
    shade = np.array(part.c[channel], dtype=np.float32)
    corner = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", corner)
    # Byte corner colours hold the shade as displayed (sRGB), which is what Studio multiplies the part colour by
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    col.data.foreach_set("color_srgb", np.concatenate([shade[corner], np.ones((len(corner), 1), np.float32)], 1).ravel())
    me.shade_smooth()
    me.set_sharp_from_angle(angle=np.radians(SHARP))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.select_set(True)


def meshes_of(shape, anchor, open_rows=()):
    """Writes the meshes of one shape and returns their places. open_rows: those of the open pose; a channel that is the
    same there is not written twice."""
    rows = []
    for on, mirrored in SIDES.get(anchor, ((None, False),)):
        part = race_parts.SHAPES[shape]()
        if mirrored:
            part = part.mirrored()
        for channel in part.v:
            name = f"RacePart_{shape}_{channel[0].upper()}{channel[1:]}" + ("_R" if mirrored else "")
            p = np.array(part.v[channel])
            p = np.stack([-p[:, 0], p[:, 2], p[:, 1]], 1)
            lo, hi = p.min(0), p.max(0)
            row = {"name": name, "channel": channel, "size": (hi - lo).round(4).tolist(), "offset": ((lo + hi) / 2).round(4).tolist(),
                         "tris": sum(len(f) - 2 for f in part.f[channel])} | ({"on": on} if on else {})
            same = [o for o in open_rows if {**o, "name": name} == row]
            if not same:
                mesh_object(name, part, channel)
            rows.append(same[0] if same else row)
    return rows


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    out = {}
    for people, slots in race_parts.PEOPLES.items():
        out[people] = []
        for slot, anchor, shapes in slots:
            if slot in race_parts.NOT_EXPORTED:
                continue
            row = {"slot": slot, "anchor": anchor}
            if (people, slot) in race_parts.OPTIONAL:
                row["optional"] = True
            form = race_parts.FORMS.get((people, slot))
            if form:
                row["form"] = form
            default = race_parts.DEFAULTS.get(people, {}).get(slot)
            if default:
                row["default"] = shapes.index(default) + 1
            row["shapes"] = []
            for s in shapes:
                shape = {"shape": s, "name": race_parts.NAMES[s], "meshes": meshes_of(s, anchor)}
                if s in race_parts.COVERED:
                    shape["covered"] = meshes_of(race_parts.COVERED[s], anchor, shape["meshes"])
                row["shapes"].append(shape)
            out[people].append(row)
    only = sys.argv[1:3]
    if only:
        for ob in bpy.context.scene.objects:
            ob.select_set(ob.name.startswith(tuple(f"RacePart_{o}_" for o in only[0].split(","))))
    target = Path(only[1]).resolve() if only else FBX
    target.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.fbx(filepath=str(target), use_selection=True, mesh_smooth_type="FACE", bake_space_transform=True,
                             add_leaf_bones=False, colors_type="SRGB", global_scale=STUDIO_SCALE)
    if only:
        return
    DATA.write_text(json.dumps(out, indent=1) + "\n")
    rows = [m for slots in out.values() for s in slots for sh in s["shapes"] for m in sh["meshes"] + sh.get("covered", [])]
    rows = list({m["name"]: m for m in rows}.values())
    print(f"{FBX.name}: {len(rows)} meshes, {sum(m['tris'] for m in rows)} triangles, {FBX.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
