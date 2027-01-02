--!strict
-- Purpose: moves a sea animal from inside: its tail beats because it wants to go faster, it glides when it has speed, its body lies on the road it swam, limbs and threads follow late, its head turns to what it watches.
-- Dependencies: SeaAnimalWill (temper), SeaAnimalMoves (bones), SeaAnimal (the blow: turns, body). Pure numbers and CFrames, no instances.
-- Public: road(points, closed) -> Road; new(kind, seed, size) -> Life { step(self, road, now, dt, eye?, act?, blow?) -> (CFrame, { { number } }), tow(self, pace?, from?, at?) }; ahead(kind, seed, now) -> studs swum by the shared plan; air(kind, seed, now) -> 0..1 risen to breathe. A road may know the water over it: top(now) -> height of the surface, open = nothing between it and the sky.
--
-- Where an animal is comes from the clock alone, so everybody sees it at the same place. What it does on the way there is worked out:
-- speed and its change say how hard it must push (`drive`), and the push makes the beat.

local here = script.Parent :: any
local Will = require(here:WaitForChild("SeaAnimalWill")) :: any
local Moves = require(here:WaitForChild("SeaAnimalMoves")) :: any

local Living = {}
local TAU = 2 * math.pi
local X, Y, Z = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
local sin, cos, rad, deg, clamp, floor, exp, abs, min, max = math.sin, math.cos, math.rad, math.deg, math.clamp, math.floor, math.exp, math.abs, math.min, math.max
local EVERY = Will.Every

local function hash(n: number): number
	local v = sin(n * 127.1 + 311.7) * 43758.5453
	return v - floor(v)
end
-- a number that wanders between -1 and 1, about one change a unit of x; never repeats
local function wander(seed: number, x: number): number
	local i = floor(x)
	local f = x - i
	f = f * f * f * (f * (f * 6 - 15) + 10)
	local a, b = hash(seed + i * 1.37), hash(seed + (i + 1) * 1.37)
	return (a + (b - a) * f) * 2 - 1
