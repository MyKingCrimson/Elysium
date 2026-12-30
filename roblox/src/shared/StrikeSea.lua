--!strict
-- Purpose: the sea strike as a heavy one (client): a weight. Every cut drags water along and leaves more of it standing round the one who is hit; before the power hit it all runs out, then one wave comes over the striker's shoulder, buries them, spreads and is drawn back.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.seaHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Mark = { target: Model, hits: number, last: number, foot: Vector3, normal: Vector3, want: number, pace: number, clear: number, over: boolean, spent: boolean, touch: any }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, between, unit, around = StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around
local onGround, after, cutOf, limbOf = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.cutOf, StrikeHeavy.limbOf

local StrikeSea = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

-- Water is paint, not light: it goes dark with the night.
local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

---------------------------------------------------------------------------
-- The water on the ground: one sheet and its foam edge, for the whole combo
---------------------------------------------------------------------------
local function lie(row: any, m: Mark)
	local G = row.Pool
	local size, last = 0.4, os.clock()
	local function grow(_: number): number?
		local now = os.clock()
		size += (m.want - size) * math.min(1, (now - last) * m.pace)
		last = now
		if m.over and (size < 0.35 or m.clear >= 1) then return nil end
		return size
	end
	onGround("SeaPool", dull(G.Tint, G.Night), 0, 1, 0, m.foot, m.normal, grow, function(_: number): number return lerp(G.Alpha, 1, m.clear) end)
	onGround("SeaFront", dull(G.Foam, G.NightFoam), 0, 1, 0.05, m.foot, m.normal, function(_: number): number?
		if m.over and (size < 0.35 or m.clear >= 1) then return nil end
		return size * 1.015
	end, function(_: number): number return lerp(0.05, 1, m.clear) end)
end

---------------------------------------------------------------------------
-- Thrown water
---------------------------------------------------------------------------
type Way = { Vector3 } -- the four points of a Bezier curve, as a Beam draws it

local function part(w: Way, from: number, to: number): Way
	local function at(t: number): Vector3
		local s = 1 - t
		return w[1] * (s * s * s) + w[2] * (3 * s * s * t) + w[3] * (3 * s * t * t) + w[4] * (t * t * t)
	end
	local function slope(t: number): Vector3
		local s = 1 - t
		return (w[2] - w[1]) * (3 * s * s) + (w[3] - w[2]) * (6 * s * t) + (w[4] - w[3]) * (3 * t * t)
	end
	local a, b, k = at(from), at(to), (to - from) / 3
	return { a, a + slope(from) * k, b - slope(to) * k, b }
end

local function draw(link: any, w: Way, wide0: number, wide1: number)
	local x0, x1 = w[2] - w[1], w[4] - w[3]
	local d0, d1 = unit(x0, UP), unit(x1, -UP)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(w[1], d0, StrikeHeavy.aside(d0)), CFrame.fromMatrix(w[4], d1, StrikeHeavy.aside(d1))
	link.beam.CurveSize0, link.beam.CurveSize1 = x0.Magnitude, x1.Magnitude
	link.beam.Width0, link.beam.Width1 = wide0, wide1
	link.beam.FaceCamera = true
	link.beam.Enabled = true
end

