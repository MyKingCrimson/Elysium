--!strict
-- Purpose: Labbu alive. A mouth as wide as a harbour that lies in the sea and plays at being eight rocks. Moved live, no film, no instances.
-- Dependencies: LeviathanLiving (shared arithmetic), LeviathanRigLabbu (joints at rest).
-- Public: the same as LeviathanLiving: new(rig, seed, bare?) -> animal with :stage, :windup, :step, :pose(out), :ready(), :water().
--
-- Lengths in studs in the joints, in lengths of 30 studs in the tables; degrees. The place the server tells is the middle of the ring, and it never leaves it: what moves is the ring itself.
-- Temper: the most still of the five. While the ship still has time it only breathes, and opens as slowly as a flower; every stone is heavy and late, every leg of the mouth is quick and curious. It never threatens before it is sure.
-- Each blow has a warning of its own: stones thrown wide open (they shut), legs standing up like a crown (it drinks), two legs reared over the rim (they come down on a hull).

local Tools = (require("./LeviathanLiving") :: any).Tools
local soft, hash, wander, pull, turns = Tools.soft, Tools.hash, Tools.wander, Tools.pull, Tools.turns
local create, dot, cross, magnitude = vector.create, vector.dot, vector.cross, vector.magnitude
local sin, cos, exp, abs, min, max, clamp, pi = math.sin, math.cos, math.exp, math.abs, math.min, math.max, math.clamp, math.pi
type V = vector

local U = 30
local DEG = pi / 180
local UP = create(0, 1, 0)
local CFG = {
	Step = 1 / 60,
	Down = 30, Closed = 6.6, Open = 2.1, -- lengths the mouth lies under the sea: hidden, shut, open
	Climb = 6.4, Sink = 4.2, Leap = 400, -- seconds to come up and to go; studs of a jump of the told place that mean: she is somewhere else now
	Patience = 30, -- seconds the ship has to leave; she opens with them
	Bud = 9, Wide = -3, Lean = 4, -- degrees a stone leans in while she is shut, and out while she is open; how far the whole ring tips towards the ship
	Apart = 0.16, -- seconds one stone is later than the next
	Limit = { a = { -80, 62 }, b = { -70, 66 } }, -- degrees a leg bends at the root, and at elbow and knee
	Reach = { 650, 740 }, -- studs from the middle where two legs can come down (LeviathanData has the same: arm)
	Shut = { 16, 19, 19, 35, 25, 35, 35, 30 }, Thrown = -24, Last = { [1] = true, [5] = true }, -- degrees each stone is in when the tips have met (measured on the skin: no stone goes through another), and out before that; the pair that comes a moment after the others
	Feel = { Every = 3.4, Long = 6.8, Reach = 16 }, -- seconds between two legs that feel over the rim, seconds each is out, lengths from the middle where it comes down
	Low = 3.2, -- seconds a blow takes to be over
}
local ORDER = { 1, 6, 3, 8, 5, 2, 7, 4 } -- in which the stones come up, and go

local function near(a: number, to: number): number
	return (to - a + pi) % (2 * pi) - pi
end
local function unit(v: V): V
	return v / max(1e-6, magnitude(v))
end
local function spin(v: V, axis: V, deg: number): V
	local c, s = cos(deg * DEG), sin(deg * DEG)
	return v * c + cross(axis, v) * s + axis * (dot(axis, v) * (1 - c))
end

---------------------------------------------------------------------- a leg of the mouth

-- where its tip is, and its knee, for these four angles (in the frame of the mouth at rest)
local function tipOf(l: any, q: { number }): (V, V)
	local b = l.bone
	local c = spin(b[3], l.axis, -q[3])
	local k = spin(b[2], l.axis, -q[2])
	c = k + spin(c, l.axis, -q[2])
	local e = spin(spin(b[1], l.axis, -q[1]), UP, q[4])
	return l.root + e + spin(spin(c, l.axis, -q[1]), UP, q[4]), l.root + e + spin(spin(k, l.axis, -q[1]), UP, q[4])
