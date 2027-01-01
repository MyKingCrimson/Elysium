--!strict
-- Purpose: Kishar alive. A crab the size of an island: eight feet that hold the sea floor and carry her, two arms with a mind of their own, a shell that never bends. Moved live, no film, no instances.
-- Dependencies: LeviathanLiving (shared arithmetic), LeviathanRigKishar (joints at rest).
-- Public: the same as LeviathanLiving: new(rig, seed, bare?) -> animal with :stage, :windup, :step, :pose(out), :ready(), :water().
--
-- Lengths in studs, y above the still sea; numbers in the tables below in lengths of 30 studs. The place the server tells is the middle of her shell.
-- Nothing pushes her: she wants to be somewhere, the feet that are farthest from where they belong step there, and the shell hangs on springs between the feet that stand.
-- Her temper: she walks sideways in bursts and freezes, always facing what she wants; one arm feeds while the other threatens. Before a blow everything stops.

local Tools = (require("./LeviathanLiving") :: any).Tools
local soft, hash, wander, pull, quaternion, put, turns = Tools.soft, Tools.hash, Tools.wander, Tools.pull, Tools.quaternion, Tools.put, Tools.turns
local create, dot, cross, magnitude, normalize = vector.create, vector.dot, vector.cross, vector.magnitude, vector.normalize
local sin, cos, exp, abs, min, max, clamp, sqrt, pi = math.sin, math.cos, math.exp, math.abs, math.min, math.max, math.clamp, math.sqrt, math.pi
type V = vector
type M = { r: V, u: V, b: V }

local U = 30
local CFG = {
	Step = 1 / 60,
	Floor = -8, -- where her feet stand
	Deep = 64, -- how far down the slope she waits before she comes, lengths
	Climb = 8.2, Sink = 8, -- seconds to come up the slope, and to go back down it
	Slope = 0.8, -- lengths along for every length up
	Start = 5.5, Stop = 1.2, -- lengths from where she wants to be before she bothers to walk; and how near is near enough
	Turn = { 0.17, 0.03 }, -- the same for turning to the ship, radians
	Walk = 5.4, Haste = 8.5, -- lengths a second
	Spin = 0.34, -- radians a second
	Swing = { 1.25, 0.85 }, -- seconds a foot is in the air: at leisure, in haste
	Lift = 9.5, -- how high a foot goes
	Reach = 4.2, -- lengths a foot may lag behind its place before it steps
	Stare = { 0.6, 2 }, -- seconds an arm rests between two moves
	Low = 3.5, -- seconds a blow leaves her down at the water (LeviathanConfig.Low)
}
-- the angles of an arm: shoulder up and out, elbow up and out, wrist up, finger open, and the turn of the whole hand about its length. All nothing = the approved picture.
type Pose = { number }
local BIG: { [string]: Pose } = {
	show = { 0, 0, 0, 0, 0, 2 },
	guard = { -17, 30, 12, -62, -11, -24 }, -- across her face, like a door
	low = { 10, 43, -30, -10, -46, -18 }, -- hangs in the water beside her, never where the ship lies
	wide = { 9, 50, -40, -18, 52, 4 }, -- thrown out to the side
	high = { -6, 30, 22, -38, 28, 0 },
	warn = { -23, 51, 35, 8, 63, 22, 41 }, -- the one warning of the claw: wide open over the masts and beside her face, all of it in sight from the deck, dead still
	hit = { 4, -8, 8, 2, -15, -10, -33 },
	drag = { -12, -8, -18, -6, -12, -36, -12 },
	fold = { -34, 10, -40, -50, -42, -34 }, -- shut and held low under her face
	rest = { -22, 8, -34, -14, -12, -18 }, -- tired: it lies on the sea
	dead = { -34, 14, -44, -46, -44, -34 },
}
local SMALL: { [string]: Pose } = {
	show = { 0, 0, 0, 0, 0, 0 },
	pick = { -14, 30, 0, -21, -2, -4 }, -- feels along the bottom
	pinch = { -12, 32, -2, -24, -4, -14 },
	feed = { -46, 30, 52, -62, 62, -14 }, -- and carries it to the doors of her mouth
	eye = { -30, -3, 28, -50, 60, -6 }, -- wipes an eye
	wide = { -4, -1, 16, 40, 27, 18 },
	tuck = { 5, 19, -13, -52, 29, -14 },
	up = { 14, -6, -4, 8, 50, 12 },
	hold = { -6, 6, -7, -21, 15, -10 },
	rest = { -14, 14, -10, -10, -8, -10 },
	dead = { -30, 20, 30, -60, 40, -14 },
}
for _, set in { BIG, SMALL } do
	for _, p in set do
		p[7] = p[7] or 0
	end
