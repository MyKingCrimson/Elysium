--!strict
-- Purpose: how a modelled vein breaks, played on one player's machine: dark cracks, lit cracks, a piece falls, the burst, growing back.
-- Dependencies: veins built by WorkplaceModels.vein (meshes with the attribute "Piece"; the vein's own light colour in the attribute "Shine").
-- Public API: CFG, owns(vein), stage(vein, 0-3), burst(vein), hide(vein), whole(vein, seconds?), forget(vein)

local TweenService = game:GetService("TweenService")

local VeinLook = {}

VeinLook.CFG = {
	Dim = { [0] = 0.72, [1] = 0.55, [2] = 0.25, [3] = 0 } :: { [number]: number }, -- how far the light in the gap is turned down at each stage
	Fire = { [0] = 1, [1] = 1.3, [2] = 2.4, [3] = 3.6 } :: { [number]: number }, -- how strongly the light in the foot shines through ore and stone (EmissiveStrength)
	CrackDark = Color3.fromHex("#14110f"),
	Fall = 0.45, -- seconds until the first piece lies on the ground
	FallOut = 0.55, -- how far from the vein it lands, as a share of its distance from the middle, plus its own width
	Lie = 2.5, -- seconds it lies there
	Fade = 0.5,
	Open = 4, -- degrees the other pieces lean out once the first one is gone
	Fly = 0.5, FlyOut = 5, FlyUp = 2.4, -- the burst
	Flash = 0.12, -- seconds the light burns white in the burst
	FlashLight = 9, FlashRange = 26, -- the lamp that goes off with it
	Star = 0.75, -- the star of light, as a share of the vein's width
	Sparks = { [0] = 8, [1] = 16, [2] = 28, [3] = 40 } :: { [number]: number }, -- by the player's Quality
	Splinters = { [0] = 0, [1] = 5, [2] = 9, [3] = 12 } :: { [number]: number },
	SplinterFly = 0.7, SplinterOut = 9,
	Grow = 1.4, GrowFrom = 0.2,
}
local CFG = VeinLook.CFG

type Home = { part: BasePart, cf: CFrame, size: Vector3 }
type State = { pieces: { [string]: Home }, skins: { SurfaceAppearance }, stage: number, gone: boolean, turn: number, foot: Vector3 }

local states: { [Instance]: State } = setmetatable({}, { __mode = "k" }) :: any

function VeinLook.owns(vein: Instance): boolean
	return vein:GetAttribute("Shine") ~= nil and vein:FindFirstChild("Stone") ~= nil
end

local function stateOf(vein: Instance): State
	local s = states[vein]
	if not s then
		local pieces: { [string]: Home } = {}
		local skins: { SurfaceAppearance } = {}
		for _, d in ipairs(vein:GetChildren()) do
			local piece = d:GetAttribute("Piece")
			if piece and d:IsA("BasePart") then
				pieces[piece] = { part = d, cf = d.CFrame, size = d.Size }
				local skin = d:FindFirstChildOfClass("SurfaceAppearance")
				if skin and vein:GetAttribute("Fire") then table.insert(skins, skin) end
			end
		end
		local stone = pieces.Stone
		local foot = stone.cf.Position - Vector3.yAxis * (stone.size.Y / 2)
		s = { pieces = pieces, skins = skins, stage = 0, gone = false, turn = 0, foot = foot }
		states[vein] = s
	end
	return s
end

function VeinLook.forget(vein: Instance)
	states[vein] = nil
end

local function play(part: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, way: Enum.EasingDirection?)
	TweenService:Create(part, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, way or Enum.EasingDirection.Out), goal):Play()
end

local function show(s: State, name: string, seen: boolean)
	local home = s.pieces[name]
	if home then home.part.Transparency = if seen then 0 else 1 end
end

local function shine(vein: Instance): Color3
	return vein:GetAttribute("Shine") :: Color3
end

