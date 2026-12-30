--!strict
-- Purpose: the holy strike as a heavy one (client): a judgement. Every cut stays round the one who is hit as a line of light; the last one closes them into rings, there is a held breath, then the light comes straight down and presses the rings into the ground.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.holyHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Ring = { links: { any }, u: Vector3, v: Vector3, tilt: number, born: number, spin: number }
type Mark = { target: Model, root: BasePart, rings: { Ring }, hits: number, last: number, foot: Vector3, normal: Vector3, away: Vector3, middle: Vector3, falls: number?, glow: number, gone: boolean, touch: any }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit = StrikeHeavy.lerp, StrikeHeavy.unit
local onGround, after, cutOf, limbOf, aside = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.cutOf, StrikeHeavy.limbOf, StrikeHeavy.aside
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeHoly = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- By day light is mostly paint (added light over a pale sky always ends white), by night it is light.
local function lit(pair: { number }): number
	return if kit.isNight() then pair[2] else pair[1]
end

---------------------------------------------------------------------------
-- The lines
---------------------------------------------------------------------------
-- One half of a ring round `middle`, from u towards v over `angle`.
local function bow(link: any, middle: Vector3, u: Vector3, v: Vector3, r: number, angle: number, wide: number, bright: number, clear: number)
	local a, b = middle + u * r, middle + (u * math.cos(angle) + v * math.sin(angle)) * r
	local out, back = v, v * math.cos(angle) - u * math.sin(angle)
	local k = 4 / 3 * math.tan(angle / 4) * r
	local n = u:Cross(v)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, out, n), CFrame.fromMatrix(b, back, n)
	link.beam.CurveSize0, link.beam.CurveSize1 = k, k
	link.beam.Width0, link.beam.Width1 = wide, wide
	link.beam.Brightness = bright
	link.beam.Transparency = NumberSequence.new(math.clamp(clear, 0, 1))
	link.beam.FaceCamera = true
	link.beam.Enabled = true
end