end

-- the four angles that bring the tip there: tried joint by joint, in ever smaller steps. Done once for a blow
local function reach(l: any, to: V, guess: { number }, joints: number?): { number }
	local q, step = table.clone(guess), { 16, 16, 16, 16 }
	local function off(): number
		local t = tipOf(l, q)
		return magnitude(t - to) + 0.05 * (abs(q[2] - guess[2]) + abs(q[3] - guess[3]))
	end
	local best = off()
	for _ = 1, 26 do
		for k = 1, joints or 4 do
			local low, high = CFG.Limit[k == 1 and "a" or "b"][1], CFG.Limit[k == 1 and "a" or "b"][2]
			local was, moved = q[k], false
			for _, s in { 1, -1 } do
				q[k] = k == 4 and was + s * step[k] or clamp(was + s * step[k], low, high)
				local d = off()
				if d < best - 1e-6 then
					best, moved = d, true
					break
				end
				q[k] = was
			end
			step[k] *= moved and 1.25 or 0.5
		end
	end
	return q
end

local Ring = {}
Ring.__index = Ring
local STANDS = { hunt = true, slack = true, carcass = true }

function Ring.new(rig: any, seed: number, bare: boolean?): any
	local self = setmetatable({
		rig = rig, seed = seed % 997 * 5.31, bare = bare == true, calm = false, clock = 0, mode = "hidden", since = 0, asked = nil :: string?, tired = false, dead = false, hurry = false,
		p = create(0, 0, 0), yaw = 0, spot = create(0, 0, 0), look = nil :: V?, toward = create(0, 0, -1), waited = 0,
		deep = CFG.Down, deepRate = 0, open = 0, openRate = 0, tip = { 0, 0 }, tipRate = { 0, 0 }, still = 0, gulp = 0,
		stone = {} :: any, leg = {} :: any, eyes = {} :: any, glance = 0, nextGlance = 0, nextTwitch = 3,
		blow = nil :: any, splash = create(0, 0, 0), splashAt = -100, struck = -100, wet = 0, index = {} :: { [string]: number },
	}, Ring)
	for i, name in rig.names do
		self.index[name] = i
	end
	local function at(name: string): V
		local h = rig.rest[self.index[name]]
		return create(h[1], h[2], h[3])
	end
	local function tip(i: number): V
		return create(rig.tips[i][1], rig.tips[i][2], rig.tips[i][3])
	end
	self.mouthAt = at("Mouth")
	local function hinge(v: V): V -- the axis a limb at this place bends about: positive turns lean outwards
		return unit(cross(UP, create(v.x, 0, v.z)))
	end
	for i = 1, 8 do
		local h = at("Stone" .. i)
		self.stone[i] = { n = self.index["Stone" .. i], at = h, axis = hinge(h), round = math.atan2(h.z, h.x), out = unit(create(h.x, 0, h.z)), top = tip(16 + i), lean = CFG.Bud, leanRate = 0, lift = -34, liftRate = 0, heavy = 1.25 - 0.3 * hash(seed + i), over = false, turn = table.find(ORDER, i), shove = 0, shoveAt = -100 }
	end
	for i = 1, 16 do
		local a, b, c = at("Leg" .. i .. "A"), at("Leg" .. i .. "B"), at("Leg" .. i .. "C")
		local t = tip(i)
		local l: any = { n = { self.index["Leg" .. i .. "A"], self.index["Leg" .. i .. "B"], self.index["Leg" .. i .. "C"] }, root = a, axis = hinge(a), out = unit(create(a.x, 0, a.z)), bone = { b - a, c - b, t - c }, q = { 26, 20, 16, 0 }, v = { 0, 0, 0, 0 }, go = { 26, 20, 16, 0 }, round = math.atan2(a.z, a.x), pair = math.ceil(i / 2), mood = hash(seed * 1.7 + i) }
		self.leg[i] = l
		local turned = dot(l.bone[1], cross(UP, l.out)) > 0 and -173 or 173 -- half about on its root, so that the knee looks out over the rim
		l.feel = reach(l, l.out * (CFG.Feel.Reach * U) + UP * ((CFG.Open + 0.3) * U), { -13, 38, -49, turned }, 3)
	end
	for i = 1, 4 do
		local h = at("Eye" .. i)
		self.eyes[i] = { n = self.index["Eye" .. i], out = math.atan2(h.z, h.x), q = 0, at = h }
	end
	return self
