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
		Ambient = Color3.fromRGB(146, 169, 179), Exposure = 0.5, Shine = 0.12, -- seen in the game: enough to find your feet; the lamps do the rest
		Mist = Color3.fromRGB(24, 38, 45), FogEnd = 3000, Curtain = 3100, Lid = -1500, Floor = -3000, -- Curtain: how far off the mist closes the view
		Water = Color3.fromRGB(36, 58, 66), Far = Color3.fromRGB(30, 44, 50),
	},
	Core = { -- the hall of the core, 3,400 under the sea: its own light, and all of it stays loaded for whoever is in it
		Island = "CoreHall", Top = -4100, Sea = -6400,
		Look = {
			Ambient = Color3.fromRGB(195, 156, 122), Exposure = 0.55, Shine = 0.1,
			Mist = Color3.fromRGB(70, 42, 24), FogEnd = 9000, Curtain = 8900, Lid = -3250, Floor = -6400,
			Water = Color3.fromRGB(56, 37, 25),
		},
	},
	Rise = { Island = "BreathingWater", Depth = 150, Moves = 60, UpFor = 360, DownFor = 1980 }, -- the back: up every 40 minutes, for six
	Roof = {
		Height = -1560, -- the plane of the stars
		Tile = 2000, Reach = 2, -- one mesh covers this square; so many squares in each direction
		TeethEvery = 1400, TeethReach = 4, TeethChance = 0.45, -- hanging rock: one in each square of this size, where chance allows
		KeepFree = 1100, -- none this near an island's middle
		Cold = Color3.fromRGB(150, 190, 215), Warm = Color3.fromRGB(255, 190, 120), Rock = Color3.fromRGB(16, 21, 24),
	},
	Calls = { -- rows of the F2 menu that are no island
		{ op = "back", title = "The One Who Breathes", text = "BACK UP OR DOWN, TAKES A MINUTE", button = "Move" },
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
		{ name = "BellColumn", title = "The Bell Column", arrive = Vector3.new(-1730.0, -2995.0, -6056.0), look = Vector3.new(-1727.0, -2994.8, -6068.0) },
		{ name = "BreathingWater", title = "The Breathing Water", arrive = Vector3.new(-13808.0, -2970.8, 3780.0), look = Vector3.new(-13824.0, -2969.0, 3798.0) },
		{ name = "LowRoof", title = "The Low Roof", arrive = Vector3.new(-9796.0, -2955.7, -4998.5), look = Vector3.new(-9797.0, -2955.7, -5004.0) },
		{ name = "LampField", title = "The Lamp Field", arrive = Vector3.new(3620.0, -2998.0, -2942.0), look = Vector3.new(3623.0, -2997.4, -2956.0) },
		{ name = "Upright", title = "The Upright", arrive = Vector3.new(-2102.0, -2994.0, -880.0), look = Vector3.new(-2116.0, -2989.0, -898.0) },
		{ name = "GiantsTools", title = "The Giant's Tools", arrive = Vector3.new(-4046.0, -2997.5, 1222.0), look = Vector3.new(-4034.0, -2996.4, 1210.0) },
		{ name = "PaleBanks", title = "The Pale Banks", arrive = Vector3.new(-5740.0, -2998.6, -2434.0), look = Vector3.new(-5732.0, -2997.6, -2460.0) },
		{ name = "DriftLine", title = "The Drift Line", arrive = Vector3.new(4885.0, -2998.9, 2645.0), look = Vector3.new(4922.0, -2998.9, 2631.0) },
		{ name = "CoreHall", title = "The Core's Hall", arrive = Vector3.new(7450.0, -6400.0, 3460.0), look = Vector3.new(9770.0, -6400.0, 2260.0), sea = -6400 }, -- no landing: one stands on a raft and looks
	},
}
]==] },
	{ "ReplicatedStorage", "BelowRoof", "ModuleScript", [==[
--!strict
-- Purpose: the roof of the sea under the continent: stars and hanging rock round the camera, real distance, no loop of their own.
-- Dependencies: ReplicatedStorage.Below (.Roof), ReplicatedStorage.BelowRoofMeshes (StarsColdA/B, StarsWarmA/B, ToothA/B/C).
-- Public: BelowRoof.show(at: Vector3) keeps the roof round this point (call it as often as you like), BelowRoof.hide().
local RS = game:GetService("ReplicatedStorage")
local Below = require(RS:WaitForChild("Below")) :: any

local ROOF = Below.Roof or {
	Height = -1560, -- the plane of the stars
	Tile = 2000, -- one mesh covers this square
	Reach = 2, -- tiles in each direction: 5 by 5
	TeethEvery = 1400, -- one hanging mass in each square of this size, where chance allows
	TeethReach = 4,
	TeethChance = 0.45,
	KeepFree = 1100, -- no hanging mass this near an island's middle
	Cold = Color3.fromRGB(150, 190, 215),
	Warm = Color3.fromRGB(255, 190, 120),
	Rock = Color3.fromRGB(16, 21, 24),
}

local BelowRoof = {}
local folder: Folder? = nil
local free: { [string]: { BasePart } } = {}
local used: { [string]: { name: string, part: BasePart } } = {}
local lastCell: string? = nil

local function chance(a: number, b: number, salt: number): number
	return Random.new((a * 73856093 + b * 19349663 + salt * 83492791) % 2147483647):NextNumber()
end

local function take(name: string): BasePart?
	local pool = free[name]
	if pool and #pool > 0 then return table.remove(pool) end
	local meshes = RS:FindFirstChild("BelowRoofMeshes")
	local source = meshes and meshes:FindFirstChild(name)
	if not source then return nil end
	local part = source:Clone() :: BasePart
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	local star = string.sub(name, 1, 5) == "Stars"
	part.Material = star and Enum.Material.Neon or Enum.Material.Slate
	part.Color = if not star then ROOF.Rock elseif string.find(name, "Cold") then ROOF.Cold else ROOF.Warm
	return part
end

local function place(wanted: { [string]: boolean }, key: string, name: string, cf: CFrame)
	wanted[key] = true
	if used[key] then return end
	local part = take(name)
	if not part then return end
	part.CFrame = cf
	part.Parent = folder
	used[key] = { name = name, part = part }
end

local function clearOfIslands(x: number, z: number): boolean
	for _, island in Below.Islands do
		local d = Vector3.new(x - island.arrive.X, 0, z - island.arrive.Z)
		if d.Magnitude < ROOF.KeepFree then return false end
	end
	return true
end

function BelowRoof.show(at: Vector3)
	local cx, cz = math.round(at.X / ROOF.Tile), math.round(at.Z / ROOF.Tile)
	local tx, tz = math.round(at.X / ROOF.TeethEvery), math.round(at.Z / ROOF.TeethEvery)
	local cell = `{cx},{cz},{tx},{tz}`
	if cell == lastCell then return end -- nothing to do until the next square
	lastCell = cell
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "BelowRoof"
		f.Parent = workspace
		folder = f
	end
	local wanted: { [string]: boolean } = {}
	for i = cx - ROOF.Reach, cx + ROOF.Reach do
		for j = cz - ROOF.Reach, cz + ROOF.Reach do
			local kind = if chance(i, j, 1) < 0.5 then "A" else "B"
			local turn = CFrame.Angles(0, math.floor(chance(i, j, 2) * 4) * math.pi / 2, 0)
			local cf = CFrame.new(i * ROOF.Tile, ROOF.Height, j * ROOF.Tile) * turn
			place(wanted, `c{i},{j}`, "StarsCold" .. kind, cf)
			place(wanted, `w{i},{j}`, "StarsWarm" .. kind, cf)
		end
	end
	for i = tx - ROOF.TeethReach, tx + ROOF.TeethReach do
		for j = tz - ROOF.TeethReach, tz + ROOF.TeethReach do
			if chance(i, j, 3) > ROOF.TeethChance then continue end
			local x = (i + chance(i, j, 4) - 0.5) * ROOF.TeethEvery
			local z = (j + chance(i, j, 5) - 0.5) * ROOF.TeethEvery
			if not clearOfIslands(x, z) then continue end
			local name = ({ "ToothA", "ToothB", "ToothC" })[1 + math.floor(chance(i, j, 6) * 3)]
			local part = RS:FindFirstChild("BelowRoofMeshes") and RS.BelowRoofMeshes:FindFirstChild(name)
			local half = if part then (part :: BasePart).Size.Y / 2 else 0
			place(wanted, `t{i},{j}`, name, CFrame.new(x, ROOF.Height + 80 - half, z) * CFrame.Angles(0, chance(i, j, 7) * 6.28, 0))
		end
	end
	for key, u in used do
		if not wanted[key] then
			u.part.Parent = nil
			free[u.name] = free[u.name] or {}
			table.insert(free[u.name], u.part)
			used[key] = nil
		end
	end
end

function BelowRoof.hide()
	for _, u in used do u.part:Destroy() end
	for _, pool in free do
		for _, part in pool do part:Destroy() end
	end
	table.clear(used)
	table.clear(free)
	lastCell = nil
	if folder then folder:Destroy() end
	folder = nil
end

return BelowRoof
]==] },
	{ "ServerScriptService", "BelowServer", "Script", [==[
-- Purpose: the way down for testing, and nobody falls out of the world. Dependencies: ReplicatedStorage.Below.
-- Public: ServerStorage.BelowAdmin:Invoke("go", player, islandName) / ("up", player) / ("back", player) -> { ok, msg }.
-- The character attribute "Below" marks who may be under the continent; the ways down set it when they exist.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Below = require(RS:WaitForChild("Below"))
local from: { [Player]: CFrame } = {}

-- the back of the One Who Breathes: one welded body on one anchored root; only the root moves, the sea stays where it is
local RISE = Below.Rise
local rising: Model? = nil
local up, nextAt = true, 0
local function moveBack(toUp: boolean)
	local body = rising
	local root = body and body.PrimaryPart
	if not body or not root then return end
	up, nextAt = toUp, os.clock() + RISE.Moves + (toUp and RISE.UpFor or RISE.DownFor)
	body:SetAttribute("Up", toUp)
	local home = body:GetAttribute("Home") :: CFrame
	TweenService:Create(root, TweenInfo.new(RISE.Moves, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = toUp and home or home - Vector3.new(0, RISE.Depth, 0) }):Play()
end
do
	local all = workspace:FindFirstChild("Below")
	local isle = all and all:FindFirstChild("Below_" .. RISE.Island)
	rising = isle and isle:FindFirstChild("Rising") :: Model?
	local root = rising and rising.PrimaryPart
	if rising and root then
		rising:SetAttribute("Home", root.CFrame)
		rising:SetAttribute("Up", true)
		nextAt = os.clock() + RISE.UpFor -- it lies above the water when the world begins
	end
end

-- the core's hall is wider than what is loaded round a player: whoever is in it gets all of it, and gives it back on leaving
local inHall: { [Player]: boolean } = {}
local function hall(player: Player, inside: boolean)
	if (inHall[player] or false) == inside then return end
	local all = workspace:FindFirstChild("Below")
	local model = all and all:FindFirstChild("Below_" .. Below.Core.Island)
	if not model or not model:IsA("Model") then return end
	inHall[player] = inside or nil
	if inside then model:AddPersistentPlayer(player) else model:RemovePersistentPlayer(player) end
end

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
				if name == Below.Core.Island then hall(player, true) end
				put(player, char, CFrame.lookAt(place.arrive + Vector3.new(0, 5, 0), Vector3.new(place.look.X, place.arrive.Y + 5, place.look.Z)))
				return { ok = true, msg = place.title }
			end
		end
	elseif op == "back" then
		if not rising then return { ok = false, msg = "The Breathing Water is not in this file yet." } end
		moveBack(not up)
		return { ok = true, msg = up and "The back rises" or "The back goes down" }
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
Players.PlayerRemoving:Connect(function(player) from[player], inHall[player] = nil, nil end)

while task.wait(0.5) do
	if rising and os.clock() > nextAt then moveBack(not up) end
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then hall(player, root.Position.Y < Below.Core.Top) end
		if root and root.Position.Y < Below.FallAt then
			local name = char:GetAttribute("Below")
			if not name then -- fell through the ground above: what the engine did at this height before
				local human = char:FindFirstChildOfClass("Humanoid")
				if human and human.Health > 0 then human.Health = 0 end
			elseif root.Position.Y < (inHall[player] and Below.Core.Sea or Below.Sea) - 60 then -- past the sea's floor: back to the nearest landing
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
-- Dependencies: ReplicatedStorage.Below, BelowRoof (optional, the roof of stars), Sea (optional), HorizonRing (optional), CraftClient's cave light (attribute InCave).
-- Public: none; the player attribute "UnderSea" is true while the camera is below Below.Top.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Below = require(RS:WaitForChild("Below"))
local player = Players.LocalPlayer
local LOOK = Below.Look -- or the light of the core's hall
local roofModule = RS:FindFirstChild("BelowRoof")
local okRoof, Roof = pcall(function() return roofModule and require(roofModule) end)
if not okRoof then Roof = nil end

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
	-- without a sun the Atmosphere is black: down here plain fog of one colour is the mist
	hide(Lighting:FindFirstChildOfClass("Atmosphere"), "Parent", nil)
	for _, e in Lighting:GetChildren() do -- the day's contrast crushes the few dark tones there are down here
		if e:IsA("ColorCorrectionEffect") and e.Contrast > 0 then hide(e, "Contrast", 0) end
	end
	Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = 0, LOOK.FogEnd, LOOK.Mist
end

-- a ring of plain walls where the fog is whole, a lid over the stars and a floor where the water is not loaded any more:
-- they take the fog's colour, so no sky and no far ground shows behind it
local curtain: Folder? = nil
local hung = Vector3.zero
local function hang(at: Vector3?)
	if not at or not LOOK.Curtain then
		if curtain then curtain:Destroy() curtain = nil end
		return
	end
	local fresh = curtain == nil
	if not fresh and ((at - hung) * Vector3.new(1, 0, 1)).Magnitude < 60 then return end
	hung = at
	local folder = curtain or Instance.new("Folder")
	-- no part may be longer than 2,048: as many walls, in as many rows, as the distance asks for
	local n = math.max(12, math.ceil(math.pi / math.atan(1000 / LOOK.Curtain)))
	local rows = math.ceil((LOOK.Lid - LOOK.Floor + 100) / 2000)
	local tall = (LOOK.Lid - LOOK.Floor + 100) / rows
	for i = 1, n do
		for row = 1, rows do
			local name = `{i},{row}`
			local wall = folder:FindFirstChild(name) :: Part?
			if not wall then
				local w = Instance.new("Part")
				w.Name, w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = name, true, false, false, false, false
				w.Material, w.Color = Enum.Material.SmoothPlastic, Color3.new(0, 0, 0)
				w.Size = Vector3.new(2 * LOOK.Curtain * math.tan(math.pi / n) + 4, tall, 2)
				w.Parent = folder
				wall = w
			end
			(wall :: Part).CFrame = CFrame.new(at.X, LOOK.Floor - 50 + (row - 0.5) * tall, at.Z) * CFrame.Angles(0, i * 2 * math.pi / n, 0) * CFrame.new(0, 0, -LOOK.Curtain)
		end
	end
	local function sheet(name: string, size: number, x: number, y: number, z: number, colour: Color3, thick: number)
		local p = folder:FindFirstChild(name) :: Part?
		if not p then
			local q = Instance.new("Part")
			q.Name, q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch, q.CastShadow = name, true, false, false, false, false
			q.Material, q.Color, q.Size = Enum.Material.SmoothPlastic, colour, Vector3.new(size, thick, size)
			q.Parent = folder
			p = q
		end
		(p :: Part).CFrame = CFrame.new(at.X + x, y, at.Z + z)
	end
	local wide = math.ceil(LOOK.Curtain / 2048)
	for i = -wide, wide - 1 do
		for j = -wide, wide - 1 do sheet(`lid{i},{j}`, 2048, i * 2048 + 1024, LOOK.Lid - 5, j * 2048 + 1024, Color3.new(0, 0, 0), 2) end
	end
	for i = -4, LOOK.Far and 3 or -5 do
		for j = -4, 3 do
			local x, z = i * 1024 + 512, j * 1024 + 512
			-- near by it lies deep, under the bed of the water that is there; far off just under the surface
			sheet(`floor{i},{j}`, 1024, x, LOOK.Floor - (if math.sqrt(x * x + z * z) > 1400 then 66 else 120), z, LOOK.Far, 120)
		end
	end
	folder.Name, folder.Parent = "BelowCurtain", workspace
	curtain = folder
end

local function waters()
	local terrain = workspace.Terrain
	terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = LOOK.Water, 0.1, 0.5
	terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.12, 6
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
	was.fog = { Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor }
	waters()
	hide(terrain:FindFirstChildOfClass("Clouds"), "Enabled", false)
	hide(workspace:FindFirstChild("ClientClouds"), "Parent", nil)
	hide(workspace:FindFirstChild("ClientMist"), "Parent", nil)
	hide(workspace:FindFirstChild("ClientMistSheets"), "Parent", nil)
	hide(workspace:FindFirstChild("ClientWeather"), "Parent", nil) -- no rain under the ground
	local gui = player:FindFirstChildOfClass("PlayerGui")
	hide(gui and gui:FindFirstChild(Below.SkyGui), "Enabled", false)
	local far = ring()
	if far then pcall(far.stop) was.ring = far end
	task.defer(look) -- after the cave light has been set
end

local function leave()
	under = false
	if Roof then Roof.hide() end
	hang(nil)
	if was.fog then Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = was.fog[1], was.fog[2], was.fog[3] end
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
	local core = down and camera.CFrame.Position.Y < Below.Core.Top
	local want = core and Below.Core.Look or Below.Look
	if want ~= LOOK then
		LOOK = want
		hang(nil)
		if under and down then look() waters() end
		if core and Roof then Roof.hide() end
	end
	if down ~= under then
		if down then enter() else leave() end
	elseif under and (Lighting.Brightness ~= 0 or Lighting:FindFirstChildOfClass("Atmosphere")) then
		look() -- something wrote the light of the day again
	end
	if under and camera then hang(camera.CFrame.Position) end
	if under and Roof and camera and not core then Roof.show(camera.CFrame.Position) end -- works only when the camera enters another square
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
			for i, extra in ipairs(below.Calls or {}) do
				row(bl, extra.title, nil, extra.text, { { text = extra.button, onClick = function() call("Below", extra.op) end } }, 100 + i)
			end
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
