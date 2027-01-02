"""Bakes the veins, the carried goods and the smithy and puts every mesh where the game wants it.

Purpose: what was baked aside (ores.APART) or drawn large (ore_goods.SMALL) is moved home before export, so all meshes of a vein share one origin.
Dependencies: build.py's workshop (sculpt.py, forge.py), ores.py, ore_goods.py, smithy.py.
Usage: python build_ores.py <out-dir> <Name,Name|all|goods|smithy> [picture size, for a quick look]   writes <Name>.fbx, <Name>_<Map>.png and <Name>.sizes.json
(per mesh: triangles, size and middle in studs; Blender axes: x right, y back, z up).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

import forge
import ore_goods as G
import ores as O
import painted as P
import sculpt as S
import smithy as W


def home(objects) -> None:
    names = list(G.GOODS()) if objects[0].name.startswith("OreGoods") else []
    for obj in objects:
        kind = obj.name.partition("_")[2]
        if kind in ("Broken", "Crack"):
            obj.data.transform(Matrix.Translation((-O.APART * (2 if kind == "Crack" else 1), 0, 0)))
        elif kind in names:
            obj.data.transform(Matrix.Scale(G.SMALL, 4) @ Matrix.Translation(-G.spot(names.index(kind))))


def main() -> None:
    out, asked = Path(sys.argv[1]), sys.argv[2]
    items = O.ITEMS | G.ITEMS | W.ITEMS
    names = list(O.ITEMS) if asked == "all" else list(W.ITEMS) if asked == "smithy" else ["OreGoods"] if asked == "goods" else ["Vein" + n if "Vein" + n in items else n for n in asked.split(",")]
    for name in names:
        forge.reset()
        P.FIRE = None  # only ores.vein() lights one
        item = S.finish(name, items[name]())
        S.bake(item, out, int(sys.argv[3]) if len(sys.argv) > 3 else (O.MAP_SIZE | G.MAP_SIZE | W.MAP_SIZE)[name])
        objects = forge.split_meshes(item)
        for o in list(S.bpy.data.objects):  # helpers of ore_goods.GOODS()
            if o not in objects:
                S.bpy.data.objects.remove(o)
        home(objects)
        for o in list(S.bpy.data.objects):
            if o not in objects:
                S.bpy.data.objects.remove(o)
        path = forge.export(objects, out)
        path.replace(out / f"{name}.fbx")
        sizes = {}
        for obj in objects:
            points = [v.co for v in obj.data.vertices]
            lo, hi = (Vector(f(p[i] for p in points) for i in range(3)) for f in (min, max))
            sizes[obj.name] = {"triangles": forge.triangles([obj]), "size": [round(c, 4) for c in hi - lo], "middle": [round(c, 4) for c in (hi + lo) / 2]}
        (out / f"{name}.sizes.json").write_text(json.dumps(sizes, indent=1))
        print("DONE", name, sum(s["triangles"] for s in sizes.values()), len(objects), flush=True)


if __name__ == "__main__":
    main()
