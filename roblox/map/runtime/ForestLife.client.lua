--!strict
-- Elysium: life in the woods (LocalScript in StarterPlayerScripts). Purely visual, client only.
--
-- When the player is among trees, a few birds circle over the canopy by day and fireflies drift
-- between the trunks at night; now and then an owl calls or birdsong plays (if sound ids are
-- set below; the game has no sound yet). "Among trees" is counted from the trunks near the
-- player (parts named "Trunk" in models tagged WindTree, made by MapBuilder).
--
-- Day and night follow Lighting.ClockTime, which the day/night system drives.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local CONFIG = {
	checkEvery = 2, -- seconds between forest checks
	radius = 70, -- studs searched for trunks around the player
	trunksForForest = 4, -- this many trunks nearby counts as being in a wood
	dayStart = 6.2, -- ClockTime
	nightStart = 18.6,
	birds = 5, -- birds circling by day
	birdHeight = { 46, 70 }, -- studs above the player
	birdRadius = { 30, 60 },
	birdSpeed = 0.35, -- radians per second round their circle
	fireflyRate = 7, -- particles per second at full forest
	fireflyCap = 40, -- most fireflies alive at once
	songIds = {} :: { string }, -- birdsong, by day ("rbxassetid://...")
	owlIds = {} :: { string }, -- owl calls, at night
	soundChance = 0.12, -- chance per check of a call while in a wood
	soundVolume = 0.35,
}

local player = Players.LocalPlayer
local folder = Instance.new("Folder")
folder.Name = "ForestLife"
folder.Parent = workspace

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t >= CONFIG.nightStart or t < CONFIG.dayStart
end

---------------------------------------------------------------- fireflies
local anchor = Instance.new("Part")
anchor.Name = "FireflyAnchor"
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Transparency = 1
anchor.Size = Vector3.new(60, 8, 60)
anchor.Parent = folder
local flies = Instance.new("ParticleEmitter")
flies.Name = "Fireflies"
flies.Color = ColorSequence.new(Color3.fromRGB(214, 255, 120))
flies.LightEmission = 1
flies.LightInfluence = 0
flies.Brightness = 3
flies.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.28), NumberSequenceKeypoint.new(0.8, 0.22), NumberSequenceKeypoint.new(1, 0) })
flies.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(0.7, 0.3), NumberSequenceKeypoint.new(1, 1) })
flies.Lifetime = NumberRange.new(3, 6)
flies.Speed = NumberRange.new(0.4, 1.4)
flies.SpreadAngle = Vector2.new(180, 180)
flies.RotSpeed = NumberRange.new(-30, 30)
flies.Acceleration = Vector3.new(0, 0.15, 0)
flies.Drag = 1
flies.WindAffectsDrag = true -- the weather's wind nudges them
flies.Shape = Enum.ParticleEmitterShape.Box
flies.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
flies.Rate = 0
flies.Parent = anchor

---------------------------------------------------------------- birds
type Bird = { body: BasePart, wingL: BasePart, wingR: BasePart, r: number, h: number, a: number, speed: number, flap: number }
local birds: { Bird } = {}
local function newBird(i: number): Bird
	local function piece(size: Vector3, color: Color3): BasePart
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Transparency = 1
		p.Parent = folder
		return p
	end
	local col = Color3.fromRGB(56 + i * 6, 50 + i * 4, 46)
	local rng = Random.new(i * 77)
	return {
		body = piece(Vector3.new(0.5, 0.45, 1.3), col),
		wingL = piece(Vector3.new(1.4, 0.12, 0.6), col),
		wingR = piece(Vector3.new(1.4, 0.12, 0.6), col),
		r = rng:NextNumber(CONFIG.birdRadius[1], CONFIG.birdRadius[2]),
		h = rng:NextNumber(CONFIG.birdHeight[1], CONFIG.birdHeight[2]),
		a = rng:NextNumber(0, math.pi * 2),
		speed = CONFIG.birdSpeed * rng:NextNumber(0.8, 1.25),
		flap = rng:NextNumber(0, 6),
	}
end
for i = 1, CONFIG.birds do
	table.insert(birds, newBird(i))
end

local birdAlpha, birdTarget = 0, 0
local centre = Vector3.zero

---------------------------------------------------------------- forest check
local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local inWood = 0 -- 0..1

local function playOne(ids: { string })
	if #ids == 0 then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = ids[math.random(1, #ids)]
	s.Volume = CONFIG.soundVolume
	s.Parent = folder
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

task.spawn(function()
	while true do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			params.FilterDescendantsInstances = { char, folder }
			local trunks = 0
			for _, p in ipairs(workspace:GetPartBoundsInRadius(root.Position, CONFIG.radius, params)) do
				if p.Name == "Trunk" then
					trunks += 1
				end
			end
			inWood = math.clamp(trunks / (CONFIG.trunksForForest * 2), 0, 1)
			local wood = trunks >= CONFIG.trunksForForest
			local night = isNight()
			flies.Rate = (wood and night) and CONFIG.fireflyRate * inWood or 0
			birdTarget = (wood and not night) and 1 or 0
			if wood and math.random() < CONFIG.soundChance then
				playOne(night and CONFIG.owlIds or CONFIG.songIds)
			end
		end
		task.wait(CONFIG.checkEvery)
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local pos = root.Position
	anchor.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
	-- keep the firefly count under the cap
	if flies.Rate * flies.Lifetime.Max > CONFIG.fireflyCap then
		flies.Rate = CONFIG.fireflyCap / flies.Lifetime.Max
	end
	-- birds fade in and out and their circle drifts after the player
	birdAlpha += (birdTarget - birdAlpha) * math.min(1, dt * 0.8)
	centre = centre:Lerp(pos, math.min(1, dt * 0.3))
	if centre.Magnitude == 0 or (centre - pos).Magnitude > 300 then
		centre = pos
	end
	local tr = 1 - birdAlpha
	for _, b in ipairs(birds) do
		b.a += b.speed * dt
		b.flap += dt * 9
		local p = centre + Vector3.new(math.cos(b.a) * b.r, b.h, math.sin(b.a) * b.r)
		local ahead = centre + Vector3.new(math.cos(b.a + 0.1) * b.r, b.h, math.sin(b.a + 0.1) * b.r)
		local cf = CFrame.lookAt(p, ahead)
		local w = math.sin(b.flap) * 0.6
		b.body.CFrame = cf
		b.wingL.CFrame = cf * CFrame.new(-0.25, 0, 0) * CFrame.Angles(0, 0, w) * CFrame.new(-0.7, 0, 0)
		b.wingR.CFrame = cf * CFrame.new(0.25, 0, 0) * CFrame.Angles(0, 0, -w) * CFrame.new(0.7, 0, 0)
		b.body.Transparency, b.wingL.Transparency, b.wingR.Transparency = tr, tr, tr
	end
end)
