--!strict
-- Purpose: the storm strike as a heavy one (client): a charged blade, a cut that tears a cloud open, hits that burst, and a power move that calls the sky down and leaves the ground split and smoking.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, lights and loop (through StrikeCombos.install); numbers in StrikeComboData.stormHeavy; ObjectPool; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, touch), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MAX_DT = 1 / 30
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Ends = () -> (Vector3?, Vector3?)

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, between, unit, around, aside = StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.aside
local onGround, limbOf, shed, sprinkle = StrikeHeavy.onGround, StrikeHeavy.limbOf, StrikeHeavy.shed, StrikeHeavy.sprinkle
local after, gash, aged, cutOf = StrikeHeavy.after, StrikeHeavy.gash, StrikeHeavy.aged, StrikeHeavy.cutOf
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeStorm = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, bulk, isBig

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
type Look = { Wide: number, Life: number, Bow: number?, Bright: number?, Tint: Color3?, Hold: number?, Grow: number?, Z: number?, Tip: number? } -- Tip = width at its far end, share of the near one
local arcs = 0

-- One painted arc from one place to another. It is there at once, stands for a moment and thins out: nothing blinks.
local function zap(row: any, ends: Ends, look: Look): boolean
	local a, b = ends()
	if not a or not b or arcs >= row.Arcs[kit.host.level()] then return false end
	arcs += 1
	local link = kit.takeLink(kit.image(row.ArcPictures[math.random(#row.ArcPictures)]), look.Tint or row.Tint, if kit.isNight() then row.GlowNight else row.GlowDay, look.Z or 0.4, if look.Bow then 6 else 1)
	link.beam.Brightness = look.Bright or row.Bright
	local bend = aside(unit(b - a, UP)) * (look.Bow or 0)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / look.Life
			local p, q = ends()
			if u >= 1 or not p or not q then return false end
			if look.Grow and u < look.Grow then q = p:Lerp(q, math.max(0.08, u / look.Grow)) end
			local way = q - p
			local far = way.Magnitude
			if far < 0.05 then return true end
			local hold = look.Hold or 0.25
			local left = if u < hold then 1 else 1 - (u - hold) / (1 - hold)
			local x0, x1 = (way + bend).Unit, (way - bend).Unit
			link.a0.WorldCFrame = CFrame.fromMatrix(p, x0, aside(x0))
			link.a1.WorldCFrame = CFrame.fromMatrix(q, x1, aside(x1))
			link.beam.FaceCamera = true
			link.beam.CurveSize0, link.beam.CurveSize1 = if look.Bow then far / 3 else 0, if look.Bow then far / 3 else 0
			local wide = look.Wide * (0.45 + 0.55 * left)
			link.beam.Width0, link.beam.Width1 = wide, wide * (look.Tip or 1)
			link.beam.Transparency = NumberSequence.new(1 - left ^ 0.7)
			link.beam.Enabled = true
			return true
		end,
		done = function()
			arcs -= 1
			kit.giveAll({ link })
		end,
	})
	return true
end

-- Lightning that crawls over a body: from one limb to another, over the outside.
local function crawl(row: any, body: Model, look: Look)
	local from, to = limbOf(row, body), limbOf(row, body)
	if not from or not to then return end
	local p, q = (aside(UP) + UP * (math.random() - 0.5)) * 0.62, (aside(UP) - UP * math.random() * 0.8) * 0.62
	zap(row, function(): (Vector3?, Vector3?)
		if not from:IsDescendantOf(workspace) or not to:IsDescendantOf(workspace) then return nil, nil end
		return from.Position + p, to.Position + q
	end, look)
end

---------------------------------------------------------------------------
-- The charge on the blade: it lives from the first cut until a while after the last
---------------------------------------------------------------------------
type Blade = { a0: Attachment, a1: Attachment, untilT: number, next: number, heat: number, drip: number }
local blades: { [Model]: Blade } = setmetatable({}, { __mode = "k" }) :: any

local function chargeBlade(row: any, body: Model, heat: number)
	local now = os.clock()
	local b = blades[body]
	if b then
		b.untilT = math.max(b.untilT, now + row.Blade.Stays)
		b.heat = math.min(1, math.max(b.heat, heat))
		return
	end
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return end
	local blade: Blade = { a0 = base, a1 = tip, untilT = now + row.Blade.Stays, next = now, heat = heat, drip = now }
	blades[body] = blade
	kit.host.run({
		step = function(t: number, dt: number): boolean
			if t >= blade.untilT or not blade.a1:IsDescendantOf(workspace) then return false end
			blade.heat = math.max(0.25, blade.heat - dt * 0.35)
			if t >= blade.next then
				local every = row.Blade.Every[kit.host.level()]
				if every <= 0 then return true end
				blade.next = t + every * lerp(1.5, 0.7, blade.heat)
				-- a piece of the blade, a hand's breadth off the steel
				local s0 = math.random() * 0.4
				local s1 = math.min(1.04, s0 + lerp(0.5, 0.85, math.random()))
				if math.random() < 0.5 then s0, s1 = s1, s0 end
				local off = (Vector3.new(math.random(), math.random(), math.random()) - Vector3.new(0.5, 0.5, 0.5)) * 0.35
				zap(row, function(): (Vector3?, Vector3?)
					if not blade.a1:IsDescendantOf(workspace) then return nil, nil end
					local p, q = blade.a0.WorldPosition, blade.a1.WorldPosition
					p -= (q - p) * 0.35 -- the trail covers only the outer part of the blade
					return p:Lerp(q, s0) + off, p:Lerp(q, s1) - off
				end, { Wide = row.Blade.Wide * lerp(0.7, 1.2, blade.heat), Life = 0.13, Hold = 0.4, Bright = row.Blade.Bright })
			end
			if t >= blade.drip then
				blade.drip = t + row.Blade.Drip
				kit.burst(row, { "Drip" }, blade.a0.WorldPosition:Lerp(blade.a1.WorldPosition, math.random()), UP, Vector3.zero, 1, 1)
			end
			return true
		end,
		done = function()
			if blades[body] == blade then blades[body] = nil end
		end,
	})
end

---------------------------------------------------------------------------
-- The one who is hit: marks add up over a combo, on the body and in the ground
---------------------------------------------------------------------------
type Stone = { part: Part, home: Vector3, up: number, turn: CFrame, spin: Vector3, high: number, v: Vector3, at: Vector3, slab: CFrame?, born: number }
type Mark = { hits: number, last: number, foot: Vector3, normal: Vector3, size: number, held: number, stones: { Stone }, falling: number?, looping: boolean, target: Model, hung: { Hung }, side: number, still: boolean }
type Hung = { called: number?, woke: number?, fades: boolean?, off: Vector3, last: Vector3, side: Vector3, pull: number? }
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local pool: any = nil
local stonesOut = 0

local function newStone(): Instance
	local part = Instance.new("Part")
	part.Name = "StormStone"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function takeStone(row: any, size: Vector3, colour: Color3): Part?
	if not pool then pool = kit.pool(newStone, 48) end
	if stonesOut >= row.StoneMost[kit.host.level()] then return nil end
	stonesOut += 1
	local part = pool:take() :: Part
	part.Shape = if math.random() < 0.6 then Enum.PartType.CornerWedge else Enum.PartType.Wedge
	part.Size = size
	part.Color = colour
	part.Material = row.Material
	part.Transparency = 0
	part.Parent = kit.host.folder()
	return part
end

local function liftStones(row: any, m: Mark, count: number)
	for _ = 1, count do
		local a, d = math.random() * 2 * math.pi, lerp(row.Around[1], row.Around[2], math.random() ^ 0.6)
		local size = lerp(row.Stone[1], row.Stone[2], math.random() ^ 1.7)
		local part = takeStone(row, Vector3.new(size, size * lerp(0.35, 0.6, math.random()), size * lerp(0.6, 1.3, math.random())), row.StoneColor:Lerp(row.StoneDark, math.random()))
		if not part then return end
		local home = help.onSlope(m.foot, m.normal, m.foot.X + math.cos(a) * d, m.foot.Z + math.sin(a) * d) + UP * (size * 0.2)
		part.CFrame = CFrame.new(home)
		table.insert(m.stones, { part = part, home = home, up = (0.3 + 0.7 * math.random()) * (1.2 - 0.16 * d), turn = CFrame.Angles(math.random() * 6, math.random() * 6, 0), spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 6, high = 0, v = Vector3.zero, at = home, born = os.clock() })
	end
end

-- Stones hang while the air is charged, are thrown when the bolt lands, lie and sink away. Slabs stand up out of the ground.
local function moveStones(row: any, m: Mark)
	if m.looping then return end
	m.looping = true
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			local fallen = m.falling
			if not fallen and now - m.last > row.Hang then
				m.falling = now
				fallen = now
			end
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			local lift = row.Lift * m.held
			for i, s in m.stones do
				if s.slab then
					local u = math.min(1, (now - s.born) / 0.09)
					parts[i], frames[i] = s.part, s.slab * CFrame.new(0, -s.part.Size.Y * (1 - u * (2 - u)) * 0.9, 0)
				else
					if not fallen then
						local goal = s.home.Y + lift * s.up + 0.1 * math.sin(s.high * 4 + s.home.X * 5)
						if not m.still then s.at += UP * ((goal - s.at.Y) * math.min(1, dt * 9)) end
						if not m.still then s.high += dt * 0.7 end
					else
						s.v -= UP * (row.Fall * dt)
						s.at += s.v * dt
						s.high += dt * math.min(3, s.v.Magnitude * 0.4)
						if s.at.Y <= s.home.Y then
							s.at = Vector3.new(s.at.X, s.home.Y, s.at.Z)
							s.v = if s.v.Y < -6 then s.v * Vector3.new(0.5, -0.3, 0.5) else Vector3.zero
						end
					end
					parts[i], frames[i] = s.part, CFrame.new(s.at) * s.turn * CFrame.Angles(s.spin.X * s.high, s.spin.Y * s.high, s.spin.Z * s.high)
				end
			end
			local after = if fallen then now - fallen - row.Rest else 0
			if after > 0 then
				for i, s in m.stones do frames[i] -= UP * (s.part.Size.Y * 1.6 * math.min(1, after / 0.6)) end -- back into the ground they came from
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return after < 0.6
		end,
		done = function()
			for _, s in m.stones do
				pool:give(s.part)
				stonesOut -= 1
			end
			table.clear(m.stones)
			m.looping = false
			if marks[m.target] == m then marks[m.target] = nil end
		end,
	})
