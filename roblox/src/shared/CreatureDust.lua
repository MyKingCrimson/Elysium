--!strict
-- Purpose: the ring of dust a stamp sends out over the ground. It is what the players jump over, so it shows on every quality level and where the server says it is.
-- Dependencies: ObjectPool, QualityService, CreatureData.Ring, StrikeData (the dust picture), ElysiumTheme, WorldTouch (if the place has it).
-- Public: ring(at): at = the spot on the ground it runs out from; line(from, to): what a feeler throws up along the ground it comes down on; round(at, radius); grass(kind, at, options).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local RING = (require(ReplicatedStorage:WaitForChild("CreatureData")) :: any).Ring
local STRIKE = require(ReplicatedStorage:WaitForChild("StrikeData")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Puffs = { [0] = 40, 60, 90, 120 }, -- per quality level
	Size = { 2.2, 5.5 }, Alpha = { 0.35, 1 }, Tint = 0.5,
	Spare = 8, -- emitters kept for the next one
	Round = 8, -- lines round something large
	Line = { Puffs = { [0] = 8, 14, 22, 30 }, Speed = { 3, 9 }, Seconds = { 0.6, 1.2 }, Wide = 1.6, Grass = 0.6 },
}

-- A particle that begins this fast and loses half its speed `Halves` times a second runs `Far` studs in `Seconds`, as CreatureData.ringAt says.
local SPEED = RING.Far * RING.Halves * math.log(2) / (1 - 2 ^ (-RING.Halves * RING.Seconds))

local function emitter(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency = "StampRing", true, 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Size = Vector3.new(2 * RING.From, 0.4, 2 * RING.From)
	local dust = Instance.new("ParticleEmitter")
	dust.Name, dust.Enabled = "Dust", false
	dust.Texture = "rbxassetid://" .. STRIKE.Assets.Dust
	dust.Shape, dust.ShapeStyle, dust.ShapeInOut = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Outward
	dust.ShapePartial = 1
	dust.Speed, dust.Drag, dust.Lifetime = NumberRange.new(SPEED), RING.Halves, NumberRange.new(RING.Seconds)
	dust.SpreadAngle, dust.Rotation, dust.RotSpeed = Vector2.new(0, 0), NumberRange.new(0, 360), NumberRange.new(-40, 40)
	dust.Size = NumberSequence.new(CFG.Size[1], CFG.Size[2])
	dust.Transparency = NumberSequence.new(CFG.Alpha[1], CFG.Alpha[2])
	dust.Color = ColorSequence.new(Theme.Color.Ink:Lerp(Theme.Color.Fog, CFG.Tint))
	dust.LightInfluence = 1
	dust.Parent = part
	return part
end
local pool = POOL.new(emitter, 2)

local lines = POOL.new(function(): Instance
	local part = emitter() :: Part
	part.Name = "BlowDust"
	local dust = part:FindFirstChild("Dust") :: ParticleEmitter
	dust.Shape, dust.ShapeStyle, dust.ShapePartial = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, 1
	dust.Speed, dust.Drag, dust.Lifetime = NumberRange.new(CFG.Line.Speed[1], CFG.Line.Speed[2]), 3, NumberRange.new(CFG.Line.Seconds[1], CFG.Line.Seconds[2])
	dust.SpreadAngle, dust.EmissionDirection = Vector2.new(70, 70), Enum.NormalId.Top
	return part
end, CFG.Spare)

local CreatureDust = {}

-- The grass thread's WorldTouch, if the place has it: grass bends and lies down where something heavy comes down.
function CreatureDust.grass(kind: string, at: Vector3, options: { [string]: any })
	local module = ReplicatedStorage:FindFirstChild("WorldTouch")
	if module then (require(module) :: any).send(kind, at, options) end
end

function CreatureDust.ring(at: CFrame)
	CreatureDust.grass("Blast", at.Position, { Size = RING.From + RING.Far, Strength = 1, Seconds = RING.Seconds })
	local part = pool:take() :: Part
	part.CFrame = at * CFrame.new(0, 0.6, 0)
	part.Parent = workspace
	local dust = part:FindFirstChild("Dust") :: ParticleEmitter
	dust:Emit(CFG.Puffs[QualityService.GetLevel()] or CFG.Puffs[3])
	task.delay(RING.Seconds + 0.2, function() pool:give(part) end)
end

function CreatureDust.line(from: Vector3, to: Vector3)
	CreatureDust.grass("Blast", from:Lerp(to, 0.5), { Size = (to - from).Magnitude / 2 + 2, Strength = CFG.Line.Grass })
	local part = lines:take() :: Part
	part.Size = Vector3.new(CFG.Line.Wide, 0.2, (to - from).Magnitude)
	part.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
	part.Parent = workspace
	local dust = part:FindFirstChild("Dust") :: ParticleEmitter
	dust:Emit(CFG.Line.Puffs[QualityService.GetLevel()] or CFG.Line.Puffs[3])
	task.delay(CFG.Line.Seconds[2] + 0.2, function() lines:give(part) end)
end

-- All round something large that falls shut or bursts.
function CreatureDust.round(at: CFrame, radius: number)
	local sides = CFG.Round
	for k = 1, sides do
		local a, b = (k - 0.4) * 2 * math.pi / sides, (k + 0.4) * 2 * math.pi / sides
		CreatureDust.line(at * Vector3.new(radius * math.cos(a), 0.3, radius * math.sin(a)), at * Vector3.new(radius * math.cos(b), 0.3, radius * math.sin(b)))
	end
end

return CreatureDust
