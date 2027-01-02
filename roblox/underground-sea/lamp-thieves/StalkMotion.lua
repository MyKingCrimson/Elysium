--!strict
--!native
-- Purpose: how the stalk moves. Nothing is played back: every joint is a weight on a spring that is asked for a pose, so it lags, overshoots and settles, and answers the ship it stands on.
-- Dependencies: LivePose, StalkRig (joints at rest). No instances: the client lays the result on bones, the server runs the same code for the blow. Same seed and same steps give the same movement.
-- Public: new(rig, seed) -> stalk; :order(name, args); :step(dt, world); :pose(out); .events (name -> true in the step it happened); .lamp, .held, .frames.
--
-- world = { path = function(s) -> (point, along, out), lamp = vector?, foe = vector? }: a point on the timber s studs along it, the way it climbs, and the side it sits on.
-- Axes in here: x ahead, y to its left, z out of its back, studs. pose() gives the game's axes.
local V, dot, cross, norm, len = vector.create, vector.dot, vector.cross, vector.normalize, vector.magnitude
local sin, cos, exp, clamp, max, min, sqrt = math.sin, math.cos, math.exp, math.clamp, math.max, math.min, math.sqrt
local Live = require("./LivePose")
type Frame = Live.Frame

local CFG = {
	StandOff = 4.1, -- from the middle of the timber to its own middle
	Timber = 0.75, -- half the thickness of what it holds
	Stride = 11, Cycle = 2.2, -- climbing: studs and seconds a loop
	Step = 1 / 90, -- the longest step of the springs
	Stiff = { 9, 9, 10, 11, 12, 14 }, Damp = 0.42, -- springs of the back, hind to front: turns a second (radians), and how soon they rest (1 = no swing)
	Head = 24, HeadDamp = 0.72,
	Bend = { -1.15, 0.85 }, Side = 0.5, -- how far one joint gives
	Sway = 0.016, -- how much a push of the ship bends it
	Feeler = 300, FeelerDrag = 11, -- pull towards their place, and drag
}
local RING = { "P7", "P6", "P5", "P4", "P3", "P2" }
local LEGS = { { ring = 1, at = -1.2 }, { ring = 2, at = 1.0 }, { ring = 3, at = 5.4 } } -- pairs, and where their hooks sit on the timber, from its hind end

local smooth, mix, wander, bend, around, carry, at, way, spring = Live.smooth, Live.mix, Live.wander, Live.bend, Live.around, Live.carry, Live.at, Live.way, Live.spring

local Stalk = {}
Stalk.__index = Stalk
Stalk.CFG = CFG

function Stalk.new(rig: any, seed: number): any
	local self = setmetatable({
		rig = rig, seed = seed, t = 0, mode = "still", since = 0, hand = seed % 2 < 1 and 1 or -1, args = {}, events = {}, s = 0,
		up = {}, side = {}, vup = {}, vside = {}, tup = {}, tside = {}, frames = {}, foot = {}, feelers = {}, arm = {}, cup = {}, held = nil, lamp = nil, stored = 0,
		fast = 1, lift = 0, fall = nil, spread = 0.2, glance = V(0, 0, 0), glanceAt = 0,
	}, Stalk) :: any
	for i = 1, 7 do
		self.up[i], self.side[i], self.vup[i], self.vside[i], self.tup[i], self.tside[i] = 0, 0, 0, 0, 0, 0
	end
	for _, s in { "L", "R" } do
		self.arm[s] = { reach = 0, open = 0.12, vopen = 0 }
	end
	for _, c in { "Cup3", "Cup4" } do
		self.cup[c] = { a = 0, v = 0, want = 0 }
	end
	return self
end

function Stalk.order(self: any, name: string, args: any)
	self.mode, self.since, self.args = name, self.t, args or {}
	if name == "climb" then
		self.from = self.s
	elseif name == "drop" then
		self.fall = { p = V(0, 0, 0), v = V(0, 0, 0), turn = 0 }
	end
end

-- which way each joint wants to bend, hind to front, when nothing pulls at the head
local STAND = { 0, 0, 0, 0, 0, 0 } -- dead straight; the two hindmost joints set it upright, see ORDERS.still
local ARCH = { 0.32, 0.12, -0.10, -0.46, -0.62, -0.62 }
local PAST = { 0.30, 0.50, 0.15, -0.35, -0.45, -0.20 } -- sideways, to go past the timber instead of through it
local REAR = { 0.05, 0.16, 0.26, 0.26, 0.12, -0.42 }
local CURL = { -0.35, -0.55, -0.75, -0.85, -0.85, -0.7 }

