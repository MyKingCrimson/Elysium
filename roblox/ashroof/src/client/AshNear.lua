--!strict
-- Purpose: what the eye sees close by under the roof of ash: flakes falling on the deck, and thin amber lights on the wave crests round the ships' lanterns.
-- Dependencies: AshRoof (Config.Fall, .Glint), Sea, SeaClock, WindField, ElysiumTheme.AshRoof, ShipClient.Wakes (to keep off the hulls), SeaRender.lanterns (their light on the black water; both may be missing). Client only.
-- Public: start(parent), step(dt, eye, quality, over), stop(), lanterns() -> attachments, stats().
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local AshRoof = require(ReplicatedStorage:WaitForChild("AshRoof")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaClock = require(ReplicatedStorage:WaitForChild("SeaClock")) :: any
local WindField = require(ReplicatedStorage:WaitForChild("WindField")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local FALL, GLINT = AshRoof.Config.Fall, AshRoof.Config.Glint
local LOOK = Theme.AshRoof
local BLACK = Color3.new(0, 0, 0)
local SLOPE = GLINT.Slope

type Glint = { part: BasePart, born: number, life: number, at: Vector3, rise: number, turn: CFrame, shine: number }

local Near = {}
local holder: Folder? = nil
local cloud: BasePart? = nil
local flakes: ParticleEmitter? = nil
local slots: { Glint } = {}
local lamps: { Attachment } = {}
local shipsAt: Instance? = nil
local wakes: { any } = {}
local render: any = nil -- SeaRender, when it knows lanterns
local spots: { { x: number, y: number, z: number } } = {} -- where they are now, read by SeaRender
local told = false
local looked, lit, rate = 0, 0, -1
local random = Random.new()

local function buildFlakes(into: Instance): ParticleEmitter
	local box = Instance.new("Part")
	box.Name = "AshFall"
	box.Anchored, box.CanCollide, box.CanTouch, box.CanQuery, box.CastShadow = true, false, false, false, false
	box.Size, box.Transparency = FALL.Box, 1
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color = FALL.Picture, ColorSequence.new(LOOK.flake)
	e.LightInfluence, e.LightEmission = 1, 0 -- ash does not shine: it is seen where a lantern or a fire reaches it
	e.Lifetime, e.Speed = NumberRange.new(FALL.Life[1], FALL.Life[2]), NumberRange.new(FALL.Speed[1], FALL.Speed[2])
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, FALL.Size[1], 0), NumberSequenceKeypoint.new(1, FALL.Size[2], FALL.Size[2] / 2) })
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-FALL.Spin, FALL.Spin)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Rate, e.Enabled = 0, false
	e.Parent = box
	box.Parent = into
	cloud = box
	return e
end

-- Which lanterns burn near the eye. The folder holds one model a ship.
local function look(eye: Vector3)
	table.clear(lamps)
	shipsAt = shipsAt or workspace:FindFirstChild(GLINT.Ships)
	if not shipsAt then return end
	for _, ship in shipsAt:GetChildren() do
		-- far ships are not searched; a ship can carry several lanterns
		if not ship:IsA("Model") or (ship:GetPivot().Position - eye).Magnitude > GLINT.Ship then continue end
		for _, lantern in ship:GetDescendants() do
			if lantern.Name ~= GLINT.Lantern or not lantern:IsA("Attachment") then continue end
			local light = lantern:FindFirstChildOfClass("PointLight")
			-- on the lowest quality the light itself is off and only the glass glows
			if light and (light.Enabled or lantern.Parent.Material == Enum.Material.Neon) and (lantern.WorldPosition - eye).Magnitude < GLINT.Reach * 3 then
				table.insert(lamps, lantern)
			end
		end
	end
end

local function onHull(x: number, z: number): boolean
	for _, w in wakes do
		local dx, dz, s, c = x - w.x, z - w.z, math.sin(w.yaw), math.cos(w.yaw)
		if math.abs(dx * s + dz * c) < w.length / 2 and math.abs(dx * c - dz * s) < w.beam / 2 then return true end
	end
	return false
end

