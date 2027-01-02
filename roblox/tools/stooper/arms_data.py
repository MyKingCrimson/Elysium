#!/usr/bin/env python3
"""python3 arms_data.py Stooper.json OUT.lua : src/shared/StooperArms.lua, how each gripping arm turns into its weapon (the model's `fight` block)."""
import json, sys
rig = json.load(open(sys.argv[1])); fight = rig["fight"]
n = lambda v: f"{round(v, 3) + 0:g}"
out = ["--!strict", "-- Purpose: how a gripping arm of the Stooper becomes a weapon: where each of its bones has gone at even shares of the change, 0 (grips) to 1 (sickle or lash).",
       "-- Dependencies: none. Made by tools/stooper/arms_data.py from the model's Stooper.json; do not edit.", "-- Public: Arms[side][bone] -> slide, x y z x y z ... in studs, or axis and degrees.", "",
       "export type Change = { slide: { number }?, axis: { number }?, degrees: { number }? }", "local Arms: { [string]: { [string]: Change } } = {"]
assert fight["at"] == [i / (len(fight["at"]) - 1) for i in range(len(fight["at"]))]
for side in ("Left", "Right"):
    out.append(f"\t{side} = {{ -- {fight['kinds'][side].lower()}")
    for bone, move in fight["arms"][side].items():
        if bone not in rig["parts"]: continue
        if "slide" in move: body = "slide = { " + ", ".join(n(x) for v in move["slide"] for x in v) + " }"
        else: body = "axis = { " + ", ".join(n(x) for x in move["turn"]["axis"]) + " }, degrees = { " + ", ".join(n(x) for x in move["turn"]["degrees"]) + " }"
        out.append(f"\t\t{bone} = {{ {body} }},")
    out.append("\t},")
open(sys.argv[2], "w").write("\n".join(out + ["}", "", f"return table.freeze({{ Steps = {len(fight['at']) - 1}, Arms = Arms }})", ""]))