-- pose of the back out of a list of bends, for finding a pose; writes into self.probe
local function lay(self: any, base: Frame, up: { number }, side: { number }, out: { Frame })
	local rest = self.rig.at
	local f = base
	for i, name in RING do
		local x, y, z = bend(f, up[i], side[i])
		local p = i == 1 and base.p or at(f, rest[name] - rest[RING[i - 1]])
		f = { p = p, x = x, y = y, z = z }
		out[i] = f
	end
	out[7] = { p = at(f, rest.Head - rest.P2), x = f.x, y = f.y, z = f.z }
end

-- bends the wanted pose until the root of the head lies at `goal`
local function reach(self: any, base: Frame, goal: vector, rounds: number)
	local up, side, probe = self.tup, self.tside, self.probe or {}
	self.probe = probe
	for _ = 1, rounds do
		for i = 6, 1, -1 do
			lay(self, base, up, side, probe)
			local f, tip = probe[i], probe[7].p
			local a, b = tip - f.p, goal - f.p
			local ax, az, ay = dot(a, f.x), dot(a, f.z), dot(a, f.y)
			local bx, bz, by = dot(b, f.x), dot(b, f.z), dot(b, f.y)
			local du = math.atan2(bz, bx) - math.atan2(az, ax)
			local ds = math.atan2(by, bx) - math.atan2(ay, ax)
			du = (du + math.pi) % (2 * math.pi) - math.pi
			ds = (ds + math.pi) % (2 * math.pi) - math.pi
			up[i] = clamp(up[i] + clamp(du * 0.45, -0.2, 0.2), CFG.Bend[1], CFG.Bend[2])
			side[i] = clamp(side[i] + clamp(ds * 0.3, -0.1, 0.1), -CFG.Side, CFG.Side)
		end
	end
end

-- what each stretch asks for. Returns the bends to start from, where the head goes (or nil), what it looks at, the arms, the plates
local ORDERS: { [string]: (any, number, any, Frame) -> any } = {}

function ORDERS.still(self, t, world, base)
	-- a spar among spars: it only gives with the ship. Now and then the head turns, stops, and turns back
	local k = wander(self.t * 0.5, self.seed)
	-- upright beside the timber, whatever the timber does where it holds
	local _, up, out = world.path(self.s + 9)
	local lean = norm(up + out * 0.10)
	local b = clamp(math.atan2(dot(lean, base.z), dot(lean, base.x)), -0.9, 0.9)
	STAND[1], STAND[2] = b * 0.6, b * 0.4
	return { tuck = 1, bends = STAND, wake = 0.02 * k, spread = 0.02, look = self.glance, arms = 0, calm = 1 }
end

function ORDERS.climb(self, t, world, base)
	-- it goes like a looper: the claws reach up and hold, the hind end lets go, is pulled up behind them in a bow, and holds again
	local c = CFG.Cycle
	local n = math.floor(t / c)
	local u = t / c - n
	local left = (self.args.to or 0) - self.from
	local many = max(1, math.ceil(math.abs(left) / CFG.Stride - 0.05))
	local stride = left / many
	if n >= many then
		self.s = self.args.to
		self:order("still")
		self.events.there = true
		return ORDERS.still(self, 0, world, base)
	end
	local up = stride > 0
	local hind = up and smooth(0.44, 0.80, u) or smooth(0.02, 0.36, u)
	local front = up and smooth(0.06, 0.32, u) or smooth(0.50, 0.80, u)
	self.s = self.from + stride * (n + hind)
	self.lift = sin(math.pi * clamp((hind - 0.02) / 0.96, 0, 1)) ^ 0.7
	local hold = min(self.from + stride * (n + front) + 12.8, world.last or math.huge)
	local p, a, o = world.path(hold)
	local off = CFG.StandOff + 1.4 * sin(math.pi * front)
	local ahead = world.path(hold + 6)
	if up and front > 0.98 and hind < 0.03 and not self.gripped then
		self.events.grip, self.gripped = true, true
	elseif hind > 0.5 then
		self.gripped = false
	end
	local q = world.path(hold - 2.2)
	return { bends = { 0.45, 0.55, 0.15, -0.6, -0.75, -0.3 }, goal = p + o * (off + 1.3) + a * 0.6, look = ahead + o * 3.6, spread = 0.45, arms = 1, calm = 0.2, soft = 0.75,
		wrists = { point = q + a * 2.6 + o * 0.3, down = norm(a * -0.25 - o), wide = 1.25 + 0.9 * sin(math.pi * front), open = 0.35 + 0.9 * sin(math.pi * front) } }
