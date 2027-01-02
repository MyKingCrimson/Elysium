--!strict
-- Purpose: the nature strike as a heavy one (client): a storm of what grows where they fight. The blade comes apart into petals; every hit sends a river of them past the one who is hit and leaves more of them circling behind; the last one draws the storm shut round them and lets it go as one great river into the sky. Petals, leaves, needles, seeds or snow blossom: the place and the season choose (kindAt).
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.natureHeavy; GrassBiomes and WorldTime (both optional) for the place and the season; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), kindAt(position), stats(), stop(). Looks only: it holds nobody; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }
type Mark = { target: Model, root: BasePart, foot: Vector3, away: Vector3, row: any, hits: number, last: number, burst: number?, over: boolean, winds: number, alive: number }
type Shape = (t: number) -> (((k: number) -> Vector3)?, number, number, ((k: number) -> number)?) -- where it runs (k = 0 to 1 along it), its width, studs its petals have flown, how clear it is; nil = over

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit = StrikeHeavy.lerp, StrikeHeavy.unit
local cutOf = StrikeHeavy.cutOf

local StrikeNature = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local biomes: any, worldTime: any = nil, nil
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

-- Petals are lit by the world: darker at night, never black.
local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

---------------------------------------------------------------------------
-- What flies here: the grass knows the place, the calendar the season
---------------------------------------------------------------------------
local base: any = nil -- the row as it stands in StrikeComboData
local dressed: { [string]: any } = {} -- that row in the clothes of one kind, for one size of weapon

function StrikeNature.kindAt(position: Vector3): string
	local asked = workspace:GetAttribute("StrikeNature") -- to look at one of them (F2 menu, films)
	if type(asked) == "string" and base and base.Kinds[asked] then return asked end
	local place = "Meadow"
	if biomes then
		local mix = biomes.sample(position.X, position.Y, position.Z, nil)
		place = biomes.pick(mix, 0.5).Name
	end
	local where = base.Where[place] or base.Where.Meadow
	return where[if worldTime then worldTime.state().season else 1]
end

local function dress(row: any, name: string): any
	base = base or row
	local key = name .. (row.Fit or 1)
	local v = dressed[key]
	if v then return v end
	local K = base.Kinds[name]
	v = table.clone(row)
	v.Kind, v.Stream, v.Tints = name, "Nature" .. K.Shape .. "Stream", K.Tints
	v.Wake = table.clone(row.Wake)
	v.Wake.Layers = {}
	for i, layer in row.Wake.Layers do
		local own = table.clone(layer)
		own.Picture, own.Tint = v.Stream, K.Tints[i]
		v.Wake.Layers[i] = own
	end
	v.Puffs, v.Of = {}, {}
	for puff, spec in base.Puffs do
		local own = table.clone(spec)
		own.Asset, own.Colors = "Nature" .. K.Shape, K.Tints
		own.Size = { spec.Size[1] * K.Big, spec.Size[2] * K.Big }
		own.Rise = spec.Rise * K.Falls
		v.Of[puff] = name .. puff -- its own name: emitters are kept by name
		v.Puffs[name .. puff] = own
	end
	dressed[key] = v
	return v
end

local function throw(v: any, puff: string, at: Vector3, way: Vector3, times: number)
	kit.burst(v, { v.Of[puff] }, at, way, Vector3.zero, times, 1)
end

---------------------------------------------------------------------------
-- A ribbon of wind full of petals, along any way that keeps changing. All of the storm is made of these.
---------------------------------------------------------------------------
local function ribbon(v: any, i: number, z: number, shape: Shape, done: (() -> ())?)
	local W = v.Wind
	local q = kit.host.level()
	local n = W.Parts[q]
	local links = {}
	local tint = dull(v.Tints[(i - 1) % #v.Tints + 1], v.Night)
	for k = 1, n do links[k] = kit.takeLink(kit.image(v.Stream), tint, W.Emission, z, W.Segments[q]) end
	local t0, start = os.clock(), math.random()
	kit.host.run({
		step = function(now: number): boolean
			local at, wide, flown, clear = shape(now - t0)
			if not at or not clear then return false end
			local e = 0.01
			local p0, v0 = at(0), (at(e) - at(0)) / e
			local gone = 0
			for k, link in links do
				local k1 = k / n
				local p1 = at(k1)
				local v1 = (at(k1 + e) - at(k1 - e)) / (2 * e)
				local x0, x1 = unit(v0, UP), unit(v1, UP)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p0, x0, StrikeHeavy.aside(x0)), CFrame.fromMatrix(p1, x1, StrikeHeavy.aside(x1))
				link.beam.CurveSize0, link.beam.CurveSize1 = v0.Magnitude / n / 3, v1.Magnitude / n / 3
				link.beam.FaceCamera = true
				link.beam.Width0, link.beam.Width1 = wide, wide
				local long = (v0.Magnitude + v1.Magnitude) / 2 / n / W.Picture
				link.beam.TextureLength = math.max(long, 0.02)
				link.beam:SetTextureOffset((start + gone - flown / W.Picture) % 1)
				gone += long
				link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, clear((k - 1) / n)), NumberSequenceKeypoint.new(0.5, clear((k - 0.5) / n)), NumberSequenceKeypoint.new(1, clear(k1)) })
				link.beam.Enabled = (p1 - p0).Magnitude > 0.05
				p0, v0 = p1, v1
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if done then done() end
		end,
	})
