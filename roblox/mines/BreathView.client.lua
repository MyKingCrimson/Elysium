--!strict
-- Purpose: what one sees and hears of the Diamond Cave's breath: rumble and dust, then rising sparks, warm mist and a wave of light through the seams.
-- Dependencies: MineConfig.Mines.<Site>.breath; attributes NearMine (player), BreathAt and BreathFor (the mine's model, set by MineBreath); GeodeGlow lights what carries the tag CaveGlow (attribute Boost); player attribute Quality (0 to 3).
-- Public: none. Two emitters and one light per breathing mine, made once, asleep while no breath is on.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local G = require(ReplicatedStorage:WaitForChild("Mines"):WaitForChild("MineConfig")) :: any

local CFG = {
	Sparks = { [0] = 14, [1] = 40, [2] = 80, [3] = 130 }, Mist = { [0] = 0, [1] = 4, [2] = 8, [3] = 12 }, -- a second, by quality; 0 still shows when to step in
	Wave = 46, Band = 30, Boost = 1.5, -- studs a second up the seams, how wide the bright part is, how much brighter
	Warm = Color3.fromRGB(255, 142, 62), Ash = Color3.fromRGB(150, 104, 84),
	Light = 3.2, Step = 0.1,
	Rumble = "rbxasset://sounds/impact_water.mp3", RumbleSpeed = 0.22, RumbleVolume = 0.7, -- a deep, slow version of a sound every player has already
}
local player = Players.LocalPlayer
local turn = 0 -- a new mine ends the watch over the old one
local clear: (() -> ())? = nil

local function quality(): number
	local q = player:GetAttribute("Quality")
	return if type(q) == "number" then math.clamp(math.floor(q), 0, 3) else 2
end

local function emitter(parent: BasePart, set: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in set do (e :: any)[k] = v end
	e.Enabled, e.EmissionDirection, e.Shape, e.ShapeStyle = false, Enum.NormalId.Top, Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = parent
	return e
end

local function watch(site: string, mine: number)
	local b = G.Mines[site] and G.Mines[site].breath
	local home = b and workspace:WaitForChild("Mines", 20)
	local model = home and home:WaitForChild(site, 20)
	if not model or turn ~= mine then return end
	local origin = model:GetAttribute("Origin") :: CFrame
	local tall = b.crown[2] - b.low
	local box = Instance.new("Part")
	box.Name, box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch, box.Transparency, box.CastShadow = "Breath", true, false, false, false, 1, false
	box.Size, box.CFrame = Vector3.new(b.reach * 1.5, tall * 0.5, b.reach * 1.5), origin * CFrame.new(b.axis[1], b.low + tall * 0.25, b.axis[2])
	local sparks = emitter(box, { Color = ColorSequence.new(CFG.Warm), LightEmission = 1, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0.05) }), Lifetime = NumberRange.new(1.6, 2.8), Speed = NumberRange.new(26, 40), SpreadAngle = Vector2.new(5, 5), Acceleration = Vector3.new(0, 4, 0), Drag = 0.2 })
	local mist = emitter(box, { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(CFG.Ash), LightEmission = 0.2, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 15) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.84), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(2.4, 3.6), Speed = NumberRange.new(18, 28), SpreadAngle = Vector2.new(6, 6), RotSpeed = NumberRange.new(-14, 14), Rotation = NumberRange.new(0, 360) })
	local lamp = Instance.new("Part")
	lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.Transparency, lamp.Size = true, false, false, false, 1, Vector3.one
	lamp.CFrame = origin * CFrame.new(b.axis[1], b.low + 10, b.axis[2])
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows, glow.Enabled = CFG.Warm, 60, 0, false, false
	glow.Parent = lamp
	local hum = Instance.new("Sound")
	hum.SoundId, hum.PlaybackSpeed, hum.Volume, hum.Looped, hum.RollOffMaxDistance = CFG.Rumble, CFG.RumbleSpeed, 0, true, 260
	hum.Parent = lamp
	box.Parent, lamp.Parent = workspace.CurrentCamera, workspace.CurrentCamera

	local function gems(f: (BasePart, number) -> ())
		for _, p in CollectionService:GetTagged("CaveGlow") do
			if p:IsA("BasePart") and p:IsDescendantOf(model) then f(p, origin:PointToObjectSpace(p.Position).Y - b.low) end
		end
	end
	local playing = false
	local function play()
		if playing then return end
		playing = true
		hum:Play()
		glow.Enabled = quality() >= 1
		while turn == mine and model.Parent do
			local t = workspace:GetServerTimeNow() - (model:GetAttribute("BreathAt") or 0)
			local long = model:GetAttribute("BreathFor") or b.blow
			if t > long + 3 then break end
			local q = quality()
			local warn_ = math.clamp(1 + t / b.warn, 0, 1) -- 0 to 1 while it rumbles
			local out = math.clamp((long + 3 - t) / 3, 0, 1)
			sparks.Enabled, mist.Enabled = t < long, t > -1 and t < long and CFG.Mist[q] > 0
			sparks.Rate, mist.Rate = CFG.Sparks[q] * (if t < 0 then 0.12 * warn_ else 1), CFG.Mist[q]
			hum.Volume = CFG.RumbleVolume * warn_ * out
			local rise = math.max(t, 0) * CFG.Wave
			lamp.CFrame = origin * CFrame.new(b.axis[1], b.low + 10 + math.min(rise, tall * 0.7), b.axis[2])
			glow.Brightness = CFG.Light * out * (if t < 0 then 0.35 * warn_ else 1)
			gems(function(p, y)
				local k = if t < 0 then math.clamp(1 - y / 40, 0, 1) * 0.4 * warn_ else math.clamp(1 - math.max(y - rise, (rise - y) / 4, 0) / CFG.Band, 0, 1)
				p:SetAttribute("Boost", CFG.Boost * k * out)
			end)
			task.wait(CFG.Step)
		end
		sparks.Enabled, mist.Enabled, glow.Enabled = false, false, false
		hum:Stop()
		gems(function(p) p:SetAttribute("Boost", nil) end)
		playing = false
	end
	local again = model:GetAttributeChangedSignal("BreathAt"):Connect(function() task.spawn(play) end)
	if (model:GetAttribute("BreathAt") or 0) + b.blow > workspace:GetServerTimeNow() then task.spawn(play) end -- somebody who comes in while it blows
	clear = function()
		again:Disconnect()
		box:Destroy()
		lamp:Destroy()
	end
end

local function near()
	turn += 1
	if clear then clear() end
	clear = nil
	local site = player:GetAttribute("NearMine")
	if type(site) == "string" then task.spawn(watch, site, turn) end
end
player:GetAttributeChangedSignal("NearMine"):Connect(near)
near()