end

-- The storm's sign, burnt into the ground: it glows white, then violet, and stays as a dark print.
local function sign(row: any, foot: Vector3, normal: Vector3, ahead: Vector3) -- ahead = where the top of the sign points
	local C = row.Sign
	if kit.host.level() >= C.CharFrom then
		onGround("StormChar", C.Char, 0, 1, 0, foot, normal, function(t: number): number?
			return if t < C.Stays then C.Size else nil
		end, function(t: number): number
			return lerp(1, lerp(C.CharAlpha, 1, math.max(0, t / C.Stays - 0.55) / 0.45), math.min(1, t / 0.12))
		end, ahead, C.Deep)
	end
	-- it is burnt in along its stroke, and cools behind the point that burns: white, violet, dark
	onGround("StormScorch", WHITE, if kit.isNight() then 1 else C.Emission, C.Bright, 0.05, foot + normal * 0.03, normal, function(t: number): number?
		return if t < C.Glow then C.Size else nil
	end, function(): number return 0 end, ahead, C.Deep, function(beam: Beam, t: number)
		local clear: { NumberSequenceKeypoint }, hue: { ColorSequenceKeypoint } = {}, {}
		for i = 0, 8 do
			local u = i / 8
			local age = t - u * C.Runs
			local cold = math.clamp(age / (C.Glow - C.Runs), 0, 1)
			clear[i + 1] = NumberSequenceKeypoint.new(u, if age <= 0 then 1 else cold ^ 2)
			hue[i + 1] = ColorSequenceKeypoint.new(u, if cold < 0.25 then WHITE:Lerp(row.Tint, cold * 4) else row.Tint:Lerp(C.Cold, (cold - 0.25) / 0.75))
		end
		beam.Transparency = NumberSequence.new(clear)
		beam.Color = ColorSequence.new(hue)
	end)