end

-- Petals come out of nothing and are lost again: both ends of a ribbon thin out.
local function ends(k: number, soft: number, calm: number): number
	return 1 - smooth(math.min(k, 1 - k) / soft) * (1 - calm)
end

---------------------------------------------------------------------------
-- The storm
---------------------------------------------------------------------------
-- What keeps circling whoever was hit: an arc behind them, open toward the one who strikes.
local function circle(v: any, m: Mark)
	local C = v.Circle
	if m.winds >= C.Most[kit.host.level()] then return end
	m.winds += 1
	m.alive += 1
	local i = m.winds
	local high, tilt, far, turn = C.High[i], C.Tilt[i], C.Far[i], math.random() * 6
	local dir = if i % 2 == 0 then -1 else 1 -- half of them fly the other way
	local flown, before, low = 0, 0, 0
	local side = m.away:Cross(UP)
	ribbon(v, i, 0.4 + 0.08 * i, function(t: number)
		local now = os.clock()
		-- the last blow draws the storm shut: tighter, faster, then it is let go
		local shut = if m.burst then math.clamp((now - m.burst) / v.Shut.Time, 0, 1) else 0
		local calm = math.clamp((now - m.last - v.Lasts) / C.Dies, 0, 1)
		if shut >= 1 or (calm >= 1 and not m.burst) or m.over then return nil, 0, 0, nil end
		flown += (t - before) * C.Speed * (1 + v.Shut.Faster * shut)
		-- between two strings it sinks and thins round their legs, so that whoever is held sees the weapon raised against them; the next hit throws it up again
		local rest = if m.burst then 0 else smooth((now - m.last - C.Rests) / 0.3)
		low += (rest - low) * math.min(1, (t - before) * (if rest > low then 8 else 18))
		before = t
		local came = smooth(t / C.Comes)
		local half = lerp(0.3, C.Half, came) * (1 + 0.15 * shut)
		local centre = m.root.Position * FLAT + UP * (m.foot.Y + lerp(lerp(high, 3, 0.6 * shut), C.Low + 0.3 * i, low) + 0.12 * math.sin(now * 2.1 + turn))
		local wide = far * lerp(1.25, 1, came) * lerp(1, v.Shut.Far, shut * shut) + 0.5 * calm
		return function(k: number): Vector3
			local a = (k * 2 - 1) * half * dir
			local r = wide + 0.16 * math.sin(a * 3 + now * 3 + turn)
			return centre + (m.away * math.cos(a) + side * math.sin(a)) * r + UP * (math.sin(a) * tilt * (1 - 0.4 * shut) * (1 - 0.7 * low) + 0.15 * math.sin(a * 2 - now * 2.6))
		end, C.Wide * (0.45 + 0.55 * came), flown, function(k: number): number return ends(k, 0.3, math.max(calm, C.Thin * low)) end
	end, function() m.alive -= 1 end)
end

