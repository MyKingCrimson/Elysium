-- Elysium mines, step 2b (optional, before arrange_mines.lua): the own surfaces: MaterialVariants, and the picture of the hewn beams. Run in Studio (Edit mode).
-- Fill in the ids after uploading the eight pictures from the project folder: mines/upload/ and
-- world-surfaces/rock-v3/textures/. An empty id is skipped. Safe to run again.
local IDS = { -- colour, normal
	MineRock = { "136097339681731", "92412698161663", base = "Rock", studs = 22 },
	MineFloor = { "122901812144318", "97792698760774", base = "Ground", studs = 11 },
	MineRockWarm = { "139630879187633", "136434932140951", base = "Rock", studs = 20 }, -- mine_a: Delve, Lead, Coal
	MineRockRed = { "95666517661056", "82955544234678", base = "Rock", studs = 20 }, -- mines/upload: own red sandstone, instead of the soft ruby_a
	MineRockSea = { "136282089147664", "71839844575765", base = "Rock", studs = 20 }, -- sea_a: the ways down
	MineBark = { "104455012121123", "89788648651100", base = "Wood", studs = 9 }, -- the orchard's bark, uploaded before
	MineOldStone = { "103551573310351", "101634818259204", base = "Slate", studs = 10 },
}
local BEAMS = { "115431933465862", "98404705798776", "125477822583360" } -- beams: colour, normal, roughness
local MaterialService = game:GetService("MaterialService")
for name, q in pairs(IDS) do
	if q[1] == "" then
		print("[mines] " .. name .. " has no picture yet, the plain Roblox surface stays")
	else
		local v = MaterialService:FindFirstChild(name) or Instance.new("MaterialVariant")
		v.Name, v.BaseMaterial, v.StudsPerTile = name, Enum.Material[q.base], q.studs
		v.ColorMap, v.NormalMap = "rbxassetid://" .. q[1], q[2] ~= "" and "rbxassetid://" .. q[2] or ""
		v.MaterialPattern = Enum.MaterialPattern.Regular
		v.Parent = MaterialService
		print("[mines] " .. name .. " is in")
	end
end
if BEAMS[1] == "" then
	print("[mines] MineBeams has no picture yet, the timber stays plain Roblox wood")
else
	local home = game:GetService("ServerStorage")
	local s = home:FindFirstChild("MineBeams") or Instance.new("SurfaceAppearance")
	s.Name = "MineBeams"
	s.ColorMap, s.NormalMap, s.RoughnessMap = "rbxassetid://" .. BEAMS[1], "rbxassetid://" .. BEAMS[2], "rbxassetid://" .. BEAMS[3]
	s.Parent = home
	print("[mines] MineBeams is in")
end
