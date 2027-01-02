-- Purpose: under the continent it is dark: no sky, no weather, no open sea; the lamps carry the picture.
-- Dependencies: ReplicatedStorage.Below, BelowRoof and BelowAir (optional: the roof of stars; haze and lamp light on the water), Sea (optional), HorizonRing (optional), CraftClient's cave light (attribute InCave).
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
local airModule = RS:FindFirstChild("BelowAir")
local okAir, Air = pcall(function() return airModule and require(airModule) end)
if not okAir then Air = nil end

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

-- what the weather of the day keeps in the workspace; a change of the quality level builds it anew, so it is looked for again and again
local SKY = { "ClientClouds", "ClientMist", "ClientMistSheets", "ClientWeather" }
local function sky()
	for _, name in SKY do hide(workspace:FindFirstChild(name), "Parent", nil) end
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
	sky()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	hide(gui and gui:FindFirstChild(Below.SkyGui), "Enabled", false)
	local far = ring()
	if far then pcall(far.stop) was.ring = far end
	task.defer(look) -- after the cave light has been set
end

local function leave()
	under = false
	if Roof then Roof.hide() end
	if Air then Air.hide() end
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

game:GetService("RunService").PreRender:Connect(function()
	if not under then return end
	if Air then Air.frame() end
	if Roof and LOOK == Below.Look then Roof.frame() end
end)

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
	if under then sky() end
	if under and camera then hang(camera.CFrame.Position) end
	if under and Roof and camera and not core then Roof.show(camera.CFrame.Position) end -- works only when the camera enters another square
	if under and Roof and not core then Lighting.Ambient = LOOK.Ambient:Lerp(Color3.new(0, 0, 0), 0.1 - 0.13 * Roof.near() ) end -- the dark breathes with the lights overhead
	if under and Air and camera then Air.show(core) end
end
