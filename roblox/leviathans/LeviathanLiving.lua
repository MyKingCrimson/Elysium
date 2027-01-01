--!strict
-- Purpose: Lotan alive. Her body is moved live, never played from a film: the neck hangs on muscles, the trunk swims the road the head swam, fins and feelers drag behind. Pure numbers, no instances; the server runs the same body for its hitboxes.
-- Dependencies: LeviathanRig<Who> (joints at rest).
-- Public: new(rig, seed, bare?) -> animal (calm = true: far away, arms and feelers rest) with :stage(name, t), :windup(id, x, z, seconds, t, ship's heading?, her beam?), :step(t, x, z, yaw, speed, look?) -> show, :pose(out), :solids(out, core) -> capsules, :ready().
--
-- Lengths in studs, y above the still sea. Shapes are written in lengths of 30 studs: ahead, left, up, seen from where the neck leaves the water.
-- A bend is made by one will and reaches every joint at its own moment: eyes, head, neck, root, trunk. Nothing is a loop.

local create, dot, cross, magnitude, normalize = vector.create, vector.dot, vector.cross, vector.magnitude, vector.normalize
local sin, cos, exp, abs, min, max, clamp, floor, sqrt, pi = math.sin, math.cos, math.exp, math.abs, math.min, math.max, math.clamp, math.floor, math.sqrt, math.pi
type V = vector

export type Rig = { names: { string }, parent: { number }, rest: { { number } }, spine: { number }, arms: { number } }

local U = 30
local N = 16 -- joints of will in the neck
local CFG = {
	Step = 1 / 75, -- seconds a step of the muscles
	Body = 192, -- lengths
	Over = 15, -- the place the server tells is where her head hangs: so far ahead of the root, in lengths
	Root = { -3.5, 3 }, -- where the neck leaves the water, in the frame the shapes were drawn in
	-- seconds from the eyes to the root for a change of mind, and for the slow curl that never stops
	Mind = 1.7, Curl = 3.4,
	Rise = 7.5, Dive = 3.1,
	Muscle = 2.7, -- how hard she pulls herself to a pose, per second; the root is slower than the head
	Depth = 13, Hump = 27, Between = 56, -- the trunk behind: how deep, how high a back comes up, lengths between two backs
	Bend = 21, -- the tightest circle she can swim, its radius in lengths
	Ease = 4.5, -- seconds after a dive until the trunk lies wholly in its new line
	Swim = 15, -- lengths a second she can follow under water
	Stare = { 0.3, 2 }, -- seconds she holds a pose, head still, the rest of her alive
	Look = 0.75, Neck = 0.11, -- radians: how far her head runs ahead of her body in a turn; how far one joint may be turned against the next
}

-- the neck from the head down, as drawn for the approved films
local SHAPES: { [string]: { { number } } } = {
	tall = { { 15, -1, 33 }, { 10.5, -0.6, 36.6 }, { 4, 0, 37.5 }, { -4, 0.4, 33.5 }, { -9.5, 1, 25.5 }, { -10.5, 1.5, 16 }, { -6.5, 2, 6 }, { -3.5, 3, -4 } },
	loom = { { 20, -9, 27 }, { 14.5, -7, 31.5 }, { 7, -4.5, 34 }, { -1.5, -2, 32 }, { -8, 0.2, 25 }, { -9.5, 1.4, 15.5 }, { -6.2, 2, 6 }, { -3.5, 3, -4 } },
	over = { { 17, -15, 31 }, { 11.5, -11, 35 }, { 4, -6.5, 36 }, { -3.8, -2.6, 32.5 }, { -9, 0.2, 25 }, { -10, 1.4, 15.8 }, { -6.4, 2, 6 }, { -3.5, 3, -4 } },
	bow = { { 25, 3, 17 }, { 20.5, 2.5, 22.5 }, { 13.5, 2, 26.5 }, { 5, 1.6, 27 }, { -2.8, 1.6, 22.5 }, { -6.8, 1.8, 14.5 }, { -5.8, 2.2, 5.4 }, { -3.5, 3, -4 } }, -- comes down to look
	rear = { { 7, 5, 41 }, { 1.5, 4.5, 43 }, { -4.5, 3.6, 41 }, { -9.5, 2.8, 35 }, { -11.5, 2, 26.5 }, { -10, 1.6, 16.5 }, { -6.3, 2, 6 }, { -3.5, 3, -4 } }, -- as high as she can, looks far
	back = { { 6, 3, 34 }, { 0.5, 4.5, 38.5 }, { -7, 4.5, 38 }, { -12.5, 3, 32 }, { -13.5, 2, 24 }, { -10.5, 1.8, 15 }, { -6.5, 2, 5.6 }, { -3.5, 3, -4 } },
	-- the warning: farther back and higher than she ever stands, the neck in a tight S, held
	coil = { { 1, 3.5, 46.5 }, { -4.5, 5, 50 }, { -11.5, 5.5, 48.5 }, { -16.5, 4.6, 42.5 }, { -16, 3.2, 34 }, { -10.5, 2.2, 25.5 }, { -5.5, 1.8, 16 }, { -4.2, 2.2, 6 }, { -3.5, 3, -4 } },
	low = { { 24, 1, 9 }, { 19, 1.5, 14.5 }, { 12, 2, 18.5 }, { 4, 2, 19.5 }, { -3, 2, 16.5 }, { -6.5, 2.2, 10.5 }, { -5.6, 2.4, 3.6 }, { -3.5, 3, -4 } }, -- over the water, eye to eye with a ship
	hit = { { 33, -13, 2 }, { 28, -10.5, 12 }, { 20.5, -7.5, 20 }, { 11, -4, 23.5 }, { 1.5, -1, 21 }, { -4.5, 1, 14 }, { -5.5, 2, 5 }, { -3.5, 3, -4 } },
	under = { { 44, -14, -13 }, { 37, -13.5, -5.5 }, { 31, -11.5, 5 }, { 22.5, -8, 14.5 }, { 12, -4.2, 17.5 }, { 2.5, -0.8, 13.5 }, { -2.6, 1.6, 5.5 }, { -3.3, 3, -4 } },
	-- the other three blows: what the neck does meanwhile
	aside = { { 9.5, 13.5, 17 }, { 5, 13.5, 23 }, { -1.5, 12, 27 }, { -8.5, 9, 26 }, { -12.5, 6, 20 }, { -11, 4, 12.5 }, { -6.8, 3, 4.5 }, { -3.5, 3, -4 } }, -- leans away and sinks: her weight is going into the tail
	flung = { { -3, 13, 27 }, { -8, 13, 32 }, { -14, 11.5, 31.5 }, { -17, 8.5, 26.5 }, { -15.5, 5.5, 19.5 }, { -11, 4, 12 }, { -6.5, 3, 4.5 }, { -3.5, 3, -4 } },
	hang = { { 30, -6, 29 }, { 24.5, -5, 34 }, { 17, -3.5, 36.5 }, { 8, -1.5, 34.5 }, { 0.5, 0.4, 27.5 }, { -4, 1.8, 17.5 }, { -4.8, 2.4, 7 }, { -3.5, 3, -4 } }, -- over the ship, waiting
	haul = { { 11, -1.5, 33 }, { 6, -0.5, 38.5 }, { -1, 0.8, 40.5 }, { -8.5, 1.6, 37 }, { -13, 2, 29.5 }, { -12.5, 2.2, 20 }, { -7.5, 2.5, 8 }, { -3.5, 3, -4 } }, -- she pulls: the neck goes back as the rope shuts
	press = { { 31, -5, 18 }, { 27, -4.5, 24.5 }, { 20, -3.5, 29 }, { 11, -2, 29.5 }, { 2.5, 0, 24.5 }, { -3, 1.6, 16 }, { -4.6, 2.4, 6.4 }, { -3.5, 3, -4 } },
	call = { { 5.5, 2.5, 37.5 }, { 0.5, 2.6, 33 }, { -2, 2.7, 26.5 }, { -5.5, 2.7, 20.5 }, { -9, 2.6, 15 }, { -9.5, 2.6, 9 }, { -6.4, 2.8, 2 }, { -3.5, 3, -4 } }, -- chest out, her open mouth to the sky
	cast = { { 23, -4, 33 }, { 17.5, -3, 38.5 }, { 9.5, -1.8, 41 }, { 1.5, -0.4, 37 }, { -4, 1, 29 }, { -6, 2, 18.5 }, { -5.2, 2.5, 7 }, { -3.5, 3, -4 } },
	gone = { { 92, -4, -17 }, { 76, -8, -17 }, { 60, -11.5, -16 }, { 46, -13, -11 }, { 36, -12, -3 }, { 27, -9.4, 5 }, { 17, -5.6, 8.8 }, { 7, -1.6, 7 }, { 0.6, 1.4, 2 }, { -2.8, 3, -5 } },
}
-- a blow: when each shape is reached, in seconds from the blow
local STRIKE: { [string]: { { any } } } = {
	ram = { { -2.45, "back" }, { -1.72, "coil" }, { -0.76, "coil" }, { 0.03, "hit" }, { 0.88, "under" }, { 3.9, "gone" } },
}
-- The blows she gives standing. keys: as above, for the neck. over = when she is free again. Tail and coil: her backs go under first, and her hinder part
-- comes up at the ship; `first` = the joint of the spine from which it does (`back` = where the first arch begins). What lies between runs deep and unseen.
local ACT: { [string]: any } = {
	tail = { keys = { { -2.9, "aside" }, { -0.7, "aside" }, { 0.15, "flung" }, { 1.6, "back" }, { 4, "tall" } }, over = 5.4, first = 45 },
	coil = { keys = { { -3.1, "loom" }, { -1.2, "hang" }, { -0.45, "hang" }, { 0.25, "haul" }, { 3.1, "haul" }, { 3.6, "loom" }, { 5.6, "tall" } }, over = 7.8, first = 35, back = 37 },
	bolt = { keys = { { -1.15, "call" }, { -0.05, "call" }, { 0.3, "cast" }, { 1.3, "loom" }, { 3, "tall" } }, over = 3.2 },
}
local HIND = {
	Under = 1.5, Swap = 0.5, Deep = 32, -- seconds until her backs are gone, seconds for the way below, and how deep they lie then
	Tail = { Off = 19, Turn = -0.5, Foot = -6.5, Low = 50, Up = { -3.1, -1.45 }, Down = { 1, 2.2 } }, -- lengths from the ship to where it stands; radians off the line to her, so it stands in sight; its lowest joint
	Coil = { Half = 10.5, Wide = 7, Rail = { 106, 76 }, High = { 5.2, 0.7 }, Up = { -3.2, -1.5 }, Down = { 3.3, 4.7 } }, -- two arches beside the hull: half their length, how far from her keel while they wait, half her own thickness and a hand of water, where the first arch begins, and how much less at the end of the second: they stop at the planks, how high before and then
}
local LAND = { ahead = 33 - CFG.Root[1], left = -13 - CFG.Root[2] } -- where the head comes down, from the root
-- what she may choose next: shape, how often, tilt of the head in degrees, how long she may stare (0 to 1)
local MOODS = { { "loom", 3, 6, 1 }, { "over", 3, 16, 0.6 }, { "tall", 1.5, 8, 0.5 }, { "bow", 3, 20, 1 }, { "rear", 2.5, 5, 0.4 }, { "low", 2, 24, 0.8 }, { "back", 1.5, 12, 0.3 } }

---------------------------------------------------------------------- small helpers

local function soft(a: number, b: number, x: number): number
	local u = clamp((x - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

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

local function catmull(a: V, b: V, c: V, d: V, u: number): V
	local u2 = u * u
	local u3 = u2 * u
	return (b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u2 + (b * 3 - a - c * 3 + d) * u3) * 0.5
end

-- the drawn shapes, read again at N even places
local EVEN: { [string]: { V } } = {}
for name, list in SHAPES do
	local p = {}
	for _, q in list do
		table.insert(p, create(q[1] - CFG.Root[1], q[2] - CFG.Root[2], q[3]) * U)
	end
	local dense, len = { p[1] }, { 0 }
	for i = 1, #p - 1 do
		local a, d = p[i - 1] or p[i] * 2 - p[i + 1], p[i + 2] or p[i + 1] * 2 - p[i]
		for k = 1, 24 do
			local q = catmull(a, p[i], p[i + 1], d, k / 24)
			table.insert(len, len[#len] + magnitude(q - dense[#dense]))
			table.insert(dense, q)
		end
	end
	local out, at = {}, 1
	for i = 0, N - 1 do
		local s = len[#len] * i / (N - 1)
		while at < #len - 1 and len[at + 1] < s do
			at += 1
		end
		out[i + 1] = dense[at] + (dense[at + 1] - dense[at]) * clamp((s - len[at]) / max(len[at + 1] - len[at], 1e-6), 0, 1)
	end
	EVEN[name] = out
end

local UP = create(0, 1, 0)

local function pull(x: number, v: number, to: number, w: number, z: number, h: number, push: number): (number, number)
	v += h * (w * w * (to - x) - 2 * z * w * v + push)
	return x + h * v, v
end

---------------------------------------------------------------------- the animal

local Living = {}
Living.__index = Living

local STANDS = { measure = true, hunt = true, slack = true, carcass = true }

function Living.new(rig: Rig, seed: number, bare: boolean?): any
	local self = setmetatable({
		rig = rig, seed = seed % 997 * 7.13, bare = bare == true, now = nil :: number?, clock = 0,
		root = create(0, 0, 0), yaw = 0, vel = create(0, 0, 0), want = create(0, 0, 0), spot = create(0, 0, 0), calm = false, wantYaw = 0, look = nil :: V?,
		node = {} :: { V }, rate = {} :: { V }, aim = {} :: { V }, from = {} :: { V }, heading = {} :: { number },
		mode = "hidden", since = 0, -- slid = lengths of her own road the head has still to come
		pose_ = "tall", goal = EVEN.tall, tiltTo = 0, stare = 1, warn = 0, swing = 0, poseAt = -100, poseLong = 4, turnOff = 0, nextMood = 0, moods = 0,
		curl = 0, wave = 0, breath = 0, rage = 0, gape = 9, blow = nil :: any,
		road = {} :: { V }, mile = {} :: { number }, -- where the root has been, newest last, and the way swum until there
		gone = 0, long = 66, slid = 0, extra = 0, part = 0, stem = 1, turn = 0, lookOff = 0, deep = 0, way = {} :: { V }, loose = create(0, 0, 0), looseRate = create(0, 0, 0), slidTo = nil :: number?, ease = false, easeAt = -100, head = create(0, 0, -1), headRate = create(0, 0, 0), tilt = 0, tiltRate = 0,
		act = nil :: any, splash = create(0, 0, 0), splashAt = -100, struck = -100, upSince = -100, q = {} :: { V }, side = {} :: { V },
		glance = create(0, 0, 0), eye = { 0, 0, 0, 0 }, eyeTo = { 0, 0 }, nextEye = 0,
		p = {} :: { V }, r = {} :: { V }, u = {} :: { V }, b = {} :: { V }, old = {} :: { V }, oldRate = {} :: { V }, push = {} :: { V },
		limb = {} :: any, asked = nil :: string?,
	}, Living)
	local n = #rig.spine
	for i = 1, n do
		self.p[i], self.r[i], self.u[i], self.b[i], self.push[i] = create(0, 0, 0), create(1, 0, 0), UP, create(0, 0, 1), create(0, 0, 0)
	end
	local index = {}
	for i, name in rig.names do
		index[name] = i
	end
	self.index = index
	self:limbs()
	return self
end

local function ahead(yaw: number): V
	return create(-sin(yaw), 0, -cos(yaw))
end
local function left(yaw: number): V
	return create(-cos(yaw), 0, sin(yaw))
end

-- lays her down somewhere: the trunk behind her in loose bends, as if she had come from there
local function appear(self: any, x: number, z: number, yaw: number)
	self.root, self.yaw, self.vel = create(x, 0, z), yaw, create(0, 0, 0)
	table.clear(self.road)
	table.clear(self.mile)
	local p, a = self.root, yaw
	local list = {}
	for i = 0, 300 do
		table.insert(list, p)
		a = yaw + (1.05 * sin(i * 0.021) + 0.5 * sin(i * 0.05 + self.seed)) * soft(0, 30, i)
		p -= ahead(a) * U
	end
	for i = #list, 1, -1 do
		table.insert(self.road, list[i])
		table.insert(self.mile, (#list - i) * U)
	end
	self.gone = self.mile[#self.mile]
	local shape = EVEN.tall
	for i = 1, N do
		local s = shape[i]
		self.node[i] = self.root + ahead(yaw) * s.x + left(yaw) * s.y + UP * s.z
		self.rate[i], self.heading[i], self.aim[i], self.from[i] = create(0, 0, 0), yaw, s, s
	end
	self.head, self.headRate = ahead(yaw), create(0, 0, 0)
	table.clear(self.old)
	table.clear(self.way)
end

local function begin(self: any, mode: string)
	self.mode, self.since = mode, self.clock
end

function Living.stage(self: any, stage: string, _t: number)
	self.asked = STANDS[stage] and "up" or "down"
end

-- is she up, with her head over the water, so that a blow can be told?
function Living.ready(self: any): boolean
	return self.mode == "stand" and self.blow == nil and self.act == nil and self.clock - self.since > 1
end

function Living.windup(self: any, id: string, x: number, z: number, seconds: number, t: number, ship: number?, beam: number?)
	if ACT[id] and self.mode == "stand" and not self.blow and not self.act then
		local d = create(x - self.spot.x, 0, z - self.spot.z)
		d = magnitude(d) < 1 and ahead(self.wantYaw) or normalize(d)
		self.act = { id = id, at = t + seconds, told = t, def = ACT[id], place = create(x, 0, z), to = d, ship = ship or math.atan2(-d.x, -d.z) + 1.2, beam = beam or 24 }
		for i = 1, N do
			self.from[i] = self.aim[i]
		end
	elseif STRIKE[id] and self.mode == "stand" and not self.act then
		local d = create(x - self.spot.x, 0, z - self.spot.z) -- the same line LeviathanHunt lays her hitboxes on
		if magnitude(d) < 1 then
			d = ahead(self.wantYaw)
		end
		local reach = sqrt(LAND.ahead ^ 2 + LAND.left ^ 2) * U
		d = normalize(d)
		local off = math.atan2(LAND.left, LAND.ahead) -- the head comes down a little to one side of where the neck points
		self.blow = { id = id, at = t + seconds, told = t, keys = STRIKE[id], place = create(x, 0, z), stand = create(x, 0, z) - d * reach, yaw = math.atan2(-d.x, -d.z) - off, root = self.root, turn = self.yaw }
		for i = 1, N do
			self.from[i] = self.aim[i]
		end
	end
end

---------------------------------------------------------------------- will: what shape the neck wants

local function change(self: any, name: string, long: number, turn: number, shape: { V }?)
	for i = 1, N do
		self.from[i] = self.aim[i]
	end
	self.pose_, self.goal, self.poseAt, self.poseLong, self.turnOff = name, shape or EVEN[name], self.clock, long, turn
end

local function mood(self: any)
	self.moods += 1
	local k = self.seed + self.moods * 3.1
	local sum, pick = 0, nil
	for _, m in MOODS do
		sum += m[1] ~= self.pose_ and m[2] or 0
	end
	local at = hash(k) * sum
	for _, m in MOODS do
		if m[1] ~= self.pose_ then
			at -= m[2] :: number
			if at <= 0 and not pick then
				pick = m
			end
		end
	end
	pick = pick or MOODS[1]
	-- never twice the same: a little of another shape in it, and leaning to either side
	local other = EVEN[(MOODS[1 + floor(hash(k + 5) * #MOODS)])[1] :: any]
	local share, side, shape = 0.3 * hash(k + 6), hash(k + 7) < 0.5 and -1 or 1, {}
	for i = 1, N do
		local p = EVEN[pick[1]][i]
		p += (other[i] - p) * share
		shape[i] = create(p.x, p.y * side, p.z)
	end
	self.tiltTo = (hash(k + 8) * 2 - 1) * pick[3]
	change(self, pick[1], 2.4 + 1.9 * hash(k + 1), (hash(k + 2) * 2 - 1) * 0.55, shape)
	-- the pause after it: as short or long as she likes, but never like the last one
	local stare = CFG.Stare[1] + (CFG.Stare[2] - CFG.Stare[1]) * pick[4] * hash(k + 3)
	if abs(stare - self.stare) < 0.35 then
		stare = stare > 1 and stare - 0.6 or stare + 0.6
	end
	self.stare = stare
	self.nextMood = self.clock + self.poseLong * 0.9 + 0.3 + stare
end

-- where joint i wants to be now, in the frame of the shapes, and how strongly
local function wish(self: any, i: number): (V, number, number)
	local t, u = self.clock, (i - 1) / (N - 1) -- u: 0 head, 1 root
	local b = self.blow
	if b and t >= b.at + b.keys[1][1] - 1.1 then
		local e = t - b.at
		local lag = e < b.keys[4][1] - 0.79 and 0.3 * (1 - u) or 0.36 * u -- gathering starts at the water and runs up; the strike starts at the head and pulls the rest after it
		e -= lag
		local keys = b.keys
		local s: V
		if e <= keys[1][1] then
			local k = soft(keys[1][1] - 1.1, keys[1][1], e)
			s = self.from[i] + (EVEN[keys[1][2]][i] - self.from[i]) * k
		else
			local j = 1
			while j < #keys - 1 and e > keys[j + 1][1] do
				j += 1
			end
			local k = clamp((e - keys[j][1]) / (keys[j + 1][1] - keys[j][1]), 0, 1)
			local to = keys[j + 1][2]
			if to == "hit" then
				k = k ^ 2.1 / (k ^ 2.1 + (1 - k) ^ 1.5)
			elseif to ~= "under" and to ~= "gone" then
				k = k * k * (3 - 2 * k)
			end
			s = EVEN[keys[j][2]][i] + (EVEN[to][i] - EVEN[keys[j][2]][i]) * k
		end
		e = t - b.at
		local w = e < -0.8 and 4.6 or e < -0.45 and 4.6 + 6.4 * soft(-0.8, -0.45, e) or 11 - 4.5 * soft(0.3, 1.2, e)
		return s, w * (1.1 - 0.1 * u), 0.86
	end
	local act = self.act
	if act then
		local keys = act.def.keys
		local e = t - act.at - 0.34 * u -- her head has the thought first
		local s, to = self.from[i], EVEN[keys[1][2]][i]
		local a, c = act.told - act.at, keys[1][1]
		for j = 1, #keys - 1 do
			if e > keys[j][1] then
				s, to, a, c = EVEN[keys[j][2]][i], EVEN[keys[j + 1][2]][i], keys[j][1], keys[j + 1][1]
			end
		end
		local quick = soft(-0.5, -0.1, e) * (1 - soft(0.5, 1.4, e))
		return s + (to - s) * soft(a, c, e), (3.4 + 4.6 * quick) * (1.1 - 0.25 * u), 0.78
	end
	local k = (t - self.poseAt - CFG.Mind * u) / self.poseLong
	k = soft(0, 1, k)
	local s = self.from[i] + (self.goal[i] - self.from[i]) * k
	return s, CFG.Muscle * (1.15 - 0.4 * u), 0.74
end

---------------------------------------------------------------------- one step

local function roadAt(self: any, back: number): V
	local m = self.mile
	local s = self.gone - back
	local lo, hi = 1, #m
	if s <= m[1] then
		return self.road[1] - normalize(self.road[2] - self.road[1]) * (m[1] - s)
	end
	while hi - lo > 1 do
		local c = (lo + hi) // 2
		if m[c] <= s then
			lo = c
		else
			hi = c
		end
	end
	return self.road[lo] + (self.road[hi] - self.road[lo]) * clamp((s - m[lo]) / max(m[hi] - m[lo], 1e-6), 0, 1)
end

-- after a dive the road the neck has gone becomes the road of the trunk: the head is the new root
local function follow(self: any)
	local a, c = self.node[N], self.node[1]
	local far = magnitude(create(c.x - a.x, 0, c.z - a.z))
	local out = roadAt(self, 0) - roadAt(self, 12 * U)
	out = out * (far * 1.1 / max(1, magnitude(out)))
	local into = (self.node[1] - self.node[3]) * create(1, 0, 1)
	into = into * (far * 1.1 / max(1, magnitude(into)))
	local before = self.gone
	for i = N - 1, 1, -1 do -- one clean bend from where the trunk points to where the head goes
		local u = 1 - (i - 1) / (N - 1)
		local u2, u3 = u * u, u * u * u
		local flat = a * (2 * u3 - 3 * u2 + 1) + out * (u3 - 2 * u2 + u) + c * (3 * u2 - 2 * u3) + into * (u3 - u2)
		local p = create(flat.x, self.node[i].y, flat.z)
		self.gone += magnitude(p - self.road[#self.road])
		table.insert(self.road, p)
		table.insert(self.mile, self.gone)
	end
	local h = self.node[1]
	local d = self.node[1] - self.node[2]
	self.root = create(h.x, h.y, h.z)
	self.yaw = math.atan2(-d.x, -d.z)
	self.vel = self.rate[1] * create(1, 0, 1)
	self.wave += (self.gone - before) / U -- the bends stay where they are in the sea
	for i = 1, N do
		local s = EVEN.tall[i]
		self.goal, self.pose_ = EVEN.tall, "tall"
		self.heading[i], self.aim[i], self.from[i], self.rate[i] = self.yaw, s, s, create(0, 0, 0)
		self.node[i] = create(h.x, 0, h.z) + ahead(self.yaw) * s.x + left(self.yaw) * s.y + UP * s.z
	end
	self.slid, self.long = self:measure(), self:measure() -- exactly as long as the neck that now lies ahead of her
	self.ease, self.part, self.extra, self.slidTo = true, 1, 0, nil
end

local function steer(self: any, h: number)
	local t, b = self.clock, self.blow
	local goal, yaw = self.want, self.wantYaw
	local root = self.root
	local flat = create(root.x, 0, root.z)
	if self.mode == "swim" then -- turns by swimming a bend, never on the spot
		local to = goal - flat
		local far = magnitude(to)
		local aim = far > 60 and math.atan2(-to.x, -to.z) or yaw
		local off = (aim - self.yaw + pi) % (2 * pi) - pi
		local speed = clamp(far * 0.5, 7 * U, CFG.Swim * U) * (0.55 + 0.45 * max(0, cos(off)))
		local now = magnitude(self.vel)
		local most = now / (CFG.Bend * U)
		self.turn += (clamp(off * 0.9, -most, most) - self.turn) * min(1, h * 2.5)
		self.yaw += self.turn * h
		now += (speed - now) * min(1, h * 0.8)
		self.vel = ahead(self.yaw) * now
		flat += self.vel * h
	else
		if b then
			local k = soft(b.told, b.at - 0.9, t)
			goal = b.root + (b.stand - b.root) * k
			yaw = b.turn + ((b.yaw - b.turn + pi) % (2 * pi) - pi) * soft(b.told, b.told + 1.6, t)
			self.yaw += ((yaw - self.yaw + pi) % (2 * pi) - pi) * min(1, h * 9)
			flat += (goal - flat) * min(1, h * 9)
			self.vel = (flat - create(root.x, 0, root.z)) / h
		else
			local look = self.look or (flat + ahead(yaw) * 1000)
			local to = look - flat
			yaw = math.atan2(-to.x, -to.z)
			local off = (yaw - self.yaw + pi) % (2 * pi) - pi
			self.lookOff = off
			self.turn += (clamp(off * 0.8, -0.42, 0.42) - self.turn) * min(1, h * 1.3)
			self.yaw += self.turn * h
			self.swing += (min(1, abs(off) / 1.2) - self.swing) * min(1, h * 1.6)
			local v = (goal - flat) * 0.9
			local far = magnitude(v)
			if self.act then
				v *= 0.15 -- she stays where she gives it from
			end
			v = far > 6 * U and v * (6 * U / far) or v
			self.vel += (v - self.vel) * min(1, h * 1.4)
			flat += self.vel * h
		end
	end
	local moved = magnitude(flat - create(root.x, 0, root.z))
	local y = root.y + (0 - root.y) * min(1, h * 0.35)
	self.root = create(flat.x, y, flat.z)
	local road, mile = self.road, self.mile
	local last = #road
	if self.mode ~= "swim" then
		-- standing she doesn't swim a road: what goes forward is road, every other drift drags the trunk along, less and less towards the tail
		local way = self.root - road[last]
		local out = roadAt(self, 0) - roadAt(self, 14 * U)
		out = out * (1 / max(1, magnitude(out)))
		local on = max(0, dot(way, out))
		local side = way - out * on
		self.gone += on
		for i = last - 1, max(2, last - 150), -1 do
			road[i] += side * exp((mile[i] - self.gone) / (45 * U))
		end
	else
		self.gone += moved
	end
	for i = last - 1, max(2, last - 190), -1 do -- water lets no sharp corner stand
		road[i] += ((road[i - 1] + road[i + 1]) * 0.5 - road[i]) * min(0.3, h * 5)
	end
	if self.gone - mile[last - 1] > U then
		table.insert(road, self.root)
		table.insert(mile, self.gone)
		if last > 420 then
			table.remove(road, 1)
			table.remove(mile, 1)
		end
	else
		road[last], mile[last] = self.root, self.gone
	end
	-- bends and backs roll towards the tail: in the sea they slip back slowly while she slides through them
	self.wave += h * (moved / h / U * 1.35 + 1.3 + 0.8 * wander(self.seed + 5, t * 0.09))
end

local function neck(self: any, h: number)
	local t = self.clock
	self.curl += h * (0.95 + 0.6 * wander(self.seed + 11, t * 0.17)) -- nearly stops, as if listening, and goes on
	local f, l = ahead, left
	local b = self.blow
	local striking = b and t > b.at - 0.95
	for i = 1, N do
		local u = (i - 1) / (N - 1)
		-- the head turns first, each joint takes over the turn of the one above it a moment later, and none more than flesh allows
		local to = i == 1 and self.yaw + (b and 0 or clamp(self.lookOff + self.turnOff * soft(0, 3, t - self.poseAt), -CFG.Look, CFG.Look)) or self.heading[i - 1]
		if striking then
			to = self.yaw
		end
		self.heading[i] += ((to - self.heading[i] + pi) % (2 * pi) - pi) * min(1, h * (striking and 9 or i == 1 and 1.9 or 13))
		if i > 1 then
			local off = (self.heading[i] - self.heading[i - 1] + pi) % (2 * pi) - pi
			self.heading[i] = self.heading[i - 1] + clamp(off, -CFG.Neck, CFG.Neck)
		end
		local s, w, z = wish(self, i)
		self.aim[i] = s
		local a = self.heading[i]
		if i > N - 6 then -- the root belongs to the trunk: it stands where the swimming has brought it
			a += ((self.yaw - a + pi) % (2 * pi) - pi) * ((i - N + 6) / 6) ^ 2
		end
		local calm = striking and 0.12 or b and 0.4 or 1
		local wide = b and 1 or 1 + 0.28 * self.swing * (1 - u) -- a turn is swung wide round the outside
		local waist = (1 - abs(2 * u - 1.25)) * calm -- and her weight goes slowly from one side of the water to the other
		local grow = (1 - u) ^ 0.8 * soft(1, 0.85, u) * (1 - 0.72 * soft(0.22, 0, u)) -- the head itself stays quiet over a moving neck
		local q = self.curl - CFG.Curl * (1 - u)
		local sway = 3.3 * sin(q) + 1.1 * sin(1.63 * self.curl + 4 * u + 1)
		local nod = 1.1 * sin(0.8 * q + 1.7) + 0.5 * sin(1.9 * self.curl - 3 * u)
		local want = create(self.root.x, 0, self.root.z) + f(a) * (s.x * wide + (nod * grow * calm + 0.9 * max(0, waist) * sin(0.37 * self.curl + 2)) * U) + l(a) * (s.y * wide + (sway * grow * calm + 2.1 * max(0, waist) * sin(0.52 * self.curl)) * U) + UP * (s.z + 0.8 * nod * U * grow * calm + 0.35 * U * sin(self.breath) * (1 - u))
		if b and abs(t - b.at) < 0.5 then -- the last of the way is exact: the unseen shapes and the told place agree
			local miss = (b.miss or create(0, 0, 0)) * soft(-0.5, -0.1, t - b.at)
			want += miss * (1 - u) ^ 2
		end
		local wet = self.node[i].y < 0 and 0.35 or 0
		self.rate[i] += (w * w * (want - self.node[i]) - 2 * (z + wet) * w * self.rate[i]) * h
		self.node[i] += self.rate[i] * h
	end
end

local function trunk(self: any, back: number): V
	-- `back` lengths behind the root
	local length = back
	back = back - 9 * (1 - exp(-back / 9)) * self.stem -- the neck goes straight down first and bends round into the trunk
	local fore, aft = roadAt(self, max(0, back - 5) * U), roadAt(self, (back + 5) * U)
	local k = soft(0, 10, back) * 0.5
	local p = roadAt(self, back * U) * (1 - k) + (fore + aft) * (k * 0.5)
	local d = fore - aft
	local side = create(d.z, 0, -d.x) * (1 / max(5 * U, sqrt(d.x * d.x + d.z * d.z)))
	local q = (back + self.long - self.slid) / 190 -- where on her body this is: the wave grows towards the tail
	local phase = (self.wave - back) * 2 * pi / 82
	local lateral = (11 * exp(3 * (min(q, 1.25) - 1)) * self.stem + (8 + 5 * clamp(q, 0, 1.2)) * soft(-3, 12, back) * (1 - self.stem)) * sin(phase) + 1.6 * soft(4, 30, back) * sin(phase * 1.7 + 2)
	local hump = sin((self.wave - back) * 2 * pi / CFG.Between + 2.6)
	local high = (0.72 + 0.28 * wander(self.seed + 31, (self.wave - back) / CFG.Between)) * soft(9, 26, back) * (1 - 0.75 * soft(75, 130, back))
	local y = -4 - (CFG.Depth - 1) * (1 - self.stem * exp(-length / 8)) + CFG.Hump * high * max(0, hump) ^ 1.25 * self.stem + 1.6 * sin(phase * 0.9 + 1) * soft(2, 20, back) * (1 - self.stem) - self.deep * soft(0, 20, back) - 4 * soft(90, 150, back)
	return p * create(1, 0, 1) + side * lateral * U + UP * (y * U + p.y * (0.3 + 0.7 * exp(-max(0, back - 2) / 70)))
end

---------------------------------------------------------------------- her hinder part at the ship: tail and coil

-- the tail, joint by joint from its foot: stands hooked back over the water, lets go, and lies along the line through the ship, the thick of it first and the tip last
local function tail(self: any, act: any, e: number)
	local T = HIND.Tail
	local spine, first, many = self.rig.spine, act.def.first, #self.rig.spine
	local c, s = cos(T.Turn), sin(T.Turn)
	local d = act.to
	local g = create(d.x * c - d.z * s, 0, d.z * c + d.x * s) -- from the foot to the ship: the foot stands between her and the ship, off to one side
	local up, down = soft(T.Up[1], T.Up[2], e), soft(T.Down[1], T.Down[2], e)
	local p = act.place - g * (T.Off * U) + UP * ((T.Foot - T.Low * (1 - up) - 16 * down) * U)
	act.foot = act.place - g * (T.Off * U)
	local side = create(g.z, 0, -g.x)
	local long = spine[many] - spine[first]
	local q, r = self.q, self.side
	q[first], r[first] = p, side
	for i = first + 1, many do
		local u = ((spine[i] + spine[i - 1]) * 0.5 - spine[first]) / long
		local w = e - 0.2 * (u - 0.46) -- the part over the ship lands at the told moment
		local k = clamp((w + 0.78) / 0.78, 0, 1) ^ 2
		local stand = 86 + 78 * u * u + 12 * u * soft(-1.3, -0.8, e) + (17 * (1 - soft(-1.9, -1.3, e)) + 2) * sin(2.6 * e - 3.4 * u)
		local lie = 66 * (1 - soft(0, 0.28, u)) - 2 + 9 * exp(-3.2 * max(0, w)) * sin(8.5 * max(0, w) - 5 * u) * u - 20 * down * u
		local a = (stand + (lie - stand) * k) * pi / 180
		p += (g * cos(a) + UP * sin(a)) * (spine[i] - spine[i - 1])
		q[i], r[i] = p, side
	end
end

local ROPE: { V }, MILE: { number } = {}, {}
-- two arches of her back, one on each side of the hull, joined under the stern; they lean in and shut
local function coil(self: any, act: any, e: number)
	local C = HIND.Coil
	local h, w = ahead(act.ship), left(act.ship)
	local up, down = soft(C.Up[1], C.Up[2], e), soft(C.Down[1], C.Down[2], e)
	local shut = clamp((e + 0.5) / 0.5, 0, 1) ^ 2
	local pulse = e > 0 and (exp(-((e - 1.1) / 0.22) ^ 2) + exp(-((e - 2.2) / 0.22) ^ 2)) * (1 - down) or 0 -- she squeezes twice more
	local apart = C.Wide + 0.9 * soft(-1, -0.6, e) + 2.5 * down + 0.7 * (e > 0 and soft(0.25, 0.8, e) or 0) - 0.7 * pulse
	local high = C.High[1] + 0.9 * soft(-1, -0.6, e) + (C.High[2] - C.High[1] - 0.9) * shut + 0.9 * (e > 0 and soft(0.25, 0.8, e) or 0) - 0.9 * pulse
	local low = -17 * (1 - up) - 17 * down
	local last = 40
	for i = 0, last do
		local v = i / last
		local rail = (act.beam * 0.5 + C.Rail[1] - C.Rail[2] * v) / U -- against her planks, however wide she is
		local wide = apart + (rail - C.Wide - 0.9) * shut
		local x, y, z
		if v < 0.42 or v > 0.58 then
			local one = v < 0.42
			local a = one and v / 0.42 or (v - 0.58) / 0.42
			local arch = max(0, sin(pi * a)) ^ 0.72
			x, z = (one and 1 or -1) * C.Half * (1 - 2 * a), (one and 1 or -1) * wide
			y = -5 + (high + 5) * arch + 0.35 * sin(1.9 * e + 9 * v) * arch
			if not one then
				y -= 0.9 * arch * (1 - soft(-2, -1.2, e)) * up -- the far side comes up a moment later
			end
		else
			local a = (v - 0.42) / 0.16
			x, y, z = -C.Half - 2.5 * sin(pi * a), -5 - 3 * sin(pi * a), wide * cos(pi * a)
		end
		ROPE[i + 1] = act.place + h * (x * U) + w * (z * U) + UP * ((y + low) * U)
		MILE[i + 1] = i > 0 and MILE[i] + magnitude(ROPE[i + 1] - ROPE[i]) or 0
	end
	act.foot = act.place
	local spine, first, many = self.rig.spine, act.def.first, #self.rig.spine
	local slide = (1.3 * min(e + 3.2, 2.8) + 0.25 * max(0, e)) * U -- her scales run past the rails until she shuts
	local at = 1
	local q, r = self.q, self.side
	for i = first, many do
		local s = spine[i] - spine[act.def.back] + slide
		if s < 0 then
			q[i] = ROPE[1] + (h * 0.45 - UP * 0.893) * -s
		elseif s <= MILE[last + 1] then
			while at < last and MILE[at + 1] < s do
				at += 1
			end
			q[i] = ROPE[at] + (ROPE[at + 1] - ROPE[at]) * clamp((s - MILE[at]) / max(MILE[at + 1] - MILE[at], 1e-6), 0, 1)
		else -- the rest of her hangs down from the end of the second arch
			q[i] = q[i - 1] + (h * 0.45 - UP * 0.893) * (spine[i] - spine[i - 1])
		end
	end
	for i = first, many do
		local d = q[max(i - 1, first)] - q[min(i + 1, many)]
		local flat = sqrt(d.x * d.x + d.z * d.z)
		r[i] = flat > 1 and create(-d.z / flat, 0, d.x / flat) or r[i - 1] or w
		local lean = dot(act.place - q[i], r[i]) > 0 and -1 or 1 -- her crest bends away from the rigging
		r[i] = normalize(r[i] + UP * (lean * -0.16 * shut * (1 - down)))
	end
end

-- how far the hinder part has left the road, 0 to 1; it changes over only while it is out of sight
local function away(act: any, t: number): number
	local back = act.at + act.def.over - 3
	return soft(act.told + HIND.Under, act.told + HIND.Under + HIND.Swap, t) * (1 - soft(back, back + HIND.Swap, t))
end

local function hinder(self: any)
	local act = self.act
	if not act or not act.def.first then
		return 0
	end
	local k = away(act, self.clock)
	if k <= 0 then
		return 0
	end
	local P, q, first = self.p, self.q, act.def.first;
	(act.id == "tail" and tail or coil)(self, act, self.clock - act.at)
	if not act.fore then -- the last joint that still hangs from the neck
		act.fore = first - 4
		for i = 22, first - 4 do
			if P[i].y < -15 * U then
				act.fore = i
				break
			end
		end
	end
	local f = act.fore
	local a, b = P[f], q[first]
	local long = magnitude(b - a)
	local ta, tb = normalize(P[f] - P[f - 1]) * long, normalize(q[first + 1] - q[first]) * long
	for i = f + 1, #P do
		local to = q[i]
		if i < first then
			local u = (i - f) / (first - f)
			local u2, u3 = u * u, u * u * u
			to = a * (2 * u3 - 3 * u2 + 1) + ta * (u3 - 2 * u2 + u) + b * (3 * u2 - 2 * u3) + tb * (u3 - u2)
			to = create(to.x, min(to.y, max(a.y, b.y) - 5 * U * sin(pi * u)), to.z)
		end
		P[i] += (to - P[i]) * k
	end
	return k
end

-- her whole line from the tip of the neck backwards, and every joint laid on it
local LINE: { V }, RIGHT: { V }, MILES: { number } = {}, {}, {}
local function lay(self: any, h: number)
	local n = 0
	local node = self.node
	local function add(p: V, side: V)
		n += 1
		MILES[n] = n > 1 and MILES[n - 1] + magnitude(p - LINE[n - 1]) or 0
		LINE[n], RIGHT[n] = p, side
	end
	for i = 1, N - 1 do
		local a, d = node[i - 1] or node[i] * 2 - node[i + 1], node[i + 2] or (trunk(self, 3) + UP * 0)
		local ya, yb = self.heading[i], self.heading[i + 1]
		for k = 0, 3 do
			add(catmull(a, node[i], node[i + 1], d, k / 4), -left(ya + ((yb - ya + pi) % (2 * pi) - pi) * k / 4))
		end
	end
	local p0 = node[N]
	local shift = (p0 - trunk(self, 0)) * self.stem
	add(trunk(self, 0) + shift, -left(self.yaw))
	local long = MILES[n] / U
	self.long = long
	self.slid = (long + self.extra * self.part) * self.part
	local back = 2.5
	local need = self.slid + CFG.Body + 30 - long
	while back < need do
		local p = trunk(self, back) + shift * exp(-back / 6)
		local d = LINE[n] - p
		local side = create(-d.z, 0, d.x) * (1 / max(1, sqrt(d.x * d.x + d.z * d.z)))
		local k = soft(0, 14, back)
		side = -left(self.yaw) * (1 - k) + side * k
		add(p, side)
		back += back < 40 and 2.5 or 4
	end
	local at = 1
	local P, R, Q, B = self.p, self.r, self.u, self.b
	local many = #self.rig.spine
	for i, s in self.rig.spine do
		s += self.slid * U
		while at < n - 1 and MILES[at + 1] < s do
			at += 1
		end
		local f = (s - MILES[at]) / max(MILES[at + 1] - MILES[at], 1e-6)
		-- a curve through the line, so the skin has no corners
		local a, d = LINE[max(at - 1, 1)], LINE[min(at + 2, n)]
		P[i] = f <= 1 and catmull(a, LINE[at], LINE[at + 1], d, f) or LINE[at] + (LINE[at + 1] - LINE[at]) * f
		R[i] = RIGHT[at] + (RIGHT[at + 1] - RIGHT[at]) * clamp(f, 0, 1)
	end
	-- the line gives every bone its direction; laid out from the head back none is pulled longer and none folds back on the one before
	local spine, way = self.rig.spine, self.way
	if self.ease then
		self.ease, self.easeAt = false, self.clock
		self.loose, self.looseRate = self.old[1] - P[1], (self.oldRate[1] or create(0, 0, 0)) - self.vel
	end
	self.looseRate += (self.loose * -2.25 - self.looseRate * 3) * h
	self.loose += self.looseRate * h
	local pull = soft(0, CFG.Ease, self.clock - self.easeAt) -- after a dive the trunk takes up its new line little by little, sliding along the old one meanwhile
	pull = pull >= 1 and 1 or min(1, h * (0.4 + 5 * pull) / (1.001 - pull))
	local gone = self.gone / U + self.long - self.slid -- how far her body has come along its own line
	local slide = clamp((gone - (self.slidTo or gone)) * U, 0, 240 * U * h)
	self.slidTo = gone
	local was, before = P[1], way[2]
	P[1] += self.loose
	for i = 2, many do
		local long = spine[i] - spine[i - 1]
		local to = P[i] - was
		was = P[i]
		local d = to / max(1, magnitude(to))
		local now = way[i]
		local follow = min(pull, 1 - soft(24, 30, i) * (1 - min(1, h * 9))) -- the trunk is heavy: it turns a little later than the line
		if now and follow < 1 then
			local o = now + (before - now) * min(1, slide / long)
			d = o + (d - o) * follow
			d = d / max(0.01, magnitude(d))
		end
		before = now
		if i > 2 then
			local c = dot(d, way[i - 1])
			if c < 0.82 then
				d = d + way[i - 1] * ((0.82 - c) * 1.5)
				d = d / max(0.01, magnitude(d))
			end
		end
		way[i] = d
		P[i] = P[i - 1] + d * long
	end
	local hind = hinder(self)
	local from = hind > 0.5 and self.act.def.first or many + 1
	local side = -left(self.heading[1])
	for i = 1, many do
		if i >= from then
			R[i] = self.side[i]
		end
		local d = P[max(i - 1, 1)] - P[min(i + 1, many)]
		d = normalize(d)
		-- the back is handed on from joint to joint and rolls upright only as fast as flesh can
		side = normalize(side - d * dot(side, d))
		local level = R[i]
		local off = dot(cross(side, level), d)
		local a = i >= from and clamp(-off, -0.6, 0.6) or clamp(-off * 0.35, -0.16, 0.16) * (i > 1 and 1 or 0)
		side = normalize(side * cos(a) + cross(d, side) * -sin(a))
		R[i], Q[i], B[i] = side, cross(side, d), -d
	end
end

function Living.measure(self: any): number
	local sum = 0
	for i = 1, N - 1 do
		sum += magnitude(self.node[i + 1] - self.node[i])
	end
	return sum / U * 1.006
end

---------------------------------------------------------------------- the face

local function face(self: any, h: number)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -99
	local at = self.p[1]
	local tangent = -self.b[1]
	local look = b and b.place or self.look or (at + ahead(self.yaw) * 1200 - UP * at.y)
	-- now and then she looks at something else for a moment; the eyes go first
	if t > self.nextEye then
		local k = self.seed + t
		self.nextEye = t + 1.6 + 3.2 * hash(k)
		local away = not b and hash(k + 1) < 0.4
		self.eyeTo[1], self.eyeTo[2] = (hash(k + 2) * 2 - 1) * (away and 22 or 5), (hash(k + 3) * 2 - 1) * (away and 12 or 4)
		if away and self.mode == "stand" then
			local side = (hash(k + 4) * 2 - 1) * 900
			self.glance = create(side * cos(self.yaw), 150 * hash(k + 5), -side * sin(self.yaw))
		else
			self.glance = create(0, 0, 0)
		end
	end
	local act = self.act
	local ae = act and t - act.at or -99
	if act and act.id == "tail" and act.foot then -- she turns to it first
		look += (act.foot - look) * soft(act.told, act.told + 0.5, t) * (1 - soft(-1.5, -0.9, ae))
	end
	local to = look + self.glance - at
	local toward = math.atan2(-to.x, -to.z) - self.heading[1] -- she looks past her neck by no more than it can bend
	toward = self.heading[1] + clamp((toward + pi) % (2 * pi) - pi, -0.85, 0.85)
	local flat = ahead(toward)
	local down = clamp(to.y / max(200, sqrt(to.x ^ 2 + to.z ^ 2)), -0.85, 0.3)
	local want = normalize(flat + UP * (down * 0.72 - 0.05 + 0.06 * wander(self.seed + 3, t * 0.5)))
	local q = (self.mode == "stand" and 0.84 or self.mode == "rise" and 0.8 * soft(30, 2, self.slid) or 0) * (1 - soft(-0.75, -0.1, e))
	want = normalize(tangent * (1 - q) + want * q)
	if act and act.id == "bolt" then -- her face to the clouds, then down at the ship
		local sky = soft(-2, -1.1, ae) * (1 - soft(-0.05, 0.22, ae))
		want = normalize(want * (1 - sky) + (UP * 0.72 + flat * 0.9) * sky)
	end
	local angle = dot(want, tangent)
	if angle < 0.66 then -- a neck can only bend so far
		want = normalize(want + tangent * (0.66 - angle) * 2.2)
	end
	local w = (e > -0.75 or ae > -0.1 and ae < 0.6) and 15 or 4
	self.headRate += (w * w * (want - self.head) - 1.66 * w * self.headRate) * h
	self.head = normalize(self.head + self.headRate * h)
	self.tilt, self.tiltRate = pull(self.tilt, self.tiltRate, ((b and 0 or self.tiltTo) + 4 * wander(self.seed + 8, t * 0.21)) * q, 2.2, 0.8, h, 0)
	for i = 1, 2 do
		self.eye[i] += (self.eyeTo[i] - self.eye[i]) * min(1, h * 16)
	end
	-- breath: slow at rest, deep before and after the blow
	local effort = b and 1 or 0
	self.breath += h * (0.95 + 0.9 * effort + 0.2 * wander(self.seed + 21, t * 0.3))
	local rage = b and max(soft(-3.2, -0.9, e) * (1 - soft(0.1, 0.9, e)), 0) or self.mode == "rise" and 0.85 * soft(40, 8, self.slid) * (1 - soft(4.6, 7, t - self.since)) or max(0, wander(self.seed + 14, t * 0.13)) * 0.45
	if act then
		rage = max(rage, soft(-2.4, -1, ae) * (1 - soft(0.4, 1.8, ae)))
	end
	self.rage += (rage - self.rage) * min(1, h * (rage > self.rage and 3.2 or 1.3))
	local gape = 13 + 4 * sin(self.breath) + 30 * self.rage
	if b then
		gape = e < -0.95 and gape + 6 * soft(-3, -1, e) or e < 0.05 and 56 or max(8, 56 - 320 * (e - 0.05))
	elseif act then
		if act.id == "bolt" then
			gape = 14 + 44 * soft(-1.9, -1.1, ae) * (1 - soft(0.9, 2, ae)) - 30 * soft(-0.12, 0, ae) * (1 - soft(0.1, 0.3, ae))
		elseif act.id == "coil" then
			gape += 12 * soft(-1.5, -0.6, ae) * (1 - soft(2.6, 3.6, ae))
		end
	elseif self.mode == "swim" then
		gape = 9 + 2 * sin(self.breath)
	end
	self.warn += ((b and not b.calm and soft(-2.2, -1.5, e) * (1 - soft(-0.74, -0.5, e)) or act and act.id == "coil" and 0.7 * soft(-2.2, -1.4, ae) * (1 - soft(0, 0.6, ae)) or 0) - self.warn) * min(1, h * 14)
	self.gape += (gape - self.gape) * min(1, h * (e > 0 and 22 or e > -1.2 and 9 or 3.4))
end

---------------------------------------------------------------------- limbs: each hangs on its own muscle and is dragged by what it grows on

local AHEAD, LEFT = create(0, 0, -1), create(-1, 0, 0)

function Living.limbs(self: any)
	local rig = self.rig
	local list = {}
	if self.bare then
		return
	end
	for n, name in rig.names do
		local pair, side, part = string.match(name, "^A(%d%d)([RL])(%d)$")
		if pair then
			local i = tonumber(pair) :: number
			local h = rig.rest[n]
			local tip = self.index[string.sub(name, 1, 4) .. tostring((tonumber(part) :: number) + 1)]
			local r = tip and rig.rest[tip]
			local arm = r and create(r[1] - h[1], r[2] - h[2], r[3] - h[3]) or create(side == "R" and 60 or -60, -40, 10)
			table.insert(list, { kind = "arm" .. part, n = n, i = i, side = side == "R" and 1 or -1, on = rig.parent[n], arm = arm, long = max(magnitude(arm), 60), a = 0, av = 0, b = 0, bv = 0, pace = 0.2 + 0.2 * hash(i * 7.7 + (side == "R" and 3 or 0)), set = -7 + 16 * hash(i * 3.3 + (side == "R" and 0 or 9)), lie = -12 + 20 * hash(i * 5.9 + (side == "R" and 4 or 0)) })
		elseif string.match(name, "^W%d%d[RL]$") then
			table.insert(list, { kind = "sail", n = n, i = tonumber(string.sub(name, 2, 3)), side = string.sub(name, 4) == "R" and 1 or -1, on = rig.parent[n], a = 0, av = 0, b = 0, bv = 0 })
		elseif string.match(name, "^Feel") then
			table.insert(list, { kind = "feeler", n = n, i = tonumber(string.sub(name, 6)), side = string.sub(name, 5, 5) == "R" and 1 or -1, a = 0, av = 0, b = 0, bv = 0 })
		end
	end
	-- which joint of the spine each arm grows from
	for _, l in list do
		local p = l.on
		while p and p > #rig.spine do
			p = rig.parent[p]
		end
		l.joint = p or 1
	end
	self.limb = list
	self.spin = {} -- bone -> { axis, degrees, axis, degrees }
end

local function spread(self: any, h: number)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -99
	local swim = self.mode == "swim" or self.slid > 40
	local act = self.act
	local ae = act and act.id == "bolt" and t - act.at or nil
	for _, l in self.limb do
		local j = l.joint
		local y = self.p[j].y / U
		local push = self.push[j]
		local v = self.oldRate[j] or create(0, 0, 0)
		local r, u, back = self.r[j], self.u[j], self.b[j]
		local function inside(a: V): V
			return create(dot(a, r), dot(a, u), dot(a, back))
		end
		local wet = y < 1 and 1 or 0
		if l.kind == "sail" then
			-- the skin between two arms fills with the wind of her own movement
			local wind = dot(v, r) * l.side * 0.11 + dot(v, back) * 0.03
			local to = clamp(-wind, -46, 46) + 9 * sin(0.9 * t - 0.8 * l.i) * (0.4 + 0.6 * abs(wander(self.seed + l.i, t * 0.4)))
			l.a, l.av = pull(l.a, l.av, to, 4.2, 0.42, h, -dot(push, r) * l.side * 0.5)
		elseif l.kind == "feeler" then
			local d = self.head
			local hang = clamp(d.y, -0.9, 0.9) * 9 -- they want to hang straight down whatever the head does
			local i = l.i
			local q = self.curl * 1.15 - 0.42 * i + l.side
			local to = hang + (1.6 + 0.75 * i) * sin(q) + (0.5 + 0.4 * i) * sin(2.1 * q + l.side) - (b and 5 * soft(-0.8, -0.2, e) * (1 - soft(0.1, 1, e)) or 0)
			local across = (1.2 + 0.7 * i) * sin(0.83 * q + 2 * l.side) + 1.5 * l.side * wander(self.seed + 40 + l.side, t * 0.3)
			local w, z = 3.9 - 0.3 * i, 0.5
			local local_ = inside(push)
			l.a, l.av = pull(l.a, l.av, to, w, z, h, clamp(local_.z, -900, 900) * 0.035 * (0.4 + 0.1 * i))
			l.b, l.bv = pull(l.b, l.bv, across, w, z, h, clamp(local_.x, -900, 900) * 0.045 * (0.4 + 0.1 * i))
			l.a, l.b = clamp(l.a, -32, 32), clamp(l.b, -28, 28)
		else
			local i = l.i
			local open = swim and 0.12 or soft(-1, 10, y)
			if i > 7 then
				open = max(open, 0.3)
			end
			local own = wander(self.seed + 60 + i * 2 + l.side, t * l.pace + i * 3.3) -- every arm opens and shuts when it likes
			local warn = self.warn
			local row = swim and sin(0.9 * t - 0.75 * i) or 0 -- in the water they row one after another
			local a = self.push and push or create(0, 0, 0)
			local armAt = l.arm
			local fa = cross(AHEAD * l.side, armAt) / (l.long * l.long)
			local fb = cross(UP * l.side, armAt) / (l.long * l.long)
			local pushed, blown = inside(a), inside(v)
			local drag = wet == 1 and 0.9 or 0.28
			local ta, tb = clamp(-dot(fa, pushed) - dot(fa, blown) * drag, -6, 6) * 57.3 * 0.55, clamp(-dot(fb, pushed) - dot(fb, blown) * drag, -6, 6) * 57.3 * 0.55
			-- calling the lightning: pair after pair goes up past her head, the lowest first, and all are thrown at the ship, the highest first
			local call = ae and i < 9 and soft(-2.35 + 0.13 * (8 - i), -1.7 + 0.13 * (8 - i), ae) * (1 - soft(0.02 + 0.035 * i, 0.2 + 0.035 * i, ae)) or 0
			local cast = ae and i < 9 and soft(0.02 + 0.035 * i, 0.2 + 0.035 * i, ae) * (1 - soft(0.9, 2.2, ae)) or 0
			local flat = b and soft(-0.62, -0.25, e) * (1 - soft(1.2, 2.4, e)) or 0 -- laid along the neck for the strike
			if l.kind == "arm1" then
				local w = (i < 8 and 3.1 or 3.8) + 4 * warn
				local up = (l.set + (13 * own + 1.5 * sin(self.breath + l.set)) * (1 - warn) + 30 * warn) * open - 17 * (1 - open) + 7 * row
				local aft = (l.lie + 8 * wander(self.seed + 130 + i * 3 + l.side, t * l.pace * 0.8) * (1 - warn) + 15 * warn) * open - 27 * (1 - open) + 13 * row
				w += 3 * max(call, cast)
				up, aft = up + (14 + 2.5 * sin(23 * t + i) * call - up) * call - (20 + up) * cast, aft + (68 + 3 * (i % 3) - aft) * call - (30 + aft) * cast
				l.a, l.av = pull(l.a, l.av, up * (1 - flat) - 9 * flat, w, 0.5, h, ta)
				l.b, l.bv = pull(l.b, l.bv, aft * (1 - flat) - 33 * flat, w, 0.5, h, tb)
				l.a, l.b = clamp(l.a, -38, 48), clamp(l.b, -46, 74)
			elseif l.kind == "arm2" then
				local to = ((-l.set * 0.8 - 13 * wander(self.seed + 170 + i * 5 + l.side, t * l.pace * 1.2 + 0.4)) * (1 - warn) - 45 * warn) * open + 9 * (1 - open) - 6 * row
				to = to + (22 - to) * call
				l.b, l.bv = pull(l.b, l.bv, 52 * call, 6, 0.5, h, 0) -- the elbow opens upwards only for this
				l.a, l.av = pull(l.a, l.av, to, 3.6 + 3 * warn, 0.42, h, ta * 0.8)
				l.a = clamp(l.a, -60, 36)
			else
				warn = max(warn, call) -- every finger spread
				local grip = max(0, wander(self.seed + 90 + i * 3 + l.side, t * 0.33)) -- a hand closes and opens now and then
				local to = -6 + 30 * warn - 38 * grip * grip * (1 - warn) - 20 * (1 - open)
				l.a, l.av = pull(l.a, l.av, to, 4.4, 0.4, h, ta * 0.5)
				l.a = clamp(l.a, -44, 40)
			end
		end
	end
end

---------------------------------------------------------------------- the clock

local function tick(self: any, h: number)
	self.clock += h
	local t, b = self.clock, self.blow
	if self.mode == "rise" then
		local u = (t - self.since) / CFG.Rise
		-- slow out of the deep, a heave through the surface, and the last lengths spent against her own weight
		local k = u >= 1 and 1 or u ^ 1.7 / (u ^ 1.7 + 0.62 * (1 - u) ^ 1.5)
		self.part = 1 - k
		self.deep = (self.deepFrom or 20) * (1 - soft(0.35, 1, u))
		if u >= 1 then
			self.part, self.deep = 0, 0
			begin(self, "stand")
			self.nextMood = t + 2.5
		end
	elseif self.mode == "swim" then
		self.part = 1
		self.deep += ((self.asked == "up" and 3 or 24) - self.deep) * min(1, h * 0.4)
		local near = magnitude(self.want - create(self.root.x, 0, self.root.z)) < 16 * U
		if self.asked == "up" and not self.cruise and t - self.since > 2.2 and (near or t - self.since > 4.5) then
			self.extra, self.deepFrom = 0, self.deep
			change(self, "tall", 0.1, 0)
			begin(self, "rise")
		elseif self.asked == "down" and t - self.since > 7 then
			begin(self, "hidden")
		end
	elseif self.mode == "stand" then
		local act = self.act
		if act then
			if act.id == "tail" then -- and her shoulders with her head
				local off = act.to
				self.turnOff = 0.5 * soft(act.told, act.told + 0.7, t) * (1 - soft(act.at - 1.5, act.at - 0.7, t))
				act.foot = act.foot or act.place - create(off.x * cos(HIND.Tail.Turn) - off.z * sin(HIND.Tail.Turn), 0, off.z * cos(HIND.Tail.Turn) + off.x * sin(HIND.Tail.Turn)) * (HIND.Tail.Off * U)
				self.poseAt = act.told - 3
			end
			if act.def.first then
				local back = act.at + act.def.over
				self.deep = HIND.Deep * soft(act.told, act.told + HIND.Under, t) * (1 - soft(back - 2.5, back, t))
				if act.foot and not act.broke and t > act.at + (act.id == "tail" and -2.7 or -2.6) then -- it breaks the water
					act.broke, self.splash, self.splashAt = true, act.foot, t
				end
				if not act.fell and t >= act.at then
					act.fell, self.splash, self.splashAt, self.struck = true, act.place, t, act.at
				end
			end
			if t > act.at + act.def.over then
				self.act, self.deep = nil, 0
				self.pose_, self.goal, self.poseAt, self.turnOff, self.tiltTo = "tall", EVEN.tall, -100, 0, 0
				self.nextMood = t + 0.2
			end
		elseif b and t > b.at + CFG.Dive then
			self.blow = nil
			follow(self)
			begin(self, "swim")
		elseif not b then
			if self.asked == "down" then -- leaves as she came: head first
				local d = ahead(self.yaw)
				self.blow = { id = "leave", at = t + 3.7, told = t, keys = STRIKE.ram, place = self.root + d * 1200, stand = self.root, yaw = self.yaw, root = self.root, turn = self.yaw, calm = true }
				for i = 1, N do
					self.from[i] = self.aim[i]
				end
			elseif t > self.nextMood then
				mood(self)
			end
		end
	end
	-- swimming she is one long line; a stem bends up out of the trunk as she rises
	if b and not b.calm and not b.fell and t >= b.at then
		b.fell, self.splash, self.splashAt, self.struck = true, b.place, t, b.at
	end
	if self.mode == "rise" and self.slid < 12 and self.upSince < self.since then -- her head comes through
		self.upSince, self.splash, self.splashAt = t, create(self.root.x, 0, self.root.z), t
	end
	self.stem += ((self.mode == "swim" and 0 or 1) - self.stem) * min(1, h * (self.mode == "swim" and 1.1 or 2))
	steer(self, h)
	neck(self, h)
	lay(self, h)
	for i = 1, #self.p do -- how every joint of the spine is thrown about: what hangs on it feels this
		local o = self.old[i]
		if o then
			local v = (self.p[i] - o) / h
			local last = self.oldRate[i] or v
			local a = (v - last) / h
			local m = magnitude(a)
			a = m > 2400 and a * (2400 / m) or a
			self.push[i] += (a - self.push[i]) * min(1, h * 14)
			self.oldRate[i] = last + (v - last) * min(1, h * 20)
		end
		self.old[i] = self.p[i]
	end
	face(self, h)
	if not self.bare and not self.calm then
		spread(self, h)
	end
end

function Living.step(self: any, t: number, x: number, z: number, yaw: number, _speed: number?, look: V?): any
	self.spot, self.wantYaw, self.look = create(x, 0, z), yaw, look and create(look.x, 0, look.z) or nil
	local to = look and create(look.x - x, 0, look.z - z) or ahead(yaw)
	self.want = self.spot - (magnitude(to) > 60 and normalize(to) or ahead(yaw)) * (CFG.Over * U)
	if self.mode == "hidden" then
		self.clock, self.now = t, t
		if self.asked == "up" then
			appear(self, self.want.x, self.want.z, magnitude(to) > 60 and math.atan2(-to.x, -to.z) or yaw)
			self.deep, self.deepFrom = 20, 20
			self.slid = self:measure() + 16
			self.extra, self.part = 16, 1
			change(self, "tall", 0.1, 0)
			begin(self, "rise")
			lay(self, 0)
		else
			return { x = x, z = z, yaw = 0, lower = 0, hidden = true }
		end
	end
	local ago = clamp(t - self.clock, 0, 0.25)
	if t - self.clock > 0.25 then
		self.clock = t - 0.25 -- the game stood still: don't run after the time
	end
	local n = math.ceil(ago / CFG.Step - 1e-6)
	for _ = 1, n do
		tick(self, ago / n)
	end
	return { x = self.root.x, z = self.root.z, yaw = 0, lower = 0, hidden = self.mode == "hidden" }
end

---------------------------------------------------------------------- joints for the screen and shapes for the hits

-- three axes -> quaternion
local function quaternion(r: V, u: V, b: V): (number, number, number, number)
	local m = r.x + u.y + b.z
	if m > 0 then
		local s = sqrt(m + 1) * 2
		return (u.z - b.y) / s, (b.x - r.z) / s, (r.y - u.x) / s, s / 4
	elseif r.x > u.y and r.x > b.z then
		local s = sqrt(1 + r.x - u.y - b.z) * 2
		return s / 4, (u.x + r.y) / s, (b.x + r.z) / s, (u.z - b.y) / s
	elseif u.y > b.z then
		local s = sqrt(1 + u.y - r.x - b.z) * 2
		return (u.x + r.y) / s, s / 4, (b.y + u.z) / s, (b.x - r.z) / s
	end
	local s = sqrt(1 + b.z - r.x - u.y) * 2
	return (b.x + r.z) / s, (b.y + u.z) / s, s / 4, (r.y - u.x) / s
end

local function put(out: { number }, n: number, x: number, y: number, z: number, w: number, a: number, b: number, c: number)
	local o = (n - 1) * 7
	out[o + 1], out[o + 2], out[o + 3], out[o + 4], out[o + 5], out[o + 6], out[o + 7] = x, y, z, w, a, b, c
end

-- turns one after another, each about an axis of the joint
local function turns(out: { number }, n: number, a: V, da: number, b: V?, db: number?, travel: V?)
	local h = da * pi / 360
	local s, w = sin(h), cos(h)
	local x, y, z = a.x * s, a.y * s, a.z * s
	if b then
		h = (db :: number) * pi / 360
		local s2, w2 = sin(h), cos(h)
		local bx, by, bz = b.x * s2, b.y * s2, b.z * s2
		x, y, z, w = w * bx + x * w2 + y * bz - z * by, w * by - x * bz + y * w2 + z * bx, w * bz + x * by - y * bx + z * w2, w * w2 - x * bx - y * by - z * bz
	end
	put(out, n, x, y, z, w, travel and travel.x or 0, travel and travel.y or 0, travel and travel.z or 0)
end

local function headAxes(self: any): (V, V, V)
	local d = self.head
	local n = self.u[1]
	local u = normalize(n - d * dot(n, d))
	local s = cross(d, u)
	local a = self.tilt * pi / 180
	u = u * cos(a) + s * sin(a)
	return cross(d, u), u, -d
end

function Living.pose(self: any, out: { number })
	local rig, index = self.rig, self.index
	local rest, P, R, Q, B = rig.rest, self.p, self.r, self.u, self.b
	local many = #rig.spine
	for n = 1, #rig.names do
		put(out, n, 0, 0, 0, 1, 0, 0, 0)
	end
	local origin = create(self.root.x, 0, self.root.z)
	for i = 1, many do
		local h = rest[i]
		local r, u, b = R[i], Q[i], B[i]
		if i == 1 then
			local x, y, z, w = quaternion(r, u, b)
			local o = P[1] - origin
			put(out, 1, x, y, z, w, o.x - h[1], o.y - h[2], o.z - h[3])
		else
			local pr, pu, pb, g = R[i - 1], Q[i - 1], B[i - 1], rest[i - 1]
			local x, y, z, w = quaternion(create(dot(pr, r), dot(pu, r), dot(pb, r)), create(dot(pr, u), dot(pu, u), dot(pb, u)), create(dot(pr, b), dot(pu, b), dot(pb, b)))
			local o = P[i] - P[i - 1]
			put(out, i, x, y, z, w, dot(pr, o) - h[1] + g[1], dot(pu, o) - h[2] + g[2], dot(pb, o) - h[3] + g[3])
		end
	end
	local hr, hu, hb = headAxes(self)
	local r, u, b = R[1], Q[1], B[1]
	local x, y, z, w = quaternion(create(dot(r, hr), dot(u, hr), dot(b, hr)), create(dot(r, hu), dot(u, hu), dot(b, hu)), create(dot(r, hb), dot(u, hb), dot(b, hb)))
	put(out, index.Head, x, y, z, w, 0, 0, 0)
	local g, rage, br = self.gape, self.rage, 0.5 + 0.5 * sin(self.breath)
	local e = self.blow and self.clock - self.blow.at or -99
	local lunge = soft(-0.95, -0.3, e) * (1 - soft(0, 0.5, e)) -- the inner jaws come forward with the strike
	turns(out, index.Jaw, LEFT, g - 30)
	turns(out, index.Inner, LEFT, (g - 30) * 0.42)
	turns(out, index.InnerUp, LEFT, -14 * lunge - 4 * sin(self.breath * 1.7))
	turns(out, index.InnerLow, LEFT, 14 * lunge + 4 * sin(self.breath * 1.7 + 0.6))
	turns(out, index.Snout, LEFT, -15 * rage + 1.4 * sin(self.breath * 1.3))
	turns(out, index.Throat, LEFT, 9 * br + 15 * soft(-2, -0.9, e) * (1 - soft(-0.3, 0.1, e)) - 3)
	for _, s in { 1, -1 } do
		local k = s > 0 and "L" or "R"
		turns(out, index["Brow" .. k], LEFT, 26 * rage + 3 * wander(self.seed + 70 + s, self.clock * 0.6), AHEAD, -s * 9 * rage)
		turns(out, index["Gill" .. k], UP, -s * (3 + 15 * br + 14 * rage))
		turns(out, index["Eye" .. k], UP, self.eye[1], LEFT, self.eye[2])
	end
	for _, l in self.limb do
		local s = l.side
		if l.kind == "sail" then
			turns(out, l.n, UP, 0, nil, nil, create(s * l.a, 0.25 * l.a, 0))
		elseif l.kind == "feeler" then
			turns(out, l.n, LEFT, l.a, UP, l.b)
		elseif l.kind == "arm1" then
			turns(out, l.n, AHEAD, s * l.a, UP, s * l.b)
		elseif l.kind == "arm2" and l.b > 0.05 then
			turns(out, l.n, AHEAD, s * l.a, UP, s * l.b)
		else
			turns(out, l.n, AHEAD, s * l.a)
		end
	end
end

-- where she last broke the sea and how hard, what still runs off her neck, and the moment of her last blow
function Living.water(self: any): (V, number, V, number, number)
	local u = self.clock - self.splashAt
	local act, hind = self.act, self.act and self.act.def.first and away(self.act, self.clock) or 0
	if hind >= 1 then -- it runs in sheets off what stands over the ship
		local e = self.clock - act.at
		local i = act.id == "tail" and 48 or e % 0.5 < 0.25 and 39 or 45 -- one arch and the other in turn
		local p = self.p[i]
		return self.splash, u < 2.6 and max(1 - soft(0.2, 1, u), 0.4 * (1 - soft(1.2, 2.5, u))) or 0, p, p.y > 0 and 1 - soft(0, 2.5, e) or 0, self.struck
	end
	local wet = self.mode ~= "swim" and 1 - soft(1.5, 9, self.clock - self.upSince) or 0
	return self.splash, u < 2.6 and max(1 - soft(0.2, 1, u), 0.4 * (1 - soft(1.2, 2.5, u))) or 0, self.p[9], self.p[9].y > 0 and wet or 0, self.struck
end

-- The pale lines on her throat side: they wake at the water, run up to her throat while she calls, and go out after the blow.
-- Fills `line` with { place, brightness } from her throat down and gives back how many, and how brightly the lightning lights her (0 to 1).
function Living.sparks(self: any, line: { { any } }): (number, number)
	local act = self.act
	if not act or act.id ~= "bolt" or self.bare then
		return 0, 0
	end
	local e = self.clock - act.at
	local last = 2
	while last < 30 and self.p[last].y > 0 do
		last += 1
	end
	local front = last - (last - 3) * soft(-1.35, -0.55, e) ^ 0.8
	local out = 1 - soft(0.12, 0.7, e)
	local n = 0
	for i = 3, last do
		for s = 1, 2 do
			n += 1
			local o = line[n] or {}
			line[n] = o
			local k = hash(i * 3.1 + s * 7.7)
			local p = self.p[i] + (self.p[i + 1] - self.p[i]) * (s == 1 and 0 or 0.5)
			o[1] = p - self.u[i] * (148 - i) + self.r[i] * (((i + s) % 2 == 0 and 11 or -11) + 92 * (k - 0.5))
			o[2] = clamp(i + 0.5 * s - front, 0, 1) * out * (0.72 + 0.28 * sin(self.clock * (31 + 9 * k) + 11 * k)) * (e > -1.4 and 1 or 0)
		end
	end
	return n, e >= 0 and exp(-e / 0.16) or 0
end

-- what strikes: the head and the first lengths of the neck, as they are now
function Living.solids(self: any, core: number): { { number } }
	local out = {}
	local d, p = self.head, self.p
	local a, b = p[1] - d * 20, p[1] + d * 400
	table.insert(out, { a.x, a.y, a.z, b.x, b.y, b.z, 135 * core })
	for i = 1, 9, 2 do
		a, b = p[i], p[i + 2]
		table.insert(out, { a.x, a.y, a.z, b.x, b.y, b.z, 138 * core })
	end
	return out
end

Living.Tools = { soft = soft, hash = hash, wander = wander, catmull = catmull, pull = pull, quaternion = quaternion, put = put, turns = turns } -- shared by the other living bodies

return Living
