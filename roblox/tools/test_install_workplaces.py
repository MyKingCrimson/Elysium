"""Runs install_workplaces.lua and undo_workplaces.lua offline on the place's own scripts, then builds veins, a mine tunnel, all stations and a stall, breaks a vein in stages and asks the F2 menu.

Purpose: proves the swaps fit, change nothing the second time and undo to the letter; that every builder runs with and without the meshes; and where the meshes land.
Dependencies: the Luau command line, tools/animlab/shim.luau (CFrame, Vector3), tools/creatures/test_install.py (its stand-in instances).
Usage: python roblox/tools/test_install_workplaces.py LUAU SHIM STAND_INS SCRIPTS_DIR   (the last one: the place's scripts as <path>.lua files)
"""
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
luau, shim, stand_file, scripts = sys.argv[1:5]
quote = lambda text: "[======[\n" + text + "]======]"  # noqa: E731
quote7 = lambda text: "[=======[\n" + text + "]=======]"  # noqa: E731
stand_ins = Path(stand_file).read_text().split("TEST = r'''", 1)[1].split("local COUNT = 0", 1)[0]
stand_ins = re.sub(r"local RS = .*", "", stand_ins, flags=re.S)
live = {n: (Path(scripts) / f).read_text() for n, f in {
    "CraftWorld": "ServerScriptService.CraftWorld.lua", "CraftServer": "ServerScriptService.CraftServer.lua",
    "LootService": "ServerScriptService.LootService.lua", "CraftClient": "StarterPlayer.StarterPlayerScripts.CraftClient.lua",
    "AdminServer": "ServerScriptService.AdminServer.lua", "ItemModels": "ReplicatedStorage.ItemModels.lua", "ItemModelData": "ReplicatedStorage.ItemModelData.lua"}.items()}