end

function ORDERS.steal(self, t, world, base)
	local lamp: vector = self.home or world.lamp
	self.home = lamp
	local a = V(0, 0, 1) -- a lamp hangs straight down, whatever the timber does
	local o = norm(base.z - a * dot(base.z, a))
	local over = lamp + a * 6.3 + o * 2.0 + base.y * self.hand * 2.0 -- over the lamp, a little to its own side
	local stand = at(base, V(21.2, 0, 1.5))
	-- leans over, stops, listens, comes the rest of the way
	local go = 0.55 * smooth(0.1, 1.2, t) + 0.45 * smooth(1.75, 2.7, t)
	local bow = sin(math.pi * go) -- not in a straight line: over the top
	local goal = mix(stand, over, go) + a * 2.6 * bow
	local taste = smooth(2.7, 2.9, t) * (1 - smooth(3.9, 4.0, t))
	goal -= a * (0.9 * taste * (max(0, sin((t - 2.8) * 5.6)) ^ 2))
	local take = 4.05
	local plan: any = { bends = ARCH, goal = goal, look = lamp, spread = 0.3 + 0.5 * taste, arms = smooth(2.2, 3.3, t), calm = 0.35, brush = taste, past = 0.34 * go }
	plan.wrists = { point = lamp + a * 0.2, down = norm(a * -1 + o * 0.15), wide = 2.9, open = 1.25 }
	if t >= take then -- shuts, both at once
		plan.snap = t < take + 0.5
		plan.arms = 1
		plan.wrists.wide, plan.wrists.open = 1.05, 0.30
		if not self.held and t > take + 0.11 then
			self.held, self.events.taken = "claws", true
			for i = 3, 6 do self.vup[i] += 0.9 end -- the blow runs back through it
		end
		-- two pulls, the second one frees it
		local pull = 0.9 * smooth(4.45, 4.60, t) * (1 - smooth(4.64, 4.8, t)) + 1.9 * smooth(4.95, 5.1, t)
		plan.goal = over + a * pull + o * 0.3 * pull
		plan.wrists.point = lamp + a * (0.35 * smooth(4.45, 4.60, t) * (1 - smooth(4.64, 4.8, t)))
		if t > 5.05 and not self.off then
			self.off, self.events.off = true, true
			for i = 4, 6 do self.vup[i] += 1.5 end
		end
	end
	if self.off then -- lifts it clear, stands up with it and folds it under its breast
		local k, tuck = smooth(5.05, 6.5, t), smooth(5.7, 6.8, t)
		plan.goal = mix(over + a * 1.9, stand + o * 1.2 - a * 1.0, k) + (a * 3.0 + base.y * self.hand * 1.6) * sin(math.pi * k)
		plan.look = self.lamp
		plan.bends, plan.past = ARCH, 0.34 * (1 - smooth(6.3, 7.1, t))
		local ring = self.frames.P3 or base
		local breast = at(ring, self.rig.at.Lamp3 - self.rig.at.P3)
		local front = at(self.frames.P2 or base, V(5.6, 0, -4.6))
		plan.wrists = { point = mix(front, breast + ring.x * 0.9 - ring.z * 0.3, tuck), down = norm(mix(way(self.frames.P2 or base, V(0.5, 0, -1)), ring.x * -1 - ring.z * 0.25, tuck)), wide = 1.05, open = 0.30 }
		self.cup.Cup3.want = smooth(5.6, 6.2, t) * (1 - smooth(6.95, 7.1, t))
		if t > 7.0 and self.held == "claws" then
			self.held, self.events.stowed, self.stored = "breast", true, self.stored + 1
		end
		if t > 7.0 then
			plan.wrists.wide, plan.wrists.open = 2.3, 0.7
			plan.arms = 1 - smooth(7.15, 8.0, t)
			plan.look = at(self.frames.P2 or base, V(12, 0, -1))
		end
		if t > 8.4 then
			self.home, self.off = nil, false
			self:order("still")
			self.events.done = true
		end
	end
	return plan
end

