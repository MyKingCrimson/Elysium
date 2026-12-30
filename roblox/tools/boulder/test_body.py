"""python3 test_body.py LUAU   Runs install_boulder_bodies.lua on stand-in instances: leaves out a crab that is not whole, files whole ones, stays as it is when run again."""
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
function M.ClearAllChildren(o) table.clear(o.kids) end
unpack = table.unpack
function M.Clone(o) local c = new(o.ClassName, o.Name) for k, v in rawget(o, "_") do if k ~= "kids" and k ~= "attrs" and k ~= "Parent" then rawget(c, "_")[k] = v end end return c end
Instance = { new = function(c) return new(c) end } Color3 = { new = function() return 1 end, fromRGB = function() return 1 end }
Enum = { CollisionFidelity = { Box = 1, PreciseConvexDecomposition = 2 }, Material = { Neon = "Neon", SmoothPlastic = 1 }, AlphaMode = { Transparency = "T" } }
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
local function run() assert(loadstring(INSTALL))() return services.ServerStorage:FindFirstChild("BoulderBodyReport").Value end
assert(string.find(run(), "NO BODY YET")) import("Boulder_MoorMid") local first = run()
assert(string.find(first, "BoulderMoor: NOT FILED: Boulder_MoorMid missing")) assert(string.find(first, "BoulderMeadow: filed"))
for _, top in workspace:GetChildren() do top.Parent = nil end count = 0 import()
local mark = new("MeshPart", "Boulder_Print", workspace) mark.Size = PRINT mark.TextureID = ""
local text = run() local _, filed = string.gsub(text, ": filed", "") assert(filed == 7, text) assert(#workspace:GetChildren() == 0, "nothing is left lying about")
local folder, bodies = services.ReplicatedStorage:FindFirstChild("Creatures"), 0
assert(folder:FindFirstChild("BoulderPrint"))
for _, who in { "Meadow", "Shore", "Moor", "Forest", "Basalt", "Young" } do
	local body, husk, solid = folder:FindFirstChild("Boulder" .. who), folder:FindFirstChild("Boulder" .. who .. "Husk"), folder:FindFirstChild("Boulder" .. who .. "Solid")
	bodies += 1
	local sets = {}
	for _, p in body:GetChildren() do
		assert((p:FindFirstChildOfClass("SurfaceAppearance") ~= nil) == (p:GetAttribute("Glows") == nil), who .. p.Name) assert(p:GetAttribute("Rest") and p:GetAttribute("Shape"), p.Name)
		local d = p:GetAttribute("Shape") .. p:GetAttribute("Detail") sets[d] = (sets[d] or 0) + 1
	end
	assert(sets.MainNear == 1 and sets.MainMid == 1 and sets.MainFar == 1 and sets.LimbsNear == 1, who)
	assert(#husk:GetChildren() == 2 and #solid:GetChildren() == 2)
	for _, p in husk:GetChildren() do assert(p:FindFirstChildOfClass("SurfaceAppearance")) end
	for _, p in solid:GetChildren() do assert(p.CanCollide and p.Transparency == 1 and #p:GetChildren() == 0) end
end
assert(bodies == 6) assert(string.find(run(), "stays")) print("the bodies' installer: all pass, " .. count + 1 .. " meshes")
'''
quote = lambda t: "[======[\n" + t + "]======]"
INST = (ROOT / "install/install_boulder_bodies.lua").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "t.luau"; f.write_text((ROOT / "tools/animlab/shim.luau").read_text() + "\nlocal INSTALL = " + quote((ROOT / "install/install_boulder_bodies.lua").read_text()) + "\nlocal PRINT = " + INST.split("local PRINT = ")[1].split("\n")[0] + TEST)
    sys.exit(subprocess.run([sys.argv[1], str(f)]).returncode)
