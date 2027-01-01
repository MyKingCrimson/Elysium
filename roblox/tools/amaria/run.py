#!/usr/bin/env python3
"""python3 run.py LUAU [fight | parry | strands | rest | shadow | crowd | look]   Runs Amaria's corrupted people on the creature base offline (test.luau), with the installer's patches in place."""
import importlib.util, os, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent; lab = here.parent / "animlab"
spec = importlib.util.spec_from_file_location("patches", root / "amaria/patches.py"); P = importlib.util.module_from_spec(spec); spec.loader.exec_module(P)
source = (here.parent / "creatures/run.py").read_text(); MODULES = eval("{" + source.split("MODULES = {", 1)[1].split("\n}\n", 1)[0] + "}")
hunks = {path.split(".")[-1]: ps for path, ps in P.PATCHES}
def text(side, m):
    s = (root / f"src/{side}/{m}.lua").read_text()
    if os.environ.get("PLACE"): # the scripts of a saved place instead (tools/rbxl_scripts.py), where it has them
        for path in pathlib.Path(os.environ["PLACE"]).glob(f"*.{m.split('.')[0]}.lua"):
            if path.name.count(".") == 2 or path.name.startswith("StarterPlayer.StarterPlayerScripts."): s = path.read_text().replace("\r\n", "\n")
    for a, b in hunks.get(m.split(".")[0], []):
        if b in s: continue
        assert s.count(a) == 1, (m, a); s = s.replace(a, b)
    return s
names = [(side, m) for side, ms in MODULES.items() for m in ms] + [("shared", m) for m in P.SHARED] + [("server", "AmariaReach")]
s = "CLOCK=os.clock\nGROUND=true\n" + "".join(f'MODS["{m.split(".")[0]}"]=function(script)\n{text(side, m)}\nend\n' for side, m in names)
if os.environ.get("PLACE"): # what the place's own scripts need besides: its other creatures
    for f in sorted(pathlib.Path(os.environ["PLACE"]).glob("*.*.lua")):
        m = f.name.split(".")[1]
        if f.name.count(".") == 2 and m.startswith(("Boulder", "Kobold")): s += f'MODS["{m}"]=function(script)\n{f.read_text()}\nend\n'
test = (here.parent / "creatures/test.luau").read_text()
# the bodies: each person is a template of its own, with the named parts of its kind and stage as install_amaria_bodies files them
old = "	local root, b = rig:FindFirstChild(\"HumanoidRootPart\"), new(\"Model\", id)\n"
assert test.count(old) == 1
test = test.replace(old, """	if string.sub(id, 1, 6) == "Amaria" then return AMARIA_BODY(rig, id) end\n""" + old)
s = s.replace('-- An attack out of a run:', 'GAP = function(char, p0, p1) local t = fighters[char] return gapTo(t, t.root.Position, p0, p1) end\n-- An attack out of a run:', 1)
test = test.replace('require({ __mod = "CombatServer" })\n', 'CACHE.BoulderDust = setmetatable({}, { __index = function() return function() end end })\n' + 'CACHE.AmariaMist = { start = function(at) table.insert(RINGS, { mist = at }) return {} end, stop = function() table.insert(RINGS, { over = true }) end }\nrequire({ __mod = "CombatServer" })\n', 1)
cut = test.index("PARTS[ARGS[1]]()")
engine = (lab / "engine.luau").read_text(); at = "	function s:Connect(f)"; assert engine.count(at) == 1
engine = engine.replace(at, "	function s:Once(f) local c c = s:Connect(function(...) c.Disconnect() f(...) end) return c end\n" + at)
s += engine + test[:cut] + "\n" + (here / "test.luau").read_text() + test[cut:]
PARTS = sys.argv[2:] or ["fight", "parry", "strands", "rest", "shadow", "crowd"]
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "amaria.luau"; f.write_text(s)
    runs = [subprocess.Popen([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), "amaria_" + part]) for part in PARTS]
    sys.exit(max(r.wait() for r in runs))