function ORDERS.strike(self, t, world, base)
	-- 0.9 s of warning: draws back, both claws up and wide. Then the whole back throws the head forward
	local foe: vector = self.aim or world.foe
	if t < 0.62 then foe = world.foe end -- follows you until just before the blow
	self.aim = foe
	local stand = at(base, V(19.0, 0, 4.5))
	local d = norm(foe - stand)
	local draw, throw, home = smooth(0, 0.55, t), smooth(0.90, 1.08, t), smooth(1.35, 2.1, t)
	local plan: any = { bends = REAR, look = foe, spread = 1.0 - 1.3 * draw, arms = 1, calm = 0, snap = t > 0.9 and t < 1.35 }
	local ready = stand - d * 1.8 + base.x * 0.8
	local out = foe - d * 6.4 + base.x * 2.6
	plan.goal = mix(mix(at(base, V(21.2, 0, 1.5)), ready, draw), out, throw * (1 - home))
	plan.arms = draw * (1 - home)
	local p2 = self.frames.P2 or base
	local raised = at(p2, V(6.2, 0, 1.6))
	plan.wrists = { point = mix(raised, foe, throw), down = norm(mix(way(p2, V(1, 0, 0.9)), d, throw)), wide = mix(3.4, 0.9, throw), open = 1.75 - 1.65 * smooth(1.04, 1.1, t) }
	if t > 0.90 and not self.thrown then
		self.thrown = true
		self.events.throw = true
	end
	if t > 2.3 then
		self.thrown, self.aim = false, nil
		self:order("still")
	end
	return plan
end

function ORDERS.hurt(self, t, world, base)
	-- struck: it is thrown back, claws up before its face; the plates spring open and it loses the lamp
	if not self.reeled then
		self.reeled = true
		for i = 2, 6 do self.vup[i] += 2.2 end
		self.vside[5] += 2.5 * self.hand
		if self.stored > 0 or self.held then
			self.stored, self.held, self.home, self.off = max(0, self.stored - 1), nil, nil, false
			self.events.lost = true
		end
	end
	self.cup.Cup3.want = 1 - smooth(0.9, 1.3, t)
	if t > 1.5 then
		self.reeled = false
		self:order("still")
	end
	return { bends = REAR, look = world.foe or at(base, V(20, 0, 6)), spread = 1.2 - smooth(0.4, 1.4, t), arms = 0, calm = 0 }
end

function ORDERS.drop(self, t, world, base)
	-- lets go, folds up and falls like a dropped stick; the water does the rest
	return { bends = CURL, look = at(base, V(10, 0, -12)), spread = -0.2, arms = 0, calm = 0, loose = true }
end

function Stalk.step(self: any, dt: number, world: any)
	self.events = {}
	local n = max(1, math.ceil(dt / CFG.Step - 1e-6))
	for _ = 1, n do self:tick(dt / n, world) end
end

