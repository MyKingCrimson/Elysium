-- Elysium: the Amethyst Cave's new mouth, a broken geode (2 January 2027). Studio, Edit mode, playtest file, after cave_doors_2.lua. Safe to run again.
-- Made by roblox/mines/build_geode.py. The person approved look and upload on 2 January 2027.
-- Before: 1. import AmethystMouth.glb (scale 1, "Import only as a model") and put the model AmethystMouth into ServerStorage.MineImport.
--         2. upload crystal.png, crystal-light.png and rind.png and write their numbers into PICTURES.
-- 1 The old rock with its 1,725 unseen wedges goes to ServerStorage.GeodeUndo. 2 The geode stands in its place. 3 Crystals glow round whoever walks in (GeodeGlow).
-- 4 F2 Travel sets one down where the whole geode is in view.
-- First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local PICTURES = { crystal = 0, light = 0, rind = 0 } -- the three uploaded pictures
local NEON = false -- true if the crystals stay dark in Play: small Neon facets glow instead. Also live: workspace:SetAttribute("CaveGlowNeon", true)
local AT = Vector3.new(-5150, 207, 4752)
local PIECES = { -- name in the file, surface, place, size, solid
	{ "Rock_shell_01", "Rock", -22.964, 7.441, 27.021, 25.21, 30.93, 18.84, true },
	{ "Rock_shell_02", "Rock", -23.172, 29.132, 18.541, 24.78, 15.26, 28.29, true },
	{ "Rock_shell_03", "Rock", -0.693, 13.961, 20.308, 23.43, 43.93, 32.25, true },
	{ "Rock_shell_04", "Rock", -22.451, 7.513, -27.049, 26.08, 31.06, 19.32, true },
	{ "Rock_shell_05", "Rock", -22.716, 28.688, -13.336, 24.36, 16.15, 39.12, true },
	{ "Rock_shell_06", "Rock", 0.824, 4.398, -24.006, 28.94, 24.81, 24.85, true },
	{ "Rock_shell_07", "Rock", -1.716, 25.721, -14.496, 21.79, 21.73, 41.79, true },
	{ "In_hollow_01", "In", -24.126, 9.653, 12.672, 25.25, 35.37, 25.39, true },
	{ "In_hollow_02", "In", -1.714, 9.653, 12.442, 26.3, 35.37, 25.68, true },
	{ "In_hollow_03", "In", -23.754, 9.666, -11.458, 24.09, 35.38, 27.76, true },
	{ "In_hollow_04", "In", -1.212, 9.665, -11.458, 27.3, 35.38, 27.76, true },
	{ "Rind_01", "Rind", 4.265, 10.843, 15.598, 16.34, 37.69, 23.87, true },
	{ "Rind_02", "Rind", 5.672, 11.668, -11.043, 19.24, 39.34, 32.32, true },
	{ "Rock_ledge_01", "Rock", -23.199, 51.748, 67.288, 37.68, 50.55, 49.49, true },
	{ "Rock_ledge_02", "Rock", -29.937, 83.639, 67.843, 46.8, 16.79, 48.33, true },
	{ "Rock_ledge_03", "Rock", 8.374, 52.685, 67.774, 35.34, 49.07, 48.47, true },
	{ "Rock_ledge_04", "Rock", 0.942, 24.106, 40.083, 50.17, 31.54, 13.79, true },
	{ "Rock_ledge_05", "Rock", -3.622, 18.743, 8.317, 59.25, 43.49, 55.8, true },
	{ "Rock_ledge_06", "Rock", -9.205, 64.845, 32.566, 55.62, 54.38, 28.83, true },
	{ "Rock_ledge_07", "Rock", -36.098, 64.527, 1.015, 14.51, 54.97, 42.8, true },
	{ "Rock_ledge_08", "Rock", -33.062, 45.797, -35.3, 14.43, 45.1, 45.6, true },
	{ "Rock_ledge_09", "Rock", -50.782, 79.818, -34.697, 27.02, 24.39, 46.03, true },
	{ "Rock_ledge_10", "Rock", -55.219, 68.305, -73.336, 57.72, 47.42, 39.6, true },
	{ "Rock_ledge_11", "Rock", -1.13, 22.282, -39.384, 54.3, 50.56, 44.74, true },
	{ "Rock_ledge_12", "Rock", -0.58, 12.62, -74.944, 29.13, 31.26, 36.14, true },
	{ "Rock_ledge_13", "Rock", -17.055, 43.296, -75.027, 22.72, 35.04, 35.98, true },
	{ "Turf_ledge_01", "Turf", -5.845, 34.821, 57.636, 63.78, 74.73, 68.79, true },
	{ "Turf_ledge_02", "Turf", -17.954, 81.511, 60.165, 62.16, 21.03, 63.69, true },
	{ "Turf_ledge_03", "Turf", -37.362, 45.76, -46.137, 73.02, 85.0, 40.38, true },
	{ "Turf_ledge_04", "Turf", 10.517, 3.174, -18.353, 31.0, 11.72, 92.75, true },
	{ "Turf_ledge_05", "Turf", -24.194, 39.144, -78.168, 72.64, 84.03, 29.7, true },
	{ "Turf_ledge_06", "Turf", -57.064, 85.543, -78.136, 36.7, 10.48, 29.73, true },
	{ "Earth_way_01", "Earth", -24.514, 2.577, -0.0, 43.97, 5.96, 51.0, true },
	{ "Earth_way_02", "Earth", -20.25, 31.975, -24.75, 34.5, 61.06, 1.5, true },
	{ "Earth_way_03", "Earth", -40.5, 74.271, -23.25, 9.0, 31.95, 4.5, true },
	{ "Earth_way_04", "Earth", -40.5, 88.618, 0.75, 12.0, 5.77, 49.5, true },
	{ "Earth_way_05", "Earth", -40.5, 90.15, 1.5, 12.0, 7.65, 48.0, true },
	{ "Earth_way_06", "Earth", -41.25, 91.676, 2.25, 10.5, 6.88, 46.5, true },
	{ "Earth_way_07", "Earth", -42.0, 94.707, 2.25, 9.0, 6.4, 40.5, true },
	{ "Earth_way_08", "Earth", 29.999, 2.747, 0.746, 69.0, 7.03, 52.5, true },
	{ "Turf_ground_01", "Turf", 2.459, 21.865, 17.27, 46.92, 44.53, 64.47, true },
	{ "Turf_ground_02", "Turf", -9.75, 64.971, 45.0, 55.5, 54.14, 39.0, true },
	{ "Turf_ground_03", "Turf", 44.757, 16.096, 15.001, 51.49, 33.92, 63.0, true },
	{ "Turf_ground_04", "Turf", -11.22, 39.308, -36.734, 70.56, 88.18, 46.53, true },
	{ "Turf_ground_05", "Turf", 37.696, 3.179, -38.251, 35.61, 15.59, 52.5, true },
	{ "Rock_loose_01", "Rock", 12.722, 18.459, 26.762, 26.17, 36.46, 35.8, true },
	{ "Rock_loose_02", "Rock", 12.497, 6.253, -17.431, 29.0, 12.15, 58.33, true },
	{ "Root_01", "Root", -1.797, 24.428, 3.148, 25.59, 25.66, 36.2, false },
	{ "Glow_in_01", "Crystal", -20.142, 9.628, 14.107, 16.06, 21.31, 25.1, false },
	{ "Core_in_01", "Core", -20.193, 9.905, 13.652, 14.76, 19.93, 23.96, false },
	{ "Glow_in_02", "Crystal", -20.773, 26.205, 14.728, 18.15, 23.12, 27.36, false },
	{ "Core_in_02", "Core", -20.756, 26.898, 14.14, 17.68, 21.12, 25.85, false },
	{ "Glow_in_03", "Crystal", -3.005, 9.756, 15.42, 26.28, 21.23, 22.74, false },
	{ "Core_in_03", "Core", -3.178, 9.725, 14.977, 25.17, 20.1, 21.54, false },
	{ "Glow_in_04", "Crystal", -3.831, 21.968, 10.636, 24.94, 15.37, 22.06, false },
	{ "Core_in_04", "Core", -3.375, 23.195, 10.918, 22.1, 11.62, 19.89, false },
	{ "Glow_in_05", "Crystal", -23.255, 8.422, -5.417, 9.12, 18.61, 16.35, false },
	{ "Core_in_05", "Core", -24.138, 8.862, -5.343, 6.75, 17.66, 14.59, false },
	{ "Glow_in_06", "Crystal", -18.631, 8.209, -17.902, 14.96, 18.56, 15.97, false },
	{ "Core_in_06", "Core", -18.94, 8.473, -17.923, 13.43, 17.66, 15.11, false },
	{ "Glow_in_07", "Crystal", -21.525, 25.72, -2.716, 16.48, 21.6, 13.0, false },
	{ "Core_in_07", "Core", -21.329, 26.276, -2.703, 15.61, 19.6, 10.95, false },
	{ "Glow_in_08", "Crystal", -21.109, 24.65, -15.844, 17.15, 20.63, 22.85, false },
	{ "Core_in_08", "Core", -22.017, 25.272, -15.667, 15.21, 18.63, 20.2, false },
	{ "Glow_in_09", "Crystal", -2.731, 9.892, -17.131, 27.0, 21.35, 17.94, false },
	{ "Core_in_09", "Core", -2.762, 10.214, -17.666, 25.18, 20.47, 15.84, false },
	{ "Glow_in_10", "Crystal", -5.06, 24.769, -8.314, 25.15, 20.36, 26.65, false },
	{ "Core_in_10", "Core", -4.573, 25.862, -9.067, 22.92, 17.15, 24.39, false },
	{ "Glow_out_01", "Crystal", -8.53, 2.416, 9.671, 42.51, 14.81, 55.86, false },
	{ "Core_out_01", "Core", -8.932, 2.655, 9.695, 41.33, 14.13, 53.25, false },
	{ "Glow_out_02", "Crystal", -8.571, 3.024, -26.073, 42.62, 12.01, 19.98, false },
	{ "Core_out_02", "Core", -8.94, 3.067, -26.142, 41.68, 10.67, 19.43, false },
	{ "Glow_out_03", "Crystal", 25.615, 4.79, 21.68, 34.63, 9.65, 20.23, false },
	{ "Core_out_03", "Core", 26.038, 5.05, 21.179, 33.67, 8.96, 19.11, false },
	{ "Glow_out_04", "Crystal", 26.364, 4.448, -11.326, 31.25, 9.68, 47.25, false },
	{ "Core_out_04", "Core", 26.358, 4.219, -10.826, 30.95, 8.83, 46.27, false },
	{ "Glow_out_05", "Crystal", 2.387, 12.466, 24.598, 60.7, 14.91, 37.48, false },
	{ "Core_out_05", "Core", 2.375, 12.063, 24.574, 60.01, 12.93, 37.3, false },
	{ "Glow_out_06", "Crystal", -7.572, 45.332, 24.59, 49.93, 66.76, 39.68, false },
	{ "Core_out_06", "Core", -9.691, 46.561, 24.577, 45.53, 63.96, 39.59, false },
	{ "Glow_out_07", "Crystal", -11.138, 21.766, -16.332, 37.22, 30.11, 43.87, false },
	{ "Core_out_07", "Core", -12.721, 22.433, -16.374, 34.0, 27.95, 43.49, false },
	{ "Glow_out_08", "Crystal", 5.542, 18.517, -16.339, 17.66, 23.25, 42.82, false },
	{ "Core_out_08", "Core", 5.907, 18.639, -16.098, 15.51, 22.97, 41.94, false },
	{ "Glow_big_01", "Crystal", -6.092, 3.277, 27.973, 37.05, 19.97, 26.91, true },
	{ "Core_big_01", "Core", -8.544, 3.262, 29.39, 31.22, 15.34, 21.79, false },
	{ "Glow_big_02", "Crystal", 10.669, 3.714, 27.687, 18.16, 16.22, 21.4, true },
	{ "Core_big_02", "Core", 10.289, 3.701, 26.319, 14.46, 13.12, 17.9, false },
	{ "Glow_big_03", "Crystal", -12.285, 3.746, 5.728, 32.45, 11.09, 41.3, true },
	{ "Core_big_03", "Core", -12.017, 4.368, 5.886, 31.01, 9.0, 38.91, false },
	{ "Glow_big_04", "Crystal", 5.701, 3.71, 4.617, 18.26, 11.51, 33.76, true },
	{ "Core_big_04", "Core", 5.401, 4.396, 4.938, 15.23, 9.33, 32.3, false },
	{ "Glow_big_05", "Crystal", -14.717, 3.793, -22.802, 22.71, 9.73, 28.89, true },
	{ "Core_big_05", "Core", -14.697, 4.488, -23.023, 21.52, 8.28, 27.75, false },
	{ "Glow_big_06", "Crystal", 4.629, 4.955, -19.391, 20.6, 13.55, 20.91, true },
	{ "Core_big_06", "Core", 3.933, 4.843, -20.165, 16.45, 10.98, 18.67, false },
}
local LIGHTS = { { -2, 13, 1, 30, 1.1 }, { -14, 12, 4, 30, 1.3 }, { -25, 8, 3, 24, 1.1 } } -- place from the middle, reach, brightness with somebody near
local PATCHES = {
	{ "ReplicatedStorage.Mines.MineConfig", [==[
	AmethystCave = { -5132, 207.8, 4752, -5152, 212, 4753.5 }, -- past the lantern post
]==], [==[
	AmethystCave = { -5106, 208, 4753, -5150, 214, 4752 }, -- on the path, the whole geode in view
]==] },
}
local GLOW = [==[
--!strict
-- Purpose: crystals that carry their own light: the ones round the player shine, the rest glimmer, so the light walks along into the geode.
-- Dependencies: CollectionService tag CaveGlow (a MeshPart with a SurfaceAppearance, or a PointLight) with the attributes Low, High and Reach; a MeshPart with the attribute Core is the second way to glow (Neon facets), seen only while workspace has the attribute CaveGlowNeon; player attribute Quality (0 to 3).
-- Public: none. Asleep while no tagged piece is streamed in; far from all of them it looks up once a second.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local TAG = "CaveGlow"
local CFG = {
	Near = 0.1, Far = 1, -- seconds between two looks, close by and away
	Awake = 170, -- studs from the nearest piece
	Follow = 0.22, -- share of the way to its goal a piece takes at each look: the light comes and goes softly
	Core = 0.7, -- how solid a Neon facet gets with somebody beside it
	Step = 0.012, -- smaller changes are not written
}
type Piece = { at: CFrame, half: Vector3, low: number, high: number, reach: number, now: number, set: (number) -> () }
local player = Players.LocalPlayer
local pieces: { [Instance]: Piece } = {}
local running = false

local function quality(): number
	local q = player:GetAttribute("Quality")
	return if type(q) == "number" then q else 2
end

local function add(i: Instance)
	local set: (number) -> ()
	local part: BasePart
	if i:IsA("PointLight") then
		part = i.Parent :: BasePart
		set = function(v) i.Brightness = v i.Enabled = v > 0.02 and quality() >= 1 end
	elseif i:IsA("MeshPart") and i:GetAttribute("Core") then
		part = i
		local most = i:GetAttribute("High") or 1.6
		set = function(v) part.Transparency = if workspace:GetAttribute("CaveGlowNeon") then 1 - CFG.Core * math.clamp(v / most, 0, 1) else 1 end
	elseif i:IsA("MeshPart") then
		local skin = i:FindFirstChildOfClass("SurfaceAppearance")
		if not skin then return end
		part = i
		set = function(v) (skin :: any).EmissiveStrength = v end
	else
		return
	end
	local low = i:GetAttribute("Low") or 0.3
	pieces[i] = { at = part.CFrame, half = part.Size / 2, low = low, high = i:GetAttribute("High") or 1.6, reach = i:GetAttribute("Reach") or 28, now = low, set = set }
	set(low)
end

-- studs from a point to the piece's box
local function away(p: Piece, at: Vector3): number
	local l = p.at:PointToObjectSpace(at)
	return (Vector3.new(math.max(math.abs(l.X) - p.half.X, 0), math.max(math.abs(l.Y) - p.half.Y, 0), math.max(math.abs(l.Z) - p.half.Z, 0))).Magnitude
end

local function run()
	if running then return end
	running = true
	while next(pieces) do
		local root = player.Character and player.Character.PrimaryPart
		local nearest = math.huge
		if root then
			for _, p in pieces do
				local d = away(p, root.Position)
				nearest = math.min(nearest, d)
				local k = math.clamp(1 - d / p.reach, 0, 1)
				local goal = p.low + (p.high - p.low) * k * k * (3 - 2 * k)
				local v = p.now + (goal - p.now) * CFG.Follow
				if math.abs(v - p.now) > CFG.Step then
					p.now = v
					p.set(v)
				end
			end
		end
		task.wait(if nearest < CFG.Awake then CFG.Near else CFG.Far)
	end
	running = false
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(i)
	task.defer(function() -- its skin arrives with it, a moment later
		if not i:IsDescendantOf(workspace) then return end
		add(i)
		run()
	end)
end)
workspace:GetAttributeChangedSignal("CaveGlowNeon"):Connect(function() for _, p in pieces do p.set(p.now) end end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(i) pieces[i] = nil end)
for _, i in CollectionService:GetTagged(TAG) do if i:IsDescendantOf(workspace) then add(i) end end
task.spawn(run)
]==]
-- own = a MaterialVariant of the game
local SURFACES: { [string]: any } = {
	Rock = { own = "WS_rock_pass_a", colour = Color3.fromRGB(206, 206, 216) },
	In = { own = "WS_rock_pass_a", colour = Color3.fromRGB(96, 66, 158) },
	Earth = { own = "Painted_earth", colour = Color3.fromRGB(150, 128, 112) },
	Turf = { own = "Painted_meadow", colour = Color3.fromRGB(98, 110, 66), ground = "Grass" }, -- takes the colour of the land beside it
	Root = { own = "MineBark", colour = Color3.fromRGB(134, 104, 80), soft = true },
	Rind = { picture = "rind", colour = Color3.new(1, 1, 1) },
	Crystal = { picture = "crystal", colour = Color3.new(1, 1, 1), glow = true },
	Core = { neon = true, colour = Color3.fromRGB(150, 62, 255), glow = true, soft = true },
}
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local ServerStorage, MaterialService, AssetService = game:GetService("ServerStorage"), game:GetService("MaterialService"), game:GetService("AssetService")
local SES, CS = game:GetService("ScriptEditorService"), game:GetService("CollectionService")
local map = workspace:FindFirstChild("ElysiumMap")
local doors = map and map:FindFirstChild("CaveEntrances")
local home = doors and doors:FindFirstChild("AmethystCave")
local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local kept = ServerStorage:FindFirstChild("GeodeUndo")
local said, wrong, todo = {}, {}, {}
local function at_(path: string): any
	local at: any = game
	for i, n in ipairs(string.split(path, ".")) do at = at and (i == 1 and game:GetService(n) or at:FindFirstChild(n)) end
	return at