end

---------------------------------------------------------------------- will

local function begin(self: any, mode: string)
	self.mode, self.since = mode, self.clock
end

local function arrive(self: any)
	self.p, self.deep, self.deepRate, self.open, self.openRate, self.blow, self.wet, self.waited = self.spot, CFG.Down, 0, 0, 0, nil, 0, 0
	self.tip, self.tipRate = { 0, 0 }, { 0, 0 }
	for _, s in self.stone do
		s.lift, s.liftRate, s.lean, s.leanRate, s.over = -34, 0, CFG.Bud, 0, false
	end
	for _, l in self.leg do
		l.q, l.v, l.go = { 26, 20, 16, 0 }, { 0, 0, 0, 0 }, { 26, 20, 16, 0 }
	end
	begin(self, "rise")
end

function Ring.stage(self: any, stage: string, _t: number)
	self.asked = (STANDS[stage] or stage == "measure") and "up" or "down"
	self.hurry = STANDS[stage] == true -- the time is over
	self.tired, self.dead = stage == "slack" or stage == "carcass", stage == "carcass"
	if self.tired then
		self.blow = nil
	end
end

function Ring.ready(self: any): boolean
	return self.mode == "stand" and self.hurry and self.blow == nil and not self.tired and self.open > 0.8
end

function Ring.windup(self: any, id: string, x: number, z: number, seconds: number, t: number)
	if self.mode ~= "stand" or self.tired then
		return
	end
	local b: any = { id = id, at = t + seconds, told = t, place = create(x, 0, z), pair = {} }
	if id == "feeler" then
		-- seen from her own frame, and from a mouth that has tipped towards it
		local d = b.place - self.p
		local far = clamp(magnitude(d), CFG.Reach[1], CFG.Reach[2])
		d = magnitude(d) < 1 and create(0, 0, -1) or unit(d)
		d = spin(d, UP, -self.yaw / DEG)
		b.way = d
		local round, best, two = math.atan2(d.z, d.x), 9, 1
		for i = 1, 16, 2 do
			local o = self.leg[i].out + self.leg[i + 1].out
			local off = abs(near(round, math.atan2(o.z, o.x)))
			if off < best then
				best, two = off, i
			end
		end
		local across = cross(UP, d)
		for k = 0, 1 do
			local l = self.leg[two + k]
			local side = dot(l.out, across) > dot(self.leg[two + 1 - k].out, across) and 1 or -1
			-- turned half about on its root, so that the knee looks out over the rim; the two of them turn away from each other
			local s = (dot(l.bone[1], cross(UP, l.out)) > 0 and -173 or 173) + math.atan2(dot(UP, cross(l.out, d)), dot(l.out, d)) / DEG
			local axis = create(d.z, 0, -d.x)
			local function seat(v: V): V -- from the sea into the frame of the mouth as it will lie then
				v -= self.mouthAt + create(0, -(CFG.Open - 1.2) * U, 0)
				return self.mouthAt + spin(v, axis, -8)
			end
			b.pair[two + k] = {
				late = k * 0.07,
				warn = reach(l, seat(l.root * 1 + create(0, -l.root.y, 0) + d * (3.6 * U) + across * (side * 3.4 * U) + UP * (8.4 * U)), { -13, -62, -34, s }),
				hit = reach(l, seat(d * far + across * (side * 0.7 * U) + UP * (-0.6 * U)), { -13, 38, -49, s }),
				drag = reach(l, seat(d * (far - 5 * U) + across * (side * 0.5 * U) + UP * (-1.2 * U)), { -6, 46, -20, s }),
			}
		end
	end
	self.blow = b
