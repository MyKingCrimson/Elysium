--!strict
-- Purpose: rain where it lands, on standing and on moving ground: crowns and rings, water running over boards and stone, drips from eaves, yards and sails, low mist, wet shine.
-- Dependencies: RainMesh (shapes), RainAir (how hard, which way), Sea + SeaClock when the new sea runs, QualityService, ElysiumTheme.Sky.Rain. Client only.
-- Public: start(folder), step(dt, eye), stop(), setRays(params), CFG. Tags read: "RainDrip" (parts whose lower edge drips: sails, yards), players' characters.
-- A ray along the rain's own flight finds each landing, so slanted rain wets the windward side and a roof keeps the floor dry.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local RainAir = require(ReplicatedStorage:WaitForChild("RainAir")) :: any
local RainMesh = require(ReplicatedStorage:WaitForChild("RainMesh")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local RainLands = {}

local CFG = {
	Rate = { [0] = 110, 200, 300, 500 }, -- landings a second in the hardest rain; each is a patch of a hundred drops
	Life = 0.17,
	Pool = 1.25, -- parts kept, as a share of what lives at once
	Reach = { 4, 62 }, Ahead = 0.8, Spread = 0.75, Near = 1.9, -- studs from the eye; share that lands where the player looks; radians to each side of it; how strongly near places are favoured
	Grow = { 14, 2.1 }, -- from this far on a patch is drawn larger, up to so many times
	Alpha = 0.95, Small = 0.45, Clump = 17, Bare = 0.55, Turn = 0.9, Calm = 8, -- Clump, Bare: gusts pass over the ground in patches this wide and leave so much less between them; Turn: radians a splash strays from the wind, any way at all in wind below Calm; Small: size and strength of a splash in the lightest rain
	From = 60, Long = 190, -- a landing is sought along the rain, from this far above the eye
	Steep = 0.45, -- ground steeper than this (its normal's Y) only sheds water
	SeaLift = { [0] = 0.7, 0.55, 0.4, 0.25 }, SeaReach = 120, Awash = 4, -- Awash: a deck this far under a wave still counts as deck; over the drawn sea, which is a coarser net on weaker devices (agreed with the sea)
	Runs = {
		Most = { [0] = 0, 4, 9, 16 }, Every = 0.12, Range = 34, Flat = 0.6, Wide = { 3, 5 }, Long = { 6, 10 }, Life = { 1.5, 2.6 },
		Speed = { 1.4, 9 }, Alpha = 0.6, Lift = 0.09, Apart = 4, Far = 7, -- Speed: on level ground, and more per unit of slope; Far: studs it runs at most
		Soft = { "Grass", "LeafyGrass", "Sand", "Ground", "Mud", "Snow", "Water", "Glacier" }, -- drinks the water
	},
	Drips = { Most = { [0] = 0, 8, 16, 26 }, Rate = 14, Pour = 110, Full = { 0.52, 0.74 }, Soak = 4, Picks = 5, Life = 0.85, Stay = 3.5, Range = 60, Every = 0.1, Tag = "RainDrip", Size = 0.2, Fall = 80, Wide = 6, Shed = 0.8 },
	Mist = { Rate = { [0] = 0, 8, 18, 32 }, From = 0.62, Across = 90, Ahead = 34, Fast = 12, Most = 45, Turn = 0.4, Size = { 7, 17 }, Life = { 1.6, 2.8 }, Transparency = 0.78, Texture = "rbxasset://textures/particles/smoke_main.dds" },
	Shine = { Most = { [0] = 0, 24, 60, 110 }, Add = 0.2, Wet = 4, Dry = 14, Step = 0.02, Already = 0.2 }, -- seconds to get wet and to dry
	Bodies = { Rate = 7, Range = 45, Scale = 0.13, Spots = { { "Head", 0.6, 0.45 }, { "UpperTorso", 0.9, 0.85 }, { "Torso", 0.9, 0.95 } } }, -- part, studs aside, studs up
	PerFrame = 6, -- parts made in one frame
	RaysAFrame = 16, -- never more, however long the frame was
}
RainLands.CFG = CFG

type Patch = { part: BasePart, on: BasePart?, at: CFrame, t: number, size: Vector3, stage: number, alpha: number, base: Vector3, vx: number, vz: number }
type Run = { part: BasePart, on: BasePart?, at: CFrame, slide: Vector3, t: number, life: number, alpha: number, shown: number }
type Drip = { holder: BasePart, emitter: ParticleEmitter, on: BasePart?, at: Vector3, edge: Vector3?, ends: number }

local sqrt, cos, sin, abs, max, min, clamp = math.sqrt, math.cos, math.sin, math.abs, math.max, math.min, math.clamp
local TAU = 2 * math.pi
local AWAY = CFrame.new(0, -1e5, 0)

local folder: Instance? = nil
local rays: RaycastParams? = nil
local pools: { [string]: { Patch } } = { Land = {}, Water = {} }
local nextOf = { Land = 1, Water = 1 }
local runs: { Run } = {}
local drips: { Drip } = {}
local dripTurn, runTurn = 1, 1
local mistPart: BasePart? = nil
local mist: ParticleEmitter? = nil
local ground = 0 -- height of the last landings near the eye
local wetOnes: { [BasePart]: { was: number, wet: number, set: number, seen: number } } = {}
local wetCount = 0
local moved: { BasePart }, frames: { CFrame } = {}, {}
local mistEye, flight = Vector3.zero, Vector3.zero -- where the eye was, and how it flies (studs a second)
local soaked = 0 -- how much water runs off things: the rain of the last seconds
local clock, owed, runAt, dripAt, bodyOwed, shineAt = 0, 0, 0, 0, 0, 0
local generation = 0
local connection: RBXScriptConnection? = nil
local rng = Random.new()
local soft: { [any]: boolean } = {}
local Sea: any, SeaClock: any = nil, nil

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

function RainLands.setRays(params: RaycastParams)
	rays = params
end

-- The new sea, once it runs in this place.
local function findSea()
	local config = ReplicatedStorage:FindFirstChild("SeaConfig")
	local sea, now = ReplicatedStorage:FindFirstChild("Sea"), ReplicatedStorage:FindFirstChild("SeaClock")
	if config and sea and now and (require(config) :: any).SunlessOurs then
		Sea, SeaClock = require(sea) :: any, require(now) :: any
	end
end

---------------------------------------------------------------- making the parts

local function unwet(part: BasePart)
	local w = wetOnes[part]
	if w then
		wetOnes[part] = nil
		wetCount -= 1
		if part.Parent and abs(part.Reflectance - w.set) < 0.005 then -- somebody else has set it since: leave it
			part.Reflectance = w.was
		end
	end
end

local function clear()
	generation += 1
	for _, pool in pools do
		for _, p in pool do
			p.part:Destroy()
		end
		table.clear(pool)
	end
	for _, r in runs do
		r.part:Destroy()
	end
	for _, d in drips do
		d.holder:Destroy()
	end
	table.clear(runs)
	table.clear(drips)
	if mistPart then
		mistPart:Destroy()
		mistPart, mist = nil, nil
	end
	for part in table.clone(wetOnes) do
		unwet(part)
	end
end

local function holderPart(name: string, size: Vector3): BasePart
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = name, size, 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.CFrame = AWAY
	p.Parent = folder
	return p
end

local function dripEmitter(into: BasePart): ParticleEmitter
	local D = CFG.Drips
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.LightInfluence = CFG.Mist.Texture, ColorSequence.new(Theme.Sky.Rain.Drop), 1
	e.Enabled = false
	e.Rate, e.Lifetime, e.Speed = 0, NumberRange.new(D.Life * 0.7, D.Life), NumberRange.new(1, 3)
	e.EmissionDirection, e.Orientation, e.Squash = Enum.NormalId.Bottom, Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(2.2)
	e.Size = NumberSequence.new(D.Size)
	e.Transparency = NumberSequence.new(0.25, 0.6)
	e.Parent = into
	return e
end

local function mistEmitter(into: BasePart, level: number): ParticleEmitter
	local M = CFG.Mist
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.LightInfluence = M.Texture, ColorSequence.new(Theme.Sky.Rain.Drop), 1
	e.Rate, e.Lifetime, e.Speed = M.Rate[level], NumberRange.new(M.Life[1], M.Life[2]), NumberRange.new(0, 1.5)
	e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Top, Vector2.new(40, 40)
	e.Size = NumberSequence.new(M.Size[1], M.Size[2])
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, M.Transparency), NumberSequenceKeypoint.new(1, 1) })
	e.Enabled = false
	e.Parent = into
	return e
