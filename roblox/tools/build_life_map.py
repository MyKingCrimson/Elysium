"""Turns the map's <town>-life.json files into roblox/lore/shared/LifeMaps.lua (spots and lanes of daily life).

python3 roblox/tools/build_life_map.py hearthholm=<path>/hearthholm-life.json [town=path ...]
Towns that are not named keep what LifeMaps.lua already holds (it stores the JSON it was made from as its source of truth
in lore/life-maps/<town>.json). JSON: { "spots": [{ id, x, y, z, facing?, seat? }], "lanes": [[[x, y, z] or {x, y, z}, ...], ...] }.
Animals that graze come from lore/life-maps/animals/life-movers.json (the map's file); smoke and fire from the town's own file.
Facing: degrees, 0 looks to -Z, counted like CFrame.Angles(0, yaw, 0).
"""
import json
import math
import pathlib
import shutil
import sys

LORE = pathlib.Path(__file__).resolve().parents[1] / "lore"
KEEP = LORE / "life-maps"
KEEP.mkdir(exist_ok=True)
for arg in sys.argv[1:]:
    town, path = arg.split("=", 1)
    shutil.copyfile(path, KEEP / f"{town}.json")


ANIMALS = json.loads((KEEP / "animals" / "life-movers.json").read_text())["movers"]


TOWNS = ("hearthholm", "brewham", "vessina", "vessina_city", "sirens_end", "fishing_bay", "auramvale", "timber_river", "sedgecombe", "astorre", "axholm", "lumengard", "lumengard_hall")

HEARTH_HOURS = (5, 9, 16, 22)  # a chimney the map gives no hours for: morning and evening fires


def town_of(mover):  # an animal is named after its town; everything else stands along the road
    return next((t for t in TOWNS if mover["id"].startswith(t + "_")), "gilded_path")


def num(v):
    return f"{round(float(v), 1):g}"


out = ["""--!strict
-- Purpose: the spots and lanes of each town that has a daily life. Made by tools/build_life_map.py from the map's own
--   <town>-life.json: never edit by hand.
-- Dependencies: none (pure data). Public API: returns { [town] = { spots, lanes, graze, smoke, fire, work } }:
--   graze = animals that wander between a few places, smoke = chimneys, fire = the hearth's flickering light,
--   work = the ways of things people move (LifeWork): roll = the middle of the trunk from the skids into the water, feed = where the next one comes from, raft = its middle.
return {"""]
for path in sorted(KEEP.glob("*.json")):
    data = json.loads(path.read_text())
    more = KEEP / "extra" / path.name  # spots of our own beside the map's lanes; they stay when the map sends a new file
    if more.exists():
        own = json.loads(more.read_text())
        for s in data["spots"]:  # turn = a better way to face at one of the map's spots, move = a step aside from it (x, z)
            s["x"], s["z"] = own.get("move", {}).get(s["id"], (s["x"], s["z"]))
            s["y"] = own.get("up", {}).get(s["id"], s["y"])  # on a crate of our own
            s["facing"] = own.get("turn", {}).get(s["id"], s.get("facing"))
            s["seat"] = own.get("seat", {}).get(s["id"], s.get("seat"))  # 0 = nothing to sit on there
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
    out.append("\t\t},\n\t\tgraze = {")
    for m in ANIMALS:
        if m["does"] == "graze" and town_of(m) == path.stem:
            places = ", ".join("{ " + ", ".join(num(q[k]) for k in ("x", "y", "z", "facing")) + " }" for q in m["places"])
            out.append(f'\t\t\t{m["id"]} = {{ speed = {num(m["speed"])}, wait = {{ {num(m["wait"][0])}, {num(m["wait"][1])} }}, '
                       f'hours = {{ {num(m["hours"][0])}, {num(m["hours"][1])} }}, places = {{ {places} }} }},')
    out.append("\t\t},\n\t\tsmoke = {")
    for c in data.get("smoke", []):
        out.append(f'\t\t\t{{ x = {num(c["x"])}, y = {num(c["y"])}, z = {num(c["z"])}, size = {num(c.get("size", 1))}, '
                   f'freed = {str(c.get("when") == "keep_freed").lower()}, hours = {{ {", ".join(num(h) for h in c.get("hours", HEARTH_HOURS))} }} }},')
    out.append("\t\t},")
    if data.get("fire", {}).get("light"):  # a campfire that is part of the map brings its own
        c = data["fire"]
        out.append(f'\t\tfire = {{ x = {num(c["x"])}, y = {num(c["y"])}, z = {num(c["z"])}, color = "{c["light"]}", range = {num(c["range"])}, '
                   f'brightness = {{ {num(c["brightness"][0])}, {num(c["brightness"][1])} }}, flicker = {{ {c["flickerSeconds"][0]}, {c["flickerSeconds"][1]} }} }},')
    if data.get("roll"):
        roll = data["roll"]
        first, along = roll["middle_points"][0], math.radians(roll["along"])
        feed = roll.get("feed") or [first[0] - 22 * math.sin(along), first[1], first[2] - 22 * math.cos(along)]
        line = lambda pts: "{ " + ", ".join("{ " + ", ".join(num(c) for c in p) + " }" for p in pts) + " }"
        out.append(f'\t\twork = {{\n\t\t\troll = {line(roll["middle_points"])},\n\t\t\tfeed = {{ {", ".join(num(c) for c in feed)} }},\n\t\t\traft = {line(data["raft"]["path"])},\n\t\t}},')
    out.append("\t},")
out.append("}\n")
(LORE / "shared" / "LifeMaps.lua").write_text("\n".join(out))
print("towns:", [p.stem for p in sorted(KEEP.glob("*.json"))])
