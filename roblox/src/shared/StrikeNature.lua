--!strict
-- Purpose: the nature strike as a heavy one (client): growth. Every hit plants something under the one who is hit; the last one tears a thorn briar out of the ground that holds them, blooms, withers and goes back into the earth.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.natureHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: it holds nobody; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Path = (u: number) -> Vector3
type Vine = { path: Path, links: { any }, born: number, grows: number, wide: number, long: number, start: number, blooms: number?, dry: boolean }
type Mark = { target: Model, root: BasePart, foot: Vector3, normal: Vector3, away: Vector3, hits: number, last: number, vines: { Vine }, earth: number, wantEarth: number, burst: number?, over: boolean, touch: any }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, between, unit = StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit
local onGround, after, aside = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.aside

local StrikeNature = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

-- Wood and leaves are lit by the world: dark at night.
local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Fast out of the ground, a little too far, then it settles.
local function sprung(t: number): number
	if t >= 1 then return 1 end
	return 1 + 2.2 * (t - 1) ^ 3 + 1.2 * (t - 1) ^ 2
end

---------------------------------------------------------------------------
-- A vine: a path out of the ground, drawn as far as it has grown
---------------------------------------------------------------------------
-- An arm of the briar: out and up from the root, its end curls over.
local function arm(m: Mark, angle: number, high: number, far: number, curl: number): Path
	local out = m.away * math.cos(angle) + m.away:Cross(UP) * math.sin(angle)
	local side = out:Cross(UP)
	local lean, seed = (math.random() - 0.5) * 1.6, math.random() * 6
	local foot = m.foot - m.normal * 0.5
	return function(u: number): Vector3
		local rise = math.sin(math.min(1, u / 0.78) * math.pi / 2)
		local over = math.max(0, u - 0.55) / 0.45
		return foot + out * (0.9 + far * math.max(0, u) ^ 1.3 + curl * 0.35 * math.sin(over * math.pi))
			+ UP * (high * rise - curl * over * over)
			+ side * (lean * math.sin(u * 3.4) + 0.35 * math.sin(u * 7 + seed) * u)
	end
end

-- A tendril that has them: round and round, up to the chest.
local function coil(m: Mark, angle: number, high: number, turns: number, near: number): Path
	local out = m.away * math.cos(angle) + m.away:Cross(UP) * math.sin(angle)
	local across = out:Cross(UP)
	return function(u: number): Vector3
		local a = u * turns * 2 * math.pi
		local r = lerp(near * 1.35, near, math.min(1, u * 2)) * (1 - 0.25 * u)
		return m.foot + UP * (-0.4 + (high + 0.4) * math.max(0, u) ^ 0.9) + (out * math.cos(a) + across * math.sin(a)) * r
	end
end

local function drawVine(row: any, m: Mark, v: Vine, now: number): boolean
	local V = row.Vine
	local t = now - v.born
	if t < 0 then return true end
	local grown = sprung(t / v.grows)
	local dryAt = m.burst and m.burst + V.Lives
	local dying = if dryAt then math.max(0, now - dryAt) elseif m.over then 9 else 0
	local dry = smooth(dying / V.Dries)
	local back = smooth((dying - V.Dries * 0.7) / V.Sinks)
	if back >= 1 then return false end
	if dry >= 0.5 and not v.dry then
		-- the leaves let go: what is left is the bare stem
		v.dry = true
		for _, link in v.links do link.beam.Texture = kit.image("NatureDry") end
		kit.burst(row, { "Falling" }, v.path(0.6 * grown), UP, Vector3.zero, 1, 1)
	end
	local head = math.max(0.04, grown * (1 - back))
	local n = #v.links
	local tint = dull(WHITE:Lerp(V.Dead, dry * 0.7), V.Night)
	local s0 = v.start
	for i, link in v.links do
		local u0, u1 = head * (i - 1) / n, head * i / n
		local a, b = v.path(u0), v.path(u1)
		local e = 0.02
		local ta, tb = (v.path(u0 + e) - v.path(u0 - e)) / (2 * e) * (u1 - u0) / 3, (v.path(u1 + e) - v.path(u1 - e)) / (2 * e) * (u1 - u0) / 3
		local xa, xb = unit(ta, UP), unit(tb, UP)
		link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, xa, aside(xa)), CFrame.fromMatrix(b, xb, aside(xb))
		link.beam.CurveSize0, link.beam.CurveSize1 = ta.Magnitude, tb.Magnitude
		link.beam.FaceCamera = true
		-- thick at the root, thin at the growing end; it swells while it grows
		local function wide(u: number): number return v.wide * (1 - 0.35 * (u / head) ^ 2) * math.min(1, (head - u) * v.long / 2.2 + 0.03) * (1 - 0.3 * dry) end
		link.beam.Width0, link.beam.Width1 = wide(u0), wide(u1)
		local length = (u1 - u0) * v.long
		link.beam.TextureLength = math.max(0.05, length / V.Picture)
		link.beam:SetTextureOffset((s0 / V.Picture) % 1)
		s0 += length
		link.beam.Color = ColorSequence.new(tint)
		link.beam.Transparency = NumberSequence.new(0)
		link.beam.Enabled = true
	end
	-- a flower at its end
	if v.blooms and now >= v.blooms then
		v.blooms = nil
		kit.burst(row, { "Bloom" }, v.path(math.min(1, head) * 0.97), UP, Vector3.zero, 1, between(row.Bloom))
	end
	return true
