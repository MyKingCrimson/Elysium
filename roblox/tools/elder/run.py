#!/usr/bin/env python3
"""python3 run.py LUAU ElderRest.json ElderWalkerRIG.json SCENE [from to [step]] > scene.json   |   ... SCENE check   (scenes: see elder.luau)
ElderWalkerRIG.json: ElderWalker.json after CREATURE=elder_walker tools/keeper/hinges.py. from, to: the frames (60 a second) that are written, one in `step`."""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
def lua(v): return "{" + ",".join((f"{k}=" if isinstance(v, dict) else "") + (lua(x) if isinstance(x, (list, dict)) else json.dumps(x)) for k, x in (v.items() if isinstance(v, dict) else enumerate(v))) + "}"
def keep(f):
    model = json.load(open(f))
    for n, flap in model.get("flaps", {}).items(): model["parts"][n]["hinge"] = flap["hinge"]
    return {n: {k: p[k] for k in ("parent", "pivot", "centre", "hinge") if p.get(k)} for n, p in model["parts"].items()}
s = f"REST={lua(keep(sys.argv[2]))}\nWALKER={lua(keep(sys.argv[3]))}\n"
s += "".join(f'MODS["{m}"]=function(script)\n{f.read_text()}\nend\n' for m in ("MotionMath", "BoneRig", "LegGait", "StrikeFlow", "ElderShelling", "ElderRestMotion", "ElderMotion") if (f := root / f"src/shared/{m}.lua").exists())
s += (here / "elder.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "elder.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(here.parent / "animlab/run.py"), sys.argv[1], str(root), str(f), *sys.argv[4:]]))
