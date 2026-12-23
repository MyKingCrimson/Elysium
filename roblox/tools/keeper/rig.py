#!/usr/bin/env python3
"""python3 rig.py RIG.json "where it comes from" > ../../src/shared/KeeperRig.lua : the Keeper's pieces as a data module."""
import json, sys
rig = json.load(open(sys.argv[1])); rig = rig.get("parts", rig)
v = lambda a: "Vector3.new(" + ", ".join(f"{x:g}" for x in a) + ")"
print(f"""--!strict
-- Purpose: the pieces of the FieldKeeper: what each hangs on, its pivot and its middle, in studs from the sleeper's HumanoidRootPart, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from {sys.argv[2]}; do not edit.
-- Public: KeeperRig.Parts (what KeeperMotion.new takes).
return {{
	Parts = {{""")
for n in sorted(rig):
    p = rig[n]
    print(f'\t\t{n} = {{ ' + (f'parent = "{p["parent"]}", ' if p.get("parent") else "") + f'pivot = {v(p["pivot"])}, centre = {v(p["centre"])}' + (f', along = {v(p["along"])}' if p.get("along") else "") + (f', hinge = {v(p["hinge"])}' if p.get("hinge") else "") + " },")
print("\t} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3? } },\n}")
