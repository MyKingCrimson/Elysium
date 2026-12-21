#!/usr/bin/env python3
"""Writes combat/StancePoses.lua:  python3 stances.py LUAU
Run it after changing a Guard, Idle, Block or Parry in a moveset, then bank.py (the clips start and end on the guard)."""
import json, os, pathlib, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
here = pathlib.Path(__file__).resolve().parent
root = here.parents[1]
ids = sorted(p.stem for p in (root / "combat/clipbank").glob("*.lua"))
def one(i): return subprocess.run([sys.executable, here / "run.py", sys.argv[1], root, "stances.luau", i], capture_output=True, text=True).stdout
with ThreadPoolExecutor(os.cpu_count()) as ex: lines = "".join(ex.map(one, ids)).splitlines()
out = {}
for l in lines:
    if l.startswith("{"):
        d = json.loads(l)
        out.setdefault(d["set"], []).append((d["key"].title() or d["pose"], d["arms"]))
    else: print(l)
s = "-- Elysium: Ringbearers: the arms of every stance, clear of the body. ModuleScript in ReplicatedStorage, named \"StancePoses\".\n-- Made by tools/animlab/stances.py: do not edit. Movesets lays these over the poses of the moveset files.\nreturn {\n"
for i, poses in out.items():
    s += f"\t{i} = {{\n"
    for name, arms in poses: s += f"\t\t{name} = {{ " + ", ".join(f"{k} = {{ {v[0]}, {v[1]}, {v[2]} }}" for k, v in arms.items()) + " },\n"
    s += "\t},\n"
(root / "combat/StancePoses.lua").write_text(s + "}\n")
print(len(out), "movesets")