end

local function build()
	clear()
	local mine = generation
	local level = QualityService.GetLevel()
	task.spawn(function()
		if not RainMesh.ready() then
			return
		end
		local made = 0
		local function rest(): boolean
			made += 1
			if made % CFG.PerFrame == 0 then
				task.wait()
			end
			return mine == generation
		end
		for kind, pool in pools do
			for _ = 1, math.ceil(CFG.Rate[level] * CFG.Life * CFG.Pool) do
				local p = RainMesh.part(kind)
				if not p or mine ~= generation then
					if p then
						p:Destroy()
					end
					break
				end
				p.CFrame, p.Parent = AWAY, folder
				table.insert(pool, { part = p, on = nil, at = AWAY, t = 9, size = p.Size, stage = 0, alpha = 0, base = p.Size, vx = 0, vz = 0 })
				if not rest() then
					return
				end
			end
		end
		for _ = 1, CFG.Runs.Most[level] do
			local p = RainMesh.part("Runs")
			if not p or mine ~= generation then
				if p then
					p:Destroy()
				end
				break
			end
			p.CFrame, p.Parent = AWAY, folder
			table.insert(runs, { part = p, on = nil, at = AWAY, slide = Vector3.zero, t = 9, life = 1, alpha = 0, shown = 0 })
			if not rest() then
				return
			end
		end
		for _ = 1, CFG.Drips.Most[level] do
			local h = holderPart("RainDrips", Vector3.new(CFG.Drips.Wide, 0.1, 0.1))
			table.insert(drips, { holder = h, emitter = dripEmitter(h), on = nil, at = Vector3.zero, ends = 0 })
			if not rest() then
				return
			end
		end
		if CFG.Mist.Rate[level] > 0 then
			local h = holderPart("RainMist", Vector3.new(CFG.Mist.Across, 1, CFG.Mist.Across))
			mistPart, mist = h, mistEmitter(h, level)
		end
	end)
