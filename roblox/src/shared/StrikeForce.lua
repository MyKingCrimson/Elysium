--!strict
-- Purpose: the force strike as a heavy one (client): weight, and it is in the weapon. No light and no colour, only bent air. Every hit makes the blade heavier: stones leave the ground and hang round it, its cut grows wider, the knees of whoever it hits give. The last one puts all of it into one blow: the stones go down with the blade and the ground is shoved away in front of it.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, pools and loop (through StrikeCombos.install); numbers in StrikeComboData.forceHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is slowed or held by it; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local MAX_DT = 0.05

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
type Block = { part: Part, home: CFrame, high: number, late: number }
type Stone = { part: Part, at: Vector3, from: Vector3, along: number, out: number, turn: number, rises: number, seat: CFrame, home: boolean, loud: boolean, loose: boolean, lies: boolean, told: boolean, turned: number, spin: Vector3, born: number, speed: Vector3 }
type Load = { body: Model, hits: number, last: number, stones: { Stone }, slam: { at: Vector3, away: Vector3, when: number, broken: boolean }?, drops: number?, foot: Vector3, normal: Vector3, away: Vector3 }
type Mark = {
	target: Model, foot: Vector3, normal: Vector3, away: Vector3, hits: number, last: number, size: number, want: number, fallen: number?, over: boolean,
	bent: number, sag: number, blocks: { Block },
}

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, around, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.between
local aside = StrikeHeavy.aside
local onGround, after, waver = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.waver
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeForce = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local loads: { [Model]: Load } = setmetatable({}, { __mode = "k" }) :: any -- what each weapon carries
local pool: any = nil
local FLAT = Vector3.new(1, 0, 1)
local out = 0 -- blocks in use

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

