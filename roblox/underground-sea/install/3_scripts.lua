-- Elysium, the underground sea: darkness, travel rows, nobody falls out of the world. Built by /underground-sea/studio-turn/src/gen.py. Edit mode, after the islands; safe to run again.
-- Undo: _G.BelowUndo = true, then run again: every changed script gets its old text back.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do node = node and (node == game and game:GetService(part) or node:FindFirstChild(part)) end
	return node
end
local NEW = {
	{ "ReplicatedStorage", "Below", "ModuleScript", [==[
-- Purpose: the places and the light of the sea under the continent (static data).
-- Dependencies: none. Public: .Sea, .Top, .FallAt, .Islands, .Look, .SkyGui. A new island goes into Islands and appears in the F2 menu by itself.
return {
	Sea = -3000, -- height of its water
	Top = -1500, -- a camera below this is under the continent
	FallAt = -500, -- the height where the engine took fallen bodies before
	SkyGui = "SkyBodies", -- the suns and the moon are drawn on this ScreenGui
	Look = {
		Ambient = Color3.fromRGB(20, 29, 34), Exposure = 0.15, Shine = 0.12, -- enough to find your feet; the lamps do the rest
		Density = 0.38, Haze = 1.6, Mist = Color3.fromRGB(30, 48, 57), MistFar = Color3.fromRGB(10, 17, 21),
		Water = Color3.fromRGB(9, 18, 22),
	},
	Islands = {
		{ name = "RopeHarbour", title = "Rope Harbour", arrive = Vector3.new(-12590.0, -2992.0, -2369.4), look = Vector3.new(-12570.2, -2992.0, -2374.9) },
		{ name = "HalfwayRock", title = "Halfway Rock", arrive = Vector3.new(948.0, -2995.6, -2463.0), look = Vector3.new(980.0, -2993.0, -2467.0) },
		{ name = "HearthSpur", title = "Hearth Spur", arrive = Vector3.new(-6030.0, -2995.8, 4190.0), look = Vector3.new(-6028.8, -2995.3, 4185.0) },
		{ name = "Spine", title = "The Spine", arrive = Vector3.new(-8427.7, -2995.0, 2116.6), look = Vector3.new(-8426.5, -2995.0, 2096.7) },
		{ name = "QuietIsle", title = "Quiet Isle", arrive = Vector3.new(-7456.0, -2997.4, -4980.0), look = Vector3.new(-7464.0, -2994.0, -5012.0) },
		{ name = "FallsIsle", title = "Falls' Isle", arrive = Vector3.new(5578.0, -2995.6, -982.0), look = Vector3.new(5630.0, -2995.4, -986.0) },
		{ name = "Tether", title = "The Tether", arrive = Vector3.new(7746.8, -2995.1, -2797.8), look = Vector3.new(7717.5, -2993.1, -2818.7) },
		{ name = "Coil", title = "The Coil", arrive = Vector3.new(13128.0, -2995.0, -410.0), look = Vector3.new(13050.0, -2995.0, -304.0) },
		{ name = "BurningShore", title = "Burning Shore", arrive = Vector3.new(10534.0, -2995.6, -5360.0), look = Vector3.new(10534.0, -2995.4, -5432.0) },
		{ name = "LongWall", title = "Long Wall's gap", arrive = Vector3.new(10077.4, -2995.0, 3372.6), look = Vector3.new(10060.1, -2995.0, 3370.8) },
	},
}
]==] },
	{ "ServerScriptService", "BelowServer", "Script", [==[
-- Purpose: the way down for testing, and nobody falls out of the world. Dependencies: ReplicatedStorage.Below.
-- Public: ServerStorage.BelowAdmin:Invoke("go", player, islandName) / ("up", player) -> { ok, msg }.
-- The character attribute "Below" marks who may be under the continent; the ways down set it when they exist.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Below = require(RS:WaitForChild("Below"))
local from: { [Player]: CFrame } = {}

local function put(player: Player, char: Model, at: CFrame)
	pcall(function() player:RequestStreamAroundAsync(at.Position, 10) end) -- the island first, then the player
	if char.Parent and player.Character == char then char:PivotTo(at) end
end

local hook = ServerStorage:FindFirstChild("BelowAdmin") or Instance.new("BindableFunction")
hook.Name, hook.Parent = "BelowAdmin", ServerStorage
hook.OnInvoke = function(op, player, name)
	local char = player and player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return { ok = false, msg = "No character." } end
	if op == "go" then
		for _, place in Below.Islands do
			if place.name == name then
				if not (workspace:FindFirstChild("Below") and workspace.Below:FindFirstChild("Below_" .. name)) then
					return { ok = false, msg = place.title .. " is not in this file yet." }
				end
				if not char:GetAttribute("Below") then from[player] = char:GetPivot() end
				char:SetAttribute("Below", name)
				put(player, char, CFrame.lookAt(place.arrive + Vector3.new(0, 5, 0), Vector3.new(place.look.X, place.arrive.Y + 5, place.look.Z)))
				return { ok = true, msg = place.title }
			end
		end
	elseif op == "up" then
		if not from[player] then return { ok = false, msg = "You are not below." } end
		local at = from[player]
		from[player] = nil
		put(player, char, at + Vector3.new(0, 3, 0))
		char:SetAttribute("Below", nil)
		return { ok = true, msg = "Back above ground" }
	end
	return { ok = false, msg = "Unknown." }
end
Players.PlayerRemoving:Connect(function(player) from[player] = nil end)

while task.wait(0.5) do
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root.Position.Y < Below.FallAt then
			local name = char:GetAttribute("Below")
			if not name then -- fell through the ground above: what the engine did at this height before
				local human = char:FindFirstChildOfClass("Humanoid")
				if human and human.Health > 0 then human.Health = 0 end
			elseif root.Position.Y < Below.Sea - 60 then -- past the sea's floor: back to the nearest landing
				local best, far = nil, math.huge
				for _, place in Below.Islands do
					local d = (place.arrive - root.Position).Magnitude
					if d < far then best, far = place, d end
				end
				root.AssemblyLinearVelocity = Vector3.zero
				if best then put(player, char, CFrame.new(best.arrive + Vector3.new(0, 5, 0))) end
			end
		end
	end
end
]==] },
	{ "StarterPlayer.StarterPlayerScripts", "BelowClient", "LocalScript", [==[
-- Purpose: under the continent it is dark: no sky, no weather, no open sea; the lamps carry the picture.
-- Dependencies: ReplicatedStorage.Below, Sea (optional), HorizonRing (optional), CraftClient's cave light (attribute InCave).
-- Public: none; the player attribute "UnderSea" is true while the camera is below Below.Top.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Below = require(RS:WaitForChild("Below"))
local player = Players.LocalPlayer
local LOOK = Below.Look

local under = false
local was: { [string]: any } = {}
local hidden: { { any } } = {}

-- the open sea has no height in its questions: below the ground it covers nothing
local sea = RS:FindFirstChild("Sea")
if sea then
	local ok, Sea = pcall(require, sea)
	if ok and type(Sea) == "table" and type(Sea.covers) == "function" and not table.isfrozen(Sea) then
		local covers = Sea.covers
		Sea.covers = function(...)
			return not under and covers(...)
		end
	end
end

local function ring(): any
	local m = RS:FindFirstChild("HorizonRing", true)
	local ok, r = pcall(function() return m and require(m) end)
	return ok and r or nil
end

local function hide(inst: Instance?, key: string, value: any)
	if not inst then return end
	table.insert(hidden, { inst, key, (inst :: any)[key] })
	local _ = pcall(function() (inst :: any)[key] = value end)
end

local function look()
	Lighting.Ambient, Lighting.OutdoorAmbient = LOOK.Ambient, LOOK.Ambient
	Lighting.Brightness, Lighting.ExposureCompensation = 0, LOOK.Exposure
	Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0, LOOK.Shine
	Lighting.ClockTime = 0
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Density, air.Haze, air.Glare, air.Offset = LOOK.Density, LOOK.Haze, 0, 0
		air.Color, air.Decay = LOOK.Mist, LOOK.MistFar
	end
end

local function enter()
	under = true
	player:SetAttribute("UnderSea", true)
	if player:GetAttribute("InCave") == nil then
		was.cave = true
		player:SetAttribute("InCave", true) -- the cave light, the weather's rest and the hidden sea are there already
	end
	local terrain = workspace.Terrain
	was.water = { terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize, terrain.WaterWaveSpeed }
	terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = LOOK.Water, 0.1, 0.35
	terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.12, 6
	hide(terrain:FindFirstChildOfClass("Clouds"), "Enabled", false)
	hide(workspace:FindFirstChild("ClientClouds"), "Parent", nil)
	hide(workspace:FindFirstChild("ClientMist"), "Parent", nil)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	hide(gui and gui:FindFirstChild(Below.SkyGui), "Enabled", false)
	local far = ring()
	if far then pcall(far.stop) was.ring = far end
	task.defer(look) -- after the cave light has been set
end

local function leave()
	under = false
	player:SetAttribute("UnderSea", nil)
	for i = #hidden, 1, -1 do
		local h = hidden[i]
		pcall(function() h[1][h[2]] = h[3] end)
	end
	table.clear(hidden)
	if was.water then
		local terrain, w = workspace.Terrain, was.water
		terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize, terrain.WaterWaveSpeed = w[1], w[2], w[3], w[4], w[5]
	end
	if was.ring then pcall(was.ring.start) end
	if was.cave then player:SetAttribute("InCave", nil) end
	table.clear(was)
end

while task.wait(0.25) do -- four looks a second, no work between them
	local camera = workspace.CurrentCamera
	local down = camera ~= nil and camera.CFrame.Position.Y < Below.Top
	if down ~= under then
		if down then enter() else leave() end
	elseif under and Lighting.Brightness ~= 0 then
		look() -- something wrote the light of the day again
	end
end
]==] },
}
local PATCHES = {
	{ "ServerScriptService.DiveService", "if not d.human.Sit and p.Y < SeaConfig.Look.Reach and Sea.covers(p.X, p.Z) then",
		"if not d.human.Sit and p.Y > -1500 and p.Y < SeaConfig.Look.Reach and Sea.covers(p.X, p.Z) then -- [ElysiumBelow] under the continent this sea ends" },
	{ "ServerScriptService.AdminServer", "-- Test hook: ServerStorage.AdminDebug", [==[
-- [ElysiumBelow] to the islands of the underground sea and back
handlers.Below = function(player, op, name)
	local hook = ServerStorage:FindFirstChild("BelowAdmin")
	if not hook then return { ok = false, msg = "The underground sea is not installed." } end
	return hook:Invoke(op, player, name)
end -- [ElysiumBelow] end

-- Test hook: ServerStorage.AdminDebug]==] },
	{ "StarterPlayer.StarterPlayerScripts.AdminClient", "\tend -- [ElysiumLore] end\n", [==[
	end -- [ElysiumLore] end
	do -- [ElysiumBelow] every island of ReplicatedStorage.Below is listed here by itself
		local set = game:GetService("ReplicatedStorage"):FindFirstChild("Below")
		local okBelow, below = pcall(function() return require(set) end)
		if okBelow and below then
			local bt = addTab("Below", 12)
			local bl = scroller(bt, { Size = UDim2.fromScale(1, 1) })
			row(bl, "Back above ground", nil, "WHERE YOU STOOD BEFORE", { { text = "Up", variant = "primary", onClick = function() call("Below", "up") end } }, 1)
			for i, place in ipairs(below.Islands) do
				row(bl, place.title, nil, "ISLAND OF THE UNDERGROUND SEA", { { text = "Go", onClick = function() call("Below", "go", place.name) end } }, 1 + i)
			end
		end
	end -- [ElysiumBelow] end
]==] },
}
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local backup = ServerStorage:FindFirstChild("BelowBackup")
if undo then
	assert(backup, "no BelowBackup, nothing to undo")
	for _, p in PATCHES do
		local s, old = find(p[1]), backup:FindFirstChild(p[1])
		if s and old then
			local at = string.find(s.Source, p[3], 1, true) -- only our own lines go: later changes of other threads stay
			if at then s.Source = s.Source:sub(1, at - 1) .. p[2] .. s.Source:sub(at + #p[3]) log("restored " .. p[1]) else log("NOT restored, changed since: " .. p[1]) end
		end
	end
	for _, n in NEW do local s = find(n[1] .. "." .. n[2]) if s then s.Parent = nil end end
	workspace.FallenPartsDestroyHeight = backup:GetAttribute("FallHeight") or -500
	backup.Parent = nil
	return done("Scripts")
end
-- 1. every anchor first; one missing stops everything before a letter is changed
local plan = {}
for _, p in PATCHES do
	local s = find(p[1])
	assert(s, "missing script " .. p[1])
	local src = s.Source:gsub("\r\n", "\n")
	if string.find(src, p[3], 1, true) then log("already patched: " .. p[1])
	else
		local at = string.find(src, p[2], 1, true)
		assert(at, "anchor not found in " .. p[1])
		assert(not string.find(src, p[2], at + 1, true), "anchor twice in " .. p[1])
		table.insert(plan, { s, src:sub(1, at - 1) .. p[3] .. src:sub(at + #p[2]), p[1] })
	end
end
-- 2. keep what was
if not backup then
	backup = Instance.new("Folder")
	backup.Name, backup.Parent = "BelowBackup", ServerStorage
	backup:SetAttribute("FallHeight", workspace.FallenPartsDestroyHeight)
end
for _, p in plan do
	if not backup:FindFirstChild(p[3]) then
		local copy = p[1]:Clone()
		copy.Name = p[3]
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. write
for _, n in NEW do
	local parent = find(n[1])
	local s = parent:FindFirstChild(n[2])
	if not s then s = Instance.new(n[3]) s.Name = n[2] s.Parent = parent end
	s.Source = n[4]
	log("wrote " .. n[1] .. "." .. n[2])
end
for _, p in plan do p[1].Source = p[2] log("patched " .. p[3]) end
workspace.FallenPartsDestroyHeight = -9000
log("FallenPartsDestroyHeight is " .. workspace.FallenPartsDestroyHeight)
return done("Scripts")
