--!strict
-- Purpose: the nature strike as a heavy one (client): a storm of petals. The blade's edge comes apart into them; every hit leaves more of them circling the one who is hit and a meadow in flower at their feet; the last one folds the storm into a bud round them that opens as one great blossom and flies apart.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.natureHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: it holds nobody; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Stream = { links: { any }, born: number, high: number, tilt: number, turn: number, far: number, flies: number? }
type Mark = { target: Model, root: BasePart, foot: Vector3, normal: Vector3, away: Vector3, hits: number, last: number, streams: { Stream }, size: number, want: number, burst: number?, over: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, between, unit = StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit
local onGround, after = StrikeHeavy.onGround, StrikeHeavy.after

local StrikeNature = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

-- Petals are lit by the world: darker at night, never black.
local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- A way round them, as an angle from straight behind them.
local function way(m: Mark, angle: number): Vector3
	return m.away * math.cos(angle) + m.away:Cross(UP) * math.sin(angle)
end

---------------------------------------------------------------------------
-- The wind: petals that keep circling whoever was hit. Each stream is an arc behind them, open toward the one who strikes; its petals fly along it.
---------------------------------------------------------------------------
local function blow(row: any, m: Mark)
	local W = row.Wind
	local q = kit.host.level()
	if #m.streams >= W.Most[q] then return end
	local n = #m.streams + 1
	local links = {}
	for i = 1, W.Parts[q] do links[i] = kit.takeLink(kit.image("NatureStream"), dull(WHITE, row.Night), W.Emission, 0.6 + 0.1 * n, W.Segments[q]) end
	table.insert(m.streams, { links = links, born = os.clock(), high = W.High[n], tilt = W.Tilt[n], turn = math.random(), far = W.Far[n] })
end

-- The blossom has flown apart: its petals go round and up behind them in a gale, then are lost in the air.
local function gale(row: any, m: Mark)
	local G = row.Gale
	local q = kit.host.level()
	for i = 1, G.Most[q] do
		local links = {}
		for k = 1, row.Wind.Parts[q] do links[k] = kit.takeLink(kit.image("NatureStream"), dull(WHITE, row.Night), row.Wind.Emission, 0.6 + 0.1 * i, row.Wind.Segments[q]) end
		table.insert(m.streams, { links = links, born = os.clock(), high = G.High[i], tilt = G.Tilt[i], turn = math.random(), far = G.Far[i], flies = i / G.Most[q] })
	end
end

local function drawStream(row: any, m: Mark, s: Stream, now: number): boolean
	local W = row.Wind
	local t = now - s.born
	-- the last blow draws the wind tight and lifts it; what has nothing left to turn round flies apart
	local G = row.Gale
	local fly = if s.flies then math.clamp(t / G.Lives, 0, 1) else 0
	local out = 1 - (1 - fly) ^ 2
	local pull = if m.burst and not s.flies then smooth((now - m.burst) / row.Bud.Shuts) else 0
	if pull >= 1 or fly >= 1 then return false end
	local calm = if s.flies then smooth((fly - 0.35) / 0.65) else math.clamp((now - m.last - row.Lasts) / W.Dies, 0, 1)
	if calm >= 1 then return false end
	local came = math.max(0.02, smooth(t / (if s.flies then G.Comes else W.Comes)))
	local n = #s.links
	local reach = W.Half * came
	local centre = (if s.flies then m.foot * FLAT else m.root.Position * FLAT) + UP * (m.foot.Y + s.high + out * G.Rises * (s.flies or 0) + pull * 1.2 + 0.12 * math.sin(now * 2.1 + s.turn * 6))
	local function at(angle: number): Vector3
		local far = s.far * (1 - 0.5 * pull) * (if s.flies then lerp(0.45, 1, out) else 1 + 0.5 * calm) + 0.18 * math.sin(angle * 3 + now * 3 + s.turn * 6)
		return centre + way(m, angle) * far + UP * (math.sin(angle) * s.tilt + 0.16 * math.sin(angle * 2 - now * 2.6))
	end
	local picture = if s.flies then G.Picture else W.Picture
	local long = 2 * reach * s.far
	local flow = (s.turn - now * (if s.flies then G.Speed else W.Speed) / picture) % 1
	for i, link in s.links do
		local a0, a1 = -reach + 2 * reach * (i - 1) / n, -reach + 2 * reach * i / n
		local p0, p1 = at(a0), at(a1)
		local e = 0.02
		local t0, t1 = (at(a0 + e) - at(a0 - e)) / (2 * e) * (a1 - a0) / 3, (at(a1 + e) - at(a1 - e)) / (2 * e) * (a1 - a0) / 3
		local x0, x1 = unit(t0, UP), unit(t1, UP)
		link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p0, x0, unit(UP - x0 * x0.Y, UP)), CFrame.fromMatrix(p1, x1, unit(UP - x1 * x1.Y, UP))
		link.beam.CurveSize0, link.beam.CurveSize1 = t0.Magnitude, t1.Magnitude
		link.beam.FaceCamera = true
		local wide = if s.flies then G.Wide * lerp(0.6, 1.15, out) else W.Wide * (0.4 + 0.6 * came) * (1 - 0.3 * pull)
		link.beam.Width0, link.beam.Width1 = wide, wide
		link.beam.TextureLength = long / n / picture
		link.beam:SetTextureOffset((flow + (i - 1) * long / n / picture) % 1)
		-- the ends of the arc: petals come out of nothing and are lost again
		local function clear(k: number): number
			return 1 - math.clamp(math.min(k, n - k) / n * 3.2, 0, 1) * (1 - calm)
		end
		link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, clear(i - 1)), NumberSequenceKeypoint.new(0.33, clear(i - 0.67)), NumberSequenceKeypoint.new(1, clear(i)) })
		link.beam.Enabled = true
	end
	return true