-- A cut that stays: it lies the way the blade went through them, on the side it came out of.
local function hang(row: any, m: Mark, along: Vector3)
	local L = row.Line
	if #m.rings >= L.Most then return end
	local side = m.away:Cross(UP)
	local tilt = math.atan2(along.Y, along:Dot(side))
	-- no two of them on top of each other
	for _ = 1, 3 do
		for _, other in m.rings do
			local gap = (tilt - other.tilt + math.pi / 2) % math.pi - math.pi / 2
			if math.abs(gap) < L.Apart then tilt = other.tilt + (if gap < 0 then -1 else 1) * L.Apart end
		end
	end
	local links = {}
	for i = 1, 2 do links[i] = kit.takeLink(kit.image("HolyLine"), L.Tint, lit(L.Emission), 0.4, L.Segments[kit.host.level()]) end
	table.insert(m.rings, { links = links, u = m.away, v = side * math.cos(tilt) + UP * math.sin(tilt), tilt = tilt, born = os.clock(), spin = if #m.rings % 2 == 0 then 1 else -1 })
end

local function moveRings(row: any, m: Mark, now: number)
	local L, D = row.Line, row.Doom
	local since = if m.falls then now - m.falls else -1
	for i, ring in m.rings do
		local t = now - ring.born
		local close = if since >= 0 then smooth(since / D.Closes) else 0
		local press = if since >= 0 then smooth((since - D.Waits) / D.Press) else 0
		local spread = math.max(0, since - D.Waits - D.Press * 0.6)
		-- it swings slowly while it hangs, runs round them while it closes, is pressed flat by the light and runs out over the ground
		local turn = ring.spin * (0.10 * t + 2.6 * close + 0.8 * spread)
		local n = ring.u:Cross(ring.v)
		if n.Y < 0 then n = -n end
		local flat = unit(n:Lerp(m.normal, press), UP)
		local u = unit(ring.u * math.cos(turn) + ring.v * math.sin(turn), UP)
		u = unit(u - flat * u:Dot(flat), aside(flat))
		local v = flat:Cross(u)
		local middle = m.middle:Lerp(m.foot + m.normal * (0.25 + 0.08 * i), press)
		local r = lerp(L.Radius, D.Radius + 0.25 * i, close) * (1 + 0.03 * math.sin(t * 5 + i)) + D.Out * (1 - math.exp(-3.2 * spread)) * (if i == 1 then 1.35 else 0.25 + 0.12 * i)
		local half = lerp(L.Half * smooth(t / L.Draws), math.pi * 0.985, close)
		local lasts = D.Lasts * (if i == 1 then 1 else 0.3 + 0.1 * i) -- one of them runs far, the others are used up near the light
		local wide = L.Wide * (1 + 0.8 * math.max(0, 1 - t / 0.16)) * (1 + 0.2 * close) * math.max(0, 1 - spread / lasts)
		local bright = lit(L.Bright) * (1 + 0.8 * math.max(0, 1 - t / 0.2) + 0.15 * close)
		local clear = lerp(0, L.Rests, math.min(1, t / 0.5)) * (1 - close) + math.max(0, spread / lasts - 0.5)
		if m.gone then clear = 1 end
		bow(ring.links[1], middle, u, v, r, half, wide, bright, clear)
		bow(ring.links[2], middle, u, -v, r, half, wide, bright, clear)
	end
end

---------------------------------------------------------------------------
-- The light from above
---------------------------------------------------------------------------
local function descend(row: any, m: Mark, info: HitInfo, much: number)
	local F = row.Fall
	local q = kit.host.level()
	local links = {}
	for i, spec in F.Layers do
		if q >= spec.From then links[i] = kit.takeLink(kit.image(spec.Picture), F.Tint, lit(spec.Emission), spec.Z, 1) end
	end
	local at = m.foot + m.away * F.Behind
	local t0 = os.clock() + F.Hush -- it goes dark first, softly
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[m] = b end
	local landed = false
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t > F.Drops + F.Stays + F.Leaves then return false end
			local down = math.clamp(t / F.Drops, 0, 1) ^ 2
			local out = math.max(0, (t - F.Drops - F.Stays) / F.Leaves)
			local swell = 1 + 0.35 * math.max(0, 1 - math.max(0, t - F.Drops) / 0.12)
			for i, link in links do
				local spec = F.Layers[i]
				local top = at + UP * F.High
				local low = top:Lerp(at, down)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(top, -UP, Vector3.xAxis), CFrame.fromMatrix(low - UP * 0.1, -UP, Vector3.xAxis)
				link.beam.FaceCamera = true
				link.beam.Brightness = lit(spec.Bright)
				-- it goes the way it came: narrower and narrower, never just clearer
				local wide = spec.Wide * swell * (1 - out) ^ 1.5
				link.beam.Width0, link.beam.Width1 = wide * 0.8, wide
				link.beam.Transparency = NumberSequence.new(lerp(spec.Alpha, 1, out * out))
				if spec.Runs then
					link.beam.TextureLength = 1 / spec.Tiles
					link.beam:SetTextureOffset((spec.Runs * t) % 1)
				end
				link.beam.Enabled = t > 0.01 and out < 0.98
			end
			if b then
				b.dark = much * smooth(t / F.Hush + 1) * (1 - out)
				grade()
			end
			if not landed and t >= F.Drops then
				landed = true
				local P = row.Pool
				onGround("HolyPool", P.Tint, lit(P.Emission), lit(P.Bright), 0.05, m.foot, m.normal, function(k: number): number?
					local over = k / P.Lasts
					return if over < 1 then P.Out * (1 - math.exp(-9 * k)) * (1 - 0.55 * smooth((over - 0.35) / 0.65)) else nil
				end, function(k: number): number return smooth((k / P.Lasts - 0.55) / 0.45) end)
				kit.shine(row, function(): Vector3? return if os.clock() - t0 < F.Drops + F.Stays then m.foot + UP * 4 else nil end, info.bright)
				kit.burst(row, { "Glint" }, m.foot + UP * 0.4, UP, Vector3.zero, 1.6, 1)
				m.touch = help.touch("Bless", m.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) or m.touch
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
	-- what it leaves on them rises again
	for i = 1, row.Rise.Count[q] do
		after(F.Hush + F.Drops + 0.1 + row.Rise.For * i / row.Rise.Count[q], function()
			local limb = limbOf(row, info.target)
			if limb then kit.burst(row, { "Mote" }, limb.Position, UP, Vector3.zero, 1, 1) end
		end)
	end
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeHoly.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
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
		local L, D, F = row.Line, row.Doom, row.Fall
		local m = marks[info.target]
		if m and (m.falls or m.gone or ((m.foot - foot) * FLAT).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, rings = {}, hits = 0, last = now, foot = foot, normal = normal, away = away, middle = root.Position + away * L.Behind, falls = nil, glow = 0, gone = false, touch = nil }
			m = made
			marks[info.target] = made
			local P = row.Pool
			onGround("HolyPool", P.Tint, lit(P.Emission), lit(P.Bright), 0.03, foot, normal, function(_: number): number?
				if made.gone or (made.falls and os.clock() - made.falls > D.Waits + F.Drops) then return nil end
				made.glow += (P.Size[math.min(3, made.hits)] - made.glow) * 0.18
				return math.max(0.1, made.glow)
			end, function(t: number): number return P.Alpha + 0.06 * math.sin(t * 6) end)
			kit.host.run({
				step = function(t: number): boolean
					local over = if made.falls then made.falls + D.Waits + D.Press + D.Lasts else made.last + row.Lasts
					if made.root:IsDescendantOf(workspace) and not made.falls then made.middle = made.middle:Lerp(made.root.Position + made.away * L.Behind, 0.25) end
					moveRings(row, made, t)
					return t < over
				end,
				done = function()
					made.gone = true
					for _, ring in made.rings do kit.giveAll(ring.links) end
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		local _, along = cutOf(info)
		hang(row, m, along)
		kit.burst(row, { "Glint" }, info.position, along, Vector3.zero, if big then 0.8 else 0.5, 1)
		if big then
			m.falls = now
			m.away = away
			local much = share(row, m.foot, info)
			after(D.Waits - F.Hush, function()
				if m.root:IsDescendantOf(workspace) then descend(row, m, info, much) end
			end)
		else
			m.touch = help.touch("Bless", foot, { Size = row.Send.Size * 0.4, Strength = 0.3, Seconds = 0.4 }) or m.touch
		end
	end,
}

function StrikeHoly.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeHoly.stats(): { judged: number }
	local n = 0
	for _ in marks do n += 1 end
	return { judged = n }
end

function StrikeHoly.stop()
	table.clear(marks)
end

return StrikeHoly