end
-- what each arm may do next: name, how often, how long it may rest there (0 to 1), seconds the move takes
local MOODS = {
	{ { "show", 3, 1, 2.8 }, { "guard", 2, 0.8, 3.1 }, { "low", 2.2, 1, 3.4 }, { "wide", 1.4, 0.5, 2.6 }, { "high", 1.8, 0.6, 2.9 } },
	{ { "pick", 3, 0.5, 2 }, { "show", 1.4, 0.8, 2.1 }, { "wide", 1.2, 0.5, 1.9 }, { "eye", 0.9, 0.3, 2.2 }, { "up", 1, 0.5, 2 } },
}
local LEGS = { "LegR1", "LegR2", "LegR3", "LegR4", "LegL1", "LegL2", "LegL3", "LegL4" }
-- feet as in the approved picture, ahead and left
local FEET = { { 29.5, -39.57 }, { 9, -44.39 }, { -11, -43.43 }, { -35.5, -34.74 }, { 26.75, 39.57 }, { 11.25, 44.39 }, { -13, 43.43 }, { -33, 34.74 } }
local STAMP = { leg = 5, at = { 47, 17 } } -- which foot she stamps with, and where it comes down: ahead, left
local CLAW = { 65.33, 6.33 } -- where the pincer shuts on the told moment, measured on the moving body: ahead, left (LeviathanData has the same in studs)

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
local X, Y, Z = create(1, 0, 0), create(0, 1, 0), create(0, 0, 1)
-- the turn that carries the frame (d, n) onto the frame (d2, n2)
local function carry(d: V, n: V, d2: V, n2: V): M
	n, n2 = unit(n - d * dot(n, d)), unit(n2 - d2 * dot(n2, d2))
	local s, s2 = cross(d, n), cross(d2, n2)
	return { r = d2 * d.x + n2 * n.x + s2 * s.x, u = d2 * d.y + n2 * n.y + s2 * s.y, b = d2 * d.z + n2 * n.z + s2 * s.z }
end

local Crab = {}
Crab.__index = Crab
local STANDS = { measure = true, hunt = true, slack = true, carcass = true }

function Crab.new(rig: any, seed: number, bare: boolean?): any
	local self = setmetatable({
		rig = rig, seed = seed % 997 * 3.77, bare = bare == true, calm = false, clock = 0, mode = "hidden", since = 0, asked = nil :: string?, tired = false, dead = false,
		spot = create(0, 0, 0), look = nil :: V?, wantYaw = 0, deep = CFG.Deep, -- the floor under her, lengths below where she stands
		plan = create(0, 0, 0), vel = create(0, 0, 0), yaw = 0, spin = 0, walking = false, turning = false, nextGo = 0, -- where she wants her shell to be carried
		p = create(0, 0, 0), v = create(0, 0, 0), heading = 0, headingRate = 0, -- the shell itself: x, y, z
		pitch = 0, pitchRate = 0, roll = 0, rollRate = 0, high = 0, highRate = 0, lean = 0, tilt = 0, jolt = 0, still = 0, breath = 0, chew = 0,
		foot = {} :: any, arm = {} :: any, blow = nil :: any, low = -100, wet = 0, splash = create(0, 0, 0), splashAt = -100, struck = -100,
		tail = {} :: any, flick = -100, nextFlick = 0, eyes = {} :: any, blink = { -100, -100 }, nextBlink = 0, shift = 0, doors = 0, push = create(0, 0, 0), was = create(0, 0, 0), body = { r = X, u = Y, b = Z } :: M,
		index = {} :: { [string]: number }, chain = {} :: any,
	}, Crab)
	for i, name in rig.names do
		self.index[name] = i
	end
	local function at(name: string): V
		local h = rig.rest[self.index[name]]
		return create(h[1], h[2], h[3])
	end
	self.at = at
	self.middle = at("Body")
	for i, name in LEGS do
		local f = FEET[i]
		local foot = create(-f[2], CFG.Floor, -f[1]) * U
		local hip, knee, ankle = at(name .. "A"), at(name .. "C"), at(name .. "D")
		local long = { magnitude(knee - hip), magnitude(ankle - knee), magnitude(foot - ankle) }
		local d = unit(foot - ankle)
		local out = unit(create(foot.x - hip.x, 0, foot.z - hip.z))
		self.foot[i] = {
			n = { self.index[name .. "A"], self.index[name .. "B"], self.index[name .. "C"], self.index[name .. "D"] },
			home = foot, hip = hip, long = long, d1 = unit(knee - hip), d2 = unit(ankle - knee), d3 = d, normal = unit(cross(knee - hip, foot - knee)),
			lean = math.atan2(dot(d, out), -d.y), -- how far the last joint leans outwards at rest
			at = foot, from = foot, to = foot, t0 = -1, t1 = -1, up = 0, air = false, side = i <= 4 and -1 or 1, row = (i - 1) % 4, ok = 0, load = 1, lag = 0, curl = 0, curlRate = 0,
		}
	end
	for s, set in { { "ArmL", BIG }, { "ArmR", SMALL } } :: any do
		local name = set[1]
		local q = { at(name .. "A"), at(name .. "B"), at(name .. "C"), at(name .. "D") }
		local cl, up = s == 1 and create(0.36, -0.42, -0.86) or create(-0.30, -0.52, -0.80), s == 1 and create(-0.1, 1, -0.25) or create(-0.1, 0.85, -0.45)
		local axis = {}
		for k = 1, 3 do
			axis[k] = unit(cross(q[k + 1] - q[k], UP))
		end
		axis[4], axis[5] = unit(cross(up, cl)), unit(cl)
		self.arm[s] = { name = name, set = set[2], q = q, axis = axis, side = s == 1 and 1 or -1, n = { self.index[name .. "A"], self.index[name .. "B"], self.index[name .. "C"], self.index[name .. "D"] },
			a = table.create(7, 0), v = table.create(7, 0), from = table.clone(set[2].show), goal = table.clone(set[2].show), pose = "show", t0 = -100, long = 1, next = 0, n_ = 0, rest = 1, meal = 0 }
		self.arm[s].a[6] = -20
	end
	-- the same arithmetic as in LeviathanHunt
	self.land = { claw = { CLAW[1] * U, CLAW[2] * U }, stamp = { STAMP.at[1] * U, STAMP.at[2] * U } }
	for i = 1, 9 do
		self.tail[i] = { n = self.index["Tail" .. (i - 1)], a = 0, av = 0, b = 0, bv = 0 }
	end
	for i = 1, 2 do
		self.eyes[i] = { a = 0, av = 0, b = 0, bv = 0, to = { 0, 0 }, next = 0 }
	end
	return self