end

---------------------------------------------------------------------------
-- The great blossom: the wind folds into a bud round them, the bud opens, and every petal of it comes apart into small ones
---------------------------------------------------------------------------
type Leafy = { link: any, angle: number, long: number, wide: number, inner: boolean, late: number, torn: boolean }

local function blossom(row: any, m: Mark, foot: Vector3)
	local B = row.Bud
	local q = kit.host.level()
	local petals: { Leafy } = {}
	for ring = 1, 2 do
		local count = B.Petals[ring][q]
		for i = 1, count do
			local angle = ((i - 0.5 + (ring - 1) * 0.5) / count) * 2 * math.pi
			local front = 0.5 - 0.5 * math.cos(angle) -- 1 = toward the one who struck: those stay low, both fighters stay in sight
			local shade = 0.86 + 0.14 * math.cos(angle * 2 + ring)
			local tint = B.Tints[ring]
			local link = kit.takeLink(kit.image("NatureLotus"), dull(Color3.new(tint.R * shade, tint.G * shade, tint.B * shade), row.Night), B.Emission, 0.3 + 0.1 * ring, B.Segments[q])
			table.insert(petals, { link = link, angle = angle, long = B.Long[ring] * lerp(1, B.Front, front) * lerp(0.93, 1.07, math.random()), wide = B.Wide[ring], inner = ring == 2, late = 0.03 * math.random() + 0.02 * front, torn = false })
		end
	end
	local t0 = os.clock()
	local burst = false
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= B.Ends then return false end
			if not burst and t >= B.Breaks then
				burst = true
				local middle = foot + UP * 2.4
				gale(row, m)
				kit.burst(row, { "Storm" }, middle, unit(m.away * 0.7 + UP, UP), Vector3.zero, 1, 1)
				kit.burst(row, { "Leaf", "Whole" }, middle, unit(m.away + UP, UP), Vector3.zero, 1, 1)
			end
			for _, p in petals do
				local u = t - p.late
				local grown = smooth(u / B.Grows)
				local open = smooth((u - B.Holds) / B.Opens)
				open += 0.10 * math.sin(math.pi * math.clamp((u - B.Holds - B.Opens * 0.6) / (B.Opens * 1.2), 0, 1)) -- a little too far, then back
				local gone = math.clamp((t - B.Breaks) / (B.Ends - B.Breaks), 0, 1)
				if gone > 0 and not p.torn then
					p.torn = true
					p.link.beam.Texture = kit.image("NatureLotusTorn")
				end
				-- a petal is an arc: how far it leans out at its root and at its lip
				local lean0 = lerp(B.Shut[1], if p.inner then B.Open[1] * 0.75 else B.Open[1], open)
				local lean1 = lerp(B.Shut[2], if p.inner then B.Open[2] * 0.6 else B.Open[2], open) + 0.5 * gone
				local out = way(m, p.angle)
				local across = out:Cross(UP)
				local long = p.long * math.max(grown, 0.05) * (1 + 0.12 * gone)
				local function dir(a: number): Vector3 return out * math.sin(a) + UP * math.cos(a) end
				local bend = lean1 - lean0
				local root = foot + out * (0.55 + 0.9 * gone) - UP * 0.15 + UP * 0.9 * gone
				local tip = if math.abs(bend) < 1e-3 then root + dir(lean0) * long else root + (out * (math.cos(lean0) - math.cos(lean1)) + UP * (math.sin(lean1) - math.sin(lean0))) * (long / bend)
				local d0, d1 = dir(lean1), dir(lean0) -- the beam runs from the lip down to the root
				p.link.a0.WorldCFrame, p.link.a1.WorldCFrame = CFrame.fromMatrix(tip, -d0, across), CFrame.fromMatrix(root, -d1, across)
				local handle = long / 3 * (1 + bend * bend / 24)
				p.link.beam.CurveSize0, p.link.beam.CurveSize1 = handle, handle
				p.link.beam.FaceCamera = false
				local wide = p.wide * long * (0.75 + 0.25 * open)
				p.link.beam.Width0, p.link.beam.Width1 = wide, wide
				p.link.beam.TextureLength = 1
				p.link.beam:SetTextureOffset(0)
				p.link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, math.clamp(gone * 1.7, 0, 1)), NumberSequenceKeypoint.new(1, math.clamp(gone * 1.7 - 0.5, 0, 1)) }) -- the lip goes first
				p.link.beam.Enabled = grown > 0
			end
			return true
		end,
		done = function()
			for _, p in petals do kit.giveAll({ p.link }) end
		end,
	})
