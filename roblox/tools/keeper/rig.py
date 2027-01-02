#!/usr/bin/env python3
"""python3 rig.py RIG.json "where it comes from" [NAME] > ../../src/shared/NAMERig.lua : a creature's pieces as a data module (NAME: Keeper, Clinger, ...)."""
import sys
from parts import keep, load
model = load(sys.argv[1])
rig = model["parts"]
for flap, f in model.get("flaps", {}).items(): rig[flap]["hinge"] = f["hinge"]
name = sys.argv[3] if len(sys.argv) > 3 else "Keeper"
of = "the FieldKeeper: what each hangs on, its pivot and its middle, in studs from the sleeper's HumanoidRootPart, at rest" if name == "Keeper" else f"the {name}: what each hangs on, its pivot and its middle, in studs, at rest"
v = lambda a: "Vector3.new(" + ", ".join(f"{x:g}" for x in a) + ")"
print(f"""--!strict
-- Purpose: the pieces of {of}.
-- Dependencies: none. Made by tools/keeper/rig.py from {sys.argv[2]}; do not edit.
-- Public: {name}Rig.Parts (what {name}Motion.new takes).
return {{
	Parts = {{""")
write = lambda x: v(x) if isinstance(x, list) else f'"{x}"' if isinstance(x, str) else f"{x:g}"
for n in sorted(rig): print(f"\t\t{n} = {{ " + ", ".join(f"{k} = {write(x)}" for k, x in keep(rig[n]).items()) + " },")
print("\t} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3?, shut: Vector3?, axis: Vector3?, open: number?, at: Vector3? } },\n}")