end

---------------------------------------------------------------------- where she stands

local function begin(self: any, mode: string)
	self.mode, self.since = mode, self.clock
end

local function home(self: any, f: any, p: V, yaw: number): V
	local h = f.home
	return create(p.x, 0, p.z) - left(yaw) * h.x - ahead(yaw) * h.z + UP * ((CFG.Floor - self.deep) * U)
end

local function arrive(self: any, place: V, yaw: number)
	self.deep = CFG.Deep
	self.yaw, self.heading, self.spin, self.headingRate = yaw, yaw, 0, 0
	self.plan = place - ahead(yaw) * (CFG.Deep * CFG.Slope * U)
	self.vel, self.v = create(0, 0, 0), create(0, 0, 0)
	self.p = create(self.plan.x, (24 - CFG.Deep) * U, self.plan.z)
	self.was = self.p
	self.pitch, self.roll, self.high, self.wet, self.blow = 46, 0, 0, 0, nil
	for i, f in self.foot do
		f.at, f.air, f.t1, f.ok = home(self, f, self.plan, yaw), false, -1, self.clock + hash(self.seed + i) * 0.5
		f.at += ahead(yaw) * (4 * U * (hash(self.seed + i * 3) - 0.5))
	end
	for s, arm in self.arm do
		local low = s == 1 and "rest" or "tuck"
		arm.from, arm.goal, arm.pose = table.clone(arm.set[low]), table.clone(arm.set[low]), low
	end
	begin(self, "rise")
end

function Crab.stage(self: any, stage: string, _t: number)
	self.asked = STANDS[stage] and "up" or "down"
	self.tired, self.dead = stage == "slack" or stage == "carcass", stage == "carcass"
	if self.tired then
		self.blow = nil
	end
end

function Crab.ready(self: any): boolean
	return self.mode == "stand" and self.blow == nil and not self.tired and self.clock - self.since > 0.5
end

function Crab.windup(self: any, id: string, x: number, z: number, seconds: number, t: number)
	if self.mode ~= "stand" or self.tired then
		return
	end
	local d = create(x - self.spot.x, 0, z - self.spot.z) -- the same line LeviathanHunt lays her hitboxes on
	d = magnitude(d) < 1 and ahead(self.wantYaw) or normalize(d)
	local b: any = { id = id, at = t + seconds, told = t, place = create(x, 0, z), yaw = math.atan2(-d.x, -d.z), stand = create(self.plan.x, 0, self.plan.z) }
	local land = self.land[id]
	if land then
		b.yaw -= math.atan2(land[2], land[1]) -- it comes down a little to one side of where she faces
		b.stand = b.place - ahead(b.yaw) * land[1] - left(b.yaw) * land[2]
	end
	self.blow = b
end

---------------------------------------------------------------------- will

local function go(self: any, s: number, name: string, long: number, sharp: number?)
	local arm = self.arm[s]
	if arm.pose == name then
		return
	end
	for k = 1, 7 do
		arm.from[k] = arm.from[k] + (arm.goal[k] - arm.from[k]) * (arm.k or 1)
	end
	arm.pose, arm.goal, arm.t0, arm.long, arm.sharp, arm.k = name, table.clone(arm.set[name]), self.clock, long, sharp, 0
end

-- each arm decides for itself
local function fancy(self: any, s: number)
	local arm = self.arm[s]
	if self.clock < arm.next then
		return
	end
	arm.n_ += 1
	local k = self.seed + s * 41 + arm.n_ * 2.9
	local name, rest, long
	if arm.meal > 0 then -- picks something up, carries it to her mouth, goes back for more
		name = ({ "pinch", "feed", "pick", "pinch", "feed" })[6 - arm.meal]
		arm.meal -= 1
		rest, long = name == "feed" and 1.1 + hash(k) or 0.15 + 0.4 * hash(k), name == "pinch" and 0.45 or 1.9
	else
		local sum, pick = 0, nil
		for _, m in MOODS[s] do
			sum += m[1] ~= arm.pose and m[2] :: number or 0
		end
		local at = hash(k) * sum
		for _, m in MOODS[s] do
			if m[1] ~= arm.pose and not pick then
				at -= m[2] :: number
				pick = at <= 0 and m or nil
			end
		end
		pick = pick or MOODS[s][1]
		name, long = pick[1], (pick[4] :: number) * (0.85 + 0.4 * hash(k + 1))
		rest = CFG.Stare[1] + (CFG.Stare[2] - CFG.Stare[1]) * (pick[3] :: number) * hash(k + 2)
		if abs(rest - arm.rest) < 0.3 then
			rest = rest > 1.2 and rest - 0.5 or rest + 0.5
		end
		arm.rest = rest
		if name == "pick" then
			arm.meal, rest = 5, 0.2
		end
	end
	go(self, s, name, long)
	for q = 1, 5 do -- never twice the same
		arm.goal[q] += (hash(k + 5 + q) * 2 - 1) * (arm.meal > 0 and 3 or 7)
	end
	arm.next = self.clock + long + rest
end

