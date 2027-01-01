--!strict
-- Purpose: Nuru alive. A shell like a drowned lighthouse that hangs in the water and lets itself drift on its own breath, seven arms that each feel for themselves, two lamps that swing. Moved live, no film, no instances.
-- Dependencies: LeviathanLiving (shared arithmetic), LeviathanRigNuru (joints at rest).
-- Public: the same as LeviathanLiving: new(rig, seed, bare?) -> animal with :stage, :windup, :step, :pose(out), :ready(), :water().
--
-- Lengths in studs, y above the still sea; numbers in the tables below in lengths of 30 studs, in the frame of her face: ahead, left, up. The place the server tells is the middle of her.
-- An arm has no bones, so it is not told where to be but how to bend: nine lengths, each with a rise (0 level, 90 upright, 180 back over itself) and a heading. A change of mind starts at the root and runs out to the tip, and so does the slow wave that never stops.
-- Her temper: patient and without haste, never quite still; she watches, and the lamps do the talking. Before a blow every arm stops in the same breath, and that is the warning: two arms and dim lamps for the grip, one lamp drawn far back for the mace, every light out and seven arms laid wide for the fall.

local Tools = (require("./LeviathanLiving") :: any).Tools
local soft, hash, wander, catmull, pull, quaternion, put, turns = Tools.soft, Tools.hash, Tools.wander, Tools.catmull, Tools.pull, Tools.quaternion, Tools.put, Tools.turns
local create, dot, cross, magnitude = vector.create, vector.dot, vector.cross, vector.magnitude
local sin, cos, exp, abs, min, max, clamp, pi = math.sin, math.cos, math.exp, math.abs, math.min, math.max, math.clamp, math.pi
type V = vector
type M = { r: V, u: V, b: V }

local U = 30
local DEG = pi / 180
local CFG = {
	Step = 1 / 60,
	Face = 31 * DEG, -- her head was drawn looking this far to the right of straight ahead
	Deep = 58, Climb = 8, Sink = 7, -- lengths she waits below; seconds to come up, and to go
	Lights = 38.5, -- lengths deep while nothing but the two lanterns stands over the water
	Back = 76, -- degrees she lies back while she rises, so that the face is the first of her to break the sea
	Breath = 3.4, -- seconds between two strokes of the hood; each one pushes her
	Stroke = 4.2, Haste = 9, -- lengths a second a stroke is worth, at leisure and when she has to be somewhere
	Spin = 0.3, -- radians a second
	Mind = 0.15, -- seconds a change of mind needs for each length of an arm
	Wave = { 1.05, 0.72 }, -- the slow wave: radians a second, radians from one length to the next
	Bend = 62, -- degrees one joint may be bent against the last
	Stare = { 0.8, 2 }, -- seconds an arm rests between two moves
	Pace = 62, -- degrees a second a joint may change its mind when nothing is wrong
	Low = 2.6, -- seconds a blow leaves her arms down
}

---------------------------------------------------------------------- how the arms may lie

