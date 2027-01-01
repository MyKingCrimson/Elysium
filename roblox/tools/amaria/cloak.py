"""python3 cloak.py LUAU [OUT.json [FRAME]]   Her lines on the cloak of whoever carries a wish (AmariaCloak), on the game's own ClothSim while somebody walks, runs, dashes, rolls and fights:
how far a line ever stands off the drawn cloth, how long its pieces are, what is made and what is given back. OUT: one frame (the body, the sheet, the lines) for a picture. TONE=#RRGGBB before it: the cloak's colour."""
import json, os, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parents[1]; tests = root / "cloth/offline-tests"
code = (tests / "run.py").read_text(); worn = (tests / "worn.luau").read_text()
def swap(s, a, b): assert s.count(a) == 1, a; return s.replace(a, b)
worn = swap(worn, 'local Sim = require({ __mod = "ClothSim" })\n', (here / "cloak.luau").read_text() + 'local Sim = require({ __mod = "ClothSim" })\n')
worn = swap(worn, "for _ = 1, 40 do tick(1 / 60) end\n", "startCloak()\nfor _ = 1, 40 do tick(1 / 60) end\n")
last = worn.rindex("print("); worn = worn[:last] + "cloakReport()\n" + worn[last:]
i = worn.index("for n, f in ipairs(FRAMES) do"); j = worn.index("table.insert(w.frames, ", worn.index("continue", i)); k = worn.rindex("\n", 0, j)
worn = worn[:k] + "\n\t\tif w == worn[1] then cloakFrame(n, w, sheet(w)) end" + worn[k:]
code = swap(code, '(here / "worn.luau").read_text()', "WORN"); code = swap(code, 'for m in ("ClothData", "ClothSolver", "ClothSim"):', 'for m, p in (("AmariaLife", "src/shared/AmariaLife.lua"), ("AmariaCloak", "src/client/AmariaCloak.client.lua"), ("ObjectPool", "src/shared/ObjectPool.lua")): s += f\'MODS["{m}"]=function(script)\\n{(root / p).read_text()}\\nend\\n\'\nfor m in ("ClothData", "ClothSolver", "ClothSim"):')
code = swap(code, 'if not r.stdout.startswith("{"): sys.exit(r.stdout + r.stderr)', 'lines = [l for l in r.stdout.split("\\n") if l.startswith("CLOAK")]; print("\\n".join(l[6:] for l in lines if not l.startswith("CLOAK {")), file=sys.stderr); SHOT[0] = next((l[6:] for l in lines if l.startswith("CLOAK {")), None)\nif r.returncode or not lines: sys.exit(r.stdout[-900:] + r.stderr[-1500:])\nsys.exit(0)')
TONE = os.environ.get("TONE", "#8A7350"); r, g, b = (int(TONE[i:i + 2], 16) / 255 for i in (1, 3, 5)); RIM = "true" if .3 * r + .59 * g + .11 * b < .36 or r - max(g, b) > .22 else "false"
shot = [None]; extra = sys.argv[2:4]; sys.argv = ["run.py", sys.argv[1], str(root / "cloth"), "cloak", "Longsword", "Cape", "9"]
try: exec(compile(code, "run.py", "exec"), {"__name__": "__main__", "__file__": str(tests / "run.py"), "WORN": f"CLOAKTONE=\"{TONE}\" CLOAKRIM={RIM}\nCLOAKSHOT={extra[1] if len(extra) > 1 else 120}\n" + worn, "SHOT": shot})
except SystemExit as e:
    if e.code: raise
if extra and shot[0]: pathlib.Path(extra[0]).write_text(shot[0])