-- what the shell should do in a blow: how high, how far ahead it is thrown, pitch and roll
local function act(self: any): (number, number, number, number, number)
	local t, b = self.clock, self.blow
	local after = t - self.low
	if b == nil then
		if self.dead then
			return -15.5, 0, 3, 8, 1.4
		elseif self.tired then
			return -12.5 + 1.1 * sin(self.breath * 0.8), 0, 4, 2, 1.6
		end
		return -8 * soft(-0.6, 0, -after + CFG.Low - 0.6) * (after < CFG.Low and after >= 0 and 1 or 0), 0, 0, 0, 2.6
	end
	local e = t - b.at
	local late = clamp((e - 0.05) / 1.3, 0, 1) -- she settles late, and rocks once more
	late = (1 - late) * (1 + 0.25 * sin(e * 7) * (e > 0 and 1 or 0))
	if b.id == "claw" then -- down and away from the great arm like a bow that is drawn; then all of her goes after the claw
		local r = soft(-2.9, -1.3, e)
		local h = e > -0.45 and clamp((e + 0.45) / 0.5, 0, 1) ^ 1.7 or 0
		return -7.5 * r - 6.5 * h * late - 1.5 * h, -6.5 * r + 14 * h, 8 * r - 23 * h * (0.45 + 0.55 * late), 13 * r - 25 * h * (0.25 + 0.75 * late), e > -0.45 and 12 or 3.4
	elseif b.id == "stamp" then -- off the leg that strikes, and down on it with the whole shell
		local r = soft(-3, -1.35, e)
		local h = e > -0.4 and clamp((e + 0.4) / 0.45, 0, 1) ^ 1.7 or 0
		return -4 * r - 9 * h * late, -5 * r + 9 * h, 9 * r - 17 * h * (0.4 + 0.6 * late), 14 * r - 24 * h * (0.2 + 0.8 * late), e > -0.4 and 12 or 3.4
	end
	-- the whole shore: first as high as her legs are long, then she lets go of it
	local r = soft(-3.3, -1.35, e)
	local h = e > -0.55 and clamp((e + 0.55) / 0.55, 0, 1) ^ 2 or 0
	return 9 * r - 17.5 * h, -3 * r + 7 * h, 6 * r - 18 * h, 0, e > -0.55 and 11 or 3.4
end

---------------------------------------------------------------------- walking

local function steer(self: any, h: number)
	local t, b = self.clock, self.blow
	local goal, yaw = self.spot, self.wantYaw
	local fast, spin = CFG.Walk * U, CFG.Spin
	if self.mode == "rise" then
		local k = clamp((t - self.since) / CFG.Climb, 0, 1)
		self.deep = CFG.Deep * (1 - k)
		goal = self.spot - ahead(yaw) * (self.deep * CFG.Slope * U)
		self.plan, self.walking = goal, true
	elseif self.mode == "sink" then
		self.deep = CFG.Deep * soft(0, 1, (t - self.since) / CFG.Sink) ^ 1.3
		goal = self.left - ahead(self.yaw) * (self.deep * CFG.Slope * U)
		yaw = self.yaw
		self.plan, self.walking = goal, true
	elseif b then
		goal, yaw = b.stand, b.yaw
		fast, spin = CFG.Haste * U, 0.7
		self.walking, self.turning = t < b.at - 1.45, t < b.at - 1.45
	elseif self.tired then
		self.walking, self.turning = false, false
	end
	local to = goal - create(self.plan.x, 0, self.plan.z)
	local far = magnitude(to) / U
	local off = near(self.yaw, yaw)
	if not b and self.mode == "stand" and not self.tired then -- she lets it get away a little, looks at it, and is there at once
		if not self.walking and far > CFG.Start and t > self.nextGo then
			self.walking = true
		elseif self.walking and far < CFG.Stop then
			self.walking = false
			self.nextGo = t + 0.5 + 1.4 * hash(self.seed + t)
		end
		if not self.turning and abs(off) > CFG.Turn[1] then
			self.turning = true
		elseif self.turning and abs(off) < CFG.Turn[2] then
			self.turning = false
		end
		if t - self.low < CFG.Low then
			self.walking, self.turning = false, false
		end
	end
	local want = self.walking and far > 0.1 and to * (min(fast, far * U * 2.2) / (far * U)) or create(0, 0, 0)
	if self.mode == "stand" then
		self.vel += (want - self.vel) * min(1, h * (self.walking and 2.4 or 5))
		self.plan += self.vel * h
	end
	local rate = self.turning and clamp(off * 1.8, -spin, spin) or 0
	self.spin += (rate - self.spin) * min(1, h * 3)
	self.yaw += self.spin * h
end