function Stalk.tick(self: any, dt: number, world: any)
	local rig = self.rig
	local rest = rig.at
	self.t += dt
	local t = self.t - self.since
	-- 1. the timber under it, and how hard it was pushed
	local q, a, o = world.path(self.s)
	local y = norm(cross(o, a))
	o = cross(a, y)
	local base: Frame = { p = q + o * CFG.StandOff, x = a, y = y, z = o }
	if self.fall then
		local f = self.fall
		f.v += V(0, 0, -60) * dt
		f.p += f.v * dt
		f.turn += 1.9 * dt
		local c, s = cos(f.turn), sin(f.turn)
		base = { p = base.p + f.p + o * min(f.turn * 3, 6), x = a * c + o * s, y = y, z = o * c - a * s }
	end
	local speed = self.basePlace and (base.p - self.basePlace) / dt or V(0, 0, 0)
	local push = self.baseSpeed and (speed - self.baseSpeed) / dt or V(0, 0, 0)
	self.basePlace, self.baseSpeed = base.p, speed
	if len(push) > 60 then push = norm(push) * 60 end
	self.push = mix(self.push or V(0, 0, 0), push, min(1, dt * 14))
	push = self.push
	if self.mode ~= "climb" then self.lift *= exp(-dt * 12) end
	-- 2. where it looks when it has nothing to do: a jerk, a long stare, another jerk
	if self.t > self.glanceAt then
		local r = self.seed * 13.7 + self.glanceAt * 7.3
		self.glanceAt = self.t + 1.6 + 2.6 * (0.5 + 0.5 * sin(r * 3.3))
		self.glance = V(60, 13 * sin(r), 5 * sin(r * 1.7) - 6)
	end
	-- 3. what is asked for
	local plan = ORDERS[self.mode](self, t, world, base)
	local look = plan.look
	if self.mode == "still" then look = at(base, self.glance) end
	if not self.born then self.tup = table.clone(plan.bends) end
	for i = 1, 6 do -- the wish itself always drifts back to its natural bend, then is pulled to the goal
		self.tup[i] += (plan.bends[i] - self.tup[i]) * min(1, dt * (plan.goal and 2.5 or 5))
		self.tside[i] += (PAST[i] * (plan.past or 0) * self.hand - self.tside[i]) * min(1, dt * 3)
	end
	if plan.goal then reach(self, base, plan.goal, self.born and 2 or 40) end
	if not self.born then -- it was already there, it does not spring into its pose
		self.born = true
		for i = 1, 6 do self.up[i], self.side[i] = self.tup[i], self.tside[i] end
	end
	-- 4. the back: springs, hind to front, each a little later than the one behind it
	local quick = plan.snap and 1.9 or plan.soft and 1.25 or 1
	for i = 1, 6 do
		local w = CFG.Stiff[i] * quick
		local breath = 0.006 * sin(self.t * 1.7 - i * 0.7 + self.seed) + (plan.calm or 0) * 0.012 * wander(self.t * 0.9 - i * 0.25, self.seed + i)
		local f = self.frames[RING[i]] or base
		local lever = CFG.Sway * (7 - i) / 3
		self.vup[i] -= dot(push, f.z) * lever * dt * w
		self.vside[i] -= dot(push, f.y) * lever * dt * w
		self.up[i], self.vup[i] = spring(self.up[i], self.vup[i], self.tup[i] + breath, w, CFG.Damp + (plan.snap and 0.2 or 0), dt)
		self.side[i], self.vside[i] = spring(self.side[i], self.vside[i], self.tside[i] + breath * 0.7, w, CFG.Damp + 0.1, dt)
	end
	local F = self.frames
	local list = {}
	lay(self, base, self.up, self.side, list)
	for i, name in RING do F[name] = list[i] end
	-- 5. the head keeps its eyes on one thing while the body moves under it
	local neck = list[7]
	local d = norm(look - neck.p)
	local hu, hs = math.atan2(dot(d, neck.z), max(0.15, dot(d, neck.x))), math.atan2(dot(d, neck.y), max(0.15, sqrt(dot(d, neck.x) ^ 2 + dot(d, neck.z) ^ 2)))
	self.up[7], self.vup[7] = spring(self.up[7], self.vup[7], clamp(hu + 0.25, -1.25, 1.15), CFG.Head, CFG.HeadDamp, dt)
	self.side[7], self.vside[7] = spring(self.side[7], self.vside[7], clamp(hs, -0.8, 0.8), CFG.Head, CFG.HeadDamp, dt)
	local hx, hy, hz = bend(neck, self.up[7], self.side[7])
	local head: Frame = { p = neck.p, x = hx, y = hy, z = hz }
	F.Head = head
	self.tuck = (self.tuck or 1) + ((plan.tuck or 0) - (self.tuck or 1)) * min(1, dt * 5)
	-- 6. arms: laid flat along the belly while it plays a spar, folded under the breast like a mantis, or with the hands at a place in the world
	local p2: Frame = F.P2
	for _, s in { "L", "R" } do
		local sg = s == "L" and 1 or -1
		local arm = self.arm[s]
		local a0, e0, w0 = rest[`Arm{s}1`], rest[`Arm{s}2`], rest[`Palm{s}`]
		local d0, l0 = rig.palm[s].along, rig.palm[s].teeth
		local tremble = 0.05 * wander(self.t * 2.3, self.seed + 20 + sg)
		local fw, fd, fl = at(p2, w0 - rest.P2 + V(0, 0, tremble)), way(p2, d0), way(p2, l0) -- folded
		local tuck = self.tuck
		if tuck > 0.01 then
			fw = mix(fw, at(p2, V(5.0, sg * 0.66, -0.50)), tuck)
			fd = norm(mix(fd, way(p2, V(-0.995, 0, -0.06)), tuck) - p2.z * (0.5 * tuck * (1 - tuck)))
			fl = norm(mix(fl, way(p2, V(0, -sg, 0)), tuck) + p2.z * 0.02)
		end
		local ww, wd, wl, open = fw, fd, fl, (1 - tuck) * 0.12 + 0.05 * wander(self.t * 1.1, self.seed + 30 + sg)
		local k = plan.arms or 0
		if plan.wrists and k > 0 then
			local w = plan.wrists
			local side = norm(p2.y - w.down * dot(p2.y, w.down)) * sg
			local ow, od, ol = w.point + side * (w.wide + 0.55) - w.down * 2.35, norm(w.down - side * 0.12), -side
			ww, wd, wl, open = mix(fw, ow, k), norm(mix(fd, od, k)), norm(mix(fl, ol, k) + p2.z * 0.02), mix(open, w.open, k)
		end
		local pull = plan.snap and 45 or 15
		if not arm.w then arm.w, arm.v, arm.d, arm.l = ww, V(0, 0, 0), wd, wl end
		-- the hand is a weight too: it flies past, comes back
		arm.v += ((ww - arm.w) * pull * pull - (arm.v - speed) * 2 * 0.8 * pull) * dt
		arm.w += arm.v * dt
		local turn = min(1, dt * pull)
		arm.d = norm(arm.d + (wd - arm.d) * turn)
		arm.l = norm(arm.l + (wl - arm.l) * turn)
		arm.open, arm.vopen = spring(arm.open, arm.vopen, open, plan.snap and 70 or 16, 0.75, dt)
		local sh = at(p2, a0 - rest.P2)
		local L1, L2 = len(e0 - a0), len(w0 - e0)
		local r = arm.w - sh
		local l = clamp(len(r), math.abs(L1 - L2) + 0.1, L1 + L2 - 0.03)
		local ru = norm(r)
		arm.miss = len(r) - l
		local pole = p2.y * sg * 1.0 - p2.z * 0.35 - p2.x * 0.25
		pole = mix(pole, -p2.x + p2.y * sg * 0.25, tuck)
		pole = norm(pole - ru * dot(pole, ru))
		local along = (L1 * L1 - L2 * L2 + l * l) / (2 * l)
		local el = sh + ru * along + pole * sqrt(max(0, L1 * L1 - along * along))
		local wr = sh + ru * l
		F[`Arm{s}1`] = carry(sh, norm(e0 - a0), V(0, 0, 1), norm(el - sh), p2.z)
		F[`Arm{s}2`] = carry(el, norm(w0 - e0), V(0, 0, 1), norm(wr - el), p2.z)
		local palm = carry(wr, d0, l0, arm.d, arm.l)
		F[`Palm{s}`] = palm
		local hinge = way(palm, norm(cross(d0, l0)))
		local fa = -arm.open -- opens away from the palm
		F[`Finger{s}`] = { p = at(palm, rest[`Finger{s}`] - w0), x = around(palm.x, hinge, fa), y = around(palm.y, hinge, fa), z = around(palm.z, hinge, fa) }
		-- the small hands by the mouth: never still while it tastes
		local busy = plan.brush or 0
		local f = head
		for i = 1, 3 do
			local name = `Small{s}{i}`
			local b = 0.10 * wander(self.t * 1.3 + i, self.seed + 40 + sg * i) + busy * 0.35 * sin(self.t * 13 + i * 1.1 + sg)
			local x, yy, z = bend(f, b * (i == 3 and 1.6 or 1), 0.3 * b * sg)
			f = { p = at(f, rest[name] - (i == 1 and rest.Head or rest[`Small{s}{i - 1}`])), x = x, y = yy, z = z }
			F[name] = f
		end
		local m = 0.12 * max(0, wander(self.t * 2.1, self.seed + 50 + sg)) + busy * 0.4 * (0.5 + 0.5 * sin(self.t * 11 + sg))
		local mx, my, mz = bend(head, -m * 0.4, m * sg)
		F[`Mouth{s}`] = { p = at(head, rest[`Mouth{s}`] - rest.Head), x = mx, y = my, z = mz }
	end
	-- 7. legs: the hooks stay where they hold; the knees take up what the body does
	for k, leg in LEGS do
		local ring: Frame = F[RING[leg.ring]]
		for _, s in { "L", "R" } do
			local sg = s == "L" and 1 or -1
			local A, B, C, D = rest[`Leg{s}{k}a`], rest[`Leg{s}{k}b`], rest[`Leg{s}{k}c`], rest[`Leg{s}{k}d`]
			local fp, fa, fo = world.path(self.s + leg.at)
			local fy = norm(cross(fo, fa))
			local hip = at(ring, A - rest[RING[leg.ring]])
			local tap = self.lift * (0.8 + 0.2 * k)
			local hook = fp + fy * sg * (CFG.Timber + 0.30 + 0.9 * tap) + fo * (0.35 + 1.5 * tap)
			local bite = norm(-fo * (1 - 0.5 * tap) - fy * sg * 0.75 + fa * 0.1)
			if plan.loose then
				hook = at(ring, D - rest[RING[leg.ring]] + V(0, -sg * 0.6, 1.6))
				bite = way(ring, V(0.3, -0.6 * sg, 0.7))
			end
			-- three pieces from hip to hook, knees out
			local l1, l2, l3 = len(B - A), len(C - B), len(D - C)
			local far = hook - hip
			local lf = len(far)
			local most = l1 + l2 + l3 - 0.05
			-- a leg that can no longer reach lets go and hangs ready, and takes hold again when it can
			local id = s .. k
			local g = self.foot[id] or 1
			if lf > most * 0.97 then self.free = self.free or {}; self.free[id] = true elseif lf < most * 0.88 and self.free then self.free[id] = nil end
			g += ((self.free and self.free[id] and 0 or 1) - g) * min(1, dt * 14)
			self.foot[id] = g
			if g < 0.999 then
				local hang = at(ring, D - rest[RING[leg.ring]] + V(0.8, sg * 0.5, 0.9))
				hook, bite = mix(hang, hook, g), norm(mix(way(ring, V(0.5, -0.5 * sg, -0.6)), bite, g))
				far = hook - hip
				lf = len(far)
			end
			if lf > most then hook = hip + norm(far) * most end
			local j1 = hip + ring.y * sg * l1 * 0.85 - ring.z * l1 * 0.45
			local j2 = mix(j1, hook, 0.42) + ring.y * sg * 1.2
			for _ = 1, 5 do
				j2 = hook + norm(j2 - hook) * l3
				j1 = j2 + norm(j1 - j2) * l2
				j1 = hip + norm(j1 - hip) * l1
				j2 = j1 + norm(j2 - j1) * l2
			end
			j2 = hook + norm(j2 - hook) * l3
			local X = V(1, 0, 0)
			F[`Leg{s}{k}a`] = carry(hip, norm(B - A), X, norm(j1 - hip), ring.x)
			F[`Leg{s}{k}b`] = carry(j1, norm(C - B), X, norm(j2 - j1), ring.x)
			F[`Leg{s}{k}c`] = carry(j2, norm(D - C), X, norm(hook - j2), ring.x)
			F[`Leg{s}{k}d`] = carry(hook, rig.hook[`{s}{k}`] :: vector, X, bite, ring.x + ring.z * 0.2)
		end
	end
	-- 8. feelers: loose rods, pulled towards their place, dragged by the air
	self.spread += ((plan.spread or 0.2) - self.spread) * min(1, dt * 6)
	for _, s in { "L", "R" } do
		local sg = s == "L" and 1 or -1
		for _, set in { { "Feel", 5 }, { "Brush", 3 } } do
			local kind, many = set[1] :: string, set[2] :: number
			local key = kind .. s
			local nodes = self.feelers[key]
			local root = at(head, rest[`{key}1`] - rest.Head)
			local quiet = plan.calm == 1 and 0.35 or 1
			local sweep = quiet * (0.16 * wander(self.t * 1.9, self.seed + 60 + sg * 3) + 0.10 * sin(self.t * 5.3 + sg * 1.4))
			local up = kind == "Feel" and 0.10 + sweep or (plan.brush or 0) * (0.35 * sin(self.t * 9 + sg)) - 0.15 * (plan.brush or 0) + 0.5 * sweep
			local wide = sg * (kind == "Feel" and self.spread * 0.6 - 0.12 or 0.1 * self.spread)
			local g: Frame = { p = root, x = head.x, y = head.y, z = head.z }
			local fresh = nodes == nil
			if fresh then nodes = {}; self.feelers[key] = nodes end
			local prev, pf = root, g
			for i = 1, many do
				local o0 = (i < many and rest[`{key}{i + 1}`] or rig.tip[key]) - rest[`{key}{i}`]
				local gx, gy, gz = bend(pf, up * (i == 1 and 1 or 0.55), wide * (i == 1 and 1 or 0.35))
				local want = prev + gx * o0.x + gy * o0.y + gz * o0.z
				local nd = nodes[i]
				if not nd then nd = { p = want, v = V(0, 0, 0) }; nodes[i] = nd end
				local stiff = CFG.Feeler * (1.9 - 0.25 * i) * (kind == "Brush" and 3 or 1)
				nd.v += ((want - nd.p) * stiff - nd.v * CFG.FeelerDrag) * dt + speed * (CFG.FeelerDrag * dt * 0.9)
				local p = nd.p + nd.v * dt
				local L = len(o0)
				local wd0, pd = norm(want - prev), norm(p - prev) -- a rod, not a string: it gives a little at every joint and no more
				local c = dot(wd0, pd)
				if c < 0.955 then
					local across = pd - wd0 * c
					if len(across) > 1e-4 then p = prev + (wd0 * 0.955 + norm(across) * 0.2966) * L; nd.v *= 0.8 end
				end
				p = prev + norm(p - prev) * L
				nd.v = (p - nd.p) / dt
				nd.p = p
				local f = carry(prev, norm(o0), V(0, 0, 1), norm(p - prev), gz)
				F[`{key}{i}`] = f
				prev, pf = p, f
			end
		end
	end
	-- 9. breast plates
	for name, c in self.cup do
		local breath = 0.035 + 0.03 * sin(self.t * 1.7 + self.seed)
		c.a, c.v = spring(c.a, c.v, c.want * 1.15 + breath, 13, 0.4, dt)
		if c.a < 0 then c.a, c.v = 0, -c.v * 0.25 end -- they clap shut
		local ring: Frame = F["P" .. string.sub(name, 4)]
		for _, s in { "L", "R" } do
			local b = c.a * (s == "L" and 1 or -1)
			local key = name .. s
			F[key] = { p = at(ring, rest[key] - rest["P" .. string.sub(name, 4)]), x = ring.x, y = around(ring.y, ring.x, b), z = around(ring.z, ring.x, b) }
		end
		F["Lamp" .. string.sub(name, 4)] = { p = at(ring, rest["Lamp" .. string.sub(name, 4)] - rest["P" .. string.sub(name, 4)]), x = ring.x, y = ring.y, z = ring.z }
	end
	-- 10. the lamp it carries: hangs between the claws, then lies in its breast
	local l, r = F.PalmL, F.PalmR
	local grip = (at(l, rig.palm.L.along * 2.35 + rig.palm.L.teeth * 0.7) + at(r, rig.palm.R.along * 2.35 + rig.palm.R.teeth * 0.7)) * 0.5
	F.Grip = { p = grip, x = p2.x, y = p2.y, z = p2.z }
	if self.held == "claws" then
		if not self.off then
			self.lamp = self.home + (grip - self.home) * 0.25 -- still on its hook, it only jerks
		else
			self.lamp = self.lamp + (grip - self.lamp) * min(1, dt * 22)
		end
	elseif self.held == "breast" then
		self.lamp = F.Lamp3.p
	else
		self.lamp = self.home or world.lamp
	end