end

---------------------------------------------------------------------- the ring

local function ring(self: any, h: number)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -100
	local bare = self.bare and 0 or 1
	local since = t - self.since
	local hold = b and soft(-1.5, -0.9, e) * (1 - soft(0, 0.4, e)) or 0
	self.still += (hold - self.still) * min(1, h * 6)
	self.calm = hold > 0.6
	local alive = bare * (1 - self.still)

	-- how far the mouth is open: with the time that runs out, then altogether
	local open = 0
	if self.mode == "stand" then
		self.waited += h
		open = self.hurry and 1 or 0.72 * soft(3, CFG.Patience - 2, self.waited)
		if self.tired then
			open = 0.8
		end
	end
	self.open, self.openRate = pull(self.open, self.openRate, open, 1.1, 1, h, 0)

	-- one breath for all of her, drawn in slowly and let go; slower the less she cares
	local pace = 0.9 + 0.25 * self.open + (self.tired and -0.35 or 0)
	self.breath = (self.breath or 0) + h * pace
	local br = sin(self.breath + 0.45 * sin(self.breath))

	local deep = CFG.Closed + (CFG.Open - CFG.Closed) * self.open - 0.16 * br * alive
	local w, damp = 1.6, 0.8
	local lean = CFG.Lean * self.open
	if self.mode == "rise" then
		deep, w, damp = CFG.Down + (CFG.Closed - CFG.Down) * soft(0.6, CFG.Climb - 0.6, since), 3, 1
	elseif self.mode == "sink" then
		deep, w, lean = CFG.Closed + (CFG.Down - CFG.Closed) * soft(1, CFG.Sink, since), 3, 0
	elseif self.dead then
		deep, w, lean = CFG.Closed + 2.5, 0.6, 7
	elseif self.tired then
		deep, lean = CFG.Open + 1.2, -3
	elseif b and b.id == "stones" then -- she draws herself down and together, and comes up under what she takes
		local r, s, c = soft(-2.6, -1.2, e), soft(-0.45, 0.05, e), soft(1, 3, e)
		deep, w, lean = deep + 0.7 * r * (1 - s) - 2.6 * s * (1 - c), e > -0.5 and e < 1 and 6 or 2, lean * (1 - r * (1 - c))
	elseif b and b.id == "drink" then
		local r, s, c = soft(-6.3, -3, e), soft(-0.4, 0.06, e), soft(1, 3, e)
		deep, w, lean = deep - 0.9 * r * (1 - s) - 3.2 * s * (1 - c), e > -0.5 and e < 1 and 6 or 1.8, lean * (1 - r * (1 - c))
	elseif b and b.id == "feeler" then -- leans away from the ship, then the whole rim goes down on that side
		local r, s, c = soft(-2.5, -1.2, e), soft(-0.55, 0.02, e), soft(1.1, 3, e)
		deep, w, lean = deep - 1.2 * r * (1 - c), e > -0.6 and e < 1 and 5.5 or 2, lean * (1 - r) - 3.5 * r * (1 - s) + 8 * s * (1 - c)
	end
	self.deep, self.deepRate = pull(self.deep, self.deepRate, deep, w, damp, h, 0)

	-- towards whom
	local d = self.look and self.look - self.p or create(0, 0, -1)
	d = spin(magnitude(d) < 1 and create(0, 0, -1) or unit(d), UP, -self.yaw / DEG)
	if b and b.way then
		d = b.way
	end
	self.toward = unit(self.toward + (d - self.toward) * min(1, h * (b and b.way and 5 or 0.7)) + create(1e-5, 0, 0))
	local lx, lz = self.toward.x * lean + 0.7 * wander(self.seed + 3, t * 0.13) * alive * self.open, self.toward.z * lean + 0.7 * wander(self.seed + 4, t * 0.13) * alive * self.open
	local lw = b and w or 0.8
	self.tip[1], self.tipRate[1] = pull(self.tip[1], self.tipRate[1], lx, lw, 0.75, h, 0)
	self.tip[2], self.tipRate[2] = pull(self.tip[2], self.tipRate[2], lz, lw, 0.75, h, 0)

	-- sometimes one stone forgets that it is a stone
	if t > self.nextTwitch then
		self.nextTwitch = t + (self.hurry and 2.2 or 5) + 5 * hash(self.seed + t)
		local s = self.stone[1 + math.floor(hash(self.seed + t * 3) * 7.99)]
		s.shove, s.shoveAt = 2.2 + 2.2 * hash(self.seed + t * 7), t
	end
	for i, s in self.stone do
		local twin = i == 3 and self.stone[2] or s -- two of them grow so close that they move as one
		local late = (twin.turn - 1) * CFG.Apart
		local to = CFG.Bud + (CFG.Wide - CFG.Bud) * self.open
		to += 2 * sin(self.breath * 0.8 - twin.round) * alive * (0.35 + 0.65 * self.open) -- one breath that runs round the ring
		local u = t - twin.shoveAt
		to += twin.shove * soft(0, 0.5, u) * (1 - soft(0.7, 2.8, u)) * alive * (b and 0 or 1)
		local ws, ds, lift = 1.35 / s.heavy, 0.62, 0
		if self.mode == "rise" then
			lift = -34 * (1 - soft(0.1 + 0.27 * late / CFG.Apart, 3.9 + 0.3 * late / CFG.Apart, since))
		elseif self.mode == "sink" then
			to, ws = CFG.Bud + 1, 2.4
			lift = -34 * soft(0.9 + 0.18 * late / CFG.Apart, 2.9 + 0.18 * late / CFG.Apart, since)
		elseif self.dead then
			to, ws = -11 - 9 * hash(i * 3.1 + (i == 3 and -3.1 or 0)), 0.55
		elseif self.tired then
			to, ws = -8 - 5 * hash(i * 1.7 + (i == 3 and -1.7 or 0)) + 1.5 * br, 0.7
		elseif b and b.id == "stones" then
			local el = e + late * 0.35
			local last = CFG.Last[i] and 0.13 or 0
			if e < -0.5 + last then
				to, ws, ds = to + (CFG.Thrown - to) * soft(-2.6, -1.7, el), 4.5, 0.85 -- thrown wide, one after another, and held
			elseif e < 1.1 then
				to, ws, ds = CFG.Shut[i], 10.5, 0.82 -- the tips meet, one pair a moment after the others
			else
				to, ws = CFG.Shut[i] + (to - CFG.Shut[i]) * soft(1.1 + late, 3.2 + late, e), 1.8
			end
		elseif b and b.id == "drink" then
			local k = soft(-6.3, -3.4, e) * (1 - soft(-0.4, 0, e))
			to = to - 4 * k + 9 * soft(-0.4, 0.1, e) * (1 - soft(1, 3, e)) + 0.35 * sin(9 * t + i * 2) * soft(-4, -1.6, e) * (1 - soft(-1.2, -0.9, e))
			ws = e > -0.5 and e < 1 and 6 or 1.8
		elseif b then
			to, ws = to - 3 * dot(s.out, b.way) * soft(-2.4, -1.4, e) * (1 - soft(1, 2.5, e)), 2
		end
		if i == 3 then
			s.lean, s.leanRate, s.lift, s.liftRate = twin.lean, twin.leanRate, twin.lift, twin.liftRate
		else
			s.lean, s.leanRate = pull(s.lean, s.leanRate, to, ws, ds, h, 0)
			s.lift, s.liftRate = pull(s.lift, s.liftRate, lift, 5, self.mode == "rise" and 0.7 or 1, h, 0)
		end
	end
