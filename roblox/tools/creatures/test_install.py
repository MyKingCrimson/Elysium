"""Runs install_creatures.lua and CreatureVisuals.attach offline on stand-in instances.

Purpose: proves that the installer files the pieces, patches the F2 scripts so that they still compile, and that every joint rests in place.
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
Enum = { CollisionFidelity = { Box = 1 } }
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

local function import(skipBones)
	for piece, size, bones in string.gmatch(INSTALL, "\t\t\t(%w+) = { size = Vector3%.new%(([^)]*)%)([^\n]*)") do
		local x, y, z = string.match(size, "([^,]+), ([^,]+), ([^,]+)")
		local soft = tonumber(string.match(bones, "bones = (%d+)") or "0")
		local file = if soft > 0 then "FieldKeeper_" .. piece else "FieldKeeper"
		local top = world:FindFirstChild(file) or new("Model", file, world)
		local mesh = new("MeshPart", "FieldKeeper_" .. piece, top)
		mesh.Size, mesh.CFrame = Vector3.new(tonumber(x), tonumber(y), tonumber(z)), CFrame.new(5, 6, 7)
		new("SurfaceAppearance", nil, mesh)
		if soft > 0 and not skipBones then
			local base = new("Bone", piece, mesh)
			for i = 1, soft do new("Bone", "Swell" .. i, base) end
		end
	end
end
local function run() assert(loadstring(INSTALL))() return dm:GetService("ServerStorage").CreaturesInstallReport.Value end
local function has(text, what) assert(string.find(text, what, 1, true), "expected: " .. what) end

has(run(), "NO BODY YET")
import(true)
has(run(), "NOT FILED")
for _, top in world:GetChildren() do top.Parent = nil end
import()
has(run(), "filed, 67 pieces")
has(run(), "the filed body stays")
local report = run()
has(report, "NPCs tab: already patched")
assert(not string.find(report, "ANCHOR NOT FOUND") and not string.find(report, "MISSING"), report)
assert(#world:GetChildren() == 0, "imports left in the world")
for name, text in { server = services.ServerScriptService.AdminServer.Source, client = sps.AdminClient.Source } do assert(loadstring(text), name .. " no longer compiles") end

local CV = assert(loadstring(RS.CreatureVisuals.Source))()
assert(CV.list()[1] == "FieldKeeper")
local rig = new("Model", "Rig", world)
local root = new("Part", "HumanoidRootPart", rig)
root.CFrame = CFrame.new(3, 4, 5) * CFrame.Angles(0, 1, 0)
local body = CV.attach(rig, "FieldKeeper")
body = CV.attach(rig, "FieldKeeper") -- a second time replaces the first
local motors, far = 0, 0
for _, piece in body:GetChildren() do
	local motor = piece:FindFirstChildOfClass("Motor6D")
	assert(motor.Name == piece.Name and motor.Part1 == piece and #piece:GetChildren() >= 2)
	assert(motor.Part0 == root or motor.Part0.Parent == body)
	motors += 1
	local at = motor.Part0.CFrame * motor.C0 * motor.C1:Inverse()
	far = math.max(far, (at.Position - piece.CFrame.Position).Magnitude)
	-- the joint sits at the pivot and its axes are the root's
	local joint, pivot = root.CFrame:Inverse() * motor.Part0.CFrame * motor.C0, piece:GetAttribute("Pivot")
	far = math.max(far, (joint.Position - pivot).Magnitude, (joint * Vector3.new(1, 2, 3) - pivot - Vector3.new(1, 2, 3)).Magnitude)
end
local copies = 0
for _, c in rig:GetChildren() do if c.Name == "FieldKeeper" then copies += 1 end end
assert(motors == 67 and copies == 1 and tagged.KeeperBody == body and far < 1e-3, "joints off by " .. far)
RS.Creatures.FieldKeeper.Head.Parent = nil
assert(not pcall(CV.attach, rig, "FieldKeeper") and rig:FindFirstChild("FieldKeeper") == body, "a failed attach must leave the old body")
print("ok: " .. motors .. " joints, off by at most " .. far)
'''

with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(re.sub(r"^--!strict", "", Path(shim).read_text()) + f"\nlocal INSTALL = {quote(source)}\nlocal SERVER = {quote(Path(server).read_text())}\nlocal CLIENT = {quote(Path(client).read_text())}\n" + TEST)
sys.exit(subprocess.call([luau, f.name]))
