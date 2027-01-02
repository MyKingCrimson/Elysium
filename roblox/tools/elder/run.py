#!/usr/bin/env python3
"""python3 run.py LUAU ElderRest.json ElderWalkerRIG.json SCENE [from to [step]] > scene.json   |   ... SCENE check   (scenes: see elder.luau)
ElderWalkerRIG.json: ElderWalker.json after CREATURE=elder_walker tools/keeper/hinges.py. from, to: the frames (60 a second) that are written, one in `step`."""
import pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
sys.path.insert(0, str(here.parent / "keeper"))
from parts import keep as kept, load, lua
def keep(f):
    model = load(f)
    for n, flap in model.get("flaps", {}).items(): model["parts"][n]["hinge"] = flap["hinge"]
    return {n: kept(p) for n, p in model["parts"].items()}
s = f"REST={lua(keep(sys.argv[2]))}\nWALKER={lua(keep(sys.argv[3]))}\n"
s += "".join(f'MODS["{m}"]=function(script)\n{f.read_text()}\nend\n' for m in ("MotionMath", "BoneRig", "LegGait", "StrikeFlow", "EyeCluster", "ElderShelling", "ElderRestMotion", "ElderMotion") if (f := root / f"src/shared/{m}.lua").exists())
s += (here / "elder.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "elder.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(here.parent / "animlab/run.py"), sys.argv[1], str(root), str(f), *sys.argv[4:]]))