end

-- What makes it the storm: it marks them, then it answers. Every light hit leaves one splinter of lightning hanging by them, a wedge
-- of the storm's sign, almost still; the power move sends its bolt down through all of them. A combo broken off lets them go out one by one.
local function place(row: any, mine: Hung): Vector3
	return mine.last + mine.off * row.Mark.Off
end

local function hang(row: any, m: Mark, root: BasePart, info: HitInfo, cut: Vector3?)
	local K = row.Mark
	local n = #m.hung + 1
	if n > #K.Ways then return end
	local ahead = unit(info.blow * FLAT, Vector3.xAxis)
	local right = ahead:Cross(UP)
	-- the first hangs on the side the blade went out, the second opposite, the third above
	if n == 1 then m.side = if cut and cut:Dot(right) < 0 then -1 else 1 end
	local spot = K.Ways[n]
	local off = right * (spot[1] * m.side) + UP * spot[2] + ahead * spot[3]
	local freed = 0
	local mine: Hung = { called = nil, off = off, last = root.Position, side = right * (spot[1] * m.side) }
	m.hung[n] = mine
	local wound = info.position - root.Position
	local reads = StrikeHeavy.reads(row.Reads, info.attacker)
	local tie = 0
	local lean = unit(-right * (spot[1] * m.side) * 0.55 - UP, UP) -- its tail points down at them
	local night = kit.isNight()
	local picture = kit.image("StormMark")
	local links = { kit.takeLink(picture, row.Tint, if night then row.GlowNight else row.GlowDay, 0.1, 1) }
	if kit.host.level() >= 1 then links[2] = kit.takeLink(picture, row.ShadeTint, 0, 0, 1) end
	local t0 = os.clock()
	local spark = t0 + K.Sparks
	kit.host.run({
		step = function(now: number, dt: number): boolean
			if root:IsDescendantOf(workspace) then mine.last = root.Position end
			local t = now - t0
			if not mine.called and now - m.last > row.Hang + K.OneByOne * (n - 1) then mine.called, mine.fades = now, true end
			local settled = math.clamp((t - 0.05) / K.Settles, 0, 1)
			if now - m.last < K.Calm then
				freed = 0
			elseif not mine.called and not m.still then
				-- between two strings it drifts to where no weapon is: that one is the thing to watch
				freed = -StrikeHeavy.armed(info.attacker, mine.last, right, -freed)
				mine.off = mine.off:Lerp(right * (K.Free[n][1] * freed) + UP * K.Free[n][2] + ahead * K.Free[n][3], math.min(1, dt * K.Drifts))
			end
			local alpha, bright, size = K.Alpha * settled, lerp(K.Flare, K.Bright, settled), lerp(1.35, 1, settled)
			local woke = mine.woke
			if woke and now >= woke then
				local u = math.min(1, (now - woke) / 0.05)
				alpha, bright, size = K.Alpha * (1 - u), lerp(K.Bright, K.Flare, u), 1 + 0.25 * u
			end
			local called = mine.called
			if called and now >= called then
				local u = (now - called) / (if mine.fades then K.Fades else K.Bursts)
				if u >= 1 then return false end
				alpha = lerp(alpha, 1, u)
				if not mine.fades then size += 0.5 * u end
			end
			local at = place(row, mine) + UP * (0.05 * math.sin(now * 2.2 + n * 2))
			local long = size
			local way = lean
			local fly = math.min(1, t / K.Flies)
			if fly < 1 then
				-- torn out of the wound, it flies to its place and is drawn long on the way
				local from = mine.last + wound
				way = unit(from - at, lean)
				at = from:Lerp(at, 1 - (1 - fly) ^ 2.4)
				long = size * lerp(1.7, 1, fly)
			elseif m.still then
				-- it feels the sky: it trembles and is pulled towards it
				mine.pull = math.min(1, (mine.pull or 0) + 0.09)
				local pull = mine.pull :: number
				at += UP * (0.5 * pull) + Vector3.new(math.sin(now * 61 + n), math.sin(now * 53), math.sin(now * 47 + n)) * (0.07 * pull)
				long = size * (1 + 0.35 * pull)
			end
			-- between two strings it is smaller and duller: the eye belongs to the weapon that is raised
			local calm = if called or m.still then 0 else math.clamp((now - m.last - K.Calm) / 0.15, 0, 1)
			local rests = lerp(1, K.Rests, calm)
			size, long, bright = size * rests, long * rests, bright * rests
			local half = way * (K.Long * long / 2)
			-- where it still hangs before the one who strikes it is hardly there
			local seen = if calm > 0 then lerp(1, lerp(row.Reads.Least, 1, math.min(reads(at - half * 0.8), reads(at), reads(at + half * 0.8))), calm) else 1
			alpha = lerp(1, alpha, seen)
			if t >= tie and not called and seen > 0.6 then
				-- a thread back to the wound it came from, close at first, then now and then
				tie = t + (if fly < 1 then 0.05 else K.Tie * lerp(0.7, 1.4, math.random()))
				zap(row, function(): (Vector3?, Vector3?)
					return place(row, mine) + lean * (K.Long * 0.45), mine.last + wound * 0.8
				end, { Wide = 1.1, Life = 0.16, Bow = 0.25, Hold = 0.3, Tip = 0.4 })
			end
			if now >= spark and not called then
				spark = now + K.Sparks * lerp(0.7, 1.3, math.random())
				kit.burst(row, { "Drip" }, at + half, lean, Vector3.zero, 1, 1)
			end
			for i, link in links do
				local grow = if i == 1 then 1 else K.Shade
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(at - half * (0.5 + 0.5 * grow), way, aside(way)), CFrame.fromMatrix(at + half * (0.5 + 0.5 * grow), way, aside(way))
				link.beam.FaceCamera = true
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.Brightness = if i == 1 then bright else 1
				link.beam.Width0, link.beam.Width1 = K.Long * size * K.Slim * grow, K.Long * size * K.Slim * grow
				link.beam.Transparency = NumberSequence.new(if i == 1 then alpha else lerp(K.ShadeAlpha, 1, alpha))
				link.beam.Enabled = true
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

local function lightHit(row: any, info: HitInfo, root: BasePart, m: Mark)
	local q = kit.host.level()
	local n = math.min(m.hits, 3)
	local at = info.position
	local size = row.HitSize[n]
	local cut, along = cutOf(info)
	-- one bold white shape along the cut for a moment, then it tears open
	gash(row, at, along, size, info.attacker)
	kit.burst(row, { "StarDark", "Star" }, at, along, Vector3.zero, 1, size)
	kit.burst(row, { "Splinter" }, at, unit(along + info.blow * 0.5, UP), Vector3.zero, 0.4 + 0.3 * n, 1)
	sprinkle(row, "Dust", m.foot, row.DustRing[q], 0.7, 0.06, 0.6 + 0.2 * n)
	shed(row, m.foot, m.normal, row.Pool.Size[n], 0.3)
	-- it runs over them from where it went in
	local start = at - root.Position
	for i = 1, row.HitArcs[q] * n do
		after(0.02 + 0.045 * (i - 1) / n, function()
			local limb = limbOf(row, info.target)
			if not limb then return end
			local off = (aside(UP) + UP * (math.random() - 0.5)) * 0.6
			zap(row, function(): (Vector3?, Vector3?) return root.Position + start, limb.Position + off end, { Wide = 1.5, Life = lerp(0.12, 0.18, math.random()), Bow = 0.35, Hold = 0.35, Tip = 0.35, Z = 1 })
		end)
	end
	hang(row, m, root, info, cut)
	kit.shine(row, function(): Vector3? return at end, info.bright)
end

-- What stays on the body: arcs run over it, fewer and fewer.
local function haunt(row: any, body: Model, seconds: number, rate: number)
	local every = row.BodyEvery[kit.host.level()] / rate
	local t0, due = os.clock(), 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= seconds then return false end
			if t >= due then
				due = t + every * (1 + 2.5 * t / seconds)
				crawl(row, body, { Wide = 1.05, Life = 0.15, Bow = 0.4, Hold = 0.35 })
			end
			return true
		end,
		done = function() end,
	})
