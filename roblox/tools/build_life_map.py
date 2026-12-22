"""Turns the map's <town>-life.json files into roblox/lore/shared/LifeMaps.lua (spots and lanes of daily life).

python3 roblox/tools/build_life_map.py hearthholm=<path>/hearthholm-life.json [town=path ...]
Towns that are not named keep what LifeMaps.lua already holds (it stores the JSON it was made from as its source of truth
in lore/life-maps/<town>.json). JSON: { "spots": [{ id, x, y, z, facing?, seat? }], "lanes": [[[x, y, z] or {x, y, z}, ...], ...] }.
Facing: degrees, 0 looks to -Z, counted like CFrame.Angles(0, yaw, 0).
"""
import json
import pathlib
import shutil
import sys

LORE = pathlib.Path(__file__).resolve().parents[1] / "lore"
KEEP = LORE / "life-maps"
KEEP.mkdir(exist_ok=True)
for arg in sys.argv[1:]:
    town, path = arg.split("=", 1)
    shutil.copyfile(path, KEEP / f"{town}.json")


def num(v):
    return f"{round(float(v), 1):g}"


out = ["""--!strict
-- Purpose: the spots and lanes of each town that has a daily life. Made by tools/build_life_map.py from the map's own
--   <town>-life.json: never edit by hand.
-- Dependencies: none (pure data). Public API: returns { [town] = { spots, lanes } }.
return {"""]
for path in sorted(KEEP.glob("*.json")):
    data = json.loads(path.read_text())
    more = KEEP / "extra" / path.name  # spots of our own beside the map's lanes; they stay when the map sends a new file
    if more.exists():
        own = json.loads(more.read_text())
        for s in data["spots"]:  # turn = a better way to face at one of the map's spots
            s["facing"] = own.get("turn", {}).get(s["id"], s.get("facing"))
        data["spots"] += own["spots"]
        data["lanes"] += own.get("lanes", [])
    out.append(f"\t{path.stem} = {{\n\t\tspots = {{")
    for s in data["spots"]:
        sid = s["id"].split(".")[-1]
        extra = f', yaw = {num(s["facing"])}' if s.get("facing") is not None else ""
        extra += f', seat = {num(s["seat"])}' if s.get("seat") else ""
        out.append(f'\t\t\t{{ id = "{sid}", x = {num(s["x"])}, y = {num(s["y"])}, z = {num(s["z"])}{extra} }},')
    out.append("\t\t},\n\t\tlanes = {")
    for lane in data["lanes"]:
        pts = lane["points"] if isinstance(lane, dict) else lane
        pts = [(p["x"], p["y"], p["z"]) if isinstance(p, dict) else p for p in pts]
        out.append("\t\t\t{ " + ", ".join("{ " + ", ".join(num(c) for c in p) + " }" for p in pts) + " },")
    out.append("\t\t},\n\t},")
out.append("}\n")
(LORE / "shared" / "LifeMaps.lua").write_text("\n".join(out))
print("towns:", [p.stem for p in sorted(KEEP.glob("*.json"))])
