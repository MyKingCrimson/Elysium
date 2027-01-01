"""python3 test_animals.py LUAU [animlab/shim.luau of the creature base]     Runs install_hunt_animals.lua on stand-in instances: leaves out an animal that is not whole, files whole ones, stays as it is when run again."""
import pathlib, subprocess, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parents[2]
TEST = r'''
local M, meta = {}, nil
local function new(class, name, parent) local o = setmetatable({ _ = { ClassName = class, Name = name or class, kids = {}, attrs = {} } }, meta) if parent then o.Parent = parent end return o end
meta = { __index = function(o, k) local own = rawget(o, "_") if own[k] ~= nil then return own[k] end return M[k] end,
	__newindex = function(o, k, v) local own = rawget(o, "_") if k == "Parent" then if own.Parent then table.remove(own.Parent.kids, table.find(own.Parent.kids, o)) end if v then table.insert(v.kids, o) end end own[k] = v end }
function M.FindFirstChild(o, n) for _, c in o.kids do if c.Name == n then return c end end return nil end
function M.FindFirstChildOfClass(o, n) for _, c in o.kids do if c.ClassName == n then return c end end return nil end
function M.GetChildren(o) return table.clone(o.kids) end
function M.GetDescendants(o) local r = {} local function walk(x) for _, c in x.kids do table.insert(r, c) walk(c) end end walk(o) return r end
function M.IsA(o, c) return o.ClassName == c end
function M.GetAttribute(o, n) return o.attrs[n] end
function M.SetAttribute(o, n, v) o.attrs[n] = v end
function M.Clone(o) return new(o.ClassName, o.Name) end
Instance = { new = function(c) return new(c) end } Color3 = { new = function() return 1 end }
Enum = { CollisionFidelity = { Box = 1 }, Material = { Neon = "Neon" }, AlphaMode = { Overlay = "O" } }
workspace = new("Workspace") local services = {} game = { GetService = function(_, n) services[n] = services[n] or new(n) return services[n] end }
local count = 0
local function import(leave)
	for name, size, centre, bones in string.gmatch(INSTALL, "mesh = \"([%w_]+)\", size = Vector3%.new%(([^)]*)%), centre = Vector3%.new%(([^)]*)%), bones = (%d+)") do
		if name == leave then continue end
		count += 1
		local v = function(s) local a = string.split(s, ", ") return Vector3.new(tonumber(a[1]), tonumber(a[2]), tonumber(a[3])) end
		local mesh = new("MeshPart", name .. ".001", new("Model", name, workspace)) mesh.Size = v(size)
		new("SurfaceAppearance", nil, mesh)
		local above = mesh
		for i = 1, tonumber(bones) do above = new("Bone", i == 1 and "Root" or "B" .. i, above) above.CFrame = CFrame.new(v(centre)):Inverse() end
	end
end
local function run() assert(loadstring(INSTALL))() return services.ServerStorage:FindFirstChild("HuntAnimalReport").Value end
assert(string.find(run(), "NO BODY YET")) import("Hunt_DeerFar")
assert(string.find(run(), "Deer: NOT FILED: Hunt_DeerFar missing"))
for _, top in workspace:GetChildren() do top.Parent = nil end count = 0 import()
assert(run() == (string.find(INSTALL, "Hunt_Bear") and "Bear: filed\nBoar: filed\nDeer: filed\nGrouse: filed\nHare: filed\nWolf: filed" or string.find(INSTALL, "Hunt_Hare") and "Boar: filed\nDeer: filed\nGrouse: filed\nHare: filed\nWolf: filed" or "Boar: filed\nDeer: filed\nWolf: filed")) assert(#workspace:GetChildren() == 0, "nothing is left lying about")
local body = services.ReplicatedStorage:FindFirstChild("Creatures"):FindFirstChild("HuntDeer")
assert(math.abs(services.ReplicatedStorage:FindFirstChild("Creatures"):FindFirstChild("HuntWolf").attrs.Long - 3.78) < 1e-6)
assert(body.attrs.Long == 4.2 and body.PrimaryPart.Name == "Near" and #body.kids == 2)
local mane = services.ReplicatedStorage:FindFirstChild("Creatures"):FindFirstChild("HuntWolf"):FindFirstChild("Mane")
assert(mane and mane.attrs.Shape == "Mane" and mane.attrs.Detail == "Near" and not mane:FindFirstChildOfClass("SurfaceAppearance"))
for _, p in body:GetChildren() do assert(p:FindFirstChildOfClass("SurfaceAppearance") and p:GetAttribute("Rest") and p:GetAttribute("Detail") == p.Name) end
assert(body.PrimaryPart:FindFirstChildOfClass("SurfaceAppearance").AlphaMode == "O")
assert(string.find(run(), "stays")) print("the animals' installer: all pass, " .. count .. " meshes")
'''
quote = lambda t: "[======[\n" + t + "]======]"
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "t.luau"; f.write_text(pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else ROOT / "tools/animlab/shim.luau").read_text() + "\nlocal INSTALL = " + quote((ROOT / "install/install_hunt_animals.lua").read_text()) + TEST)
    sys.exit(subprocess.run([sys.argv[1], str(f)]).returncode)
