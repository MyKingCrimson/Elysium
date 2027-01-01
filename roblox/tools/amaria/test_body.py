"""python3 test_body.py LUAU   Runs install_amaria_bodies.lua on stand-in instances: leaves out a kind that is not whole, files whole ones, stays as it is when run again."""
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
function M.Clone(o) local c = new(o.ClassName, o.Name) for k, v in rawget(o, "_") do if k ~= "kids" and k ~= "attrs" and k ~= "Parent" then c[k] = v end end for k, v in o.attrs do c.attrs[k] = v end for _, kid in o.kids do M.Clone(kid).Parent = c end return c end
Instance = { new = function(c) return new(c) end } Color3 = { new = function() return 1 end, fromRGB = function() return 1 end }
Enum = { CollisionFidelity = { Box = 1 }, Material = { Neon = "Neon" }, AlphaMode = { Transparency = "T" } }
workspace = new("Workspace") local services = {} game = { GetService = function(_, n) services[n] = services[n] or new(n) return services[n] end }
local function import(leave, plain)
	local count = 0
	for name, size, centre, bones, rest in string.gmatch(INSTALL, "\t([%w_]+) = { size = Vector3%.new%(([^)]*)%), centre = Vector3%.new%(([^)]*)%), bones = (%d+)([^}]*)}") do
		if name == leave then continue end
		count += 1
		local v = function(s) local a = string.split(s, ", ") return Vector3.new(tonumber(a[1]), tonumber(a[2]), tonumber(a[3])) end
		local mesh = new("MeshPart", name .. ".001", new("Model", name, workspace)) mesh.Size, mesh.TextureID = v(size), ""
		if string.find(rest, "picture = true") then if plain then mesh.TextureID = "rbxassetid://1" .. name else new("SurfaceAppearance", "Look" .. name, mesh) end end
		local above = mesh
		for i = 1, tonumber(bones) do above = new("Bone", i == 1 and "Root" or "B" .. i, above) above.CFrame = CFrame.new(v(centre)):Inverse() end
	end
	return count
end
local function run() assert(loadstring(INSTALL))() return services.ServerStorage:FindFirstChild("AmariaBodyReport").Value end
local function empty() for _, top in workspace:GetChildren() do top.Parent = nil end end
for _, plain in { false, true } do
	services = {}
	assert(string.find(run(), "NO BODY YET")) import("Amaria_Held1_a", plain) local first = run()
	assert(string.find(first, "AmariaHeld1: NOT FILED: Amaria_Held1_a brought no picture, Amaria_Held1_a missing"), first) assert(string.find(first, "AmariaKnown4: filed"))
	empty() local count = import(nil, plain)
	local _, filed = string.gsub(run(), ": filed", "") assert(filed == 20, filed) assert(#workspace:GetChildren() == 0, "nothing is left lying about")
	local bodies = 0
	for _, body in services.ReplicatedStorage:FindFirstChild("Creatures"):GetChildren() do
		bodies += 1
		assert(body:GetAttribute("MidFrom") and body.PrimaryPart and body:FindFirstChild("BodyMid"), body.Name)
		for _, p in body:GetChildren() do
			local looks = 0 for _, c in p:GetChildren() do if c.ClassName == "SurfaceAppearance" then looks += 1 end end
			if p:GetAttribute("Shape") == "Strip" or p:GetAttribute("Shape") == "Sleep" then assert(looks == 1 and p.TextureID == "" and p:FindFirstChildOfClass("SurfaceAppearance").AlphaMode == "T", p.Name) elseif string.find(body.Name, "Rest") and p:GetAttribute("Shape") == nil then assert(looks == 1) elseif plain then assert(looks == 0 and p.TextureID ~= "", body.Name .. p.Name) else assert(looks == 1 and p.TextureID == "", body.Name .. p.Name) end
			assert(p:GetAttribute("Rest"), p.Name) assert((p:GetAttribute("Clear") ~= nil) == (p:GetAttribute("Shape") == "Skin"))
			local who, from = string.match(body.Name, "_(%w+)$"), p:GetAttribute("Picture")
			if p:GetAttribute("Shape") ~= "Skin" and not string.find(body.Name, "Held") then assert(string.sub(from, -#who) == who, body.Name .. " wears " .. from) end
		end
	end
	assert(bodies == 72, bodies) assert(string.find(run(), "stay"))
	import("Amaria_Held1_a", plain) assert(string.find(run(), "AmariaHeld2: filed"), "the shared picture is found on what is filed")
	empty() print("the bodies' installer: all pass, " .. count .. " meshes, " .. bodies .. " bodies")
end
'''
quote = lambda t: "[======[\n" + t + "]======]"
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "t.luau"; f.write_text((ROOT / "tools/animlab/shim.luau").read_text() + "\nlocal INSTALL = " + quote((ROOT / "install/install_amaria_bodies.lua").read_text()) + TEST)
    sys.exit(subprocess.run([sys.argv[1], str(f)]).returncode)
