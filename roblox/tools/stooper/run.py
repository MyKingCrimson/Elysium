#!/usr/bin/env python3
"""python3 run.py LUAU RIG.json SCENE [seconds] > scene.json   [check]   (scenes: feed, notice, fight, letgo, walk, cost)
RIG.json: Stooper.json after CREATURE=stooper tools/keeper/hinges.py. Film it with tools/keeper/film.cjs."""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
rig = json.load(open(sys.argv[2]))
def lua(v): return "{" + ",".join((f"{k}=" if isinstance(v, dict) else "") + (lua(x) if isinstance(x, (list, dict)) else json.dumps(x)) for k, x in (v.items() if isinstance(v, dict) else enumerate(v))) + "}"
keep = lambda p: {k: p[k] for k in ("parent", "pivot", "centre", "hinge") if p.get(k)}
s = f"RIG={lua({n: keep(p) for n, p in rig['parts'].items()})}\nSEATS={lua(rig['seats'])}\n"
s += "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/shared/{m}.lua").read_text()}\nend\n' for m in ("MotionMath", "BoneRig", "LegGait", "StrikeFlow", "StooperFalls", "StooperArms", "StooperMotion"))
s += (here / "stooper.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "stooper.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(here.parent / "animlab/run.py"), sys.argv[1], str(root), str(f), *sys.argv[3:]]))