end
local function once(s: string, t: string): number?
	local a, b = s:find(t, 1, true)
	return (a and not s:find(t, b + 1, true)) and a or nil
end
if not home then return "NOTHING CHANGED. CaveEntrances.AmethystCave is missing" end
if not starter then return "NOTHING CHANGED. StarterPlayerScripts is missing" end
for _, c in ipairs(PATCHES) do
	local at = at_(c[1])
	if not at then table.insert(wrong, c[1] .. " is missing") continue end
	local src = at.Source:gsub("\r\n", "\n")
	local from, to = c[2], c[3]
	if MODE == "undo" then from, to = to, from end
	if once(src, to) then table.insert(said, at.Name .. ": already done")
	elseif once(src, from) then table.insert(todo, { at, from, to })
	else table.insert(wrong, at.Name .. ": the text to change is not there once: " .. from:sub(1, 70)) end
end
local found: { [string]: MeshPart } = {}
if MODE ~= "undo" and not kept then
	local box = ServerStorage:FindFirstChild("MineImport")
	local raw = box and box:FindFirstChild("AmethystMouth")
	for _, d in ipairs(raw and raw:GetDescendants() or {}) do if d:IsA("MeshPart") then found[(d.Name:gsub("%.%d+$", ""))] = d end end
	for _, q in ipairs(PIECES) do
		local p = found[q[1]]
		if not p then table.insert(wrong, q[1] .. " is not in ServerStorage.MineImport.AmethystMouth")
		elseif (p.Size - Vector3.new(q[6], q[7], q[8])).Magnitude > 0.15 then table.insert(wrong, q[1] .. " has another size: import it at scale 1") end
	end
	for n, id in PICTURES do if id == 0 then table.insert(wrong, "PICTURES." .. n .. " has no number yet") end end
	for n, s in SURFACES do if s.own and not MaterialService:FindFirstChild(s.own, true) then table.insert(wrong, n .. ": the surface " .. s.own .. " is not in MaterialService") end end