end

---------------------------------------------------------------------------
-- The power move
---------------------------------------------------------------------------
type Leg = { from: Vector3, to: Vector3, starts: number, w0: number, w1: number, older: number, crowd: number? }

-- The bolt: down from the cloud to the first bend, then one prong through every mark into the ground (Hadad's fork when there are three).
-- Its tip races down (one prong leads), it strikes, draws itself again twice, thinner on the same road and never dark in between, and breaks up into beads from the top down.
local function bolt(row: any, foot: Vector3, normal: Vector3, hung: { Hung }): { Vector3 }
	local B = row.Bolt
	local q = kit.host.level()
	local night = kit.isNight()
	local lean = aside(UP)
	local crown = foot + UP * B.Crown + lean * 0.9
	local R = B.Race -- seconds each leg takes on its way down
	local legs: { Leg } = { { from = foot + UP * B.High - lean * 2, to = crown, starts = 0, w0 = 1.25, w1 = if #hung > 0 then 0.8 else 0.95, older = B.Older } }
	local feet: { Vector3 } = {}
	local through = false
	for _, h in hung do
		local at = place(row, h)
		local side = h.side.Magnitude > 0.3
		local to = if side then help.onSlope(foot, normal, foot.X + h.side.X * B.Out, foot.Z + h.side.Z * B.Out) else foot
		if side then table.insert(feet, to) else through = true end
		local late = if side then R else 0
		local thick = if side then B.Side else 0.8
		table.insert(legs, { from = crown, to = at, starts = R + late, w0 = thick, w1 = thick * 0.8, older = B.Older / 2, crowd = if side then 0 else B.Middle })
		table.insert(legs, { from = at, to = to + UP * 0.05, starts = R * 2 + late, w0 = thick * 0.85, w1 = thick * 0.42, older = 0 })
	end
	if not through then table.insert(legs, { from = crown, to = foot + UP * 0.05, starts = R, w0 = 0.95, w1 = 0.5, older = 0 }) end
	local made: { { link: any, spec: any, leg: Leg } } = {}
	for _, leg in legs do
		for _, spec in B.Layers do
			if q < (spec.From or 0) then continue end
			local link = kit.takeLink(kit.image(spec.Picture), spec.Tint, if night then spec.Night else spec.Day, spec.Z, 1)
			link.beam.Brightness = spec.Bright
			link.beam.FaceCamera = true
			link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
			table.insert(made, { link = link, spec = spec, leg = leg })
		end
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local alive = false
			for _, e in made do
				local spec, leg, link = e.spec, e.leg, e.link
				local down = (t - leg.starts) / R
				local wide, alpha = aged(spec.Keys, math.max(0, t - R * 4) * (1 + leg.older))
				if wide then alive = true end
				-- where the prongs meet their branches would pile up into a ball: at first only the middle one carries them, thin
				if wide and leg.crowd and spec.Branches then wide *= lerp(leg.crowd, 1, math.clamp((t - R * 4 - B.Clears[1]) / (B.Clears[2] - B.Clears[1]), 0, 1)) end
				if not wide or down <= 0 or alpha >= 1 then
					link.beam.Enabled = false
					continue
				end
				local x = unit(leg.to - leg.from, UP)
				local y = aside(x)
				-- what is left of it sinks and drifts apart
				local loose = if spec.Drift then UP * (-spec.Drift * math.max(0, t - spec.Keys[1][1])) else Vector3.zero
				local to = leg.from:Lerp(leg.to, math.min(1, down))
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(leg.from - x * 0.15 + loose, x, y), CFrame.fromMatrix(to + x * 0.15 + loose, x, y) -- a little over the bends: no gap and no cut edge
				link.beam.Width0, link.beam.Width1 = spec.Wide * wide * leg.w0, spec.Wide * wide * leg.w1
				link.beam.Transparency = NumberSequence.new(alpha)
				link.beam.Enabled = true
			end
			return alive
		end,
		done = function()
			for _, e in made do kit.giveAll({ e.link }) end
		end,
	})
	return feet
end

-- Lightning that runs out over the ground from where the bolt went in: uneven arms, each dies in its own time, from its end inward.
local function arm(row: any, foot: Vector3, normal: Vector3, way: Vector3, long: number, lives: number)
	local G = row.Arms
	local link = kit.takeLink(kit.image("StormArcA"), row.Tint, if kit.isNight() then 1 else 0.6, 0.08, 1)
	link.beam.Brightness = G.Bright
	local x = (way - normal * way:Dot(normal)).Unit
	local y = normal:Cross(x)
	local from = foot + normal * 0.13
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= lives then return false end
			local back = math.clamp((t - lives * 0.45) / (lives * 0.55), 0, 1)
			local far = long * math.min(1, 0.4 + t / 0.05) * (1 - 0.75 * back * back)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(from, x, y), CFrame.fromMatrix(from + x * far, x, y)
			link.beam.FaceCamera = false
			link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
			link.beam.Width0, link.beam.Width1 = G.Wide * (1 - 0.6 * back), G.Wide * (1 - 0.6 * back)
			link.beam.Transparency = NumberSequence.new(back ^ 1.5)
			link.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

local function slabs(row: any, m: Mark)
	local S = row.Slabs
	local count = S.Count[kit.host.level()]
	local turn = math.random() * 6
	for i = 1, count do
		local a = turn + 2 * math.pi * (i + (math.random() - 0.5) * 0.7) / count
		local way = around(a)
		local d, size = between(S.Out), between(S.Size)
		local part = takeStone(row, Vector3.new(size * lerp(0.8, 1.2, math.random()), size * lerp(0.9, 1.5, math.random()), size * 0.5), row.StoneColor:Lerp(row.StoneDark, math.random()))
		if not part then return end
		part.Shape = Enum.PartType.Wedge
		local home = help.onSlope(m.foot, m.normal, m.foot.X + way.X * d, m.foot.Z + way.Z * d)
		-- each leans away from where the bolt went in
		local frame = CFrame.lookAt(home, home + way) * CFrame.Angles(-math.rad(between(S.Lean)), (math.random() - 0.5) * 0.7, (math.random() - 0.5) * 0.5) * CFrame.new(0, size * 0.2, 0)
		part.CFrame = frame
		table.insert(m.stones, { part = part, home = home, up = 0, turn = CFrame.identity, spin = Vector3.zero, high = 0, v = Vector3.zero, at = home, slab = frame, born = os.clock() })
	end
end

local function land(row: any, info: HitInfo, m: Mark, s: any, feet: { Vector3 })
	local q = kit.host.level()
	local root = kit.rootOf(info.target)
	if root then
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		m.foot, m.normal = foot, normal
	end
	local foot, normal = m.foot, m.normal
	local now = os.clock()
	-- one loud thing at a time. First the bolt, which has just come in
	local ahead = unit((if info.attacker and kit.rootOf(info.attacker) then foot - kit.rootOf(info.attacker).Position else info.blow) * FLAT, Vector3.xAxis)
	for i = 1, row.LitCloud[q] do kit.burst(row, { "Lit" }, foot + UP * (row.Power.Sky - 0.5) + around(i * 2.1) * 1.8, UP, Vector3.zero, 1, 1) end -- the cloud lights up from within
	kit.burst(row, { "Nova" }, foot + UP * 2.6 + ahead * 1.6, UP, Vector3.zero, 1, 1) -- behind them: they stand dark in front of it
	kit.burst(row, { "Splinter" }, foot + UP * 2.6, UP, Vector3.zero, 1.4, 1.3)
	table.insert(feet, foot)
	local T = row.Beats
	local arms = row.Arms.Count[q]
	local turn = math.random() * 6.28
	for i = 1, arms do
		-- uneven: long ones beside short ones, one dies at once, one crackles on
		local a = turn + 6.28 * (i + (math.random() - 0.5) * 0.8) / arms
		arm(row, foot, normal, around(a), between(row.Arms.Long), lerp(row.Arms.Life[1], row.Arms.Life[2], ((i * 0.618) % 1) ^ 1.5))
	end
	for _, at in feet do
		if at ~= foot then
			kit.burst(row, { "Splinter" }, at + UP * 0.3, UP, Vector3.zero, 0.35, 0.8)
			for i = 1, math.min(3, q) do arm(row, at, normal, around(turn + i * 2.1), between(row.Arms.Long) * 0.45, 0.2 + 0.1 * i) end
		end
	end
	slabs(row, m)
	-- then the shock, as the bolt dies
	after(T.Ring, function()
		onGround("StormRing", row.Tint, if kit.isNight() then 1 else 0.5, 1.2, 0.1, foot + normal * 0.06, normal, function(t: number): number?
			return if t < 0.34 then lerp(2, row.RingWide, 1 - (1 - t / 0.34) ^ 2.2) else nil
		end, function(t: number): number return (t / 0.34) ^ 1.6 end)
	end)
	-- then what it drags along, low over the ground, and smoke that rises behind them and is gone
	after(T.Dust, function()
		sprinkle(row, "Wave", foot, row.WaveRing[q], 3, 0.03, 1)
		for i = 1, row.Plume[q] do kit.burst(row, { "Plume" }, foot + ahead * 3 + around(i * 2.4) * 0.8 + UP * 0.8, UP, Vector3.zero, 1, 1) end
	end)
	-- and the sign it leaves, read from where the blow came from
	after(T.Sign, function()
		local at = foot + ahead * row.Sign.Behind
		sign(row, help.onSlope(foot, normal, at.X, at.Z), normal, ahead:Cross(UP)) -- lies across their view, behind the one who was struck
	end)
	m.falling = now
	for _, stone in m.stones do
		if stone.slab then continue end
		stone.v = unit((stone.at - foot) * FLAT, Vector3.xAxis) * (row.Kick * (0.6 + 0.8 * math.random())) + UP * (6 + 16 * math.random())
	end
	help.touch("Bolt", foot, { Size = row.TouchSize[2], Strength = 1 })
	kit.shine(row, function(): Vector3? return foot + UP * 4 end, info.bright)
	haunt(row, info.target, 1.1, 1.6)
	shed(row, foot, normal, row.Pool.Size[4], 0.55)
	if info.attacker then chargeBlade(row, info.attacker, 1) end
	-- the one who was struck smokes and drips sparks, and those leap once more off the ground
	local smoulder, next_ = now + 1.1, 0
	if q >= 1 then
		kit.host.run({
			step = function(t: number): boolean
				if t >= smoulder then return false end
				if t >= next_ then
					next_ = t + row.Smoulder[q]
					local chest = info.target:FindFirstChild("UpperTorso")
					if chest and chest:IsA("BasePart") then
						local side = around(math.random() * 6.28)
						kit.burst(row, { "Wisp", "Drip" }, chest.Position + UP * 0.8 + side * 0.8, UP, Vector3.zero, 1, 1)
						kit.burst(row, { "Hop" }, foot + side * lerp(0.8, 4, math.random()) + UP * 0.15, UP, Vector3.zero, 1, 1)
					end
				end
				return true
			end,
			done = function() end,
		})
	end
	-- what is left leaps about in the crater
	local due, t0 = 0, now
	kit.host.run({
		step = function(t: number): boolean
			local since = t - t0
			if since >= row.Left.Seconds then return false end
			if since >= due then
				due = since + row.Left.Every[q] * (1 + 2 * since / row.Left.Seconds)
				local a, d = math.random() * 6.28, lerp(1, row.Slabs.Out[2] + 0.6, math.random())
				local p = help.onSlope(foot, normal, foot.X + math.cos(a) * d, foot.Z + math.sin(a) * d) + UP * 0.1
				local r = p + around(a + lerp(1.2, 2.4, math.random())) * lerp(1.4, 3, math.random())
				zap(row, function(): (Vector3?, Vector3?) return p, Vector3.new(r.X, p.Y + 0.1, r.Z) end, { Wide = 1.1, Life = 0.17, Bow = 1.4, Hold = 0.35 })
			end
			return true
		end,
		done = function() end,
	})
	-- the picture: one hard moment, then the light comes back
	local flash = if info.bright then 1 else 0
	local seen = share(row, foot, info)
	local dark = s.dark
	kit.host.run({
		step = function(t: number): boolean
			local since = t - now
			local G = row.Screen
			local leaves = math.clamp((since - G.HardFor) / G.HardOut, 0, 1) -- a few frames, not one step
			s.hard = flash * seen * (1 - leaves)
			s.ease = flash * seen * leaves * math.max(0, 1 - math.max(0, since - G.HardFor) / G.AfterFor) ^ 1.5
			s.dark = dark * math.max(0, 1 - since / G.Back) ^ 1.3 * (if flash > 0 then leaves else 1)
			grade()
			return since < G.Back + 0.02
		end,
		done = function()
			shades[s] = nil
			grade()
			kit.release(row)
		end,
	})
end

local function call(row: any, info: HitInfo, root: BasePart, m: Mark)
	if not kit.claim(row) then
		lightHit(row, info, root, m)
		return
	end
	local q = kit.host.level()
	local P = row.Power
	local s = { dark = 0, hard = 0, ease = 0, look = row.Screen }
	shades[s] = s
	local t0 = os.clock()
	local seen = share(row, m.foot, info)
	-- the blow itself, small: the sky's answer is the loud one
	local cut = cutOf(info)
	kit.burst(row, { "StarDark", "Star" }, info.position, if cut then unit(cut, UP) else aside(info.blow), Vector3.zero, 1, 0.8)
	kit.burst(row, { "Splinter" }, info.position, unit(info.blow + UP * 0.25, UP), Vector3.zero, 0.6, 1)
	help.touch("Charge", m.foot, { Size = row.TouchSize[1], Strength = 1, Seconds = P.Wait })
	liftStones(row, m, row.Stones[q])
	m.falling = nil
	moveStones(row, m)
	-- the sky closes over them
	local sky = m.foot + UP * P.Sky
	for i = 1, P.Clouds[q] do
		local way = around(i * 2.399)
		kit.burst(row, { "Cloud" }, sky + way * (1.7 * math.sqrt(i)) + UP * (math.random() * 1.8), unit(way:Cross(UP) - way * 0.4, UP), Vector3.zero, 1, lerp(0.75, 1.25, math.random()))
	end
	for i, h in m.hung do h.woke = t0 + P.First + P.Apart * (i - 1) end -- one, two, three
	local thread = false
	local feet: { Vector3 }? = nil
	local due, turn, drawn = 0, math.random() * 6, 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local u = math.clamp(t / P.Wait, 0, 1)
			s.dark = seen * u * (2 - u)
			grade()
			m.held = 1 + 0.6 * u
			local at = kit.rootOf(info.target)
			local heart = if at then at.Position else m.foot + UP * 3
			while t < P.Hush and drawn < P.Drawn[q] * t / P.Hush do
				-- the light around is pulled in to them
				drawn += 1
				turn += 2.4
				local from = heart + around(turn) * lerp(5, 7.5, math.random()) + UP * lerp(-2, 4, math.random())
				kit.burst(row, { "Drawn" }, from, (heart - from).Unit, Vector3.zero, 1, 1)
			end
			if t >= due and t < P.Hush then -- after that nothing moves: the held breath before the bolt
				due = t + P.Every[q]
				local a = math.random() * 6.28
				local p = m.foot + around(a) * lerp(1.6, 3.6, math.random())
				local high = lerp(1.5, 3, u) * lerp(0.7, 1.2, math.random())
				zap(row, function(): (Vector3?, Vector3?) return p, p + UP * high - around(a) * 0.8 end, { Wide = 1.2, Life = 0.2, Grow = 0.5, Hold = 0.6, Tip = 0.2 }) -- feelers reach up out of the ground
				crawl(row, info.target, { Wide = 1, Life = 0.14, Bow = 0.4 })
				if u > 0.3 then
					local b = math.random() * 6.28
					zap(row, function(): (Vector3?, Vector3?) return sky + around(b) * 1.5, sky + around(b + 1) * lerp(3, 5, math.random()) end, { Wide = 1.6, Life = 0.12, Hold = 0.5 })
				end
			end
			if t >= P.Hush and not thread then
				-- the held breath: nothing moves, one hair runs from them up into the cloud
				thread, m.still = true, true
				zap(row, function(): (Vector3?, Vector3?)
					local body = kit.rootOf(info.target)
					return (if body then body.Position else m.foot + UP * 3) + UP * 1.5, sky
				end, { Wide = 0.55, Life = P.Wait - P.Hush, Hold = 0.99, Grow = 0.45 })
			end
			if not feet and t >= P.Wait - row.Bolt.Race * 4 then
				local body = kit.rootOf(info.target)
				if body then m.foot, m.normal = help.groundUnder(body.Position, if info.attacker then { info.target, info.attacker } else { info.target }) end
				feet = bolt(row, m.foot, m.normal, m.hung)
				for _, h in m.hung do h.called = now + row.Bolt.Race end
				table.clear(m.hung)
			end
			if t < P.Wait or not feet then return true end
			m.still = false
			land(row, info, m, s, feet)
			return false
		end,
		done = function() end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeStorm.element = {
	start = function(s: any)
		chargeBlade(s.row, s.body, math.min(1, 0.35 + s.strength * 0.6))
		StrikeHeavy.band(s)
	end,
	feed = function(s: any, at: Vector3, base: Vector3)
		local before = StrikeHeavy.feed(s, at, base)
		local tips = s.tips
		if not before then return end
		local n = #tips - 1
		-- tendrils leap off the outside of the cut
		local row = s.row
		local T = row.Tendrils
		while n > 0 and s.along[n + 1] >= (s.nextTendril or T.First) do
			local where = s.nextTendril or T.First
			s.nextTendril = where + between(T.Apart)
			s.tendrils = (s.tendrils or 0) + 1
			if s.tendrils > T.Count[kit.host.level()] then return end
			local f = (where - s.along[n]) / math.max(s.along[n + 1] - s.along[n], 1e-4)
			local p = tips[n]:Lerp(at, f)
			local out, back = unit(at - base, UP), unit(tips[n] - at, UP)
			local tip = p + (out + back * lerp(0.1, 0.9, math.random()) + aside(out) * 0.35).Unit * between(T.Long) * (0.8 + 0.5 * s.strength)
			zap(row, function(): (Vector3?, Vector3?) return p, tip end, { Wide = T.Wide, Life = between(T.Life), Bow = 0.5, Grow = 0.2, Tip = 0.12 })
		end
	end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if not m or m.falling then
			m = { hits = 0, last = now, foot = foot, normal = normal, size = 0, held = 0, stones = {}, falling = nil, looping = false, target = info.target, hung = {}, side = 1, still = false }
			marks[info.target] = m
		end
		m.hits += 1
		m.last, m.foot, m.normal = now, foot, normal
		m.held = math.min(1, 0.35 * m.hits)
		if info.attacker then chargeBlade(row, info.attacker, if big then 1 else 0.5 + 0.2 * m.hits) end
		if big then
			call(row, info, root, m)
		else
			lightHit(row, info, root, m)
			liftStones(row, m, row.StonesLight[kit.host.level()])
			moveStones(row, m)
			haunt(row, info.target, 0.4 + 0.12 * m.hits, 1)
			help.touch("Charge", foot, { Size = row.TouchSize[1] * 0.6, Strength = 0.4, Seconds = 0.2 })
		end
	end,
}

function StrikeStorm.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeStorm.stats(): { arcs: number, stones: number }
	return { arcs = arcs, stones = stonesOut }
end

function StrikeStorm.stop()
	if pool then pool:destroy() end
	pool = nil
	arcs, stonesOut = 0, 0
	for _, t in { marks, blades } :: { any } do table.clear(t) end
end

return StrikeStorm