-- One rope of water: every piece of it flies its own arc and lands.
local function throw(row: any, m: Mark, at: Vector3, way: Vector3, size: number)
	local J = row.Jets
	local q = kit.host.level()
	local speed = way * between(J.Speed) * math.sqrt(size)
	local over = (speed * FLAT).Magnitude
	if over > J.Reach then speed = Vector3.new(speed.X * J.Reach / over, speed.Y, speed.Z * J.Reach / over) end -- it falls back into its own water
	local pull = -UP * J.Fall
	local function where(t: number): Vector3 return at + speed * t + pull * (t * t / 2) end
	-- until it is back on the ground
	local drop = (at - m.foot):Dot(m.normal)
	local lands = math.min(J.Lives, (speed.Y + math.sqrt(math.max(0, speed.Y * speed.Y + 2 * J.Fall * math.max(0, drop)))) / J.Fall)
	local long, wide, t0 = J.Long * lerp(0.8, 1.25, math.random()), between(J.Wide) * size, os.clock()
	local link = kit.takeLink(kit.image("SeaJet"), dull(J.Tint, J.Night), 0, 0.3, J.Segments[q])
	kit.host.run({
		step = function(now: number): boolean
			local head = now - t0
			local tail = math.max(0, head - long)
			if tail >= lands - 0.02 then return false end
			local from, to = where(tail), where(math.min(head, lands))
			local k = (math.min(head, lands) - tail) / 3
			if k < 0.004 then return true end
			local swell = math.min(1, 0.4 + head * 4) * (1 - 0.65 * tail / lands)
			draw(link, { from, from + (speed + pull * tail) * k, to - (speed + pull * math.min(head, lands)) * k, to }, wide * swell * 0.8, wide * swell)
			link.beam.Transparency = NumberSequence.new(math.clamp((tail / lands - 0.6) / 0.4, 0, 1))
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

-- A cut drives it out of the far side of them, as heavy as the water that is already there.
local function outBehind(row: any, m: Mark, info: HitInfo, root: BasePart, away: Vector3, along: Vector3, n: number)
	local J = row.Jets
	local count = J.Count[kit.host.level()] + n
	for i = 1, count do
		after(0.04 * (i - 1) / count, function()
			if not root:IsDescendantOf(workspace) then return end
			local side = 2 * (i - 0.5) / count - 1
			throw(row, m, root.Position + away * 0.8 + along * side * 0.6, unit(away + along * side * 0.8 + UP * lerp(0.35, 0.95, math.random()), away), J.Size[n] * lerp(0.75, 1.2, math.random()))
		end)
	end
	kit.burst(row, { "Drop" }, info.position, unit(away + UP * 0.6, UP), Vector3.zero, 0.5 + 0.35 * n, 1)
end

-- It runs off whoever stood in it.
local function drip(row: any, body: Model, seconds: number)
	local t0, next_ = os.clock(), 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t > seconds or not body:IsDescendantOf(workspace) then return false end
			if t >= next_ then
				next_ = t + lerp(row.Drip[1], row.Drip[2], t / seconds)
				local limb = limbOf(row, body)
				if limb then kit.burst(row, { "Run" }, limb.Position + around(math.random() * 6.3) * 0.6, -UP, Vector3.zero, 1, 1) end
			end
			return true
		end,
		done = function() end,
	})
end

---------------------------------------------------------------------------
-- The wave: one body of water that jumps out of the ground behind the striker and comes down on the other side of the victim
---------------------------------------------------------------------------
local function crash(row: any, m: Mark, at: Vector3, fall: Vector3)
	local C = row.Crash
	local q = kit.host.level()
	local turn = math.random() * 6
	for i = 1, C.Ring[q] do
		after(C.Late * math.random(), function()
			local out = around(turn + 2 * math.pi * i / C.Ring[q])
			local with = 0.65 + 0.35 * out:Dot(fall) -- most of it goes on the way the wave was going
			throw(row, m, at + out * lerp(0.3, 1.2, math.random()), unit(out * lerp(0.3, 0.75, math.random()) + fall * 0.2 + UP * lerp(0.8, 1.6, math.random()), UP), between(C.Size) * (0.7 + 0.5 * with))
		end)
	end
	kit.burst(row, { "Drop", "Mist" }, at + UP, UP, fall * 6, C.Drops, 1.4)
end