local function light(vein: Instance, s: State, stage: number)
	local glow, crack = s.pieces.Glow, s.pieces.Crack
	if glow then
		glow.part.Color = shine(vein):Lerp(Color3.new(0, 0, 0), CFG.Dim[stage])
		glow.part.Transparency = if stage < 2 and not vein:GetAttribute("Fire") then 1 else 0 -- plain ores show no light until they crack open
	end
	for _, skin in ipairs(s.skins) do skin.EmissiveStrength = CFG.Fire[stage] end
	if crack then
		crack.part.Transparency = if stage == 1 or stage == 2 then 0 else 1 -- the first piece takes its cracks along
		crack.part.Material = if stage == 2 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		crack.part.Color = if stage == 2 then shine(vein) else CFG.CrackDark
	end
end

-- away from the vein's middle, level with the ground
local function outward(s: State, home: Home): Vector3
	local d = (home.cf.Position - s.foot) * Vector3.new(1, 0, 1)
	return if d.Magnitude > 0.05 then d.Unit else s.pieces.Stone.cf.LookVector
end

local function lean(home: Home, out: Vector3, degrees: number): CFrame
	local hinge = CFrame.new(home.cf.Position - Vector3.yAxis * (home.size.Y / 2))
	return hinge * CFrame.fromAxisAngle(Vector3.yAxis:Cross(out), math.rad(degrees)) * hinge:Inverse() * home.cf
end

local function seat(s: State)
	for _, home in pairs(s.pieces) do
		home.part.CFrame, home.part.Size = home.cf, home.size
	end
end

function VeinLook.stage(vein: Instance, stage: number)
	local s = stateOf(vein)
	if s.gone or stage == s.stage then return end
	local before = s.stage
	s.stage = stage
	s.turn += 1
	light(vein, s, stage)
	if stage < 3 then
		if before == 3 then -- the vein healed: everything stands again
			seat(s)
			show(s, "A", true)
		end
		return
	end
	local a, turn = s.pieces.A, s.turn
	if a then
		local out = outward(s, a)
		local reach = (a.cf.Position - s.foot).Magnitude * CFG.FallOut + a.size.X / 2
		local ground = a.cf.Position + out * reach
		ground = Vector3.new(ground.X, s.foot.Y + math.min(a.size.X, a.size.Z) / 2, ground.Z)
		play(a.part, CFG.Fall, { CFrame = CFrame.new(ground) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(out), math.rad(95)) * a.cf.Rotation }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(CFG.Fall + CFG.Lie, function()
			if s.turn == turn then play(a.part, CFG.Fade, { Transparency = 1 }) end
		end)
	end
	for _, name in ipairs({ "B", "C" }) do
		local home = s.pieces[name]
		if home then play(home.part, CFG.Fall, { CFrame = lean(home, outward(s, home), CFG.Open) }, Enum.EasingStyle.Back) end
	end
end

-- One set of effects for every burst on this machine: a star, sparks, a lamp and a handful of splinters.
type Burst = { at: Attachment, star: ParticleEmitter, sparks: ParticleEmitter, lamp: PointLight, splinters: { BasePart }, turn: number }
local shared: Burst?

