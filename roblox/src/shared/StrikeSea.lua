--!strict
-- Purpose: the sea strike as a heavy one (client): the pressure of the ocean. The blade turns into a whip of water that lags behind it; every hit is driven through them and out of their back; the last one goes on behind them and tears the ground open, a wall of water on either side.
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

-- The jet that went in at the front comes out at the back, the same way it went in: one cone, longer and thicker with every hit.
local function outBehind(row: any, info: HitInfo, root: BasePart, away: Vector3, along: Vector3, n: number)
	local L = row.Lance
	local from, way = root.Position + away * 0.3 + UP * 0.3, unit(away + along * 0.12 + UP * 0.04, away)
	lance(row, from, way, L.Long[n], L.Wide * (0.7 + 0.15 * n), 0)
	if kit.host.level() >= 2 then lance(row, from, way, L.Long[n] * L.Second, L.Wide * L.Side * (0.7 + 0.15 * n), 0.03) end
	kit.burst(row, { "Drop" }, info.position + away * 1.2, way, Vector3.zero, 0.5 + 0.35 * n, 1)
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
-- The jet: out of the hilt, over the blade and on. Every point of it goes where the blade pointed a moment earlier, the further out the later, never by more than row.Whip.Late.
---------------------------------------------------------------------------
type Whip = { body: Model, hits: number, swing: any, ending: number?, struck: number }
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
	local own: Whip = { body = body, hits = 0, swing = s, ending = nil, struck = -1 }
	whips[body] = own
	local joints = W.Joints[kit.host.level()]
	local links, cores = {}, {}
	local C = W.Core
	for i = 1, joints do
		links[i] = kit.takeLink(kit.image("SeaWhip"), dull(W.Tint, W.Night), W.Emission, 0.35, 5)
		-- the water in the middle of it is pressed white
		if kit.host.level() >= C.From then cores[i] = kit.takeLink(kit.image("SeaLance"), dull(C.Tint, C.Night), C.Emission, 0.5, 5) end
	end
	local times: { number }, hilts: { Vector3 }, points: { Vector3 } = {}, {}, {}
	local t0, sprayed, sided, tail = os.clock(), 0, nil :: Vector3?, nil :: Vector3?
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
			-- the moment it strikes: it stands straight, thicker and longer, then gives again
			local hit = 1 - smooth((now - own.struck - W.Snap.Holds) / W.Snap.Ends)
			if hit > 0.01 then cutting = true end
			local want = if cutting then W.Reach[math.min(#W.Reach, own.hits + 1)] + W.Snap.Long * hit else W.Rest * (1 - lost)
			reach += (want - reach) * (1 - math.exp(-(now - last) / (if cutting then W.Grows * 0.6 else W.Ebbs * 0.3)))
			last = now
			local at = {}
			local whole = steel + reach
			for i = 0, joints do
				local d = whole * i / joints
				local out = math.max(0, d - steel) / math.max(reach, 0.01)
				local a, b = was(now - W.Late * out ^ 1.5 * (1 - hit) * math.min(1, reach / W.Reach[1]))
				at[i + 1] = a + unit(b - a, UP) * d
			end
			-- water does not bend at a corner: what leaves the steel is drawn into one curve
			local stiff = math.max(2, math.ceil(joints * steel / whole))
			for _ = 1, W.Smooth do
				local before_ = at[stiff]
				for i = stiff + 1, joints do
					local own_ = at[i]
					at[i] = own_ * 0.4 + (before_ + at[i + 1]) * 0.3
					before_ = own_
				end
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
				-- narrow where it leaves the steel, wider the further it gets; between two cuts only a skin of it lies on the blade
				local open = math.clamp(reach / W.Reach[1], 0, 1)
				local function wide(u: number): number return lerp(W.Wide[1], W.Wide[2], u) * (0.55 + 0.45 * open) * (0.4 + 0.6 * grown) * (1 + 0.05 * math.sin(now * 70 - u * 14)) * (1 + W.Snap.Wide * hit) * (1 - 0.6 * lost) end
				link.beam.Width0, link.beam.Width1 = wide(u0), wide(u1)
				link.beam.TextureLength = math.max(long / W.Picture, 0.01)
				link.beam:SetTextureOffset((gone / W.Picture - W.Runs * (now - t0) / W.Picture) % 1)
				gone += long
				-- at the hilt it comes out of the steel, at its end it is torn
				local function clear(u: number, p: Vector3): number
					return 1 - math.clamp(u / 0.06 + 0.25, 0, 1) * math.clamp((1 - u) / W.Tail, 0, 1) * (1 - lost ^ 2) * math.clamp(((p - eye).Magnitude - W.Near[1]) / (W.Near[2] - W.Near[1]), 0, 1)
				end
				link.beam.Transparency = NumberSequence.new(clear(u0, at[i]), clear(u1, at[i + 1]))
				link.beam.Enabled = long > 0.02
				local core = cores[i]
				if core then
					core.a0.WorldCFrame, core.a1.WorldCFrame = frames[i], frames[i + 1]
					core.beam.FaceCamera = false
					core.beam.CurveSize0, core.beam.CurveSize1 = long / 3, long / 3
					core.beam.Width0, core.beam.Width1 = wide(u0) * C.Wide, wide(u1) * C.Wide
					-- the picture is a jet from its root to its end: the whole whip is one
					core.beam.TextureLength = 0.6 / joints
					core.beam:SetTextureOffset(0.1 + 0.6 * u0)
					core.beam.Transparency = link.beam.Transparency
					core.beam.Enabled = long > 0.02
				end
			end
			-- drops are torn off its end only, the way its end is thrown, and only while it moves
			local loose = at[joints + 1]
			if tail and cutting and grown > 0.5 and now - sprayed > W.Spray[kit.host.level()] and (loose - tail).Magnitude > 0.25 then
				sprayed = now
				kit.burst(row, { "Hiss" }, at[joints], unit(unit(loose - tail, UP) + unit(loose - at[joints], UP) * 0.6, UP), Vector3.zero, 1, 1.2)
			end
			tail = loose
			return true
		end,
		done = function()
			kit.giveAll(links)
			for i = 1, joints do if cores[i] then kit.giveAll({ cores[i] }) end end
			if whips[body] == own then whips[body] = nil end
			kit.release(W)
		end,
	})