local function tread(self: any, h: number)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -99
	local speed = magnitude(self.vel) / U
	if self.mode ~= "stand" then
		speed = CFG.Haste
	end
	local flying = 0
	for _, f in self.foot do
		flying += f.air and 1 or 0
	end
	local most = speed > 2 and 4 or 3
	local hold = b and e > -1.5 and e < 0.9 or self.dead
	local long = CFG.Swing[1] + (CFG.Swing[2] - CFG.Swing[1]) * clamp(speed / CFG.Haste, 0, 1)
	-- the feet that lag most go first, never two neighbours at once; and whoever lags less than the foot beside it lets that one go first, or it would never get its turn
	for i, f in self.foot do
		f.lag = f.air and 0 or magnitude(f.at - home(self, f, self.plan, self.yaw)) / U / (speed > 0.8 and CFG.Reach or CFG.Reach * 0.55)
	end
	for _ = 1, 2 do
		local pick, worst = nil, 1
		for i, f in self.foot do
			if not f.air and not hold and flying < most and t > f.ok and f.lag > worst then
				local free = true
				for _, n in { f.row > 0 and i - 1 or 0, f.row < 3 and i + 1 or 0, (i + 3) % 8 + 1 } do
					local beside = self.foot[n]
					free = free and not (beside and (beside.air or beside.lag > f.lag * 1.25))
				end
				if free then
					pick, worst = f, f.lag
				end
			end
		end
		if pick then
			pick.air, pick.t0, pick.t1, pick.from = true, t, t + long * (0.9 + 0.25 * hash(self.seed + t * 7)), pick.at
			pick.lag = 0
			flying += 1
		end
	end
	if self.mode == "stand" and not b and not self.dead and speed < 0.4 and flying == 0 and t > self.shift then -- standing still is never quite still: now and then one foot feels for a better place
		local f = self.foot[1 + math.floor(hash(self.seed + t) * 8) % 8]
		self.shift = t + 1.2 + 2.6 * hash(self.seed + t * 3)
		f.air, f.t0, f.t1, f.from = true, t, t + CFG.Swing[1] * 1.15, f.at
	end
	local sway, tip, held = 0, 0, 0
	for i, f in self.foot do
		local stamp = b and b.id == "stamp" and i == STAMP.leg
		if stamp and not f.stamp and e > -2.9 then
			f.stamp, f.air, f.from = true, true, f.at
		end
		if f.stamp then -- up as high as her shell, held, and straight down on the told place
			local place = b and b.place + UP * (CFG.Floor * U) or f.to
			local over = soft(-2.9, -1.35, e)
			local down = clamp((e + 0.38) / 0.38, 0, 1) ^ 2.1
			local high = 33 * soft(-2.9, -1.5, e) * (1 - down)
			local aside = b and (ahead(self.yaw) * -7 + left(self.yaw) * 4) * (U * (1 - soft(-0.45, -0.05, e))) or create(0, 0, 0)
			if not stamp or e >= 0 then
				f.at, f.air, f.stamp, f.up, f.ok = place, false, false, 0, t + 1.6
				self.jolt, self.splash, self.splashAt = 1, place, t
			else
				f.at = f.from + (place + aside - f.from) * over + UP * (high * U)
				f.up = min(1, high / 8) * 0.75
			end
		elseif f.air then
			local q = clamp((t - f.t0) / (f.t1 - f.t0), 0, 1)
			-- where it belongs when it comes down, and half a stride more
			local to = home(self, f, self.plan + self.vel * ((f.t1 - t) + long * 0.55), self.yaw + self.spin * (f.t1 - t + long * 0.5))
			to += (ahead(self.yaw) * (hash(i + f.t0) - 0.5) + left(self.yaw) * (hash(i * 2 + f.t0) - 0.5)) * (1.5 * U)
			if self.mode ~= "stand" then
				local on = ahead(self.yaw) * ((f.t1 - t + long * 0.55) * CFG.Deep * CFG.Slope / CFG.Climb * U * (self.mode == "rise" and 1 or -1))
				to += on + UP * ((self.mode == "rise" and 1 or -1) * (f.t1 - t + long * 0.4) * CFG.Deep / CFG.Climb * U)
				to = create(to.x, min(to.y, CFG.Floor * U), to.z)
			end
			f.to = f.to and q > 0.02 and f.to + (to - f.to) * min(1, h * 14 * (1 - q)) or to
			-- it peels off the floor, swings, feels for its place, and only then takes the weight
			local k = soft(0.08, 0.8, q)
			local far = magnitude(f.to - f.from) / U
			local lift = CFG.Lift * clamp(far / 8, 0.45, 1) * sin(pi * min(1, q / 0.86) ^ 0.85) ^ 1.7 + 1.1 * soft(0.5, 0.8, q) * (1 - soft(0.86, 1, q) ^ 2)
			f.at, f.up = f.from + (f.to - f.from) * k + UP * (max(0, lift) * U), sin(pi * q)
			if q >= 1 then
				f.at, f.air, f.up, f.ok = f.to, false, 0, t + 0.25
				self.jolt = max(self.jolt, 0.22 + 0.2 * clamp(far / 10, 0, 1))
				if t - self.splashAt > 0.5 and self.deep < 3 then
					self.splash, self.splashAt = f.at, t
				end
			end
		end
		-- a foot in the air carries nothing: the shell sinks and leans towards it
		f.load += ((f.air and 0 or 1) - f.load) * min(1, h * 7)
		held += 1 - f.load
		sway += (1 - f.load) * f.side
		tip += (1 - f.load) * (1.5 - f.row)
	end
	self.lean, self.tilt, self.held = sway, tip, held
end