---------------------------------------------------------------------------
-- Blocks: earth that is shoved up in front of the blow, and small stones the weapon draws to itself
---------------------------------------------------------------------------
local function newBlock(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeBlock"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

local function takeBlock(row: any, size: Vector3, stone: boolean?): Part?
	local B = row.Blocks
	if out >= B.Most[kit.host.level()] then return nil end
	if not pool then pool = kit.pool(newBlock, 72) end
	out += 1
	local part = pool:take() :: Part
	-- slabs of ground are wedges with an edge; stones are blunt, so that together they read as one boulder
	part.Shape = if stone then (if math.random() < 0.5 then Enum.PartType.Block else Enum.PartType.Wedge) elseif math.random() < 0.6 then Enum.PartType.CornerWedge else Enum.PartType.Wedge
	part.Size, part.Material, part.Transparency = size, B.Material, 0
	part.Color = dull((if stone then B.Stone else B.Color):Lerp(B.Dark, math.random() * 0.6), row.Night * 0.6)
	part.Parent = kit.host.folder()
	return part
end

-- They let go of the blade, a little way towards the one who was struck.
local function drop(row: any, mine: Load, now: number)
	mine.drops = nil
	for _, s in mine.stones do
		if s.loose then continue end
		s.loose, s.lies, s.told, s.born, s.turned = true, false, false, now, 0
		s.speed = mine.away * between({ 2, 7 }) + around(s.turn) * between({ 0.5, 3 }) + UP * between({ 0, 4 })
	end
end

-- A swing calls them: off the ground and onto the steel while it runs, so that every blow lands with their weight.
local function summon(row: any, mine: Load, now: number)
	local L = row.Load
	mine.drops = now + L.Misses
	for i, s in mine.stones do
		if not s.loose then continue end
		s.loose, s.home, s.from, s.born, s.rises, s.speed = false, false, s.at, now + L.Late * (i % 4), L.Flies, Vector3.zero
	end
end

-- The weapon's stones: thrown out of the ground by each hit, on the blade only while it cuts, on the ground between.
local function load(row: any, body: Model, m: Mark): Load?
	local mine = loads[body]
	if mine then return mine end
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return nil end
	local made: Load = { body = body, hits = 0, last = os.clock(), stones = {}, slam = nil, drops = nil, foot = m.foot, normal = m.normal, away = m.away }
	loads[body] = made
	local L = row.Load
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			if not tip:IsDescendantOf(workspace) then return false end
			local head = tip.WorldPosition
			local hilt = base.WorldPosition:Lerp(head, -0.6) -- the trail's inner point sits half way up the blade
			local axis = unit(head - hilt, UP)
			local x = unit(axis:Cross(if math.abs(axis.Y) < 0.9 then UP else Vector3.xAxis), Vector3.xAxis)
			local y = axis:Cross(x)
			local slam = made.slam
			if slam and now >= slam.when + L.Slams and not slam.broken then
				slam.broken = true
				for _, s in made.stones do
					-- to both sides and away, never back at the one who strikes
					local out_ = around(s.turn) * 0.75
					out_ -= slam.away * math.min(0, out_:Dot(slam.away))
					s.speed = unit(slam.away * between({ 0.2, 1.3 }) + out_, slam.away) * between({ 7, 20 }) + UP * between({ 4, 17 })
				end
			end
			local tired = now - made.last - L.Lasts
			if not slam and made.drops and now >= made.drops then drop(row, made, now) end
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			for i, s in made.stones do
				local t = math.max(0, now - s.born)
				if slam and s.speed ~= Vector3.zero then
					-- the mass breaks on the ground, every stone its own way
					s.speed -= UP * (70 * dt)
					s.at += s.speed * dt
					parts[i], frames[i] = s.part, CFrame.new(s.at) * CFrame.Angles(s.spin.X * t, s.spin.Y * t, s.spin.Z * t)
					continue
				elseif tired > 0 then
					s.at -= UP * (4 * dt) -- back into the ground they came from
				elseif s.loose then
					-- between the blows they lie on the ground: the blade is free and can be read
					if s.lies then
						if s.told then continue end
						s.told = true
					else
						s.speed -= UP * (L.Falls * dt)
						s.at += s.speed * dt
						local floor = help.onSlope(made.foot, made.normal, s.at.X, s.at.Z).Y + s.part.Size.Y * 0.25
						if s.at.Y < floor and s.speed.Y < 0 then
							s.at = Vector3.new(s.at.X, floor, s.at.Z)
							s.lies = true
							if s.loud then kit.burst(row, { "Grit" }, s.at, UP, Vector3.zero, 0.3, 1) end
						end
						s.turned = t
					end
					parts[i], frames[i] = s.part, CFrame.new(s.at) * CFrame.Angles(s.spin.X * s.turned, s.spin.Y * s.turned, s.spin.Z * s.turned)
					continue
				else
					-- out of the ground slowly, then home into its place on the blade: there it sits, rigid with the steel, one mass
					local a = s.turn
					local goal = hilt:Lerp(head, s.along) + (x * math.cos(a) + y * math.sin(a)) * s.out
					local rise = math.clamp(t / s.rises, 0, 1)
					if rise < 1 then
						s.at = s.from:Lerp(goal, rise ^ 3) + UP * (L.Lifts * smooth(math.min(1, rise * 1.6)) * (1 - rise ^ 3))
					else
						-- the last blow: the whole mass goes on down into the ground, faster than the blade
						s.at = if slam then goal + (slam.at - head) * math.clamp((now - slam.when) / L.Slams, 0, 1) ^ 2 else goal
						if not s.home then
							s.home = true
							if s.loud then kit.burst(row, { "Grit" }, goal, UP, Vector3.zero, 0.3, 1) end
						end
						parts[i], frames[i] = s.part, CFrame.fromMatrix(s.at, x, axis) * s.seat
						continue
					end
				end
				parts[i], frames[i] = s.part, CFrame.new(s.at) * CFrame.Angles(s.spin.X * t, s.spin.Y * t, s.spin.Z * t)
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return if slam then now - slam.when < L.Breaks else tired < 0.4
		end,
		done = function()
			for _, s in made.stones do
				pool:give(s.part)
				out -= 1
			end
			table.clear(made.stones)
			if loads[body] == made then loads[body] = nil end
		end,
	})
	return made
end