end

local function legs(self: any, h: number)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -100
	local alive = (self.bare and 0 or 1) * (1 - self.still)
	local g = self.mode == "stand" and soft(0.25, 0.9, self.open) or 0
	for i, l in self.leg do
		local a, bb, c, s, w, z = 26, 20, 16, 0, 5, 0.75
		-- shut they lie folded over the hole; open they rake in, one after another round the mouth, each now and then stopping to feel
		local u = (0.16 * t - l.round / pi + 0.06 * sin(i * 5.1)) % 1
		local function rake(q: number): number
			q %= 1
			return soft(0, 0.42, q) - soft(0.5, 0.8, q)
		end
		local eager = g * (0.55 + 0.45 * wander(self.seed + i * 3.3, t * 0.23))
		local fold = 1 - g
		a = 26 * fold - 30 * rake(u) * eager + 1.6 * sin(1.7 * t + i) * alive
		bb = 20 * fold - 22 * rake(u - 0.07) * eager + 2.2 * sin(1.9 * t + i + 1) * alive
		c = 16 * fold - 24 * rake(u - 0.14) * eager + 3 * sin(2.3 * t + i * 2) * alive
		s = 9 * wander(self.seed + i * 1.9, t * 0.3) * g * alive
		-- now and then one comes up, turns about and feels over the rim; the next one is on another side
		if not b and not self.tired and g > 0.9 then
			local slot = math.floor(t / CFG.Feel.Every)
			for n = slot - 1, slot do
				if n * 7 % 16 + 1 == i then
					local q, f = t - n * CFG.Feel.Every, l.feel
					local there = soft(1.9, 3, q) * (1 - soft(4.3, 5.2, q))
					local up = soft(0, 0.9, q) * (1 - soft(5.6, CFG.Feel.Long, q))
					local pat = 5 * sin(3.1 * t + i) * there
					a, bb, c = a + (-13 - a) * up, bb + (-62 - bb) * up, c + (-34 - c) * up
					a, bb, c = a + (f[1] - a) * there + 0.4 * pat, bb + (f[2] - bb) * there + pat, c + (f[3] - c) * there - pat
					s, w = s + (f[4] - s) * soft(0.5, 2, q) * (1 - soft(4.9, 6.2, q)), 4
				end
			end
		end
		if self.dead then
			a, bb, c, s, w = -38 - 16 * l.mood, -18, -10 - 20 * l.mood, 20 * (l.mood - 0.5), 0.9
		elseif self.tired then
			a, bb, c, w = -24 - 20 * l.mood + 3 * sin(0.9 * t + i), -14, 10 - 24 * l.mood, 1.2
		elseif b and b.id == "stones" and e < 2.4 then -- pressed flat against the throat, out of the way of the stones
			a, bb, c, s, w = 40, 34, 20, 0, e < 1.4 and 5 or 2.5
		elseif b and b.id == "drink" and e < 2.8 then
			if e < -0.42 then -- the crown: all sixteen upright, tips bent in, still
				local k = soft(-5.6 + 0.12 * (i % 5), -2.6 + 0.12 * (i % 5), e)
				a, bb, c, s, w = a + (-30 - a) * k, bb + (-58 - bb) * k, c + (-42 - c) * k, s * (1 - k), 3.2
				bb += 2.4 * sin(2.3 * t + i * 1.9) * alive * k
			elseif e < 1.3 then -- and over the hole with all of them
				a, bb, c, s, w, z = 34, 30, 26, 0, 12, 0.8
			else
				w = 2
			end
		elseif b and b.id == "feeler" then
			local p = b.pair[i]
			if p then
				local q = e < -0.44 + p.late and p.warn or e < 0.75 and p.hit or e < 2 and p.drag or nil
				if q then
					a, bb, c, s = q[1], q[2], q[3], q[4]
					w = e < -0.44 + p.late and 3.3 or e < 0.75 and 11 or 2.6
					z = e < -0.44 and 0.9 or 0.8
					if e < -1.7 then -- it stands up before it turns
						s = q[4] * soft(-2.6, -1.6, e)
					end
				else
					w, s = 2.2, q and q[4] or 0
				end
			elseif e < 0.6 then -- the others draw back into the mouth
				a, bb, c, w = 22, 20, 14, 3
			end
		end
		a, bb, c = clamp(a, CFG.Limit.a[1], CFG.Limit.a[2]), clamp(bb, CFG.Limit.b[1], CFG.Limit.b[2]), clamp(c, CFG.Limit.b[1], CFG.Limit.b[2])
		for k, v in { a, bb, c, s } do
			l.q[k], l.v[k] = pull(l.q[k], l.v[k], v, w * (1 - 0.1 * (k % 4)), z, h, 0)
		end
	end
