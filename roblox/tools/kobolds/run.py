#!/usr/bin/env python3
"""python3 run.py LUAU [fight | look | crowd]   Runs the kobolds on the creature base offline (test.luau), with the installer's patches in place."""
import importlib.util, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent; lab = here.parent / "animlab"
spec = importlib.util.spec_from_file_location("patches", root / "kobolds/patches.py"); P = importlib.util.module_from_spec(spec); spec.loader.exec_module(P)
source = (here.parent / "creatures/run.py").read_text(); MODULES = eval("{" + source.split("MODULES = {", 1)[1].split("\n}\n", 1)[0] + "}")
hunks = {path.split(".")[-1]: ps for path, ps in P.PATCHES}
def text(side, m):
    s = (root / f"src/{side}/{m}.lua").read_text()
    for a, b in hunks.get(m.split(".")[0], []):
        assert s.count(a) == 1, (m, a); s = s.replace(a, b)
    return s
names = [(side, m) for side, ms in MODULES.items() for m in ms] + [("shared", m) for m in P.SHARED] + [("server", "KoboldReach")]
ENGINE = "for _, n in { \"ColorSequence\", \"NumberSequence\", \"NumberRange\", \"Vector2\" } do if getfenv()[n] == nil then getfenv()[n] = { new = function(...) return { ... } end } end end\n" # what an emitter is made of
s = "CLOCK=os.clock\nGROUND=true\n" + ENGINE + "".join(f'MODS["{m.split(".")[0]}"]=function(script)\n{text(side, m)}\nend\n' for side, m in names)
s += "MODS.StrikeData=function(script) return { Assets = { Dust = 0 } } end\n" # only its picture is asked for
test = (here.parent / "creatures/test.luau").read_text().replace("local parts = require({ __mod = RIGS[id] }).Parts", 'local parts = if RIGS[id] then require({ __mod = RIGS[id] }).Parts else require({ __mod = "KoboldRig" })[(string.gsub(string.gsub(string.sub(id, 7), "Small$", ""), "Tiny$", ""))]')
assert "string.sub(id, 7)" in test
cut = test.index("PARTS[ARGS[1]]()")
s += (lab / "engine.luau").read_text() + test[:cut] + "\n" + (here / "test.luau").read_text() + test[cut:]
PARTS = sys.argv[2:] or ["fight", "crowd"]
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "kobolds.luau"; f.write_text(s)
    runs = [subprocess.Popen([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), "kobold_" + part]) for part in PARTS]
    sys.exit(max(r.wait() for r in runs))
