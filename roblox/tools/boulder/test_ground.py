"""python3 test_ground.py LUAU MAPDIR   Runs install_boulder_ground.lua on stand-in instances (the wedges of MAPDIR/dig.json): every pit goes in, twice leaves the same, a pit whose ground changed is left alone, undone it is as before."""
import json, pathlib, subprocess, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parents[2]; T = (ROOT / "tools/boulder/test_body.py").read_text(); head = T.split("TEST = r'''", 1)[1].split("local count = 0", 1)[0]; D = json.load(open(sys.argv[2] + "/dig.json"))
rows = "\n".join("{%s}," % ",".join(f"{x:.4f}" for x in (*g["p"], *g["s"])) for v in D.values() for g in v["gone"]); things = sum(len(v["things"]) for v in D.values())
body = head + f'''
local GONE = {{ {rows} }} local THINGS = {things}
function M.ClearAllChildren(o) for _, c in table.clone(o.kids) do c.Parent = nil end end
Color3 = {{ new = function() return 1 end, fromRGB = function(r, g, b) return r * 65536 + g * 256 + b end }}
Enum = setmetatable({{}}, {{ __index = function() return setmetatable({{}}, {{ __index = function(_, k) return k end }}) end }})
local CSS = game:GetService("CollectionService") function M.AddTag() end function M.RemoveTag() end
local map = new("Folder", "ElysiumMap", workspace) local ground = new("Folder", "Ground", map) local region = new("Folder", "Region", ground) local look = new("Folder", "Look", map)
for _, n in {{ "Bush", "Fern", "Thicket", "Reeds", "BankStone", "MossRock", "Boulder" }} do local m = new("MeshPart", n, look) new("SurfaceAppearance", nil, m) end
for _, r in GONE do local w = new("WedgePart", "Tri", region) w.Position, w.Size = Vector3.new(r[1], r[2], r[3]), Vector3.new(r[4], r[5], r[6]) end
local function run() assert(loadstring(INSTALL))() return services.ServerStorage:FindFirstChild("BoulderGroundReport").Value end
local function made() local n, vines, skins = 0, 0, 0 local f = map:FindFirstChild("BoulderPits") for _, d in f and f:GetDescendants() or {{}} do if d.ClassName == "MeshPart" or d.ClassName == "Part" then n += 1 end end return n end
local text = run() assert(not string.find(text, "LEFT ALONE"), text) assert(string.find(text, "no VineRow2 on this map"), text)
local laid, things = #region.kids, made() assert(things == THINGS - 4, things .. " of " .. THINGS)
run() assert(#region.kids == laid and made() == things, "twice is once")
_G.BoulderUndo = true run() assert(#region.kids == #GONE and made() == 0, "undone")
region.kids[1].Size = Vector3.new(1, 1, 1) text = run() local _, n = string.gsub(text, "LEFT ALONE", "") assert(n == 1, text)
print(("ground: all pass, %d wedges laid, %d things"):format(laid, things))
'''
quote = lambda t: "[======[\n" + t + "]======]"
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "t.luau"; f.write_text(("GG = {}\n" + (ROOT / "tools/animlab/shim.luau").read_text() + "\nlocal INSTALL = " + quote((ROOT / "install/install_boulder_ground.lua").read_text()) + body).replace("_G.", "GG.")); sys.exit(subprocess.run([sys.argv[1], str(f)]).returncode)
