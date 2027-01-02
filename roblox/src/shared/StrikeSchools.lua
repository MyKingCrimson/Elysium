--!strict
-- Purpose: what a school of magic adds to a sword strike (client): fire, storm, sea, holy light or blood on top of the white cut that StrikeFX draws.
-- Dependencies: StrikeData (Schools: every number and colour), StrikeCombos (the strikes drawn as whole combos), ObjectPool; StrikeFX calls it and lends it its loop, folder and rays.
-- Public: init(host), rowOf(body), begin(body, strength, tip), feed(swing, tip, base), finish(swing), hit(attacker, target, position, blow, strength, finisher, bright),
--   allowFlash(body?), reduced(), stats(), stop().

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CFG = require(ReplicatedStorage:WaitForChild("StrikeData"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local StrikeCombos = require(ReplicatedStorage:WaitForChild("StrikeCombos"))
local StrikeCritical = require((script.Parent :: Instance):WaitForChild("StrikeCritical")) :: any
local DATA = CFG.Schools
local COMBO = DATA.Combo :: { [string]: any }
local ASSETS, STAND_IN = CFG.Assets :: { [string]: any }, CFG.Schools.StandIn :: { [string]: string }
local ROWS = DATA.Rows :: { [string]: any }
local UP = Vector3.yAxis
local MAX_DT = 1 / 30 -- longest step the water is simulated with

local StrikeSchools = {}

export type Host = {
	run: (effect: { step: (now: number, dt: number) -> boolean, done: () -> () }) -> (),
	folder: () -> Instance,
	ray: (origin: Vector3, direction: Vector3, ignore: { Instance }) -> RaycastResult?,
	level: () -> number,
}
export type Swing = {
	row: any, -- fitted to the weapon
	base: any, -- the same row as it stands in the data
	body: Model,
	strength: number,
	points: { Vector3 }, -- the blade's path, at row.Along
	last: Vector3?,
	velocity: Vector3,
	travelled: number, pace: number?,
	near: boolean, -- close enough for more than the cut
	done: boolean,
	ended: number,
	spent: boolean, -- the element that plays once per strike has played
	claimed: boolean, -- holds one of the row's Cap places until the swing ends
	water: any,
	struckAt: number,
	spentAt: number?, -- storm: when the bolt fell; the cut fades from then on
	struck: any, -- storm: the hit that arrived before the cut was finished
}
type Link = { a0: Attachment, a1: Attachment, beam: Beam }
type Node = { at: Attachment, emitters: { [string]: ParticleEmitter } }

local player = Players.LocalPlayer
local host: Host
local holder: Part? = nil
local nodes: { Node } = {}
local nextNode = 0
local lightsAlive = 0
local alive: { [string]: number } = {}
local swings: { [Model]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local flashTimes: { number } = {}
local flashedAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local splashes: { any } = {}
local WARM = { "StrikeCut", "FireStrikeFlame", "StrikeGlow", "StormStrikeBolt", "SeaStrikeWater", "SeaStrikeFoam", "SeaStrikeDrop", "HolyStrikeShaft", "BloodStrikeSplash", "Starburst", "Core", "Spark", "Dust", "FireStrikeLickA", "FireStrikeLickB", "FireStrikeGround", "SeaStrikeSkin", "HolyStrikeWedge", "HolyStrikeStar", "BreathFrostCloud", "StormBoltA", "StormBoltB", "StormBoltC", "StormArcA", "StormMark", "StormCutCloud", "StormCutVeins", "StormScorch", "StormChar", "StormRing", "StormBurst", "StormSmoke", "FireTongue", "FireBlade", "FireEdge", "FireWake", "FireEaten", "FireDry", "FirePillar", "SeaTorn", "SeaJet", "SeaMist", "SeaBand", "HolyChain", "HolyCuff", "HolyShaft", "HolyFall", "HolyPool", "HolyBand", "BloodBand", "BloodThread", "BloodCoat", "BloodPool", "NaturePetal", "NaturePetalStream", "NatureLeaf", "NatureLeafStream", "NatureNeedle", "NatureNeedleStream", "NatureSeed", "NatureSeedStream", "NatureBloom", "NatureBloomStream", "DeathBand", "DeathBound", "DeathRot", "DeathShred", "DeathFlash", "PlainBand", "PlainLine", "PlainGrass", "PlainArc", "ForceCap", "ForceRing", "ForceCrater", "WishSheet", "WishLine", "WishPluck", "WishGround", "AshInk", "AshFlake", "AshGround", "AshBand" }
local WARM_AFTER, WARM_AGAIN = 2, 300 -- seconds after a spawn, and at least this long between two warm-ups
local WARM_SECONDS, WARM_SIZE, WARM_COLUMNS, WARM_CLEAR = 12, 3, 5, 0.98 -- how long, studs per image, images side by side, how clear

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function image(name: string): string?
	local id = ASSETS[name]
	if not id or id == 0 then
		local other = STAND_IN[name]
		id = other and ASSETS[other]
	end
	return if type(id) == "number" and id > 0 then "rbxassetid://" .. tostring(id) else nil
end

local function isNight(): boolean
	local hour = Lighting.ClockTime
	return hour >= DATA.Night.From or hour < DATA.Night.To
end

local function dim(colour: Color3, by: number): Color3
	return Color3.new(math.min(1, colour.R * by), math.min(1, colour.G * by), math.min(1, colour.B * by))
end

local function rootOf(body: Model?): BasePart?
	local root = body and body:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function near(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= DATA.Far
end

-- counts one more live element of a row; false when its cap for this quality level is reached
local function claim(row: any): boolean
	local n = alive[row.Element] or 0
	if n >= (row.Cap[host.level()] or 0) then return false end
	alive[row.Element] = n + 1
	return true
end

local function release(row: any)
	alive[row.Element] = math.max(0, (alive[row.Element] or 0) - 1)
end

local function holderPart(): Part
	local current = holder
	if current and current.Parent then return current end
	local part = Instance.new("Part")
	part.Name = "StrikeSchools"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.CFrame = CFrame.identity
	part.Parent = host.folder()
	holder = part
	table.clear(nodes)
	return part
end

---------------------------------------------------------------------------
-- Flashing safety: one shared gate for every strike on this screen
---------------------------------------------------------------------------
function StrikeSchools.reduced(): boolean
	return player ~= nil and player:GetAttribute(DATA.Flash.Attribute) == true
end

-- True when one more big flash may be shown now (and counts it). A strike (one body's swing) gets one.
function StrikeSchools.allowFlash(body: Model?): boolean
	if StrikeSchools.reduced() then return false end
	local now = os.clock()
	while flashTimes[1] and now - flashTimes[1] >= DATA.Flash.Window do table.remove(flashTimes, 1) end
	if #flashTimes >= DATA.Flash.PerSecond then return false end
	if body then
		local swing = swings[body]
		if flashedAt[body] and swing and not (swing.done and now - swing.ended > DATA.Remember) then return false end
		flashedAt[body] = now
	end
	table.insert(flashTimes, now)
	return true
end

---------------------------------------------------------------------------
-- Shared pieces: beams laid along points, emitter points, lights
---------------------------------------------------------------------------
-- A pooled beam keeps its two attachments as children; in use they stand on the holder part.
local beamPool = ObjectPool.new(function(): Instance
	local beam = Instance.new("Beam")
	beam.LightInfluence = 0
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	local a0 = Instance.new("Attachment")
	local a1 = Instance.new("Attachment")
	a0.Parent = beam
	a1.Parent = beam
	beam.Attachment0, beam.Attachment1 = a0, a1
	return beam
end, 240)

local function takeLink(texture: string?, colour: Color3, emission: number, z: number, segments: number): Link
	local beam = beamPool:take() :: Beam
	local link: Link = { a0 = beam.Attachment0 :: Attachment, a1 = beam.Attachment1 :: Attachment, beam = beam }
	local parent = holderPart()
	beam.Texture = texture or ""
	beam.Color = ColorSequence.new(colour)
	beam.LightEmission = emission
	beam.ZOffset = z
	beam.FaceCamera = true
	beam.Segments = segments
	beam.CurveSize0, beam.CurveSize1 = 0, 0
	beam.TextureSpeed = 0
	beam.TextureLength = 1
	beam.Brightness = 1
	beam:SetTextureOffset(0)
	beam.Enabled = false
	link.a0.Parent = parent
	link.a1.Parent = parent
	beam.Parent = parent
	return link
end

local function giveLink(link: Link)
	link.beam.Enabled = false
	for _, at in { link.a0, link.a1 } do at.Parent = link.beam end
	beamPool:give(link.beam)
end

local function giveAll(links: { Link })
	for _, link in links do giveLink(link) end
	table.clear(links)
end

-- Lays links end to end through points, as one band that faces the camera. width(s) and alpha(s): s runs 0..1 from the
-- first point to the last. Two links share one side line at the point where they meet: beams that face the camera by
-- themselves (FaceCamera) each pick their own, and show a hard cut at every joint (seen in Studio, Dec 22).
local function lay(links: { Link }, points: { Vector3 }, curved: boolean, width: (s: number) -> number, alpha: (s: number) -> number)
	local n = #points
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else UP * 1000
	local frames: { CFrame }, wide: { number } = {}, {}
	local before: Vector3? = nil
	for k = 1, n do
		local p = points[k]
		local a, b = points[k - 1] or p, points[k + 1] or p
		local run = b - a
		if not curved and k > 1 and k < n then
			-- a sharp corner is mitred: its side line halves the angle, and the band keeps its width round it
			local into, out = p - a, b - p
			if into.Magnitude > 1e-3 and out.Magnitude > 1e-3 then run = into.Unit + out.Unit end
		end
		local x = if run.Magnitude > 1e-3 then run.Unit else Vector3.xAxis
		local side = x:Cross(eye - p)
		if side.Magnitude < 1e-3 then side = if math.abs(x.Y) < 0.95 then x:Cross(UP) else x:Cross(Vector3.xAxis) end
		side = side.Unit
		if before and side:Dot(before) < 0 then side = -side end
		before = side
		frames[k] = CFrame.fromMatrix(p, x, side)
		local w = width((k - 1) / (n - 1))
		if not curved and k < n and (b - p).Magnitude > 1e-3 then w /= math.max(0.65, x:Dot((b - p).Unit)) end
		wide[k] = w
	end
	for k, link in links do
		if k >= n then
			link.beam.Enabled = false
			continue
		end
		local curve = if curved then (points[k + 1] - points[k]).Magnitude / 3 else 0
		link.a0.WorldCFrame, link.a1.WorldCFrame = frames[k], frames[k + 1]
		link.beam.FaceCamera = false
		link.beam.CurveSize0, link.beam.CurveSize1 = curve, curve
		link.beam.Width0, link.beam.Width1 = wide[k], wide[k + 1]
		link.beam.Transparency = NumberSequence.new(math.clamp(alpha((k - 1) / (n - 1)), 0, 1), math.clamp(alpha(k / (n - 1)), 0, 1))
		link.beam.Enabled = true
	end
end

local FLIPBOOK = { [2] = Enum.ParticleFlipbookLayout.Grid2x2, [4] = Enum.ParticleFlipbookLayout.Grid4x4, [8] = Enum.ParticleFlipbookLayout.Grid8x8 }

local function emitterOf(node: Node, key: string, spec: any): ParticleEmitter?
	local made = node.emitters[key]
	if made then return made end
	local texture = image(spec.Asset)
	if not texture then return nil end
	local e = Instance.new("ParticleEmitter")
	e.Name = key
	e.Enabled = false
	e.Rate = 0
	e.Texture = texture
	e.LightEmission = spec.Emission
	e.LightInfluence = if spec.Lit == true then 1 else spec.Lit or 0 -- a share: partly lit by the world, partly by itself
	e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	e.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	e.Drag = spec.Drag or 0
	e.ZOffset = spec.ZOffset or 0
	e.EmissionDirection = Enum.NormalId.Top
	if spec.Turn then e.Rotation = NumberRange.new(-spec.Turn, spec.Turn) end
	e.Brightness = spec.Bright or 1
	if spec.Squash then e.Squash = NumberSequence.new(spec.Squash) end -- above 0: longer and thinner
	-- Hold: a flipbook that burns out by itself is only let in and out (a number: the moment it is let out, before its last frames)
	e.Transparency = NumberSequence.new(if spec.Hold then {
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.08, spec.Alpha[1]),
		NumberSequenceKeypoint.new(if spec.Hold == true then 0.8 else spec.Hold, spec.Alpha[2]),
		NumberSequenceKeypoint.new(if spec.Hold == true then 0.99 else spec.Hold + 0.1, 1),
		NumberSequenceKeypoint.new(1, 1),
	} else {
		NumberSequenceKeypoint.new(0, spec.Alpha[1]),
		NumberSequenceKeypoint.new(0.6, lerp(spec.Alpha[1], spec.Alpha[2], 0.5)),
		NumberSequenceKeypoint.new(1, 1),
	})
	local keys: { ColorSequenceKeypoint } = {}
	local colours: { Color3 } = spec.Colors
	for i, colour in colours do table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(1, #colours - 1), colour)) end
	if #keys == 1 then table.insert(keys, ColorSequenceKeypoint.new(1, colours[1])) end
	e.Color = ColorSequence.new(keys)
	if spec.Velocity then e.Orientation = Enum.ParticleOrientation.VelocityParallel elseif spec.Upright then e.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp end
	-- the flipbook only applies to the real sheet, not to a stand-in image
	if spec.Flipbook and (ASSETS[spec.Asset] or 0) > 0 then
		e.FlipbookLayout = FLIPBOOK[spec.Flipbook]
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = node.at
	node.emitters[key] = e
	return e
end

-- Throws the puffs of a row named in `names` from one point. Each call uses its own point, because particles take
-- the place their attachment has when the frame is drawn, not when Emit was called.
local function burst(row: any, names: { string }, position: Vector3, direction: Vector3, carry: Vector3, times: number, size: number)
	size *= row.Fit or 1
	local parent = holderPart()
	local cap = DATA.Nodes[host.level()] or 1
	nextNode = nextNode % cap + 1
	local node = nodes[nextNode]
	if not node then
		local at = Instance.new("Attachment")
		at.Parent = parent
		node = { at = at, emitters = {} }
		nodes[nextNode] = node
	end
	node.at.WorldCFrame = CFrame.fromMatrix(position, if math.abs(direction.Y) < 0.95 then direction:Cross(UP).Unit else direction:Cross(Vector3.xAxis).Unit, direction)
	for _, name in names do
		local spec = row.Puffs[name]
		local count = math.floor((spec.Count[host.level()] or 0) * times + 0.5)
		local e = if count > 0 then emitterOf(node, row.Element .. name, spec) else nil
		if e then
			e.Size = NumberSequence.new(spec.Size[1] * size, spec.Size[2] * size)
			e.Acceleration = UP * (spec.Rise or 0) + carry
			e:Emit(count)
		end
	end
end

-- A light that follows `at` until it returns nil, then fades. Hard = one full-strength flash of that length first.
local function shine(row: any, at: () -> Vector3?, bright: boolean)
	local L = row.Light
	if not L or lightsAlive >= (DATA.Lights[host.level()] or 0) then return end
	if L.Flash and not bright then return end
	local where = at()
	if not where then return end
	lightsAlive += 1
	local point = Instance.new("Attachment")
	point.WorldPosition = where
	point.Parent = holderPart()
	local light = Instance.new("PointLight")
	light.Color = L.Color
	light.Range = L.Range
	light.Shadows = false
	light.Brightness = 0
	light.Parent = point
	local t0 = os.clock()
	local letGo: number? = nil
	host.run({
		step = function(now: number): boolean
			local spot = at()
			if spot then point.WorldPosition = spot elseif not letGo then letGo = now end
			local t = now - (if L.Hard or L.Rise then t0 else (letGo or now))
			local k: number
			if L.Hard then
				k = if t < L.Hard then 1 else (1 - (t - L.Hard) / L.Fade) * L.Rest
			elseif L.Rise then
				k = if t < L.Rise then lerp(0.3, 1, t / L.Rise) else 1 - smooth(L.Rise, L.Fade, t)
			else
				k = math.min(1, (now - t0) / 0.06) * (1 - t / L.Fade)
			end
			light.Brightness = L.Brightness * math.max(0, k) * (if L.Day and not isNight() then L.Day else 1)
			return k > 0 or now <= t0 -- its first step can come in the frame it was made
		end,
		done = function()
			point:Destroy()
			lightsAlive -= 1
		end,
	})
end

---------------------------------------------------------------------------
-- Elements: each may have start(swing), feed(swing, at, from), stop(swing), hit(swing?, row, info)
---------------------------------------------------------------------------
type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
type Element = {
	start: ((s: Swing) -> ())?,
	feed: ((s: Swing, at: Vector3, base: Vector3) -> ())?,
	stop: ((s: Swing) -> ())?,
	hit: ((s: Swing?, row: any, info: HitInfo) -> ())?,
}
local elements: { [string]: Element } = {}

-- Fire: flames born along the cut that rise and burn out together.
local FIRE_PUFFS = { "Body", "Core", "Ember" }
elements.Fire = {
	start = function(s: Swing)
		s.claimed = claim(s.row)
		if not s.claimed then return end
		shine(s.row, function(): Vector3? return if s.done then nil else s.last or s.points[1] end, true)
	end,
	feed = function(s: Swing, at: Vector3, _: Vector3)
		local step = s.row.Spacing[host.level()]
		if not s.claimed or s.travelled < step then return end
		-- a fast blade passes several steps in one frame: each gets its flame, or the cut burns in patches
		local count = math.min(math.floor(s.travelled / step), s.row.PerFrame)
		s.travelled %= step
		local before = s.points[#s.points - 1] or at
		for k = 1, count do
			burst(s.row, FIRE_PUFFS, before:Lerp(at, k / count), UP, s.velocity * s.row.Carry, 1, lerp(0.85, 1.2, s.strength))
		end
	end,
	stop = function(s: Swing)
		if s.claimed then release(s.row) end
		s.claimed = false
	end,
	hit = function(_: Swing?, row: any, info: HitInfo)
		burst(row, FIRE_PUFFS, info.position, UP, info.blow * 6, row.OnHit, lerp(1, 1.4, info.strength))
	end,
}

-- Storm: one bolt out of the sky onto the one who is hit, that jumps to a new shape a few times while it thins out.
local function broken(points: { Vector3 }, rough: { number }, splits: number): { Vector3 }
	local out = points
	for r = 1, splits do
		local finer = { out[1] }
		for i = 1, #out - 1 do
			local a, b = out[i], out[i + 1]
			local length = (b - a).Magnitude
			local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (length * (rough[r] or rough[#rough]) * 2)
			table.insert(finer, a:Lerp(b, 0.35 + math.random() * 0.3) + jitter)
			table.insert(finer, b)
		end
		out = finer
	end
	return out
end

local function pieces(row: any, count: number): ({ Link }, { Link })
	local texture = image("StormStrikeBolt")
	local glow: { Link }, core: { Link } = {}, {}
	for _ = 1, count do
		table.insert(core, takeLink(texture, row.Core, 1, 0.3, 1))
		-- violet drawn as light turns white on a bright sky: the outer band is nearly paint
		table.insert(glow, takeLink(texture, row.Glow, if isNight() then row.GlowNight else row.GlowDay, 0.2, 1))
	end
	return glow, core
end

-- Where a bolt starts in the sky and goes to ground: past the far side of the one who was hit, or at the end of a cut that hit nobody.
-- The third value is where it passes the blow.
local function boltEnds(s: Swing, info: any): (Vector3, Vector3, Vector3)
	local row = s.row
	local own = s.body:GetPivot().Position
	local root = info and rootOf(info.target)
	local at = if info then info.position else s.points[#s.points]
	local middle = if root then root.Position else at
	local away = (middle - own) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 1e-3 then away.Unit else Vector3.xAxis
	-- its top leans to the side the blade came from
	local side = away:Cross(UP)
	if side:Dot(s.points[1] - middle) < 0 then side = -side end
	local past = Vector3.new(middle.X, at.Y, middle.Z) + away * (if root then row.Past else 0)
	local ignore: { Instance } = { s.body, host.folder() }
	if info then table.insert(ignore, info.target) end
	local ground = host.ray(past, -UP * row.GroundReach, ignore)
	return past + UP * row.Sky + side * row.Slant, if ground then ground.Position else past - UP * 3, past
end

-- One line from top to bottom through uneven kinks, left and right in turn, that never turns back up.
local function boltLine(row: any, top: Vector3, foot: Vector3, count: number): { Vector3 }
	local camera = workspace.CurrentCamera
	local run = foot - top
	local across = run:Cross(if camera then camera.CFrame.Position - top else Vector3.zAxis)
	across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
	across = Vector3.new(across.X, 0, across.Z)
	local out = { top }
	local way = if math.random() < 0.5 then 1 else -1
	for k = 1, count - 1 do
		local u = (k + (math.random() - 0.5) * 2 * row.Uneven) / count
		out[k + 1] = top + run * u + across * (way * lerp(row.Kink[1], row.Kink[2], math.random()))
		way = -way
	end
	out[count + 1] = foot
	return out
end

local function bolt(s: Swing, info: any, bright: boolean)
	local row = s.row
	if s.spent or not s.near or #s.points < 3 or not claim(row) then return end
	s.spent, s.spentAt = true, os.clock()
	local q = host.level()
	local top, foot, blow = boltEnds(s, info)
	local count = row.Kinks[q]
	local glow, core = pieces(row, count)
	local branches: { { glow: { Link }, core: { Link } } } = {}
	for _ = 1, row.Branches[q] do
		local g, c = pieces(row, 2 ^ row.BranchSplits)
		table.insert(branches, { glow = g, core = c })
	end
	shine(row, function(): Vector3? return blow end, bright)
	local t0 = os.clock()
	local shape = 0
	local main: { Vector3 } = {}
	local forks: { { Vector3 } } = {}
	host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= row.Life then return false end
			local want = shape
			for i, at in row.Shapes do if t >= at then want = math.max(want, i) end end
			if want ~= shape then
				shape = want
				main = boltLine(row, top, foot, count)
				for i in branches do
					-- each leaves the bolt at a corner of its own and goes on outward and down
					local k = math.clamp(math.floor(count * lerp(row.BranchFrom[1], row.BranchFrom[2], (i - math.random() * 0.6) / #branches) + 0.5) + 1, 2, count)
					if k % 2 ~= i % 2 then k += if k < count then 1 else -1 end -- the corners go left and right in turn, so the branches do too
					local start = main[k]
					local out = (start - (main[k - 1] + main[k + 1]) / 2) * Vector3.new(1, 0, 1)
					out = if out.Magnitude > 1e-3 then out.Unit else Vector3.xAxis
					local length = (foot - top).Magnitude * lerp(row.BranchShare[1], row.BranchShare[2], math.random())
					local goal = start + (out * 0.8 - UP).Unit * length
					if goal.Y < foot.Y then goal = Vector3.new(goal.X, foot.Y, goal.Z) end
					forks[i] = broken({ start, goal }, row.BranchRough, row.BranchSplits)
				end
			end
			local left = 1 - t / row.Life
			local function wide(share: number): (number) -> number
				return function(p: number): number return lerp(row.Width[1], row.Width[2], p) * share end
			end
			local function thin(share: number): (number) -> number
				return function(p: number): number return lerp(row.BranchWidth[1], row.BranchWidth[2], p) * share end
			end
			lay(glow, main, false, wide(1), function(): number return 1 - left ^ 0.5 end)
			lay(core, main, false, wide(row.CoreShare), function(): number return 1 - left ^ 0.8 end)
			for i, fork in branches do
				if forks[i] then
					lay(fork.glow, forks[i], false, thin(1), function(): number return 1 - left ^ 0.6 end)
					lay(fork.core, forks[i], false, thin(row.CoreShare), function(): number return 1 - left end)
				end
			end
			return true
		end,
		done = function()
			giveAll(glow)
			giveAll(core)
			for _, fork in branches do
				giveAll(fork.glow)
				giveAll(fork.core)
			end
			release(row)
		end,
	})
end

elements.Storm = {
	feed = function(s: Swing, _: Vector3)
		if s.struck and not s.spent and os.clock() - s.struckAt >= s.row.Follow then bolt(s, s.struck, s.struck.bright) end
	end,
	stop = function(s: Swing)
		if s.spent then return end
		local struck = s.struck
		bolt(s, struck, if struck then struck.bright else StrikeSchools.allowFlash(s.body))
	end,
	hit = function(s: Swing?, row: any, info: HitInfo)
		-- the server's hit comes while the blade is still on its way on this screen: the bolt waits a moment for it
		if s and s.done then bolt(s, info, info.bright) elseif s then s.struck, s.struckAt = info, os.clock() end
		burst(row, { "Star" }, info.position, info.blow, Vector3.zero, 1, lerp(1, 1.4, info.strength))
		local ground = host.ray(info.position, -UP * 7, { info.target, host.folder() })
		if ground then burst(row, { "Ground" }, ground.Position + UP * 0.1, UP, Vector3.zero, 1, 1) end
	end,
}

-- Sea: strips of water thrown off the blade, on springs, that overshoot, fall and pour out on the ground.
type Drop = { p: Vector3, v: Vector3, born: number, landed: boolean }

-- The water that runs on along the ground: a flat card, twice as long as wide, foam only at its front.
-- shape (optional): one torn patch of several, { Long, Wide = shares of the card's length and of its half width, Seconds, Slide, Film }
local function groundCard(row: any, at: Vector3, heading: Vector3, foam: Color3, shape: any?)
	local card = row.Card
	local flat = heading * Vector3.new(1, 0, 1)
	if host.level() < card.From or flat.Magnitude < 1e-3 or not claim(card) then return end
	flat = flat.Unit
	local long, wide = if shape then shape.Long else 1, if shape then shape.Wide else 1
	local seconds, slide = if shape then shape.Seconds else card.Seconds, if shape then shape.Slide else card.Slide
	local film = if shape and not shape.Film then nil else takeLink(image("StrikeGlow"), card.Film, 0, 0, 1)
	local foamAlpha = if card.FoamNight and isNight() then card.FoamNight else card.FoamAlpha
	local lace = takeLink(image("SeaStrikeFoam"), foam, 0, 0.05, 1)
	local side = flat:Cross(UP)
	local t0 = os.clock()
	host.run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			local eased = 1 - (1 - u) * (1 - u)
			local length = lerp(card.Length[1], card.Length[2], eased) * long
			local back = at + flat * (slide * eased) + UP * card.Lift
			for _, link in if film then { film, lace } else { lace } do
				-- not facing the camera, a beam is as wide as its attachments' Y axis is long: across the ground
				link.a0.WorldCFrame = CFrame.fromMatrix(back, flat, side)
				link.a1.WorldCFrame = CFrame.fromMatrix(back + flat * length, flat, side)
				link.beam.FaceCamera = false
				link.beam.Width0, link.beam.Width1 = length / 2 * wide, length / 2 * wide
				link.beam.Transparency = NumberSequence.new(lerp(if link == film then card.FilmAlpha else foamAlpha, 1, u * u))
				link.beam.Enabled = true
			end
			return true
		end,
		done = function()
			if film then giveLink(film) end
			giveLink(lace)
			release(card)
		end,
	})
end

elements.Sea = {
	start = function(s: Swing)
		local row = s.row
		if not claim(row) then return end
		local q = host.level()
		local night = isNight()
		local body = if night then dim(row.Water, row.NightBody) else row.Water
		local foam = if night then dim(row.Foam, row.NightEdge) else row.Foam
		local texture = image("SeaStrikeWater")
		local floor = host.ray(s.points[1] or s.body:GetPivot().Position, -UP * 14, { s.body, host.folder() })
		local floorY = if floor then floor.Position.Y + 0.08 else -math.huge
		local heading = s.body:GetPivot().LookVector * Vector3.new(1, 0, 1)
		heading = if heading.Magnitude > 1e-3 then heading.Unit else Vector3.zero
		local strands: { any } = {}
		for i = 1, row.Count[q] do
			local spec = row.Strands[i]
			local strand = { spec = spec, drops = {} :: { Drop }, water = {} :: { Link }, foam = {} :: { Link }, streaks = {} :: { { Link } }, poured = 0 }
			for _ = 1, row.Points[q] - 1 do
				local link = takeLink(texture, body, 0, 0.1, 6)
				link.beam.TextureSpeed = spec.Scroll
				link.beam:SetTextureOffset(spec.From)
				table.insert(strand.water, link)
				if q >= row.FoamFrom and i == 1 then -- one white lip for the whole body of water: a line round each strip reads as claws
					local lip = takeLink(texture, foam, 0.2, 0.25, 6)
					lip.beam.TextureSpeed = spec.Scroll * 1.4
					lip.beam:SetTextureOffset((spec.From + 0.5) % 1)
					table.insert(strand.foam, lip)
				end
			end
			if i == 1 and q >= row.Streaks.From then
				for k in row.Streaks.Lines do
					local links: { Link } = {}
					for _ = 1, row.Points[q] - 1 do
						local link = takeLink(image("StrikeGlow"), if night then dim(row.Streaks.Color, row.NightBody) else row.Streaks.Color, 0.1, 0.2, 6)
						table.insert(links, link)
					end
					strand.streaks[k] = links
				end
			end
			table.insert(strands, strand)
		end
		s.water = strands
		local t0 = os.clock()
		host.run({
			step = function(now: number, dt: number): boolean
				local t = now - t0
				if s.done and now - s.ended >= row.Life then return false end
				if not s.done and t > 2 then return false end -- a swing whose end never came
				local h = math.min(dt, MAX_DT)
				local fade = if s.done then smooth(row.Life * 0.55, row.Life, now - s.ended) else 0
				local lead: { Vector3 }? = nil
				for _, strand in strands do
					local drops: { Drop } = strand.drops
					local positions: { Vector3 } = {}
					for i, d in drops do
						if not d.landed then
							local a, b = drops[i - 1], drops[i + 1]
							local pull = Vector3.zero
							for _, other in { a, b } do
								if other then
									local gap = other.p - d.p
									if gap.Magnitude > row.Rest then pull += gap.Unit * (gap.Magnitude - row.Rest) * row.Spring end
								end
							end
							if now - d.born > row.FallAfter then pull -= UP * row.Gravity end
							-- the water leaves the cut: it is thrown on the way the fighter faces, past the one who is hit
							if now - d.born < row.PushFor then pull += heading * row.Push end
							d.v = (d.v + pull * h) * math.exp(-strand.spec.Drag * h * 0.5)
							d.p += d.v * h
							if d.p.Y <= floorY then
								d.p = Vector3.new(d.p.X, floorY, d.p.Z)
								d.landed = true
								-- only where the water is seen pouring in: a crown at the fighter's own feet belongs to nothing
								if strand.poured < row.Pours and (d.p - s.body:GetPivot().Position):Dot(heading) > row.PourFrom then
									strand.poured += 1
									burst(row, { "Crown" }, d.p + UP * 0.05, (UP + heading * 0.7).Unit, Vector3.zero, strand.spec.Share, 1)
									if strand == strands[1] then groundCard(row, d.p, heading, foam) end
								end
							end
						end
						positions[i] = d.p + UP * strand.spec.Side
					end
					if not lead then
						lead = positions
					elseif #lead >= 2 and #positions >= 2 then
						for i, p in positions do
							local share = (i - 1) / (#positions - 1)
							local on = share * (#lead - 1) + 1
							local k = math.min(math.floor(on), #lead - 1)
							positions[i] = lead[k]:Lerp(lead[k + 1], on - k):Lerp(p, smooth(0, row.Part, share))
						end
					end
					if #positions >= 2 then
						local width = row.Width * strand.spec.Share * lerp(0.8, 1.25, s.strength)
						-- thin at the tail, full in the middle, and the tail lets go first
						local function shape(p: number): number return width * (0.05 + 0.95 * math.sin(math.pi * math.clamp(p * 0.98 + 0.01, 0, 1))) end
						-- and water lying on the ground is drawn by the card and the crown, not by the band: a band there reads as a slab
						local function gone(p: number): number
							local at = positions[math.floor(p * (#positions - 1) + 1.5)]
							local air = smooth(floorY + 0.1, floorY + row.Foot, at.Y - UP.Y * strand.spec.Side)
							return 1 - (1 - row.Clear) * air * (1 - math.clamp(fade * 1.7 - p * 0.7, 0, 1))
						end
						lay(strand.water, positions, true, shape, gone)
						-- the foam runs along the water's outer edge, away from the one who struck: down the middle it reads as a painted line
						local camera = workspace.CurrentCamera
						local middle = s.body:GetPivot().Position
						local function beside(out: number): { Vector3 }
							local line: { Vector3 } = {}
							for i, p in positions do
								local run = (positions[i + 1] or p) - (positions[i - 1] or p)
								local across = if camera then run:Cross(camera.CFrame.Position - p) else Vector3.zero
								if across.Magnitude > 1e-3 then
									across = across.Unit
									if across:Dot(p - middle) < 0 then across = -across end
									p += across * (shape((i - 1) / (#positions - 1)) * out)
								end
								line[i] = p
							end
							return line
						end
						for k, links in strand.streaks do
							local line = row.Streaks.Lines[k]
							lay(links, beside(line.Out), true, function(p: number): number return shape(p) * line.Share end, function(p: number): number return 1 - (1 - gone(p)) * (1 - row.Streaks.Alpha) end)
						end
						if #strand.foam > 0 then lay(strand.foam, beside(row.EdgeOut), true, function(p: number): number return shape(p) * row.EdgeShare end, function(p: number): number return 1 - (1 - gone(p)) * row.EdgeAlpha end) end
					end
				end
				return true
			end,
			done = function()
				for _, strand in strands do
					giveAll(strand.water)
					giveAll(strand.foam)
					for _, links in strand.streaks do giveAll(links) end
				end
				s.water = nil
				release(row)
			end,
		})
	end,
	feed = function(s: Swing, _: Vector3)
		if not s.water then return end
		local row = s.row
		local n = row.Points[host.level()]
		local now = os.clock()
		for _, strand in s.water do
			local drops: { Drop } = strand.drops
			local last = drops[#drops]
			local from = s.points[math.max(1, #s.points - math.floor(strand.spec.Delay * 60 + 0.5))] -- a late strand trails the blade
			-- spread the points over the whole cut
			if #drops < n and (not last or (from - last.p).Magnitude > row.Gap) then
				local v = s.velocity * row.Carry
				if v.Magnitude > row.MaxSpeed then v = v.Unit * row.MaxSpeed end
				-- the end of a swing comes back toward the fighter: the water does not
				local facing = s.body:GetPivot().LookVector
				local back = v:Dot(facing)
				if back < 0 then v -= facing * (back * row.NoReturn) end
				table.insert(drops, { p = from, v = v, born = now, landed = false })
			end
		end
	end,
}

-- Holy: the cut hangs still (StrikeFX, row.Cut.Still) and gives its light over to parallel shafts on the one hit.
elements.Holy = {
	hit = function(_: Swing?, row: any, info: HitInfo)
		local root = rootOf(info.target)
		local camera = workspace.CurrentCamera
		if not root or not camera or not claim(row) then return end
		local ground = host.ray(root.Position, -UP * 10, { info.target, host.folder() })
		local foot = if ground then ground.Position else root.Position - UP * 3
		local look = (foot - camera.CFrame.Position) * Vector3.new(1, 0, 1)
		look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
		local side = look:Cross(UP)
		local lean, power = math.rad(row.Lean), if isNight() then row.Power.Night else row.Power.Day
		local axis = UP * math.cos(lean) + side * math.sin(lean)
		local texture = image("HolyStrikeShaft")
		local shafts: { any } = {}
		for i = 1, row.Count[host.level()] do
			local spec = row.Shafts[i]
			local link = takeLink(texture, if isNight() then row.Cut.Body else row.Shaft, if isNight() then row.Glow.Night else row.Glow.Day, 0, 12)
			local base = foot + side * spec.Side + look * 0.5
			link.a0.WorldPosition, link.a1.WorldPosition = base, base + axis * spec.Height
			link.beam.Width0, link.beam.Width1 = spec.Width, spec.Width
			table.insert(shafts, { link = link, spec = spec })
		end
		shine(row, function(): Vector3? return info.position end, true)
		local t0 = os.clock()
		local moted = false
		host.run({
			step = function(now: number): boolean
				local t = now - t0
				if t >= row.Release + row.ReleaseTime then return false end
				if t < row.Start then return true end
				if not moted then
					moted = true
					for _, way in { -1, 1 } do burst(row, { "Mote" }, foot + side * (way * row.MoteSide), UP, Vector3.zero, 0.5, 1) end
				end
				local swell = smooth(row.Start, row.Start + row.Swell, t)
				for _, shaft in shafts do
					local H = shaft.spec.Height
					local edge = lerp(-row.Edge, H + 0.01, smooth(row.Release, row.Release + row.ReleaseTime, t))
					local keys: { NumberSequenceKeypoint } = {}
					for k = 0, 8 do
						local y = H * k / 8
						local light = smooth(0, 1.5, y + 0.4) * (1 - smooth(H * row.Top, H, y)) * smooth(edge, edge + row.Edge, y)
						keys[k + 1] = NumberSequenceKeypoint.new(k / 8, 1 - math.min(light * swell * shaft.spec.Strength * power, 1))
					end
					shaft.link.beam.Transparency = NumberSequence.new(keys)
					shaft.link.beam.Enabled = true
				end
				return true
			end,
			done = function()
				for _, shaft in shafts do giveLink(shaft.link) end
				release(row)
			end,
		})
	end,
}

-- Blood: each hit throws a splash of liquid out behind the victim; it hangs and flows, then is gathered above the victim's head
-- and runs into the blade once the combo ends (a finisher), or fades when it is broken off. The splash is a skinned mesh (made by
-- models/strikefx/blood_splash.py) with a thin glowing shell round it; its joints are placed one by one.
type Skin = { part: MeshPart, bones: { Bone }, turn: { CFrame } } -- turn = each bone's own rotation in the mesh as imported
type Joint = { finger: number, at: number, rest: Vector3, frame: CFrame, seed: number } -- at = 0 at the root, 1 at a finger's head
type Shape = { joints: { Joint }, body: MeshPart, glow: MeshPart? }
local shapes: { [string]: Shape } = {}
local skinPools: { [MeshPart]: any } = {}

-- A frame whose X runs along `run`, its Y as near `up` as it can be.
local function facing(at: Vector3, run: Vector3, up: Vector3): CFrame
	local x = if run.Magnitude > 1e-3 then run.Unit else Vector3.xAxis
	local y = up - x * up:Dot(x)
	if y.Magnitude < 0.05 then y = if math.abs(x.X) < 0.9 then Vector3.xAxis - x * x.X else Vector3.zAxis - x * x.Z end
	return CFrame.fromMatrix(at, x, y.Unit)
end

-- The joints before and after a joint on its finger (Root is joint 1, then three for each finger).
local function neighbours(k: number): (number, number)
	if k == 1 then return 1, 1 end
	local first = (k - 2) % 3 == 0
	return if first then 1 else k - 1, if (k - 2) % 3 == 2 then k else k + 1
end

local function bonesOf(part: Instance): { Bone }
	local found: { Bone } = {}
	for _, child in part:GetDescendants() do
		if child:IsA("Bone") then
			local finger, step = string.match(child.Name, "^F(%d+)_(%d+)$")
			if child.Name == "Root" then found[1] = child elseif finger and step then found[2 + (tonumber(finger) :: number - 1) * 3 + (tonumber(step) :: number - 1)] = child end
		end
	end
	return found
end

-- What a splash looks like at rest, read once from its imported mesh; nil while the mesh is not in the place.
local function shapeOf(name: string): Shape?
	if shapes[name] then return shapes[name] end
	local folder = ReplicatedStorage:FindFirstChild(CFG.Crescent.Folder)
	local body, glow = folder and folder:FindFirstChild(name), folder and folder:FindFirstChild(name .. "Glow")
	if not (body and body:IsA("MeshPart")) then return nil end
	local bones = bonesOf(body)
	if #bones < 4 or (#bones - 1) % 3 ~= 0 then return nil end
	local at: { Vector3 } = {}
	for k, bone in bones do at[k] = body.CFrame:ToObjectSpace(bone.WorldCFrame).Position end
	local joints: { Joint } = {}
	for k in bones do
		local a, b = neighbours(k)
		joints[k] = {
			finger = if k == 1 then 0 else (k - 2) // 3 + 1, at = if k == 1 then 0 else ((k - 2) % 3 + 1) / 3, rest = at[k] - at[1],
			frame = facing(Vector3.zero, if k == 1 then Vector3.xAxis else at[b] - at[a], UP), seed = (k * 7.31) % 40,
		}
	end
	local shape: Shape = { joints = joints, body = body, glow = if glow and glow:IsA("MeshPart") then glow else nil }
	shapes[name] = shape
	return shape
end

local function takeSkin(template: MeshPart, colour: Color3, material: Enum.Material, shine: number, read: ((part: Instance) -> { Bone })?): Skin
	local bonesIn = read or bonesOf
	local pool = skinPools[template]
	if not pool then
		pool = ObjectPool.new(function(): Instance
			local part = template:Clone()
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			return part
		end, 6)
		skinPools[template] = pool
	end
	local part = pool:take() :: MeshPart
	part.Color = colour
	part.Material = material
	part.Reflectance = shine
	part.Parent = holderPart()
	local bones, turn = bonesIn(part), {}
	for k, bone in bonesIn(template) do turn[k] = template.CFrame:ToObjectSpace(bone.WorldCFrame).Rotation end
	return { part = part, bones = bones, turn = turn }
end

local function giveSkin(template: MeshPart, skin: Skin)
	local pool = skinPools[template]
	if pool then pool:give(skin.part) else skin.part:Destroy() end
end

-- Where a blood strike's liquid goes home to: the blade's tip while it is held up, else the hilt (marks the combat client keeps on
-- the blade), else the attacker. Nil once the attacker is gone.
local function homeOf(attacker: Model?): Vector3?
	if not attacker or not attacker:IsDescendantOf(workspace) then return nil end
	local tip, hilt = attacker:FindFirstChild("TrailTip", true), attacker:FindFirstChild("TrailBase", true)
	if tip and hilt and tip:IsA("Attachment") and hilt:IsA("Attachment") then
		local a, b = tip.WorldPosition, hilt.WorldPosition
		return if a.Y > b.Y + 1 then a else b
	end
	local root = rootOf(attacker)
	return if root then root.Position + UP * 1.5 else nil
end

-- The point above and behind the victim's head where the liquid gathers before it goes home.
local function gatherAt(row: any, target: Model, attacker: Model?, fallback: Vector3): Vector3
	local root, from = rootOf(target), rootOf(attacker)
	local at = if root then root.Position else fallback
	local away = if from then (at - from.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	return at + UP * row.Return.Over + (if away.Magnitude > 1e-3 then away.Unit else Vector3.zero) * row.Return.Behind
end

-- The thin stream from the point above the victim's head to the blade: strands wound round each other.
-- It follows the victim: a finisher knocks them back while their liquid gathers.
local function stream(row: any, target: Model, attacker: Model?, hitAt: Vector3, startsAt: number, waves: number)
	local cfg = row.Return.Stream
	local strands: { { Link } } = {}
	for k = 1, cfg.Strands[host.level()] do
		strands[k] = {}
		for i = 1, cfg.Points - 1 do
			local link = takeLink(image("BloodStrikeSplash"), if k == 1 then row.Body else row.Body:Lerp(row.Edge, 0.3), 0, 0.1 * k, 4)
			link.beam.TextureSpeed = cfg.Scroll
			link.beam.TextureLength = 0.5 -- one strand of the image runs over two links
			link.beam:SetTextureOffset(((i + k) % 2) * 0.5)
			strands[k][i] = link
		end
	end
	local tailAt = cfg.Tail + row.Return.Next * waves
	local from = gatherAt(row, target, attacker, hitAt)
	host.run({
		step = function(now: number): boolean
			local t = now - startsAt
			if t < cfg.From then return true end
			local home = homeOf(attacker)
			if t >= tailAt + cfg.TailRun or not home then return false end
			local front = (t - cfg.From) / cfg.Run * (1 + cfg.Soft)
			local tail = (t - tailAt) / cfg.TailRun * (1 + cfg.Soft)
			-- level with the gathering point until it is above the blade, then down to it
			if rootOf(target) then from = gatherAt(row, target, attacker, hitAt) end
			local hand = rootOf(attacker)
			local bend = Vector3.new(home.X, math.max(from.Y, home.Y) + cfg.Lift, home.Z) + (if hand then hand.CFrame.LookVector:Cross(UP) * cfg.Bow else Vector3.zero)
			local run = home - from
			local side = run:Cross(UP)
			side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
			for k, links in strands do
				local points: { Vector3 } = {}
				for i = 1, cfg.Points do
					local u = (i - 1) / (cfg.Points - 1)
					local p = from:Lerp(bend, u):Lerp(bend:Lerp(home, u), u)
					local turn = u * cfg.Turns * 2 * math.pi - now * cfg.Spin + k * math.pi
					local along = (bend - from):Lerp(home - bend, u)
					local up = side:Cross(along)
					up = if up.Magnitude > 1e-3 then up.Unit else UP
					points[i] = p + (side * math.cos(turn) + up * math.sin(turn)) * (cfg.Twist * (1 - 0.8 * u))
				end
				lay(links, points, true, function(u: number): number return lerp(cfg.Width[1], cfg.Width[2], u) end, function(u: number): number
					return 1 - math.clamp((front - u) / cfg.Soft, 0, 1) * (1 - math.clamp((tail - u) / cfg.Soft, 0, 1))
				end)
			end
			return true
		end,
		done = function()
			for _, links in strands do giveAll(links) end
		end,
	})
end

local function combo(target: Model, attacker: Model?): { any }
	local list = {}
	for _, sp in splashes do
		if sp.target == target and sp.attacker == attacker and not sp.backAt then table.insert(list, sp) end
	end
	return list
end

local turnOf = 0 -- the splash shapes take turns, and each second one is mirrored, so no two in a row are alike
elements.Blood = {
	hit = function(_: Swing?, row: any, info: HitInfo)
		local now = os.clock()
		local q = host.level()
		local root = rootOf(info.target)
		if not root then return end
		-- a new hit keeps the older liquid in the air a while longer, and knocks it
		local older = combo(info.target, info.attacker)
		for _, sp in older do
			sp.last = now
			sp.knock = now
		end
		if info.finisher then
			for i, sp in older do sp.backAt = now + row.Return.After + row.Return.Next * i end
			stream(row, info.target, info.attacker, info.position, now + row.Return.After, #older)
		end
		turnOf += 1
		local shape = shapeOf(row.Shapes[turnOf % #row.Shapes + 1])
		if not shape then return end
		local mine = 0
		for _, sp in splashes do if sp.target == info.target then mine += 1 end end
		if mine >= row.PerVictim[q] or not claim(row) then return end

		local own = player ~= nil and info.target == player.Character
		local size = (if own then row.Own.Size else 1) * lerp(row.Reach[1], row.Reach[2], info.strength)
		local clear = if own then row.Own.Alpha else 0
		local from = rootOf(info.attacker)
		local away = (info.away or if from then root.Position - from.Position else root.CFrame.LookVector) * Vector3.new(1, 0, 1)
		away = if away.Magnitude > 1e-3 then away.Unit else Vector3.zAxis
		-- the cut's own line: how the blade crossed the body
		local cut = info.blow - away * info.blow:Dot(away)
		cut = if cut.Magnitude > 0.2 then cut.Unit else away:Cross(UP)
		local up = cut:Cross(away)
		if up.Y < -0.2 then cut, up = -cut, -up end -- its liquid lifts, whichever way the blade went
		local start = info.position + away * row.Out
		local night = isNight()
		local body = takeSkin(shape.body, row.Body, row.Material, row.Shine)
		local glow = if q >= row.GlowFrom and shape.glow then takeSkin(shape.glow, row.Edge, Enum.Material.Neon, 0) else nil
		local glowAlpha = if night then row.Glow.Night else row.Glow.Day
		local skins = if glow then { body, glow } else { body }
		local joints = shape.joints
		local centre = start + away * (2.5 * size) + UP * size
		for _, skin in skins do skin.part.CFrame = CFrame.new(centre) end -- the engine culls a mesh by its part's box
		local loose = own -- drops come off once, not on the victim's own screen
		-- row.Cling: what was thrown stops in the air and lays itself on the side of the body it came out of; the body carries it from then on
		local C = row.Cling
		local outward = root.CFrame:VectorToObjectSpace(away)
		local spot = if C then Vector3.new(lerp(-1, 1, (turnOf * 0.382) % 1) * C.Spread, lerp(C.High[1], C.High[2], (turnOf * 0.618) % 1), 0) else Vector3.zero

		local splash = { target = info.target, attacker = info.attacker, last = now, knock = -math.huge, backAt = if info.finisher then now + row.Return.After else nil :: number? }
		table.insert(splashes, splash)
		local over: Vector3? = nil
		local fingers = (#joints - 1) / 3
		host.run({
			step = function(t: number): boolean
				local age = t - now
				local back = if splash.backAt then t - splash.backAt else -1
				local fade = 0
				if not splash.backAt then
					fade = math.max(smooth(row.Life, row.Life + row.Fade, t - splash.last), smooth(row.Longest, row.Longest + row.Fade, age))
				end
				if back > 0 and (not over or rootOf(splash.target)) then over = gatherAt(row, splash.target, splash.attacker, info.position) end
				if back > 0 and not homeOf(splash.attacker) then fade = smooth(0, row.Fade, back) end
				if fade >= 1 then return false end
				local thrown = 1 - math.exp(-row.Throw * age)
				local flow = smooth(0.05, 0.5, age) * row.Sway
				local knocked = t - splash.knock
				local ripple = if knocked < 1.2 then math.exp(-4.5 * knocked) * math.sin(knocked * 13) * row.Ripple else 0
				local creep = 1 + row.Creep * math.min(age, 2) -- it never quite stops
				local at: { Vector3 } = {}
				local drawn = 1
				local held = if C then smooth(C.From, C.From + C.Takes, age) else 0
				local torso = if held > 0 then splash.target:FindFirstChild("UpperTorso") or rootOf(splash.target) else nil -- the torso leans, the root does not
				local carrier = if torso and torso:IsA("BasePart") then torso else nil
				if not carrier then held = 0 end
				local side_, out_ = Vector3.xAxis, away
				if carrier then
					out_ = carrier.CFrame:VectorToWorldSpace(outward)
					side_ = UP:Cross(out_)
					side_ = if side_.Magnitude > 1e-3 then side_.Unit else Vector3.xAxis
				end
				for k, joint in joints do
					local w, rest = joint.at, joint.rest
					local p = start + (away * rest.X + up * rest.Y + cut * rest.Z) * (size * thrown * creep) + UP * ((row.Lift * rest.X + 0.5 * w * w) * size * thrown)
					local r = t * row.SwayRate + joint.finger * 2.4
					p += Vector3.new(math.sin(r - w * 2.2), 1.2 * math.sin(r * 0.85 - w * 3 + 1), math.sin(r * 1.1 - w * 2 + 4)) * (flow * (0.2 + 0.8 * w) * (1 - 0.85 * held))
					if carrier then
						-- its fingers spread over their back, the ends hang and grow longer
						local angle = joint.finger * 2.4 + joint.seed * 0.05
						local long = C.Long * (0.7 + 0.3 * math.sin(joint.finger * 5.1)) * w * size
						local down = (C.Hangs + C.Runs * math.min(age, 3)) * w * w
						local lies = carrier.Position + side_ * (spot.X + math.cos(angle) * long) + UP * (spot.Y + math.sin(angle) * long * 0.9 - down) + out_ * (C.Off + 0.16 * math.sin(r * 1.3 + w * 3) * w)
						p = p:Lerp(lies, held)
					end
					local out = p - centre
					if out.Magnitude > 1e-3 then p += out.Unit * ripple end
					if over then
						-- what is nearest the way over goes first and pulls the fingers after it, one a little later than the next
						local wait = row.Return.Stagger * (0.92 * w + (if joint.finger > 0 then 0.08 * (joint.finger - 1) / math.max(1, fingers - 1) else 0))
						local u = math.clamp((back - wait) / row.Return.Time, 0, 1)
						drawn = math.min(drawn, u)
						u = u ^ 1.7
						p = p:Lerp(over + away * 1.2, u):Lerp((over + away * 1.2):Lerp(over, u), u)
					else
						drawn = 0
					end
					at[k] = p
				end
				if not loose and age >= row.SplitAt then
					loose = true
					for k, joint in joints do
						if joint.at == 1 then burst(row, { "Drop" }, at[k], (at[k] - start).Unit, Vector3.zero, 1 / fingers, 1) end
					end
				end
				local alpha = 1 - smooth(0, 0.04, age) * (1 - fade) * (1 - clear) * (1 - smooth(0.25, 0.75, drawn))
				if carrier then
					for _, skin in skins do skin.part.CFrame = CFrame.new(carrier.Position + UP) end -- the engine culls it by its part
				end
				for k, joint in joints do
					local a, b = neighbours(k)
					local frame = facing(at[k], if k == 1 then at[2 + 3 * (fingers // 2)] - at[1] else at[b] - at[a], up)
					local turned = frame * joint.frame:Inverse()
					for _, skin in skins do skin.bones[k].WorldCFrame = turned * skin.turn[k] end
				end
				body.part.Transparency = alpha
				if glow then glow.part.Transparency = 1 - (1 - alpha) * (1 - glowAlpha) * (1 - smooth(row.Return.Time * 0.7, row.Return.Time * 1.4, back)) end
				return drawn < 1
			end,
			done = function()
				giveSkin(shape.body, body)
				if glow then giveSkin(shape.glow :: MeshPart, glow) end
				local index = table.find(splashes, splash)
				if index then table.remove(splashes, index) end
				release(row)
			end,
		})
	end,
}

---------------------------------------------------------------------------
-- The strikes drawn as whole combos: StrikeCombos adds its elements and uses the pieces above
---------------------------------------------------------------------------
local function pieces(): any
	return {
		host = host, lay = lay, takeLink = takeLink, giveAll = giveAll, burst = burst, shine = shine, claim = claim, release = release, image = image, isNight = isNight,
		rootOf = rootOf, homeOf = homeOf, broken = broken, groundCard = groundCard, takeSkin = takeSkin, giveSkin = giveSkin, pool = ObjectPool.new,
		uploaded = function(name: string): boolean return (ASSETS[name] or 0) > 0 end,
		assets = function(): Instance return ReplicatedStorage:FindFirstChild(CFG.Crescent.Folder) or ReplicatedStorage end,
		isMe = function(body: Model): boolean return player ~= nil and body == player.Character end,
	}
end

-- The same tools for effects that are no sword strike but must look like the schools (BreathFX). After init.
function StrikeSchools.lend(): any
	assert(host, "StrikeFX.start() comes first")
	return pieces()
end

---------------------------------------------------------------------------
-- What StrikeFX calls
---------------------------------------------------------------------------
-- Draws every image and blood mesh once, so that the first strike with a school already looks right.
local function warmUp()
	-- An image is only fetched when something first draws it, in a sharpness that fits its size on the screen; until then a beam
	-- is a flat slab and a flame does not show at all (seen in Studio Dec 22; PreloadAsync alone, or drawing them hair-thin, did
	-- not help, nor did one second per image). So all images hang side by side ahead of the camera, large and all but clear. This
	-- waits for a character in the world: behind the title menu the world itself is still loading.
	local camera = workspace.CurrentCamera
	local warm: { Link } = {}
	for _, name in WARM do
		local texture = image(name)
		if texture then table.insert(warm, takeLink(texture, Color3.new(1, 1, 1), 0, 0, 1)) end
	end
	-- the same for the blood splash: its first one showed the thin shell without the liquid
	local skins: { { template: MeshPart, skin: Skin } } = {}
	for _, name in ROWS.blood.Shapes do
		local shape = shapeOf(name)
		if shape then
			for _, template in { shape.body, shape.glow } do
				table.insert(skins, { template = template, skin = takeSkin(template, Color3.new(), Enum.Material.SmoothPlastic, 0) })
			end
		end
	end
	for _, template in StrikeCombos.warm(COMBO) do
		table.insert(skins, { template = template, skin = takeSkin(template, Color3.new(), Enum.Material.SmoothPlastic, 0) })
	end
	local t0 = os.clock()
	host.run({
		step = function(now: number): boolean
			camera = workspace.CurrentCamera
			if camera then
				local rows = math.ceil(#warm / WARM_COLUMNS)
				for i, link in warm do
					local x = ((i - 1) % WARM_COLUMNS - (WARM_COLUMNS - 1) / 2) * WARM_SIZE
					local y = (math.floor((i - 1) / WARM_COLUMNS) - (rows - 1) / 2) * WARM_SIZE
					link.a0.WorldPosition = camera.CFrame * Vector3.new(x, y - WARM_SIZE / 2, -7)
					link.a1.WorldPosition = camera.CFrame * Vector3.new(x, y + WARM_SIZE / 2, -7)
					link.beam.Width0, link.beam.Width1 = WARM_SIZE, WARM_SIZE
					link.beam.Transparency = NumberSequence.new(WARM_CLEAR)
					link.beam.Enabled = true
				end
				for _, entry in skins do
					entry.skin.part.CFrame = camera.CFrame * CFrame.new(0, 0, -40)
					entry.skin.part.Transparency = 0.98
				end
			end
			return now - t0 < WARM_SECONDS
		end,
		done = function()
			giveAll(warm)
			for _, entry in skins do giveSkin(entry.template, entry.skin) end
		end,
	})
end

function StrikeSchools.init(lent: Host)
	host = lent
	StrikeCombos.install(pieces(), elements)
	local last = -math.huge
	player.CharacterAdded:Connect(function(body)
		if os.clock() - last < WARM_AGAIN then return end
		last = os.clock()
		task.delay(WARM_AFTER, function()
			if body.Parent then warmUp() end
		end)
	end)
end

-- The school row a body strikes with, or nil for a plain strike.
local quiet: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- until when a critical's blows stay plain white

local function schoolOf(body: Model?): any
	local id = body and body:GetAttribute(DATA.Attribute)
	if type(id) ~= "string" then
		local plain = COMBO.plainHeavy
		return if (workspace:GetAttribute(DATA.LookAttribute) or DATA.Look) == "heavy" and StrikeCombos.ready(plain) then plain else nil
	end
	local look = workspace:GetAttribute(DATA.LookAttribute) or (if DATA.Waiting[id] then "classic" else DATA.Look)
	local heavy, combo = COMBO[id .. "Heavy"], COMBO[id]
	if heavy and look == "heavy" and StrikeCombos.ready(heavy) then return heavy end
	if combo and look ~= "classic" and StrikeCombos.ready(combo) then return combo end
	local row = ROWS[id]
	return if row and row.New then nil else row
end

-- What a body's blows are drawn as right now: its school, or plain white until a critical breaks out.
function StrikeSchools.rowOf(body: Model?): any
	local row = schoolOf(body)
	local still = body and quiet[body]
	return if row and still and os.clock() < still and row.Name ~= "Plain" and StrikeCombos.ready(COMBO.plainHeavy) then COMBO.plainHeavy else row
end

-- Copies `at` along one path of names and multiplies what lies at its end by k; a list on the way means every one in it.
local function grown(at: any, path: { string }, i: number, k: number): any
	if type(at) == "number" then return at * k end
	if type(at) ~= "table" then return at end
	local name = path[i]
	local copy = table.clone(at)
	if name and at[name] ~= nil then
		copy[name] = grown(at[name], path, i + 1, k)
	elseif not name or #at > 0 then
		for key, value in at do copy[key] = grown(value, path, i, k) end
	end
	return copy
end

-- The row at the size and in the form of the weapon in the hand, made once for each pair. Fits = "Group.Name", or { "Group.Name", power };
-- Forms = { thin = { ["Group.Name"] = times } }.
local fits: { [any]: { [string]: any } } = {}
local function fitted(row: any, body: Model?): any
	local held = body and body:GetAttribute("Weapon")
	local size = if type(held) == "string" then DATA.WeaponSize[held] or 1 else 1
	local form = if type(held) == "string" then DATA.WeaponForm[held] else nil
	local forms = if form and row.Forms then row.Forms[form] else nil
	if (size == 1 or not row.Fits) and not forms then return row end
	local key = `{size}{form}`
	local made = fits[row]
	if not made then
		made = {}
		fits[row] = made
	end
	local own = made[key]
	if not own then
		own = table.clone(row)
		for _, fit in row.Fits or {} do
			local path, power = if type(fit) == "table" then fit[1] else fit, if type(fit) == "table" then fit[2] else 1
			own = grown(own, string.split(path, "."), 1, size ^ power)
		end
		for path, times in forms or {} do own = grown(own, string.split(path, "."), 1, times) end
		own.Fit, own.Form = size, form
		made[key] = own
	end
	return own
end

-- A swing starts. Plain strikes get a record too: the flash gate counts one flash per swing.
function StrikeSchools.begin(body: Model?, strength: number, tip: Vector3): Swing?
	if not body then return nil end
	local base = StrikeSchools.rowOf(body)
	local row = base and fitted(base, body)
	local swing: Swing = {
		row = row, base = base, body = body, strength = strength, points = {}, last = nil, velocity = Vector3.zero, travelled = 0,
		near = row ~= nil and near(tip), done = false, ended = os.clock(), spent = false, claimed = false, water = nil, struck = nil, struckAt = 0,
	}
	flashedAt[body] = nil
	swings[body] = swing
	if swing.near then
		table.insert(swing.points, tip)
		local element = elements[row.Element]
		if element.start then element.start(swing) end
	end
	return swing
end

-- The blade moved: called once a frame while it cuts.
function StrikeSchools.feed(s: Swing, tip: Vector3, base: Vector3, dt: number)
	if not s.near then return end
	local at = base:Lerp(tip, s.row.Along or 1)
	local last = s.last
	if last then
		s.velocity = (at - last) / math.max(dt, 1e-3)
		s.travelled += (at - last).Magnitude
	end
	s.last = at
	table.insert(s.points, at)
	local element = elements[s.row.Element]
	if element.feed then element.feed(s, at, base) end
end

function StrikeSchools.finish(s: Swing)
	if s.done then return end
	s.done = true
	s.ended = os.clock()
	if not s.near then return end
	local element = elements[s.row.Element]
	if element.stop then element.stop(s) end
end

-- A swing is being wound up. startup: for a critical hit, seconds until the blow starts to move; nil for any other.
function StrikeSchools.tell(attacker: Model, startup: number?)
	quiet[attacker] = if startup then os.clock() + startup + COMBO.critical.Quiet else nil
	if not startup then return end
	local root = rootOf(attacker)
	if root and near(root.Position) then StrikeCritical.tell(attacker, schoolOf(attacker), startup) end
end

-- A strike landed. critical: which blow of a critical it was and the seconds the blow stands still. First: true when StrikeFX must leave the plain blood drops out (magic never draws them; blood does only while
-- its meshes are missing). Second: true when the school has its own mark for the hit, so no star is drawn.
function StrikeSchools.hit(attacker: Model?, target: Model, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, critical: { blow: string, stop: number }?): (boolean, boolean)
	local last = critical ~= nil and critical.blow == "last"
	local row = if last then schoolOf(attacker) else StrikeSchools.rowOf(attacker)
	if not row or not near(position) then return false, false end
	local s = attacker and swings[attacker]
	if s and (s.base ~= row or (s.done and os.clock() - s.ended > DATA.Remember)) then s = nil end
	local element = elements[row.Element]
	if element.hit then
		local own = fitted(row, attacker)
		local info = { target = target, attacker = attacker, position = position, blow = blow, strength = strength, finisher = finisher, bright = bright, critical = last }
		if critical and last then
			info.strength = 1
			local held = attacker and attacker:GetAttribute("Weapon")
			local form, size = if type(held) == "string" then DATA.WeaponForm[held] else nil, if type(held) == "string" then DATA.WeaponSize[held] or 1 else 1
			StrikeCritical.breathe(own, info, form, size, critical.stop, function()
				if attacker then quiet[attacker] = nil end
				element.hit(s, own, info)
			end)
		else
			if critical then info.strength = COMBO.critical.First end
			element.hit(s, own, info)
		end
	end
	return not row.KeepsBlood and (not row.Shapes or shapeOf(row.Shapes[1]) ~= nil), row.OwnHit == true
end

function StrikeSchools.stats(): { elements: { [string]: number }, lights: number, splashes: number }
	return { elements = table.clone(alive), lights = lightsAlive, splashes = #splashes }
end

-- After StrikeFX has ended every running effect (their done() gives everything back).
function StrikeSchools.stop()
	StrikeCombos.stop()
	beamPool:destroy()
	for _, pool in skinPools do pool:destroy() end
	table.clear(skinPools)
	table.clear(shapes)
	if holder then holder:Destroy() end
	holder = nil
	table.clear(nodes)
	table.clear(swings)
	table.clear(flashTimes)
	table.clear(alive)
	lightsAlive = 0
	nextNode = 0
end

return StrikeSchools