-- A new place for a glint: the one that shines most out of a few on the water round a lantern.
local function bear(g: Glint, now: number, eye: Vector3)
	local lamp = lamps[random:NextInteger(1, #lamps)].WorldPosition
	local best, at, normal = GLINT.Least, nil :: Vector3?, Vector3.yAxis
	for _ = 1, GLINT.Tries do
		local a, r = random:NextNumber(0, 2 * math.pi), GLINT.Reach * random:NextNumber()
		local x, z = lamp.X + math.cos(a) * r, lamp.Z + math.sin(a) * r
		if not onHull(x, z) then
			local y = Sea.height(x, z, now)
			local n = Vector3.new(y - Sea.height(x + SLOPE, z, now), SLOPE, y - Sea.height(x, z + SLOPE, now)).Unit
			local p = Vector3.new(x, y, z)
			local shine = AshRoof.glint(p, n, lamp, eye)
			if shine > best then
				best, at, normal = shine, p, n
			end
		end
	end
	g.born, g.life = now, random:NextNumber(GLINT.Life[1], GLINT.Life[2])
	g.shine = if at then math.min(best, 1) else 0
	if at then
		g.at, g.rise = at + normal * GLINT.Lift, (Sea.height(at.X, at.Z, now + g.life) - at.Y) / g.life
		-- it lies along the crest: level, across the slope; on flat water across the view
		local away = at - eye
		local along = if normal.Y < 0.999 then normal:Cross(Vector3.yAxis) else Vector3.new(-away.Z, 0, away.X)
		g.turn = CFrame.lookAlong(Vector3.zero, along.Unit, normal)
		g.part.Size = Vector3.new(GLINT.Thin, GLINT.Thin / 3, GLINT.Long[1] + (GLINT.Long[2] - GLINT.Long[1]) * random:NextNumber())
	end
end

local function glints(eye: Vector3, count: number)
	local now = SeaClock.now()
	local born = 0
	for i, g in slots do
		local k = (now - g.born) / g.life
		if (k >= 1 or k < 0) and i <= count and born < GLINT.Births and #lamps > 0 then
			born += 1
			bear(g, now, eye)
			k = 0
		end
		local shine = if k < 1 and k >= 0 then g.shine * 4 * k * (1 - k) * lit else 0
		if shine > 0.01 then
			g.part.Color = BLACK:Lerp(LOOK.glint, shine)
			g.part.Transparency = 1 - math.min(shine * 1.5, 1)
			g.part.CFrame = g.turn + (g.at + Vector3.yAxis * g.rise * (now - g.born))
		elseif g.part.Transparency < 1 then
			g.part.Transparency = 1
		end
	end
end

-- The sea paints their light on the water itself; it keeps the list and reads it every frame.
local function tell(dark: boolean)
	if not render then return end
	local want = dark and #lamps > 0
	while #spots > #lamps do table.remove(spots) end
	for i, lamp in lamps do
		local p = lamp.WorldPosition
		local s = spots[i] or { x = 0, y = 0, z = 0 }
		s.x, s.y, s.z = p.X, p.Y, p.Z
		spots[i] = s
	end
	if want ~= told then
		told = want
		render.lanterns("AshNear", if want then spots else nil)
	end
end

function Near.start(parent: Instance)
	if holder then return end
	local f = Instance.new("Folder")
	f.Name = "Near"
	flakes = buildFlakes(f)
	for i = 1, GLINT.Count[#GLINT.Count] do
		local p = Instance.new("Part")
		p.Name = "LanternGlint"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material, p.Transparency = Enum.Material.Neon, 1
		p.Parent = f
		slots[i] = { part = p, born = 0, life = 1, at = Vector3.zero, rise = 0, turn = CFrame.identity, shine = 0 }
	end
	holder, looked, rate = f, 0, -1
	f.Parent = parent
	task.spawn(function()
		local ships = ReplicatedStorage:FindFirstChild("Ships")
		local client = ships and ships:FindFirstChild("ShipClient")
		if client then
			wakes = (require(client) :: any).Wakes or wakes
		end
		local sea = Players.LocalPlayer:WaitForChild("PlayerScripts"):FindFirstChild("SeaRender", true)
		local found = sea and require(sea) :: any
		render = if found and found.lanterns then found else nil
	end)
end

-- Once a frame while ash hangs over the eye; `over` = the eye is above the water.
function Near.step(dt: number, eye: Vector3, quality: number, over: boolean)
	local e, box = flakes, cloud
	if not e or not box then return end
	local G = AshRoof.gloom
	local thick = if over then math.clamp((G - FALL.From) / (1 - FALL.From), 0, 1) else 0
	local want = math.floor(FALL.Rate[quality + 1] * thick + 0.5)
	if want ~= rate then
		rate = want
		e.Rate, e.Enabled = want, want > 0
	end
	if want > 0 then
		local facing = workspace.CurrentCamera.CFrame.LookVector
		local wind = WindField.vector(eye.X, eye.Z) * FALL.Wind
		box.CFrame = CFrame.new(eye + Vector3.new(facing.X * FALL.Ahead, FALL.Above, facing.Z * FALL.Ahead) - wind * FALL.Life[1] / 2)
		e.Acceleration = wind
	end
	lit = math.clamp((AshRoof.light - GLINT.From) / (1 - GLINT.From), 0, 1)
	looked -= dt
	if lit > 0 and looked <= 0 then
		looked = GLINT.Every
		look(eye)
	end
	tell(lit > 0)
	glints(eye, if lit > 0 then GLINT.Count[quality + 1] else 0)
end

-- Where lanterns burn near the eye: for whoever lights the water (SeaRender).
function Near.lanterns(): { Attachment }
	return lamps
end

function Near.stop()
	if not holder then return end
	holder:Destroy()
	table.clear(slots)
	table.clear(lamps)
	tell(false)
	holder, cloud, flakes, shipsAt, lit, rate = nil, nil, nil, nil, 0, -1
end

function Near.stats(): { [string]: any }
	local on = 0
	for _, g in slots do
		if g.part.Transparency < 1 then on += 1 end
	end
	return { flakes = rate, glints = on, lanterns = #lamps }
end

return Near