end

---------------------------------------------------------------------------
-- The last hit: the jet is not stopped by them. It cuts on through the ground behind them, and the water stands up on both sides of the cut.
---------------------------------------------------------------------------
local function furrow(row: any, m: Mark, from: Vector3, away: Vector3)
	local F = row.Furrow
	local q = kit.host.level()
	local side = UP:Cross(away)
	local count = F.Walls[q]
	local function ground(d: number): Vector3
		local at = m.foot + away * d
		return help.onSlope(m.foot, m.normal, at.X, at.Z)
	end
	-- the cut itself, white water that runs along the ground
	local link = kit.takeLink(kit.image("SeaLance"), dull(F.Tint, F.Night), 0, 0.12, 1)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local out = math.clamp((t - F.Runs - F.Holds) / F.Closes, 0, 1)
			if out >= 1 then return false end
			local a, b = ground(lerp(0.6, F.Long, out ^ 1.5)) + m.normal * 0.12, ground(lerp(1, F.Long, math.min(1, t / F.Runs))) + m.normal * 0.12
			local x = unit(b - a, away)
			local y = m.normal:Cross(x)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, x, y), CFrame.fromMatrix(b, x, y)
			link.beam.FaceCamera = false
			local wide = F.Wide * (1 - out ^ 2)
			link.beam.Width0, link.beam.Width1 = wide, wide
			link.beam.Transparency = NumberSequence.new(0)
			link.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
	for i = 1, count do
		local d = lerp(1.6, F.Long, (i - 0.5) / count)
		after(F.Runs * d / F.Long, function()
			for _, s in { -1, 1 } do
				local way = unit(side * (s * F.Lean) + away * 0.6 + UP, UP)
				lance(row, ground(d) + side * (s * 0.2) - UP * 0.3, way, lerp(F.High[2], F.High[1], d / F.Long) * between({ 0.92, 1.08 }), F.Thick, 0)
			end
			if i % 2 == 1 then kit.burst(row, { "Drop", "Mist" }, ground(d) + UP * 0.6, unit(UP + away * 0.6, UP), Vector3.zero, 0.5, 1) end
		end)
	end
	-- the jet between them and the ground
	lance(row, from, unit(away - UP * 0.1, away), F.Long, row.Lance.Wide * 1.5, 0)
end

-- Water that cannot give way: a ring of it stands square to the blow for a moment.
local function shock(row: any, at: Vector3, away: Vector3, size: number)
	local K = row.Shock
	onGround("SeaFront", dull(K.Tint, K.Night), 0, 1, 0.5, at, -away, function(t: number): number?
		return if t < K.Life then size * (0.2 + 0.8 * (1 - (1 - t / K.Life) ^ 3)) else nil
	end, function(t: number): number return lerp(K.Alpha, 1, (t / K.Life) ^ 1.6) end)
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeSea.element = {
	start = function(s: any)
		StrikeHeavy.band(s)
		lash(s)
	end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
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
		if whip then whip.hits, whip.struck = n, now end
		local _, along = cutOf(info)
		if big then
			m.spent = true
			outBehind(row, info, root, away, along, 3)
			shock(row, info.position + away * 0.9, away, row.Shock.Size[4])
			after(0.05, function() shock(row, info.position + away * 3, away, row.Shock.Size[4] * 0.6) end)
			furrow(row, m, root.Position + away * 0.3, away)
			m.want, m.pace = row.Pool.Flood, row.Pool.Rush
			m.touch = help.touch("Water", m.foot, { Direction = away, Strength = row.Send.Strength, Length = row.Send.Length, Half = row.Send.Half, Seconds = row.Send.Seconds }) or m.touch
			after(row.Pool.Stands, function() m.want, m.pace = 0, row.Pool.Ebb end)
			drip(row, info.target, row.Wet)
		else
			m.want, m.pace = math.max(m.want, row.Pool.Size[n]), row.Pool.Runs
			outBehind(row, info, root, away, along, n)
			shock(row, info.position + away * 0.9, away, row.Shock.Size[n])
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
