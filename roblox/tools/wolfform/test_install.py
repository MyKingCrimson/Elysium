"""python3 test_install.py LUAU SHIM SCRIPTS   Runs install_werewolves.lua on stand-ins holding the place's own scripts (SCRIPTS: rbxl_scripts.py of the place file): one place missing = nothing changes;
  without the meshes = people and faces only; with them = everything; once more = nothing new. SHIM: tools/animlab/shim.luau (PR 73)."""
import importlib.util, pathlib, re, subprocess, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parents[2]; place = pathlib.Path(sys.argv[3])
body = (ROOT / "tools/wolfform/test_body.py").read_text(); body = body[body.index("local M, meta"):body.index("local function run()")]
text = (ROOT / "install/install_werewolves.lua").read_text()
paths = sorted(set(re.findall(r'\{ (?:true|false), "([\w.]+)", \[=', text)) | {"ReplicatedStorage.RaceAssetIds", "ReplicatedStorage.CreatureClips", "ReplicatedStorage.KoboldData"})
def quote(t):
    n = 1
    while "]" + "=" * n + "]" in t: n += 1
    return "[" + "=" * n + "[\n" + t + "]" + "=" * n + "]"
TEST = r'''
function M.IsA(o, c) return o.ClassName == c or (c == "BaseScript" and o.ClassName ~= "ModuleScript") end
function M.Clone(o) local c = new(o.ClassName, o.Name) c.Source = o.Source return c end
setmetatable(game, { __index = function() return nil end })
local function at(path, make) local p = string.split(path, ".") local node = game.GetService(game, p[1]) for i = 2, #p do local k = node:FindFirstChild(p[i]) if not k and make then k = new(if i == #p then "ModuleScript" else "Folder", p[i], node) end node = k if not node then return nil end end return node end
local function fill() for path, src in PLACE do at(path, true).Source = src end end
at("StarterPlayer.StarterPlayerScripts", true)
local function run(id) return pcall(assert(loadstring((string.gsub(INSTALL, "local HAIR_ID = 0", "local HAIR_ID = " .. (id or 0)))))) end
local function report() return services.ServerStorage:FindFirstChild("WerewolvesInstallReport").Value end
fill()
local poses = at("ReplicatedStorage.CreaturePoses") local keep = poses.Source
poses.Source = "return nil"
local ok, why = run() assert(not ok and string.find(why, "CreaturePoses looks different"), why)
assert(at("ReplicatedStorage.RaceBodies").Source == PLACE["ReplicatedStorage.RaceBodies"], "nothing changed") assert(not at("ReplicatedStorage.FaceBake"))
poses.Source = keep
ok, why = run() assert(ok, why) assert(string.find(report(), "wolf form: WAITS") and string.find(report(), "2 scripts changed"), report())
assert(string.find(at("ReplicatedStorage.RaceBodies").Source, "ElysiumForm", 1, true) and at("ReplicatedStorage.FaceBake") and at("StarterPlayer.StarterPlayerScripts.FaceBakeClient").ClassName == "LocalScript" and not at("ReplicatedStorage.WolfPoses"))
import() ok, why = run(123) assert(ok, why) print(report())
assert(string.find(report(), "wolf form: in") and string.find(report(), "4 scripts changed") and at("ServerScriptService.WolfReach") and at("ReplicatedStorage.WolfTextHers"))
assert(string.find(at("ReplicatedStorage.RaceAssetIds").Source, '["Race2_Werewolf_Hair"] = 123,', 1, true))
local b = services.ServerStorage:FindFirstChild("WerewolvesInstallBackup") assert(#b:GetChildren() == 6) for _, c in b:GetChildren() do assert(c.Source == (string.gsub(PLACE[c.Name], "\r", "")) or c.Source == PLACE[c.Name], c.Name) end
ok, why = run(123) assert(ok and string.find(report(), "0 scripts changed"), report())
-- what it leaves behind is what the tests of the game ran on
for path, src in PATCHED do if path ~= "ReplicatedStorage.RaceAssetIds" then assert(at(path).Source == src, path) end end
print("install_werewolves: all pass")
'''
read = lambda p: p.read_text(encoding="utf-8-sig")
table = lambda d, ps: "{" + ",\n".join(f'["{p}"] = {quote(read(d / (p + ".lua")))}' for p in ps) + "}"
done = place.parent / "patched"
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "t.luau"; f.write_text(pathlib.Path(sys.argv[2]).read_text() + "\nlocal INSTALL = " + quote(text) + "\nlocal PLACE = " + table(place, paths) + "\nlocal PATCHED = " + table(done, [p.stem for p in done.glob("*.lua")]) + "\n" + body + TEST)
    sys.exit(subprocess.run([sys.argv[1], str(f)]).returncode)
