#!/usr/bin/env python3
"""python3 run.py LUAU [fight | look | sides | map | bite | marks | alive]   Runs the Drake on the creature base offline (test.luau): CombatServer, CreatureService, his mind and his client half, with the installer's patches in place."""
import importlib.util, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent; lab = here.parent / "animlab"
def load(path, name):
    spec = importlib.util.spec_from_file_location(name, path); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m); return m
P = load(root / "drake/patches.py", "patches")
source = (here.parent / "creatures/run.py").read_text(); MODULES = eval("{" + source.split("MODULES = {", 1)[1].split("\n}\n", 1)[0] + "}")
hunks = {path.split(".")[-1]: ps for path, ps in P.PATCHES}
def text(side, m):
    s = (root / f"src/{side}/{m}.lua").read_text()
    for a, b in hunks.get(m.split(".")[0], []):
        assert s.count(a) == 1, (m, a); s = s.replace(a, b)
    return s
names = [(side, m) for side, ms in MODULES.items() for m in ms] + [("shared", m) for m in P.SHARED] + [("server", "DrakeReach"), ("server", "DrakeMind")]
s = "CLOCK=os.clock\nGROUND=true\n" + "".join(f'MODS["{m.split(".")[0]}"]=function(script)\n{text(side, m)}\nend\n' for side, m in names)
test = (here.parent / "creatures/test.luau").read_text().replace('ElderRest = "ElderRestRig" }', 'ElderRest = "ElderRestRig", Drake = "DrakeRig" }')
cut = test.index("PARTS[ARGS[1]]()")
s += (lab / "engine.luau").read_text() + test[:cut] + "\n" + (here / "test.luau").read_text() + test[cut:]
PARTS = sys.argv[2:] or ["fight", "look", "sides", "bite", "marks", "alive", "going"]
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "drake.luau"; f.write_text(s)
    runs = [subprocess.Popen([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), "drake_" + part]) for part in PARTS]
    sys.exit(max(r.wait() for r in runs))
