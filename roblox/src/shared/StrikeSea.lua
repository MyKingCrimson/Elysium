--!strict
-- Purpose: the sea strike as a heavy one (client): the pressure of the ocean. The blade turns into a whip of water that lags behind it; every hit is driven through them and out of their back; the last one winds round them, tightens like the deep, and gives way in all directions.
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

-- The jet itself where it leaves them: in as a needle, out as a cone of threads. Long and thin at first, then its tail runs out after its head.
local function lance(row: any, from: Vector3, way: Vector3, long: number, wide: number, late: number)
	local L = row.Lance
	after(late, function()
		local link = kit.takeLink(kit.image("SeaLance"), dull(L.Tint, L.Night), L.Emission, 0.4, 1)
		local t0 = os.clock()
		kit.host.run({
			step = function(now: number): boolean
				local t = now - t0
				local out = math.clamp((t - L.Shoots - L.Holds) / L.Ends, 0, 1)
				if out >= 1 then return false end
				local head = math.min(1, t / L.Shoots + 0.25) + 0.25 * out
				local tail = out ^ 1.4
				local drop = -UP * (2.4 * out * out)
				link.a0.WorldCFrame = CFrame.fromMatrix(from + way * long * tail + drop * tail, way, StrikeHeavy.aside(way))
				link.a1.WorldCFrame = CFrame.fromMatrix(from + way * long * head + drop, way, StrikeHeavy.aside(way))
				link.beam.FaceCamera = true
				local w = wide * (0.55 + 0.45 * math.min(1, t / 0.09) + 0.35 * out)
				link.beam.Width0, link.beam.Width1 = w, w
				link.beam.Transparency = NumberSequence.new(out ^ 3)
				link.beam.Enabled = true
				return true
			end,
			done = function() kit.giveAll({ link }) end,
		})
	end)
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
	-- the jet that went in at the front comes out here, a little apart along the cut
	local L = row.Lance
	local jets = math.min(L.Count[kit.host.level()], n)
	for i = 1, jets do
		local apart = if jets > 1 then 2 * (i - 1) / (jets - 1) - 1 else 0
		lance(row, root.Position + away * 0.3 + along * apart * 0.4 + UP * 0.3, unit(away + along * apart * L.Fan + UP * 0.06, away), L.Long[n], L.Wide * (0.7 + 0.15 * n), 0.02 * (i - 1))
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
-- The whip: from the hilt over the blade and on. Every point of it goes where the blade pointed a little earlier, the further out the later.
---------------------------------------------------------------------------
type Whip = { body: Model, hits: number, swing: any, ending: number? }
local whips: { [Model]: Whip } = setmetatable({}, { __mode = "k" }) :: any