end

local function plant(row: any, m: Mark, path: Path, wide: number, grows: number, late: number, blooms: number?)
	local V = row.Vine
	local long, last = 0, path(0)
	for i = 1, 12 do
		local p = path(i / 12)
		long += (p - last).Magnitude
		last = p
	end
	local links = {}
	for i = 1, V.Parts[kit.host.level()] do links[i] = kit.takeLink(kit.image("NatureVine"), dull(WHITE, V.Night), 0, 0.2, V.Segments[kit.host.level()]) end
	table.insert(m.vines, { path = path, links = links, born = os.clock() + late, grows = grows, wide = wide, long = long, start = math.random() * V.Picture, blooms = blooms and os.clock() + late + blooms, dry = false })
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeNature.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and (m.burst or m.over or ((m.foot - foot) * FLAT).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, foot = foot, normal = normal, away = away, hits = 0, last = now, vines = {}, earth = 0.2, wantEarth = 0.2, burst = nil, over = false, touch = nil }
			m = made
			marks[info.target] = made
			local E = row.Earth
			onGround("NatureEarth", dull(WHITE, E.Night), 0, 1, 0, foot, normal, function(_: number): number?
				made.earth += (made.wantEarth - made.earth) * 0.22
				return if made.over and made.earth < 0.3 then nil else made.earth
			end, function(_: number): number return if made.earth < 1 then 1 - made.earth else 0.04 end)
			kit.host.run({
				step = function(t: number): boolean
					if not made.burst and t - made.last > row.Lasts then made.burst = t - row.Vine.Lives end -- nothing came of it: it withers
					local alive = false
					for _, v in made.vines do
						if v.links[1] then
							if drawVine(row, made, v, t) then
								alive = true
							else
								kit.giveAll(v.links)
								v.links = {}
							end
						end
					end
					if not alive then made.wantEarth = 0.2 end
					return alive or made.earth > 0.35
				end,
				done = function()
					made.over = true
					made.wantEarth = 0
					for _, v in made.vines do kit.giveAll(v.links) end
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		m.away = away
		local n = math.min(m.hits, 3)
		kit.burst(row, { "Leaf" }, info.position, unit(away + UP * 0.5, UP), Vector3.zero, if big then 1.6 else 0.5 + 0.25 * n, 1)
		if not big then
			m.wantEarth = math.max(m.wantEarth, row.Earth.Size[n])
			local S = row.Sprout
			for i = 1, S.Count[q] do
				local angle = ((i - 0.5) / S.Count[q] - 0.5) * S.Spread + (n - 2) * 0.5 + (math.random() - 0.5) * 0.4
				plant(row, m, arm(m, angle, S.High[n] * lerp(0.8, 1.2, math.random()), S.Far * lerp(0.7, 1.3, math.random()), S.Curl), S.Wide * (0.8 + 0.2 * n), S.Grows, 0.05 * (i - 1), nil)
			end
			kit.burst(row, { "Soil" }, foot + UP * 0.2, UP, Vector3.zero, 0.5, 0.7)
			m.touch = help.touch("Bless", foot, { Size = 1.2 + 0.4 * n, Strength = 0.4, Seconds = 0.6 }) or m.touch
			return
		end
		-- the ground gives way
		local B = row.Briar
		m.burst = now + B.Waits
		m.wantEarth = row.Earth.Out
		after(B.Waits, function() kit.burst(row, { "Soil" }, foot + UP * 0.3, UP, Vector3.zero, 2, 1.3) end)
		local count = B.Count[q]
		for i = 1, count do
			local angle = ((i - 0.5) / count - 0.5) * B.Spread + (math.random() - 0.5) * 0.35
			local tall = 1 - 0.45 * math.abs(angle) / (B.Spread / 2)
			plant(row, m, arm(m, angle, lerp(B.High[1], B.High[2], tall) * lerp(0.85, 1.12, math.random()), between(B.Far), between(B.Curl)), B.Wide * lerp(0.8, 1.15, tall), B.Grows * lerp(0.85, 1.2, math.random()), B.Waits + 0.12 * math.random(), B.Blooms + 0.3 * math.random())
		end
		for i = 1, B.Coils[q] do
			plant(row, m, coil(m, math.pi * i, B.Hold * lerp(0.8, 1.05, i / 2), 1.6, B.Near), B.Wide * 0.55, B.Grows * 1.3, B.Waits + 0.08 * i, nil)
		end
		m.touch = help.touch("Bless", foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) or m.touch
	end,
}

function StrikeNature.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeNature.stats(): { briars: number }
	local n = 0
	for _ in marks do n += 1 end
	return { briars = n }
end

function StrikeNature.stop()
	table.clear(marks)
end

return StrikeNature
