--!strict
-- Purpose: the thin, pale mist in which those who hold each other go: it drifts off sideways, lies over the edges of what fades and breaks its outline open.
-- Dependencies: ObjectPool, QualityService, StrikeData (the dust picture), ElysiumTheme.
-- Public: start(at, wide, high) -> mist?; stop(mist): what is in the air thins out, then the emitter goes back to the pool.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local STRIKE = require(ReplicatedStorage:WaitForChild("StrikeData")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Rate = { [0] = 5, 9, 15, 22 }, -- wisps a second, per quality level
	Seconds = { 1.6, 2.8 }, Speed = { 0.4, 1.4 }, Size = { 0.22, 0.5 }, -- of how wide the body is
	Alpha = 0.72, Drift = 2.2, Pale = 0.75, -- never a dark smoke
	Most = 6, Spare = 2, -- bodies that go at once; emitters kept
}

local pool = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency = "AmariaMist", true, 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local mist = Instance.new("ParticleEmitter")
	mist.Name, mist.Enabled, mist.Texture = "Mist", false, "rbxassetid://" .. STRIKE.Assets.Dust
	mist.Shape, mist.ShapeStyle, mist.ShapeInOut = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, Enum.ParticleEmitterShapeInOut.Outward
	mist.Speed, mist.Lifetime, mist.Drag = NumberRange.new(CFG.Speed[1], CFG.Speed[2]), NumberRange.new(CFG.Seconds[1], CFG.Seconds[2]), 0.6
	mist.SpreadAngle, mist.Rotation, mist.RotSpeed = Vector2.new(180, 20), NumberRange.new(0, 360), NumberRange.new(-12, 12)
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, CFG.Alpha), NumberSequenceKeypoint.new(1, 1) })
	mist.Color = ColorSequence.new(Theme.Color.Fog:Lerp(Theme.Color.Ink, CFG.Pale))
	mist.LightInfluence = 1
	mist.Parent = part
	return part
end, CFG.Spare)

local AmariaMist = {}
local flying = 0

function AmariaMist.start(at: CFrame, wide: number, high: number): Instance?
	if flying >= CFG.Most then return nil end
	flying += 1
	local part = pool:take() :: Part
	part.Size, part.CFrame = Vector3.new(wide, high, wide * 0.7), at * CFrame.new(0, high / 2, 0)
	local mist = part:FindFirstChild("Mist") :: ParticleEmitter
	mist.Size = NumberSequence.new(CFG.Size[1] * wide, CFG.Size[2] * wide)
	mist.Acceleration = at.RightVector * CFG.Drift
	mist.Rate = CFG.Rate[QualityService.GetLevel()] or CFG.Rate[1]
	part.Parent = workspace
	mist.Enabled = true
	return part
end

function AmariaMist.stop(part: Instance)
	local mist = part:FindFirstChild("Mist") :: ParticleEmitter
	mist.Enabled = false
	task.delay(CFG.Seconds[2], function()
		flying -= 1
		pool:give(part)
	end)
end

return AmariaMist
