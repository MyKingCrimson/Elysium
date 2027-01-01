--!strict
-- Purpose: the sea strike as a heavy one (client): water under pressure, shaped by the swing that carries it. A level cut carries a breaking wave on through them (breaker), a rising cut or a thrust opens a dead straight jet (main), the power move is a wave that is stopped dead and shoots straight up (wall).
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.seaHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is held or moved by the water, the body leans on this client only; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
type Mark = { target: Model, root: BasePart, hits: number, last: number, busy: number, over: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, aside = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.aside
local after, waver = StrikeHeavy.after, StrikeHeavy.waver
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeSea = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local swings: { [Model]: any } = setmetatable({}, { __mode = "k" }) :: any
local thrusts: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any -- where each blade points, to know a thrust from a cut

local WHITE = Color3.new(1, 1, 1)

-- Water is paint, not light: it goes dark with the night.
local function tint(): Color3
	return if kit.isNight() then WHITE:Lerp(Color3.new(), 0.45) else WHITE
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function some(a: number, b: number): number
	return lerp(a, b, math.random())
end

-- Calls beat(k) `count` times, evenly over `seconds`; k runs from 0 to 1. The first comes at once.
local function beats(count: number, seconds: number, beat: (k: number) -> ())
	local t0, done = os.clock(), 0
	kit.host.run({
		step = function(now: number): boolean
			while done < count and now - t0 >= seconds * done / count do
				beat(if count > 1 then done / (count - 1) else 0)
				done += 1
			end
			return done < count
		end,
		done = function() end,
	})
end

---------------------------------------------------------------------------
-- The body gives way before the water: it leans the way the water goes, at once, and comes back slowly
---------------------------------------------------------------------------
local function yield(m: Mark, way: Vector3, degrees: number, holds: number, sinks: number)
	local t0 = os.clock()
	m.busy = t0
	local own = m.root.CFrame
	local right, back = way:Dot(own.RightVector), -way:Dot(own.LookVector)
	local lean = { back * degrees, 0, -right * degrees }
	local head = { back * degrees * 0.7, 0, -right * degrees * 0.8 }
	kit.host.run({
		step = function(now: number): boolean
			if m.busy ~= t0 or not m.root:IsDescendantOf(workspace) then return false end
			local t = now - t0
			local w = math.min(1, t / 0.05) * (1 - smooth((t - holds) / 0.3))
			if t > holds + 0.3 then return false end
			StrikeHeavy.pull(m.target, "W", lean, w)
			StrikeHeavy.pull(m.target, "N", head, w)
			if sinks > 0 then StrikeHeavy.buckle(m.target, sinks * w) end
			return true
		end,
		done = function()
			if m.busy == t0 then StrikeHeavy.letGo(m.target) end
		end,
	})
end

---------------------------------------------------------------------------
-- Breaker: the wave the blade carries. The blade stops on them, the water does not.
---------------------------------------------------------------------------
local function breaker(row: any, m: Mark, n: number, cut: Vector3, away: Vector3)
	local B = row.Breaker
	local q = kit.host.level()
	-- never back at the one who strikes, whichever way the blade came
	local flat = cut * FLAT
	local way = unit((flat - away * math.min(0, flat:Dot(away))) * 0.92 + away * 0.45, away)
	local tilt = math.clamp(cut.Y, -0.5, 0.5)
	local middle = m.root.Position
	local high, size = B.High[n], B.Size[n]
	beats(B.Beats[q], B.Seconds, function(k: number)
		-- its front runs on beat by beat, and rises as it runs; what comes last is lower and torn
		local front = middle + way * lerp(B.From, B.Reach, k)
		local tall = high * (0.55 + 0.45 * math.sin(math.pi * math.min(1, 0.25 + k)))
		for i = 1, B.Each[q] do
			local h = (i - 0.5) / B.Each[q]
			local at = front + away * some(-0.35, 0.65) * B.Deep + UP * (B.Foot + tall * h + tilt * lerp(B.From, B.Reach, k))
			-- the top is thrown over: it goes faster and up, the foot is dragged along
			local dir = unit(way + UP * (B.Curl * (h * 2 - 0.55) + tilt * 0.5), way)
			kit.burst(row, { if h < 0.45 then "Foot" else "Rush" }, at, dir, Vector3.zero, 1, size * some(0.85, 1.15) * (1.1 - 0.25 * h))
		end
		if q >= 2 then kit.burst(row, { "Mist" }, front + UP * (tall * 0.6 + B.Foot), unit(way + UP * 0.4, way), way * 8, 1, size * 0.8) end
	end)
	yield(m, way, B.Lean[n], 0.12, 0)
end

---------------------------------------------------------------------------
-- Burst main: one jet, dead straight, on and off at once
---------------------------------------------------------------------------
local function main(row: any, m: Mark, cut: Vector3, away: Vector3, J: any, much: number)
	local q = kit.host.level()
	local way = unit(away + UP * math.clamp(cut.Y, 0, 1) * J.Up + cut * FLAT * 0.25, away)
	local links = {}
	for i, spec in J.Layers do
		if q >= spec.Level then links[i] = kit.takeLink(kit.image("SeaJet"), tint(), 0, spec.Z, 8) end
	end
	local t0 = os.clock()
	local lasts = J.Opens + J.Runs
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[m] = b end
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local gone = (t - lasts) / J.Shuts
			if gone >= 1 or not m.root:IsDescendantOf(workspace) then return false end
			local hit = m.root.Position
			local start = hit + way * J.From
			local open = math.min(1, (t + 1 / 60) / J.Opens)
			-- shut: its end flies after its head
			local p, e = start + way * (J.Long - J.From) * math.max(0, gone) ^ 0.8, start + way * (J.Long - J.From) * open
			local x = unit(e - p, way)
			for i, link in links do
				local spec = J.Layers[i]
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p, x, aside(x)), CFrame.fromMatrix(e, x, aside(x))
				link.beam.FaceCamera = true
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				-- under pressure its width shivers, its line never bends
				local wide = spec.Wide * (1.25 - 0.25 * math.min(1, t / 0.06)) * (1 + 0.05 * math.sin(now * 170 + i)) * (1 - 0.5 * math.max(0, gone))
				link.beam.Width0, link.beam.Width1 = wide * 0.55, wide * 1.5
				link.beam.TextureLength = math.max((e - p).Magnitude / J.Picture, 0.01)
				link.beam:SetTextureOffset((-J.Speed * t / J.Picture + i * 0.4) % 1)
				link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, math.max(spec.Alpha, 0.1)), NumberSequenceKeypoint.new(0.15, spec.Alpha), NumberSequenceKeypoint.new(0.5, lerp(spec.Alpha, 1, 0.15)), NumberSequenceKeypoint.new(1, 1) })
				link.beam.Enabled = true
			end
			if b then
				b.dark = much * smooth(t / 0.09) * (1 - smooth((t - 0.12) / lasts))
				grade()
			end
			return true
		end,
		done = function()
			local all = {}
			for _, link in links do table.insert(all, link) end
			kit.giveAll(all)
			if b then
				shades[m] = nil
				grade()
			end
		end,
	})
	local side = unit(way:Cross(UP), Vector3.xAxis)
	local over = side:Cross(way)
	local turn = math.random() * 6
	beats(J.Beats[q], lasts, function(k: number)
		if not m.root:IsDescendantOf(workspace) then return end
		local at = m.root.Position
		-- where it meets them it can only go sideways; the rest tears past them, out behind their back
		for i = 1, if k > (J.Parts or 1) then 0 elseif q >= 2 then 2 else 1 do
			local a = (k * 9 + i + math.random()) * math.pi
			local out = side * math.cos(a) + over * math.sin(a)
			kit.burst(row, { "Side" }, at - way * J.Side + out * J.Rim, unit(out * J.Turn + way, way), Vector3.zero, 1, some(0.8, 1.2))
		end
		-- drops along the whole of it, so that it is water and no ribbon
		if q >= 2 then
			local a = turn + k * 23
			kit.burst(row, { "Skin" }, at + way * some(J.From, 1) + (side * math.cos(a) + over * math.sin(a)) * 0.35, way, Vector3.zero, 1, some(0.8, 1.2))
		end
		local a = turn + k * 14
		kit.burst(row, if J.Out then J.Out elseif q >= 2 and k < 0.8 then { "Past", "Mist" } else { "Past" }, at + way * J.Past + (side * math.cos(a) + over * math.sin(a)) * 0.6, way, Vector3.zero, 1, some(0.85, 1.2) * (J.Torn or 1))
	end)
	yield(m, way, J.Lean, lasts, 0)
