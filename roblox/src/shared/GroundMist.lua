--!strict
-- Purpose: low ground mist round the player: a small pool of invisible boxes with flat, slow particle sheets.
-- Dependencies: QualityConfig levels (via the level FogService passes in). Driven only by FogService.
-- Public: start(level), stop(), setAmount(amount 0..1, colour), setQuality(level), stats().
--
-- Cost control: particle budget and box count come from the quality level (0 = none: the
-- Atmosphere alone carries the fog there); boxes are re-placed a few per tick at CFG.Hz,
-- never every frame; emitters are disabled whenever there is no mist. Sheets lie flat
-- (cheap at grazing angles); camera-facing puffs, the expensive overdraw, only at level 3.
-- Valleys and water get more of the budget, so mist gathers where it would in life.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local GroundMist = {}

local CFG = {
	Hz = 4, -- updates per second
	PlacePerTick = 2, -- most boxes moved in one update (raycasts are spread out)
	Radius = 75, -- studs round the player the boxes sit in
	Recall = 1.25, -- a box further than Radius * Recall is moved back near the player
	BoxSize = 36, -- studs across one box
	LayerHeight = 1.4, -- studs of the box (sheets spawn inside it)
	Lifetime = { 9, 14 },
	SheetSize = { 12, 20 },
	PuffSize = { 7, 11 },
	PuffSquash = -1.7, -- negative = wider and flatter puffs
	SheetAlpha = { 0.8, 0.84 }, -- transparency at the sheet's fullest (in, out)
	PuffAlpha = { 0.88, 0.9 },
	ValleyDepth = 6, -- studs below the player's ground that counts as a valley
	ValleyBonus = 0.6,
	WaterBonus = 0.8,
	WaterRadius = 45,
	WaterFolders = { { "ElysiumMap", "Water" } }, -- parts that count as water (Terrain water counts by material)
	-- what the mist lies on: Terrain, and parts under these Workspace children that carry a
	-- Ground attribute (the remade world's low-poly facets). A roof or a tree is not ground.
	GroundRoots = { "ElysiumMap" },
	-- share of the budget by the facet's Ground attribute: mist pools on meadows and river
	-- beds, thins on bare rock, snow and ash (no attribute = 1)
	GroundBias = { Grass = 1, Earth = 0.9, Bed = 1.2, Sand = 0.8, Rock = 0.35, Snow = 0.3, Ash = 0.25 },
	Texture = "rbxasset://textures/particles/smoke_main.dds",
	RateStep = 0.05, -- relative rate change worth writing to an emitter
	ColourStep = 0.02, -- colour change worth writing
}
GroundMist.CFG = CFG

-- By QualityService level (0..3).
local QUALITY: { [number]: { Boxes: number, MaxParticles: number, Puffs: boolean } } = {
	[0] = { Boxes = 0, MaxParticles = 0, Puffs = false },
	[1] = { Boxes = 4, MaxParticles = 50, Puffs = false },
	[2] = { Boxes = 7, MaxParticles = 110, Puffs = false },
	[3] = { Boxes = 10, MaxParticles = 180, Puffs = true },
}
GroundMist.Quality = QUALITY

type Box = {
	part: Part,
	sheet: ParticleEmitter,
	puff: ParticleEmitter?,
	mult: number,
	placed: boolean,
	rate: number,
}

local Q = QUALITY[2]
local folder: Folder? = nil
local boxes: { Box } = {}
local amount = 0
local colour = Color3.new(1, 1, 1)
local started = false
local clock = 0
local connections: { RBXScriptConnection } = {}
local rng = Random.new()
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = false
local waterParams = OverlapParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function numRange(r: { number }): NumberRange
	return NumberRange.new(r[1], r[2])
end

local function makeEmitter(parent: Part, puff: boolean): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = CFG.Texture
	e.Rate = 0
	e.Enabled = false
	e.Lifetime = numRange(CFG.Lifetime)
	e.Speed = NumberRange.new(0.1, 0.35)
	e.SpreadAngle = Vector2.new(20, 20)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-4, 4)
	e.Drag = 0.08
	e.WindAffectsDrag = true -- drifts with workspace.GlobalWind (WindField)
	e.LightInfluence = 0.65
	e.LightEmission = 0.04
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	local s = if puff then CFG.PuffSize else CFG.SheetSize
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, s[1] * 0.8, s[1] * 0.15),
		NumberSequenceKeypoint.new(1, s[2], s[2] * 0.15),
	})
	local a = if puff then CFG.PuffAlpha else CFG.SheetAlpha
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, a[1]),
		NumberSequenceKeypoint.new(0.7, a[2]),
		NumberSequenceKeypoint.new(1, 1),
	})
	if puff then
		e.Orientation = Enum.ParticleOrientation.FacingCamera
		e.Squash = NumberSequence.new(CFG.PuffSquash)
	else
		-- velocity is upwards, so "perpendicular" lays the sheet flat on the ground
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	end
	e.Color = ColorSequence.new(colour)
	e.Parent = parent
	return e
