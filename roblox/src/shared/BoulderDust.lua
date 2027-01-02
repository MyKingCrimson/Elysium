--!strict
-- Purpose: the earth a boulder crab throws up: where its claws break the ground, where its feet come down; the small stones that fall off its shell.
-- Dependencies: ObjectPool, QualityService, StrikeData (the dust picture), ElysiumTheme.
-- Public: ground(at) -> height?, colour? (of the world itself, never of who walks on it); puff(at, strength, colour?); shed(at, strength, size): stones and dust fall from there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local STRIKE = require(ReplicatedStorage:WaitForChild("StrikeData")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Puffs = { [0] = 4, 7, 11, 16 }, -- for strength 1, per quality level
	Seconds = { 1.1, 2.2 }, Speed = { 5, 15 }, Size = { 4, 13 }, Alpha = 0.45, Pale = 0.35,
	Wide = 7, Spare = 12, Most = 20, -- studs across; emitters kept; puffs at once
	Shed = { Stones = { [0] = 3, 6, 11, 16 }, Dust = { [0] = 0, 2, 4, 6 }, Seconds = 1.7, Pull = 45, Size = { 0.9, 2 }, Most = 9, Spare = 4 }, -- per quality level; studs a second faster every second; studs; at once
	Up = 40, Down = 70, -- studs above and below a spot in which its ground is looked for
}

local pool = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency, part.Size = "BoulderDust", true, 1, Vector3.new(CFG.Wide, 0.4, CFG.Wide)
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local dust = Instance.new("ParticleEmitter")
	dust.Name, dust.Enabled, dust.Texture = "Dust", false, "rbxassetid://" .. STRIKE.Assets.Dust
	dust.Shape, dust.ShapeStyle, dust.ShapeInOut = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Outward
	dust.Speed, dust.Drag, dust.Lifetime = NumberRange.new(CFG.Speed[1], CFG.Speed[2]), 2.4, NumberRange.new(CFG.Seconds[1], CFG.Seconds[2])
	dust.SpreadAngle, dust.Rotation, dust.RotSpeed = Vector2.new(25, 25), NumberRange.new(0, 360), NumberRange.new(-25, 25)
	dust.Acceleration, dust.LightInfluence = Vector3.new(0, 2, 0), 1
	dust.Parent = part
	return part
end, CFG.Spare)

-- stones, and the dust that hangs after them
local sheds = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency, part.Size = "BoulderShed", true, 1, Vector3.new(14, 1, 14)
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local S = CFG.Shed
	for _, name in { "Stones", "Dust" } do
		local stones = name == "Stones"
		local fall = Instance.new("ParticleEmitter")
		fall.Name, fall.Enabled, fall.Texture, fall.LightInfluence = name, false, "rbxassetid://" .. STRIKE.Assets.Dust, 1
		fall.Shape, fall.Rotation = Enum.ParticleEmitterShape.Box, NumberRange.new(0, 360)
		fall.EmissionDirection, fall.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(30, 30)
		fall.Speed, fall.Lifetime = NumberRange.new(1, 6), NumberRange.new(S.Seconds * 0.6, S.Seconds)
		fall.Acceleration = Vector3.new(0, if stones then -S.Pull else -6, 0)
		fall.Parent = part
	end
	return part
end, CFG.Shed.Spare)

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Include
local seen: Instance? = nil
local others = RaycastParams.new()
others.FilterType = Enum.RaycastFilterType.Exclude

local BoulderDust = {}
local flying, falling = 0, 0

function BoulderDust.ground(at: Vector3): (number?, Color3?)
	local map = workspace:FindFirstChild("ElysiumMap")
	local land = map and map:FindFirstChild("Ground")
	local params = rays
	if land then
		if seen ~= land then seen, rays.FilterDescendantsInstances = land, { land, workspace.Terrain } end
	else -- a test place without the map
		local skip: { Instance } = {}
		local creatures = workspace:FindFirstChild("Creatures")
		if creatures then table.insert(skip, creatures) end
		for _, player in Players:GetPlayers() do
			if player.Character then table.insert(skip, player.Character) end
		end
		others.FilterDescendantsInstances = skip
		params = others
	end
	local hit = workspace:Raycast(at + Vector3.new(0, CFG.Up, 0), Vector3.new(0, -CFG.Up - CFG.Down, 0), params)
	if not hit then return nil, nil end
	return hit.Position.Y, hit.Instance and hit.Instance:IsA("BasePart") and hit.Instance.Color or nil
end

function BoulderDust.puff(at: Vector3, strength: number, colour: Color3?)
	if flying >= CFG.Most then return end
	flying += 1
	local part = pool:take() :: Part
	part.Size = Vector3.new(CFG.Wide * strength, 0.4, CFG.Wide * strength)
	part.CFrame = CFrame.new(at + Vector3.new(0, 0.6, 0))
	local dust = part:FindFirstChild("Dust") :: ParticleEmitter
	dust.Size = NumberSequence.new(CFG.Size[1] * strength, CFG.Size[2] * strength)
	dust.Transparency = NumberSequence.new(1 - CFG.Alpha * math.min(strength, 1.4), 1)
	dust.Color = ColorSequence.new((colour or Theme.Color.Ink):Lerp(Theme.Color.Fog, CFG.Pale))
	part.Parent = workspace
	dust:Emit(math.round((CFG.Puffs[QualityService.GetLevel()] or CFG.Puffs[3]) * strength))
	task.delay(CFG.Seconds[2] + 0.1, function()
		flying -= 1
		pool:give(part)
	end)
end

function BoulderDust.shed(at: Vector3, strength: number, size: number)
	local S = CFG.Shed
	if falling >= S.Most then return end
	falling += 1
	local part, level = sheds:take() :: Part, QualityService.GetLevel()
	part.CFrame, part.Size = CFrame.new(at), Vector3.new(14, 1, 14) * size
	local stones, dust = part:FindFirstChild("Stones") :: ParticleEmitter, part:FindFirstChild("Dust") :: ParticleEmitter
	stones.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, S.Size[2] * size, (S.Size[2] - S.Size[1]) * size), NumberSequenceKeypoint.new(1, S.Size[1] * size) })
	stones.Transparency, stones.Color = NumberSequence.new(0), ColorSequence.new(Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.3))
	dust.Size, dust.Transparency = NumberSequence.new(2 * size, 7 * size), NumberSequence.new(0.7, 1)
	dust.Color = ColorSequence.new(Theme.Color.Ink:Lerp(Theme.Color.Fog, 0.6))
	part.Parent = workspace
	stones:Emit(math.round((S.Stones[level] or S.Stones[3]) * strength))
	dust:Emit(math.round((S.Dust[level] or S.Dust[3]) * strength))
	task.delay(S.Seconds + 0.1, function()
		falling -= 1
		sheds:give(part)
	end)
end

return BoulderDust