local function lash(s: any)
	local row = s.row
	local W = row.Whip
	local body: Model = s.body
	local before = whips[body]
	if before then
		-- the water of the last cut is still on the blade: it goes on
		before.swing, before.ending = s, nil
		return
	end
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") or not kit.claim(W) then return end
	local own: Whip = { body = body, hits = 0, swing = s, ending = nil }
	whips[body] = own
	local joints = W.Joints[kit.host.level()]
	local links = {}
	for i = 1, joints do links[i] = kit.takeLink(kit.image("SeaWhip"), dull(W.Tint, W.Night), W.Emission, 0.35, 5) end
	local times: { number }, hilts: { Vector3 }, points: { Vector3 } = {}, {}, {}
	local t0, sprayed, sided = os.clock(), 0, nil :: Vector3?
	local reach, last = 0, os.clock()
	local function was(at: number): (Vector3, Vector3)
		local n = #times
		while n > 1 and times[n - 1] > at do n -= 1 end
		if n == 1 or at >= times[n] then return hilts[n], points[n] end
		local f = math.clamp((at - times[n - 1]) / math.max(times[n] - times[n - 1], 1e-4), 0, 1)
		return hilts[n - 1]:Lerp(hilts[n], f), points[n - 1]:Lerp(points[n], f)
	end
	kit.host.run({
		step = function(now: number): boolean
			if not tip:IsDescendantOf(workspace) then return false end
			if own.swing.done and not own.ending then own.ending = now end
			local over = if own.ending then now - own.ending - W.Stays else -1
			if over >= W.Ebbs then return false end
			table.insert(times, now)
			table.insert(hilts, base.WorldPosition:Lerp(tip.WorldPosition, -0.6)) -- the trail's inner point sits half way up the blade
			table.insert(points, tip.WorldPosition)
			while #times > 3 and times[2] < now - W.Late - 0.05 do
				table.remove(times, 1)
				table.remove(hilts, 1)
				table.remove(points, 1)
			end
			local steel = (tip.WorldPosition - base.WorldPosition).Magnitude * 1.6
			local grown = smooth((now - t0) / W.Grows)
			local lost = math.clamp(over / W.Ebbs, 0, 1)
			-- it shoots out with a cut, hangs short between two of them
			local cutting = not own.ending or now - own.ending < W.After
			local want = if cutting then W.Reach[math.min(#W.Reach, own.hits + 1)] else W.Rest * (1 - lost)
			reach += (want - reach) * (1 - math.exp(-(now - last) / (if cutting then W.Grows * 0.6 else W.Ebbs * 0.35)))
			last = now
			local at = {}
			local whole = steel + reach
			for i = 0, joints do
				local d = whole * i / joints
				local out = math.max(0, d - steel) / math.max(reach, 0.01)
				local a, b = was(now - W.Late * out ^ 1.2 * (if reach > 0.05 then 1 else 0))
				at[i + 1] = a + unit(b - a, UP) * d - UP * ((if cutting then 0.35 else 0.9) * out * out)
			end
			local camera = workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else UP * 1000
			local side: Vector3? = sided
			local frames = {}
			for i, p in at do
				local run = unit((at[i + 1] or p) - (at[i - 1] or p), UP)
				local over_ = unit(run:Cross(eye - p), StrikeHeavy.aside(run))
				if side and over_:Dot(side) < 0 then over_ = -over_ end
				if i == 1 then sided = over_ end
				side = over_
				frames[i] = CFrame.fromMatrix(p, run, over_)
			end
			local gone = 0
			for i, link in links do
				local long = (at[i + 1] - at[i]).Magnitude
				local u0, u1 = (i - 1) / joints, i / joints
				link.a0.WorldCFrame, link.a1.WorldCFrame = frames[i], frames[i + 1]
				link.beam.FaceCamera = false
				link.beam.CurveSize0, link.beam.CurveSize1 = long / 3, long / 3
				-- it throbs: pressure is never quite even
				local function wide(u: number): number return lerp(W.Wide[1], W.Wide[2], u ^ 0.8) * (0.4 + 0.6 * grown) * (1 + 0.10 * math.sin(now * 60 - u * 14)) * (1 - 0.6 * lost) end
				link.beam.Width0, link.beam.Width1 = wide(u0), wide(u1)
				link.beam.TextureLength = math.max(long / W.Picture, 0.01)
				link.beam:SetTextureOffset((gone / W.Picture - W.Runs * (now - t0) / W.Picture) % 1)
				gone += long
				-- at the hilt it comes out of the steel, at its end it is torn
				local function clear(u: number, p: Vector3): number
					return 1 - math.clamp(u / 0.06 + 0.25, 0, 1) * math.clamp((1 - u) / 0.05, 0, 1) * (1 - lost ^ 2) * math.clamp(((p - eye).Magnitude - W.Near[1]) / (W.Near[2] - W.Near[1]), 0, 1)
				end
				link.beam.Transparency = NumberSequence.new(clear(u0, at[i]), clear(u1, at[i + 1]))
				link.beam.Enabled = long > 0.02
			end
			if now - sprayed > W.Spray[kit.host.level()] and grown > 0.5 then
				sprayed = now
				local k = math.random(math.ceil(joints * 0.45), joints)
				kit.burst(row, { if over > 0 then "Run" else "Hiss" }, at[k], unit(at[k + 1] - at[k], UP), Vector3.zero, 1, 1.2)
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if whips[body] == own then whips[body] = nil end
			kit.release(W)
		end,
	})
end

---------------------------------------------------------------------------
-- The last hit: the whip and all the water on the ground wind round them, tighten, and give way
---------------------------------------------------------------------------
-- Half a turn of the coil round `middle`, from u towards v, climbing by `rise`.
local function bow(link: any, middle: Vector3, u: Vector3, v: Vector3, r: number, rise: Vector3, wide: number)
	local k = 4 / 3 * r
	local go, come = unit(v * math.pi * r + rise, v), unit(-v * math.pi * r + rise, -v)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(middle + u * r, go, unit(u:Cross(go), UP)), CFrame.fromMatrix(middle - u * r + rise, come, unit(u:Cross(come), UP))
	link.beam.CurveSize0, link.beam.CurveSize1 = k, k
	link.beam.Width0, link.beam.Width1 = wide, wide
	link.beam.FaceCamera = true
	link.beam.Enabled = true
end

local function burst(row: any, m: Mark, root: BasePart, away: Vector3)
	local B = row.Burst
	local q = kit.host.level()
	local middle = root.Position
	local count = B.Lances[q]
	local turn = math.random() * 6
	for i = 1, count do
		local out = around(turn + 2 * math.pi * (i + 0.35 * math.random()) / count)
		local with = out:Dot(away)
		if with < -0.75 then out = unit(out + StrikeHeavy.unit(away:Cross(UP), out) * 1.2, out) end -- never over the one who strikes
		lance(row, middle + out * 0.7 + UP * lerp(-1.2, 1, math.random()), unit(out + UP * lerp(-0.05, 0.75, math.random()), UP), lerp(B.Long[1], B.Long[2], math.random()) * (0.85 + 0.2 * with), row.Lance.Wide * lerp(0.9, 1.35, math.random()), B.Late * math.random())
	end
	for i = 1, B.Ropes[q] do
		after(B.Late * math.random(), function()
			local out = around(turn + 1 + 2 * math.pi * i / B.Ropes[q])
			throw(row, m, middle + out * 0.8 - UP * 0.6, unit(out * lerp(0.4, 0.9, math.random()) + away * 0.25 + UP * lerp(0.7, 1.5, math.random()), UP), between(B.Size))
		end)
	end
	kit.burst(row, { "Drop", "Mist" }, middle, UP, away * 5, B.Drops, 1.3)
end

local function press(row: any, m: Mark, info: HitInfo, root: BasePart, away: Vector3, along: Vector3, much: number)
	local P = row.Press
	local q = kit.host.level()
	local coils = P.Coils[q]
	local links = {}
	for i = 1, coils * 2 do links[i] = kit.takeLink(kit.image("SeaWhip"), dull(row.Whip.Tint, row.Whip.Night), row.Whip.Emission, if i % 2 == 0 then 0.9 else -0.9, P.Segments[q]) end
	local deep = if q >= 1 then kit.takeLink(kit.image("StrikeGlow"), P.Deep.Tint, 0, -0.5, 1) else nil
	for _, link in links do link.beam.Transparency = NumberSequence.new(0) end
	local spin = if along:Dot(away:Cross(UP)) > 0 then 1 else -1 -- the way the blade was going
	local shade = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if shade then StrikeHeavy.shades[m] = shade end
	local t0 = os.clock()
	local opened = false
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local ends = P.Winds + P.Tightens + P.Holds
			if not root:IsDescendantOf(workspace) or t > ends + 0.25 then return false end
			local after_ = math.max(0, t - ends)
			local tight = math.clamp((t - P.Winds * 0.5) / (P.Winds * 0.5 + P.Tightens), 0, 1)
			tight = tight * tight * (3 - 2 * tight)
			for i = 1, coils do
				local a, b = links[2 * i - 1], links[2 * i]
				local came = t - P.Winds * (i - 1) / coils
				if after_ > 0 or came <= 0 then
					a.beam.Enabled, b.beam.Enabled = false, false
					continue
				end
				local angle = spin * P.Turns * t * (1 + tight)
				local lean = unit(UP + around(1.3 + 2 * t) * lerp(0.3, 0.1, tight), UP)
				local u = around(angle)
				u = unit(u - lean * u:Dot(lean), u)
				local v = lean:Cross(u) * spin
				-- held at the end it still trembles, a hair tighter with every moment
				local r = lerp(P.From, P.To, tight) * (1 + 0.03 * math.sin(now * 90)) * (1 - 0.08 * math.clamp((t - P.Winds - P.Tightens) / P.Holds, 0, 1))
				local wide = lerp(P.Wide[1], P.Wide[2], tight) * math.min(1, came / 0.06)
				local step = P.Step * lerp(1.2, 0.95, tight)
				local middle = root.Position + away * (1.1 * (1 - tight)) + lean * (P.Low + step * (i - 1))
				bow(a, middle, u, v, r, lean * (step / 2), wide)
				bow(b, middle + lean * (step / 2), -u, -v, r, lean * (step / 2), wide)
				for k, link in { a, b } do
					link.beam.TextureLength = math.pi * r / row.Whip.Picture
					link.beam:SetTextureOffset((k * 0.5 - row.Whip.Runs * t / row.Whip.Picture) % 1)
				end
			end
			if deep then
				local D = P.Deep
				local far = lerp(D.Size[1], D.Size[2], tight) / 2
				local at = root.Position
				deep.a0.WorldCFrame, deep.a1.WorldCFrame = CFrame.fromMatrix(at + UP * far, -UP, Vector3.xAxis), CFrame.fromMatrix(at - UP * far, -UP, Vector3.xAxis)
				deep.beam.Width0, deep.beam.Width1 = far * 2, far * 2
				deep.beam.FaceCamera = true
				deep.beam.Transparency = NumberSequence.new(lerp(1, D.Alpha, smooth(t / P.Winds)))
				deep.beam.Enabled = after_ == 0
			end
			if shade then
				shade.dark = much * tight * (1 - smooth(after_ / 0.2))
				StrikeHeavy.grade()
			end
			if after_ > 0 and not opened then
				opened = true
				m.want, m.pace = row.Pool.Flood, row.Pool.Rush
				m.touch = help.touch("Water", m.foot, { Direction = away, Strength = row.Send.Strength, Length = row.Send.Length, Half = row.Send.Half, Seconds = row.Send.Seconds }) or m.touch
				burst(row, m, root, away)
				after(row.Pool.Stands, function() m.want, m.pace = 0, row.Pool.Ebb end)
				drip(row, info.target, row.Wet)
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if deep then kit.giveAll({ deep }) end
			if shade then
				StrikeHeavy.shades[m] = nil
				StrikeHeavy.grade()
			end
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
		lash(s)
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
		local whip = if info.attacker then whips[info.attacker] else nil
		if whip then whip.hits = n end
		local _, along = cutOf(info)
		if big then
			outBehind(row, m, info, root, away, along, 1)
			-- all the water there is goes into the coils first
			m.want, m.pace = row.Pool.Out, row.Pool.Ebb * 2.5
			local much = StrikeHeavy.share(row, m.foot, info)
			after(row.Press.Waits, function()
				if root:IsDescendantOf(workspace) then press(row, m, info, root, away, along, much) end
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
	table.clear(whips)
end

return StrikeSea
