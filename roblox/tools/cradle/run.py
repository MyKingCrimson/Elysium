#!/usr/bin/env python3
"""python3 run.py LUAU RIG.json Clinger.json SCENE [from to [step]] > scene.json   |   ... SCENE check   (scenes: feed, near, fight, end, cost)
RIG.json: Cradle.json after CREATURE=cradle tools/keeper/hinges.py and walks.py. from, to: the frames (60 a second) that are written, one in `step`."""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
rig, clinger = json.load(open(sys.argv[2])), json.load(open(sys.argv[3]))
feeler = json.load(open(pathlib.Path(sys.argv[3]).parent / "CradleFeeler.json"))
def lua(v): return "{" + ",".join((f"{k}=" if isinstance(v, dict) else "") + (lua(x) if isinstance(x, (list, dict)) else json.dumps(x)) for k, x in (v.items() if isinstance(v, dict) else enumerate(v))) + "}"
keep = lambda r: {n: {k: p[k] for k in ("parent", "pivot", "centre", "hinge") if p.get(k)} for n, p in r["parts"].items()}
s = f"RIG={lua(keep(rig))}\nCLINGER={lua(keep(clinger))}\nFEELER={lua(keep(feeler))}\nFEELERS={lua(rig['feelers'])}\nWALKS={lua(rig['walks'])}\nPOCKETS={lua(rig['pockets'])}\n"
s += "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/shared/{m}.lua").read_text()}\nend\n' for m in ("MotionMath", "BoneRig", "LegGait", "StrikeFlow", "StooperFalls", "StooperArms", "StooperMotion", "ClingerMotion", "CradleMotion"))
s += (here / "cradle.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "cradle.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(here.parent / "animlab/run.py"), sys.argv[1], str(root), str(f), *sys.argv[4:]]))
