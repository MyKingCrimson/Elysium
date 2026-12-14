-- Elysium: Ringbearers — low dawn fog over the grass (client)
-- Put this ModuleScript in ReplicatedStorage, named "DawnFog".
-- Started by StarterPlayerScripts.WorldClient, after SkySystem.
--
-- Around dawn (CFG.Curve, game hours) a low fog lies over the ground:
--   * distance haze: it adds to the Atmosphere through SkySystem.setContribution
--     (density, haze, a lower offset so it sits close, the fog tint);
--   * ground layer: a small pool of invisible box parts around the player,
--     each with two ParticleEmitters of big, slow, soft particles: flat sheets
--     lying on the ground and wide squashed puffs no higher than the waist.
--     Particles are client only, capped (QUALITY.MaxParticles) and never block
--     anything (they are particles; the box parts have no collision or queries).
--   * thicker in valleys (ground lower than around it) and near water;
--     yesterday's rain (W_FogBoost) and the Fog weather state thicken it too.
--   * it thins and fades as the suns climb (gone by CFG.Curve[4]).
--
-- DawnFog.amount() returns the current 0..1 fog amount.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime"))
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData"))
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))

local Fog = {}

local CFG = {
	Curve = { 4.6, 5.2, 6.7, 7.5 }, -- game hours: starts, full, starts lifting, gone
	Base = 0.55, -- fog amount on an ordinary morning
	RainBoost = 0.45, -- extra from yesterday's rain (W_FogBoost 0..1)
	WeatherFog = 0.85, -- how much the Fog weather state adds at any hour
	Radius = 70, -- studs around the player the fog boxes sit in
	BoxSize = 34, -- studs across one fog box
	LayerHeight = 1.6, -- studs of the box (sheets spawn inside it)
	Lifetime = { 9, 14 },
	SheetSize = { 12, 20 },
	PuffSize = { 7, 11 },
	PuffSquash = -1.7, -- negative = wider and flatter puffs
	ValleyDepth = 6, -- studs below the player's ground that counts as a valley
	ValleyBonus = 0.6,
	WaterBonus = 0.8,
	WaterRadius = 45,
	WaterFolders = { { "ElysiumMap", "Water" } }, -- parts that count as water
	Texture = "rbxasset://textures/particles/smoke_main.dds",
	DawnColor = Theme.Sky.Fog.Dawn, -- fog is always the fog tint
	DayColor = Theme.Sky.Fog.Day,
	-- atmosphere added at full fog
	Atmo = { Density = 0.16, Haze = 1.8, Offset = -0.09, Glare = -0.15, Weight = 0.55 },
}
Fog.CFG = CFG

local QUALITY = {
	Low = { Boxes = 7, MaxParticles = 110 },
	Medium = { Boxes = 10, MaxParticles = 200 },
	High = { Boxes = 14, MaxParticles = 320 },
}

local Sky
local Q = QUALITY.Medium
local folder
local boxes = {}
local amount = 0
local started = false
local rng = Random.new()
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
local waterParams = OverlapParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include

local function smoothstep(e0, e1, x)
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function dawnCurve(h)
	local c = CFG.Curve
	return smoothstep(c[1], c[2], h) * (1 - smoothstep(c[3], c[4], h))
end

local function numRange(r)
	return NumberRange.new(r[1], r[2])
end

local function makeEmitter(parent, puff)
	local e = Instance.new("ParticleEmitter")
	e.Texture = CFG.Texture
	e.Rate = 0
	e.Lifetime = numRange(CFG.Lifetime)
	e.Speed = NumberRange.new(0.1, 0.35)
	e.SpreadAngle = Vector2.new(20, 20)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-4, 4)
	e.Drag = 0.08
	e.WindAffectsDrag = true -- drifts with workspace.GlobalWind
	e.LightInfluence = 0.65
	e.LightEmission = 0.04
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	local s = puff and CFG.PuffSize or CFG.SheetSize
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, s[1] * 0.8, s[1] * 0.15),
		NumberSequenceKeypoint.new(1, s[2], s[2] * 0.15),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, puff and 0.88 or 0.8),
		NumberSequenceKeypoint.new(0.7, puff and 0.9 or 0.83),
		NumberSequenceKeypoint.new(1, 1),
	})
	if puff then
		e.Orientation = Enum.ParticleOrientation.FacingCamera
		e.Squash = NumberSequence.new(CFG.PuffSquash)
	else
		-- velocity is upwards, so "perpendicular" lays the sheet flat on the ground
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	end
	e.Parent = parent
	return e
end

local function makeBox()
	local p = Instance.new("Part")
	p.Name = "FogBox"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(CFG.BoxSize, CFG.LayerHeight, CFG.BoxSize)
	p.Parent = folder
	return { part = p, sheet = makeEmitter(p, false), puff = makeEmitter(p, true), mult = 1, placed = false }
end

local function waterNear(pos)
	local list = {}
	for _, path in ipairs(CFG.WaterFolders) do
		local node = workspace
		for _, n in ipairs(path) do node = node and node:FindFirstChild(n) end
		if node then table.insert(list, node) end
	end
	if #list == 0 then return false end
	waterParams.FilterDescendantsInstances = list
	local ok, parts = pcall(function()
		return workspace:GetPartBoundsInRadius(pos, CFG.WaterRadius, waterParams)
	end)
	return ok and #parts > 0