end
if MODE == "undo" and not kept then table.insert(wrong, "nothing to undo: ServerStorage.GeodeUndo is missing") end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
if MODE == "check" then return ("ready: %d texts to change, %s, %d old things go to storage\n%s"):format(#todo, kept and "the geode is in" or #PIECES .. " pieces to put in", kept and 0 or #home:GetChildren(), table.concat(said, "\n")) end

if MODE == "undo" then
	local g = home:FindFirstChild("Geode")
	if g then g:Destroy() end
	for _, c in ipairs((kept :: Instance):GetChildren()) do c.Parent = home end
	(kept :: Instance):Destroy()
	local s = starter:FindFirstChild("GeodeGlow")
	if s then s:Destroy() end
elseif not kept then
	-- the land beside the hole gives the turf its colour
	local best, colour, ground = math.huge, nil, map:FindFirstChild("Ground")
	local near = ground and ground:FindFirstChild("NewLandGround")
	for _, w in ipairs(near and near:GetDescendants() or {}) do
		if w:IsA("WedgePart") and w:GetAttribute("Ground") == "Grass" then
			local d = (w.Position - AT).Magnitude
			if d < best then best, colour = d, w.Color end
		end
	end
	local geode = Instance.new("Model")
	geode.Name, geode.WorldPivot = "Geode", CFrame.new(AT)
	local function skin(s: any): SurfaceAppearance
		local a = Instance.new("SurfaceAppearance") :: any
		a.ColorMapContent = Content.fromAssetId(PICTURES[s.picture])
		if s.glow then
			a.EmissiveMaskContent = Content.fromAssetId(PICTURES.light)
			a.EmissiveTint, a.EmissiveStrength = Color3.fromRGB(158, 84, 255), 0.35
		end
		return a
	end
	for _, q in ipairs(PIECES) do -- first make them all, then change the place
		local s, solid = SURFACES[q[2]], q[9]
		local p = found[q[1]]:Clone()
		p:ClearAllChildren()
		local made = AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = if solid then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic }) -- the property alone does not change the real collision
		p:ApplyMesh(made)
		p.Name, p.Size = q[1], Vector3.new(q[6], q[7], q[8])
		p.CFrame = CFrame.new(AT + Vector3.new(q[3], q[4], q[5])) * CFrame.Angles(0, math.pi, 0) -- the importer lays every shape down half a turn round
		p.Color = if s.ground and colour then colour else s.colour
		if s.own then
			local v = MaterialService:FindFirstChild(s.own, true) :: MaterialVariant
			p.Material, p.MaterialVariant = v.BaseMaterial, v.Name
		elseif s.neon then
			p.Material, p.Transparency = Enum.Material.Neon, 1
			p:SetAttribute("Core", true)
		else
			p.Material = Enum.Material.SmoothPlastic
			skin(s).Parent = p
		end
		if s.ground then p:SetAttribute("Ground", s.ground) end
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery = true, false, solid, solid
		p.CastShadow = not s.soft and (solid or not s.glow)
		if solid and q[2] ~= "Earth" and q[2] ~= "Turf" then CS:AddTag(p, "NoParkour") end
		if s.glow then
			p:SetAttribute("Low", 0.3) p:SetAttribute("High", 1.7) p:SetAttribute("Reach", 30) -- PROPOSED, tune in Play
			CS:AddTag(p, "CaveGlow")
		end
		p.Parent = geode
	end
	for i, l in ipairs(LIGHTS) do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "Light" .. i, Vector3.one, 1, true, false, false, false, false
		p.Position = AT + Vector3.new(l[1], l[2], l[3])
		local b = Instance.new("PointLight")
		b.Color, b.Range, b.Brightness, b.Shadows = Color3.fromRGB(164, 100, 255), l[4], 0.2, false
		b:SetAttribute("Low", 0.2) b:SetAttribute("High", l[5]) b:SetAttribute("Reach", 34)
		CS:AddTag(b, "CaveGlow")
		b.Parent = p
		p.Parent = geode
	end
	kept = Instance.new("Folder");
	(kept :: Folder).Name = "GeodeUndo";
	(kept :: Folder).Parent = ServerStorage
	for _, c in ipairs(home:GetChildren()) do c.Parent = kept end
	geode.Parent = home
end
workspace:SetAttribute("CaveGlowNeon", if MODE == "install" then NEON else nil)
if MODE == "install" then
	local s = starter:FindFirstChild("GeodeGlow") or Instance.new("LocalScript")
	s.Name = "GeodeGlow"
	s.Parent = starter
	SES:UpdateSourceAsync(s, function() return GLOW end)
end
for _, t in ipairs(todo) do
	SES:UpdateSourceAsync(t[1], function(s: string)
		s = s:gsub("\r\n", "\n")
		local a = once(s, t[2])
		return a and s:sub(1, a - 1) .. t[3] .. s:sub(a + #t[2]) or s
	end)
	table.insert(said, t[1].Name .. ": changed")
end
return MODE .. " done\n" .. table.concat(said, "\n")
