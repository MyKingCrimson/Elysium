#!/usr/bin/env python3
"""Runs the swimming code of the game offline and prints what every frame looks like (JSON).
  python3 run.py LUAU MOVEMENT_ROBLOX_DIR SCENE.luau [args]
MOVEMENT_ROBLOX_DIR is a `roblox` folder that holds the movement rework (tools/animlab, Locomotion, Kinematics)."""
import pathlib, re, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent
luau, root, scene = sys.argv[1], pathlib.Path(sys.argv[2]).resolve(), pathlib.Path(sys.argv[3])
mods = ["DiveConfig", "DiveGround", "DiveRules", "DiveMove", "SwimPose"]
fix = lambda s: re.sub(r'require\("\./(\w+)"\)', r'require({ __mod = "\1" })', s).replace("--!strict", "")
s = "".join('\nMODS["%s"] = function(script)\n%s\nend\n' % (n, fix((here.parent / (n + ".lua")).read_text())) for n in mods)
sea = here / "sea"  # a copy of the sea thread's offline code (ignored by git)
if sea.exists():
    s += "".join('\nMODS["%s"] = function(script)\n%s\nend\n' % (p.stem, fix(p.read_text())) for p in sorted(sea.glob("*.luau")) if p.stem.startswith("Sea"))
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(s + "\n" + (here / "diver.luau").read_text() + "\n" + scene.read_text())
sys.exit(subprocess.call([sys.executable, str(root / "tools/animlab/run.py"), luau, str(root), f.name, *sys.argv[4:]]))