-- rises along the arm, and headings counted from where that arm belongs (positive = towards the middle)
type Pose = { rise: { number }, aim: { number } }
local POSES: { [string]: Pose } = {
	arch = { rise = { -16, -12, 8, 48, 84, 74, 30, -18, -58 }, aim = { 0, 0, 0, 0, 4, 8, 14, 20, 24 } }, -- under the water, and up out of it somewhere else, suckers inside the bow
	ask = { rise = { -14, -6, 22, 62, 84, 64, 20, -24, -62 }, aim = { 0, 0, 0, 6, 12, 18, 26, 34, 40 } }, -- bent over like a question
	feel = { rise = { -12, -6, 14, 24, 8, -6, -8, 2, 24 }, aim = { 4, 2, -6, -16, -22, -22, -12, 2, 20 } }, -- along the water, the tip searching
	curl = { rise = { -12, 0, 38, 78, 84, 40, -14, -66, -116 }, aim = { 0, 0, 0, 0, 0, 2, 4, 6, 8 } }, -- rolled in like a fern
	tall = { rise = { -14, -2, 34, 72, 88, 92, 96, 84, 52 }, aim = { 0, 0, -4, -8, -10, -8, 0, 10, 20 } },
	under = { rise = { -28, -26, -18, -8, -4, -4, -6, -2, 0 }, aim = { 0, -2, -8, -14, -18, -18, -8, 6, 20 } }, -- nothing to be seen but the water moving
	slap = { rise = { 2, 8, 6, -6, -14, -12, -6, 0, 4 }, aim = { -6, -4, 0, 2, 4, 6, 6, 4, 0 } }, -- flat on the sea
	lie = { rise = { 42, 34, 14, -6, -16, -14, -8, -2, 4 }, aim = { -6, -4, 0, 2, 4, 6, 6, 4, 0 } }, -- the sea carries them while the body goes under
	spread = { rise = { 4, 12, 14, 8, 4, 6, 12, 20, 30 }, aim = { -6, -10, -12, -12, -12, -12, -12, -12, -12 } }, -- the warning of the fall: all seven laid wide and flat over the water, still
	trail = { rise = { -38, -52, -62, -66, -60, -56, -50, -46, -40 }, aim = { 0, 0, 0, 0, 0, 0, 0, 0, 0 } }, -- hanging while she rises
	limp = { rise = { -20, -14, 2, 6, -2, -8, -10, -8, -6 }, aim = { -16, -12, 0, 20, 30, 20, 0, -20, -30 } },
}
local MOODS = { { "arch", 3, 3.2 }, { "ask", 2.4, 3.4 }, { "feel", 2, 3 }, { "curl", 1.6, 3.6 }, { "tall", 1.3, 3.2 }, { "under", 1.2, 2.8 } } -- name, how often, seconds the move takes
-- where each arm belongs, degrees to the left of her face; and how much of it goes into the slow wave
local HOME = { -25, 48, -88, 72, -56, 116, 25 }
-- drawn by hand, because they have to reach a place: ahead, left, up. What is left of the arm goes on bending the way it did
type Line = { { number } }
local GRIP: { [number]: { warn: Line, hit: Line, late: number } } = { -- the three that take the hull: two lean in over it, the third waits under it
	[5] = { warn = { { 17, -19, -3 }, { 24, -29, 3 }, { 27, -32, 12 }, { 31, -29, 20 }, { 38, -22, 22 }, { 45, -15, 17 }, { 48, -12, 12 } }, hit = { { 20, -13, -4 }, { 34, -17, 6 }, { 44, -12, 15 }, { 49, -3, 16 }, { 49, 4, 7 }, { 47, 6, -5 } }, late = 0 },
	[4] = { warn = { { 14, 18, -3 }, { 21, 27, 2 }, { 25, 30, 11 }, { 30, 28, 20 }, { 37, 22, 23 }, { 44, 15, 19 }, { 47, 11, 13 } }, hit = { { 18, 12, -4 }, { 31, 17, 5 }, { 41, 13, 14 }, { 47, 4, 15 }, { 47, -3, 6 }, { 46, -5, -5 } }, late = 0.02 },
	[1] = { warn = { { 17, -5, -8 }, { 27, -7, -9 }, { 37, -8, -9 }, { 45, -8, -9 } }, hit = { { 20, -3, 8 }, { 32, -2, 15 }, { 41, 0, 13 }, { 45, 1, 4 }, { 45, 1, -7 } }, late = 0.04 },
}
local LAMPS: { [string]: { Line } } = { -- the right one, the left one: stalk and lantern
	quay = { { { 9, -9, 20 }, { 18, -13, 24 }, { 27, -15, 21 }, { 33, -15, 14 }, { 34, -15, 6 } }, { { 9, 12, 20 }, { 18, 18, 25 }, { 28, 20, 25 }, { 37, 19, 20 }, { 41, 18, 12 }, { 41, 18, 4 } } }, -- as on a harbour wall, low over the water
	dim = { { { 7, -8, 26 }, { 13, -13, 34 }, { 20, -15, 34 }, { 25, -15, 28 }, { 26, -15, 20 } }, { { 7, 8, 26 }, { 13, 13, 35 }, { 21, 15, 36 }, { 28, 14, 33 }, { 30, 14, 25 } } },
	high = { { { 6, -11, 24 }, { 11, -17, 36 }, { 20, -19, 41 }, { 27, -18, 36 }, { 28, -18, 27 } }, { { 7, 12, 25 }, { 13, 20, 37 }, { 24, 23, 43 }, { 34, 21, 40 }, { 39, 19, 32 }, { 39, 19, 23 } } },
	wide = { { { 6, -14, 21 }, { 10, -26, 28 }, { 17, -35, 27 }, { 21, -39, 19 }, { 21, -40, 10 } }, { { 7, 15, 21 }, { 12, 28, 29 }, { 20, 39, 31 }, { 27, 45, 25 }, { 29, 46, 15 } } },
	look = { { { 12, -5, 19 }, { 23, -7, 23 }, { 32, -7, 19 }, { 37, -7, 11 }, { 37, -7, 3 } }, { { 11, 10, 20 }, { 22, 14, 24 }, { 33, 13, 21 }, { 41, 10, 14 }, { 43, 9, 5 } } }, -- held out to the deck, to see who stands there
	up = { { { 5, -5, 22 }, { 8, -8, 34 }, { 13, -10, 43 }, { 20, -11, 45 }, { 24, -11, 39 } }, { { 5, 6, 23 }, { 9, 10, 37 }, { 16, 12, 48 }, { 25, 12, 50 }, { 30, 12, 42 } } }, -- over her head while she comes
	sunk = { { { 12, -9, 9 }, { 20, -13, 2 }, { 26, -15, -7 }, { 29, -16, -17 }, { 30, -16, -26 } }, { { 12, 11, 9 }, { 21, 17, 3 }, { 29, 20, -5 }, { 34, 21, -15 }, { 35, 21, -25 } } },
	limp = { { { 9, -12, 9 }, { 17, -19, 1 }, { 26, -24, 0 }, { 34, -26, 0 } }, { { 9, 13, 9 }, { 18, 22, 1 }, { 29, 28, 0 }, { 39, 30, 0 } } },
	swing = { { { -2, -12, 23 }, { -7, -16, 35 }, { -5, -15, 46 }, { 4, -12, 51 }, { 11, -10, 49 } }, { { 7, 12, 25 }, { 13, 20, 37 }, { 24, 23, 43 }, { 34, 21, 40 }, { 39, 19, 32 }, { 39, 19, 23 } } }, -- the right one back over her head like a mace
	mace = { { { 13, -6, 21 }, { 27, -5, 25 }, { 38, -3, 19 }, { 44, -1, 10 }, { 46, 0, 1 } }, { { 7, 12, 25 }, { 13, 20, 37 }, { 24, 23, 43 }, { 34, 21, 40 }, { 39, 19, 32 }, { 39, 19, 23 } } },
}
local LAMPMOODS = { { "quay", 3, 4.2 }, { "high", 2, 4.4 }, { "wide", 1.6, 4.6 }, { "look", 2.2, 4 } }
local LAND = { arms = { 48, 1.5 }, lure = { 47.33, 0.17 } } -- where they come down: ahead, left, measured on the moving body (LeviathanData has the same in studs)

---------------------------------------------------------------------- small helpers

local UP = create(0, 1, 0)
local function ahead(a: number): V
	return create(-sin(a), 0, -cos(a))
end
local function left(a: number): V
	return create(-cos(a), 0, sin(a))