-- A river of them that is gone as fast as it came: along a curve from `from`, past `by`, to `to`. Its tail runs after its head.
local function river(v: any, i: number, from: Vector3, by: Vector3, to: Vector3, wide: number, lives: number, late: number, twist: number)
	local R = v.River
	local line = to - from
	local side = unit(line:Cross(UP), Vector3.xAxis)
	local up = unit(side:Cross(line), UP)
	local seed = math.random() * 6
	StrikeHeavy.after(late, function()
		ribbon(v, i, 0.5, function(t: number)
			local u = t / lives
			if u >= 1 then return nil, 0, 0, nil end
			local head, tail = 1 - (1 - math.min(1, u / R.Head)) ^ 2.2, smooth((u - R.Tail) / (1 - R.Tail)) * 0.85
			return function(k: number): Vector3
				local s = lerp(tail, head, k)
				local a = seed + s * R.Turns * 6.28
				-- it winds round its own way, more the further it gets
				return from * (1 - s) ^ 2 + by * (2 * s * (1 - s)) + to * (s * s) + (side * math.cos(a) + up * math.sin(a)) * (twist * s)
			end, wide * (0.6 + 0.6 * head), t * R.Speed, function(k: number): number return ends(k, 0.28, smooth((u - 0.7) / 0.3)) end
		end)
	end)
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeNature.element = {
	start = function(s: any)
		base = base or s.row
		local root = kit.rootOf(s.body)
		s.row = dress(s.row, StrikeNature.kindAt(if root then root.Position else Vector3.zero))
		StrikeHeavy.band(s)
	end,
	feed = function(s: any, at: Vector3, inner: Vector3)
		local before, along = StrikeHeavy.feed(s, at, inner)
		-- the edge comes apart: single petals stay in the air where it passed
		if before and s.row.Of and math.floor(along / s.row.Loose) > math.floor(before / s.row.Loose) then
			throw(s.row, "Loose", at:Lerp(inner, 0.3 * math.random()), UP, 1)
		end
	end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and (m.burst or m.over) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local foot = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
			base = base or row
			local made: Mark = { target = info.target, root = root, foot = foot, away = away, row = dress(row, StrikeNature.kindAt(root.Position)), hits = 0, last = now, burst = nil, over = false, winds = 0, alive = 0 }
			m = made
			marks[info.target] = made
			kit.host.run({
				step = function(t: number): boolean
					return made.root:IsDescendantOf(workspace) and (made.alive > 0 or t - made.last < 0.1)
				end,
				done = function()
					made.over = true
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		m.away = away
		local v = m.row
		local n = math.min(m.hits, 3)
		local _, along = cutOf(info)
		local R = v.River
		local side = unit(along * FLAT, away:Cross(UP))
		if not big then
			-- a river goes past them the way the blade went, and out behind; what it leaves goes on circling
			throw(v, "Petal", info.position, unit(away + along * 0.5 + UP * 0.35, UP), 0.6 + 0.25 * n)
			for i = 1, R.Count[1][q] do
				local s = if i % 2 == 1 then 1 else -1
				local start = info.position - side * (1.6 * s) - away * 0.4 + UP * (0.3 * s)
				river(v, i, start, info.position + side * (2.2 * s) + away * 1.5, root.Position + away * (R.Far[1] + n) + side * (s * -1.5) + UP * lerp(0.6, 3.4, i / 3), R.Wide[1], R.Lives[1], 0.03 * (i - 1), 0.9)
			end
			for _ = 1, v.Circle.PerHit[q] do circle(v, m) end
			help.touch("Bless", m.foot, { Size = 1.2 + 0.4 * n, Strength = 0.4, Seconds = 0.6 })
			return
		end
		m.burst = now
		throw(v, "Petal", info.position, unit(away + UP * 0.4, UP), 1)
		-- it shuts round them, whole for a breath, then all of it goes at once: away from the one who struck, and up
		while m.winds < v.Circle.Most[q] do circle(v, m) end
		local foot = m.foot
		StrikeHeavy.after(v.Shut.Time * 0.7, function()
			local middle = foot + UP * 2.6
			throw(v, "Storm", middle, unit(away * 0.9 + UP * 0.8, UP), 1)
			local across = away:Cross(UP)
			local count = R.Count[2][q]
			for i = 1, count do
				local f = if count > 1 then 2 * (i - 1) / (count - 1) - 1 else 0
				local to = foot + away * R.Far[2] * (1 - 0.18 * f * f) + across * (f * R.Fan) + UP * (R.High * (1 - 0.35 * math.abs(f)) + (i % 2) * 2.5)
				river(v, i, middle + across * (f * 0.8), foot + away * (R.Far[2] * 0.5) + across * (f * R.Fan * 0.35) + UP * 1.6, to, R.Wide[2], R.Lives[2], 0.025 * (i - 1), 1.5)
			end
		end)
		help.touch("Bless", foot, { Size = v.Send.Size, Strength = v.Send.Strength, Seconds = v.Send.Seconds })
	end,
}

function StrikeNature.install(lent: any, helpers: any)
	kit, help = lent, helpers
	local parent = script.Parent :: Instance
	local grass, clock = parent:FindFirstChild("GrassBiomes"), parent:FindFirstChild("WorldTime")
	biomes = if grass then require(grass) :: any else nil
	worldTime = if clock then require(clock) :: any else nil
end

function StrikeNature.stats(): { storms: number }
	local n = 0
	for _ in marks do n += 1 end
	return { storms = n }
end

function StrikeNature.stop()
	for _, m in marks do m.over = true end
	table.clear(marks)
end

return StrikeNature
