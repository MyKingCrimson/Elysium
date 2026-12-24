"""Exports the beards and face items for the game: FBX packs with vertex colours and the data module.

Usage: python export.py <out-dir>   (needs bpy; writes face_pack_beards.fbx, face_pack_items.fbx there and roblox/face/FaceItemShapes.lua)
Dependencies: bpy, beards.py, wears.py, the hair kit. One MeshPart each in Studio, named
  Beard_<Id>_<Channel>[Plate]   Hair and Lip (dyed; Lip = the moustache alone), Stubble (coloured like the skin), Tie (metal); Plate = over a breastplate
  Wear_<Id>_<Finish>            Matte, Metal, Glass: every paint of that finish in one mesh, its colour in the vertex colours

Axes: as roblox/models/hair/export.py: kit point (x, y, z) is (-x, z, y) in the game, meshes are written half a turn round.
"""
from __future__ import annotations

import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import beards  # noqa: E402
import wears  # noqa: E402

DATA = HERE.parents[1] / "face" / "FaceItemShapes.lua"
STUDIO_SCALE = 0.01  # Studio reads one FBX unit as 100 studs
GROUPS = ("Short", "Moustaches", "Full", "Long", "Braided")
MOVED = 1e-4


def mesh_object(name: str, verts, faces, colours, sharp: float):
    """colours: one sRGB triple per vertex, as displayed; Studio multiplies the part colour by it."""
    me = bpy.data.meshes.new(name)
    me.from_pydata((np.array(verts) * [-1, -1, 1]).tolist(), [], faces)
    corner = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", corner)
    rgb = np.clip(np.asarray(colours, np.float32), 0, 1)[corner]
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    col.data.foreach_set("color_srgb", np.concatenate([rgb, np.ones((len(rgb), 1), np.float32)], 1).ravel())
    me.shade_smooth()
    me.set_sharp_from_angle(angle=np.radians(sharp))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.select_set(True)


def num(a) -> str:
    return "{ " + ", ".join(f"{float(x):.4f}".rstrip("0").rstrip(".") for x in a) + " }"


def shape(channel: str, verts) -> str:
    p = np.array(verts)
    p = np.stack([-p[:, 0], p[:, 2], p[:, 1]], 1)
    lo, hi = p.min(0), p.max(0)
    return f'{{ channel = "{channel}", size = {num(hi - lo)}, offset = {num((lo + hi) / 2)} }}'


def beard_channels(name: str, plate: bool) -> dict:
    """channel -> (verts, faces, shades), the moustache split off as Lip."""
    out = {}
    for part in ("beard", "lip"):
        h = beards.build(name, plate, part)
        for c in h.v:
            if h.v[c] and h.f[c]:
                out["Lip" if part == "lip" else c] = (h.v[c], h.f[c], h.c[c])
    return out


def export_beards(out: Path) -> list[str]:
    rows = []
    for name, st in beards.BEARDS.items():
        shapes, plain = [], beard_channels(name, False)
        over = beard_channels(name, True) if st.get("hangs") else {}
        for channel, (v, f, c) in plain.items():
            mesh_object(f"Beard_{name}_{channel}", v, f, np.repeat(np.array(c)[:, None], 3, 1), beards.SHARP)
            shapes.append(shape(channel, v))
        plates = []
        for channel, (v, f, c) in over.items():
            if np.abs(np.array(v) - np.array(plain[channel][0])).max() < MOVED:
                continue  # this mesh is the same over a breastplate
            mesh_object(f"Beard_{name}_{channel}Plate", v, f, np.repeat(np.array(c)[:, None], 3, 1), beards.SHARP)
            plates.append(shape(channel, v))
        tris = sum(len(p) - 2 for _, f, _ in plain.values() for p in f)
        plate = f", plate = {{ {', '.join(plates)} }}" if plates else ""
        long = ", long = true" if st.get("hangs") is True else ""
        rows.append(f'\t\t{{ id = "{name}", name = "{st["label"]}", group = "{st["group"]}", tris = {tris}{long}, meshes = {{ {", ".join(shapes)} }}{plate} }},\n')
    save(out / "face_pack_beards.fbx")
    return rows


def finish(paint: str) -> str:
    _, _, metal, clear = wears.PAINT[paint]
    return "Glass" if clear else "Metal" if metal >= .3 else "Matte"


def export_wears(out: Path) -> list[str]:
    rows = []
    for name, st in wears.WEARS.items():
        piece, merged = wears.build(name), {}
        for paint, verts in piece.v.items():
            V, F, C = merged.setdefault(finish(paint), ([], [], []))
            rgb = np.array([int(wears.PAINT[paint][0][i:i + 2], 16) / 255 for i in (1, 3, 5)])
            F.extend(tuple(i + len(V) for i in f) for f in piece.f[paint])
            C.extend((np.array(piece.c[paint])[:, None] * rgb).tolist())
            V.extend(verts)
        shapes = []
        for channel, (v, f, c) in merged.items():
            mesh_object(f"Wear_{name}_{channel}", v, f, c, wears.SHARP)
            shapes.append(shape(channel, v))
        free = ", free = true" if st.get("free") else ""
        rows.append(f'\t\t{{ id = "{name}", name = "{st["label"]}", place = "{st["place"]}", where = "{st["where"]}"{free}, tris = {piece.tris()}, meshes = {{ {", ".join(shapes)} }} }},\n')
    save(out / "face_pack_items.fbx")
    return rows


def save(file: Path):
    print(f"{file.name}: {len(bpy.context.selected_objects)} meshes")
    bpy.ops.export_scene.fbx(filepath=str(file), use_selection=True, mesh_smooth_type="FACE", bake_space_transform=True,
                             add_leaf_bones=False, colors_type="SRGB", global_scale=STUDIO_SCALE)
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main(out: Path):
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    b, w = export_beards(out), export_wears(out)
    DATA.write_text("--!strict\n-- Purpose: the beards and face items and where their meshes sit (GENERATED by roblox/models/face/export.py; do not edit).\n"
                    "-- Dependencies: none (pure data). Studs, in the space of a head 1.2 studs tall: x right, y up, -z the face.\n"
                    "-- Public API: { Groups, Beards = { { id, name, group, tris, long?, meshes = { { channel, size, offset } }, plate? = { the same, over a breastplate } } },\n"
                    "--   Wears = { { id, name, place, where, free?, tris, meshes } } }.\n\n"
                    "return {\n\tGroups = { " + ", ".join(f'"{g}"' for g in GROUPS) + " },\n\tBeards = {\n" + "".join(b) + "\t},\n\tWears = {\n" + "".join(w) + "\t},\n}\n")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