end

-- Flowers come up out of the grass round them, mostly behind.
local function sow(row: any, m: Mark, foot: Vector3, normal: Vector3, count: number, far: { number })
	local F = row.Flowers
	local first = math.random(#F.Kinds)
	for i = 1, count do
		local angle = ((i - 0.5) / count - 0.5) * F.Round + (math.random() - 0.5) * 0.5
		local kind = F.Kinds[(first + i) % #F.Kinds + 1]
		local size = lerp(0.75, 1.2, math.random())
		local out = way(m, angle) * between(far)
		local spot = help.onSlope(foot, normal, foot.X + out.X, foot.Z + out.Z)
		after(0.035 * (i - 1), function()
			kit.burst(row, { kind }, spot + UP * (row.Puffs[kind].Size[1] * size / 2 - 0.05), UP, Vector3.zero, 1, size)
		end)
	end
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeNature.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3)
		local row = s.row
		local before, along = StrikeHeavy.feed(s, at, base)
		-- the edge comes apart: single petals stay in the air where it passed
		if before and s.row.Loose and math.floor(along / row.Loose) > math.floor(before / row.Loose) then
			kit.burst(row, { "Loose" }, at:Lerp(base, 0.25 * math.random()), UP, Vector3.zero, 1, 1)
		end
	end,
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
		local M = row.Meadow
		local m = marks[info.target]
		if m and (m.burst or m.over or ((m.foot - foot) * FLAT).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, foot = foot, normal = normal, away = away, hits = 0, last = now, streams = {}, size = 0.2, want = 0.2, burst = nil, over = false }
			m = made
			marks[info.target] = made
			onGround("NatureMeadow", dull(WHITE, row.Night), 0, 1, 0.1, foot, normal, function(_: number): number?
				made.size += (made.want - made.size) * 0.16
				return if made.over and made.size < 0.3 then nil else made.size
			end, function(_: number): number return if made.size < 1 then 1 - made.size else 0 end)
			kit.host.run({
				step = function(t: number): boolean
					local alive = false
					for _, s in made.streams do
						if s.links[1] then
							if drawStream(row, made, s, t) then
								alive = true
							else
								kit.giveAll(s.links)
								s.links = {}
							end
						end
					end
					local ends = if made.burst then made.burst + M.Lives else made.last + row.Lasts
					if t > ends then made.want = 0 end
					return alive or made.size > 0.35 or t < ends
				end,
				done = function()
					made.over = true
					made.want = 0
					for _, s in made.streams do kit.giveAll(s.links) end
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		m.away = away
		local n = math.min(m.hits, 3)
		if not big then
			-- the cut lets petals out behind them; blossoms open on the wound; the ground answers
			m.want = math.max(m.want, M.Size[n])
			kit.burst(row, { "Petal", "Leaf" }, info.position, unit(away + UP * 0.45, UP), Vector3.zero, 0.6 + 0.25 * n, 1)
			for _ = 1, row.Flowers.Wound[q] do
				kit.burst(row, { "Bloom" }, info.position + away * 0.5 + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.3, UP, Vector3.zero, 1, lerp(0.7, 1.15, math.random()))
			end
			sow(row, m, foot, normal, row.Flowers.Count[n][q], row.Flowers.Far)
			blow(row, m)
			help.touch("Bless", foot, { Size = 1.2 + 0.4 * n, Strength = 0.4, Seconds = 0.6 })
			return
		end
		m.burst = now
		m.want = M.Size[4]
		kit.burst(row, { "Petal" }, info.position, unit(away + UP * 0.4, UP), Vector3.zero, 1, 1)
		after(row.Bud.Waits, function() blossom(row, m, foot) end)
		after(row.Bud.Waits + row.Bud.Holds, function() sow(row, m, foot, normal, row.Flowers.Count[4][q], row.Flowers.Out) end)
		help.touch("Bless", foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
	end,
}

function StrikeNature.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeNature.stats(): { meadows: number }
	local n = 0
	for _ in marks do n += 1 end
	return { meadows = n }
end

function StrikeNature.stop()
	table.clear(marks)
end

return StrikeNature