local function gather(row: any, mine: Load, m: Mark, count: number, n: number)
	local L = row.Load
	for i = 1, count do
		local size = between(L.Size[n])
		local part = takeBlock(row, Vector3.new(size * between({ 0.55, 0.8 }), size * between({ 0.9, 1.3 }), size * between({ 0.8, 1.2 })), true)
		if not part then return end
		-- beside and behind them, never under the one who strikes
		local at = m.foot + unit(around(math.random() * 2 * math.pi) + m.away * 0.9, m.away) * lerp(1, 2.8, math.random())
		local from = help.onSlope(m.foot, m.normal, at.X, at.Z) - UP * size
		part.CFrame = CFrame.new(from)
		local k = #mine.stones
		-- packed from the point down, layer on layer: the golden angle leaves no gap twice
		table.insert(mine.stones, {
			part = part, at = from, from = from, turn = k * 2.39996, along = lerp(L.Along[2], L.Along[1], ((k * 0.618) % 1)), out = L.Out[n] * between({ 0.8, 1.1 }),
			rises = L.Flies, loose = true, lies = false, told = false, turned = 0, seat = CFrame.Angles(between({ -0.5, 0.5 }), math.random() * 6.3, between({ -0.5, 0.5 })), home = false, loud = i % 3 == 1,
			spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 9, born = os.clock(), speed = UP * between(L.Jumps) + unit((at - m.foot) * FLAT, m.away) * between({ 0, 2.5 }),
		})
	end
end

-- Slabs of turf and earth, thrown up row after row in front of the blow; the further away the later, none in the way of the eye.
local function tilt(row: any, m: Mark, rows: number, big: number)
	local B = row.Blocks
	local side0 = UP:Cross(m.away)
	for line = 1, rows do
		local R = B.Rows[line]
		local count = R.Count[kit.host.level()]
		for i = 1, count do
			local angle = ((i - 0.5) / count - 0.5) * B.Fan + (math.random() - 0.5) * 0.25
			local way = m.away * math.cos(angle) + side0 * math.sin(angle)
			local size = lerp(B.Size[1], B.Size[2], math.random()) * R.Big * big * (1 - 0.35 * math.abs(angle) / B.Fan)
			local part = takeBlock(row, Vector3.new(size * between({ 0.8, 1.2 }), size * between({ 0.6, 0.95 }), size * between({ 0.8, 1.2 })))
			if not part then return end
			local at = m.foot + way * (R.Out * between({ 0.88, 1.12 }))
			local side = UP:Cross(way)
			local lean = CFrame.fromAxisAngle(side, -math.rad(between(B.Lean)))
			local home = CFrame.new(help.onSlope(m.foot, m.normal, at.X, at.Z)) * lean * CFrame.fromMatrix(Vector3.zero, side, UP) * CFrame.Angles(0, between({ -0.5, 0.5 }), between({ -0.2, 0.2 }))
			part.CFrame = home - UP * 6
			table.insert(m.blocks, { part = part, home = home, high = part.Size.Y * 0.2, late = os.clock() + B.Apart * (line - 1) + math.random() * 0.03 })
		end
	end
end

---------------------------------------------------------------------------
-- The shove: air pressed together in front of the blade goes through them and on
---------------------------------------------------------------------------
local function shove(row: any, from: Vector3, way: Vector3, far: number, lasts: number, wide: number, alpha: number, late: number)
	local link = kit.takeLink(kit.image("ForceCap"), dull(row.Tint, row.Night), 0, 1.2, 1)
	local t0 = os.clock() + late
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / lasts
			if u >= 1 then return false end
			if u < 0 then return true end
			local run = 1 - (1 - u) ^ 2.6 -- all of it at once, then the air takes it
			local head = from + way * (far * run)
			local w = wide * (0.45 + 0.55 * run)
			local deep = w * 0.8 * (1 - 0.55 * u)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(head - way * deep, way, aside(way)), CFrame.fromMatrix(head, way, aside(way))
			link.beam.FaceCamera = true
			link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
			link.beam.Width0, link.beam.Width1 = w, w
			link.beam.Transparency = NumberSequence.new(lerp(alpha, 1, u ^ 1.8))
			link.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

local function ring(row: any, m: Mark, size: number, lives: number)
	local R = row.Ring
	onGround("ForceRing", dull(row.Tint, row.Night), 0, 1, 0.14, m.foot, m.normal, function(t: number): number?
		return if t < lives then size * (0.15 + 0.85 * (1 - (1 - t / lives) ^ 2.4)) else nil
	end, function(t: number): number return lerp(R.Alpha, 1, (t / lives) ^ 1.8) end)
end