end

local function makeBox(): Box
	local p = Instance.new("Part")
	p.Name = "MistBox"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(CFG.BoxSize, CFG.LayerHeight, CFG.BoxSize)
	p.Parent = folder
	return {
		part = p,
		sheet = makeEmitter(p, false),
		puff = if Q.Puffs then makeEmitter(p, true) else nil,
		mult = 1,
		placed = false,
		rate = 0,
	}
end

local function destroyBox(b: Box)
	b.part:Destroy()
end

local function findPath(path: { string }): Instance?
	local node: Instance? = workspace
	for _, n in ipairs(path) do
		node = node and node:FindFirstChild(n)
	end
	return node
end

local function refreshGround()
	local list: { Instance } = { workspace.Terrain }
	for _, name in ipairs(CFG.GroundRoots) do
		local root = workspace:FindFirstChild(name)
		if root then table.insert(list, root) end
	end
	groundParams.FilterDescendantsInstances = list
end

local function waterNear(pos: Vector3): boolean
	local list: { Instance } = {}
	for _, path in ipairs(CFG.WaterFolders) do
		local node = findPath(path)
		if node then table.insert(list, node) end
	end
	if #list == 0 then return false end
	waterParams.FilterDescendantsInstances = list
	local ok, parts = pcall(function()
		return workspace:GetPartBoundsInRadius(pos, CFG.WaterRadius, waterParams)
	end)
	return ok and #parts > 0
end

local function feet(): (Vector3, number)
	local plr = Players.LocalPlayer
	local c = plr and plr.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position, root.Position.Y - 3
	end
	local cam = workspace.CurrentCamera
	local p = if cam then cam.CFrame.Position else Vector3.zero
	return p, p.Y - 5
end

-- Put a box on the ground somewhere in the ring round the player.
local function place(b: Box, here: Vector3, feetY: number)
	for _ = 1, 3 do
		local a = rng:NextNumber() * math.pi * 2
		local d = CFG.Radius * math.sqrt(rng:NextNumber(0.04, 1))
		local x, z = here.X + math.cos(a) * d, here.Z + math.sin(a) * d
		local hit = workspace:Raycast(Vector3.new(x, feetY + 60, z), Vector3.new(0, -200, 0), groundParams)
		local kind = hit and hit.Instance:GetAttribute("Ground")
		if hit and (hit.Instance == workspace.Terrain or typeof(kind) == "string") then
			local y = hit.Position.Y
			b.part.CFrame = CFrame.new(x, y + CFG.LayerHeight / 2 + 0.2, z)
			local valley = smoothstep(0, CFG.ValleyDepth, feetY - y)
			local onWater = hit.Material == Enum.Material.Water or waterNear(hit.Position)
			local bias: number = if typeof(kind) == "string" then (CFG.GroundBias :: { [string]: number })[kind] or 1 else 1
			b.mult = (1 + valley * CFG.ValleyBonus + (if onWater then CFG.WaterBonus else 0)) * bias
			b.placed = true
			return
		end
	end
	b.placed = false
end