end

---------------------------------------------------------------- landings

-- A frame standing on this spot: its up along the ground's normal, turned by `turn`.
local function standing(at: Vector3, up: Vector3, turn: number): CFrame
	local side = up:Cross(Vector3.new(cos(turn), 0.01, sin(turn))).Unit
	return CFrame.fromMatrix(at, side, up)
end

-- Which way a splash is turned: its own x, the side it leans to, lies along the wind.
local function lean(): number
	local fall = RainAir.fall()
	if fall.X * fall.X + fall.Z * fall.Z < CFG.Calm * CFG.Calm then
		return rng:NextNumber(0, TAU)
	end
	return math.atan2(fall.X, -fall.Z) + rng:NextNumber(-CFG.Turn, CFG.Turn)
end

-- How hard the gusts strike this spot just now, 0..1: patches that run over the ground with the wind.
local function struck(x: number, z: number): number
	local fall, c = RainAir.fall(), CFG.Clump
	local n = math.noise((x - clock * fall.X * 0.6) / c, (z - clock * fall.Z * 0.6) / c, clock * 0.4)
	return 1 - CFG.Bare * smooth(0.5 - n * 1.6)
end

local function place(kind: string, on: BasePart?, at: CFrame, scale: number, alpha: number, vx: number, vz: number)
	local pool = pools[kind]
	local s = pool[(nextOf :: any)[kind]]
	if not s then
		return
	end
	(nextOf :: any)[kind] = (nextOf :: any)[kind] % #pool + 1
	s.on, s.at = on, if on then on.CFrame:ToObjectSpace(at) else at
	s.t, s.stage, s.alpha, s.vx, s.vz = 0, 0, alpha, vx, vz
	local tall = CFG.Small + (1 - CFG.Small) * RainAir.here()
	s.size = Vector3.new(scale, scale * tall * (0.8 + 0.4 * rng:NextNumber()), scale)
end

local function wetten(part: BasePart, level: number)
	local w = wetOnes[part]
	if w then
		w.seen = clock
		return
	end
	local S = CFG.Shine
	if wetCount >= S.Most[level] or part.Reflectance > S.Already or part.Transparency > 0.1 or part.Material == Enum.Material.Neon or part.Material == Enum.Material.ForceField or soft[part.Material] then
		return
	end
	wetCount += 1
	wetOnes[part] = { was = part.Reflectance, wet = 0, set = part.Reflectance, seen = clock }