---------------------------------------------------------------------------
-- One who is made heavy: ground, knees and blocks in one loop
---------------------------------------------------------------------------
local function press(row: any, m: Mark)
	local C, B = row.Crater, row.Blocks
	onGround("ForceCrater", dull(Color3.new(1, 1, 1), row.Night), 0, 1, 0.04, m.foot, m.normal, function(_: number): number?
		return if m.over then nil else math.max(0.05, m.size)
	end, function(_: number): number
		return lerp(C.Alpha, 1, smooth((os.clock() - m.last - (if m.fallen then C.Stays else row.Lasts)) / C.Heals))
	end, m.away) -- the ground breaks the way the blow went
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			m.size += (m.want - m.size) * math.min(1, dt * C.Pace)
			-- down at once, up again slowly
			local hold = now - m.last - row.KneesFor
			local goal = if hold < 0 then m.sag else m.sag * (1 - smooth(hold / 0.4))
			m.bent += (goal - m.bent) * math.min(1, dt * (if goal > m.bent then 32 else 14))
			StrikeHeavy.buckle(m.target, m.bent)
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			local rests = if m.fallen then smooth((now - m.fallen - B.Rest) / B.Sinks) else smooth((now - m.last - row.Lasts) / B.Sinks)
			for i, b in m.blocks do
				local t = math.max(0, now - b.late)
				local u = 1 - (1 - math.min(1, t / B.Rises)) ^ 2
				local at = b.home + UP * (b.high - b.part.Size.Y * 2 * (1 - u))
				parts[i], frames[i] = b.part, at - UP * (2.2 * rests)
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return now - m.last < (if m.fallen then C.Stays else row.Lasts) + C.Heals
		end,
		done = function()
			for _, b in m.blocks do
				pool:give(b.part)
				out -= 1
			end
			table.clear(m.blocks)
			m.over = true
			-- the same body may already stand on a new piece of ground
			if marks[m.target] == m then
				StrikeHeavy.letGo(m.target)
				marks[m.target] = nil
			end
			kit.release(row)
		end,
	})
end

local function puffs(row: any, m: Mark, count: number, far: number, size: number)
	local turn = math.random() * 6
	for i = 1, count do
		local way = around(turn + 2 * math.pi * i / count)
		kit.burst(row, { "Dust" }, m.foot + way * far + UP * 0.35, unit(way + UP * 0.12, UP), Vector3.zero, 1, size)
	end
	kit.burst(row, { "Grit" }, m.foot + UP * 0.3, UP, Vector3.zero, size, 1)
end

