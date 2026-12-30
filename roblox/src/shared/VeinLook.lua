--!strict
-- Purpose: how a modelled vein breaks, played on one player's machine: dark cracks, lit cracks, a piece falls, the burst, growing back.
-- Dependencies: veins built by WorkplaceModels.vein (meshes with the attribute "Piece"; the vein's own light colour in the attribute "Shine").
-- Public API: CFG, owns(vein), stage(vein, 0-3), burst(vein), hide(vein), whole(vein, seconds?), forget(vein)

local TweenService = game:GetService("TweenService")

local VeinLook = {}

VeinLook.CFG = {
	Dim = { [0] = 0.72, [1] = 0.55, [2] = 0.25, [3] = 0 } :: { [number]: number }, -- how far the light in the gap is turned down at each stage
	CrackDark = Color3.fromHex("#14110f"),
	Fall = 0.45, -- seconds until the first piece lies on the ground
	FallOut = 0.55, -- how far from the vein it lands, as a share of its distance from the middle, plus its own width
	Lie = 2.5, -- seconds it lies there
	Fade = 0.5,
	Open = 4, -- degrees the other pieces lean out once the first one is gone
	Fly = 0.5, FlyOut = 5, FlyUp = 2.4, -- the burst
	Flash = 0.12, -- seconds the light burns white in the burst
	Grow = 1.4, GrowFrom = 0.2,
}
local CFG = VeinLook.CFG

type Home = { part: BasePart, cf: CFrame, size: Vector3 }
type State = { pieces: { [string]: Home }, stage: number, gone: boolean, turn: number, foot: Vector3 }

local states: { [Instance]: State } = setmetatable({}, { __mode = "k" }) :: any

function VeinLook.owns(vein: Instance): boolean
	return vein:GetAttribute("Shine") ~= nil and vein:FindFirstChild("Stone") ~= nil
end

local function stateOf(vein: Instance): State
	local s = states[vein]
	if not s then
		local pieces: { [string]: Home } = {}
		for _, d in ipairs(vein:GetChildren()) do
			local piece = d:GetAttribute("Piece")
			if piece and d:IsA("BasePart") then pieces[piece] = { part = d, cf = d.CFrame, size = d.Size } end
		end
		local stone = pieces.Stone
		local foot = stone.cf.Position - Vector3.yAxis * (stone.size.Y / 2)
		s = { pieces = pieces, stage = 0, gone = false, turn = 0, foot = foot }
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
	if glow then glow.part.Color = shine(vein):Lerp(Color3.new(0, 0, 0), CFG.Dim[stage]) end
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
	local glow = s.pieces.Glow
	if glow then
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
