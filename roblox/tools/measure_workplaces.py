"""Writes models/items/workplaces.sizes.json (every mesh's triangles, size and middle in the game's axes) and workplaces.runs.json (the cracks light runs along).

Purpose: the installer seats and checks imported meshes by these numbers. Blender (x right, y back, z up) becomes the game's (-x, z, y).
Dependencies: the <Name>.sizes.json files of models/items/build_ores.py.
Usage: python roblox/tools/measure_workplaces.py <folder with sizes.json files> [more folders]
"""
import json
import sys
from pathlib import Path

TARGET = Path(__file__).resolve().parents[1] / "models/items/workplaces.sizes.json"
rows, runs = {}, {}
for folder in sys.argv[1:]:
    for path in Path(folder).glob("*.sizes.json"):
        for name, m in json.loads(path.read_text()).items():
            (sx, sy, sz), (x, y, z) = m["size"], m["middle"]
            rows[name] = {"size": [round(sx, 3), round(sz, 3), round(sy, 3)], "centre": [round(-x, 3) + 0.0, round(z, 3), round(y, 3)], "triangles": m["triangles"]}
for folder in sys.argv[1:]:
    for path in Path(folder).glob("*.runs.json"):
        for name, blows in json.loads(path.read_text()).items():  # thousandths of half the stone's size, from its middle
            runs[name] = [[[[-x, z, y] for x, y, z in line] for line in blow] for blow in blows]
TARGET.with_name("workplaces.runs.json").write_text(json.dumps(dict(sorted(runs.items())), separators=(",", ":")) + "\n")
TARGET.write_text(json.dumps(dict(sorted(rows.items())), indent=1) + "\n")
print(len(rows), "meshes,", sum(r["triangles"] for r in rows.values()), "triangles")