-- The last blow: everything the weapon has gathered, in one instant.
local function slam(row: any, m: Mark, mine: Load?, info: HitInfo, much: number)
	local S = row.Slam
	local q = kit.host.level()
	local t0 = os.clock()
	if much > 0 then
		local b = { dark = 0, hard = 0, ease = 0, look = row.Screen }
		shades[m] = b
		kit.host.run({
			step = function(now: number): boolean
				local t = now - t0
				b.dark = much * smooth(t / 0.12) * (1 - smooth((t - 0.12) / (S.Dark - 0.12)))
				grade()
				return t < S.Dark
			end,
			done = function()
				shades[m] = nil
				grade()
			end,
		})
	end
	if mine then mine.slam = { at = m.foot + m.away * 1.6 + UP * 0.5, away = m.away, when = t0, broken = false } end
	-- down with the blade first
	local down = unit(m.away * 0.55 - UP, -UP)
	for i = 1, S.Down[q] do shove(row, info.position + UP * (3.4 - 0.5 * i) - m.away * 0.6, down, 4.6, 0.16, S.Wide * (0.75 + 0.12 * i), 0.05 + 0.1 * i, 0.02 * (i - 1)) end
	after(S.Falls, function()
		local now = os.clock()
		m.fallen, m.last = now, now
		m.want, m.sag = row.Crater.Size[4], row.Knees[4]
		tilt(row, m, #row.Blocks.Rows, 1)
		ring(row, m, row.Ring.Size[4], row.Ring.Seconds[2])
		-- then along the ground, away from the one who struck
		for i = 1, S.Ahead[q] do
			local angle = if S.Ahead[q] > 1 then ((i - 1) / (S.Ahead[q] - 1) - 0.5) * 1.1 else 0
			local way = m.away * math.cos(angle) + UP:Cross(m.away) * math.sin(angle)
			shove(row, m.foot + UP * 1.3, unit(way + UP * 0.05, way), S.Far, S.Lasts, S.Wide * (1 - 0.35 * math.abs(angle)), 0.1, 0.03 * math.abs(angle))
		end
		puffs(row, m, 9, 2.6, 1.5)
		for i, R in row.Blocks.Rows do
			after(row.Blocks.Apart * (i - 1), function() kit.burst(row, { "Dust", "Grit" }, m.foot + m.away * R.Out + UP * 0.6, unit(m.away + UP * 0.5, UP), Vector3.zero, 1.4, 1.5 * R.Big) end)
		end
		help.touch("Press", m.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
		for i = 1, 3 do waver(row, function(): Vector3? return m.foot + m.away * (2.4 * i + 9 * (os.clock() - now)) + UP * 2.2 end, 5, 0.45) end
	end)
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeForce.element = {
	start = function(s: any)
		local mine = loads[s.body]
		if mine and not mine.slam then summon(s.row, mine, os.clock()) end
		-- no arc: the air itself gives way before the blade (and the cut's way is still noted for the hit)
		s.tips, s.insides, s.along = {}, {}, {}
	end,
	feed = function(s: any, at: Vector3, base: Vector3)
		StrikeHeavy.feed(s, at, base)
		local D = s.row.Dent
		local now = os.clock()
		if now < (s.dents or 0) then return end
		s.dents = now + D.Every
		waver(s.row, function(): Vector3? return at:Lerp(base, 0.3) end, D.Size, D.Lasts)
	end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local big = help.isBig(row, info)
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * Vector3.new(1, 0, 1), Vector3.xAxis)
		local m = marks[info.target]
		if m and (m.over or m.fallen or ((root.Position - m.foot) * Vector3.new(1, 0, 1)).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
			local under, normal = help.groundUnder(root.Position, ignore)
			local made: Mark = { target = info.target, foot = under, normal = normal or UP, away = away, hits = 0, last = now, size = 0.2, want = 0.2, fallen = nil, over = false, bent = 0, sag = 0, blocks = {} }
			m = made
			marks[info.target] = made
			press(row, made)
		end
		m.hits += 1
		m.last = now
		m.away = away
		local mine = if info.attacker then load(row, info.attacker, m) else nil
		if mine then
			mine.hits += 1
			mine.last = now
			mine.foot, mine.normal, mine.away = m.foot, m.normal, away
			if not big then mine.drops = now + row.Load.Holds end
		end
		local n = math.min(3, if mine then math.max(mine.hits, m.hits) else m.hits)
		m.sag = row.Knees[n]
		if big then
			slam(row, m, mine, info, share(row, root.Position, info))
			return
		end
		local P = row.Shove
		m.want = row.Crater.Size[n]
		local way = unit(away - UP * 0.12, away)
		for i = 1, math.min(P.Count[kit.host.level()], n + 1) do shove(row, info.position - away * 0.4, way, P.Far[n] * (1 - 0.16 * (i - 1)), P.Lasts, P.Wide[n] * (1 - 0.14 * (i - 1)), P.Alpha, 0.035 * (i - 1)) end
		ring(row, m, row.Ring.Size[n], row.Ring.Seconds[1])
		kit.burst(row, { "Dust", "Grit" }, m.foot + away * 1.2 + UP * 0.4, unit(away + UP * 0.25, UP), Vector3.zero, 0.8 + 0.5 * n, 0.7 + 0.2 * n)
		if n == m.hits or m.hits == 1 then tilt(row, m, 1, row.Answers[n]) end -- the ground answers, higher every time
		if mine then gather(row, mine, m, row.Load.Count[n][kit.host.level()], n) end
		waver(row, function(): Vector3? return root.Position + away * (1 + P.Far[n] * 2 * (os.clock() - now)) end, P.Wide[n] * 1.1, 0.35)
	end,
}

function StrikeForce.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeForce.stats(): { marks: number, blocks: number, loads: number }
	local n = 0
	for _ in marks do n += 1 end
	local k = 0
	for _ in loads do k += 1 end
	return { marks = n, blocks = out, loads = k }
end

function StrikeForce.stop()
	table.clear(marks)
	table.clear(loads)
	if pool then pool:destroy() end
	pool, out = nil, 0
end

return StrikeForce
