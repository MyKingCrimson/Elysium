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
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Density, air.Haze, air.Glare, air.Offset = LOOK.Density, LOOK.Haze, 0, 0
		air.Color, air.Decay = LOOK.Mist, LOOK.MistFar
	end
end

local function waters()
	local terrain = workspace.Terrain
	terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = LOOK.Water, 0.1, 0.35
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
	waters()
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
	if Roof then Roof.hide() end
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
		if under and down then look() waters() end
		if core and Roof then Roof.hide() end
	end
	if down ~= under then
		if down then enter() else leave() end
	elseif under and Lighting.Brightness ~= 0 then
		look() -- something wrote the light of the day again
	end
	if under and Roof and camera and not core then Roof.show(camera.CFrame.Position) end -- works only when the camera enters another square
end
