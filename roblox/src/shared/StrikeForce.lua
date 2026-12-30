--!strict
-- Purpose: the force strike as a heavy one (client): weight. No light and no colour, only bent air. Every hit makes them heavier: the knees give, the ground cracks further. After the last one small stones lose their weight for a breath, then the whole sky comes down.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, pools and loop (through StrikeCombos.install); numbers in StrikeComboData.forceHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is slowed or held by it; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local MAX_DT = 0.05

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Block = { part: Part, home: CFrame, high: number, spin: Vector3, floats: boolean, late: number }
type Mark = {
	target: Model, foot: Vector3, normal: Vector3, hits: number, last: number, size: number, want: number, fallen: number?, over: boolean,
	bent: number, sag: number, blocks: { Block },
}

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, around, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.between
local onGround, after, waver = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.waver
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeForce = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local pool: any = nil
local out = 0 -- blocks in use

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

---------------------------------------------------------------------------
-- Blocks: earth that is pushed up round the hole, and small stones that weigh nothing for a breath
---------------------------------------------------------------------------
local function newBlock(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeBlock"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

local function takeBlock(row: any, size: Vector3): Part?
	local B = row.Blocks
	if out >= B.Most[kit.host.level()] then return nil end
	if not pool then pool = kit.pool(newBlock, 39) end
	out += 1
	local part = pool:take() :: Part
	part.Shape = if math.random() < 0.6 then Enum.PartType.CornerWedge else Enum.PartType.Wedge
	part.Size, part.Material, part.Transparency = size, B.Material, 0
	part.Color = dull(B.Color:Lerp(B.Dark, math.random() * 0.6), row.Night * 0.6)
	part.Parent = kit.host.folder()
	return part
end

local function float(row: any, m: Mark, count: number, far: number)
	local F = row.Floats
	for _ = 1, count do
		local size = between(F.Size)
		local part = takeBlock(row, Vector3.new(size, size * between({ 0.5, 0.8 }), size * between({ 0.7, 1.2 })))
		if not part then return end
		local at = m.foot + around(math.random() * 2 * math.pi) * lerp(1.1, far, math.random())
		local home = CFrame.new(help.onSlope(m.foot, m.normal, at.X, at.Z)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		part.CFrame = home
		table.insert(m.blocks, { part = part, home = home, high = between(F.High), spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3, floats = true, late = os.clock() + math.random() * 0.08 })
	end
end

-- Slabs of turf and earth, tilted away from the hole; no two alike, none in the way of the eye.
local function tilt(row: any, m: Mark)
	local B = row.Blocks
	local count = B.Count[kit.host.level()]
	local turn = math.random() * 6
	local camera = workspace.CurrentCamera
	local eye = if camera then unit((camera.CFrame.Position - m.foot) * Vector3.new(1, 0, 1), UP) else UP
	for i = 1, count do
		local way = around(turn + 2 * math.pi * (i + 0.7 * (math.random() - 0.5)) / count)
		local size = lerp(B.Size[1], B.Size[2], math.random() ^ 1.4) * (if way:Dot(eye) > 0.55 then 0.6 else 1)
		local part = takeBlock(row, Vector3.new(size * between({ 0.9, 1.5 }), size * between({ 0.35, 0.6 }), size * between({ 0.8, 1.2 })))
		if not part then return end
		local at = m.foot + way * between(B.Out)
		local side = UP:Cross(way)
		local lean = CFrame.fromAxisAngle(side, -math.rad(between(B.Lean)))
		local home = CFrame.new(help.onSlope(m.foot, m.normal, at.X, at.Z)) * lean * CFrame.fromMatrix(Vector3.zero, side, UP) * CFrame.Angles(0, between({ -0.5, 0.5 }), between({ -0.2, 0.2 }))
		table.insert(m.blocks, { part = part, home = home, high = part.Size.Y * 0.2, spin = Vector3.zero, floats = false, late = os.clock() + math.random() * 0.05 })
	end
end

---------------------------------------------------------------------------
-- Air that comes down
---------------------------------------------------------------------------
-- One front of it, seen from the side: pressed flat as it lands.
local function front(row: any, foot: Vector3, high: number, falls: number, wide: number, alpha: number)
	local link = kit.takeLink(kit.image("ForceCap"), dull(row.Tint, row.Night), 0, 1.2, 1)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / falls
			if u >= 1.35 then return false end
			local fell = math.min(1, u) ^ 1.6
			local flat = math.max(0, u - 1) / 0.35
			local low = foot + UP * (high * (1 - fell) + 0.1)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(low + UP * (wide * 0.8 * (1 - 0.8 * flat)), -UP, Vector3.xAxis), CFrame.fromMatrix(low, -UP, Vector3.xAxis)
			link.beam.FaceCamera = true
			link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
			link.beam.Width0, link.beam.Width1 = wide * (1 + 0.3 * flat), wide * (1 + 0.3 * flat)
			link.beam.Transparency = NumberSequence.new(1 - (1 - alpha) * smooth(u / 0.25) * (1 - flat))
			link.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

-- The column itself: it falls like a thing with an end, stands as long as it presses, and lets go from above.
local function column(row: any, foot: Vector3, D: any, wide: number)
	local link = kit.takeLink(kit.image("ForceFall"), dull(row.Tint, row.Night), 0, 1, 1)
	local t0 = os.clock()
	local seed = math.random()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local fell = math.min(1, t / D.Falls) ^ 1.6
			local gone = math.clamp((t - D.Falls - D.Stays) / D.Leaves, 0, 1)
			if gone >= 1 then return false end
			local low = D.High * (1 - fell)
			local top = lerp(D.High, 1, gone ^ 1.5)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(foot + UP * top, -UP, Vector3.xAxis), CFrame.fromMatrix(foot + UP * math.min(low, top - 0.1), -UP, Vector3.xAxis)
			link.beam.FaceCamera = true
			link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
			-- it gives a little as it lands, then draws together
			local w = wide * (1 + 0.14 * math.exp(-9 * math.max(0, t - D.Falls)) * (if fell >= 1 then 1 else 0)) * (1 - 0.45 * gone)
			link.beam.Width0, link.beam.Width1 = w, w
			link.beam.TextureLength = (top - math.min(low, top - 0.1)) / D.Picture
			link.beam:SetTextureOffset((seed - t * D.Runs / D.Picture) % 1)
			local a = 1 - (1 - D.Alpha) * (1 - gone) ^ 1.2
			link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, lerp(a, 1, 0.45)), NumberSequenceKeypoint.new(0.75, a), NumberSequenceKeypoint.new(1, a) })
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
	end)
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
				local at: CFrame
				if b.floats then
					local up = b.high * (1 - math.exp(-7 * t)) + 0.08 * math.sin(now * 4 + b.high * 9)
					-- all of them fall in the same instant
					if m.fallen then up = math.max(0, up * (1 - ((now - m.fallen) / 0.05))) elseif rests > 0 then up *= 1 - rests end
					local turn = if m.fallen then m.fallen - b.late else t
					at = b.home * CFrame.Angles(b.spin.X * turn, b.spin.Y * turn, b.spin.Z * turn)
					at += UP * up
				else
					local u = 1 - (1 - math.min(1, t / B.Rises)) ^ 2
					at = b.home + UP * (b.high - b.part.Size.Y * 2 * (1 - u))
				end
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

