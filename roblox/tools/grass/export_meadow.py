#!/usr/bin/env python3
"""Packs the meadow meshes for Studio and writes how each one sits on its root.

    python3 roblox/tools/grass/export_meadow.py      (needs bpy)
      roblox/assets/grass_meadow.fbx          one MeshPart per mesh, named MW_<name>, in studs
      roblox/src/shared/GrassMeadowMeshes.lua  size and root offset of each mesh, read by GrassMeadow
    python3 roblox/tools/grass/export_meadow.py LaceFern LaceFernFar PaleCaps ... (all of make_wood_floor_meshes.NEW, in that order):
      roblox/assets/grass_wood_floor.fbx      the floors of the five woods
    python3 roblox/tools/grass/export_meadow.py Reed Sedge ...   only these, for a place that has the others already:
      roblox/assets/grass_ground_in_use.fbx   (the sizes must be those already written in GrassMeadowMeshes.lua)

    python3 roblox/tools/grass/export_meadow.py look     the near shapes of Jan 2 that take the place of the ones in the game:
      roblox/assets/grass_look.fbx            and their lines in GrassMeadowMeshes.lua are written anew

A MeshPart sits on the middle of its box, not on its root: the grass leans downwind, so the box is not centred.
Off is where the middle lies from the root, Size the box, both in shares of the drawn width and height.
MW_Clump1Single and MW_Sward1Single have one face per blade instead of two: they are only there to see in Studio
whether DoubleSided looks the same for half the triangles.
"""
import os
import sys

import make_meadow_meshes as meadow
import make_wood_floor_meshes as floors

HERE = os.path.dirname(os.path.abspath(__file__))
FBX = os.path.join(HERE, "..", "..", "assets", "grass_meadow.fbx")
LUA = os.path.join(HERE, "..", "..", "src", "shared", "GrassMeadowMeshes.lua")


# The woods' own models, copied inside the place by the installer (GrassWoodFloor.BORROWED): box from the playtest file of Jan 1,
# never uploaded. Their triangles are not known outside Studio; 400 is a guess for the tests.
LOOK = [*("%s%d" % (k, i) for k, n in (("Clump", 3), ("Sward", 2), ("Stand", 2), ("Lawn", 2), ("Tuft", 2)) for i in range(1, n + 1)),
        *(k + f for k in ("Dock", "Bracken", "Bramble", "Mullein", "Poppy") for f in ("", "Far"))]
BORROWED = {"WoodBell": (3.398, 1.889, 3.109, .5), "WoodMoss": (4.802, .992, 3.169, .42), "WoodDrift": (12.149, 1.842, 6.545, .42)}


def single(mesh):
    """Every second triangle is the first one seen from behind."""
    out = dict(mesh, tris=mesh["tris"] // 2)
    for k in "vnc":
        out[k] = [f for t in range(0, mesh["tris"], 2) for f in mesh[k][t * 9:t * 9 + 9]]
    return out


def main():
    import bpy
    import numpy as np
    meshes = {**meadow.build(), **{k: m for k, m in floors.build().items() if k in floors.NEW}}
    meshes["Clump1Single"], meshes["Sward1Single"] = single(meshes["Clump1"]), single(meshes["Sward1"])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    lines, only = [], sys.argv[1:]
    look = only == ["look"]
    if look:
        only = LOOK
    meshes = {k: m for k, m in meshes.items() if not only or k in only}
    assert not only or len(meshes) == len(only), set(only) - set(meshes)
    for name, m in meshes.items():
        w, h = m["size"]
        v = np.array(m["v"]).reshape(-1, 3)
        lo, hi = v.min(0), v.max(0)
        size, off = hi - lo, (hi + lo) / 2
        p = v * [w, h, w]
        me = bpy.data.meshes.new("MW_" + name)
        me.from_pydata([(x, -z, y) for x, y, z in p], [], [(i, i + 1, i + 2) for i in range(0, len(p), 3)])
        col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        c = np.array(m["c"]).reshape(-1, 3)
        col.data.foreach_set("color_srgb", np.concatenate([c, np.ones((len(c), 1))], 1).astype(np.float32).ravel())
        n = np.array(m["n"]).reshape(-1, 3)
        me.normals_split_custom_set([(a, -k, b) for a, b, k in n])
        ob = bpy.data.objects.new("MW_" + name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
        lines.append("\t%s = { W = %.3f, H = %.3f, Size = Vector3.new(%.4f, %.4f, %.4f), Off = Vector3.new(%.4f, %.4f, %.4f), Tris = %d },"
                     % (name, w, h, *size, *off, m["tris"]))
    if not only:
        lines += ["\t%s = { W = %.3f, H = %.3f, Size = Vector3.new(1.0000, 1.0000, %.4f), Off = Vector3.new(0.0000, %.4f, 0.0000), Tris = 400 }," % (k, w, h, d / w, o) for k, (w, h, d, o) in BORROWED.items()]
    fbx = os.path.join(os.path.dirname(FBX), "grass_wood_floor.fbx" if only == list(floors.NEW) else "grass_ground_in_use.fbx") if only else FBX
    if look:
        fbx = os.path.join(os.path.dirname(FBX), "grass_look.fbx")
        new = {x.split(" = ")[0]: x for x in lines}
        text = "\n".join(new.get(x.split(" = ")[0], x) for x in open(LUA).read().split("\n"))
        open(LUA, "w").write(text)
    elif only:
        known = open(LUA).read()
        assert all(x in known for x in lines), "these shapes are not the ones in GrassMeadowMeshes.lua"
    bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, mesh_smooth_type="FACE", bake_space_transform=True,
                             add_leaf_bones=False, colors_type="SRGB", global_scale=0.01)
    if only:
        return print(len(meshes), "meshes", os.path.getsize(fbx), "bytes")
    with open(LUA, "w") as f:
        f.write("--!strict\n-- GENERATED by roblox/tools/grass/export_meadow.py. Do not edit by hand.\n"
                "-- W, H = the drawn width and height in studs; Size = the mesh's box and Off = its middle seen from the root,\n"
                "-- both in shares of that width and height.\nreturn {\n" + "\n".join(lines) + "\n}\n")
    print(len(meshes), "meshes", os.path.getsize(FBX), "bytes")


if __name__ == "__main__":
    main()