local function wave(row: any, m: Mark, info: HitInfo, root: BasePart, away: Vector3, along: Vector3)
	local W = row.Wave
	local q = kit.host.level()
	local from = if info.attacker then kit.rootOf(info.attacker) else nil
	local side = away:Cross(UP)
	if along:Dot(side) > 0 then side = -side end -- it comes from where the blade came from
	local start = ((if from then from.Position else root.Position - away * 4) + away * W.Root[1] + side * W.Root[2]) * FLAT
	local stop = (root.Position + away * W.Lip[1] - side * W.Lip[2]) * FLAT
	local foot0, foot1 = help.onSlope(m.foot, m.normal, start.X, start.Z), help.onSlope(m.foot, m.normal, stop.X, stop.Z)
	local lean = foot1 - foot0
	local way: Way = { foot0 - UP * 0.5, foot0 + UP * W.High[1] - lean * W.Lean[1], foot1 + UP * W.High[2] + lean * W.Lean[2], foot1 + UP * 0.3 }
	-- its hollow side is painted on the right of the picture: seen from the other side it needs the mirrored one
	local camera = workspace.CurrentCamera
	local flip = camera ~= nil and lean:Dot(camera.CFrame.RightVector) < 0
	local picture = if flip then "SeaWaveB" else "SeaWave"
	local tint = dull(W.Tint, W.Night)
	local layers = {}
	for _, spec in W.Layers do
		if q >= spec.From then
			table.insert(layers, { spec = spec, link = kit.takeLink(kit.image(if spec.Picture == "SeaWave" then picture else spec.Picture), tint:Lerp(Color3.new(), spec.Dark), 0, spec.Z, W.Segments[q]) })
		end
	end
	local t0 = os.clock()
	local down, sprayed = false, 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= W.Rise + W.Pours + 0.1 then return false end
			for _, layer in layers do
				local spec, link = layer.spec, layer.link
				local k = t - spec.Late
				-- it climbs quickly, hangs for a breath at the top and comes down with all its weight
				local u = math.clamp(k / W.Rise, 0, 1)
				local head = u + W.Hang * math.sin(2 * math.pi * u) / (2 * math.pi)
				local tail = smooth((k - W.Lets) / (W.Rise + W.Pours - W.Lets))
				if k <= 0.01 or tail >= 0.97 then
					link.beam.Enabled = false
					continue
				end
				local thick = math.min(1, 0.35 + 1.3 * u) * (1 - 0.72 * tail ^ 1.5) * spec.Wide
				local piece = part(way, math.min(tail, head - 0.02), math.max(head, 0.03))
				for i = 1, 4 do piece[i] += spec.Off * away end
				draw(link, piece, W.Wide[1] * thick, W.Wide[2] * thick)
				if spec.Runs then
					link.beam.TextureLength = 1 / spec.Tiles
					link.beam:SetTextureOffset((spec.Runs * t) % 1)
				end
				-- where it has let go of the ground it thins out instead of ending in a cut
				local clear = lerp(spec.Alpha, 1, math.max(0, (tail - 0.8) / 0.17))
				link.beam.Transparency = if tail > 0.01
					then NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, clear), NumberSequenceKeypoint.new(1, clear) })
					else NumberSequence.new(clear)
			end
			-- foam torn off its crest
			local u = math.clamp(t / W.Rise, 0, 1)
			if u > 0.35 and u < 1 and sprayed < W.Spray[q] * (u - 0.35) / 0.65 then
				sprayed += 1
				local tip = part(way, 0, math.clamp(u + W.Hang * math.sin(2 * math.pi * u) / (2 * math.pi), 0.05, 1))
				local go = unit(tip[4] - tip[3], UP)
				kit.burst(row, { "Drop" }, tip[4] + UP * 0.3, go, Vector3.zero, 0.35, 1.1)
			end
			if u >= 0.97 and not down then
				down = true
				m.want, m.pace = row.Pool.Flood, row.Pool.Rush
				m.touch = help.touch("Water", m.foot, { Direction = unit(lean * FLAT, away), Strength = row.Send.Strength, Length = row.Send.Length, Half = row.Send.Half, Seconds = row.Send.Seconds }) or m.touch
				crash(row, m, foot1 + UP * 0.2, unit(lean * FLAT, away))
				-- then it lets go of the ground and is drawn back to where it came from
				after(row.Pool.Stands, function() m.want, m.pace = 0, row.Pool.Ebb end)
				drip(row, info.target, row.Wet)
			end
			return true
		end,
		done = function()
			local links = {}
			for i, layer in layers do links[i] = layer.link end
			kit.giveAll(links)
			m.spent = true
		end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeSea.element = {
	start = function(s: any)
		s.shed = 0
		StrikeHeavy.band(s)
	end,
	feed = function(s: any, at: Vector3, base: Vector3)
		local _, far = StrikeHeavy.feed(s, at, base)
		-- drops fall off the water the blade drags
		if far > s.shed then
			s.shed = far + s.row.Shed[kit.host.level()]
			if far > 2 then kit.burst(s.row, { "Run" }, at, UP, Vector3.zero, 1, 1.2) end
		end
	end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and (m.spent or m.over or ((m.foot - foot) * FLAT).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, hits = 0, last = now, foot = foot, normal = normal, want = 0.4, pace = row.Pool.Runs, clear = 0, over = false, spent = false, touch = nil }
			m = made
			marks[info.target] = made
			lie(row, made)
			kit.host.run({
				step = function(t: number): boolean
					local left = made.last + row.Lasts - t
					made.clear = 1 - math.clamp(left / row.Sinks, 0, 1)
					if left < row.Sinks * 1.5 and not made.spent then made.want, made.pace = 0.2, row.Pool.Ebb end
					return left > 0
				end,
				done = function()
					made.over, made.clear = true, 1
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		local n = math.min(m.hits, 3)
		local _, along = cutOf(info)
		if big then
			outBehind(row, m, info, root, away, along, 1)
			-- the tide goes out first
			m.want, m.pace = row.Pool.Out, row.Pool.Ebb * 2.5
			after(row.Wave.Waits, function()
				if root:IsDescendantOf(workspace) then wave(row, m, info, root, away, along) end
			end)
		else
			m.want, m.pace = math.max(m.want, row.Pool.Size[n]), row.Pool.Runs
			outBehind(row, m, info, root, away, along, n)
			drip(row, info.target, 0.2 + 0.15 * n)
			m.touch = help.touch("Water", foot, { Direction = away, Strength = 0.3 + 0.15 * n, Length = 3 + n, Half = 1.2, Seconds = 0.4 }) or m.touch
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
end

return StrikeSea