-- The last blow. A breath in which nothing weighs anything; then all of it at once.
local function fall(row: any, m: Mark, much: number)
	local S = row.Sky
	local q = kit.host.level()
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	local t0 = os.clock()
	if b then
		shades[m] = b
		kit.host.run({
			step = function(now: number): boolean
				local t = now - t0
				b.dark = much * smooth(t / S.Waits) * (1 - smooth((t - S.Waits - S.Falls - S.Stays) / 0.35))
				grade()
				return t < S.Waits + S.Falls + S.Stays + 0.4
			end,
			done = function()
				shades[m] = nil
				grade()
			end,
		})
	end
	float(row, m, row.Floats.Last[q], 4.2)
	after(S.Waits, function()
		column(row, m.foot, S, S.Wide)
		for i = 1, S.Caps[q] do
			after(S.Apart * (i - 1), function() front(row, m.foot, S.High * (if i == 1 then 1 else 0.6), S.Falls * (if i == 1 then 1 else 1.8), S.Wide * (if i == 1 then 1 else 0.9 - 0.03 * i), if i == 1 then 0 else 0.3 + 0.07 * i) end)
		end
	end)
	after(S.Waits + S.Falls, function()
		local now = os.clock()
		m.fallen, m.last = now, now
		m.want, m.sag = row.Crater.Size[4], row.Knees[4]
		tilt(row, m)
		ring(row, m, row.Ring.Size[4], row.Ring.Seconds[2])
		puffs(row, m, 9, 3.4, 1.5)
		help.touch("Press", m.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
		for i = 1, 4 do
			local way = around(i * 1.7) * 2
			waver(row, function(): Vector3? return m.foot + way + UP * (2 + 2.6 * i) end, 5.5, 0.55)
		end
	end)
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeForce.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and (m.over or m.fallen or ((root.Position - m.foot) * Vector3.new(1, 0, 1)).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
			local under, normal = help.groundUnder(root.Position, ignore)
			local made: Mark = { target = info.target, foot = under, normal = normal or UP, hits = 0, last = now, size = 0.2, want = 0.2, fallen = nil, over = false, bent = 0, sag = 0, blocks = {} }
			m = made
			marks[info.target] = made
			press(row, made)
		end
		m.hits += 1
		m.last = now
		local n = math.min(3, m.hits)
		m.sag = row.Knees[n]
		if big then
			m.last = now + row.Sky.Waits
			fall(row, m, share(row, root.Position, info))
			return
		end
		local D = row.Drop
		m.want = row.Crater.Size[n]
		column(row, m.foot, D, D.Wide[n])
		for i = 1, D.Caps do front(row, m.foot, D.High * 0.7, D.Falls * i, D.Wide[n], 0.1) end
		after(D.Falls, function()
			ring(row, m, row.Ring.Size[n], row.Ring.Seconds[1])
			puffs(row, m, 2 + n, 1.4, 0.6 + 0.15 * n)
			float(row, m, row.Floats.Count[kit.host.level()], 1.6 + 0.6 * n)
		end)
		waver(row, function(): Vector3? return m.foot + UP * 6 end, D.Wide[n] * 1.1, 0.3)
	end,
}

function StrikeForce.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeForce.stats(): { marks: number, blocks: number }
	local n = 0
	for _ in marks do n += 1 end
	return { marks = n, blocks = out }
end

function StrikeForce.stop()
	table.clear(marks)
	if pool then pool:destroy() end
	pool, out = nil, 0
end

return StrikeForce
