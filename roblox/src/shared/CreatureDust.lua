--!strict
-- Purpose: the ring of dust a stamp sends out over the ground. It is what the players jump over, so it shows on every quality level and where the server says it is.
-- Dependencies: ObjectPool, QualityService, CreatureData.Ring, StrikeData (the dust picture), ElysiumTheme.
-- Public: ring(at): at = the spot on the ground it runs out from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local RING = (require(ReplicatedStorage:WaitForChild("CreatureData")) :: any).Ring
local STRIKE = require(ReplicatedStorage:WaitForChild("StrikeData")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Puffs = { [0] = 40, 60, 90, 120 }, -- per quality level
	Size = { 2.2, 5.5 }, Alpha = { 0.35, 1 }, Tint = 0.5,
	Spare = 2, -- emitters kept for the next one
}

-- A particle that begins this fast and loses half its speed `Halves` times a second runs `Far` studs in `Seconds`, as CreatureData.ringAt says.
local SPEED = RING.Far * RING.Halves * math.log(2) / (1 - 2 ^ (-RING.Halves * RING.Seconds))

local pool = POOL.new(function(): Instance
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
end, CFG.Spare)

local CreatureDust = {}

function CreatureDust.ring(at: CFrame)
	local part = pool:take() :: Part
	part.CFrame = at * CFrame.new(0, 0.6, 0)
	part.Parent = workspace
	local dust = part:FindFirstChild("Dust") :: ParticleEmitter
	dust:Emit(CFG.Puffs[QualityService.GetLevel()] or CFG.Puffs[3])
	task.delay(RING.Seconds + 0.2, function() pool:give(part) end)
end

return CreatureDust
