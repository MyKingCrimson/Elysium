--!strict
-- Purpose: how a modelled vein breaks, played on one player's machine: every blow throws chips, dust and sparks; loose pieces rattle and gaps open, cracks spread, light runs along them, a piece falls, the burst, growing back.
-- Dependencies: veins built by WorkplaceModels.vein (meshes with the attribute "Piece"; the vein's "Ore" and, for ores that hold light, its colour in "Shine").
-- Public API: CFG, owns(vein), hit(vein, at, good), stage(vein, 0-3), burst(vein), hide(vein), whole(vein, seconds?), forget(vein)

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VeinLook = {}

type Ore = { chip: string, color: string, lip: string, core: string?, dust: string, heat: number, slack: number?, spark: string? }
type Level = { chips: number, dust: number, sparks: number, runs: number, lamp: boolean, motes: number, burst: number }

VeinLook.CFG = {
	Dim = { [0] = 0.72, [1] = 0.55, [2] = 0.25, [3] = 0 } :: { [number]: number }, -- how far the light in the gap is turned down at each stage
	Fire = { [0] = 1, [1] = 1.3, [2] = 2.4, [3] = 3.6 } :: { [number]: number }, -- how strongly the light in the foot shines through ore and stone (EmissiveStrength)
	-- How each ore breaks. chip = the shape that flies off, as the mineral really splits; lip = the fresh wall inside a crack; core = its light, where that is not the ore's own;
	-- dust = the rock it stands in; heat = how much light the cracks let out (0: none; gold never glows, that is holy magic's); spark = "Metal", "Glass" or nothing.
	Ore = {
		Coal = { chip = "Slab", color = "#1c1b20", lip = "#4c4640", dust = "#5a554f", heat = 0, slack = 1 },
		Copper = { chip = "Shard", color = "#c8682f", lip = "#d4875a", dust = "#5d625c", heat = 0, slack = 1.2, spark = "Metal" },
		Iron = { chip = "Needle", color = "#7a3328", lip = "#9c6650", dust = "#7c4a36", heat = 0, spark = "Metal" },
		Lead = { chip = "Cube", color = "#7f8ba2", lip = "#d2dcf0", dust = "#8f897c", heat = 0, slack = 1.2, spark = "Metal" },
		Silver = { chip = "Cube", color = "#e6e0d2", lip = "#6d665a", dust = "#b9b1a0", heat = 0, slack = 1.9, spark = "Metal" },
		ColdIron = { chip = "Slab", color = "#5c6f82", lip = "#8fa2b4", dust = "#55565c", heat = 0.4, spark = "Metal" },
		Gold = { chip = "Shard", color = "#e9e4da", lip = "#8d6c30", dust = "#c9c1b2", heat = 0, slack = 0.7, spark = "Metal" },
		Amethyst = { chip = "Needle", color = "#8c5fd6", lip = "#7d6a9a", dust = "#77716f", heat = 0.6, spark = "Glass" },
		Sapphire = { chip = "Slab", color = "#2458c8", lip = "#3a62b4", dust = "#c4c0b8", heat = 0.6, spark = "Glass" },
		Obsidian = { chip = "Shard", color = "#15121b", lip = "#3a3346", dust = "#7b7874", heat = 0.4, spark = "Glass" },
		Emerald = { chip = "Needle", color = "#128a4c", lip = "#2c7f55", dust = "#5b5c60", heat = 0.6, spark = "Glass" },
		Ruby = { chip = "Slab", color = "#a8143f", lip = "#4a1a24", core = "#ff9a78", dust = "#5f7f62", heat = 0.3, spark = "Glass" },
		Platinum = { chip = "Shard", color = "#cfd4da", lip = "#8f98a4", dust = "#66666c", heat = 0.6, spark = "Metal" },
		Diamond = { chip = "Shard", color = "#cdeefa", lip = "#5f8698", dust = "#55585e", heat = 0.7, spark = "Glass" },
		Mithral = { chip = "Shard", color = "#a9d3e2", lip = "#567a8c", dust = "#5a6470", heat = 0.7, spark = "Metal" },
		Adamante = { chip = "Slab", color = "#2f7f5c", lip = "#4c8f70", dust = "#4c524e", heat = 0.7, spark = "Metal" },
		GlacialObsidian = { chip = "Shard", color = "#1d4a66", lip = "#5a8ba6", dust = "#8fa3ae", heat = 0.6, spark = "Glass" },
	} :: { [string]: Ore },
	Shapes = { -- one part each, as thick, wide and long as the piece breaks
		Slab = { wedge = false, size = Vector3.new(0.6, 0.18, 0.48) },
		Cube = { wedge = false, size = Vector3.new(0.36, 0.34, 0.36) },
		Needle = { wedge = true, size = Vector3.new(0.15, 0.17, 0.8) },
		Shard = { wedge = true, size = Vector3.new(0.13, 0.4, 0.56) },
	} :: { [string]: { wedge: boolean, size: Vector3 } },
	Loose = { [0] = 0, [1] = 0.4, [2] = 0.8, [3] = 1.15 } :: { [number]: number }, -- how far the pieces have come off at each stage; times an ore's slack
	Tilt = 6, Push = 0.24, Lift = 0.05, -- degrees, studs outward and studs up at 1
	Rattle = 0.4, RattleTilt = 2.2, RattleBeat = 46, -- a good blow shakes the loose pieces this long
	Settle = 0.14, -- seconds to come a stage looser
	RunTime = 0.16, RunFade = 0.22, RunWide = 0.13, RunFrom = 3.5, -- light that runs from the hit along the cracks, then sinks away; only cracks this near to the hit
	Seen = 0.02, -- a crack's Transparency: from here on Roblox blends its soft edges
	Heat = { [0] = 0, [1] = 0, [2] = 250, [3] = 600 } :: { [number]: number }, -- EmissiveStrength inside the cracks, times the ore's heat; high because the gap itself is painted dark
	HeatBlow = 350, -- added by a good blow, gone again after BlowFade
	BlowFade = 0.35,
	Quality = { -- by the player's Quality: chips and particles of one blow, and how much more the burst throws
		[0] = { chips = 2, dust = 0, sparks = 0, runs = 0, lamp = false, motes = 0, burst = 2 },
		[1] = { chips = 4, dust = 3, sparks = 6, runs = 2, lamp = false, motes = 0, burst = 2 },
		[2] = { chips = 7, dust = 5, sparks = 12, runs = 5, lamp = true, motes = 3, burst = 3 },
		[3] = { chips = 10, dust = 7, sparks = 18, runs = 6, lamp = true, motes = 5, burst = 3 },
	} :: { [number]: Level },
	Chips = 30, -- parts in each pool (blocks, wedges); the oldest is taken again
	ChipLife = 1.1, ChipOut = 13, ChipUp = 11, Gravity = 46, Bounce = 0.3,
	BlowLight = 3.5, BlowRange = 14,
	Near = 120, -- studs from the camera; farther away only the cracks change
	Fall = 0.45, -- seconds until the first piece lies on the ground
	FallOut = 0.55, -- how far from the vein it lands, as a share of its distance from the middle, plus its own width
	Lie = 2.5, -- seconds it lies there
	Fade = 0.5,
	Roll = 0.9, RollOut = 3.4, RollUp = 1.6, RollRest = 0.5, -- the burst: heavy pieces tip out, drop and roll this many seconds, lie a moment and fade; only chips and dust fly
	Flash = 0.12, -- seconds the light burns white in the burst
	FlashLight = 9, FlashRange = 26, -- the lamp that goes off with it
	Star = 0.75, -- the star of light, as a share of the vein's width
	Grow = 1.4, GrowFrom = 0.2,
}
VeinLook.Runs = {} -- filled in by build_install_workplaces.py from models/items/workplaces.runs.json: the cracks light runs along, in thousandths of half the stone's size
local CFG = VeinLook.CFG

type Home = { part: BasePart, cf: CFrame, size: Vector3 }
type State = { ore: Ore, pieces: { [string]: Home }, skins: { SurfaceAppearance }, cracks: { SurfaceAppearance }, stage: number, gone: boolean, turn: number, foot: Vector3, floor: number, blow: number, loose: number }
local CRACKS = { Crack = { 1, 1 }, Reach = { 2, 3 }, Loose = { 2, 3 } } -- the first and last stage each is seen in; "Loose" lies on the piece that falls

local states: { [Instance]: State } = setmetatable({}, { __mode = "k" }) :: any

function VeinLook.owns(vein: Instance): boolean
	return vein:GetAttribute("Shine") ~= nil and vein:FindFirstChild("Stone") ~= nil
end

local function stateOf(vein: Instance): State
	local s = states[vein]
	if not s then
		local pieces: { [string]: Home } = {}
		local skins: { SurfaceAppearance }, cracks: { SurfaceAppearance } = {}, {}
		local ore = CFG.Ore[vein:GetAttribute("Ore") :: string] or CFG.Ore.Iron
		for _, d in ipairs(vein:GetChildren()) do
			local piece = d:GetAttribute("Piece")
			if piece and d:IsA("BasePart") then
				pieces[piece] = { part = d, cf = d.CFrame, size = d.Size }
				local skin = d:FindFirstChildOfClass("SurfaceAppearance")
				if CRACKS[piece] then
					if skin then
						skin.Color, skin.EmissiveTint, skin.EmissiveStrength = Color3.fromHex(ore.lip), (if ore.core then Color3.fromHex(ore.core) else vein:GetAttribute("Shine") :: Color3), 0
						table.insert(cracks, skin)
					end
				elseif skin and vein:GetAttribute("Fire") then
					table.insert(skins, skin)
				end
			end
		end
		local stone = pieces.Stone
		local foot = stone.cf.Position - Vector3.yAxis * (stone.size.Y / 2)
		s = { ore = ore, pieces = pieces, skins = skins, cracks = cracks, stage = 0, gone = false, turn = 0, foot = foot, floor = (vein:GetAttribute("Floor") :: number?) or foot.Y, blow = 0, loose = 0 }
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

-- a piece that has lain long enough goes down into the ground: faded, it would show as a plain block without its picture
local function sink(s: State, part: BasePart, turn: number)
	play(part, CFG.Fade, { CFrame = part.CFrame - Vector3.yAxis * part.Size.Magnitude }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(CFG.Fade, function()
		if s.turn == turn then part.Transparency = 1 end
	end)
end

local function show(s: State, name: string, seen: boolean)
	local home = s.pieces[name]
	if home then home.part.Transparency = if not seen then 1 elseif CRACKS[name] then CFG.Seen else 0 end
end

local function shine(vein: Instance): Color3
	return vein:GetAttribute("Shine") :: Color3
end

local function heat(s: State)
	for _, skin in ipairs(s.cracks) do skin.EmissiveStrength = s.ore.heat * (CFG.Heat[s.stage] + CFG.HeatBlow * s.blow) end
end

local function light(vein: Instance, s: State, stage: number)
	local glow = s.pieces.Glow
	if glow then
		glow.part.Color = shine(vein):Lerp(Color3.new(0, 0, 0), CFG.Dim[stage])
		glow.part.Transparency = if stage < 2 and not vein:GetAttribute("Fire") or s.ore.heat == 0 then 1 else 0 -- ores without light show none; the others once they crack open
	end
	for _, skin in ipairs(s.skins) do skin.EmissiveStrength = CFG.Fire[stage] end
	for name, span in pairs(CRACKS) do show(s, name, stage >= span[1] and stage <= span[2]) end
	heat(s)
end

-- away from the vein's middle, level with the ground
local function outward(s: State, home: Home): Vector3
	local d = (home.cf.Position - s.foot) * Vector3.new(1, 0, 1)
	return if d.Magnitude > 0.05 then d.Unit else s.pieces.Stone.cf.LookVector
end

-- How far piece A, B or C has come off, plus a shake in degrees. It tips outward on its own foot.
local function pose(s: State, name: string, home: Home, shake: number): CFrame
	local slack = s.ore.slack or 0
	if name == "A" then slack = math.max(slack, 0.5) elseif name == "C" then slack *= 0.7 end -- the first piece to fall hangs looser on every ore; on the others cracks hold B and C to the stone
	local k = s.loose * slack
	local out, foot = outward(s, home), home.cf.Position - Vector3.yAxis * (home.size.Y / 2)
	local shift = foot + out * (CFG.Push * k) + Vector3.yAxis * (CFG.Lift * k)
	return CFrame.new(shift) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(out), math.rad(CFG.Tilt * k + math.min(slack, 1) * shake)) * CFrame.new(-foot) * home.cf
end

local function hold(s: State, shake: number)
	for _, name in ipairs({ "A", "B", "C" }) do
		local home = s.pieces[name]
		if home and not (name == "A" and s.stage == 3) then
			local cf = pose(s, name, home, shake)
			home.part.CFrame = cf
			local cracks = name == "A" and s.pieces.Loose
			if cracks then cracks.part.CFrame = cf * home.cf:ToObjectSpace(cracks.cf) end
		end
	end
end

local function seat(s: State)
	s.loose = 0
	for _, home in pairs(s.pieces) do
		home.part.CFrame, home.part.Size = home.cf, home.size
	end
end

-- One set of effects on this machine, used by every vein: a pool of chips, four emitters, one lamp. The frame loop runs only while something flies.
type Chip = { part: BasePart, at: Vector3, speed: Vector3, spin: Vector3, turn: CFrame, floor: number, born: number }
type Set = { at: Attachment, star: ParticleEmitter, metal: ParticleEmitter, glass: ParticleEmitter, dust: ParticleEmitter, lamp: PointLight, lampBorn: number, lampPower: number, motes: ParticleEmitter }
local shared: Set?
local pools: { [boolean]: { BasePart } } = { [true] = {}, [false] = {} }
local taken: { [boolean]: number } = { [true] = 0, [false] = 0 }
local flying: { Chip } = {}
local falling: { [State]: { a: Home, loose: Home?, from: CFrame, to: CFrame, born: number } } = {}
local moving: { [State]: { from: number, settle: number, shake: number } } = {} -- since when a vein comes looser, and rattles
type Runner = { a: Attachment, b: Attachment, trail: Trail, points: { Vector3 }, length: number, born: number, on: boolean }
local runners: { Runner } = {}
local rolling: { [Home]: { from: CFrame, out: Vector3, floor: number, born: number } } = {}
local blows: { [State]: number } = {}
local loop: RBXScriptConnection?

local function sequence(...: number): NumberSequence -- time, value, time, value ...
	local keys, given = {}, { ... }
	for i = 1, #given, 2 do table.insert(keys, NumberSequenceKeypoint.new(given[i], given[i + 1])) end
	return NumberSequence.new(keys)
end

local function emitter(parent: Instance, name: string, texture: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Enabled, e.LightEmission, e.LightInfluence, e.Texture = name, false, 1, 0, texture
	e.Parent = parent
	return e
end

local SPARKLE, SMOKE = "rbxasset://textures/particles/sparkles_main.dds", "rbxasset://textures/particles/smoke_main.dds"

local function drift(at: Attachment): ParticleEmitter -- light that drifts out of a vein about to burst
	local e = emitter(at, "Motes", SPARKLE)
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(1.2, 2.2), NumberRange.new(0.6, 1.8), Vector2.new(50, 50)
	e.Size, e.Acceleration = sequence(0, 0, 0.2, 0.22, 1, 0), Vector3.new(0, 1.2, 0)
	return e
end

local function effects(): Set
	if shared and shared.at.Parent then
		if not shared.motes.Parent then shared.motes = drift(shared.at) end -- it went with the vein it sat on
		return shared
	end
	local at = Instance.new("Attachment")
	at.Name, at.Parent = "VeinEffects", workspace.Terrain
	local star = emitter(at, "Star", SPARKLE)
	star.Lifetime, star.Speed, star.RotSpeed = NumberRange.new(0.22), NumberRange.new(0), NumberRange.new(40)
	local metal = emitter(at, "Metal", SPARKLE) -- short streaks that fall in an arc
	metal.Lifetime, metal.Speed, metal.SpreadAngle = NumberRange.new(0.2, 0.55), NumberRange.new(14, 34), Vector2.new(62, 62)
	metal.Acceleration, metal.Drag, metal.Orientation = Vector3.new(0, -50, 0), 1.5, Enum.ParticleOrientation.VelocityParallel
	metal.Size, metal.Squash = sequence(0, 0.3, 1, 0), NumberSequence.new(2.4)
	metal.Color = ColorSequence.new(Color3.fromHex("#fff3dc"), Color3.fromHex("#d98a4a"))
	local glass = emitter(at, "Glass", SPARKLE) -- glints that hang and turn
	glass.Lifetime, glass.Speed, glass.SpreadAngle = NumberRange.new(0.35, 0.9), NumberRange.new(4, 15), Vector2.new(80, 80)
	glass.Acceleration, glass.Drag, glass.RotSpeed = Vector3.new(0, -9, 0), 3, NumberRange.new(-180, 180)
	glass.Size = sequence(0, 0, 0.12, 0.42, 1, 0)
	local dust = emitter(at, "Dust", SMOKE)
	dust.Lifetime, dust.Speed, dust.SpreadAngle = NumberRange.new(0.6, 1.2), NumberRange.new(3, 9), Vector2.new(70, 70)
	dust.LightEmission, dust.LightInfluence, dust.Drag, dust.RotSpeed, dust.Rotation = 0, 1, 4, NumberRange.new(-30, 30), NumberRange.new(0, 360)
	dust.Size, dust.Transparency = sequence(0, 0.7, 1, 3.2), sequence(0, 0.25, 0.3, 0.55, 1, 1)
	local lamp = Instance.new("PointLight")
	lamp.Shadows, lamp.Enabled, lamp.Parent = false, false, at
	local motes = drift(at)
	shared = { at = at, star = star, metal = metal, glass = glass, dust = dust, lamp = lamp, lampBorn = 0, lampPower = 0, motes = motes }
	return shared :: Set
end

local function chip(wedge: boolean): BasePart
	local pool = pools[wedge]
	taken[wedge] = taken[wedge] % CFG.Chips + 1
	local p = pool[taken[wedge]]
	if not (p and p.Parent) then
		p = Instance.new(if wedge then "WedgePart" else "Part")
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = "Chip", true, false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = workspace.Terrain
		pool[taken[wedge]] = p
	end
	return p
end

local function frame(dt: number)
	local now = os.clock()
	for i = #flying, 1, -1 do
		local c = flying[i]
		local age = (now - c.born) / CFG.ChipLife
		if age >= 1 then
			c.part.Transparency = 1
			flying[i] = flying[#flying]
			flying[#flying] = nil
		else
			c.speed -= Vector3.yAxis * CFG.Gravity * dt
			c.at += c.speed * dt
			if c.at.Y < c.floor and c.speed.Y < 0 then -- it lands, hops once or twice and lies still
				c.at = Vector3.new(c.at.X, c.floor, c.at.Z)
				c.speed = Vector3.new(c.speed.X * 0.5, -c.speed.Y * CFG.Bounce, c.speed.Z * 0.5)
				c.spin *= 0.4
			end
			c.turn *= CFrame.Angles(c.spin.X * dt, c.spin.Y * dt, c.spin.Z * dt)
			c.part.CFrame = CFrame.new(c.at) * c.turn
			c.part.Transparency = math.clamp((age - 0.75) * 4, 0, 1)
		end
	end
	for s, f in pairs(falling) do
		local t = math.min((now - f.born) / CFG.Fall, 1)
		local cf = f.from:Lerp(f.to, t * t)
		f.a.part.CFrame = cf
		if f.loose then f.loose.part.CFrame = cf * f.a.cf:ToObjectSpace(f.loose.cf) end -- the cracks go down with their piece
		if t >= 1 then falling[s] = nil end
	end
	for s, m in pairs(moving) do
		local t, shake = math.min((now - m.settle) / CFG.Settle, 1), math.max(1 - (now - m.shake) / CFG.Rattle, 0)
		s.loose = m.from + (CFG.Loose[s.stage] - m.from) * t
		hold(s, if shake > 0 then CFG.RattleTilt * shake * shake * math.sin((now - m.shake) * CFG.RattleBeat) else 0)
		if t >= 1 and shake == 0 then moving[s] = nil end
	end
	local running = false
	for _, r in ipairs(runners) do
		if r.on then
			local left = math.min((now - r.born) / CFG.RunTime, 1) * r.length
			local at = r.points[#r.points]
			for i = 2, #r.points do
				local step = (r.points[i] - r.points[i - 1]).Magnitude
				if left < step then
					at = r.points[i - 1]:Lerp(r.points[i], left / step)
					break
				end
				left -= step
			end
			r.a.WorldPosition, r.b.WorldPosition = at, at + Vector3.yAxis * CFG.RunWide
			r.on = now - r.born < CFG.RunTime
			running = running or r.on
			if not r.on then r.trail.Enabled = false end -- what it drew fades by itself
		end
	end
	for home, r in pairs(rolling) do
		local t = math.min((now - r.born) / CFG.Roll, 1)
		local gone = 1 - (1 - t) ^ 2 -- quick at first, then it comes to rest
		local from = r.from.Position
		local fell = math.min(t / 0.6, 1) -- on the ground after six tenths, a small hop after that
		local up = CFG.RollUp * 4 * fell * (1 - fell) * 0.5 + (r.floor - from.Y) * fell * fell + (if t > 0.6 then 0.3 * math.sin((t - 0.6) / 0.4 * math.pi) else 0)
		home.part.CFrame = CFrame.new(from + r.out * CFG.RollOut * gone + Vector3.yAxis * up) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(r.out), math.rad(150) * gone) * r.from.Rotation
		if t >= 1 then rolling[home] = nil end
	end
	for s, born in pairs(blows) do
		local left = 1 - (now - born) / CFG.BlowFade
		s.blow = math.max(left, 0) ^ 2
		heat(s)
		if left <= 0 then blows[s] = nil end
	end
	local e = shared
	local lit = false
	if e and e.lamp.Enabled then
		local left = 1 - (now - e.lampBorn) / 0.4
		lit = left > 0
		e.lamp.Brightness, e.lamp.Enabled = e.lampPower * math.max(left, 0) ^ 2, lit
	end
	if loop and not lit and #flying == 0 and next(falling) == nil and next(rolling) == nil and next(moving) == nil and not running and next(blows) == nil then
		loop:Disconnect()
		loop = nil
	end
end

local function still(s: State) -- nothing of this vein moves any more
	falling[s], blows[s], moving[s] = nil, nil, nil
	for _, home in pairs(s.pieces) do rolling[home] = nil end
end

local function awake()
	if not loop then loop = RunService.PreRender:Connect(frame) end
end

local function loosen(s: State, shaken: boolean)
	local now, m = os.clock(), moving[s]
	moving[s] = if shaken then { from = if m then m.from else s.loose, settle = if m then m.settle else now, shake = now } else { from = s.loose, settle = now, shake = if m then m.shake else -math.huge }
	awake()
end

local function level(): Level
	return CFG.Quality[math.clamp((game:GetService("Players").LocalPlayer:GetAttribute("Quality") :: number?) or 2, 0, 3)]
end

local function near(at: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera == nil or (camera.CFrame.Position - at).Magnitude < CFG.Near
end

local rng = Random.new()

local function throw(s: State, at: Vector3, out: Vector3, count: number, power: number)
	local shape = CFG.Shapes[s.ore.chip]
	local color, side = Color3.fromHex(s.ore.color), out:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
	for i = 1, count do
		local p = chip(shape.wedge)
		for k, c in ipairs(flying) do -- a chip taken back from the pool stops its old flight
			if c.part == p then table.remove(flying, k) break end
		end
		local big = (if i % 5 == 1 then 1.7 elseif i % 5 < 4 then 1 else 0.5) * rng:NextNumber(0.85, 1.15) * (0.8 + 0.2 * power) -- few big ones, some middling, some crumbs
		p.Size = shape.size * big
		p.Color = if i % 3 == 0 then Color3.fromHex(s.ore.lip) else color -- some show the fresh side
		p.Material = if s.ore.spark == "Glass" then Enum.Material.Glass elseif s.ore.spark == "Metal" and i % 3 == 0 then Enum.Material.Metal else Enum.Material.Slate
		p.Transparency, p.CFrame = 0, CFrame.new(at)
		table.insert(flying, {
			part = p, at = at + side * rng:NextNumber(-0.4, 0.4),
			speed = (out * rng:NextNumber(0.35, 1) + side * rng:NextNumber(-0.8, 0.8)) * CFG.ChipOut * power + Vector3.yAxis * CFG.ChipUp * rng:NextNumber(0.3, 1) * power,
			spin = Vector3.new(rng:NextNumber(-14, 14), rng:NextNumber(-14, 14), rng:NextNumber(-9, 9)),
			turn = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), floor = s.floor + p.Size.Y / 2, born = os.clock() - rng:NextNumber(0, 0.2),
		})
	end
	awake()
end

local function puff(s: State, at: Vector3, much: number)
	local count = level().dust * much
	if count == 0 or not near(at) then return end
	local e = effects()
	e.at.WorldPosition = at
	e.dust.Color = ColorSequence.new(Color3.fromHex(s.ore.dust))
	e.dust:Emit(math.floor(count))
end

local function flash(vein: Instance, s: State, at: Vector3, much: number)
	local e, q = effects(), level()
	if q.sparks > 0 and s.ore.spark then
		local sparks = if s.ore.spark == "Metal" then e.metal else e.glass
		if s.ore.spark == "Glass" then sparks.Color = ColorSequence.new(shine(vein):Lerp(Color3.new(1, 1, 1), 0.55)) end
		sparks:Emit(math.floor(q.sparks * much))
	end
	if q.lamp and s.ore.spark then
		e.lamp.Color = if s.ore.heat > 0 then shine(vein) else Color3.fromHex("#ffe9cf") -- the spark of steel on metal
		e.lampBorn, e.lampPower = os.clock(), CFG.BlowLight * much * (if s.ore.heat > 0 then 1 else 0.5)
		e.lamp.Range, e.lamp.Brightness, e.lamp.Enabled = CFG.BlowRange, e.lampPower, true
	end
	e.at.WorldPosition = at
	awake()
end

local lines: { [string]: { { Vector3 } } } = {} -- the cracks of an ore as points; read once

local function linesOf(ore: string): { { Vector3 } }
	local known = lines[ore]
	if not known then
		known = {}
		for _, line in ipairs(string.split(VeinLook.Runs[ore] or "", ";")) do
			local points = {}
			for x, y, z in string.gmatch(line, "(-?%d+),(-?%d+),(-?%d+)") do
				table.insert(points, Vector3.new(tonumber(x), tonumber(y), tonumber(z)) / 1000)
			end
			if #points > 1 then table.insert(known, points) end
		end
		lines[ore] = known
	end
	return known
end

local function runner(i: number): Runner
	local r = runners[i]
	if not (r and r.a.Parent) then
		local a, b, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		a.Name, b.Name, trail.Name, trail.Enabled = "CrackLight", "CrackLight", "CrackLight", false
		trail.Attachment0, trail.Attachment1, trail.FaceCamera, trail.Lifetime = a, b, true, CFG.RunFade
		trail.LightEmission, trail.LightInfluence, trail.MinLength = 1, 0, 0.05
		trail.WidthScale, trail.Transparency = sequence(0, 1, 1, 0.3), sequence(0, 0, 0.5, 0.3, 1, 1)
		a.Parent, b.Parent, trail.Parent = workspace.Terrain, workspace.Terrain, a
		r = { a = a, b = b, trail = trail, points = {}, length = 0, born = 0, on = false }
		runners[i] = r
	end
	return r
end

-- Light shoots from the struck spot along the nearest cracks, from the point of each that lies closest to its farther end.
local function run(vein: Instance, s: State, at: Vector3)
	local count, stone = level().runs, s.pieces.Stone
	if count == 0 then return end
	local near_: { { points: { Vector3 }, first: number, d: number } } = {}
	for _, line in ipairs(linesOf(vein:GetAttribute("Ore") :: string)) do
		local points, first, d = {}, 1, math.huge
		for k, p in ipairs(line) do
			points[k] = stone.cf * (p * stone.size / 2)
			local far = (points[k] - at).Magnitude
			if far < d then first, d = k, far end
		end
		table.insert(near_, { points = points, first = first, d = d })
	end
	table.sort(near_, function(a, b) return a.d < b.d end)
	for i, l in ipairs(near_) do
		if i > count or i > 1 and l.d > CFG.RunFrom then break end
		local last = if l.first - 1 > #l.points - l.first then 1 else #l.points
		local r, points, length = runner(i), {}, 0
		for k = l.first, last, if last > l.first then 1 else -1 do
			table.insert(points, l.points[k])
			if #points > 1 then length += (points[#points] - points[#points - 1]).Magnitude end
		end
		r.points, r.length, r.born, r.on = points, length, os.clock(), true
		r.a.WorldPosition, r.b.WorldPosition = points[1], points[1] + Vector3.yAxis * CFG.RunWide
		r.trail:Clear()
		r.trail.Color = ColorSequence.new((if s.ore.core then Color3.fromHex(s.ore.core) else shine(vein)):Lerp(Color3.new(1, 1, 1), 0.3))
		r.trail.Enabled = true
	end
	awake()
end

-- Every blow: chips in the shape the mineral splits in, dust of its rock, sparks, and light that jumps in the cracks. good = the soft spot was struck.
function VeinLook.hit(vein: Instance, at: Vector3, good: boolean)
	local s = stateOf(vein)
	if s.gone or not near(at) then return end
	local q, middle = level(), s.pieces.Stone.cf.Position
	local out = (at - middle) * Vector3.new(1, 0, 1)
	out = if out.Magnitude > 0.05 then out.Unit else s.pieces.Stone.cf.LookVector
	local power = 0.75 + 0.15 * s.stage
	throw(s, at, out, if good then q.chips + s.stage else math.ceil(q.chips / 3), power)
	puff(s, at, if good then 1 else 0.5)
	if not good then return end
	loosen(s, true)
	effects().at.WorldCFrame = CFrame.lookAlong(at, out) * CFrame.Angles(-math.pi / 2, 0, 0) -- emitters send along the top of their attachment
	flash(vein, s, at, 1)
	if s.ore.heat > 0 and s.stage > 0 then
		blows[s] = os.clock()
		if s.stage > 1 then run(vein, s, at) end -- before that the cracks are still too short
	end
end

local function motes(vein: Instance, s: State)
	local e, count = effects(), level().motes
	local on = s.stage == 3 and not s.gone and s.ore.heat > 0 and count > 0
	local reach = s.pieces.Reach or s.pieces.Crack
	if on and reach then
		e.motes.Color, e.motes.Rate = ColorSequence.new(shine(vein):Lerp(Color3.new(1, 1, 1), 0.4)), count * s.ore.heat
		e.motes.Parent, e.motes.Enabled = reach.part, true
	elseif reach and e.motes.Parent == reach.part then
		e.motes.Enabled, e.motes.Parent = false, e.at
	end
end

local function fall(s: State, a: Home, loose: Home?, to: CFrame)
	falling[s] = { from = a.part.CFrame, a = a, loose = loose, to = to, born = os.clock() }
	awake()
end

local function bang(vein: Instance, s: State)
	local heart = s.foot + Vector3.yAxis * math.min(3, s.pieces.Stone.size.Y * 0.4)
	if not near(heart) then return end
	local e, q, wide = effects(), level(), s.pieces.Stone.size.X
	for i = 0, 2 do throw(s, heart, CFrame.Angles(0, i * 2 * math.pi / 3, 0) * s.pieces.Stone.cf.LookVector, q.chips * q.burst // 3, 1.25) end
	e.at.WorldCFrame = CFrame.new(heart)
	puff(s, heart, 3)
	if s.ore.heat > 0 and q.lamp then
		e.star.Color = ColorSequence.new(shine(vein):Lerp(Color3.new(1, 1, 1), 0.65))
		e.star.Size = sequence(0, wide * CFG.Star, 1, 0)
		e.star:Emit(2)
	end
	flash(vein, s, heart, 2.4)
	if e.lamp.Enabled and s.ore.heat > 0 then e.lampPower, e.lamp.Range = CFG.FlashLight, CFG.FlashRange end
end

function VeinLook.stage(vein: Instance, stage: number)
	local s = stateOf(vein)
	if s.gone or stage == s.stage then return end
	local before = s.stage
	s.stage = stage
	s.turn += 1
	light(vein, s, stage)
	if before < 3 then loosen(s, false) end
	if stage < 3 then
		if before == 3 then -- the vein healed: everything stands again
			seat(s)
			show(s, "A", true)
			loosen(s, false)
			motes(vein, s)
		end
		return
	end
	local a, turn = s.pieces.A, s.turn
	local loose = s.pieces.Loose
	if a then
		local out = outward(s, a)
		local reach = (a.cf.Position - s.foot).Magnitude * CFG.FallOut + a.size.X / 2
		local ground = a.cf.Position + out * reach
		ground = Vector3.new(ground.X, s.floor + math.min(a.size.X, a.size.Z) / 2, ground.Z)
		local lies = CFrame.new(ground) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(out), math.rad(95)) * a.cf.Rotation
		fall(s, a, loose, lies)
		task.delay(CFG.Fall, function()
			if s.turn == turn then puff(s, ground - Vector3.yAxis * math.min(a.size.X, a.size.Z) / 2, 1) end
		end)
		task.delay(CFG.Fall + CFG.Lie, function()
			if s.turn ~= turn then return end
			sink(s, a.part, turn)
			if loose then loose.part.Transparency = 1 end
		end)
	end
	motes(vein, s)
end

-- Already worked out: only what stays is seen.
function VeinLook.hide(vein: Instance)
	local s = stateOf(vein)
	if s.gone then return end
	s.gone, s.stage = true, 0
	s.turn += 1
	still(s)
	for name in pairs(s.pieces) do show(s, name, name == "Broken") end
	motes(vein, s)
end

function VeinLook.burst(vein: Instance)
	local s = stateOf(vein)
	if s.gone then return end
	s.gone, s.stage = true, 0
	s.turn += 1
	still(s)
	show(s, "Stone", false)
	for name in pairs(CRACKS) do show(s, name, false) end
	show(s, "Broken", true)
	motes(vein, s)
	bang(vein, s)
	local glow = s.pieces.Glow
	if glow and s.ore.heat > 0 then
		glow.part.Transparency = 0
		glow.part.Color = shine(vein):Lerp(Color3.new(1, 1, 1), 0.6)
		play(glow.part, CFG.Flash, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	for _, name in ipairs({ "A", "B", "C" }) do
		local home = s.pieces[name]
		if home and home.part.Transparency < 1 then
			local out = outward(s, home)
			rolling[home] = { from = home.part.CFrame, out = out, floor = s.floor + math.min(home.size.X, home.size.Y, home.size.Z) / 2, born = os.clock() }
			awake()
			local turn = s.turn
			task.delay(CFG.Roll + CFG.RollRest, function()
				if s.turn == turn then sink(s, home.part, turn) end
			end)
		end
	end
end

function VeinLook.whole(vein: Instance, seconds: number?)
	local s = stateOf(vein)
	s.gone, s.stage, s.blow, s.loose = false, 0, 0, 0
	s.turn += 1
	still(s)
	local time_ = seconds or CFG.Grow
	for name, home in pairs(s.pieces) do
		local stays = name ~= "Broken" and not CRACKS[name]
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