sizes = json.loads((ROOT / "models/items/workplaces.sizes.json").read_text())
size_rows = "".join(f'["{n}"] = Vector3.new({m["size"][0]}, {m["size"][1]}, {m["size"][2]}),' for n, m in sizes.items())
TEST = r'''
local kinds = setmetatable({}, { __index = function(t, k) local v = setmetatable({}, { __index = function(_, n) return k .. "." .. n end }) rawset(t, k, v) return v end })
Enum = kinds :: any
local function colour(h) return setmetatable({ hex = h }, { __index = { Lerp = function(a) return a end } }) end
Color3.fromHex, Color3.new, Color3.fromRGB = colour, function() return colour("rgb") end, function() return colour("rgb") end
UDim2 = { fromOffset = function() return 0 end, fromScale = function() return 0 end, new = function() return 0 end }
RaycastParams = { new = function() return {} end }
OverlapParams = { new = function() return {} end }
Random = { new = function(seed) local s = (seed or 1) % 2147483646 + 1 return {
	NextNumber = function() s = s * 48271 % 2147483647 return s / 2147483647 end,
	NextInteger = function(_, a, b) s = s * 48271 % 2147483647 return a + math.floor(s / 2147483647 * (b - a + 1)) end } end }
task = { wait = function() end, delay = function() end, spawn = function() end }
local isA = M.IsA
function M.IsA(o, c) return isA(o, c) or (c == "Instance") end
function M.FindFirstChildWhichIsA(o, c) for _, d in o:GetDescendants() do if d:IsA(c) then return d end end return nil end
function M.GetPivot(o) return CFrame.identity end
function M.FillBlock() end
Vector3.one = Vector3.one or Vector3.new(1, 1, 1)
do -- the stand-in vectors only know numbers on the right of * and /
	local mt = getmetatable(Vector3.one)
	local by = function(a, b) return if type(b) == "number" then { X = b, Y = b, Z = b } else b end
	mt.__div = function(a, b) local d = by(a, b) return Vector3.new(a.X / d.X, a.Y / d.Y, a.Z / d.Z) end
	mt.__mul = function(a, b)
		if type(a) == "number" then a, b = b, a end
		local d = by(a, b)
		return Vector3.new(a.X * d.X, a.Y * d.Y, a.Z * d.Z)
	end
end
Vector3.zero = Vector3.zero or Vector3.new(0, 0, 0)
CFrame.lookAt = CFrame.lookAt or function(at, to)
	local d = (to - at).Unit
	return CFrame.new(at) * CFrame.Angles(0, math.atan2(-d.X, -d.Z), 0) * CFrame.Angles(math.asin(math.clamp(d.Y, -1, 1)), 0, 0)
end
new("Terrain", "Terrain", world)
local SSS, SP, RS = dm:GetService("ServerScriptService"), dm:GetService("StarterPlayer"), dm:GetService("ReplicatedStorage")
local player = SP:FindFirstChild("StarterPlayerScripts") or new("Folder", "StarterPlayerScripts", SP)
local S = {}
for name, text in LIVE do
	S[name] = new("ModuleScript", name, if name == "CraftClient" then player elseif string.sub(name, 1, 4) == "Item" then RS else SSS)
	S[name].Source = text
end
local function run(text) assert(loadstring(text))() end
Vector3.yAxis = Vector3.new(0, 1, 0)
local roof -- height of a cave roof, when a test wants one
M.Raycast = function(_, from) return roof and { Position = Vector3.new(from.X, roof, from.Z) } or nil end
new("Folder", "ItemMeshes", RS)

-- the import: every mesh of its own size inside one pack
local function import(wrong)
	local pack = new("Model", "pack_workplaces_1", world)
	for name, size in SIZES do
		local alone = name == "VeinCrack" -- a file with one mesh, and a flat sheet: Studio may leave out the model and never gives it thickness 0
		local mesh = new("MeshPart", alone and "pack_workplaces_VeinCrack" or name, alone and world or pack)
		mesh.Size = wrong == name and size * 2 or alone and Vector3.new(size.X, size.Y, 0.05) or size
		new("SurfaceAppearance", nil, mesh)
	end
	return pack
end
run(INSTALL) -- without meshes: must change the code and keep the plain look
local coded = {}
for n, m in S do coded[n] = m.Source assert(m.Source ~= LIVE[n], n .. " is unchanged") assert(loadstring(m.Source), n) end
local function world_of(source)
	local modules = {}
	local craft = new("Folder", "Craft", RS)
	new("ModuleScript", "CraftData", craft)
	new("ModuleScript", "ElysiumTheme", RS)
	require = function(m)
		if m == nil or m.Name == "SeaFloat" then return { drowned = function() return false end } end -- the sea's own check, dry here
		if m.Name == "ElysiumTheme" then return { worldTone = function(c) return c end, worldLabel = function() end } end
		if m.Name == "CraftData" then return { C = CONFIG } end
		assert(m.Name == "WorkplaceModels", tostring(m.Name))
		return loadstring(m.Source)()
	end
	script = S.CraftWorld
	local tail = "W._test = { torch = torch, lantern = lantern, tunnel = mineTunnel, build = STATION_BUILD, supplier = supplier, entrance = W.buildEntrance } return W"
	local at = assert(string.find(source, "\nreturn W%s*$"))
	return assert(loadstring(string.sub(source, 1, at) .. tail))()
end
local function count(model)
	local seen, unseen, mesh = 0, 0, 0
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") then mesh += 1 elseif d:IsA("BasePart") then if d.Transparency == 1 then unseen += 1 else seen += 1 end end
	end
	return ("%d plain, %d unseen, %d meshes"):format(seen, unseen, mesh)
end
local function round(label, show)
	local W = world_of(S.CraftWorld.Source)
	local t, rng = W._test, Random.new(5)
	new("Folder", "x")
	for _, ore in { "Copper", "Coal", "Emerald", "GlacialObsidian", "IronWall" } do
		local kind = ore == "IronWall" and ore or nil
		local ok, v = pcall(W.makeVein, "s", kind and "Iron" or ore, "active", 1, CFrame.new(100, 10, 50), rng, nil, kind)
		assert(ok, v)
		assert(v.PrimaryPart.Name == "Rock" and v:FindFirstChildWhichIsA("ClickDetector"), "a vein must keep its box and click")
		print(label, ore, count(v))
		if show then
			for _, d in v:GetChildren() do if d:IsA("MeshPart") then
				local p, s = d.CFrame.Position, d.Size
				print("  ", d.Name, ("middle %.2f %.2f %.2f  size %.2f %.2f %.2f"):format(p.X - 100, p.Y - 10, p.Z - 50, s.X, s.Y, s.Z), d.Color and d.Color.hex or "")
			end end
		end
	end
	local jobs = { tunnel = function(m) t.tunnel(m, CFrame.new(0, 0, 0).Position, Vector3.new(0, 0, -1), 60, { { "Rock", 1 }, floor = "Slate" }) end,
		torch = function(m) t.torch(m, CFrame.new(0, 6, 0)) end, supplier = function(m) assert(t.supplier(m, CFrame.new(0, 0, 0)).Name == "Counter") end }
	for _, k in { "Furnace", "GreatFurnace", "CrimsonForge", "Anvil", "Jeweller", "Workbench" } do
		jobs[k] = function(m) assert(t.build[k](m, CFrame.new(0, 0, 0), {}).Name == "Body") end
	end
	local names = {}
	for k in jobs do table.insert(names, k) end
	table.sort(names)
	for _, k in names do
		local m = new("Model", k)
		jobs[k](m)
		print(label, k, count(m))
		if show then for _, d in m:GetChildren() do if d:IsA("MeshPart") and k ~= "tunnel" then
			local p, s = d.CFrame.Position, d.Size
			print("  ", d.Name, ("middle %.2f %.2f %.2f  foot %.2f"):format(p.X, p.Y, p.Z, p.Y - s.Y / 2))
		end end end
	end
	local place = new("Folder", "Entrances")
	W.buildEntrance({ id = "site", name = "Site" }, Vector3.new(0, 0, 0), place, rng)
	print(label, "entrance", count(place))
end
round("plain look:")
import("Furnace")
run(INSTALL)
local store = dm:GetService("ServerStorage"):FindFirstChild("WorkplaceMeshes")
assert(RS.ItemMeshes:FindFirstChild("OreGoods_BarCopper") and not store:FindFirstChild("OreGoods_BarCopper"), "carried pieces belong to the item meshes")
assert(store:FindFirstChild("VeinCrack"), "the flat plate of the cracks must be filed")
assert(not store:FindFirstChild("Furnace") and store:FindFirstChild("SmithAnvil"), "a mesh of the wrong size must be refused")
for _, p in world:GetChildren() do if p.Name == "pack_workplaces_1" then p.Parent = nil end end
import()
run(INSTALL)
for n, m in S do assert(m.Source == coded[n], n .. ": a second run must change nothing") end
round("modelled:", true)
do -- veins that keep their front, and veins in a wall
	local W = world_of(S.CraftWorld.Source)
	for _, ore in CONFIG.OreOrder do
		for _, kind in { "Face", "Wall" } do
			local v = W.makeVein("s", ore, "active", 1, CFrame.new(0, 10, 0), Random.new(3), kind == "Wall", kind)
			local meshes, high, low = 0, -99, 99
			for _, d in v:GetChildren() do if d:IsA("MeshPart") then
				meshes += 1
				if d.Name ~= "Broken" then high, low = math.max(high, d.CFrame.Position.Y + d.Size.Y / 2), math.min(low, d.CFrame.Position.Y - d.Size.Y / 2) end
				if kind == "Wall" and d:GetAttribute("Piece") == "Stone" then assert(d.CFrame.Position.Z - d.Size.Z / 2 > -2.6, ore .. " stands too far out of the wall") end
			end end
			assert(meshes == 9, ore .. " " .. kind .. " has " .. meshes .. " meshes")
			if kind == "Wall" then assert(high - low < 7, ore .. " is too tall for a wall: " .. high - low) end
		end
	end
end
do -- a low roof makes a vein smaller, never taller than the cave
	roof = 16
	local W = world_of(S.CraftWorld.Source)
	local v = W.makeVein("s", "GlacialObsidian", "active", 1, CFrame.new(0, 10, 0), Random.new(3))
	for _, d in v:GetChildren() do if d:IsA("MeshPart") then assert(d.CFrame.Position.Y + d.Size.Y / 2 <= 18, d.Name .. " stands through the roof") end end
	roof = nil
end
do -- the five stages, played through at once: tweens land immediately
	local delayed = {}
	local realTask, realGet = task, dm.GetService
	task = { delay = function(_, f) table.insert(delayed, f) end, wait = function() end, spawn = function(f) f() end }
	TweenInfo = { new = function(...) return { ... } end }
	CFrame.fromAxisAngle = CFrame.fromAxisAngle or function() return CFrame.identity end
	Color3.new = function() return colour("k") end
	local TS = { Create = function(_, part, _, goal) return { Play = function() for k, v in goal do part[k] = v end end } end }
	local clock, frame = 0, nil
	local RunService = { PreRender = { Connect = function(_, f) frame = f return { Disconnect = function() frame = nil end } end } }
	game = setmetatable({}, { __index = function(_, k) if k == "GetService" then return function(_, n) return n == "TweenService" and TS or n == "RunService" and RunService or realGet(dm, n) end end return dm[k] end })
	NumberRange = { new = function(...) return { ... } end }
	NumberSequence, NumberSequenceKeypoint, ColorSequence, Vector2 = NumberRange, NumberRange, NumberRange, NumberRange
	CFrame.lookAlong = function(at) return CFrame.new(at) end
	CFrame.Angles = function() return CFrame.identity end
	local emitted = 0
	local realOs = os
	os = setmetatable({ clock = function() return clock end }, { __index = realOs })
	local function step(dt) clock += dt if frame then frame(dt) end end
	M.Emit = function(_, n) emitted += n end
	M.Clear = function() end
	local players = dm:GetService("Players")
	players.LocalPlayer = players.LocalPlayer or new("Folder", "LocalPlayer", players)
	local VL = loadstring(RS:FindFirstChild("VeinLook").Source)()
	local W = world_of(S.CraftWorld.Source)
	local v = W.makeVein("s", "Sapphire", "active", 1, CFrame.new(0, 0, 0), Random.new(3))
	assert(VL.owns(v))
	local by, home = {}, {}
	for _, d in v:GetChildren() do local p = d:GetAttribute("Piece") if p then by[p], home[p] = d, d.CFrame.Position d.Transparency = d.Transparency or 0 end end
	local function seen() local t = {} for _, p in { "Stone", "A", "B", "C", "Glow", "Crack", "Reach", "Loose", "Broken" } do table.insert(t, by[p].Transparency < 0.1 and p or "-") end return table.concat(t, " ") end
	local function is(want, label) assert(seen() == want, label .. ": " .. seen()) print("stage", label, seen()) end
	is("Stone A B C Glow - - - -", "whole")
	local function inside(p) return by[p]:FindFirstChildOfClass("SurfaceAppearance").EmissiveStrength end
	local ground = world:FindFirstChild("Terrain") or new("Folder", "Terrain", world)
	local function flying() local n = 0 for _, c in ground:GetChildren() do if c.Name == "Chip" and c.Transparency < 1 then n += 1 end end return n end
	local at = CFrame.new(0, 2, -4).Position
	VL.stage(v, 1) VL.hit(v, at, true) is("Stone A B C Glow Crack - - -", "1/4")
	assert(flying() == VL.CFG.Quality[2].chips + 1, "chips of the first blow: " .. flying())
	assert(emitted == VL.CFG.Quality[2].dust + VL.CFG.Quality[2].sparks, "dust and glints: " .. emitted)
	step(0.01) assert(inside("Crack") > 0.8 * VL.CFG.HeatBlow * VL.CFG.Ore.Sapphire.heat, "light jumps in the crack")
	step(0.5) assert(inside("Crack") == 0, "and goes out again")
	step(1.5) assert(flying() == 0 and not frame, "nothing may run once all is still")
	VL.stage(v, 2) is("Stone A B C Glow - Reach Loose -", "1/2")
	local warm = VL.CFG.Ore.Sapphire.heat * VL.CFG.Heat[2]
	assert(math.abs(inside("Reach") - warm) < 1e-6 and math.abs(inside("Loose") - warm) < 1e-6, "light in the cracks")
	step(0.2) VL.hit(v, at, true)
	do -- light runs along the cracks that start nearest, and stops at their ends
		local trails = {}
		for _, d in ground:GetDescendants() do if d.Name == "CrackLight" and d:IsA("Trail") then table.insert(trails, d) end end
		assert(#trails > 0 and #trails <= VL.CFG.Quality[2].runs and trails[1].Enabled, "light runs along the cracks: " .. #trails)
		local from = trails[1].Attachment0.WorldPosition
		step(0.08) assert((trails[1].Attachment0.WorldPosition - from).Magnitude > 0.2, "it moves")
		step(0.1) assert(not trails[1].Enabled, "it ends")
		local stone, at = by.Stone, trails[1].Attachment0.WorldPosition
		local off = at - stone.CFrame.Position
		assert(math.abs(off.X) <= stone.Size.X / 2 + 2 and math.abs(off.Y) <= stone.Size.Y / 2 + 3 and math.abs(off.Z) <= stone.Size.Z / 2 + 2, "on the vein")
	end
	step(2) step(2)
	local ride = by.A.CFrame:ToObjectSpace(by.Loose.CFrame).Position
	VL.stage(v, 3) is("Stone A B C Glow - Reach Loose -", "3/4, falling")
	step(0.3) step(0.3)
	assert(by.A.CFrame.Position.Y < home.A.Y, "the first piece falls")
	assert((by.A.CFrame:ToObjectSpace(by.Loose.CFrame).Position - ride).Magnitude < 0.01, "and takes its cracks along")
	assert(not frame, "still again")
	for _, f in delayed do f() end delayed = {}
	is("Stone - B C Glow - Reach - -", "3/4")
	for level = 0, 3 do -- the slowest devices still see chips and cracks, and nothing else
		players.LocalPlayer:SetAttribute("Quality", level)
		emitted = 0
		VL.hit(v, at, true)
		assert((emitted == 0) == (level == 0) and flying() == VL.CFG.Quality[level].chips + 3, "quality " .. level)
		step(2)
	end
	players.LocalPlayer:SetAttribute("Quality", 2)
	for _ = 1, 30 do VL.hit(v, at, true) end
	local chips = 0
	for _, c in ground:GetChildren() do if c.Name == "Chip" then chips += 1 end end
	assert(chips <= 2 * VL.CFG.Chips, "never more parts than the pool holds: " .. chips)
	step(2) step(2) emitted = 0
	for _, d in v:GetDescendants() do if d:IsA("SurfaceAppearance") and d.Parent.Name ~= "Broken" and not table.find({ "Crack", "Reach", "Loose", "Glow" }, d.Parent.Name) then assert(d.EmissiveStrength == VL.CFG.Fire[3], "the light in the foot grows") end end
	VL.burst(v)
	local parts = #world:FindFirstChild("Terrain"):GetChildren()
	assert(emitted == 2 + 3 * VL.CFG.Quality[2].dust + math.floor(2.4 * VL.CFG.Quality[2].sparks), "star, dust and glints: " .. emitted)
	step(0.3) assert(by.B.CFrame.Position.Y < home.B.Y + 1.7 and frame, "heavy pieces drop, they do not fly")
	step(0.4) step(0.4)
	for _, p in { "B", "C" } do
		local floor = by[p].CFrame.Position.Y - math.min(by[p].Size.X, by[p].Size.Y, by[p].Size.Z) / 2
		assert(math.abs(floor - (v:GetAttribute("Floor") or 0)) < 0.02 and by[p].Transparency == 0, p .. " lies on the ground after the burst: " .. floor .. " " .. tostring(v:GetAttribute("Floor")) .. " " .. home[p].Y .. " t " .. by[p].Transparency)
	end
	step(2) assert(not frame, "still after the burst")
	for _, f in delayed do f() end delayed = {}
	is("- - - - - - - - Broken", "burst")
	VL.hide(v) is("- - - - - - - - Broken", "still broken")
	VL.whole(v) is("Stone A B C Glow - - - -", "grown back")
	for p, at in home do assert((by[p].CFrame.Position - at).Magnitude < 0.01, p .. " is not back in its place") end
	step(2) step(2)
	do -- plain ores: the pieces themselves come loose, further at every stage, and stand still again after the rattle
		local c = W.makeVein("s", "Copper", "active", 3, CFrame.new(80, 0, 0), Random.new(3))
		local b
		for _, d in c:GetChildren() do d.Transparency = d.Transparency or 0 if d:GetAttribute("Piece") == "B" then b = d end end
		local home_, last = b.CFrame.Position, 0
		for stage = 1, 3 do
			VL.stage(c, stage) step(0.2) step(0.1)
			local gone = (b.CFrame.Position - home_).Magnitude
			assert(gone > last + 0.05 and gone < 1.5, "looser at stage " .. stage .. ": " .. gone)
			last = gone
		end
		VL.hit(c, CFrame.new(80, 2, -4).Position, true)
		step(0.05) assert(frame, "rattles") step(0.5) step(2)
		assert(math.abs((b.CFrame.Position - home_).Magnitude - last) < 0.01 and not frame, "settles where it hung")
		VL.stage(c, 0) step(0.2) step(0.1) assert((b.CFrame.Position - home_).Magnitude < 0.01, "healed")
		VL.stage(c, 2) VL.burst(c) step(1) step(1) VL.whole(c) assert((b.CFrame.Position - home_).Magnitude < 0.01, "grown back in its place") delayed = {}
		step(2) parts = #world:FindFirstChild("Terrain"):GetChildren() -- its chips have another shape, so another pool
	end
	for _ = 1, 5 do VL.burst(v) VL.whole(v) step(2) step(2) end
	assert(not frame and flying() == 0)
	assert(#world:FindFirstChild("Terrain"):GetChildren() == parts, "the effects are made once and used again")
	do -- a plain ore never shows a light, only its fresh edge
		local iron = W.makeVein("s", "Iron", "active", 2, CFrame.new(40, 0, 0), Random.new(3))
		local glow
		for _, d in iron:GetChildren() do if d:GetAttribute("Piece") == "Glow" then glow = d end end
		assert(glow.Transparency == 1 and not iron:GetAttribute("Fire"))
		VL.stage(iron, 1) assert(glow.Transparency == 1)
		VL.stage(iron, 2) assert(glow.Transparency == 1)
		for _, d in iron:GetDescendants() do if d:IsA("SurfaceAppearance") and d.Parent.Name == "Reach" then assert(d.EmissiveStrength == 0 and d.Color) end end
	end
	task, os = realTask, realOs
	game = dm
end
do -- every ore, bar and gem shows its own piece, and the menu lists every vein and prop
	require = function() return {} end
	local modules = { ItemModelData = loadstring(S.ItemModelData.Source)() }
	script = S.ItemModels
	require = function(m) return modules[m and m.Name or "none"] or {} end
	local IM = loadstring(S.ItemModels.Source)()
	for _, ore in CONFIG.OreOrder do
		assert(IM.nameFor({ id = "Ore_" .. ore }) == "Lump" .. ore, ore)
		assert(not CONFIG.Ores[ore].gem or IM.nameFor({ id = "Gem_" .. ore }) == "Cut" .. ore, ore)
	end
	for id, m in CONFIG.Materials do if m.gem ~= true and id ~= "Obsidian" then
		if IM.nameFor({ id = "Bar_" .. id }) ~= "Bar" .. id then print("no own bar:", id) end
	end end
	local text = S.AdminServer.Source
	local a, b = string.find(text, "-- [Workplaces] every ore vein", 1, true), string.find(text, "local function loreEntities()", 1, true)
	require = function() return world_of end
	local WM = loadstring(SSS:FindFirstChild("WorkplaceModels").Source)()
	require = function() return WM end
	local list = loadstring("local craftConfig = ... " .. string.sub(text, a, b - 1) .. " return workplaceEntities()")(function() return CONFIG end)
	print("F2 menu:", #list, "veins and props")
	assert(#list == 20 + 14, #list)
end
run(UNDO)
for n, m in S do assert(m.Source == LIVE[n], n .. ": undo is not exact") end
run(UNDO)
S.CraftServer.Source = "nothing here"
local before = S.CraftWorld.Source
run(INSTALL)
assert(S.CraftWorld.Source == before, "when one script does not fit, none may change")
do -- the light pictures, once they have been uploaded
	for n in S do S[n].Source = LIVE[n] end
	Content = { fromAssetId = function(id) return "content " .. id end }
	run((string.gsub(string.gsub(INSTALL, "VeinRuby = 0", "VeinRuby = 77"), "CRACK_LIGHT = 0", "CRACK_LIGHT = 78")))
	local store = dm:GetService("ServerStorage"):FindFirstChild("WorkplaceMeshes")
	for name, want in { VeinRuby = "content 77", VeinRuby_A = "content 77", VeinRuby_Broken = "content 77", VeinRuby_Crack = "content 78", VeinIron_Reach = "content 78" } do
		assert(store:FindFirstChild(name):FindFirstChildOfClass("SurfaceAppearance").EmissiveMaskContent == want, name)
	end
	for _, name in { "VeinRuby_Glow", "VeinIron", "VeinCopperWall" } do assert(store:FindFirstChild(name):FindFirstChildOfClass("SurfaceAppearance").EmissiveMaskContent == nil, name) end
end
print("ok")
'''
config = (Path(scripts) / "ReplicatedStorage.Craft.CraftConfig.lua").read_text()
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(re.sub(r"^--!strict", "", Path(shim).read_text()) + "\nlocal LIVE = {" + ", ".join(f"{n} = {quote7(t)}" for n, t in live.items()) + "}\n"
            + f"local INSTALL = {quote7((ROOT / 'install/install_workplaces.lua').read_text())}\nlocal UNDO = {quote7((ROOT / 'install/undo_workplaces.lua').read_text())}\nlocal SIZES = {{{size_rows}}}\n"
            + "local CONFIG\n" + stand_ins + TEST.replace('round("plain look:")', f"CONFIG = assert(loadstring({quote7(config)}))()\nround(\"plain look:\")"))
sys.exit(subprocess.call([luau, f.name]))