local function emitter(at: Attachment, name: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Enabled, e.LightEmission, e.LightInfluence = name, false, 1, 0
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Parent = at
	return e
end

local function effects(): Burst
	if shared and shared.at.Parent then return shared end
	local at = Instance.new("Attachment")
	at.Name, at.Parent = "VeinBurst", workspace.Terrain
	local star = emitter(at, "Star")
	star.Lifetime, star.Speed, star.RotSpeed = NumberRange.new(0.22), NumberRange.new(0), NumberRange.new(40)
	local sparks = emitter(at, "Sparks")
	sparks.Lifetime, sparks.Speed, sparks.SpreadAngle = NumberRange.new(0.25, 0.7), NumberRange.new(16, 38), Vector2.new(180, 180)
	sparks.Acceleration, sparks.Drag = Vector3.new(0, -45, 0), 2
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparks.Squash = NumberSequence.new(2) -- drawn out along their way
	local lamp = Instance.new("PointLight")
	lamp.Shadows, lamp.Enabled, lamp.Range, lamp.Parent = false, false, CFG.FlashRange, at
	local splinters = {}
	for i = 1, CFG.Splinters[3] do
		local p = Instance.new("WedgePart")
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = "Splinter", true, false, false, false, false
		p.Size = Vector3.new(0.16, 0.3 + 0.05 * (i % 5), 0.5 + 0.12 * (i % 4))
		p.Material, p.Transparency, p.Parent = Enum.Material.Glass, 1, workspace.Terrain
		splinters[i] = p
	end
	shared = { at = at, star = star, sparks = sparks, lamp = lamp, splinters = splinters, turn = 0 }
	return shared :: Burst
end

local function flash(vein: Instance, s: State)
	local e, color = effects(), shine(vein)
	local quality = math.clamp((game:GetService("Players").LocalPlayer:GetAttribute("Quality") :: number?) or 2, 0, 3)
	local wide = s.pieces.Stone.size.X
	local heart = s.foot + Vector3.yAxis * math.min(3, s.pieces.Stone.size.Y * 0.4)
	e.turn += 1
	local turn = e.turn
	e.at.WorldPosition = heart
	local pale = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.65))
	e.star.Color, e.sparks.Color = pale, pale
	e.star.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, wide * CFG.Star), NumberSequenceKeypoint.new(1, 0) })
	e.star:Emit(2)
	e.sparks:Emit(CFG.Sparks[quality])
	e.lamp.Color, e.lamp.Brightness, e.lamp.Enabled = color, CFG.FlashLight, true
	play(e.lamp, 0.35, { Brightness = 0 })
	local rng = Random.new()
	for i = 1, CFG.Splinters[quality] do
		local p, a = e.splinters[i], 2 * math.pi * (i + rng:NextNumber(-0.3, 0.3)) / CFG.Splinters[quality]
		local out = Vector3.new(math.cos(a), rng:NextNumber(0.1, 0.9), math.sin(a))
		p.Color, p.Transparency = color, 0
		p.CFrame = CFrame.lookAlong(heart + out, out)
		play(p, CFG.SplinterFly, { CFrame = CFrame.lookAlong(heart + out * CFG.SplinterOut * rng:NextNumber(0.5, 1), out) * CFrame.Angles(rng:NextNumber(2, 5), 0, 3), Transparency = 1 })
	end
	task.delay(CFG.SplinterFly + 0.1, function()
		if e.turn == turn then e.lamp.Enabled = false end
	end)
end

-- Already worked out: only what stays is seen.
function VeinLook.hide(vein: Instance)
	local s = stateOf(vein)
	if s.gone then return end
	s.gone, s.stage = true, 0
	s.turn += 1
	for name in pairs(s.pieces) do show(s, name, name == "Broken") end
end

function VeinLook.burst(vein: Instance)
	local s = stateOf(vein)
	if s.gone then return end
	s.gone, s.stage = true, 0
	s.turn += 1
	show(s, "Stone", false)
	show(s, "Crack", false)
	show(s, "Broken", true)
	flash(vein, s)
	local glow = s.pieces.Glow
	if glow then
		glow.part.Transparency = 0
		glow.part.Color = shine(vein):Lerp(Color3.new(1, 1, 1), 0.6)
		play(glow.part, CFG.Flash, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	for _, name in ipairs({ "A", "B", "C" }) do
		local home = s.pieces[name]
		if home and home.part.Transparency < 1 then
			local out = outward(s, home)
			play(home.part, CFG.Fly, { CFrame = CFrame.new(out * CFG.FlyOut + Vector3.yAxis * CFG.FlyUp) * CFrame.new(home.cf.Position) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(out), math.rad(130)) * home.cf.Rotation, Transparency = 1 })
		end
	end
end

function VeinLook.whole(vein: Instance, seconds: number?)
	local s = stateOf(vein)
	s.gone, s.stage = false, 0
	s.turn += 1
	local time_ = seconds or CFG.Grow
	for name, home in pairs(s.pieces) do
		local stays = name ~= "Broken" and name ~= "Crack"
		if stays and time_ > 0 then -- everything grows out of the same foot
			home.part.Size = home.size * CFG.GrowFrom
			home.part.CFrame = CFrame.new(s.foot + (home.cf.Position - s.foot) * CFG.GrowFrom) * home.cf.Rotation
			play(home.part, time_, { Size = home.size, CFrame = home.cf }, Enum.EasingStyle.Back)
		else
			home.part.Size, home.part.CFrame = home.size, home.cf
		end
		show(s, name, stays)
	end
	light(vein, s, 0)
end

return VeinLook