end
local function soft(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

---------------------------------------------------------------------- the road

export type Road = { top: ((number) -> number)?, open: boolean?, n: number, long: number, closed: boolean, p: { Vector3 }, yaw: { number }, slope: { number } } -- one entry a stud; yaw unwound, in radians, + = to the left

function Living.road(points: { Vector3 }, closed: boolean): Road
	local count = #points
	local function of(i: number): Vector3
		if closed then
			return points[(i - 1) % count + 1]
		end
		return points[clamp(i, 1, count)]
	end
	local fine, far = {}, { 0 }
	for i = 1, if closed then count else count - 1 do
		local a, b, c, d = of(i - 1), of(i), of(i + 1), of(i + 2)
		for k = 0, 15 do
			local u = k / 16
			table.insert(fine, (b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u * u + (b * 3 - a - c * 3 + d) * u * u * u) * 0.5)
		end
	end
	table.insert(fine, of(if closed then 1 else count))
	for i = 2, #fine do
		far[i] = far[i - 1] + (fine[i] - fine[i - 1]).Magnitude
	end
	local long = far[#far]
	local n = max(8, floor(long + 0.5))
	local road: Road = { n = n, long = long, closed = closed, p = {}, yaw = {}, slope = {} }
	local at = 1
	for i = 0, n do
		local s = long * i / n
		while at < #far - 1 and far[at + 1] < s do
			at += 1
		end
		road.p[i + 1] = fine[at]:Lerp(fine[at + 1], clamp((s - far[at]) / max(far[at + 1] - far[at], 1e-6), 0, 1))
	end
	local last = 0
	for i = 1, n + 1 do
		local a = if i == 1 then (if closed then road.p[n] else road.p[1]) else road.p[i - 1]
		local b = if i == n + 1 then (if closed then road.p[2] else road.p[n + 1]) else road.p[i + 1]
		local way = b - a
		local yaw = math.atan2(-way.Z, way.X)
		if i > 1 then
			yaw += TAU * math.round((last - yaw) / TAU)
		end
		road.yaw[i], last = yaw, yaw
		road.slope[i] = math.atan2(way.Y, math.sqrt(way.X * way.X + way.Z * way.Z))
	end
	return road
end

-- heading and slope s studs along it
local function aim(road: Road, s: number): (number, number)
	local rounds = 0
	if road.closed then
		rounds = floor(s / road.long)
		s -= rounds * road.long
	else
		s = clamp(s, 0, road.long)
	end
	local x = s / road.long * road.n
	local i = min(floor(x), road.n - 1)
	local f = x - i
	local turn = rounds * (road.yaw[road.n + 1] - road.yaw[1])
	return road.yaw[i + 1] + (road.yaw[i + 2] - road.yaw[i + 1]) * f + turn, road.slope[i + 1] + (road.slope[i + 2] - road.slope[i + 1]) * f
end

local function spot(road: Road, s: number): Vector3
	local over = 0
	if road.closed then
		s %= road.long
	else
		over = s - clamp(s, 0, road.long)
		s -= over
	end
	local x = s / road.long * road.n
	local i = min(floor(x), road.n - 1)
	local p = road.p[i + 1]:Lerp(road.p[i + 2], x - i)
	return if over == 0 then p else p + (road.p[if over > 0 then road.n + 1 else 2] - road.p[if over > 0 then road.n else 1]).Unit * over
end

---------------------------------------------------------------------- the animal

-- studs swum since the clock began, the speed now, and how it changes
local function plan(kind: any, seed: number, now: number): (number, number, number)
	local s, v, a = kind.pace * now, kind.pace, 0
	for i, h in kind.hurry do
		local w = TAU / h[1]
		local x = w * now + seed * (1.7 + i)
		s -= kind.pace * h[2] / w * cos(x)
		v += kind.pace * h[2] * sin(x)
		a += kind.pace * h[2] * w * cos(x)
	end
	local r = kind.rest
	if r then -- the same way in the same time, but in starts: u runs from 0 to 1 while it goes
		local long, share = r[1], r[5]
		local x = now / long + hash(seed + 7)
		local n = floor(x)
		local still = r[2] + (r[3] - r[2]) * hash(n * 1.31 + seed)
		local gone, vel, acc = 0, 0, 0
		local u = (x - n - still) / (1 - still)
		if u > 0 then
			local k = r[4]
			local y = u ^ k
			local dy = k * y / u
			local d1 = 30 * y * y * (1 - y) * (1 - y)
			gone = y * y * y * (y * (y * 6 - 15) + 10)
			vel = d1 * dy
			acc = 60 * y * (1 - y) * (1 - 2 * y) * dy * dy + d1 * dy * (k - 1) / u
		end
		local own, rate = kind.pace * share, 1 / (long * (1 - still))
		s = s * (1 - share) + own * long * (n + gone - hash(seed + 7))
		v = v * (1 - share) + own * long * vel * rate
		a = a * (1 - share) + own * long * acc * rate * rate
	end
	return s, v, a
end

function Living.ahead(name: string, seed: number, now: number): number
	return (plan(Will.Kinds[name], seed, now))
end

type Spring = { x: number, v: number }
local function pull(q: Spring, to: number, w: number, z: number, dt: number): number
	q.v += dt * (w * w * (to - q.x) - 2 * z * w * q.v)
	q.x += dt * q.v
	return q.x
end

local Life = {}
Life.__index = Life

function Living.new(name: string, seed: number, size: number?): any
	local data = Moves[name]
	local self = setmetatable({
		name = name, kind = Will.Kinds[name], data = data, seed = seed, size = size or 1, reach = data.long * 0.35 * (size or 1),
		phase = hash(seed) * TAU, row = 0, rowing = 0, drive = 0.5, slide = 0, last = nil :: number?,
		look = { { x = 0, v = 0 }, { x = 0, v = 0 } }, neck = { { x = 0, v = 0 }, { x = 0, v = 0 } }, fright = -100, flee = { x = 0, v = 0 }, near = math.huge, lean = { x = 0, v = 0 },
		struck = {} :: { [string]: boolean }, push = 0, ground = nil :: number?, tall = nil :: number?, steps = 0, gait = 0, fins = 0, twitch = 0, twitchAt = 0, sides = {}, loose = {} :: { [number]: { Spring } }, limb = {} :: { [string]: Spring },
		back = name == "kraken", -- mantle first
		out = {} :: { { number } }, far = {} :: { [string]: { number } },
	}, Life)
	for i = 1, #data.names do
		self.out[i] = { 0, 0, 0 }
	end
	-- the chains that strike, and all that carry them: they stand in a blow as the server knows them
	self.struck = {}
	local carries: { [number]: boolean } = {}
	for _, chain in self.kind.strikes do
		local bone = data.chains[chain][1] + data.chains[chain][2] - 1
		while bone > 0 do
			carries[bone] = true
			bone = data.parent[bone]
		end
	end
	for chain, span in data.chains do
		for k = 0, span[2] - 1 do
			self.struck[chain] = self.struck[chain] or carries[span[1] + k] == true
		end
	end
	-- how far each bone of the trunk lies from the root, in studs
	for _, chain in { "fore", "back" } do
		local span, far = data.chains[chain], {}
		for k = 0, span[2] - 1 do
			far[k + 1] = (data.joints[span[1] + k] * self.size).Magnitude
		end
		self.far[chain] = far
	end
	return self
end

-- On film it keeps another pace, and is at `from` studs of its road at second `at`. Without numbers: its own way again.
function Life.tow(self: any, pace: number?, from: number?, at: number?)
	self.towed = if pace and from and at then { share = pace / self.kind.pace, from = from, zero = (plan(self.kind, self.seed, at)) } else nil
end

function Life.get(self: any, key: string): number
	local q = self.limb[key]
	return if q then q.x else 0
end

function Life.limbOf(self: any, key: string, to: number, w: number, z: number, dt: number): number
	local q = self.limb[key]
	if not q then
		q = { x = to, v = 0 }
		self.limb[key] = q
	end
	return pull(q, to, w, z, dt)
end

-- How far it has come up to breathe: 0 on its road, 1 with its back out of the water. By the clock, the same for everybody.
function Living.air(name: string, seed: number, now: number): number
	local a = Will.Kinds[name].air
	if not a then
		return 0
	end
	local t = (now + hash(seed * 1.7) * a[1]) % a[1]
	return if t < a[2] then soft(t / a[2]) elseif t < a[2] + a[3] then 1 else 1 - soft((t - a[2] - a[3]) / a[2])
end

-- The height of its middle at s studs of the road: never out of the water when the tide falls, except to breathe.
function Life.height(self: any, road: Road, s: number, now: number): number
	local y, top = spot(road, s).Y, (road.top :: any)(now)
	local kind = self.kind
	local most = top - kind.high * self.size - EVERY.Under
	local low = if y < most - 15 then y else most - 3 * math.log(1 + exp((most - y) / 3))
	local up = if road.open then Living.air(self.name, self.seed, now) else 0
	return if up > 0 then low + (top - (kind.high - kind.air[4]) * self.size - low) * up else low
end

-- One small step of time. Everything that has weight is pulled here.
function Life.feel(self: any, road: Road, now: number, dt: number, eye: Vector3?, calm: number)
	local kind = self.kind
	local s, v, a = plan(kind, self.seed, now)
	-- it pushes against the water and for the speed it still wants; while it slows it does nothing
	local need = clamp((a / kind.pace * 1.5 + (v / kind.pace) ^ 2 * 0.55) * 0.9, 0, 1)
	local fear = clamp(1 - (now - self.fright) / (EVERY.Start * 3), 0, 1)
	need = max(need, fear)
	self.drive += (need - self.drive) * (1 - exp(-dt * (if need > self.drive then 3.2 else 1.5)))
	local beat = kind.body.beat
	local long = beat[2] + (beat[1] - beat[2]) * self.drive
	self.phase += dt * TAU / long * (1 + 0.14 * wander(self.seed + 3, now / (long * 1.3)))
	local away = if kind.dart then -kind.dart.back else EVERY.Flee
	pull(self.flee, if now - self.fright < EVERY.Start then away * self.size else 0, if now - self.fright < EVERY.Start then 5 else 0.7, 1, dt)
	local tow = self.towed
	if tow then
		s = tow.from + (s - tow.zero) * tow.share
	end
	self.at, self.speed = s + self.flee.x, v
	self.alive = if kind.rest then clamp(0.12 + v / kind.pace, 0, 1) else 1 -- lying still it only breathes
	-- strokes of the limbs come in rows; a new row begins when it needs speed, and every stroke begun is finished
	local st = kind.stroke
	if st and st.least then -- these never stop
		self.row += dt / (st.beat * (1.5 - 0.6 * self.drive))
		self.slide += ((1 - self.drive) - self.slide) * (1 - exp(-dt * 2.4))
	elseif st then
		if self.rowing > 0 or need > 0.52 then
			if self.rowing <= 0 then
				self.rowing = st.bout + floor(hash(self.seed + floor(now)) * 2)
			end
			local before = floor(self.row)
			self.row += dt / (st.beat * (1.25 - 0.35 * self.drive))
			if floor(self.row) > before then
				self.rowing -= 1
				if self.rowing <= 0 then
					if need > 0.52 then self.rowing = 1 else self.row = floor(self.row) end
				end
			end
		end
		self.slide += ((if self.rowing > 0 then 0 else 1) - self.slide) * (1 - exp(-dt * 2.4))
	else
		self.slide += ((1 - self.drive) - self.slide) * (1 - exp(-dt * 1.6))
	end
	-- what it watches
	local yaw = aim(road, self.at)
	local here_ = spot(road, self.at)
	local turn, dip = wander(self.seed + 11, now / 3.3) * 0.45, wander(self.seed + 17, now / 4.1) * 0.4
	local watched = false
	if eye then
		local to = eye - here_
		local away = to.Magnitude
		if away < EVERY.See and away > 1 then
			local h = math.atan2(-to.Z, to.X) - yaw - (if self.back then math.pi else 0)
			h = (h + math.pi) % TAU - math.pi
			if abs(h) < 1.9 and wander(self.seed + 23, now / 5.7) > -0.45 then -- it looks, looks away, looks again
				turn, dip, watched = clamp(h / rad(kind.look.turn * 1.6), -1, 1), clamp(-math.asin(clamp(to.Y / away, -1, 1)) / 0.9, -1, 1), true
			end
		end
		if kind.look.shy > 0 and away < kind.look.shy + self.reach and away < self.near - dt * 5 and now - self.fright > 6 and (self.due or math.huge) > EVERY.Steady then
			self.fright = now
		end
		self.near = away
	end
	local q = kind.look.quick * (if watched then 1.35 else 1)
	pull(self.look[1], turn * kind.look.turn * calm, q * 1.6, 0.75, dt)
	pull(self.look[2], dip * kind.look.dip * calm, q * 1.6, 0.75, dt)
	pull(self.neck[1], self.look[1].x, q, 0.85, dt)
	pull(self.neck[2], self.look[2].x, q, 0.85, dt)
	local ahead = aim(road, self.at + 5 * self.size)
	local behind = aim(road, self.at - 5 * self.size)
	local bend = clamp((ahead - behind) / 0.55, -1, 1) -- + = to the left
	self.bend = bend
	if kind.whip then -- a moment before a bend the tail swings out on its far side
		local next = clamp((aim(road, self.at + 20 * self.size) - aim(road, self.at + 9 * self.size)) / 0.6, -1, 1)
		self.coming = next
	end
	local seen = if watched and kind.look.lean then kind.look.lean * (if turn > 0 then 1 else -1) else 0
	pull(self.lean, seen - bend * kind.bank * clamp(v / kind.pace, 0.4, 1.3) + 0.25 * kind.bank * wander(self.seed + 29, now / 6), 1.9, 0.8, dt)
	if now > self.twitchAt then
		self.twitchAt = now + EVERY.Twitch[1] + (EVERY.Twitch[2] - EVERY.Twitch[1]) * hash(self.seed + now)
		self.twitch, self.twitchSide = now, if hash(now * 1.3) > 0.5 then "L" else "R"
	end
end

-- The bones and the place of the body. act = seconds into a blow: its own turns come on top, and the rest of the animal goes quiet.
function Life.step(self: any, road: Road, now: number, dt: number, eye: Vector3?, act: number?, blow: any?): (CFrame, { { number } })
	local kind, data, out = self.kind, self.data, self.out
	local quiet = if act then min(soft(act / 0.5), soft((3.4 - act) / 0.9)) else 0
	local calm, free = 1 - EVERY.Blow.Quiet * quiet, 1 - EVERY.Blow.Free * quiet -- of the limb that strikes; of all the rest, which goes on swimming
	-- how hard the blow throws the body forward, in lengths a second: the fins fold back and the threads trail
	self.push = if act and blow then clamp((blow.body(self.name, act + 0.03).X - blow.body(self.name, act - 0.03).X) / 0.06 / data.long, -0.5, 1) else 0
	if not self.last or now - self.last > 1.5 or now < self.last then
		self.last = now - 1.2 -- seen for the first time: a second lived unseen, so that nothing starts from rest
		dt = 1.2
	end
	dt = min(now - (self.last :: number), 1.5)
	local steps = max(1, math.ceil(dt * EVERY.Steps - 0.01))
	for i = 1, steps do
		local h = dt / steps
		local t = (self.last :: number) + h * i
		self:feel(road, t, h, eye, calm)
		self:hang(t, h, calm, free)
	end
	self.last = now
	for i = 1, #out do
		local o = out[i]
		o[1], o[2], o[3] = 0, 0, 0
	end
	local s, size = self.at, self.size
	local yaw, slope = aim(road, s)
	local head, tail = self.far.fore, self.far.back
	local lead = if self.back then -1 else 1 -- which way the nose points along the road

	-- the trunk lies on the road
	local function lie(chain: string, far: { number }, way: number)
		local first, n = data.chains[chain][1], data.chains[chain][2]
		local y0, s0 = yaw, slope
		for k = 1, n do
			local y1, s1 = aim(road, s + way * (far[k] + (far[k + 1] or far[k] * 1.25 + 1)) / 2)
			local b = out[first + k - 1]
			b[3] += deg(y1 - y0) * kind.stiff
			b[2] -= deg(s1 - s0) * kind.stiff * lead
			y0, s0 = y1, s1
		end
	end
	lie("back", tail, -lead)
	lie("fore", head, lead)

	-- the wave that drives it: born behind the head, grows to the tail
	local body = kind.body
	local first, n = data.chains.back[1], data.chains.back[2]
	local effort = (body.glide + (1 - body.glide) * self.drive) * self.alive
	local strength = effort * (0.05 + 0.95 * calm)
	local tailed = if self.struck.back then strength else effort * (0.05 + 0.95 * free)
	for k = 0, n - 1 do
		local u = k / max(1, n - 1)
		local w = self.phase - TAU * body.waves * u
		out[first + k][body.axis] += (body.root + (body.tip - body.root) * u * (0.45 + 0.55 * u)) * tailed * (sin(w) + 0.16 * sin(2 * w + 0.6))
	end
	local steer, whip = (kind.steer or 0) * self.bend, if kind.whip then self:get("whip") else 0
	local curl = if kind.dart then kind.dart.curl * self:get("curl") else 0
	if steer ~= 0 or whip ~= 0 or curl ~= 0 then
		for k = 0, n - 1 do
			local u = k / max(1, n - 1)
			out[first + k][3] += -steer * max(0, u - 0.5) * 2 + whip * u
			out[first + k][2] += curl
		end
	end
	if kind.folded then
		local o = kind.out
		local held = if act then 1 - min(clamp((act - o[1]) / (o[2] - o[1]), 0, 1) ^ 2, 1 - soft((act - o[3]) / (o[4] - o[3]))) else 1
		for name, by in kind.folded do
			for k, degrees in by do
				out[data.chains[name][1] + k - 1][2] += degrees * held
			end
		end
	end
	local f0, fn = data.chains.fore[1], data.chains.fore[2]
	for k = 0, fn - 1 do -- the head holds against it, and turns to what it watches: the last bones first, the neck after
		local u = (k + 1) / fn
		out[f0 + k][body.axis] += body.tip * 0.3 * kind.recoil * strength * sin(self.phase + 2.4 - 0.5 * k)
		out[f0 + k][3] += (self.neck[1].x * (1 - u) + self.look[1].x * u) / fn * 1.1
		out[f0 + k][2] += (self.neck[2].x * (1 - u) + self.look[2].x * u) / fn * 1.1
	end

	-- it walks: the spine bends towards the front foot that stands, the shoulder sinks on it, the tail swings the other way
	local sag, sink = 0, 0
	if kind.walk and self.gait > 0.01 then
		local g = self.gait
		local b0, bn = data.chains.back[1], data.chains.back[2]
		for k = 0, fn - 1 do
			out[f0 + k][3] += g * (if k < fn / 2 then 6 else -5) * cos(TAU * (self.steps - 0.55 - 0.03 * k))
		end
		for k = 0, bn - 1 do
			out[b0 + k][3] -= g * 5.5 * cos(TAU * (self.steps - 0.55 - 0.05 * k))
		end
		sag = -3.5 * g * cos(TAU * (self.steps - 0.55))
		sink = 0.16 * g * size * (1 + cos(2 * TAU * (self.steps - 0.22)))
	end

	-- limbs
	for name, span in data.chains do
		local q = self.sides[name]
		if q then
			for k = 1, span[2] do
				local b, r = out[span[1] + k - 1], q[k]
				b[1] += r[1]
				b[2] += r[2]
				b[3] += r[3]
			end
		end
	end
	if data.fold then
		for chain, held in data.fold do
			for k, degrees in held do
				out[data.chains[chain][1] + k - 1][2] += degrees
			end
		end
	end

	local heave = body.tip * 0.022 * strength * size
	local at = spot(road, s)
	if road.top then
		local y = self:height(road, s, now)
		if abs(y - at.Y) > 0.02 then
			local v = max(self.speed, 2)
			slope = math.atan((self:height(road, s + v * 0.5, now + 0.5) - y) / (v * 0.5))
			slope = clamp(slope, -0.7, 0.7)
			at = Vector3.new(at.X, y, at.Z)
		end
	end
	at -= Vector3.new(0, sink, 0)
	self.tall = at.Y
	local where = CFrame.new(at)
		* CFrame.fromAxisAngle(Y, yaw + (if self.back then math.pi else 0))
		* CFrame.fromAxisAngle(-Z, -slope * lead)
		* CFrame.fromAxisAngle(X, rad(self.lean.x * lead * calm + sag))
	if body.axis == 3 then
		where *= CFrame.new(0, 0, heave * sin(self.phase + 1.2)) * CFrame.fromAxisAngle(Y, rad(body.tip * 0.16 * strength * sin(self.phase + 2.9)))
	else
		where *= CFrame.new(0, heave * 1.6 * sin(self.phase + 1.2), 0) * CFrame.fromAxisAngle(-Z, rad(body.tip * 0.2 * strength * sin(self.phase + 2.9)))
	end
	if act and blow then
		blow.blow(self.name, act, out)
		local thrown = blow.body(self.name, act)
		where *= CFrame.new(thrown.Position * size) * thrown.Rotation
	end
	return where, out
end

-- Limbs, threads, breath: each bone is pulled to where the one before it was a moment ago, so a stroke runs out to the tip and the tip comes last.
function Life.hang(self: any, now: number, dt: number, calm: number, free: number)
	local kind, chains = self.kind, self.data.chains
	local function ease(name: string): number
		return if self.struck[name] then calm else free
	end
	local function hung(name: string, least: number): number -- what sways by itself keeps a share in a blow, but not on a limb that strikes
		return if self.struck[name] then calm else least + (1 - least) * free
	end
	local function bone(name: string, k: number): { number }
		local q = self.sides[name]
		if not q then
			q = {}
			for i = 1, chains[name][2] do
				q[i] = { 0, 0, 0 }
			end
			self.sides[name] = q
		end
		return q[k]
	end
	for name, q in self.sides do
		for _, b in q do
			b[1], b[2], b[3] = 0, 0, 0
		end
	end
	for i, h in kind.hold do
		local axis, rest, glide, bend, sway, every = h[2], h[3], h[4], h[5], h[6], h[7]
		for c, name in h[1] do
			local side = if name:sub(-1) == "R" then -1 else 1
			local own = wander(self.seed + i * 5 + c * 3, now / every * 2)
			local flick = if self.twitchSide == name:sub(-1) and now - self.twitch < 0.45 then 9 * sin(math.pi * (now - self.twitch) / 0.45) else 0
			local to = (rest + glide * self.slide + bend * self.bend * side * (if axis == 1 then 1 else -1) + sway * own) * hung(name, 0.35) + flick
			if not self.struck[name] then
				to += glide * EVERY.Blow.Brace * self.push
			end
			for k = 1, chains[name][2] do
				local x = self:limbOf(name .. axis .. i .. k, to, 5.5 - k, 0.62, dt)
				bone(name, k)[axis] += x * (if k == 1 then 1 else 0.55)
				to = x
			end
		end
	end
	if kind.whip then
		local due = self.coming or 0
		self:limbOf("whip", if abs(due) > 0.45 and abs(self.bend) < 0.6 then -kind.whip * due else 0, 5, 0.45, dt)
	end
	if kind.dart then
		local f = now - self.fright
		self:limbOf("curl", if f < 0.16 then 1 elseif f < 0.3 then -0.3 elseif f < 0.46 then 0.8 else 0, 24, 0.7, dt)
	end
	local walk = kind.walk
	if walk then -- near the ground its legs come down and step: a foot that stands goes back as fast as the ground does, one that is lifted swings to the front
		local over = if self.ground and self.tall then (self.tall - self.ground) / self.size else math.huge
		local share = self:limbOf("walk", if over < walk.near then soft((walk.near - over) / 1.6) else 0, 3, 1, dt) * free
		self.gait = share
		local tilt = -(self.lean.x - 3.5 * share * cos(TAU * (self.steps - 0.55))) * 0.11 -- leaning, one side reaches further down than the other
		self.steps += self.speed * dt / (walk.stride * self.size) * 0.6
		if share > 0.01 then
			for _, foot in walk.feet do
				local u = (self.steps + foot[2]) % 1
				local stands = u < 0.6
				local lifted = if stands then 0 else walk.lift * sin(math.pi * (u - 0.6) / 0.4)
				local along = if stands then 1 - 2 * u / 0.6 else -cos(math.pi * (u - 0.6) / 0.4)
				local down = self:limbOf(foot[1] .. "down", clamp((foot[3] - over + tilt * (if foot[1]:sub(4) == "L" then 1 else -1)) / foot[4], -55, 12) + lifted, 13, 0.9, dt)
				-- the foot stays where it stands while the spine turns over it
				local held = (if foot[1]:sub(1, 3) == "arm" then -6 else 5.5) * cos(TAU * (self.steps - 0.55)) * (if foot[1]:sub(4) == "L" then 1 else -1)
				for k = 1, chains[foot[1]][2] do
					local b = bone(foot[1], k)
					b[1] *= 1 - share
					b[2] += share * (if k == 1 then down elseif k == 2 then -0.5 * lifted else -0.5 * lifted - (if stands then 20 * soft((u - 0.5) / 0.1) else 20 - 34 * soft((u - 0.6) / 0.32) + 14 * soft((u - 0.9) / 0.1))) -- the toes leave last and touch first
					b[3] += ((if k == 1 then held - foot[6] - walk.swing * foot[5] * along else 0) - b[3]) * share
				end
			end
		end
	end
	local st = kind.stroke
	if st then
		local low = st.low or 0
		for c, name in st.chains do
			local nbones = chains[name][2]
			local side = if name:sub(-1) == "R" then 1 else 0
			local going = max(st.least or 0, 1 - self.slide) * ease(name)
			for k = 1, nbones do
				local late = st.lag * (k - 1) / st.beat + (if side == 1 then 0.018 else 0)
				if st.kind == "oars" then
					local pair = tonumber(name:sub(4, 4)) or 0
					late += (4 - pair) * 0.15 + 0.07 * wander(self.seed + 60 + pair, now / 1.7) + 0.1 * self.bend * (if side == 1 then 1 else -1) -- from the last pair to the first, never quite in time; in a bend the two sides part
				elseif st.kind == "jet" then
					late += 0.035 * hash(c * 3.1)
				end
				local u = (self.row - late) % 1
				-- down in the first 40 parts of a hundred, back in the other 60
				local w = if u < 0.4 then cos(math.pi * u / 0.4) else -cos(math.pi * (u - 0.4) / 0.6)
				local b = bone(name, k)
				if st.kind == "wing" then
					local share = 0.55 + 0.45 * (k - 1) / max(1, nbones - 1)
					local tips = -st.tuck * (if k > 1 then 1 else -0.4)
					b[1] += self:limbOf(name .. "s" .. k, (st.up * share * w) * going + tips * (1 - going) * (1 + 0.5 * self.bend * (1 - 2 * side)) + 1.5 * wander(self.seed + k, now / 2.7), 9, 0.7, dt)
					b[2] += self:limbOf(name .. "t" .. k, -st.twist * cos(math.pi * 2 * (u - 0.2)) * going, 8, 0.7, dt)
				elseif st.kind == "row" then
					b[1] += self:limbOf(name .. "s" .. k, ((st.up * w - low) * (if k == 1 then 1 else 0.5)) * going - 9 * (1 - going) + 5 * self.bend * (1 - 2 * side), 11 - 2 * k, 0.66, dt)
					b[3] += self:limbOf(name .. "y" .. k, (10 - 20 * sin(TAU * (u - 0.05))) * going * (if k == 1 then 1 else 0.5) + st.tuck * (1 - going) * (if k == 1 then 1 else 0.25), 9 - 2 * k, 0.8, dt)
					b[2] += self:limbOf(name .. "t" .. k, st.twist * (if u < 0.4 then 1 else -0.6) * going, 9, 0.8, dt)
				elseif st.kind == "oars" then
					b[2] += self:limbOf(name .. "s" .. k, st.up * (0.86 + 0.24 * wander(self.seed + 70 + c, now / 2.3)) * w * going + st.tuck * (1 - going), 26, 0.75, dt)
				else -- jet: shut in a third of the time, open in the rest; at rest half open
					local shut = if u < 0.3 then soft(u / 0.3) else 1 - soft((u - 0.3) / 0.7)
					local share = if k <= 3 then 1 else 0.55
					b[2] += self:limbOf(name .. "s" .. k, (st.up * (0.45 - 1.15 * shut)) * share * going + st.up * 0.28 * share * (1 - going), 5.5, 0.75, dt)
				end
			end
		end
	end
	local loose = kind.loose
	if loose then
		for c, name in loose.chains do
			local side = if name:sub(-1) == "R" then -1 else 1
			local own = self.seed + c * 7.7
			local quick = 0.8 + 0.5 * hash(own)
			local curl = loose.curl * (0.7 + 0.6 * hash(own + 1))
			-- pulled by the bend, the lean and the change of speed of the body it hangs on
			local dy = curl * wander(own, now / loose.every * 2 * quick) - 9 * self.bend * side
			local dp = curl * wander(own + 40, now / loose.every * 2.3 * quick) + 6 * (self.drive - 0.5) - loose.curl * self.push
			for k = 1, chains[name][2] do
				local w = loose.soft * 2 * (1 - 0.07 * k)
				dy = self:limbOf(name .. "ly" .. k, dy, w, 0.5, dt)
				dp = self:limbOf(name .. "lp" .. k, dp, w, 0.5, dt)
				local b = bone(name, k)
				local share = 0.6 + 0.16 * k
				b[3] += dy * share * hung(name, 0.4)
				b[2] += dp * share * hung(name, 0.4)
			end
		end
	end
	if kind.ripple then -- a wave runs along the rays, quicker when it swims, never quite the same height
		self.fins += dt * (0.7 + 0.7 * self.drive)
		for i, r in kind.ripple do
			for k, name in r[1] do
				local high = r[3] * (0.72 + 0.28 * wander(self.seed + 80 + i + 0.35 * k, now / 2.9)) * (0.3 + 0.7 * free)
				bone(name, 1)[r[2]] += high * sin(TAU * (self.fins / r[4] - r[5] * (k - 1) + r[6]))
			end
		end
	end
	local br = kind.breath
	if br then
		local every = br.every * (1.15 - 0.45 * self.drive)
		self.air = (self.air or self.seed) + dt / every * (1 + 0.25 * wander(self.seed + 51, now / 7))
		local u = self.air % 1
		local function drawn(v: number): number
			return if v < 0.35 then soft(v / 0.35) else 1 - soft((v - 0.35) / 0.5)
		end
		local open = drawn(u)
		bone(br.chain, 1)[br.axis] += br.rest + br.open * open * ease(br.chain)
		for _, more in br.also or {} do
			for _, name in more[1] do
				bone(name, 1)[more[2]] += more[3] * drawn((u - more[4]) % 1) * (0.75 + 0.35 * self.drive) * ease(name)
			end
		end
	end
	if self.name == "caskbreaker" then -- each eye on its own stalk: they jump, and rest
		for c, name in { "eyeL", "eyeR" } do
			local n = floor(now / (0.9 + 0.5 * c) + hash(self.seed + c))
			local b = bone(name, 1)
			b[3] += self:limbOf(name .. "y", 30 * (hash(n * 3.3 + c * 17) - 0.5) * 1.7, 15, 0.7, dt)
			b[1] += self:limbOf(name .. "r", 22 * (hash(n * 5.1 + c * 29) - 0.5) * 1.5, 13, 0.7, dt)
		end
	end
end

return Living
