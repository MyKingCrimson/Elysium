#!/usr/bin/env python3
"""python3 limb_test.py LUAU   the rules of limb wounds (LimbData, LimbService) on their own"""
import pathlib, subprocess, sys, tempfile
lab = pathlib.Path(__file__).resolve().parent; root = lab.parent.parent
s = "CLOCK=os.clock\n" + "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/{d}/{m}.lua").read_text()}\nend\n' for m, d in {"LimbData": "shared", "LimbService": "server"}.items())
s += (lab / "engine.luau").read_text() + "\nCACHE.LimbService = nil\n" + (lab / "limb_test.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "limb.luau"; f.write_text(s)
    r = subprocess.run([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f)], capture_output=True, text=True)
print((r.stdout + r.stderr)[-1500:]); sys.exit("all ok" not in r.stdout)