end

-- a point of the mouth at rest, in the world
local function out(self: any, v: V): V
	local axis, a = self.axis, self.angle
	return self.p + spin(spin(v - self.mouthAt, axis, a) + self.mouthAt - UP * (self.deep * U), UP, self.yaw / DEG)
end

local function tick(self: any, h: number)
	self.clock += h
	local t, b = self.clock, self.blow
	if b and t >= b.at and self.struck < b.at then
		self.splash, self.splashAt, self.struck = b.place, t, t
	end
	if b and t > b.at + CFG.Low then
		self.blow = nil
	end
	if self.mode == "rise" and t - self.since > CFG.Climb then
		begin(self, "stand")
	elseif self.mode == "stand" and not self.blow and (self.asked == "down" or magnitude(self.spot - self.p) > CFG.Leap) then
		begin(self, "sink")
	elseif self.mode == "sink" and t - self.since > CFG.Sink then
		if self.asked == "up" then
			arrive(self)
		else
			begin(self, "hidden")
			return
		end
	end
	ring(self, h)
	legs(self, h)
	local tip = create(self.tip[1], 0, self.tip[2])
	self.angle = magnitude(tip)
	self.axis = self.angle > 1e-4 and unit(cross(UP, tip)) or create(1, 0, 0)
	-- the water: where a stone breaks the sea, or a leg comes down
	for _, s in self.stone do
		local over = self.p.y + s.top.y / U + s.lift - self.deep > 0
		if over ~= s.over then
			s.over = over
			if t - self.splashAt > 0.3 then
				self.splash, self.splashAt = out(self, create(s.at.x, 0, s.at.z)) * create(1, 0, 1), t
			end
		end
	end
	self.wet = max(self.mode == "rise" and soft(1, 4, t - self.since) or 0, self.wet * 0.9982)
	if t > self.nextGlance then
		self.nextGlance = t + 0.8 + 2.6 * hash(self.seed + t * 2)
		self.glance = 16 * (hash(self.seed + t * 3) * 2 - 1)
	end
	for _, eye in self.eyes do
		local a = clamp(near(math.atan2(self.toward.z, self.toward.x), eye.out) / DEG, -34, 34) + self.glance * (1 - self.still)
		eye.q += ((self.dead and 0 or a) - eye.q) * min(1, h * 14)
	end
	-- the throat: it swallows, fold after fold, faster when it drinks
	local e = b and t - b.at or -100
	local rate = b and b.id == "drink" and e < 0 and 1.2 + 3 * soft(-6, -2, e) or self.tired and 0.5 or 0.8
	self.gulp += rate * h
	self.swallow = b and b.id == "drink" and 9 * soft(-5.5, -3, e) * (1 - soft(-0.4, 0, e)) + 20 * soft(-0.1, 0.3, e) * (1 - soft(1.4, 2.8, e)) or b and b.id == "stones" and 20 * soft(0.1, 0.5, e) * (1 - soft(1.3, 2.6, e)) or 0
