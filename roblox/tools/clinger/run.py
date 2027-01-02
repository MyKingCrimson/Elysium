#!/usr/bin/env python3
"""python3 run.py LUAU Clinger.json SCENE [check] > scene.json   (scenes: rest, skitter, notice, fight, hold, climb, feed, letgo, cost)
Clinger.json: the model's own list of joints. Film it with tools/keeper/film.cjs."""
import pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
sys.path.insert(0, str(here.parent / "keeper"))
from parts import keep, load, lua
rig = load(sys.argv[2])
s = f"RIG={lua({n: keep(p) for n, p in rig['parts'].items()})}\n"
s += "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/shared/{m}.lua").read_text()}\nend\n' for m in ("MotionMath", "BoneRig", "LegGait", "StrikeFlow", "EyeCluster", "StooperFalls", "StooperArms", "StooperMotion", "ClingerMotion"))
s += (here / "clinger.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "clinger.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(here.parent / "animlab/run.py"), sys.argv[1], str(root), str(f), *sys.argv[3:]]))
