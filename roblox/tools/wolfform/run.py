#!/usr/bin/env python3
"""python3 run.py LUAU SCRIPTS BASE [fight | crowd | look]   Runs the wolf form offline on the scripts of the place itself (SCRIPTS: rbxl_scripts.py of the place file), patched as the installer patches them.
BASE: a checkout of the creature base (PR 73), for its test engine (tools/animlab, tools/creatures)."""
import importlib.util, pathlib, re, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parents[1]; luau, place, base = sys.argv[1], pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3]) / "roblox"; lab = base / "tools/animlab"
spec = importlib.util.spec_from_file_location("patches", root / "wolfform/patches.py"); P = importlib.util.module_from_spec(spec); spec.loader.exec_module(P)
source = (base / "tools/creatures/run.py").read_text(); MODULES = eval("{" + source.split("MODULES = {", 1)[1].split("\n}\n", 1)[0] + "}")
hunks, mine = {path: ps for path, ps in P.PATCHES}, {p.split(".")[-1]: root / f for p, _, f in P.NEW}
WHERE = dict(shared="ReplicatedStorage.", server="ServerScriptService.", client="StarterPlayer.StarterPlayerScripts.")
STUB = {"QualityService", "CreatureDust", "CreatureVisuals", "ElysiumTheme"}                # test.luau and the line below stand in for these
def text(path):
    s = (place / (path + ".lua")).read_text(encoding="utf-8-sig").replace("\r\n", "\n")
    for a, b in hunks.get(path, []):
        if b in s: continue
        assert s.count(a) == 1, (path, a, s.count(a)); s = s.replace(a, b)
    return s
EMPTY = "return setmetatable({ Kinds = {}, Order = {} }, { __index = function() return function() return {} end end })"
got = {n: EMPTY for n in ("BoulderData", "BoulderPoses", "BoulderMind", "BoulderDust")}                # the hill-sized crab needs a whole landscape: left out here
def add(path):
    name = path.split(".")[-1]
    if name in got or name in STUB: return
    got[name] = text(path)
    for n in re.findall(r'WaitForChild\("(\w+)"\)', got[name]):
        if n in mine: got.setdefault(n, mine[n].read_text())
        elif n.startswith(("Creature", "Kobold", "Boulder", "Cradle", "Elder", "Clinger", "Keeper", "Stooper")):
            for w in WHERE.values():
                if (place / (w + n + ".lua")).exists(): add(w + n)
for side, names in MODULES.items():
    for m in names:
        if m == "CombatServer.server": got["CombatServer"] = (base / "src/server/CombatServer.server.lua").read_text()   # with the combat modules the engine brings
        else: add(WHERE[side] + m.split(".")[0])
for n, f in mine.items(): got.setdefault(n, f.read_text())
s = "CLOCK=os.clock\nGROUND=true\nNumberRange = { new = function(a, b) return { Min = a, Max = b or a } end }\n" + "".join(f'MODS["{n}"]=function(script)\n{t}\nend\n' for n, t in got.items())
test = (base / "tools/creatures/test.luau").read_text(); a = "local parts = require({ __mod = RIGS[id] }).Parts"; assert test.count(a) == 1
test = test.replace(a, 'local parts = if RIGS[id] then require({ __mod = RIGS[id] }).Parts else require({ __mod = "WolfRig" }).Bones[string.sub(id, 5)]'); cut = test.index("PARTS[ARGS[1]]()")
engine = (lab / "engine.luau").read_text()
s += engine + test[:cut] + "\n" + (here / "test.luau").read_text() + test[cut:]
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "wolves.luau"; f.write_text(s)
    runs = [subprocess.Popen([sys.executable, str(lab / "run.py"), luau, str(base), str(f), "wolf_" + part]) for part in sys.argv[4:] or ["fight", "crowd"]]
    sys.exit(max(r.wait() for r in runs))
