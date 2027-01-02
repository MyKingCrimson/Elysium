"""Runs install_creatures.lua and CreatureVisuals.attach offline on stand-in instances.

Purpose: proves that the installer files the skinned meshes, patches the F2 scripts so that they still compile, and that every mesh rests in place.
Dependencies: the Luau command line, a shim with CFrame and Vector3 (tools/animlab/shim.luau), install/install_creatures.lua.
Usage: python roblox/tools/creatures/test_install.py LUAU SHIM ADMIN_SERVER ADMIN_CLIENT   (the last two: the scripts as they are in the place)
"""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
luau, shim, server, client = sys.argv[1:5]
quote = lambda text: "[======[\n" + text + "]======]"  # noqa: E731
source = (ROOT / "install/install_creatures.lua").read_text()

TEST = r'''
local KIND = { BasePart = { MeshPart = true, Part = true } }
local M = {}
local meta
local function new(class, name, parent)
	local o = setmetatable({ _ = { ClassName = class, Name = name or class, kids = {}, attrs = {} } }, meta)
	if parent then o.Parent = parent end
	return o
end
meta = {
	__index = function(o, k)
		local own = rawget(o, "_")
		if own[k] ~= nil then return own[k] end
		if M[k] then return M[k] end
		for _, c in own.kids do if c.Name == k then return c end end
		return nil
	end,
	__newindex = function(o, k, v)
		local own = rawget(o, "_")
		if k == "Parent" then
			if own.Parent then table.remove(own.Parent.kids, table.find(own.Parent.kids, o)) end
			if v then table.insert(v.kids, o) end
		end
		own[k] = v
	end,
}
function M.FindFirstChild(o, n) for _, c in o.kids do if c.Name == n then return c end end return nil end
M.WaitForChild = M.FindFirstChild
function M.FindFirstChildOfClass(o, n) for _, c in o.kids do if c.ClassName == n then return c end end return nil end
function M.GetChildren(o) return table.clone(o.kids) end
function M.GetDescendants(o) local r = {} local function walk(x) for _, c in x.kids do table.insert(r, c) walk(c) end end walk(o) return r end
function M.IsA(o, c) return o.ClassName == c or KIND[c] ~= nil and KIND[c][o.ClassName] == true end
function M.GetAttribute(o, n) return o.attrs[n] end
function M.SetAttribute(o, n, v) o.attrs[n] = v end
function M.Destroy(o) o.Parent = nil o._.dead = true end
function M.Clone(o)
	local c = new(o.ClassName, o.Name)
	for k, v in rawget(o, "_") do if k ~= "kids" and k ~= "Parent" and k ~= "attrs" then rawget(c, "_")[k] = v end end
	rawget(c, "_").attrs = table.clone(o.attrs)
	for _, kid in o.kids do kid:Clone().Parent = c end
	return c
end
Instance = { new = function(class) return new(class) end }
Enum = { CollisionFidelity = { Box = 1 }, Material = { Neon = "Neon" }, AlphaMode = { Transparency = "Transparency" } }
Content = { fromAssetId = function(id) return id end }
Color3 = Color3 or {}
Color3.new = function() return 0 end
local world, services, tagged = new("Workspace"), {}, {}
workspace = world
local dm = { GetService = function(_, n) services[n] = services[n] or new(n, n) return services[n] end }
game = dm
services.CollectionService = { AddTag = function(_, o, t) tagged[t] = o end }
local RS = dm:GetService("ReplicatedStorage")
local function script(class, name, parent, text) new(class, name, parent)._.Source = text end
script("Script", "AdminServer", dm:GetService("ServerScriptService"), SERVER)
local sps = new("Folder", "StarterPlayerScripts", dm:GetService("StarterPlayer"))
script("LocalScript", "AdminClient", sps, CLIENT)

local COUNT = 0
local function import(skipBones)
	COUNT = 0
	for name, size, count in string.gmatch(INSTALL, "{ mesh = \"([%w_]+)\", size = Vector3%.new%(([^)]*)%)[^\n]-bones = (%d+)") do
		COUNT += 1
		local x, y, z = string.match(size, "([^,]+), ([^,]+), ([^,]+)")
		local top = new("Model", name, world)
		local mesh = new("MeshPart", name, top)
		mesh.Size, mesh.CFrame = Vector3.new(tonumber(x), tonumber(y), tonumber(z)), CFrame.new(5, 6, 7)
		if not (string.find(name, "Veil") or string.find(name, "Glow")) then new("SurfaceAppearance", nil, mesh) end
		if not skipBones then
			local above = mesh
			for i = 1, tonumber(count) :: number do above = new("Bone", i == 1 and "Root" or "Bone" .. i, above) above.CFrame = CFrame.new(-1, 2, 3):Inverse() end
		end
	end
end
local function run() assert(loadstring(INSTALL))() return dm:GetService("ServerStorage").CreaturesInstallReport.Value end
local function has(text, what) assert(string.find(text, what, 1, true), "expected: " .. what) end

INSTALL = string.gsub(INSTALL, "local PICTURES = {[^}]*}", "local PICTURES = {}") -- first as it is before the pictures have ids
has(run(), "NO BODY YET")
import(true)
has(run(), "NOT FILED")
for _, top in world:GetChildren() do top.Parent = nil end
import()
local first = run()
print(first)
has(first, "FieldKeeper: filed, 6 skinned meshes")
has(first, "Clinger: filed, 8 skinned meshes")
assert(not string.find(first, "NOT FILED") and not string.find(first, "NO BODY"))
local filed = 0
for _, model in RS.Creatures:GetChildren() do
	assert(model.PrimaryPart and model:GetAttribute("BodyTag"), model.Name)
	for _, piece in model:GetChildren() do
		if model.Name ~= "FieldKeeperCrawl" then filed += 1 end
		local lit = piece:FindFirstChildOfClass("SurfaceAppearance")
		local veil = string.find(piece.Name, "Veil") ~= nil
		assert(lit or veil or piece.Material == Enum.Material.Neon, model.Name .. " " .. piece.Name .. " is bare")
		assert(not veil or piece.Transparency == 1, "a veil without its picture must not show")
		assert(#piece:GetChildren() == (lit and 2 or 1), piece.Name .. " wears two looks")
	end
end
assert((RS.Creatures.Stooper.Front:GetAttribute("Rest").Position - Vector3.new(-1, 2, 3)).Magnitude < 1e-3, "not seated by its root bone")
assert(filed == COUNT, "meshes lost: " .. filed .. " of " .. COUNT)
assert(RS.Creatures.FieldKeeperCrawl:GetAttribute("BodyTag") == "CreatureBody" and RS.Creatures.FieldKeeper:GetAttribute("BodyTag") == "KeeperBody")
local shapes = {}
for _, piece in RS.Creatures.Clinger:GetChildren() do shapes[piece:GetAttribute("Shape") .. piece:GetAttribute("Detail")] = true end
for _, s in { "BodyNear", "RolledNear", "FedBodyNear", "FedBodyMid", "FedBodyFar", "FedRolledNear", "FedRolledMid", "FedRolledFar" } do assert(shapes[s], s) end
-- the pictures get their ids later: running it again brings them to the filed bodies
local names = {}
for picture in string.gmatch(INSTALL, 'picture = "([%w_]+)"') do names[picture] = true end
local ids = {}
for picture in names do table.insert(ids, picture .. " = 7") end
assert(#ids == 10, #ids .. " pictures")
INSTALL = string.gsub(INSTALL, "local PICTURES = {[^}]*}", "local PICTURES = { " .. table.concat(ids, ", ") .. " }")
RS.Creatures.FieldKeeper.ShellHeadMid.Name = "HeadMid" -- as it was filed on Dec 24
local second = run()
assert(RS.Creatures.FieldKeeper:FindFirstChild("ShellHeadMid") and not RS.Creatures.FieldKeeper:FindFirstChild("HeadMid"))
has(second, "the filed body stays")
for picture in string.gmatch(second, "PICTURE MISSING, ([%w_]+)") do assert(string.find(picture, "_Skin$"), picture) end
for _, name in { "FieldKeeper", "FieldKeeperCrawl" } do assert(RS.Creatures[name].ShellHeadFar.SurfaceAppearance.EmissiveMaskContent == 7) end
assert(RS.Creatures.Cradle.VeilMid.SurfaceAppearance.ColorMapContent == 7 and RS.Creatures.Cradle.Veil.Transparency == 0)
-- the wet skin comes on small squares: one without its pictures is named and leaves the old skin, the rest go over to every filed body
local skins = 0
for name in string.gmatch(INSTALL, 'skin = "([%w_]+)"') do
	if not world:FindFirstChild(name) then
		skins += 1
		local look = new("SurfaceAppearance", nil, new("MeshPart", name .. ".001", new("Model", name, world)))
		look.ColorMap, look.RoughnessMap = name == "Stooper_Body_Skin" and "" or "c", "r"
		look.ColorMapContent, look.RoughnessMapContent = name .. "Color", name .. "Rough"
	end
end
assert(skins == 23, skins .. " skins")
has(second, "PICTURE MISSING, FieldKeeper_Head_Skin")
local third = run()
has(third, "NO PICTURES ON Stooper_Body_Skin")
has(third, "PICTURE MISSING, Stooper_Body_Skin")
assert(#world:GetChildren() == 0, "squares left in the world")
for _, name in { "FieldKeeper", "FieldKeeperCrawl" } do
	for _, far in { "", "Mid", "Far" } do
		local look = RS.Creatures[name]["ShellHead" .. far].SurfaceAppearance
		assert(look.ColorMapContent == "FieldKeeper_Head_SkinColor" and look.RoughnessMapContent == "FieldKeeper_Head_SkinRough" and look.EmissiveMaskContent == 7)
	end
end
assert(RS.Creatures.Clinger.FedRolled.SurfaceAppearance.ColorMapContent == "ClingerFed_Rolled_SkinColor" and RS.Creatures.Stooper.Body.SurfaceAppearance.ColorMapContent == nil)
local late = new("SurfaceAppearance", nil, new("MeshPart", "Stooper_Body_Skin", world))
late.ColorMap, late.RoughnessMap, late.ColorMapContent, late.RoughnessMapContent = "c", "r", 1, 2
local report = run()
has(report, "NPCs tab: already patched")
assert(not string.find(report, "ANCHOR NOT FOUND") and not string.find(report, "MISSING"), report)
assert(#world:GetChildren() == 0, "imports left in the world")
for name, text in { server = services.ServerScriptService.AdminServer.Source, client = sps.AdminClient.Source } do assert(loadstring(text), name .. " no longer compiles") end

local CV = assert(loadstring(RS.CreatureVisuals.Source))()
assert(table.find(CV.list(), "FieldKeeper"))
local rig = new("Model", "Rig", world)
local root = new("Part", "HumanoidRootPart", rig)
root.CFrame = CFrame.new(3, 4, 5) * CFrame.Angles(0, 1, 0)
local body = CV.attach(rig, "FieldKeeper")
body = CV.attach(rig, "FieldKeeper") -- a second time replaces the first
local welds, far = 0, 0
for _, piece in body:GetChildren() do
	local weld = piece:FindFirstChildOfClass("Weld")
	assert(weld.Part0 == root and weld.Part1 == piece and piece:FindFirstChildOfClass("SurfaceAppearance") and piece:FindFirstChildOfClass("Bone"))
	welds += 1
	assert((piece.Transparency == 0) == (piece:GetAttribute("Detail") == "Near"))
	local probe = Vector3.new(1, 2, 3)
	far = math.max(far, (root.CFrame * weld.C0 * probe - piece.CFrame * probe).Magnitude)
end
local copies = 0
for _, c in rig:GetChildren() do if c.Name == "FieldKeeper" then copies += 1 end end
assert(welds == 6 and copies == 1 and tagged.KeeperBody == body and far < 1e-3, "meshes off by " .. far)
RS.Creatures.FieldKeeper.ShellHead:SetAttribute("Rest", nil)
assert(not pcall(CV.attach, rig, "FieldKeeper") and rig:FindFirstChild("FieldKeeper") == body, "a failed attach must leave the old body")
print("ok: " .. welds .. " meshes, off by at most " .. far)
'''

with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(re.sub(r"^--!strict", "", Path(shim).read_text()) + f"\nlocal INSTALL = {quote(source)}\nlocal SERVER = {quote(Path(server).read_text())}\nlocal CLIENT = {quote(Path(client).read_text())}\n" + TEST)
sys.exit(subprocess.call([luau, f.name]))