end

-- Where water that runs down this face of a part leaves it.
local function lowerEdge(part: BasePart, at: Vector3, normal: Vector3): Vector3
	local down = -Vector3.yAxis + normal * normal.Y
	if down.Magnitude < 0.05 then
		return at
	end
	local p, d, half = part.CFrame:PointToObjectSpace(at), part.CFrame:VectorToObjectSpace(down.Unit), part.Size / 2
	local far = math.huge
	for _, q in { { p.X, d.X, half.X }, { p.Y, d.Y, half.Y }, { p.Z, d.Z, half.Z } } do
		if abs(q[2]) > 0.05 then
			far = min(far, ((if q[2] > 0 then q[3] else -q[3]) - q[1]) / q[2])
		end
	end
	return p + d * clamp(far, 0, 80)
end

local function dripFrom(part: BasePart, at: Vector3, eye: Vector3, edge: Vector3?)
	local d = drips[dripTurn]
	if not d or d.ends > clock or (part.CFrame:PointToWorldSpace(at) - eye).Magnitude > CFG.Drips.Range then
		dripTurn = dripTurn % max(#drips, 1) + 1
		return
	end
	dripTurn = dripTurn % #drips + 1
	d.edge = edge
	d.on, d.at, d.ends = part, at, clock + CFG.Drips.Stay * rng:NextNumber(0.6, 1.4)
	d.emitter.Rate = CFG.Drips.Rate * soaked + CFG.Drips.Pour * smooth((soaked - CFG.Drips.Full[1]) / (CFG.Drips.Full[2] - CFG.Drips.Full[1])) -- in a downpour the eaves run
end

-- Sails, yards and awnings: the water leaves at the lower of their long edges.
local function dripTagged(eye: Vector3)
	local list = CollectionService:GetTagged(CFG.Drips.Tag)
	if #list == 0 then
		return
	end
	-- a few tries for one that is near: a town has hundreds
	local part: BasePart? = nil
	for _ = 1, CFG.Drips.Picks do
		local one = list[rng:NextInteger(1, #list)]
		if one:IsA("BasePart") and (one.Position - eye).Magnitude < CFG.Drips.Range + one.Size.Magnitude / 2 then
			part = one
			break
		end
	end
	if not part then
		return
	end
	local half, lowest, best, edge = part.Size / 2, math.huge, Vector3.zero, Vector3.xAxis
	local across = rng:NextNumber(-0.9, 0.9)
	-- its four edges along x and its four along z: the lowest one drips
	for _, y in { -0.96, 1 } do
		for _, side in { -0.98, 0.98 } do
			for _, lengthwise in { true, false } do
				local middle = if lengthwise then Vector3.new(0, y * half.Y, side * half.Z) else Vector3.new(side * half.X, y * half.Y, 0)
				local high = part.CFrame:PointToWorldSpace(middle).Y
				if high < lowest - 0.05 then
					lowest, edge = high, if lengthwise then Vector3.xAxis else Vector3.zAxis
					best = middle + edge * (across * (if lengthwise then half.X else half.Z))
				end
			end
		end
	end
	dripFrom(part, best, eye, edge)
end

local function runOver(hit: RaycastResult, eye: Vector3)
	local R = CFG.Runs
	local r = runs[runTurn]
	if not r or r.t < r.life or not rays then
		return
	end
	local size = Vector3.new(rng:NextNumber(R.Wide[1], R.Wide[2]), 1, rng:NextNumber(R.Long[1], R.Long[2]))
	for _, other in runs do
		if other.t < other.life and (other.part.CFrame.Position - hit.Position).Magnitude < R.Apart then
			return
		end
	end
	local n = hit.Normal
	local slope = Vector3.new(n.X, 0, n.Z)
	local level = if slope.Magnitude > 0.02 then slope.Unit else Vector3.new(RainAir.fall().X, 0, RainAir.fall().Z + 0.01).Unit
	local way = (level - n * level:Dot(n)).Unit -- down the slope, along the boards
	local speed = R.Speed[1] + R.Speed[2] * slope.Magnitude
	local life = min(rng:NextNumber(R.Life[1], R.Life[2]), R.Far / speed)
	-- it must have boards under it from its first to its last place
	for _, along in { -size.Z / 2, size.Z / 2 + speed * life } do
		local spot = workspace:Raycast(hit.Position + way * along + Vector3.yAxis * 2, Vector3.yAxis * -4, rays)
		if not spot or spot.Instance ~= hit.Instance or abs((spot.Position - hit.Position):Dot(n)) > 0.3 then
			return
		end
	end
	runTurn = runTurn % #runs + 1
	local back = way -- the picture runs towards the part's back
	local side = n:Cross(back).Unit
	local at = CFrame.fromMatrix(hit.Position + n * R.Lift, side, n)
	local on = if hit.Instance:IsA("Terrain") then nil else hit.Instance :: BasePart
	r.on, r.at, r.slide = on, if on then on.CFrame:ToObjectSpace(at) else at, way * speed
	if on then
		r.slide = on.CFrame:VectorToObjectSpace(r.slide)
	end
	r.t, r.life, r.alpha = 0, life, R.Alpha * rng:NextNumber(0.6, 1)
	r.part.Size = Vector3.new(size.X, 0.05, size.Z)
end

-- A patch near the edge of a floor is drawn in from it, so that nothing splashes on air.
local function inside(on: BasePart, at: Vector3, normal: Vector3, reach: number): Vector3
	if normal:Dot(on.CFrame.UpVector) < 0.98 then
		return at
	end
	local p, half = on.CFrame:PointToObjectSpace(at), on.Size / 2
	local x, z = max(half.X - reach, 0), max(half.Z - reach, 0)
	return on.CFrame:PointToWorldSpace(Vector3.new(clamp(p.X, -x, x), p.Y, clamp(p.Z, -z, z)))
end

local function land(eye: Vector3, look: Vector3, level: number)
	local params = rays
	if not params then
		return
	end
	local fall = RainAir.fall()
	local turn = if rng:NextNumber() < CFG.Ahead then math.atan2(look.Z, look.X) + rng:NextNumber(-CFG.Spread, CFG.Spread) else rng:NextNumber(0, TAU)
	local far = CFG.Reach[1] + (CFG.Reach[2] - CFG.Reach[1]) * rng:NextNumber() ^ CFG.Near
	local x, z = eye.X + cos(turn) * far, eye.Z + sin(turn) * far
	if rng:NextNumber() > struck(x, z) then
		return
	end
	local way = fall / -fall.Y
	local hit = workspace:Raycast(Vector3.new(x, eye.Y, z) - way * CFG.From, way * CFG.Long, params)
	local grow = 1 + (CFG.Grow[2] - 1) * smooth((far - CFG.Grow[1]) / (CFG.Reach[2] - CFG.Grow[1]))
	local strong = CFG.Small + (1 - CFG.Small) * RainAir.here()
	local alpha = CFG.Alpha * strong
	if Sea then
		local t = SeaClock.now()
		-- where the drop meets the sea: two steps are enough, the rain is steep and the waves are not
		local sx, sz = x, z
		local high = Sea.height(sx, sz, t)
		for _ = 1, 2 do
			sx, sz = x + way.X * (eye.Y - high), z + way.Z * (eye.Y - high)
			high = Sea.height(sx, sz, t)
		end
		if Sea.covers(sx, sz) and (not hit or hit.Position.Y < Sea.height(hit.Position.X, hit.Position.Z, t) - CFG.Awash) then
			if abs(sx - eye.X) + abs(sz - eye.Z) < CFG.SeaReach then
				local a, b = Sea.height(sx + 2, sz, t), Sea.height(sx, sz + 2, t)
				local up = Vector3.new(high - a, 2, high - b).Unit
				local vx, vz = Sea.current(sx, sz, t)
				place("Water", nil, standing(Vector3.new(sx, high, sz) + up * CFG.SeaLift[level], up, lean()), grow, alpha, vx, vz)
				ground += (high - ground) * 0.1
			end
			return
		end
	end
	if not hit then
		return
	end
	local on = if hit.Instance:IsA("Terrain") then nil else hit.Instance :: BasePart
	ground += (hit.Position.Y - ground) * 0.1
	if hit.Material == Enum.Material.Water then
		place("Water", nil, standing(hit.Position + Vector3.yAxis * 0.1, Vector3.yAxis, lean()), grow, alpha, 0, 0)
		return
	end
	if on then
		wetten(on, level)
	end
	if hit.Normal.Y < CFG.Drips.Shed and on and clock > dripAt then
		dripAt = clock + CFG.Drips.Every
		dripFrom(on, lowerEdge(on, hit.Position, hit.Normal), eye)
	end
	if hit.Normal.Y < CFG.Steep then
		return
	end
	-- a patch is flat: on small or broken ground it is drawn small
	local across = RainMesh.CFG.Land.Across
	local spot = hit.Position
	if on then
		local small = clamp(min(on.Size.X, on.Size.Z) / across, 0.12, 1)
		grow = if small < 1 then small else min(grow, min(on.Size.X, on.Size.Z) / across)
		spot = inside(on, spot, hit.Normal, across * grow / 2)
	end
	place("Land", on, standing(spot + hit.Normal * 0.06, hit.Normal, lean()), grow, alpha, 0, 0)
	if hit.Normal.Y > CFG.Runs.Flat and far < CFG.Runs.Range and clock > runAt and not soft[hit.Material] then
		runAt = clock + CFG.Runs.Every
		runOver(hit, eye)
	end
end

local function onBodies(dt: number, eye: Vector3)
	local B = CFG.Bodies
	bodyOwed += B.Rate * RainAir.here() * dt
	if bodyOwed < 1 then
		return
	end
	bodyOwed = min(bodyOwed - 1, 1)
	for _, player in Players:GetPlayers() do
		local body = player.Character
		if not body then
			continue
		end
		local spot = B.Spots[rng:NextInteger(1, #B.Spots)]
		local part = body:FindFirstChild(spot[1])
		if part and part:IsA("BasePart") then
			local at = part.Position
			if (at - eye).Magnitude < B.Range and RainAir.open(at.X, at.Y + 2, at.Z) then
				local on = part.CFrame * CFrame.new(rng:NextNumber(-spot[2], spot[2]), spot[3], rng:NextNumber(-0.3, 0.3))
				place("Land", part, on, B.Scale, CFG.Alpha, 0, 0)
				wetten(part, QualityService.GetLevel())
			end
		end
	end
end

---------------------------------------------------------------- every frame

local function move(part: BasePart, to: CFrame)
	table.insert(moved, part)
	table.insert(frames, to)
end

local function stepPatches(dt: number)
	for _, pool in pools do
		for _, s in pool do
			if s.t > CFG.Life then
				if s.stage ~= 9 then
					s.stage = 9
					s.part.Transparency = 1
					move(s.part, AWAY)
				end
				continue
			end
			local u = s.t / CFG.Life
			s.t += dt
			-- up fast, wide slowly, gone softly: three sizes are enough at this speed
			local stage = 1 + math.floor(u * 3)
			if stage ~= s.stage then
				s.stage = stage
				local wide, tall = 0.62 + 0.19 * stage, ({ 0.7, 1.1, 0.75, 0.5 })[stage]
				s.part.Size = s.base * s.size * Vector3.new(wide, tall, wide)
				s.part.Transparency = 1 - s.alpha * ({ 0.85, 1, 0.55, 0.2 })[stage]
			end
			local on = s.on
			if on then
				move(s.part, on.CFrame * s.at)
			else
				if s.vx ~= 0 or s.vz ~= 0 then
					s.at += Vector3.new(s.vx * dt, 0, s.vz * dt)
				end
				move(s.part, s.at)
			end
		end
	end
end

local function stepRuns(dt: number)
	for _, r in runs do
		if r.t >= r.life then
			if r.shown > 0 then
				r.shown = 0
				r.part.Transparency = 1
				move(r.part, AWAY)
			end
			continue
		end
		r.t += dt
		r.at += r.slide * dt
		local u = r.t / r.life
		local alpha = r.alpha * smooth(u * 4) * smooth((1 - u) * 3)
		if abs(alpha - r.shown) > 0.03 then
			r.shown = max(alpha, 0.001)
			r.part.Transparency = 1 - r.shown
		end
		move(r.part, if r.on then r.on.CFrame * r.at else r.at)
	end
end

local function stepDrips(eye: Vector3, raining: boolean)
	local D = CFG.Drips
	local fall = RainAir.fall()
	local pull = Vector3.new(fall.X * 0.5, -D.Fall, fall.Z * 0.5)
	for _, d in drips do
		if d.on and d.on.Parent and d.ends > clock and raining then
			local at = d.on.CFrame:PointToWorldSpace(d.at)
			local along = if d.edge then d.on.CFrame:PointToWorldSpace(d.at + d.edge) - at else Vector3.xAxis
			local back = along:Cross(Vector3.yAxis)
			move(d.holder, if back.Magnitude > 0.1 then CFrame.fromMatrix(at, along, back.Unit:Cross(along)) else CFrame.new(at))
			if not d.emitter.Enabled then
				d.emitter.Acceleration = pull
				d.emitter.Enabled = true
			end
		elseif d.emitter.Enabled then
			d.emitter.Enabled = false
		end
	end
	if raining and #drips > 0 and clock > dripAt then
		dripAt = clock + D.Every
		dripTagged(eye)
	end
end

-- A puff must be gone before a fast ship carries the eye through it, or it vanishes from the whole view in one frame:
-- the faster the eye flies, the further ahead of its flight they are born.
local function mistPlace(dt: number, eye: Vector3, look: Vector3): Vector3
	local M = CFG.Mist
	local step = (eye - mistEye) / max(dt, 1 / 240)
	mistEye = eye
	step = Vector3.new(step.X, 0, step.Z)
	if step.Magnitude > M.Most * 3 then -- a jump of the camera, not a flight
		step = Vector3.zero
	end
	flight = flight:Lerp(step, min(dt / M.Turn, 1))
	local speed = flight.Magnitude
	local near = eye + Vector3.new(look.X, 0, look.Z) * M.Ahead
	if speed < 1 then
		return near
	end
	local clear = M.Across / 2 + M.Size[2] / 2 + min(speed, M.Most) * M.Life[2]
	return near:Lerp(eye + flight / speed * clear, min(speed / M.Fast, 1))
end

local function stepMist(dt: number, eye: Vector3, look: Vector3)
	local e, p = mist, mistPart
	if not e or not p then
		return
	end
	local at = mistPlace(dt, eye, look)
	local on = RainAir.here() > CFG.Mist.From and abs(eye.Y - ground) < 120
	if e.Enabled ~= on then
		e.Enabled = on
	end
	if on then
		local fall = RainAir.fall()
		e.Acceleration = Vector3.new(fall.X * 0.4, 0, fall.Z * 0.4)
		move(p, CFrame.new(at.X, ground + 1.5, at.Z))
	end
end

-- Things hit by rain take a shine, slowly, and lose it slowly.
local function stepShine(raining: boolean)
	local S = CFG.Shine
	if clock < shineAt then
		return
	end
	local dt = 0.25
	shineAt = clock + dt
	for part, w in wetOnes do
		if not part.Parent then
			wetOnes[part] = nil
			wetCount -= 1
			continue
		end
		local rainedOn = raining and clock - w.seen < 6
		w.wet = clamp(w.wet + (if rainedOn then dt / S.Wet else -dt / S.Dry), 0, 1)
		if w.wet == 0 and not rainedOn then
			unwet(part)
		elseif abs(w.was + S.Add * w.wet - w.set) > S.Step or (w.wet == 1 and w.set < w.was + S.Add) then
			w.set = w.was + S.Add * w.wet
			part.Reflectance = w.set
		end
	end
end

function RainLands.step(dt: number, eye: Vector3)
	if not folder then
		return
	end
	clock += dt
	local here = RainAir.here()
	soaked += (here - soaked) * min(dt / CFG.Drips.Soak, 1)
	local level = QualityService.GetLevel()
	local look = workspace.CurrentCamera.CFrame.LookVector
	table.clear(moved)
	table.clear(frames)
	if here > 0 and #pools.Land > 0 then
		owed = min(owed + CFG.Rate[level] * here ^ 1.6 * dt, CFG.RaysAFrame)
		while owed >= 1 do
			owed -= 1
			land(eye, look, level)
		end
		onBodies(dt, eye)
	end
	stepPatches(dt)
	stepRuns(dt)
	stepDrips(eye, here > 0.1)
	stepMist(dt, eye, look)
	stepShine(here > 0)
	if #moved > 0 then
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function RainLands.start(into: Instance)
	if folder then
		return
	end
	folder = into
	for _, name in CFG.Runs.Soft do
		soft[(Enum.Material :: any)[name]] = true
	end
	findSea()
	build()
	connection = QualityService.OnChanged(build)
end

function RainLands.stop()
	clear()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	folder, Sea = nil, nil
end

return RainLands