end

local function groundY(x, z, fromY)
	local hit = workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -200, 0), rayParams)
	if not hit then return nil end
	return hit.Position.Y, hit.Material == Enum.Material.Water
end

-- Put a box on the ground somewhere in the ring around the player.
local function place(b, here, feetY)
	for _ = 1, 4 do
		local a = rng:NextNumber() * math.pi * 2
		local d = CFG.Radius * math.sqrt(rng:NextNumber(0.04, 1))
		local x, z = here.X + math.cos(a) * d, here.Z + math.sin(a) * d
		local y, onWater = groundY(x, z, feetY + 60)
		if y then
			b.part.CFrame = CFrame.new(x, y + CFG.LayerHeight / 2 + 0.2, z)
			local valley = smoothstep(0, CFG.ValleyDepth, feetY - y)
			local water = (onWater or waterNear(Vector3.new(x, y, z))) and 1 or 0
			b.mult = 1 + valley * CFG.ValleyBonus + water * CFG.WaterBonus
			b.placed = true
			return
		end
	end
	b.placed = false
end

local function feet()
	local plr = Players.LocalPlayer
	local c = plr and plr.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root then
		return root.Position, root.Position.Y - 3
	end
	local cam = workspace.CurrentCamera
	local p = cam and cam.CFrame.Position or Vector3.zero
	return p, p.Y - 5
end

local function autoQuality()
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or level == 0 then return "Medium" end
	if level <= 3 then return "Low" end
	if level <= 7 then return "Medium" end
	return "High"
end

local function setBoxes(n)
	while #boxes < n do table.insert(boxes, makeBox()) end
	while #boxes > n do
		local b = table.remove(boxes)
		b.part:Destroy()
	end
end

function Fog.setQuality(name)
	Q = QUALITY[name] or Q
	if started then setBoxes(Q.Boxes) end
end

function Fog.amount()
	return amount
end

local lastColorAt = 0
local function step()
	local st = WorldTime.state()
	local w = WeatherData.current()
	local dawn = dawnCurve(st.clock) * (CFG.Base + CFG.RainBoost * w.fogBoost)
	amount = math.clamp(dawn + w.Fog * CFG.WeatherFog, 0, 1)

	local A = CFG.Atmo
	local color = CFG.DawnColor:Lerp(CFG.DayColor, st.isDay and smoothstep(6.5, 9, st.clock) or 0)
	Sky.setContribution("DawnFog", {
		Density = A.Density * amount, Haze = A.Haze * amount, Offset = A.Offset * amount,
		Glare = A.Glare * amount, Color = color, Weight = A.Weight * amount,
	})

	local here, feetY = feet()
	-- rates: fill the particle budget in proportion to each box's richness
	local totalMult = 0
	for _, b in ipairs(boxes) do
		local p = b.part.Position
		if not b.placed or (Vector3.new(p.X - here.X, 0, p.Z - here.Z)).Magnitude > CFG.Radius * 1.25 then
			if amount > 0.01 then place(b, here, feetY) end
		end
		if b.placed then totalMult += b.mult end
	end
	local life = (CFG.Lifetime[1] + CFG.Lifetime[2]) / 2
	-- particles alive ~= rate * lifetime; two emitters per box share the budget
	local perMult = totalMult > 0 and Q.MaxParticles * amount / (totalMult * life * 2) or 0
	local now = os.clock()
	local recolor = now - lastColorAt > 1
	if recolor then lastColorAt = now end
	for _, b in ipairs(boxes) do
		local r = b.placed and perMult * b.mult or 0
		b.sheet.Rate = r
		b.puff.Rate = r
		if recolor then
			local cs = ColorSequence.new(color)
			b.sheet.Color = cs
			b.puff.Color = cs
		end
	end
end

function Fog.start(skySystem)
	if started then return end
	started = true
	Sky = skySystem or require(ReplicatedStorage:WaitForChild("SkySystem"))
	folder = Instance.new("Folder")
	folder.Name = "ClientDawnFog"
	folder.Parent = workspace
	rayParams.FilterDescendantsInstances = { folder }
	Fog.setQuality(autoQuality())
	task.spawn(function()
		while started do
			local list = { folder }
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr.Character then table.insert(list, plr.Character) end
			end
			for _, n in ipairs({ "ClientGrass", "ClientWeather" }) do
				local f = workspace:FindFirstChild(n)
				if f then table.insert(list, f) end
			end
			rayParams.FilterDescendantsInstances = list
			task.wait(2)
		end
	end)
	RunService:BindToRenderStep("ElysiumDawnFog", Enum.RenderPriority.Camera.Value + 3, step)
end

function Fog.stop()
	if not started then return end
	started = false
	RunService:UnbindFromRenderStep("ElysiumDawnFog")
	Sky.setContribution("DawnFog", nil)
	if folder then folder:Destroy() end
	table.clear(boxes)
end

return Fog