local function carryShell(self: any, h: number)
	local t, b = self.clock, self.blow
	-- the middle of the feet that stand, measured against where they belong
	local mid, sum, y = create(0, 0, 0), 0, 0
	for _, f in self.foot do
		local w = f.load + 0.05
		local o = f.at - home(self, f, self.plan, self.yaw)
		if f.stamp then
			w = 0
		end
		mid += create(o.x, 0, o.z) * w
		y += (f.at.y - CFG.Floor * U) * w
		sum += w
	end
	mid /= sum
	y /= sum
	local lag = b and soft(-1.6, -0.7, t - b.at) or 0
	local high, fore, pitch, roll, w = act(self)
	local breathe = self.dead and 0 or (1.15 + (self.tired and 0.7 or 0)) * sin(self.breath) * (1 - self.still)
	local want = self.plan + mid * (0.5 * (1 - lag)) + ahead(self.yaw) * (fore * U)
	local heavy = 3.1 + (b and w - 2 or 0)
	local a = (create(want.x, 0, want.z) - create(self.p.x, 0, self.p.z)) * (heavy * heavy) + (self.mode == "stand" and self.vel or create(0, 0, 0)) * (1.3 * heavy)
	self.v += (create(a.x, 0, a.z) - create(self.v.x, 0, self.v.z) * (1.3 * heavy)) * h
	local goal = (24 + high + breathe - 0.5 * self.held + 0.5 * wander(self.seed + 2, t * 0.23) * (1 - self.still)) * U + y
	local vy = self.v.y + ((goal - self.p.y) * w * w * 1.6 - 1.5 * w * self.v.y) * h - self.jolt * 26 * (h * 60)
	self.jolt *= exp(-h * 22)
	self.v = create(self.v.x, vy, self.v.z)
	self.p += self.v * h
	if b and b.stand and self.land[b.id] and t > b.at - 0.5 and t < b.at + 0.05 then -- the last of the way is exact: the unseen shapes and the told place agree
		local off = create(want.x - self.p.x, 0, want.z - self.p.z)
		self.p += off * min(1, h * 10)
	end
	local acc = (self.v - self.was) / h
	local m = magnitude(acc)
	acc = m > 1500 and acc * (1500 / m) or acc
	self.push += (acc - self.push) * min(1, h * 10)
	self.was = self.v
	local slope = self.mode == "rise" and 46 * soft(6, 34, self.deep) or self.mode == "sink" and 13 * soft(0, 20, self.deep) or 0
	local calm = 1 - self.still
	local nod = (1.7 * wander(self.seed + 7, t * 0.19) + 0.7 * sin(self.breath + 1)) * calm
	local heave = self.mode == "rise" and soft(40, 26, self.deep) * soft(0, 5, self.deep) * 6.5 * sin((t - self.since) * 2.9) or 0 -- legs push in turn
	local rock = 2.4 * wander(self.seed + 8, t * 0.17) * calm + heave
	local stiff = b and w * 1.25 or 2.9
	self.pitch, self.pitchRate = pull(self.pitch, self.pitchRate, pitch + slope + nod - 0.75 * self.tilt - dot(self.push, ahead(self.yaw)) * 0.004, stiff, 0.55, h, 0)
	self.roll, self.rollRate = pull(self.roll, self.rollRate, roll + rock - 1.05 * self.lean + dot(self.push, left(self.yaw)) * 0.004, stiff, 0.55, h, 0)
	self.headingRate += ((near(self.heading, self.yaw) * 9) - 4.6 * (self.headingRate - self.spin)) * h
	self.heading += self.headingRate * h
	local r, f = -left(self.heading), ahead(self.heading)
	local c, s = cos(self.pitch * pi / 180), sin(self.pitch * pi / 180)
	local fwd, up = f * c + UP * s, UP * c - f * s
	c, s = cos(self.roll * pi / 180), sin(self.roll * pi / 180)
	self.body = { r = r * c - up * s, u = up * c + r * s, b = -fwd }
end

---------------------------------------------------------------------- arms, face, tail

local function arms(self: any, h: number)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -99
	for s, arm in self.arm do
		local w, z = s == 1 and 4.2 or 5.6, 0.62
		if self.dead then
			go(self, s, "dead", 4)
			w = 1.6
		elseif self.mode == "rise" then
			local out = t - self.since > (s == 1 and 5.9 or 7.3) -- her face comes up alone; then one claw breaks out beside it, then the other
			go(self, s, out and (s == 1 and "wide" or "up") or (s == 1 and "rest" or "tuck"), out and 1.5 or 0.1)
			arm.next = t + 0.6 + s
		elseif self.tired or self.mode == "sink" then
			go(self, s, self.mode == "sink" and s == 1 and "guard" or "rest", 3)
			arm.next = t + 1
		elseif b then
			arm.meal = 0
			if b.id == "claw" then
				if s == 1 then
					if e < -0.53 then
						go(self, 1, "warn", 1.15 + max(0, -2.5 - e))
						w = 7
					elseif e < 1.1 then
						go(self, 1, "hit", 0.4, 1.8)
						w, z = 24, 0.8
					else
						go(self, 1, "drag", 1)
					end
				else
					go(self, 2, e < -0.42 and "hold" or "tuck", 1)
				end
			elseif b.id == "stamp" then
				go(self, s, s == 2 and "hold" or "fold", 1.3) -- the arm out of the way: a claw and a stamp are never mistaken
			else
				local up = e < -0.5
				go(self, s, up and "wide" or s == 1 and "low" or "pick", up and 1.8 or 0.7)
			end
			arm.next = t + 1.2 + s * 0.7
		elseif t - self.low > CFG.Low * 0.8 or s == 2 then
			fancy(self, s)
		end
		local k = clamp((t - arm.t0) / arm.long, 0, 1)
		arm.k = arm.sharp and k ^ arm.sharp or k * k * (3 - 2 * k)
		-- the shoulder begins, the finger comes last; what the shell does throws the whole arm
		local up, out = dot(self.push, self.body.u), dot(self.push, self.body.r) * arm.side
		local calm = (1 - self.still) * (self.dead and 0 or 1)
		for q = 1, 7 do
			local late = arm.sharp and 0 or 0.055 * (q - 1)
			local kq = clamp((k - late) / (1 - late), 0, 1)
			kq = arm.sharp and kq ^ arm.sharp or kq * kq * (3 - 2 * kq)
			if arm.sharp and q == 6 then
				kq = soft(0.72, 1, k) -- the claw shuts at the very end
			end
			local to = arm.from[q] + (arm.goal[q] - arm.from[q]) * kq
			to += calm * ((q >= 6 and 3.5 or 2.2) * wander(self.seed + 20 * s + q * 3, t * 0.33) + 0.9 * sin(self.breath + 0.5 * q))
			if q == 6 and s == 2 and arm.pose == "feed" and k >= 1 then
				to += 9 * max(0, sin(t * 7)) -- picks it apart
			elseif q == 6 and s == 1 and arm.pose == "drag" then
				to -= 5 * max(0, sin(t * 3))
			end
			arm.a[q], arm.v[q] = pull(arm.a[q], arm.v[q], to, w * (1.08 - 0.03 * q), z, h, clamp(q % 2 == 1 and -up or -out, -900, 900) * (q >= 6 and 0 or arm.sharp and 0 or 0.035))
			arm.a[q] = clamp(arm.a[q], q == 6 and -37 or -66, q == 6 and 24 or 66)
		end
	end