end
local function near(a: number, to: number): number
	return (to - a + pi) % (2 * pi) - pi
end
local function unit(v: V): V
	return v / max(1e-6, magnitude(v))
end
local function apply(m: M, v: V): V
	return m.r * v.x + m.u * v.y + m.b * v.z
end
local function turned(v: V, axis: V, a: number): V
	local c, s = cos(a), sin(a)
	return v * c + cross(axis, v) * s + axis * (dot(axis, v) * (1 - c))
end
local function spun(m: M, axis: V, a: number): M
	return { r = turned(m.r, axis, a), u = turned(m.u, axis, a), b = turned(m.b, axis, a) }
end
-- the smallest turn that carries a onto b, laid on a frame: an arm never winds itself up
local function bent(m: M, a: V, b: V): M
	local w, c = cross(a, b), dot(a, b)
	if c < -0.9999 then
		return m
	end
	local k = 1 / (1 + c)
	local function f(v: V): V
		return v * c + cross(w, v) + w * (dot(w, v) * k)
	end
	return { r = f(m.r), u = f(m.u), b = f(m.b) }
end
local function child(out: { number }, n: number, p: M, c: M, x: number?, y: number?, z: number?)
	local a, b, d = p.r, p.u, p.b
	local i, j, k, w = quaternion(create(dot(a, c.r), dot(b, c.r), dot(d, c.r)), create(dot(a, c.u), dot(b, c.u), dot(d, c.u)), create(dot(a, c.b), dot(b, c.b), dot(d, c.b)))
	put(out, n, i, j, k, w, x or 0, y or 0, z or 0)
end

-- a drawn line read as bends: walks along it in steps as long as the joints are
local function read(base: V, line: Line, long: { number }, home: number): ({ number }, { number })
	local p = { base }
	for _, q in line do
		table.insert(p, create(q[1], q[2], q[3]) * U)
	end
	local dense = { p[1] }
	for i = 1, #p - 1 do
		local a, d = p[i - 1] or p[i] * 2 - p[i + 1], p[i + 2] or p[i + 1] * 2 - p[i]
		for k = 1, 20 do
			table.insert(dense, catmull(a, p[i], p[i + 1], d, k / 20))
		end
	end
	local rise, aim, here, at, last = {}, {}, base, 1, nil :: V?
	for k, l in long do
		while at < #dense and magnitude(dense[at] - here) < l do
			at += 1
		end
		local d = dense[at] - here
		if magnitude(d) < l * 0.6 or at >= #dense and k > 2 and magnitude(d) < l * 0.98 then -- the line is at its end
			rise[k], aim[k] = rise[k - 1] + clamp((rise[k - 1] - rise[k - 2]) * 0.5, -25, 25), aim[k - 1]
			at = #dense
		else
			d = unit(d)
			if last and dot(last, d) < 0.64 then -- 50 degrees a joint, no more
				d = last * 0.64 + unit(d - last * dot(last, d)) * 0.768
			end
			local r, a = math.deg(math.asin(clamp(d.z, -1, 1))), math.deg(math.atan2(d.y, d.x))
			if k > 1 then
				local was = aim[k - 1]
				a = was + (a - was + 180) % 360 - 180
				if abs(a - was) > 120 then -- it went over the top: the same place, told as a rise past upright
					r, a = 180 - r, a > was and a - 180 or a + 180
				end
				if abs(d.z) > 0.94 then -- upright it has no heading, so it keeps the one it had
					a = was
				end
				r = rise[k - 1] + (r - rise[k - 1] + 180) % 360 - 180
			elseif abs((a - home + 180) % 360 - 180) > 100 then -- backwards is over the top, not round the side
				r, a = 180 - r, a > home and a - 180 or a + 180
			end
			rise[k], aim[k] = r, a
		end
		local rr, aa = rise[k] * DEG, aim[k] * DEG
		last = create(cos(rr) * cos(aa), cos(rr) * sin(aa), sin(rr))
		here += last * l
	end
	return rise, aim
end

local Lantern = {}
Lantern.__index = Lantern
local STANDS = { hunt = true, slack = true, carcass = true }