end

---------------------------------------------------------------------------
-- Wall: all of it stopped dead, and only one way left
---------------------------------------------------------------------------
local function wall(row: any, m: Mark, foot: Vector3, away: Vector3, much: number)
	local W = row.Wall
	local q = kit.host.level()
	local side = unit(away:Cross(UP), Vector3.xAxis)
	local base = foot + away * W.Behind
	local t0 = os.clock()
	local links = {}
	for i = 1, W.From[q] do links[i] = kit.takeLink(kit.image("SeaJet"), tint(), 0, -0.4 - 0.25 * i, 8) end
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[m] = b end
	local life = W.Up + W.Stands + W.Tears
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= life then return false end
			for i, link in links do
				local C = W.Columns[i]
				local late = t - 0.018 * (i - 1)
				if late < 0 then continue end
				-- up as if shot, slower and slower; then its foot leaves the ground and it tears from below
				local up = 1 - (1 - math.min(1, late / W.Up)) ^ 2
				local tear = math.clamp((late - W.Up - W.Stands) / W.Tears, 0, 1)
				local head, tail = C.High * (up + 0.12 * late / life), C.High * 0.85 * smooth(tear)
				local at = base + side * C.At
				local out = unit(UP + side * C.At * 0.05 + away * 0.08, UP)
				local p, e = at + out * tail, at + out * math.max(head, tail + 0.3)
				local n = unit(side, Vector3.xAxis)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p, out, unit(n - out * n:Dot(out), n)), CFrame.fromMatrix(e, out, unit(n - out * n:Dot(out), n))
				link.beam.FaceCamera = true
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				local wide = C.Wide * (1 + 0.5 * tear)
				link.beam.Width0, link.beam.Width1 = wide, wide * 0.6
				link.beam.TextureLength = (e - p).Magnitude / W.Picture
				link.beam:SetTextureOffset((-W.Speed * t * (1 - 0.45 * t / life) / W.Picture + i * 0.37) % 1)
				local clear = lerp(W.Alpha, 1, tear ^ 1.4)
				link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, lerp(clear, 1, math.min(1, tear * 3))), NumberSequenceKeypoint.new(0.2, clear), NumberSequenceKeypoint.new(0.6, clear), NumberSequenceKeypoint.new(1, 1) })
				link.beam.Enabled = true
			end
			if b then
				b.dark = much * smooth(t / 0.09) * (1 - smooth((t - 0.12) / (life - 0.12)))
				grade()
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if b then
				shades[m] = nil
				grade()
			end
		end,
	})
	beats(W.Beats[q], W.Seconds, function(k: number)
		for i = 1, W.Each[q] do
			-- the middle first and highest, its ends later and lower
			local s = ((i - 0.5) / W.Each[q] * 2 - 1) * (0.35 + 0.65 * math.min(1, k * 1.6)) + some(-0.12, 0.12)
			local tall = math.exp(-s * s * 1.9) * W.Tall
			local at = base + side * s * W.Half + away * some(-0.3, 0.3) + UP * (0.5 + 1.6 * tall * math.random())
			kit.burst(row, { if tall > 0.8 then "Peak" elseif tall > 0.45 then "Up" else "Low" }, at, unit(UP + side * s * 0.12 + away * some(-0.02, 0.12), UP), Vector3.zero, 1, lerp(W.Size[2], W.Size[1], tall / W.Tall) * some(0.75, 1.1))
		end
		if k < 0.6 then
			for _, s in { -1, 1 } do kit.burst(row, { "Side", "Mist" }, base + side * s * 1.4 + UP * 0.9, unit(side * s * 0.8 + away * 0.15 + UP, UP), Vector3.zero, 1, 1.2) end
		end
	end)
	waver(row, function(): Vector3? return base + UP * (3 + 22 * (os.clock() - t0)) end, 6, 0.4)
	yield(m, unit(away + UP * 0.3, away), W.Lean, 0.3, W.Sinks)
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeSea.element = {
	start = function(s: any)
		s.wide = 1
		s.flung, s.flown, s.fedAt = 0, 0, os.clock()
		swings[s.body] = s
		StrikeHeavy.band(s)
	end,
	-- water flies off the blade, more the faster it goes
	feed = function(s: any, at: Vector3, base: Vector3)
		local F = s.row.Fling
		local tips = s.tips
		local last = if tips then tips[#tips] else nil
		StrikeHeavy.feed(s, at, base)
		thrusts[s.body] = unit(at - base, UP)
		if not last or not s.velocity or s.halted then return end
		local step = at - last
		s.flown += step.Magnitude
		if s.flown < F.Every or s.flung >= F.Most[kit.host.level()] or s.velocity.Magnitude < F.Speed then return end
		s.flown = 0
		local out = unit(at - base, UP)
		local spot = at:Lerp(base, math.random() * 0.8)
		local own = kit.rootOf(s.body)
		if own and ((spot - own.Position) * FLAT).Magnitude < F.Clear then return end
		s.flung += 1
		kit.burst(s.row, { "Fling" }, spot, unit(unit(step, out) + out * 0.35, out), Vector3.zero, 1, some(0.7, 1.2))
	end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if not m or m.over then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, hits = 0, last = now, busy = 0, over = false }
			m = made
			marks[info.target] = made
			local function free()
				if os.clock() - made.last < row.Lasts then
					after(row.Lasts - (os.clock() - made.last), free)
					return
				end
				made.over = true
				if marks[made.target] == made then marks[made.target] = nil end
				kit.release(row)
			end
			after(row.Lasts, free)
		end
		m.hits += 1
		m.last = now
		-- the blade stops on them; its water does not hang in the air with it
		local swing = if info.attacker then swings[info.attacker] else nil
		if swing then swing.halted = true end
		local n = math.min(3, m.hits)
		local cut = StrikeHeavy.cutOf(info) or unit(away:Cross(UP), Vector3.xAxis)
		local points = if info.attacker then thrusts[info.attacker] else nil
		local thrust = points ~= nil and cut:Dot(points) > 0.8
		if big then
			local foot = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
			local much = share(row, root.Position, info)
			if row.Form == "point" then main(row, m, cut, away, row.Pierce, much) else wall(row, m, foot, away, much) end
			help.touch("Press", foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
			m.hits = 0
		elseif thrust or n == 3 or cut.Y > row.Rising then
			main(row, m, cut, away, row.Main, 0)
		else
			breaker(row, m, n, cut, away)
		end
	end,
}

function StrikeSea.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeSea.stats(): { waters: number }
	local n = 0
	for _ in marks do n += 1 end
	return { waters = n }
end

function StrikeSea.stop()
	table.clear(marks)
	table.clear(swings)
	table.clear(thrusts)
end

return StrikeSea