end

local function face(self: any, h: number)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -99
	local hold = b and soft(-1.28, -1.12, e) * (1 - soft(-0.46, -0.4, e)) or 0
	self.still += (max(hold, self.dead and 1 or 0) - self.still) * min(1, h * 16)
	local calm = 1 - self.still
	self.breath += h * (self.tired and 1.9 or 1.15) * calm
	self.chew += h * (self.arm[2].pose == "feed" and 6.5 or 2.1) * calm
	local look = b and b.place or self.look or self.p + ahead(self.yaw) * 1500
	local d = look - self.p
	local flat = near(self.heading, math.atan2(-d.x, -d.z)) * 180 / pi
	if t > self.nextBlink then
		self.nextBlink = t + 1.5 + 5 * hash(self.seed + t)
		local k = hash(self.seed + t * 3)
		self.blink[k < 0.55 and 1 or 2] = t
		if k > 0.85 then
			self.blink[1] = t + 0.18
		end
	end
	for i, eye in self.eyes do
		if t > eye.next then -- each eye looks for itself, in jumps
			local k = self.seed + t + i * 9
			eye.next = t + 0.35 + 2 * hash(k) ^ 1.5
			local away = not b and hash(k + 1) < 0.5 and 1 or 0.15
			eye.to[1], eye.to[2] = 34 * (hash(k + 2) * 2 - 1) * away, 20 * (hash(k + 3) * 2 - 1) * away
		end
		local fold = soft(0, 0.16, t - self.blink[i]) * (1 - soft(0.3, 0.75, t - self.blink[i])) * calm -- a crab shuts an eye by laying it down
		eye.a, eye.av = pull(eye.a, eye.av, clamp(flat * 0.6, -28, 28) + eye.to[1] * calm, 15, 0.7, h, 0)
		eye.b, eye.bv = pull(eye.b, eye.bv, self.dead and 40 or eye.to[2] * calm - 10 * self.still + 46 * fold, 15, 0.75, h, 0)
	end
	self.doors += ((self.dead and 20 or b and 24 or self.arm[2].pose == "feed" and 22 or 4) - self.doors) * min(1, h * 3)
	-- the tail trails after her and now and then beats
	if t > self.nextFlick then
		self.nextFlick = t + 7 + 9 * hash(self.seed + t)
		self.flick = (self.dead or b) and -100 or t
	end
	local beat = t - self.flick
	local side, up = dot(self.push, self.body.r), dot(self.push, self.body.u)
	for i, l in self.tail do
		local late = t - 0.3 * i
		local curl = beat < 3 and 11 * soft(0.1 * i, 0.1 * i + 0.35, beat) * (1 - soft(0.1 * i + 0.5, 0.1 * i + 1.6, beat)) or 0
		local ta = (2.2 * sin(0.95 * late + self.seed) + 2.4 * wander(self.seed + 60, late * 0.4)) * calm + curl + (self.tired and -3 or 0) + (b and b.id == "tilt" and -5 * soft(-3, -1.4, e) or 0)
		local tb = (1.4 + 0.5 * i) * sin(0.7 * late) * calm - self.headingRate * 9
		l.a, l.av = pull(l.a, l.av, ta, 5.5 - 0.3 * i, 0.5, h, clamp(up, -900, 900) * 0.02)
		l.b, l.bv = pull(l.b, l.bv, tb, 5 - 0.3 * i, 0.5, h, clamp(side, -900, 900) * 0.02)
	end
end

---------------------------------------------------------------------- the clock

local function tick(self: any, h: number)
	self.clock += h
	local t, b = self.clock, self.blow
	if b and t > b.at + 1.5 then
		self.blow = nil
		self.nextGo = t + 1
	elseif b and t >= b.at and self.low < b.at then
		self.low = t
		self.jolt = max(self.jolt, 0.8)
		self.splash, self.splashAt, self.struck = b.place, t, t
	end
	if self.mode == "rise" and t - self.since > CFG.Climb then
		self.deep = 0
		self.vel = ahead(self.yaw) * (CFG.Deep * CFG.Slope / CFG.Climb * U * 0.6)
		begin(self, "stand")
	elseif self.mode == "stand" and self.asked == "down" and not self.blow then
		self.left = create(self.plan.x, 0, self.plan.z)
		begin(self, "sink")
	elseif self.mode == "sink" and t - self.since > CFG.Sink + 0.4 then
		begin(self, "hidden")
		return
	elseif self.mode == "sink" and self.asked == "up" and t - self.since < 1 then
		self.deep = 0
		begin(self, "stand")
	end
	steer(self, h)
	tread(self, h)
	carryShell(self, h)
	face(self, h)
	arms(self, h)
end

function Crab.step(self: any, t: number, x: number, z: number, yaw: number, _speed: number?, look: V?): any
	self.spot, self.look = create(x, 0, z), look and create(look.x, 0, look.z) or nil
	local to = self.look and self.look - self.spot or create(0, 0, 0)
	self.wantYaw = magnitude(to) > 60 and math.atan2(-to.x, -to.z) or yaw
	if self.mode == "hidden" then
		self.clock = t
		if self.asked ~= "up" then
			return { x = x, z = z, yaw = 0, lower = 0, hidden = true }
		end
		arrive(self, self.spot, self.wantYaw)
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

