#!/usr/bin/env python3
"""python3 reach.py LUAU > ../../src/server/CreatureReach.lua : where the striking parts of the big creatures are while they strike (reach.luau).
python3 reach.py LUAU look : where their bodies are as they fight. Run it again whenever a motion or a rig changes."""
import pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent; lab = here.parent / "animlab"
MODULES = ("MotionMath", "BoneRig", "LegGait", "StrikeFlow", "EyeCluster", "KeeperMotion", "KeeperCrawl", "KeeperRig", "StooperFalls", "StooperArms", "StooperMotion", "StooperRig", "ElderMotion", "ElderRig", "CradleMotion", "CradleRig")
s = "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/shared/{m}.lua").read_text()}\nend\n' for m in MODULES) + (here / "reach.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "reach.luau"; f.write_text(s)
    run = subprocess.run([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), *sys.argv[2:]], capture_output=True, text=True)
if run.returncode or "ROW|" not in run.stdout: sys.exit(run.stdout + run.stderr)
rows, moves, births = {}, {}, []
for line in run.stdout.splitlines():
    kind, *f = line.split("|")
    if kind == "ROW": rows.setdefault((f[0], f[1]), {}).setdefault(f[2], {}).setdefault(int(f[3]), []).append(f[5])
    if kind == "MOVE": moves[f[0], f[1]] = f[2:]
    if kind == "BORN": births.append(f)
print("""--!strict
-- Purpose: where the striking parts of the big creatures are, frame by frame, while they strike somebody straight ahead.
-- Dependencies: none. Made by tools/creatures/reach.py from the motion modules; do not edit.
-- Public: CreatureReach.Kinds[kind][attack] = { hit = { from, to }, free, frames, near = { [studs to whom it strikes; for the Cradle radians a feeler turns to its left] = { [frame - hit[1] + 1] = lines } } };
-- a line is a row of x, y, z: studs from the spot on the ground under its middle, forward -Z.
-- CreatureReach.Births: the seconds after which each of the Cradle's young lies on the ground, and where.
local Kinds: { [string]: { [string]: { hit: { number }, free: number, frames: number, near: { [number]: { { { number } } } } } } } = {""")
for kind in dict.fromkeys(k for k, _ in rows):
    print(f"\t{kind} = {{")
    for (k, id), near in rows.items():
        if k != kind: continue
        a, b, free, frames = moves[k, id]
        print(f"\t\t{id} = {{ hit = {{ {a}, {b} }}, free = {free}, frames = {frames}, near = {{")
        for studs, by in near.items():
            print(f"\t\t\t[{studs}] = {{")
            for frame in sorted(by): print("\t\t\t\t{ " + ", ".join("{ " + line.replace(" ", ", ").replace(",", ", ").replace(",  ", ", ").replace(".0,", ",") + " }" for line in by[frame]) + " },")
            print("\t\t\t},")
        print("\t\t} },")
    print("\t},")
print("}\nlocal Births: { { after: number, at: Vector3 } } = {")
for t, x, z in births: print(f"\t{{ after = {t}, at = Vector3.new({x}, 0, {z}) }},")
print("}\nreturn { Kinds = Kinds, Births = Births }")
