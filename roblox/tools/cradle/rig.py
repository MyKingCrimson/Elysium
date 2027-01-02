#!/usr/bin/env python3
"""python3 rig.py WALKED.json CradleFeeler.json > ../../src/shared/CradleRig.lua : her pieces, her feelers and the balls that come out, as a data module.
WALKED.json is what walks.py makes from the model's Cradle.json."""
import json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "keeper"))
from parts import keep, load
model, feeler = load(sys.argv[1]), json.load(open(sys.argv[2]))
v = lambda a: "Vector3.new(" + ", ".join(f"{x:g}" for x in a) + ")"
write = lambda x: v(x) if isinstance(x, list) else f'"{x}"' if isinstance(x, str) else f"{x:g}"
row = lambda d: "{ " + ", ".join(f"{k} = {write(x)}" for k, x in d.items()) + " }"
print("""--!strict
-- Purpose: the pieces of the Cradle in studs from the middle of her curl, how her feelers lie, and which balls of her brood come out.
-- Dependencies: none. Made by tools/cradle/rig.py from the model's Cradle.json and CradleFeeler.json; do not edit.
-- Public: CradleRig.Parts, Feelers, Pockets (what CradleMotion.new takes), Strand (the bones of one feeler, in studs from its sleeper's spot on the ground).
return {
	Parts = {""")
for n in sorted(model["parts"]): print(f"\t\t{n} = {row(keep(model['parts'][n]))},")
print("\t} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3? } },\n\tFeelers = {")
for f in model["feelers"]: print(f"\t\t{{ root = {v(f['root'])}, turn = {f['turn']:g}, bow = {f['bow']:g}, path = {{ " + ", ".join(v(p) for p in f["path"]) + " } },")
print("\t},\n\tPockets = {")
for p in model["pockets"]: print(f"\t\t{row(p)},")
print("\t},\n\tStrand = {")
for n, p in feeler["parts"].items(): print(f"\t\t{n} = {v(p['pivot'])},")
print("\t} :: { [string]: Vector3 },\n}")
