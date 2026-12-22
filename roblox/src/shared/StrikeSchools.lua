--!strict
-- Purpose: what a school of magic adds to a sword strike (client): fire, storm, sea, holy light or blood on top of the white cut that StrikeFX draws.
-- Dependencies: StrikeData (Schools: every number and colour), ObjectPool; StrikeFX calls it and lends it its loop, folder and rays.
-- Public: init(host), rowOf(body), begin(body, strength, tip), feed(swing, tip, base), finish(swing), hit(attacker, target, position, blow, strength, finisher, bright),
--   allowFlash(body?), reduced(), stats(), stop().

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CFG = require(ReplicatedStorage:WaitForChild("StrikeData"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local DATA = CFG.Schools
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
	row: any,
	body: Model,
	strength: number,
	points: { Vector3 }, -- the blade's path, at row.Along
	last: Vector3?,
	velocity: Vector3,
	travelled: number,
	near: boolean, -- close enough for more than the cut
	done: boolean,
	ended: number,
	spent: boolean, -- the element that plays once per strike has played
	claimed: boolean, -- holds one of the row's Cap places until the swing ends
	water: any,
	struckAt: number,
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
local WARM = { "StrikeCut", "FireStrikeFlame", "StrikeGlow", "StormStrikeBolt", "SeaStrikeWater", "SeaStrikeFoam", "SeaStrikeDrop", "HolyStrikeShaft", "BloodStrikeSplash" }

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
end, 160)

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

-- A frame at a point whose X runs along the path (Beam curves leave and arrive along X).
local function along(at: Vector3, tangent: Vector3): CFrame
	if tangent.Magnitude < 1e-4 then return CFrame.new(at) end
	local x = tangent.Unit
	local side = if math.abs(x.Y) < 0.95 then x:Cross(UP).Unit else x:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(at, x, side:Cross(x), side)
end

-- Lays links end to end through points. width(s) and alpha(s): s runs 0..1 from the first point to the last.
local function lay(links: { Link }, points: { Vector3 }, curved: boolean, width: (s: number) -> number, alpha: (s: number) -> number)
	local n = #points
	for k, link in links do
		if k >= n then
			link.beam.Enabled = false
			continue
		end
		local a, b = points[k], points[k + 1]
		local s0, s1 = (k - 1) / (n - 1), k / (n - 1)
		if curved then
			local ta = (b - (points[k - 1] or a))
			local tb = ((points[k + 2] or b) - a)
			link.a0.WorldCFrame, link.a1.WorldCFrame = along(a, ta), along(b, tb)
			local curve = (b - a).Magnitude / 3
			link.beam.CurveSize0, link.beam.CurveSize1 = curve, curve
		else
			link.a0.WorldPosition, link.a1.WorldPosition = a, b
		end
		link.beam.Width0, link.beam.Width1 = width(s0), width(s1)
		link.beam.Transparency = NumberSequence.new(math.clamp(alpha(s0), 0, 1), math.clamp(alpha(s1), 0, 1))
		link.beam.Enabled = true
	end
end

local FLIPBOOK = { [2] = Enum.ParticleFlipbookLayout.Grid2x2, [4] = Enum.ParticleFlipbookLayout.Grid4x4 }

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
	e.LightInfluence = 0
	e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	e.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	e.Drag = spec.Drag or 0
	e.ZOffset = spec.ZOffset or 0
	e.EmissionDirection = Enum.NormalId.Top
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, spec.Alpha[1]),
		NumberSequenceKeypoint.new(0.6, lerp(spec.Alpha[1], spec.Alpha[2], 0.5)),
		NumberSequenceKeypoint.new(1, 1),
	})
	local keys: { ColorSequenceKeypoint } = {}
	local colours: { Color3 } = spec.Colors
	for i, colour in colours do table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(1, #colours - 1), colour)) end
	if #keys == 1 then table.insert(keys, ColorSequenceKeypoint.new(1, colours[1])) end
	e.Color = ColorSequence.new(keys)
	if spec.Velocity then e.Orientation = Enum.ParticleOrientation.VelocityParallel end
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
			light.Brightness = L.Brightness * math.max(0, k)
			return k > 0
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
type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Element = {
	start: ((s: Swing) -> ())?,
	feed: ((s: Swing, at: Vector3) -> ())?,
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
	feed = function(s: Swing, at: Vector3)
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

-- Storm: one bolt along the cut that jumps to a new shape a few times while it thins out.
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

local function pieces(row: any, count: number, low: boolean): ({ Link }, { Link })
	local texture = image("StormStrikeBolt")
	local glow: { Link }, core: { Link } = {}, {}
	for _ = 1, count do
		table.insert(core, takeLink(texture, row.Cut.Rim, 1, 0.3, 1))
		if not low then table.insert(glow, takeLink(texture, row.Glow, 1, 0.2, 1)) end
	end
	return glow, core
end

local function bolt(s: Swing, target: Vector3?, bright: boolean)
	local row = s.row
	if s.spent or not s.near or #s.points < 3 or not claim(row) then return end
	s.spent = true
	local q = host.level()
	local from = math.max(1, math.floor(#s.points * row.From))
	local spine: { Vector3 } = {}
	for k = 0, row.Base do
		-- the blade's end first: that end is thick, the tail thin
		spine[k + 1] = s.points[math.floor(lerp(#s.points, from, k / row.Base) + 0.5)]
	end
	local mainCount = row.Base * 2 ^ row.Splits[q]
	local glow, core = pieces(row, mainCount, q == 0)
	local branches: { { glow: { Link }, core: { Link } } } = {}
	for _ = 1, row.Branches[q] do
		local g, c = pieces(row, 2, true)
		table.insert(branches, { glow = g, core = c })
	end
	local middle = spine[math.ceil(#spine / 2)]
	shine(row, function(): Vector3? return middle end, bright)
	local t0 = os.clock()
	local shape = 0
	local main: { Vector3 } = spine
	local forks: { { Vector3 } } = {}
	host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= row.Life then return false end
			local want = shape
			for i, at in row.Shapes do if t >= at then want = math.max(want, i) end end
			if want ~= shape then
				shape = want
				main = broken(spine, row.Rough, row.Splits[q])
				for i in branches do
					local start = main[math.random(1, #main)]
					local goal = if target and i % 2 == 1 then target else start - UP * row.BranchReach + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 2
					local reach = goal - start
					if reach.Magnitude > row.BranchReach then goal = start + reach.Unit * row.BranchReach end
					forks[i] = broken({ start, goal }, row.Rough, 1)
				end
			end
			local left = 1 - t / row.Life
			local function wide(share: number, w: { number }): (number) -> number
				return function(p: number): number return lerp(w[1], w[2], p) * share end
			end
			lay(glow, main, false, wide(1, row.Width), function(): number return 1 - 0.7 * left end)
			lay(core, main, false, wide(row.CoreShare, row.Width), function(): number return 1 - left ^ 0.6 end)
			for i, fork in branches do
				if forks[i] then lay(fork.core, forks[i], false, wide(row.CoreShare * 1.6, row.BranchWidth), function(): number return 1 - left ^ 0.8 end) end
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
		if s.struck and not s.spent and os.clock() - s.struckAt >= s.row.Follow then bolt(s, s.struck.position, s.struck.bright) end
	end,
	stop = function(s: Swing)
		if s.spent then return end
		local struck = s.struck
		bolt(s, if struck then struck.position else nil, if struck then struck.bright else StrikeSchools.allowFlash(s.body))
	end,
	hit = function(s: Swing?, row: any, info: HitInfo)
		-- the server's hit comes while the blade is still on its way on this screen: the bolt waits until it has passed through
		if s and s.done then bolt(s, info.position, info.bright) elseif s then s.struck, s.struckAt = info, os.clock() end
		burst(row, { "Star" }, info.position, info.blow, Vector3.zero, 1, lerp(1, 1.4, info.strength))
		local ground = host.ray(info.position, -UP * 7, { info.target, host.folder() })
		if ground then burst(row, { "Ground" }, ground.Position + UP * 0.1, UP, Vector3.zero, 1, 1) end
	end,
}

-- Sea: strips of water thrown off the blade, on springs, that overshoot, fall and pour out on the ground.
type Drop = { p: Vector3, v: Vector3, born: number, landed: boolean }

-- The water that runs on along the ground: a flat card, twice as long as wide, foam only at its front.
local function groundCard(row: any, at: Vector3, heading: Vector3, foam: Color3)
	local card = row.Card
	local flat = heading * Vector3.new(1, 0, 1)
	if host.level() < card.From or flat.Magnitude < 1e-3 or not claim(card) then return end
	flat = flat.Unit
	local film = takeLink(image("StrikeGlow"), card.Film, 0, 0, 1)
	local lace = takeLink(image("SeaStrikeFoam"), foam, 0, 0.05, 1)
	local side = flat:Cross(UP)
	local t0 = os.clock()
	host.run({
		step = function(now: number): boolean
			local u = (now - t0) / card.Seconds
			if u >= 1 then return false end
			local eased = 1 - (1 - u) * (1 - u)
			local length = lerp(card.Length[1], card.Length[2], eased)
			local back = at + flat * (card.Slide * eased) + UP * card.Lift
			for _, link in { film, lace } do
				-- not facing the camera, a beam is as wide as its attachments' Y axis is long: across the ground
				link.a0.WorldCFrame = CFrame.fromMatrix(back, flat, side)
				link.a1.WorldCFrame = CFrame.fromMatrix(back + flat * length, flat, side)
				link.beam.FaceCamera = false
				link.beam.Width0, link.beam.Width1 = length / 2, length / 2
				link.beam.Transparency = NumberSequence.new(lerp(if link == film then card.FilmAlpha else card.FoamAlpha, 1, u * u))
				link.beam.Enabled = true
			end
			return true
		end,
		done = function()
			giveLink(film)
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
		local strands: { any } = {}
		for i = 1, row.Count[q] do
			local spec = row.Strands[i]
			local strand = { spec = spec, drops = {} :: { Drop }, water = {} :: { Link }, foam = {} :: { Link }, poured = false }
			for _ = 1, row.Points[q] - 1 do
				local link = takeLink(texture, body, 0, 0.1, 6)
				link.beam.TextureSpeed = spec.Scroll
				link.beam:SetTextureOffset(spec.From)
				table.insert(strand.water, link)
				if q >= row.FoamFrom then
					local lip = takeLink(texture, foam, 0.2, 0.25, 6)
					lip.beam.TextureSpeed = spec.Scroll * 1.4
					lip.beam:SetTextureOffset((spec.From + 0.5) % 1)
					table.insert(strand.foam, lip)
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
							d.v = (d.v + pull * h) * math.exp(-strand.spec.Drag * h * 0.5)
							d.p += d.v * h
							if d.p.Y <= floorY then
								d.p = Vector3.new(d.p.X, floorY, d.p.Z)
								local heading = d.v
								d.landed = true
								if not strand.poured then
									strand.poured = true
									burst(row, { "Crown" }, d.p + UP * 0.05, UP, Vector3.zero, strand.spec.Share, 1)
									if strand == strands[1] then groundCard(row, d.p, heading, foam) end
								end
							end
						end
						positions[i] = d.p + UP * strand.spec.Side
					end
					if #positions >= 2 then
						local width = row.Width * strand.spec.Share * lerp(0.8, 1.25, s.strength)
						-- thin at the tail, full in the middle, and the tail lets go first
						local function shape(p: number): number return width * (0.05 + 0.95 * math.sin(math.pi * math.clamp(p * 0.92 + 0.07, 0, 1))) end
						local function gone(p: number): number return 0.12 + 0.88 * math.clamp(fade * 1.7 - p * 0.7, 0, 1) end
						lay(strand.water, positions, true, shape, gone)
						-- the foam runs along the water's outer edge, away from the one who struck: down the middle it reads as a painted line
						local lip: { Vector3 } = {}
						local camera = workspace.CurrentCamera
						local middle = s.body:GetPivot().Position
						for i, p in positions do
							local run = (positions[i + 1] or p) - (positions[i - 1] or p)
							local across = if camera then run:Cross(camera.CFrame.Position - p) else Vector3.zero
							if across.Magnitude > 1e-3 then
								across = across.Unit
								if across:Dot(p - middle) < 0 then across = -across end
								p += across * (shape((i - 1) / (#positions - 1)) * row.EdgeOut)
							end
							lip[i] = p
						end
						lay(strand.foam, lip, true, function(p: number): number return shape(p) * row.EdgeShare end, function(p: number): number return 1 - (1 - gone(p)) * row.EdgeAlpha end)
					end
				end
				return true
			end,
			done = function()
				for _, strand in strands do
					giveAll(strand.water)
					giveAll(strand.foam)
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
				table.insert(drops, { p = from, v = v, born = now, landed = false })
			end
		end
	end,
	hit = function(_: Swing?, row: any, info: HitInfo)
		burst(row, { "Crown" }, info.position, (info.blow + UP).Unit, Vector3.zero, 0.8, lerp(0.8, 1.1, info.strength))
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
		local lean = math.rad(row.Lean)
		local axis = UP * math.cos(lean) + side * math.sin(lean)
		local texture = image("HolyStrikeShaft")
		local shafts: { any } = {}
		for i = 1, row.Count[host.level()] do
			local spec = row.Shafts[i]
			local link = takeLink(texture, row.Cut.Body, 1, 0, 12)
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
					burst(row, { "Mote" }, info.position, UP, Vector3.zero, 1, 1)
				end
				local swell = smooth(row.Start, row.Start + row.Swell, t)
				for _, shaft in shafts do
					local H = shaft.spec.Height
					local edge = lerp(-row.Edge, H + 0.01, smooth(row.Release, row.Release + row.ReleaseTime, t))
					local keys: { NumberSequenceKeypoint } = {}
					for k = 0, 8 do
						local y = H * k / 8
						local light = smooth(0, 1.5, y + 0.4) * (1 - smooth(H - 4, H, y)) * smooth(edge, edge + row.Edge, y)
						keys[k + 1] = NumberSequenceKeypoint.new(k / 8, 1 - light * swell * shaft.spec.Strength)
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

-- Blood: each hit throws strands of liquid out behind the victim; they hang and flow, then are drawn over the victim's
-- head into the blade once the combo ends (a finisher), or fade when it is broken off.
local HEAVY_FLIP = true -- which way along the beam the drop image's heavy end lies (it must be the far end)
type Strand = { dir: Vector3, length: number, start: Vector3, seed: number, wide: number, bend: Vector3, heavy: boolean, body: { Link }, edge: { Link } }

-- the mark the combat client keeps at the tip of the attacker's blade, else their root
local function bladeOf(attacker: Model?): Instance?
	local tip = attacker and attacker:FindFirstChild("TrailTip", true)
	return if tip and tip:IsA("Attachment") then tip else rootOf(attacker)
end

local function combo(target: Model, attacker: Model?): { any }
	local list = {}
	for _, sp in splashes do
		if sp.target == target and sp.attacker == attacker and not sp.backAt then table.insert(list, sp) end
	end
	return list
end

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
			for _, sp in older do sp.backAt = now + row.Return.After end
		end
		local mine = 0
		for _, sp in splashes do if sp.target == info.target then mine += 1 end end
		if mine >= row.PerVictim[q] or not claim(row) then return end

		local own = player ~= nil and info.target == player.Character
		local size = if own then row.Own.Size else 1
		local clear = if own then row.Own.Alpha else 0
		local from = rootOf(info.attacker)
		local away = (if from then root.Position - from.Position else root.CFrame.LookVector) * Vector3.new(1, 0, 1)
		away = if away.Magnitude > 1e-3 then away.Unit else Vector3.zAxis
		-- the cut's own line: how the blade crossed the body
		local cut = info.blow - away * info.blow:Dot(away)
		cut = if cut.Magnitude > 0.2 then cut.Unit else UP
		local edgeColour = if isNight() then dim(row.Edge, row.NightEdge) else row.Edge
		local torn, solid = image("BloodStrikeSplash"), image("SeaStrikeDrop")
		local strands: { Strand } = {}
		local count = row.Strands[q]
		for i = 1, count do
			local u = if count > 1 then (i - 1) / (count - 1) - 0.5 else 0
			local strand: Strand = {
				dir = (away + UP * row.Lift + cut * (u * 2 * row.Fan)).Unit,
				length = lerp(row.Length[1], row.Length[2], math.random()) * size,
				start = info.position + away * row.Out + cut * (u * row.Root * size),
				seed = math.random() * 40,
				wide = lerp(row.Vary[1], row.Vary[2], (i * 0.618 + math.random() * 0.2) % 1), -- neighbours never get the same width
				bend = (cut * (math.random() - 0.5) + UP * (math.random() - 0.5) + away * 0.2).Unit * (row.Bend * size),
				heavy = false,
				body = {},
				edge = {},
			}
			-- every other strand is one solid tongue with a heavy end: torn strands alone read as lace
			local heavy = i % 2 == 1
			local texture = if heavy then solid else torn
			strand.wide *= if heavy then row.HeavyWide else 1
			strand.heavy = heavy
			for _ = 1, row.Links[q] do
				table.insert(strand.body, takeLink(texture, row.Body, 0, 0.1, 8))
				if q >= row.EdgeFrom then table.insert(strand.edge, takeLink(texture, edgeColour, 0.5, 0, 8)) end
			end
			-- the image runs once along the whole strand, each piece showing its own share
			for _, links in { strand.body, strand.edge } do
				for k, link in links do
					link.beam.TextureLength = 1 / #links
					link.beam:SetTextureOffset((k - 1) / #links)
				end
			end
			table.insert(strands, strand)
		end
		local loose = own -- drops come off once, not on the victim's own screen

		local splash = { target = info.target, attacker = info.attacker, last = now, knock = -math.huge, backAt = if info.finisher then now + row.Return.After else nil :: number? }
		table.insert(splashes, splash)
		local heart = info.position + away * (row.Out + 1.6) + UP * 1.2
		local n = row.Links[q] + 1
		local over: Vector3? = nil
		local blade: Instance? = nil
		host.run({
			step = function(t: number): boolean
				local age = t - now
				local back = if splash.backAt then t - splash.backAt else -1
				local fade = 0
				if not splash.backAt then
					fade = math.max(smooth(row.Life, row.Life + row.Fade, t - splash.last), smooth(row.Longest, row.Longest + row.Fade, age))
				end
				if back > 0 and not blade then blade = bladeOf(splash.attacker) end
				local tip: Vector3? = nil
				if back > 0 and blade and blade:IsDescendantOf(workspace) then
					tip = if blade:IsA("Attachment") then blade.WorldPosition else (blade :: BasePart).Position + UP * 2
				end
				if back > 0 and not tip then fade = smooth(0, row.Fade, back) end
				if fade >= 1 then return false end
				if tip and not over then
					local head = rootOf(splash.target)
					over = (if head then head.Position else info.position) + UP * row.Return.Over
				end
				local thrown = 1 - math.exp(-row.Throw * age)
				local flow = smooth(0.05, 0.5, age) * row.Sway
				local knocked = t - splash.knock
				local ripple = if knocked < 1.2 then math.exp(-4.5 * knocked) * math.sin(knocked * 13) * row.Ripple else 0
				local left = false
				if not loose and age >= row.SplitAt then
					loose = true
					for _, strand in strands do
						burst(row, { "Drop" }, strand.start + strand.dir * (strand.length * row.SplitFrom * thrown), strand.dir, Vector3.zero, 1 / count, 1)
					end
				end
				for i, strand in strands do
					local points: { Vector3 } = {}
					local drawn = 0
					for k = 1, n do
						local w = (k - 1) / (n - 1)
						local p = strand.start + strand.dir * (strand.length * w * thrown) + UP * (0.9 * w * w * thrown) + strand.bend * (math.sin(math.pi * w) * thrown)
						local r = t * row.SwayRate + strand.seed
						p += Vector3.new(math.sin(r + w * 2), math.sin(r * 0.85 + w * 3 + 1), math.sin(r * 1.1 - w * 2 + 4)) * (flow * (0.35 + 0.65 * w))
						local out = p - heart
						if out.Magnitude > 1e-3 then p += out.Unit * ripple end
						if tip and over then
							-- the strand's end nearest the way over goes first and pulls the rest after it
							local u = math.clamp((back - row.Return.Stagger * ((i - 1) / math.max(1, count) * 0.5 + (1 - w) * 0.5)) / row.Return.Time, 0, 1) ^ 1.7
							drawn = if k == 1 then u else math.min(drawn, u)
							p = p:Lerp(over, u):Lerp(over:Lerp(tip, u), u)
						end
						points[k] = p
					end
					if drawn < 1 then left = true end
					local full = smooth(0, 0.05, age) * (1 - 0.55 * drawn) * size
					local alpha = 1 - (1 - fade) * (1 - clear) * (1 - smooth(0.85, 1, drawn))
					local function wide(p: number): number return (if strand.heavy then row.Width[1] else lerp(row.Width[1], row.Width[2], p ^ 0.8)) * full * strand.wide * (1 + 0.18 * math.sin(p * 9 + t * 3 + strand.seed)) end
					-- every second strand is laid from its far end, so its image runs the other way
					local flip = strand.heavy == HEAVY_FLIP
					if flip then
						for k = 1, n // 2 do points[k], points[n + 1 - k] = points[n + 1 - k], points[k] end
					end
					lay(strand.body, points, true, function(p: number): number return wide(if flip then 1 - p else p) end, function(): number return alpha end)
					lay(strand.edge, points, true, function(p: number): number return wide(if flip then 1 - p else p) * row.EdgeShare end, function(): number return 1 - (1 - alpha) * row.EdgeGlow end)
				end
				return left
			end,
			done = function()
				for _, strand in strands do
					giveAll(strand.body)
					giveAll(strand.edge)
				end
				local at = table.find(splashes, splash)
				if at then table.remove(splashes, at) end
				release(row)
			end,
		})
	end,
}

---------------------------------------------------------------------------
-- What StrikeFX calls
---------------------------------------------------------------------------
function StrikeSchools.init(lent: Host)
	host = lent
	-- An image is only fetched when something first draws it, and until then a beam is a flat slab (seen in Studio Dec 22; PreloadAsync
	-- alone did not help). So every image is drawn once, hair-thin and nearly clear, just ahead of the camera.
	local camera = workspace.CurrentCamera
	local warm: { Link } = {}
	for _, name in WARM do
		local texture = image(name)
		if texture then table.insert(warm, takeLink(texture, Color3.new(1, 1, 1), 0, 0, 1)) end
	end
	local t0 = os.clock()
	host.run({
		step = function(now: number): boolean
			camera = workspace.CurrentCamera
			if camera then
				for i, link in warm do
					local at = camera.CFrame * CFrame.new(i * 0.1 - 0.5, 0, -6)
					link.a0.WorldPosition, link.a1.WorldPosition = at.Position, at.Position + UP * 0.1
					link.beam.Width0, link.beam.Width1 = 0.05, 0.05
					link.beam.Transparency = NumberSequence.new(0.98)
					link.beam.Enabled = true
				end
			end
			return now - t0 < 8
		end,
		done = function() giveAll(warm) end,
	})
end

-- The school row a body strikes with, or nil for a plain strike.
function StrikeSchools.rowOf(body: Model?): any
	local id = body and body:GetAttribute(DATA.Attribute)
	return if type(id) == "string" then ROWS[id] else nil
end

-- A swing starts. Plain strikes get a record too: the flash gate counts one flash per swing.
function StrikeSchools.begin(body: Model?, strength: number, tip: Vector3): Swing?
	if not body then return nil end
	local row = StrikeSchools.rowOf(body)
	local swing: Swing = {
		row = row, body = body, strength = strength, points = {}, last = nil, velocity = Vector3.zero, travelled = 0,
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
	if element.feed then element.feed(s, at) end
end

function StrikeSchools.finish(s: Swing)
	if s.done then return end
	s.done = true
	s.ended = os.clock()
	if not s.near then return end
	local element = elements[s.row.Element]
	if element.stop then element.stop(s) end
end

-- A strike landed. True when the school draws its own blood, so StrikeFX leaves the plain drops out.
function StrikeSchools.hit(attacker: Model?, target: Model, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean): boolean
	local row = StrikeSchools.rowOf(attacker)
	if not row or not near(position) then return false end
	local s = attacker and swings[attacker]
	if s and (s.row ~= row or (s.done and os.clock() - s.ended > DATA.Remember)) then s = nil end
	local element = elements[row.Element]
	if element.hit then
		element.hit(s, row, { target = target, attacker = attacker, position = position, blow = blow, strength = strength, finisher = finisher, bright = bright })
	end
	return row.Element == "Blood"
end

function StrikeSchools.stats(): { elements: { [string]: number }, lights: number, splashes: number }
	return { elements = table.clone(alive), lights = lightsAlive, splashes = #splashes }
end

-- After StrikeFX has ended every running effect (their done() gives everything back).
function StrikeSchools.stop()
	beamPool:destroy()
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