function Lantern.new(rig: any, seed: number, bare: boolean?): any
	local self = setmetatable({
		rig = rig, seed = seed % 997 * 4.19, bare = bare == true, calm = false, clock = 0, mode = "hidden", since = 0, asked = nil :: string?, tired = false, dead = false,
		spot = create(0, 0, 0), look = nil :: V?, wantYaw = 0, p = create(0, 0, 0), v = create(0, 0, 0), yaw = 0, spin = 0, was = create(0, 0, 0), push = create(0, 0, 0),
		deep = 0, deepRate = 0, pitch = 0, pitchRate = 0, roll = 0, rollRate = 0, from = CFG.Deep, nod = 0, nodRate = 0, peer = 0, peerRate = 0, breath = 0, full = 0, still = 0, beak = 0, lid = 0,
		limb = {} :: any, blow = nil :: any, splash = create(0, 0, 0), splashAt = -100, struck = -100, wet = 0, nextBlink = 2, blinkAt = -100, eye = { 0, 0, 0, 0 }, glance = { 0, 0 }, beat = 0, light = { 0.8, 0.8 }, nextGlance = 0,
		index = {} :: { [string]: number },
	}, Lantern)
	for i, name in rig.names do
		self.index[name] = i
	end
	local function at(n: number): V
		local h = rig.rest[n]
		return create(h[1], h[2], h[3])
	end
	self.shellAt, self.headAt = at(self.index.Shell), at(self.index.Head)
	local c, s = cos(CFG.Face), sin(CFG.Face)
	-- from the rest frame of the model to the frame of her face: ahead, left, up
	local function face(v: V): V
		local x, y = -v.z, -v.x
		return create(x * c - y * s, x * s + y * c, v.y)
	end
	for i = 1, 9 do
		local name = i <= 7 and "Arm" .. i .. "_" or i == 8 and "LampR" or "LampL"
		local n, p = {}, {}
		for k = 1, i <= 7 and 9 or 7 do
			n[k] = self.index[name .. k]
			p[k] = at(n[k])
		end
		local t = rig.tips[i]
		p[#n + 1] = create(t[1], t[2], t[3])
		local l: any = { n = n, root = p[1], base = face(p[1]), long = {}, rest = {}, rise = {}, aim = {}, vr = {}, va = {}, node = {}, dir = {}, pose = "", t0 = -100, take = 1, late = CFG.Mind, twist = 0, twisting = 0, turnTo = 0, belly = UP, next = 0, count = 0, home = i <= 7 and HOME[i] or 0, side = (i <= 7 and HOME[i] or i == 8 and -1 or 1) < 0 and 1 or -1, set = {} }
		for k = 1, #n do
			local d = p[k + 1] - p[k]
			l.long[k], l.rest[k] = magnitude(d), unit(d)
			l.vr[k], l.va[k] = 0, 0
		end
		if i <= 7 then
			for id, pose in POSES do
				local aim = {}
				for k = 1, 9 do
					aim[k] = l.home + pose.aim[k] * l.side
				end
				l.set[id] = { rise = pose.rise, aim = aim }
			end
			local g = GRIP[i]
			if g then
				for id, line in { warn = g.warn, hit = g.hit } do
					local r, a = read(l.base, line, l.long, l.home)
					l.set[id] = { rise = r, aim = a }
				end
			end
		else
			for id, both in LAMPS do
				local r, a = read(l.base, both[i - 7], l.long, 0)
				if id ~= "swing" and id ~= "mace" and id ~= "limp" or i == 9 and id ~= "limp" then -- the lantern hangs straight down, whatever the stalk does
					r[6], r[7], a[7] = min(r[6], clamp(r[5] - 40, -75, 0)), -88, a[6]
				end
				l.set[id] = { rise = r, aim = a }
			end
		end
		local first = l.set[i <= 7 and "trail" or "up"]
		l.pose = i <= 7 and "trail" or "up"
		l.rise, l.aim = table.clone(first.rise), table.clone(first.aim)
		l.from = { rise = table.clone(first.rise), aim = table.clone(first.aim) }
		l.goal = first
		self.limb[i] = l
	end
	self.land = {}
	for id, q in LAND do
		self.land[id] = { q[1] * U, q[2] * U }
	end
	return self
end

---------------------------------------------------------------------- will

local function begin(self: any, mode: string)
	self.mode, self.since = mode, self.clock
end

-- a new pose, from where the arm is now
local function go(self: any, l: any, name: string, take: number, sharp: number?, late: number?)
	if l.pose == name then
		return
	end
	l.from = { rise = table.clone(l.rise), aim = table.clone(l.aim) }
	l.pose, l.goal, l.t0, l.take, l.sharp, l.late = name, l.set[name], self.clock, take, sharp, late or sharp and 0.018 or CFG.Mind
end

-- nothing this heavy is quick: a long way takes a long time
local function calmly(l: any, name: string, take: number): number
	local most = 0
	for k, v in l.set[name].rise do
		most = max(most, abs(v - l.rise[k]) + 0.5 * abs(l.set[name].aim[k] - l.aim[k]))
	end
	return max(take, most / CFG.Pace)
end

local function pick(list: any, not_: string, roll: number): any
	local sum = 0
	for _, m in list do
		sum += m[1] ~= not_ and m[2] or 0
	end
	roll *= sum
	for _, m in list do
		if m[1] ~= not_ then
			roll -= m[2]
			if roll <= 0 then
				return m
			end
		end
	end
	return list[1]
end

local function arrive(self: any, place: V, yaw: number, mode: string)
	self.p, self.was, self.v, self.yaw, self.spin = place, place, create(0, 0, 0), yaw, 0
	self.deep, self.pitch, self.roll, self.blow, self.wet, self.lid = CFG.Deep, CFG.Back, 0, nil, 0, 0
	for i, l in self.limb do
		local name = i <= 7 and "trail" or "up"
		l.pose, l.goal, l.t0 = name, l.set[name], -100
		l.from = l.goal
		l.rise, l.aim = table.clone(l.goal.rise), table.clone(l.goal.aim)
		for k = 1, #l.n do
			l.vr[k], l.va[k] = 0, 0
		end
		l.next = 1e9
	end
	begin(self, mode)
end

-- out of the deep, the arms one after the other once her face is out
local function rise(self: any)
	self.from = self.deep
	begin(self, "rise")
	for i, l in self.limb do
		l.next = self.clock + (i <= 7 and 3.9 + 0.36 * ((i * 3) % 7) + 0.3 * hash(self.seed + i) or i - 1.2)
		if i > 7 then
			go(self, l, "up", 2.4)
		end
	end
end

function Lantern.stage(self: any, stage: string, _t: number)
	self.asked = STANDS[stage] and "up" or stage == "measure" and "lights" or "down" -- first only the lanterns: what are you following?
	self.tired, self.dead = stage == "slack" or stage == "carcass", stage == "carcass"
	if self.tired then
		self.blow = nil
	end
end

function Lantern.ready(self: any): boolean
	return self.mode == "stand" and self.blow == nil and not self.tired and self.clock - self.since > 0.5
end

function Lantern.windup(self: any, id: string, x: number, z: number, seconds: number, t: number)
	if self.mode ~= "stand" or self.tired then
		return
	end
	local d = create(x - self.spot.x, 0, z - self.spot.z) -- the same line LeviathanHunt lays her hitboxes on
	d = magnitude(d) < 1 and ahead(self.wantYaw) or unit(d)
	local b: any = { id = id, at = t + seconds, told = t, place = create(x, 0, z), yaw = math.atan2(-d.x, -d.z), stand = create(self.p.x, 0, self.p.z) }
	local land = self.land[id]
	if land then
		b.yaw -= math.atan2(land[2], land[1])
		b.stand = b.place - ahead(b.yaw) * land[1] - left(b.yaw) * land[2]
	end
	self.blow = b
end

---------------------------------------------------------------------- the shell and the breath

local function drift(self: any, h: number)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -100
	local hold = b and soft(-2.2, -1.1, e) * (1 - soft(0.1, 1.2, e)) or 0
	self.still += (hold - self.still) * min(1, h * 5)
	local calm = (self.bare and 0 or 1) * (1 - self.still)
	self.calm = hold > 0.6
	local to, yaw = self.spot, self.wantYaw
	if b and b.stand and e < 0.9 then
		to, yaw = b.stand, b.yaw
	end
	local gap = create(to.x - self.p.x, 0, to.z - self.p.z)
	local far = magnitude(gap)
	-- she breathes in slowly and out at once, and the water she throws out carries her
	self.breath += h / CFG.Breath * (1 + 0.5 * soft(6, 20, far / U) + (self.tired and -0.35 or 0)) * (1 - 0.75 * self.still)
	local u = self.breath % 1
	self.full = soft(0, 0.68, u) * (1 - soft(0.72, 0.9, u))
	local jet = soft(0.72, 0.8, u) * (1 - soft(0.86, 1, u))
	local want = far > 1 and gap / far * min(far * 0.5, (b and CFG.Haste or CFG.Stroke + 0.12 * far / U) * U) or gap
	want *= 0.45 + 1.9 * jet * (1 - self.still) + (b and 0.55 or 0)
	if self.dead then
		want *= 0.1
	end
	self.v += (want - self.v) * min(1, h * (1.1 + 1.6 * jet))
	self.p += self.v * h
	if b and self.land[b.id] and e > -1.1 and e < 0.05 then -- the last of the way is exact: the unseen shapes and the told place agree
		local k = soft(-1.1, -0.15, e)
		self.p += (create(to.x, 0, to.z) - self.p) * (k >= 1 and 1 or min(1, h * 9 * k))
	end
	local turn = near(self.yaw, yaw)
	self.spin += (clamp(turn * 0.9, -CFG.Spin, CFG.Spin) - self.spin) * min(1, h * 2.2)
	self.yaw += self.spin * h
	if b and self.land[b.id] and e > -1.1 and e < 0.05 then
		self.yaw += near(self.yaw, yaw) * min(1, h * 9 * soft(-1.1, -0.15, e))
	end
	local acc = (self.p - self.was) / h
	self.was = self.p
	self.push = acc -- how fast all of her moves through the water, which bends what hangs in it

	-- up and down, and how she leans
	local deep, pitch, roll, w = 0.9 * sin(0.62 * t + self.seed) * calm + 0.8 * (0.5 - self.full) * calm, 3.2 * wander(self.seed + 1, t * 0.21) * calm - 5 * jet * calm, 3.4 * wander(self.seed + 2, t * 0.17) * calm, 1.5
	local f = ahead(self.yaw)
	pitch -= clamp(dot(self.v, f) / U, -6, 6) * 0.9
	roll += clamp(dot(self.v, left(self.yaw)) / U, -6, 6) * 1.1
	local since = t - self.since
	if self.mode == "rise" then
		local k = clamp(since / CFG.Climb, 0, 1)
		deep = self.from * (1 - soft(0, 0.78, k)) ^ 1.15 - 3.5 * soft(0.5, 0.72, k) * (1 - soft(0.72, 1, k)) -- comes out a little too far and sinks back
		pitch, w = CFG.Back * (1 - soft(0.56, 0.92, k)), 3.4
	elseif self.mode == "lights" then
		deep, pitch, w = CFG.Deep + (CFG.Lights - CFG.Deep) * soft(0, 5, since) + 0.7 * sin(0.7 * t), CFG.Back + 8, 2.2
	elseif self.mode == "sink" then
		local k = clamp(since / CFG.Sink, 0, 1)
		deep, pitch, w = CFG.Deep * soft(0.12, 1, k) ^ 1.3, pitch + 16 * soft(0, 0.6, k), 2.4
	elseif self.dead then
		deep, pitch, roll, w = 5 + sin(0.5 * t), -18, 52, 0.7
	elseif self.tired then
		deep, pitch, roll = 5 + 1.2 * sin(0.8 * t), pitch - 12, roll + 9
	elseif b then
		-- the whole of her goes into it: she sinks and leans away, falls after the limb that strikes, and is slow to find herself again
		if b.id == "arms" then
			local r, s, c = soft(-2.5, -1.05, e), soft(-0.5, 0.06, e), soft(0.9, 3.2, e)
			deep, pitch, w = deep + 4 * r - 1.5 * s * (1 - c), pitch + 21 * r * (1 - s) - 20 * s * (1 - c), e > -0.5 and e < 0.9 and 5 or 1.9
		elseif b.id == "lure" then
			local r, s, c = soft(-2.4, -0.95, e), soft(-0.55, 0.06, e), soft(0.8, 3.1, e)
			deep, pitch, roll, w = deep + 3.5 * r - 2 * s * (1 - c), pitch + 19 * r * (1 - s) - 24 * s * (1 - c), roll - 17 * r * (1 - s) + 9 * s * (1 - c), e > -0.5 and e < 0.9 and 5 or 1.9
		elseif b.id == "drown" then -- she lifts herself out of the sea, tips, and comes down on her side with all she weighs
			local r, s, c = soft(-3.3, -0.95, e), soft(-0.78, 0.02, e), soft(1.3, 3.9, e)
			deep, pitch, roll, w = deep - 15 * r * (1 - s) + 13 * s * (1 - c), pitch + 9 * r * (1 - s) - 24 * s * (1 - c), roll + 9 * r * (1 - s) - 52 * s * (1 - c), e > -0.8 and e < 1 and 6.5 or 2
		end
	end
	self.deep, self.deepRate = pull(self.deep, self.deepRate, deep, w, self.mode == "rise" and 1 or 0.72, h, 0)
	self.pitch, self.pitchRate = pull(self.pitch, self.pitchRate, pitch, w, self.mode == "rise" and 0.9 or 0.62, h, 0)
	self.roll, self.rollRate = pull(self.roll, self.rollRate, roll, w * 0.9, 0.62, h, 0)
	-- the face keeps level a little and looks where the ship is, before the shell has come round
	local to2 = self.look and self.look - self.p or f
	local side = clamp(near(self.yaw, math.atan2(-to2.x, -to2.z)), -0.3, 0.3) / DEG
	self.peer, self.peerRate = pull(self.peer, self.peerRate, self.dead and 0 or side * (1 - self.still) + 4 * wander(self.seed + 5, t * 0.3) * calm, 2.1, 0.8, h, 0)
	self.nod, self.nodRate = pull(self.nod, self.nodRate, clamp(-self.pitch * 0.35, -14, 8) + 3 * wander(self.seed + 6, t * 0.26) * calm, 2.3, 0.75, h, 0)
end

---------------------------------------------------------------------- arms and lamps

local function decide(self: any)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -100
	for i, l in self.limb do
		if i <= 7 then
			if self.dead or self.tired then
				go(self, l, self.dead and "limp" or i % 3 == 0 and "under" or "limp", 3.2)
			elseif self.mode == "sink" then
				if t - self.since > 0.35 * i then
					go(self, l, "under", 2.6)
				end
			elseif b and b.id == "arms" and l.set.hit then
				local late = GRIP[i].late
				if e < -0.66 + late * 0.5 then
					go(self, l, "warn", 1.15, nil, 0.05)
				elseif e < 1.5 then
					go(self, l, "hit", 0.54, 1.7)
				else
					go(self, l, "feel", calmly(l, "feel", 2.4))
				end
				l.next = t + 1 + hash(self.seed + i)
			elseif b and b.id == "drown" then
				go(self, l, e < -0.62 and "spread" or e < 0.06 and "slap" or e < 1.5 and "lie" or "under", e < -0.62 and 1.9 or e < 0.06 and 0.48 or e < 1.5 and 0.7 or 2.2, e > -0.62 and e < 0.06 and 1.3 or nil, e < -0.62 and 0.08 or nil)
				l.next = t + 1.4 + 1.2 * hash(self.seed + i * 3)
			elseif b then -- the others make room
				if e < -0.4 then
					go(self, l, "under", 1.5, nil, 0.06)
				end
				l.next = max(l.next, b.at + 0.8 + 1.6 * hash(self.seed + i * 5))
			elseif t > l.next then
				l.count += 1
				local k = self.seed + i * 17 + l.count * 2.3
				local m = pick(MOODS, l.pose, hash(k))
				go(self, l, m[1], calmly(l, m[1], m[3] * (0.85 + 0.4 * hash(k + 1))))
				l.next = t + l.take + CFG.Mind * 9 + CFG.Stare[1] + (CFG.Stare[2] - CFG.Stare[1]) * hash(k + 2)
			end
		else
			if self.dead or self.tired then
				go(self, l, "limp", 3.4)
			elseif self.mode == "sink" then
				go(self, l, "up", 2.4) -- the last of her to go is the light
			elseif b and b.id == "lure" then
				if i == 8 then
					go(self, l, e < -0.85 and "swing" or e < 1.3 and "mace" or "quay", e < -0.85 and 1.1 or e < 1.3 and 0.72 or 2.6, e >= -0.85 and e < 1.3 and 1.9 or nil, e < -0.85 and 0.05 or nil)
				else
					go(self, l, e < 1.6 and "sunk" or "quay", e < 1.6 and 1.5 or 3) -- the other one goes out
				end
				l.next = t + 3
			elseif b and b.id == "drown" then
				go(self, l, e < 1.1 and "sunk" or "quay", e < 1.1 and 1.7 or 3)
				l.next = t + 3
			elseif b then -- held low and dim while the arms close
				go(self, l, "dim", 1.6)
				l.next = t + 2
			elseif t > l.next and self.mode ~= "sink" then
				l.count += 1
				local k = self.seed + i * 29 + l.count * 3.1
				local m = pick(LAMPMOODS, l.pose, hash(k))
				go(self, l, m[1], m[3] * (0.9 + 0.3 * hash(k + 1)))
				l.next = t + l.take + 1.5 + 2.5 * hash(k + 2)
			end
		end
	end
end

local function bend(self: any, h: number)
	local t = self.clock
	local calm = (self.bare and 0 or 1) * (1 - 0.92 * self.still)
	local f, s = ahead(self.yaw), left(self.yaw)
	local vx, vy = dot(self.push, f) / U, dot(self.push, s) / U
	for i, l in self.limb do
		local arm = i <= 7
		local n = #l.n
		local sharp = l.sharp
		local w1, w2 = CFG.Wave[1] * (arm and 1 or 0.8), CFG.Wave[2]
		local seed = self.seed + i * 1.93
		local size = (arm and 1 or 0.55) * calm * (self.tired and 0.7 or 1)
		for k = 1, n do
			local late = l.late * (k - 1)
			local q = clamp((t - l.t0 - late) / l.take, 0, 1)
			q = sharp and q ^ sharp or q * q * q * (q * (q * 6 - 15) + 10)
			local u = k / n
			local rise = l.from.rise[k] + (l.goal.rise[k] - l.from.rise[k]) * q
			local aim = l.from.aim[k] + (l.goal.aim[k] - l.from.aim[k]) * q
			-- the slow wave, never twice the same height
			local a = (2 + 11 * u ^ 1.5) * size * (0.75 + 0.5 * wander(seed, t * 0.15))
			rise += a * sin(w1 * t - w2 * k + seed)
			aim += a * 1.15 * sin(w1 * 0.83 * t - w2 * 0.9 * k + seed * 2.1)
			-- what moves through the water is bent back by it, the thin end most
			local aa = aim * DEG
			rise -= clamp((vx * cos(aa) + vy * sin(aa)) * 2.2 * u, -16, 16)
			aim += clamp((vx * sin(aa) - vy * cos(aa)) * 2.2 * u, -16, 16)
			if arm and k <= 4 then
				rise += self.pitch * cos(aa) * (1 - k / 5) * 0.8 -- the root goes where her head goes
			end
			local stiff, damp = (arm and 8.5 or 6.5) - (arm and 4 or 3) * u, 0.72
			if not arm and k >= n - 1 then
				stiff, damp = 2.5, 0.2 -- the lantern hangs, and swings like one
			end
			if sharp then
				stiff, damp = 26, 0.8
			elseif self.still > 0.5 then
				damp = 1
			end
			l.rise[k], l.vr[k] = pull(l.rise[k], l.vr[k], rise, stiff, damp, h, 0)
			l.aim[k], l.va[k] = pull(l.aim[k], l.va[k], aim, stiff, damp, h, 0)
		end
	end
end

-- which way round an arm lies: its suckers turn to the inside of whatever bow it makes, slowly, over the first lengths
local function wring(l: any, head: M)
	local last, c = head, create(0, 0, 0)
	for k = 1, 6 do
		last = bent(last, unit(apply(last, l.rest[k])), l.dir[k])
	end
	for k = 3, 7 do
		c += l.dir[k + 1] - l.dir[k]
	end
	local d = l.dir[6]
	c -= d * dot(c, d)
	local under = -apply(last, l.belly)
	under -= d * dot(under, d)
	local much = magnitude(c)
	if much > 0.35 and magnitude(under) > 0.1 then
		local a = math.atan2(dot(d, cross(under, c)), dot(under, c))
		a = l.twist + near(l.twist, a)
		l.turnTo = a > 1.15 * pi and a - 2 * pi or a < -1.15 * pi and a + 2 * pi or a
	end
end

local LIMIT, LIMIT2 = cos(CFG.Bend * DEG), sin(CFG.Bend * DEG)
-- her body as three directions, and where every joint of every arm is
local function build(self: any)
	local a = self.yaw + CFG.Face
	local m: M = { r = -left(a), u = UP, b = -ahead(a) }
	local f, r = ahead(self.yaw), -left(self.yaw)
	local p, q = self.pitch * DEG, self.roll * DEG
	m = spun(spun(m, r, p), f, q)
	self.shell = m
	self.shellPos = self.p + apply({ r = -left(a), u = UP, b = -ahead(a) }, self.shellAt) - UP * (self.deep * U)
	self.head = spun(spun(m, r, self.nod * DEG), UP, self.peer * DEG)
	self.headPos = self.shellPos + apply(m, self.headAt - self.shellAt)
	local s = left(self.yaw)
	for _, l in self.limb do
		local at = self.headPos + apply(self.head, l.root - self.headAt)
		l.node[1] = at
		for k = 1, #l.n do
			local rr, aa = l.rise[k] * DEG, l.aim[k] * DEG
			local d = (f * cos(aa) + s * sin(aa)) * cos(rr) + UP * sin(rr)
			local last = k > 1 and l.dir[k - 1]
			if last and dot(last, d) < LIMIT then -- flesh bends only so far
				local across = d - last * dot(last, d)
				d = last * LIMIT + unit(across) * LIMIT2
			end
			l.dir[k] = d
			at += d * l.long[k]
			l.node[k + 1] = at
		end
	end
end

-- who breaks the sea, and where
local function watch(self: any)
	local t, hard = self.clock, 0
	for i = 1, 7 do
		local l = self.limb[i]
		local tip = l.node[10]
		local over = tip.y > 0
		if over ~= l.over then
			l.over = over
			if t - self.splashAt > 0.35 and hard == 0 then
				self.splash, self.splashAt, hard = create(tip.x, 0, tip.z), t, 1
			end
		end
	end
	local out = self.shellPos.y / U
	self.wet = max(self.mode == "rise" and soft(-6, 8, out) or 0, self.wet * 0.9985)
end

local function tick(self: any, h: number)
	self.clock += h
	local t, b = self.clock, self.blow
	if b and t >= b.at and self.struck < b.at then
		self.splash, self.splashAt, self.struck = b.place, t, t
	end
	if b and t > b.at + (b.id == "drown" and 4 or CFG.Low) then
		self.blow = nil
	end
	if self.mode == "rise" and t - self.since > CFG.Climb + 0.6 then
		begin(self, "stand")
	elseif self.mode == "lights" and self.asked == "up" then
		rise(self)
	elseif (self.mode == "stand" or self.mode == "lights") and self.asked == "down" and not self.blow then
		begin(self, "sink")
	elseif self.mode == "sink" then
		if self.asked == "up" then
			rise(self)
		elseif t - self.since > CFG.Sink + 1 then
			begin(self, "hidden")
			return
		end
	end
	drift(self, h)
	decide(self)
	bend(self, h)
	build(self)
	watch(self)
	self.beat = (self.beat + 1) % 7
	for i = 1, 7 do
		local l = self.limb[i]
		if i == self.beat + 1 then
			wring(l, self.head)
		end
		l.twist, l.twisting = pull(l.twist, l.twisting, l.turnTo, 2.4, 1, h, 0)
	end
	-- the lanterns: bright at leisure, low while the arms close, one slowly fuller before it falls, none before the fall
	for k = 1, 2 do
		local want = (self.dead and 0.05 or self.tired and 0.3 or 0.8) + (self.bare and 0 or 0.12 * wander(self.seed + 40 + k, self.clock * 0.9))
		if b then
			local e = self.clock - b.at
			if b.id == "arms" then
				want = e < 1 and 0.28 or want
			elseif b.id == "lure" then
				want = k == 1 and (e < 1 and 0.25 + 0.95 * soft(-2.3, -0.9, e) or 0.5) or e < 1.6 and 0 or want
			else
				want = e < 2 and 0 or want
			end
		end
		self.light[k] += (want - self.light[k]) * min(1, h * 2.6)
	end
	-- eyes, lids, beak
	local e = b and t - b.at or -100
	if t > self.nextBlink then
		self.blinkAt, self.nextBlink = t, t + 2.5 + 4.5 * hash(self.seed + t)
	end
	if t > self.nextGlance then
		self.nextGlance = t + 0.7 + 2.2 * hash(self.seed + t * 2)
		self.glance = { 9 * (hash(self.seed + t * 3) * 2 - 1), 6 * (hash(self.seed + t * 5) * 2 - 1) }
	end
	for k = 1, 2 do
		self.eye[k] += (self.glance[k] * (1 - self.still) - self.eye[k]) * min(1, h * 16)
	end
	local shut = self.dead and 0.95 or self.tired and 0.55 or b and b.id == "drown" and soft(-3.4, -2.3, e) * (1 - soft(1.2, 2.4, e)) or b and -0.14 * soft(-2, -1.2, e) * (1 - soft(0, 1, e)) or 0.08
	self.lid += (shut - self.lid) * min(1, h * 7)
	local gape = self.dead and 9 or b and (b.id == "arms" and 15 * soft(-0.3, 0.3, e) * (1 - soft(1.2, 2.4, e)) or b.id == "drown" and 17 * soft(-2.8, -0.9, e) * (1 - soft(-0.2, 0.2, e)) or 0) or 0
	self.beak += (gape - self.beak) * min(1, h * 8)
end

function Lantern.step(self: any, t: number, x: number, z: number, yaw: number, _speed: number?, look: V?): any
	self.spot, self.look = create(x, 0, z), look and create(look.x, 0, look.z) or nil
	local to = self.look and self.look - self.spot or create(0, 0, 0)
	self.wantYaw = magnitude(to) > 60 and math.atan2(-to.x, -to.z) or yaw
	if self.mode == "hidden" then
		self.clock = t
		if self.asked == "down" or not self.asked then
			return { x = x, z = z, yaw = 0, lower = 0, hidden = true }
		end
		arrive(self, self.spot, self.wantYaw, self.asked == "up" and "rise" or "lights")
		if self.asked == "up" then
			rise(self)
		end
		build(self)
	end
	local ago = clamp(t - self.clock, 0, 0.25)
	if t - self.clock > 0.25 then
		self.clock = t - 0.25
	end
	local n = math.ceil(ago / CFG.Step - 1e-6)
	for _ = 1, n do
		tick(self, ago / n)
		if self.mode == "hidden" then
			break
		end
	end
	return { x = self.p.x, z = self.p.z, yaw = 0, lower = 0, hidden = self.mode == "hidden" }
end

-- where an arm last broke the sea and how hard, what still runs off her shell, and the moment of her last blow
function Lantern.water(self: any): (V, number, V, number, number)
	local u = self.clock - self.splashAt
	return self.splash, u < 2.6 and max(1 - soft(0.2, 1, u), 0.4 * (1 - soft(1.2, 2.5, u))) or 0, self.shellPos - UP * (4 * U), self.shellPos.y > 0 and self.wet > 0.05 and self.wet or 0, self.struck
end

-- how bright the right and the left lantern burn, 0 to about 1.2
function Lantern.lamps(self: any): { [string]: number }
	return { LampR7 = self.light[1], LampL7 = self.light[2] }
end

---------------------------------------------------------------------- joints for the screen

function Lantern.pose(self: any, out: { number })
	local index = self.index
	local m, g = self.shell, self.head
	local x, y, z, w = quaternion(m.r, m.u, m.b)
	local at, rest = self.shellPos, self.shellAt
	put(out, index.Shell, x, y, z, w, at.x - self.p.x - rest.x, at.y - rest.y, at.z - self.p.z - rest.z)
	child(out, index.Head, m, g)
	local side = create(-cos(CFG.Face), 0, -sin(CFG.Face)) -- to her left, in the rest frame
	local pump = self.full
	turns(out, index.BeakLow, side, 3 + 3 * pump + self.beak)
	turns(out, index.BeakUp, side, -1.5 * pump - 0.45 * self.beak)
	turns(out, index.Hood, side, 2 - 7 * pump - 0.25 * self.beak)
	local blink = exp(-((self.clock - self.blinkAt - 0.14) / 0.1) ^ 2)
	for _, s in { "L", "R" } do
		turns(out, index["Eye" .. s], UP, self.eye[1], side, self.eye[2])
		local lid = self.rig.rest[index["Lid" .. s]]
		local o = create(lid[1] - self.headAt.x, 0, lid[3] - self.headAt.z)
		turns(out, index["Lid" .. s], unit(cross(UP, unit(o))), -4 + 41 * max(blink, self.lid) + 3 * sin(self.clock * 0.7) * (1 - self.still))
	end
	for i, l in self.limb do
		local last, shown = g, g
		for k, n in l.n do
			local now = bent(last, unit(apply(last, l.rest[k])), l.dir[k])
			local wrung = i <= 7 and spun(now, l.dir[k], l.twist * min(1, k / 5)) or now
			child(out, n, shown, wrung)
			last, shown = now, wrung
		end
	end
end

return Lantern
