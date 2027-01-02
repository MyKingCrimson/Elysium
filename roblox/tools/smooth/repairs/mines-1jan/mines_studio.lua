-- Brings a copy of the playtest file saved before 23:35 Brussels, Jan 1 2027, to what the mines changed in Studio (PR 78, 838699ea).
-- For offline runs: after mine_faults.lua and lift_stop.lua. The playtest file itself has it already; a second run changes nothing.
local PATCHES = {
	{ "StarterPlayer.StarterPlayerScripts.MineView", [==[

local function light(v: View?)
	if not v or depth <= 0.001 then
		if saved and player:GetAttribute("UnderSea") then return end -- came out at the sea: the day is given back when they are above again
		if saved then
			local s, a = saved, air()
			saved = nil
]==], [==[

local function light(v: View?)
	if not v or depth <= 0.001 then
		if saved and player:GetAttribute("UnderSea") then -- came out at the sea: the day is given back when they are above again, the water at once
			below(0)
			Lighting.Brightness = 0.01 -- BelowClient takes any light but its own for a stranger's and writes the sea's again
			return
		end
		if saved then
			local s, a = saved, air()
			saved = nil
]==] },
	{ "ServerScriptService.MineWorks", [==[
		local info = r.stops[stop.name]
		local w = path[stop.i]
		local a, at = button(rec, info.at or { w[1], w[2] + 3, w[3] }, "Call it", r.thing, 0)
		a.Triggered:Connect(function(player)
			if busy or here == i or not allowed(player, at) then return end
			if r.far and not r.farOnly and stop.name ~= r.far and not (flags(player) or {})[key(rec.site, id)] then
]==], [==[
		local info = r.stops[stop.name]
		local w = path[stop.i]
		local a, at = button(rec, info.at or { w[1], w[2] + 3, w[3] }, "Call it", r.thing, 0)
		-- a pump or a door often stands beside it: with one key for both, the camera chose which of them offered itself
		a.KeyboardKeyCode, a.GamepadKeyCode, a.Exclusivity, a.UIOffset = Enum.KeyCode.G, Enum.KeyCode.ButtonY, Enum.ProximityPromptExclusivity.AlwaysShow, Vector2.new(0, -110)
		a.Triggered:Connect(function(player)
			if busy or here == i or not allowed(player, at) then return end
			if r.far and not r.farOnly and stop.name ~= r.far and not (flags(player) or {})[key(rec.site, id)] then
]==] },
	{ "ReplicatedStorage.Mines.Data.CoalCave", [==[
return {
	look = { stone = "MineRockWarm", tint = { 186, 184, 190 }, rock = { 104, 98, 96 }, floor = { 198, 175, 152 }, mist = { 38, 42, 50 }, timber = { 148, 116, 86 }, old = { 96, 82, 68 } },
	lamps = { { -8.6, 6.5, -5.6, 1.1 }, { 12.2, -31.6, -5.2, 1.15 }, { 24.2, -31.6, 7, 1.15 }, { 36.2, -31.6, -3, 1.15 }, { 48.2, -31.6, 5.3, 1.15 }, { 60.2, -31.6, -5.2, 1.15 }, { 82.724, -173.457, 29.898, 0.85 }, { 88.607, -173.649, 19.76, 0.85 }, { 92.578, -173.539, -2.697, 0.85 }, { 89.439, -173.566, -17.693, 0.85 }, { 84.713, -173.614, -27.06, 0.85 }, { 89.159, -160.627, 34.052, 0.85 }, { 98.651, -160.504, 13.189, 0.85 }, { 100.101, -160.568, 2.405, 0.85 }, { 98.169, -160.632, -15.126, 0.85 }, { 87.273, -160.502, -36.491, 0.85 }, { 98.666, -147.608, 33.423, 0.85 }, { 103.692, -147.533, 22.674, 0.85 }, { 107.622, -147.624, -1.948, 0.85 }, { 104.222, -147.456, -21.152, 0.85 }, { 99.892, -147.632, -31.228, 0.85 }, { 105.417, -134.569, 36.931, 0.85 }, { 114.912, -134.542, 5.984, 0.85 }, { 114.467, -134.532, -10.128, 0.85 }, { 108.819, -134.644, -30.184, 0.85 }, { 120.805, -121.696, 17.472, 0.85 }, { 121.676, -121.692, -12.734, 0.85 }, { 9.55, -185.2, -8.2, 1 }, { 72.55, -185.2, -28.5, 1 }, { 16.05, -185.2, 17, 0.8 } },
	veins = { { ore = "Coal", zone = 1, at = { 67.643, -189.915, 35.395 }, face = { -0.096, -0.995 } }, { ore = "Coal", zone = 1, at = { 84.433, -189.822, -7.161 }, face = { -0.842, -0.54 } }, { ore = "Coal", zone = 1, at = { 85.532, -190.111, 2.319 }, face = { -0.914, -0.406 } }, { ore = "Coal", zone = 1, at = { 38.823, -190.084, 50.694 }, face = { 0.151, -0.989 } }, { ore = "Coal", zone = 1, at = { 72.355, -190.046, -31.04 }, face = { -0.148, 0.989 } }, { ore = "Coal", zone = 1, at = { -7.761, -189.935, -1.979 }, face = { 0.94, 0.342 } }, { ore = "Coal", zone = 1, at = { 75.684, -189.973, 26.428 }, face = { -0.796, -0.605 } }, { ore = "Coal", zone = 1, at = { 82.882, -190.017, 15.729 }, face = { -0.984, -0.178 } }, { ore = "Coal", zone = 2, at = { 65.862, -237.455, -65.89 }, face = { 0.688, 0.726 }, hang = true }, { ore = "Coal", zone = 2, at = { 56.487, -246.077, -52.156 }, face = { -0.047, -0.999 }, hang = true }, { ore = "Coal", zone = 2, at = { 96.663, -215.514, -70.654 }, face = { -0.363, 0.932 }, hang = true }, { ore = "Coal", zone = 2, at = { -4.87, -249.965, -27.294 }, face = { 0.619, -0.785 } }, { ore = "Coal", zone = 2, at = { 6.492, -250.193, -36.793 }, face = { -0.952, -0.306 } }, { ore = "Coal", zone = 2, at = { -0.516, -250.094, -46.675 }, face = { 0.914, 0.406 } }, { ore = "Coal", zone = 2, at = { 37.366, -250.051, -46.064 }, face = { -0.509, -0.861 } }, { ore = "Coal", zone = 2, at = { 39.73, -250.083, -57.454 }, face = { -0.255, 0.967 } }, { ore = "Iron", zone = 2, at = { 29.07, -247.831, -43.402 }, face = { 0.251, -0.968 }, hang = true }, { ore = "Iron", zone = 2, at = { 28.421, -247.788, -56.396 }, face = { -0.335, 0.942 }, hang = true }, { ore = "ColdIron", zone = 3, at = { 23.532, -394.892, 4.778 }, face = { 0.95, -0.312 } }, { ore = "ColdIron", zone = 3, at = { 133.373, -395.616, 12.575 }, face = { -0.888, -0.46 } }, { ore = "ColdIron", zone = 3, at = { 117.036, -394.771, -0.729 }, face = { -0.994, -0.112 } }, { ore = "ColdIron", zone = 3, at = { 119.459, -395.94, 12.829 }, face = { -0.759, -0.651 } }, { ore = "Coal", zone = 3, at = { 72.875, -236.503, -59.321 }, face = { -0.595, -0.804 }, hang = true }, { ore = "Coal", zone = 3, at = { 74.406, -225.524, -68.5 }, face = { 1, -0.016 }, hang = true }, { ore = "Coal", zone = 3, at = { 66.457, -242.257, -56.431 }, face = { -0.679, -0.734 }, hang = true } },
	day = {},
	marks = { seam = { 124, -395, 4 }, caps = { { 57.935, -358.878, -18.425 }, { 63.307, -350.357, 23.941 }, { 87.403, -343.331, -25.017 }, { 24.212, -367.643, -32.274 }, { 103.89, -351.385, 30.271 }, { 5.87, -355.553, -10.95 }, { 45.068, -360.834, 36.22 }, { 112.733, -368.603, -18.515 }, { 5.133, -371.677, 27.428 }, { 69.034, -364.151, -39.818 }, { 88.632, -364.591, 42.569 } } },
	steps = {  },
]==], [==[
return {
	look = { stone = "MineRockWarm", tint = { 186, 184, 190 }, rock = { 104, 98, 96 }, floor = { 198, 175, 152 }, mist = { 38, 42, 50 }, timber = { 148, 116, 86 }, old = { 96, 82, 68 } },
	lamps = { { -8.6, 6.5, -5.6, 1.1 }, { 12.2, -31.6, -5.2, 1.15 }, { 24.2, -31.6, 7, 1.15 }, { 36.2, -31.6, -3, 1.15 }, { 48.2, -31.6, 5.3, 1.15 }, { 60.2, -31.6, -5.2, 1.15 }, { 82.724, -173.457, 29.898, 0.85 }, { 88.607, -173.649, 19.76, 0.85 }, { 92.578, -173.539, -2.697, 0.85 }, { 89.439, -173.566, -17.693, 0.85 }, { 84.713, -173.614, -27.06, 0.85 }, { 89.159, -160.627, 34.052, 0.85 }, { 98.651, -160.504, 13.189, 0.85 }, { 100.101, -160.568, 2.405, 0.85 }, { 98.169, -160.632, -15.126, 0.85 }, { 87.273, -160.502, -36.491, 0.85 }, { 98.666, -147.608, 33.423, 0.85 }, { 103.692, -147.533, 22.674, 0.85 }, { 107.622, -147.624, -1.948, 0.85 }, { 104.222, -147.456, -21.152, 0.85 }, { 99.892, -147.632, -31.228, 0.85 }, { 105.417, -134.569, 36.931, 0.85 }, { 114.912, -134.542, 5.984, 0.85 }, { 114.467, -134.532, -10.128, 0.85 }, { 108.819, -134.644, -30.184, 0.85 }, { 120.805, -121.696, 17.472, 0.85 }, { 121.676, -121.692, -12.734, 0.85 }, { 9.55, -185.2, -8.2, 1 }, { 72.55, -185.2, -28.5, 1 }, { 16.05, -185.2, 17, 0.8 } },
	veins = { { ore = "Coal", zone = 1, at = { 67.643, -189.915, 35.395 }, face = { -0.096, -0.995 } }, { ore = "Coal", zone = 1, at = { 84.433, -189.822, -7.161 }, face = { -0.842, -0.54 } }, { ore = "Coal", zone = 1, at = { 85.532, -190.111, 2.319 }, face = { -0.914, -0.406 } }, { ore = "Coal", zone = 1, at = { 38.823, -190.084, 50.694 }, face = { 0.151, -0.989 } }, { ore = "Coal", zone = 1, at = { 72.355, -190.046, -31.04 }, face = { -0.148, 0.989 } }, { ore = "Coal", zone = 1, at = { 75.684, -189.973, 26.428 }, face = { -0.796, -0.605 } }, { ore = "Coal", zone = 1, at = { 82.882, -190.017, 15.729 }, face = { -0.984, -0.178 } }, { ore = "Coal", zone = 2, at = { 65.862, -237.455, -65.89 }, face = { 0.688, 0.726 }, hang = true }, { ore = "Coal", zone = 2, at = { 56.487, -246.077, -52.156 }, face = { -0.047, -0.999 }, hang = true }, { ore = "Coal", zone = 2, at = { 96.663, -215.514, -70.654 }, face = { -0.363, 0.932 }, hang = true }, { ore = "Coal", zone = 2, at = { -4.87, -249.965, -27.294 }, face = { 0.619, -0.785 } }, { ore = "Coal", zone = 2, at = { 6.492, -250.193, -36.793 }, face = { -0.952, -0.306 } }, { ore = "Coal", zone = 2, at = { -0.516, -250.094, -46.675 }, face = { 0.914, 0.406 } }, { ore = "Coal", zone = 2, at = { 37.366, -250.051, -46.064 }, face = { -0.509, -0.861 } }, { ore = "Coal", zone = 2, at = { 39.73, -250.083, -57.454 }, face = { -0.255, 0.967 } }, { ore = "Iron", zone = 2, at = { 29.07, -247.831, -43.402 }, face = { 0.251, -0.968 }, hang = true }, { ore = "Iron", zone = 2, at = { 28.421, -247.788, -56.396 }, face = { -0.335, 0.942 }, hang = true }, { ore = "ColdIron", zone = 3, at = { 23.532, -394.892, 4.778 }, face = { 0.95, -0.312 } }, { ore = "ColdIron", zone = 3, at = { 133.373, -395.616, 12.575 }, face = { -0.888, -0.46 } }, { ore = "ColdIron", zone = 3, at = { 117.036, -394.771, -0.729 }, face = { -0.994, -0.112 } }, { ore = "ColdIron", zone = 3, at = { 119.459, -395.94, 12.829 }, face = { -0.759, -0.651 } }, { ore = "Coal", zone = 3, at = { 72.875, -236.503, -59.321 }, face = { -0.595, -0.804 }, hang = true }, { ore = "Coal", zone = 3, at = { 74.406, -225.524, -68.5 }, face = { 1, -0.016 }, hang = true }, { ore = "Coal", zone = 3, at = { 66.457, -242.257, -56.431 }, face = { -0.679, -0.734 }, hang = true } },
	day = {},
	marks = { seam = { 124, -395, 4 }, caps = { { 57.935, -358.878, -18.425 }, { 63.307, -350.357, 23.941 }, { 87.403, -343.331, -25.017 }, { 24.212, -367.643, -32.274 }, { 103.89, -351.385, 30.271 }, { 5.87, -355.553, -10.95 }, { 45.068, -360.834, 36.22 }, { 112.733, -368.603, -18.515 }, { 5.133, -371.677, 27.428 }, { 69.034, -364.151, -39.818 }, { 88.632, -364.591, 42.569 } } },
	steps = {  },
]==] },
	{ "StarterPlayer.StarterPlayerScripts.CraftClient", [==[
	return not (refined and refined:FindFirstChild(id) or ways and ways:FindFirstChild(id))
end
player:GetAttributeChangedSignal("InCave"):Connect(function()
	applyCave(oldCave())
end)
applyCave(oldCave())
]==], [==[
	return not (refined and refined:FindFirstChild(id) or ways and ways:FindFirstChild(id))
end
player:GetAttributeChangedSignal("InCave"):Connect(function()
	if not saved and player:GetAttribute("InCave") == "Below" and player:GetAttribute("UnderSea") then return end -- on foot through a mine: the sea has its light already
	applyCave(oldCave())
end)
applyCave(oldCave())
]==] },
}
local function at_(path) local at = game for i, n in ipairs(string.split(path, ".")) do at = at and (i == 1 and game:GetService(n) or at:FindFirstChild(n)) end return at end
for _, c in ipairs(PATCHES) do local at = at_(c[1]) if not at then print("MISSING", c[1]) continue end
 local a, b = at.Source:find(c[2], 1, true)
 if at.Source:find(c[3], 1, true) then print("already", c[1]) elseif not a then print("NO MATCH", c[1], (c[2]:sub(1, 90):gsub("%s+", " "))) else
 if at.Source:find(c[2], b + 1, true) then print("TWICE", c[1]) end at.Source = at.Source:sub(1, a - 1) .. c[3] .. at.Source:sub(b + 1) print("changed", c[1]) end end