end

function Ring.step(self: any, t: number, x: number, z: number, yaw: number, _speed: number?, look: V?): any
	self.spot, self.look = create(x, 0, z), look and create(look.x, 0, look.z) or nil
	if self.mode == "hidden" then
		self.clock = t
		if self.asked ~= "up" then
			return { x = x, z = z, yaw = 0, lower = 0, hidden = true }
		end
		self.yaw = yaw
		arrive(self)
		tick(self, 1e-4)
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
	return { x = self.p.x, z = self.p.z, yaw = self.yaw, lower = 0, hidden = self.mode == "hidden" }
end

-- where she last broke the sea and how hard, what still runs off the stones, and the moment of her last blow
function Ring.water(self: any): (V, number, V, number, number)
	local u = self.clock - self.splashAt
	local s = self.stone[1 + math.floor(self.clock * 1.7) % 8]
	local b = self.blow
	if b and self.clock < b.at + 1.5 then -- what stands up against the sky drips, and so the warning is seen
		local n, drips = math.floor(self.clock * 7), nil
		if b.id == "stones" then
			s = self.stone[1 + n % 8]
			drips = out(self, s.at + s.out * (1.5 * U) + UP * (11 * U))
		elseif b.id == "drink" then
			drips = self:foot(1 + n * 5 % 16)
		else
			for i in b.pair do
				if drips == nil or n % 2 == 0 then
					drips = self:foot(i)
				end
			end
		end
		return self.splash, u < 2.6 and max(1 - soft(0.2, 1, u), 0.4 * (1 - soft(1.2, 2.5, u))) or 0, drips, soft(0.3, 1.2, self.clock - b.told), self.struck
	end
	return self.splash, u < 2.6 and max(1 - soft(0.2, 1, u), 0.4 * (1 - soft(1.2, 2.5, u))) or 0, out(self, s.at + s.out * (-2 * U) + UP * (9 * U)), self.mode ~= "sink" and self.wet > 0.05 and self.wet or 0, self.struck