end

-- the blow: a rod in each claw, one stud thick or so, there only while the claws fly and shut. The server asks each fighter in reach once a step
CFG.Blow = { From = 0.92, To = 1.24, Thick = 0.95, Long = 5.0, Damage = 18, Pause = 2.3 }
function Stalk.blow(self: any): { { a: vector, b: vector, r: number } }?
	local t = self.t - self.since
	local B = CFG.Blow
	if self.mode ~= "strike" or t < B.From or t > B.To then return nil end
	local rods: { { a: vector, b: vector, r: number } } = {}
	for _, s in { "L", "R" } do
		local f: Frame = self.frames["Palm" .. s]
		local d = self.rig.palm[s]
		local side = way(f, d.teeth) * 0.45
		table.insert(rods, { a = f.p + side, b = f.p + way(f, d.along) * B.Long + side, r = B.Thick })
	end
	return rods
end
-- does the blow touch somebody who stands from `foot` to `head`, `r` thick
function Stalk.touches(self: any, foot: vector, head: vector, r: number): boolean
	for _, rod in self:blow() or {} do
		for i = 0, 6 do -- points along the claw against the nearest point of the body
			local p = rod.a + (rod.b - rod.a) * (i / 6)
			local h = head - foot
			local q = foot + h * clamp(dot(p - foot, h) / dot(h, h), 0, 1)
			if len(p - q) < rod.r + r then return true end
		end
	end
	return false
end

function Stalk.pose(self: any, out: { number })
	Live.numbers(self.rig, self.frames, out)
end

return Stalk
