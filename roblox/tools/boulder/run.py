#!/usr/bin/env python3
"""python3 run.py LUAU MAPDIR [life:<Site> | look | menu | cost]   Runs the boulder crabs on the creature base offline (test.luau), with the installer's patches in place, over the real ground (MAPDIR: height.npz, sites.json)."""
import importlib.util, json, pathlib, subprocess, sys, tempfile
import numpy as np
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent; lab = here.parent / "animlab"; MAP = pathlib.Path(sys.argv[2])
spec = importlib.util.spec_from_file_location("patches", root / "boulder/patches.py"); P = importlib.util.module_from_spec(spec); spec.loader.exec_module(P)
source = (here.parent / "creatures/run.py").read_text(); MODULES = eval("{" + source.split("MODULES = {", 1)[1].split("\n}\n", 1)[0] + "}")
hunks = {path.split(".")[-1]: ps for path, ps in P.PATCHES}
def text(side, m):
    s = (root / f"src/{side}/{m}.lua").read_text()
    for a, b in hunks.get(m.split(".")[0], []):
        assert s.count(a) == 1, (m, a, s.count(a)); s = s.replace(a, b)
    return s
names = [(side, m) for side, ms in MODULES.items() for m in ms] + [("shared", m) for m in P.SHARED] + [("server", "BoulderReach"), ("server", "BoulderHits"), ("server", "BoulderMind"), ("client", "BoulderTracks.client")]
s = "CLOCK=os.clock\nGROUND=true\nWHERE={}\n" + "".join(f'MODS["{m.split(".")[0]}"]=function(script)\n{text(side, m)}\nend\n' for side, m in names)
H = np.load(MAP / "height.npz")["H"]; H = np.where(H < -500, -45, H); sites = json.load(open(MAP / "sites.json")); NAMES = dict(meadow="Brewham", shore="Vessina", moor="Coppmansthorpe", forest="OldWarWood", basalt="AshenFell", young="Hearthholm")
for n, v in sites.items():                                                                                    # the ground along each road
    w = np.array(v["way"]); a, b = (np.floor((w[:, [0, 2]].min(0) - 120 - [-19504, -14904]) / 8).astype(int), np.ceil((w[:, [0, 2]].max(0) + 120 - [-19504, -14904]) / 8).astype(int))
    q = H[a[1]:b[1], a[0]:b[0]]; s += f'WHERE.{NAMES[n]} = {{ x = {-19504 + 8 * a[0]}, z = {-14904 + 8 * a[1]}, nx = {q.shape[1]}, rows = {{ ' + ", ".join('"' + ",".join(str(int(round(x * 10))) for x in r) + '"' for r in q) + " } }\n"
test = (here.parent / "creatures/test.luau").read_text().replace("local parts = require({ __mod = RIGS[id] }).Parts", 'local parts = if RIGS[id] then require({ __mod = RIGS[id] }).Parts else require({ __mod = "BoulderRig" })[string.sub(id, 8)].Body')
cut, first = test.index("PARTS[ARGS[1]]()"), test.index('require({ __mod = "CombatServer" })')
s += (lab / "engine.luau").read_text() + test[:first] + (here / "before.luau").read_text() + test[first:cut] + "\n" + (here / "test.luau").read_text() + test[cut:].replace("ARGS[1]", "string.split(ARGS[1], ':')[1]")
PARTS_ = sys.argv[3:] or ["life:Hearthholm", "life:Vessina", "menu", "cost"]
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "boulder.luau"; f.write_text(s); runs = [subprocess.Popen([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), part]) for part in PARTS_]
    sys.exit(max(r.wait() for r in runs))