end

-- where a leg's tip is in the world (for the tests)
function Ring.foot(self: any, i: number): V
	return out(self, (tipOf(self.leg[i], self.leg[i].q)))
end

---------------------------------------------------------------------- joints for the screen

function Ring.pose(self: any, o: { number })
	local index, t = self.index, self.clock
	turns(o, index.Mouth, self.axis, self.angle, nil, nil, UP * (-self.deep * U))
	local e = self.blow and self.blow.id == "stones" and t - self.blow.at - 0.06 or -1
	local shake = e > 0 and e < 1.4 and 1.1 * sin(46 * e) * exp(-3.2 * e) or 0 -- a short shudder through all eight
	for _, s in self.stone do
		turns(o, s.n, s.axis, -s.lean - shake, nil, nil, UP * (s.lift * U))
	end
	for _, l in self.leg do
		turns(o, l.n[1], UP, l.q[4], l.axis, -l.q[1]) -- bent first, then swung round
		turns(o, l.n[2], l.axis, -l.q[2])
		turns(o, l.n[3], l.axis, -l.q[3])
	end
	for _, e in self.eyes do
		turns(o, e.n, UP, e.q)
	end
	for i = 1, 8 do
		local h = self.rig.rest[index["Fold" .. i]]
		local axis = unit(cross(UP, create(h[1], 0, h[3])))
		turns(o, index["Fold" .. i], axis, (3 * sin(self.gulp * 1.6 - 1.57 * i) + 6 * sin(self.breath * 0.8 - math.atan2(h[3], h[1]))) * self.open + (self.swallow or 0) * (0.75 + 0.25 * sin(self.gulp * 3 - 1.57 * i)))
	end
	-- the long body under her goes on hanging straight, whatever the rim does, and a slow wave runs down it
	for k = 0, 18 do
		local a = k < 4 and -self.angle * 0.25 or 0
		turns(o, index[string.format("S%02d", k)], self.axis, a, create(1, 0, 0), k > 1 and 1.2 * sin(0.8 * t - 0.5 * k) or 0)
	end
end

return Ring