-- where a foot or a claw last broke the sea and how hard, and what still runs off her shell
function Crab.water(self: any): (V, number, V, number)
	local u = self.clock - self.splashAt
	local up = self.mode == "rise" and soft(-2, 14, self.p.y / U - 6) or 0
	self.wet = max(up, self.wet * 0.9985)
	-- what was thrown up comes down late
	return self.splash, u < 3.4 and max(1 - soft(0.3, 1.2, u), 0.45 * (1 - soft(1.5, 3.3, u))) or 0, self.p + ahead(self.heading) * (20 * U) + UP * (-6 * U), self.p.y > 0 and max(up, self.wet > 0.05 and self.wet or 0) or 0, self.struck
end

---------------------------------------------------------------------- joints for the screen

local function child(out: { number }, n: number, p: M, c: M, x: number?, y: number?, z: number?)
	local a, b, d = p.r, p.u, p.b
	local i, j, k, w = quaternion(create(dot(a, c.r), dot(b, c.r), dot(d, c.r)), create(dot(a, c.u), dot(b, c.u), dot(d, c.u)), create(dot(a, c.b), dot(b, c.b), dot(d, c.b)))
	put(out, n, i, j, k, w, x or 0, y or 0, z or 0)
end

-- a leg from the hip to where its foot is: the last joint chooses its slant, the other two bend between
local function leg(self: any, out: { number }, f: any)
	local m = self.body
	local hip = self.p + apply(m, f.hip - self.middle)
	local foot = f.at
	local flat = create(foot.x - hip.x, 0, foot.z - hip.z)
	local away = unit(flat)
	local want = apply(m, create(f.home.x - f.hip.x, 0, f.home.z - f.hip.z))
	if dot(away, want) < 0 or magnitude(flat) < 3 * U then
		away = unit(create(want.x, 0, want.z))
	end
	local curl = self.dead and min(1, (self.clock - self.low) * 0.1) or 0
	local a = clamp(f.lean + 0.6 * (magnitude(flat) / max(1, magnitude(create(f.home.x - f.hip.x, 0, f.home.z - f.hip.z))) - 1) - 0.55 * f.up - 0.9 * curl, -0.9, 0.9)
	local d3 = away * sin(a) - UP * cos(a)
	local ankle = foot - d3 * f.long[3]
	local to = ankle - hip
	local far = magnitude(to)
	local l1, l2 = f.long[1], f.long[2]
	f.short = max(0, far - (l1 + l2) * 0.995)
	local long = clamp(far, abs(l1 - l2) * 1.05, (l1 + l2) * 0.995)
	local d = to / max(far, 1)
	local normal = cross(away, UP)
	local flip = dot(normal, apply(m, f.normal)) < 0 and -1 or 1
	normal = unit(normal * flip)
	local c = clamp((l1 * l1 + long * long - l2 * l2) / (2 * l1 * long), -1, 1)
	local rise = cross(normal, d)
	rise = rise.y < 0 and -rise or rise
	local d1 = d * c + rise * sqrt(1 - c * c)
	local knee = hip + d1 * l1
	local d2 = unit(hip + d * long - knee)
	local a1, a2, a3 = carry(f.d1, f.normal, d1, normal), carry(f.d2, f.normal, d2, normal), carry(f.d3, f.normal, d3, normal)
	child(out, f.n[1], m, a1)
	put(out, f.n[2], 0, 0, 0, 1, 0, 0, 0)
	child(out, f.n[3], a1, a2)
	child(out, f.n[4], a2, a3)
	f.knee, f.ankle = knee, ankle
end

function Crab.pose(self: any, out: { number })
	local m, index = self.body, self.index
	local h = self.middle
	local x, y, z, w = quaternion(m.r, m.u, m.b)
	put(out, index.Body, x, y, z, w, -h.x, self.p.y - h.y, -h.z)
	for _, f in self.foot do
		leg(self, out, f)
	end
	for _, arm in self.arm do
		local a, s = arm.a, arm.side
		turns(out, arm.n[1], arm.axis[1], a[1], UP, a[2] * s)
		turns(out, arm.n[2], arm.axis[2], a[3], UP, a[4] * s)
		turns(out, arm.n[3], arm.axis[3], a[5], arm.axis[5], a[7] * s)
		turns(out, arm.n[4], arm.axis[4], -a[6])
	end
	local pump, LEFT, BACK = sin(self.breath * 1.3), create(-1, 0, 0), create(0, 0, -1)
	local calm = 1 - self.still
	for i, side in { "L", "R" } do
		local s, eye = i == 1 and 1 or -1, self.eyes[i]
		turns(out, index["Stalk" .. side], UP, eye.a * 0.35, LEFT, eye.b * 0.5)
		turns(out, index["Stalk" .. side .. "2"], UP, eye.a * 0.65, LEFT, eye.b * 0.8)
		turns(out, index["DoorA" .. side], BACK, s * (self.doors * 0.7 + 4 * pump * calm), LEFT, -3 * pump * calm)
		turns(out, index["DoorB" .. side], BACK, s * (self.doors * 0.6 + 7 * sin(self.breath * 1.3 - 0.9) * calm))
		turns(out, index["Mill" .. side .. "U"], UP, s * (10 * sin(self.chew) + self.doors * 0.3))
		turns(out, index["Mill" .. side .. "L"], UP, s * (10 * sin(self.chew + 1.7) + self.doors * 0.3))
	end
	for _, l in self.tail do
		turns(out, l.n, LEFT, l.a, UP, l.b)
	end
	local open = sin(0.6 * self.clock)
	for i = 1, 5 do
		turns(out, index["Fan" .. i], LEFT, 7 * sin(0.95 * self.clock - 3.2 - 0.2 * i) * calm + self.tail[9].a, UP, (i - 3) * (-7 + 7 * open))
	end
end

return Crab
