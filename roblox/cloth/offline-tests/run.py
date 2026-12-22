#!/usr/bin/env python3
"""python3 run.py LUAU CLOTH_DIR SCENE WEAPON KINDS [WIND] > out.json : the game's ClothSim on a body playing an animlab scene (dashes, traverse, gait ...).
CLOTH_DIR holds ClothSim, ClothSolver and ClothData (an older copy gives the "before"). Prints a table to stderr: per part of the scene
the worst tear (length of a mesh edge over its length at rest), depth inside a limb, speed of the sheet, and the mean and most of it that is inside a limb below the first row."""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parents[1]; lab = root / "tools/animlab"
luau, cloth, scene, weapon, kinds = sys.argv[1:6]; wind = f',"{sys.argv[6]}"' if len(sys.argv) > 6 else ''
body = json.loads(subprocess.run([sys.executable, str(lab / "run.py"), luau, str(root), "scenes.luau", scene, weapon], capture_output=True, text=True, check=True).stdout)
s = (lab / "shim.luau").read_text() + f'\nARGS={{"{kinds}"{wind}}}\n'
for m in ("ClothData", "ClothSolver", "ClothSim"):
    s += f'MODS["{m}"]=function(script) local vector = VECTOR\n{(pathlib.Path(cloth) / f"{m}.lua").read_text()}\nend\n'
s += f"WINDY={next((a for a, n in body['marks'] if n.endswith('wind')), 0)}\n"
s += "FRAMES={" + ",".join("{" + ",".join(map(str, f[:105])) + "}" for f in body["frames"]) + "}\n" + (here / "worn.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "worn.luau"; f.write_text(s)
    r = subprocess.run([luau, "-O2", "--codegen", str(f)], capture_output=True, text=True)
if not r.stdout.startswith("{"): sys.exit(r.stdout + r.stderr)
body |= json.loads(r.stdout); json.dump(body, sys.stdout)
marks = body["marks"] + [[len(body["frames"]), ""]]
for k, c in body["cloth"].items():
    print(f"{k}: worst tear x, depth in a limb, studs/s, % poked through (mean, most)", file=sys.stderr)
    for (a, name), (b, _) in zip(marks, marks[1:]):
        q = c["stats"][a:b]
        if q: print(f"  {name or '-':16s} {max(x[0] for x in q):6.2f} {max(x[1] for x in q):6.2f} {max(x[2] for x in q):7.1f} {sum(x[3] for x in q) / len(q):6.2f} {max(x[3] for x in q):5.1f}", file=sys.stderr)
print(f"{body['us']:.0f} us a frame here (tables for vectors: compare, do not quote)", file=sys.stderr)
