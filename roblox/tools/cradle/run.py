#!/usr/bin/env python3
"""python3 run.py LUAU RIG.json Clinger.json SCENE [from to [step]] > scene.json   |   ... SCENE check   (scenes: feed, near, fight, end, cost)
RIG.json: Cradle.json after CREATURE=cradle tools/keeper/hinges.py and walks.py. from, to: the frames (60 a second) that are written, one in `step`."""
import pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
sys.path.insert(0, str(here.parent / "keeper"))
from parts import keep as kept, load, lua
rig, clinger = load(sys.argv[2]), load(sys.argv[3])
feeler = load(pathlib.Path(sys.argv[3]).parent / "CradleFeeler.json")
keep = lambda r: {n: kept(p) for n, p in r["parts"].items()}
s = f"RIG={lua(keep(rig))}\nCLINGER={lua(keep(clinger))}\nFEELER={lua(keep(feeler))}\nFEELERS={lua(rig['feelers'])}\nWALKS={lua(rig['walks'])}\nPOCKETS={lua(rig['pockets'])}\n"
s += "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/shared/{m}.lua").read_text()}\nend\n' for m in ("MotionMath", "BoneRig", "LegGait", "StrikeFlow", "EyeCluster", "StooperFalls", "StooperArms", "StooperMotion", "ClingerMotion", "CradleMotion"))
s += (here / "cradle.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "cradle.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(here.parent / "animlab/run.py"), sys.argv[1], str(root), str(f), *sys.argv[4:]]))