local function setRate(e: ParticleEmitter, r: number)
	e.Rate = r
	e.Enabled = r > 0
end

local function update()
	if amount <= 0.01 then
		for _, b in ipairs(boxes) do
			if b.rate > 0 then
				b.rate = 0
				setRate(b.sheet, 0)
				if b.puff then setRate(b.puff, 0) end
			end
		end
		return
	end
	local here, feetY = feet()
	local moved = 0
	local totalMult = 0
	for _, b in ipairs(boxes) do
		local p = b.part.Position
		local far = Vector2.new(p.X - here.X, p.Z - here.Z).Magnitude > CFG.Radius * CFG.Recall
		if (not b.placed or far) and moved < CFG.PlacePerTick then
			place(b, here, feetY)
			moved += 1
		end
		if b.placed then totalMult += b.mult end
	end
	-- particles alive ~= rate * lifetime; the emitters of all boxes share the budget
	local life = (CFG.Lifetime[1] + CFG.Lifetime[2]) / 2
	local emitters = if Q.Puffs then 2 else 1
	local perMult = if totalMult > 0 then Q.MaxParticles * amount / (totalMult * life * emitters) else 0
	for _, b in ipairs(boxes) do
		local r = if b.placed then perMult * b.mult else 0
		if math.abs(r - b.rate) > CFG.RateStep * math.max(b.rate, 0.01) then
			b.rate = r
			setRate(b.sheet, r)
			if b.puff then setRate(b.puff, r) end
		end
	end
end

local function rebuild()
	for _, b in ipairs(boxes) do
		destroyBox(b)
	end
	table.clear(boxes)
	if not started then return end
	for _ = 1, Q.Boxes do
		table.insert(boxes, makeBox())
	end
end

function GroundMist.setQuality(level: number)
	local nq = QUALITY[math.clamp(math.floor(level), 0, 3)]
	if nq == Q then return end
	Q = nq
	rebuild()
end

-- Mist share 0..1 and its colour (the design system's fog tint), from FogService.
function GroundMist.setAmount(a: number, c: Color3?)
	amount = math.clamp(a, 0, 1)
	if not c then return end
	local d = math.abs(c.R - colour.R) + math.abs(c.G - colour.G) + math.abs(c.B - colour.B)
	if d < CFG.ColourStep then return end
	colour = c
	local cs = ColorSequence.new(c)
	for _, b in ipairs(boxes) do
		b.sheet.Color = cs
		if b.puff then b.puff.Color = cs end
	end
end

function GroundMist.stats()
	local placed, rate = 0, 0
	for _, b in ipairs(boxes) do
		if b.placed then placed += 1 end
		rate += b.rate * (if b.puff then 2 else 1)
	end
	local life = (CFG.Lifetime[1] + CFG.Lifetime[2]) / 2
	return { boxes = #boxes, placed = placed, amount = amount, particles = math.floor(rate * life + 0.5), cap = Q.MaxParticles }
end

-- the ground streams in and out, and the map may be rebuilt: refresh when its root changes
local function onRootChanged(child: Instance)
	if table.find(CFG.GroundRoots, child.Name) then refreshGround() end
end

function GroundMist.start(level: number)
	if started then return end
	started = true
	local f = Instance.new("Folder")
	f.Name = "ClientMist"
	f.Parent = workspace
	folder = f
	refreshGround()
	table.insert(connections, workspace.ChildAdded:Connect(onRootChanged))
	table.insert(connections, workspace.ChildRemoved:Connect(onRootChanged))
	Q = QUALITY[math.clamp(math.floor(level), 0, 3)]
	rebuild()
	-- no shared Scheduler exists yet (SYSTEMS.md); one throttled Heartbeat stands in for its slow tier
	table.insert(connections, RunService.Heartbeat:Connect(function(dt: number)
		clock += dt
		if clock < 1 / CFG.Hz then return end
		clock = 0
		update()
	end))
end

function GroundMist.stop()
	if not started then return end
	started = false
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
	rebuild()
	if folder then folder:Destroy() end
	folder = nil
	amount = 0
end

return GroundMist
