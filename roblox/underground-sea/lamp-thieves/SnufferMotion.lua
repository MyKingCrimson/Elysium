--!strict
--!native
-- Purpose: how the snuffer moves. Nothing is played back. A flat ribbon of a fish: it lies with its side on the timber, wound twice round it; the free neck is a row of weights on springs and turns so that its back is on the outside of the bow. Bell, fin and gullet come after on their own clocks.
-- Dependencies: LivePose, SnufferRig (joints at rest). No instances: the client lays the result on bones, the server runs the same code for the blow.
-- Public: wind(stem, options) -> road; new(rig, road, seed) -> snuffer; :order(name, args); :step(dt, world); :pose(out); :blow(); :touches(foot, head, r); .events, .lamp, .lit (lamps it has swallowed), .glow (1 to 7: how much of each pair of slits shows).
--
-- world = { ship = Frame (the ship's own zero and axes, moving), lamp = vector?, foe = vector? }, studs. The road is laid once in the ship's own axes.
local V, dot, cross, norm, len = vector.create, vector.dot, vector.cross, vector.normalize, vector.magnitude
local sin, cos, clamp, max, min, pi = math.sin, math.cos, math.clamp, math.max, math.min, math.pi
local Live = require("./LivePose")
type Frame = Live.Frame
local smooth, mix, wander, around, at, way, spring = Live.smooth, Live.mix, Live.wander, Live.around, Live.at, Live.way, Live.spring

local CFG = {
	Joints = 42, Gap = 72.8 / 42, Neck = 17, -- the last 17 joints are free, the rest lies on the road
	Thick = 0.95, -- half its breadth, where it presses on the timber
	Push = 6.6, Beat = 1.9, -- climbing: studs and seconds a push
	Step = 1 / 90,
	Stiff = { 12, 11.5, 10.8, 10, 9.2, 8.5, 7.9, 7.4, 7.0, 6.7, 6.5, 6.4, 6.3, 6.2, 6.1, 6.0, 6.0 }, Damp = 0.5, -- the neck, from the timber outwards
	Haste = 2.6, -- radians a second a joint of the neck turns at most when it does not strike
	Bell = 11, BellDamp = 0.46, Lobes = 8,
	Fin = 7, FinDamp = 0.32,
	Blow = { From = 1.12, To = 1.6, Thick = 4.0, Damage = 34, Pause = 3.0, Correct = 14, Most = 16 },
}
local LONG = CFG.Joints * CFG.Gap
local NECK = CFG.Neck * CFG.Gap
local FIRST = CFG.Joints - CFG.Neck -- the joint the neck grows from

local Snuffer = {}
Snuffer.__index = Snuffer
Snuffer.CFG = CFG

-- lays the road: out of the water, round the timber, up to where the neck lets go
function Snuffer.wind(stem: { vector }, o: any): any
	local run = { 0 }
	for i = 2, #stem do run[i] = run[i - 1] + len(stem[i] - stem[i - 1]) end
	local function timber(s: number): (vector, vector, vector)
		local i = 1
		while i < #stem - 1 and run[i + 1] < s do i += 1 end
		local k = (s - run[i]) / (run[i + 1] - run[i])
		local a = norm(stem[i + 1] - stem[i])
		local b = i + 2 <= #stem and norm(stem[i + 2] - stem[i + 1]) or a
		a = norm(mix(a, b, clamp(k, 0, 1)))
		return stem[i] + (stem[i + 1] - stem[i]) * k, a, norm(cross(V(0, 1, 0), a))
	end
	local pts, sides = {}, {}
	local r = (o.Radius or 0.85) + CFG.Thick
	local n = 90
	for i = 0, n do
		local u = i / n
		local p, a, out = timber(o.From + (o.To - o.From) * u)
		-- up the free side first; it only winds round above the rail, where no planks are in the way
		local w = o.Start + 0.5 * min(u / o.Rail, 1) + (o.Turns * 2 * pi) * max(0, (u - o.Rail) / (1 - o.Rail)) ^ 1.15
		local d = out * cos(w) + cross(a, out) * sin(w)
		-- below, the coil opens and runs away from the ship into the water
		local wide = r + (o.Open or 14) * (1 - smooth(0, o.Rail, u)) ^ 1.5
		local q = p + d * wide
		local dry = smooth(0.08, 0.46, u) -- it comes up out of the sea, not through the air
		pts[i + 1] = V(q.x, q.y, min(q.z, (o.Deep or -8) + (q.z - (o.Deep or -8)) * dry))
		sides[i + 1] = -d
	end
	-- the part in the water, long enough for the whole animal
	local t = norm(pts[1] - pts[3])
	local away = {}
	local p, d = pts[1], t
	for i = 1, 60 do
		d = norm(d + norm(V(o.Away.x, o.Away.y, o.Away.z)) * 0.07)
		p += d * 1.6
		table.insert(away, 1, p)
	end
	local road: any = { p = {}, side = {}, len = {} }
	for _, q in away do table.insert(road.p, q); table.insert(road.side, sides[1]) end
	for i, q in pts do table.insert(road.p, q); table.insert(road.side, sides[i]) end
	road.len[1] = 0
	for i = 2, #road.p do road.len[i] = road.len[i - 1] + len(road.p[i] - road.p[i - 1]) end
	road.top = road.len[#road.p]
	road.side1 = road.p[#road.p].y >= road.p[#road.p - 1].y and 1 or -1 -- the side of the ship it winds towards
	road.along = {}
	for i = 1, #away do road.along[i] = select(2, timber(o.From)) end
	for i = 0, n do table.insert(road.along, (select(2, timber(o.From + (o.To - o.From) * i / n)))) end
	road.stem = {}
	for i = 1, #stem, 2 do table.insert(road.stem, stem[i]) end
	table.insert(road.stem, stem[#stem])
	road.stop = road.top + NECK -- how far the head goes
	return road
end

-- keeps a point of the neck off the timber: where to, if it is nearer than `r`
local function clear(stem: { vector }, p: vector, r: number, other: vector): vector
	local best, from = 1e9, p
	for i = 1, #stem - 1 do
		local a = stem[i]
		local ab = stem[i + 1] - a
		local q = a + ab * clamp(dot(p - a, ab) / dot(ab, ab), 0, 1)
		local d = len(p - q)
		if d < best then best, from = d, q end
	end
	if best >= r then return p end
	return from + norm((p - from) + other * 0.4) * r
end

local function on(road: any, s: number): (vector, vector, vector)
	local L = road.len
	local a, b = 1, #L
	if s >= L[b] then
		return road.p[b] + norm(road.p[b] - road.p[b - 1]) * (s - L[b]), road.side[b], road.along[b]
	end
	s = max(s, 0)
	while b - a > 1 do
		local m = (a + b) // 2
		if L[m] <= s then a = m else b = m end
	end
	local k = (s - L[a]) / (L[b] - L[a])
	return mix(road.p[a], road.p[b], k), norm(mix(road.side[a], road.side[b], k)), road.along[a]
end

function Snuffer.new(rig: any, road: any, seed: number): any
	local self = setmetatable({
		rig = rig, road = road, seed = seed, t = 0, mode = "still", since = 0, args = {}, events = {}, q = 0, frames = {}, neck = {}, bell = {}, fin = {}, glow = {}, lit = 0, tongue = 0, vtongue = 0, held = nil,
	}, Snuffer) :: any
	for k = 0, CFG.Lobes - 1 do self.bell[k] = { a = -0.05, v = 0, b = -0.06, w = 0 } end
	return self
end

function Snuffer.order(self: any, name: string, args: any)
	self.mode, self.since, self.args, self.from = name, self.t, args or {}, self.q
	self.aim, self.thrown, self.reeled = nil, false, false
end

-- a bow of a given length from p along a to g, arriving along d
local function bow(p: vector, a: vector, g: vector, d: vector, L: number): (vector, vector, vector, vector)
	local far = g - p
	if len(far) > L * 0.965 then g = p + norm(far) * L * 0.965 end
	local lo, hi = 0.02 * L, 2.6 * L
	local function long(h: number): number
		local s, last = 0, p
		for i = 1, 14 do
			local u = i / 14
			local v = 1 - u
			local q = p * v ^ 3 + (p + a * h) * (3 * v * v * u) + (g - d * h) * (3 * v * u * u) + g * u ^ 3
			s += len(q - last)
			last = q
		end
		return s
	end
	for _ = 1, 9 do
		local h = (lo + hi) / 2
		if long(h) < L then lo = h else hi = h end
	end
	return p, p + a * lo, g - d * lo, g
end

local ORDERS: { [string]: (any, number, any, Frame, Frame) -> any } = {}

-- as long as the neck's foot is in the sea, all of it is: the head comes up the timber first, not out of the open water
local function lower(goal: vector, base: Frame, s: Frame): vector
	local low = dot(base.p - s.p, s.z)
	local under = 1 - smooth(-13, -5, low)
	return under > 0 and goal - s.z * under * max(0, dot(goal - s.p, s.z) - min(-5, low + 6)) or goal
end

-- how it carries its neck when it wants nothing: up, over, the bell hanging and turning about
local function carry(self: any, base: Frame, s: Frame, quiet: number): (vector, vector)
	local w, v = wander(self.t * 0.55, self.seed), wander(self.t * 0.43, self.seed + 9)
	local goal = base.p + norm(self.along + s.z * 0.3) * (17 + 1.6 * v) + base.x * 5 + self.outward * 7 + s.y * 5.5 * w * quiet
	return lower(goal, base, s), norm(self.outward * 0.8 - s.z * (0.45 + 0.3 * v) + s.y * 0.7 * w * quiet)
end

function ORDERS.still(self: any, t: number, world: any, base: Frame, s: Frame): any
	local g, d = carry(self, base, world.ship, 1)
	return { goal = g, dir = d, open = -0.05 + 0.03 * sin(self.t * 1.1), ripple = 0.03, look = world.lamp }
end

function ORDERS.climb(self, t, world, base, s)
	-- in pushes: it gathers, shoves half a fathom up, and rests on the timber
	local B = CFG.Beat
	local n = t // B
	local u = t / B - n
	local to = self.args.to or self.road.top + NECK
	local left = to - self.from
	local many = max(1, math.ceil(math.abs(left) / CFG.Push - 0.05))
	local per = left / many
	self.q = self.from + per * min(many, n + smooth(0.12, 0.86, u))
	self.shove = sin(pi * smooth(0.12, 0.86, u))
	if n >= many then
		self.q, self.shove = to, 0
		self:order("still")
		self.events.there = true
	end
	local g, d = carry(self, base, world.ship, 0.8)
	-- the coil turns round the timber under it, the neck does not: it hangs clear on the side away from the ship and sways
	local S: Frame = world.ship
	local w = wander(self.t * 0.5, self.seed)
	local g = lower(base.p + S.x * 13 + S.z * (13 + 2 * sin(pi * u)) + S.y * 3.5 * w, base, S)
	return { goal = g, dir = norm(S.x * 0.8 - S.z * 0.4 + S.y * 0.4 * w), from = norm(base.x * 0.5 + S.x * 0.5 + S.z * 0.35), open = -0.07, ripple = 0.02, look = world.lamp }
end

function ORDERS.take(self, t, world, base, s)
	local lamp: vector = self.home or world.lamp
	self.home = lamp
	local g0, d0 = carry(self, base, world.ship, 0.3)
	-- the lamp hangs from the hook's tip, so it comes from above, a little from the ship's side of the hook
	local d = norm(world.ship.z * -0.93 - self.outward * -0.36)
	-- finds it, hangs over it, waits, and comes down slowly; light under the rim, then none
	local find, down = smooth(0.0, 2.3, t), smooth(3.0, 4.4, t)
	local over = lamp - d * (10.6 - 6.0 * down) + world.ship.y * 0.5 * wander(self.t * 0.8, self.seed) * (1 - down)
	over += self.miss or V(0, 0, 0)
	local plan: any = { goal = mix(g0, over, find), dir = norm(mix(d0, d, find)), open = mix(-0.05, 0.06, smooth(1.4, 2.6, t)), ripple = 0.03, tongue = 1.0 * down, look = lamp, part = down, steady = smooth(2.0, 2.8, t) }
	if t > 4.6 then -- shuts, lobe after lobe
		plan.open, plan.ripple, plan.wave = -0.13, 0, true
		if t > 5.0 and self.held == nil then
			self.held, self.gone = "bell", 0
			self.events.dark = true
		end
	end
	if self.held then
		plan.tongue = 0
		-- two wrenches backward, then the lump goes down its neck past every hole
		plan.part = 1 - smooth(6.3, 6.9, t)
		local pull = 1.2 * smooth(5.35, 5.5, t) * (1 - smooth(5.6, 5.95, t)) + 3.0 * smooth(6.2, 6.4, t)
		local home = smooth(8.6, 10.6, t)
		plan.goal = mix(over - d * pull, g0 + world.ship.z * 4 * sin(pi * home), home)
		plan.dir = norm(mix(d, d0, home))
		plan.snap = (t > 5.3 and t < 5.7) or (t > 6.15 and t < 6.55)
		if t > 6.4 and self.held == "bell" then
			self.held = "neck"
			self.events.off = true
		end
		self.gone = max(self.gone, smooth(6.8, 9.2, t))
		if t > 11.0 then
			self.held, self.home, self.gone = nil, nil, nil
			self.events.done = true
			self:order("still")
		end
	end
	return plan
end

function ORDERS.strike(self, t, world, base, s)
	-- 1.1 s of warning: the neck draws back into an S, the bell gapes and shivers. Then all of the neck goes at once
	local foe: vector = self.aim or world.foe
	if t < 0.78 then foe = world.foe end
	self.aim = foe
	local g0, d0 = carry(self, base, world.ship, 0.2)
	local d = norm(foe - (base.p + world.ship.z * 14))
	local draw, throw, home = smooth(0, 0.7, t), smooth(1.08, 1.28, t), smooth(1.7, 2.8, t)
	-- it rears away from its prey first, the mouth turned on it
	local flat = d - world.ship.z * dot(d, world.ship.z)
	local ready = base.p + world.ship.z * 20 + (len(flat) > 0.05 and norm(flat) * -5 or V(0, 0, 0))
	-- the neck is long and the prey may be near: what the throw falls short, it corrects while it flies
	local head: Frame? = self.frames.S41
	if throw > 0.3 and home == 0 and head then
		local e = foe - (head.p + head.x * (CFG.Gap + 4.2))
		local m = (self.short or V(0, 0, 0)) + e * min(1, self.dt * CFG.Blow.Correct)
		self.short = len(m) > CFG.Blow.Most and norm(m) * CFG.Blow.Most or m
	elseif throw == 0 then
		self.short = nil
	end
	local far = foe - d * 3.6 + (self.short or V(0, 0, 0))
	local plan: any = { goal = mix(mix(g0, ready, draw), far, throw * (1 - home)), dir = norm(mix(d0, d, max(draw, throw) * (1 - home))), look = foe }
	plan.open = mix(-0.05, 0.60, smooth(0.1, 0.7, t)) - 0.75 * smooth(1.24, 1.32, t) + 0.20 * home
	plan.ripple = 0.07 * draw * (1 - throw)
	plan.fast = 5
	plan.rise = t > 1.04 -- what it does not need of its neck goes up in a bow, not sideways into the timber
	plan.snap = t > 1.06 and t < 1.7
	if t > 1.1 and not self.thrown then
		self.thrown = true
		self.events.throw = true
	end
	if t > 2.9 then self:order("still") end
	return plan
end

function ORDERS.hurt(self, t, world, base, s)
	-- it flinches from the wound, bell shut, and coughs up the last lamp
	local g0 = carry(self, base, world.ship, 0.2)
	if not self.reeled then
		self.reeled = true
		self.events.hurt = true
		if self.lit > 0 or self.held then
			self.lit, self.held, self.home, self.gone = max(0, self.lit - 1), nil, nil, nil
			self.events.lost = true
		end
	end
	local k = smooth(0, 0.12, t) * (1 - smooth(0.7, 1.6, t))
	if t > 1.7 then self:order("still") end
	return { goal = g0 + world.ship.z * 4 * k + self.outward * 5 * k, dir = norm(world.ship.z * k + self.outward), open = -0.2 + 0.6 * smooth(0.25, 0.4, t) * (1 - smooth(0.7, 0.9, t)), ripple = 0.1, snap = t < 0.5 }
end

function ORDERS.drop(self, t, world, base, s)
	-- dead: the neck goes down first, then the coil lets go and the sea takes it tail first
	local g0, d0 = carry(self, base, world.ship, 0)
	if not self.reeled then
		self.reeled = true
		self.events.hurt = true
		self.lit, self.held, self.home, self.gone = 0, nil, nil, nil
	end
	local to = self.args.to or 0
	local u = clamp((t - 0.7) / 3.6, 0, 1)
	self.q, self.shove = self.from + (to - self.from) * u * u, 0
	local limp = smooth(0.1, 1.3, t)
	local down = base.p + self.outward * 16 - world.ship.z * 15
	if t > 4.6 then self:order("still") end
	return { goal = mix(g0, down, limp), dir = norm(mix(d0, self.outward * 0.3 - world.ship.z, limp)), open = 0.25 * limp, ripple = 0 }
end

function Snuffer.step(self: any, dt: number, world: any)
	self.events = {}
	local n = max(1, math.ceil(dt / CFG.Step - 1e-6))
	for _ = 1, n do self:tick(dt / n, world) end
end

function Snuffer.tick(self: any, dt: number, world: any)
	local rig, F = self.rig, self.frames
	local rest = rig.at
	local S: Frame = world.ship
	self.t += dt
	self.dt = dt
	local t = self.t - self.since
	local G = CFG.Gap
	local function toWorld(p: vector): vector return S.p + S.x * p.x + S.y * p.y + S.z * p.z end
	local function turn(p: vector): vector return S.x * p.x + S.y * p.y + S.z * p.z end
	-- 1. the body on the road, tail to neck
	local pts: { [number]: vector }, sides: { [number]: vector } = {}, {}
	local shove = self.shove or 0
	for i = 0, FIRST do
		local u = self.q - (LONG - i * G)
		-- the push runs through it: where it passes, the coil swells away from the timber and shortens
		u += 0.9 * shove * sin(i * 0.6 - self.t * 3.3) * 0.5
		local p, side, along = on(self.road, u)
		local free = 1 - smooth(-22, -6, u - self.road.top) -- how much of it hangs in the water
		local wag = free * (0.35 + 2.6 * (1 - i / FIRST)) * sin(self.t * 1.35 + i * 0.35 + self.seed)
		p += side * (wag - 0.10 * sin(self.t * 1.25 - i * 0.33) * (1 - free) - 0.16 * shove * (1 - free))
		pts[i], sides[i] = toWorld(p), turn(side)
		self.along = turn(along)
	end
	local a = norm(pts[FIRST] - pts[FIRST - 1])
	local sd = norm(sides[FIRST] - a * dot(sides[FIRST], a))
	-- +y is its left: which of its sides lies on the timber follows from the way it winds; here the right side
	local y = -sd
	local base: Frame = { p = pts[FIRST], x = a, y = y, z = cross(a, y) }
	local speed = self.basePlace and (base.p - self.basePlace) / dt or V(0, 0, 0)
	self.basePlace = base.p
	local out = -sides[FIRST]
	out = norm(out - S.z * dot(out, S.z))
	self.outward = self.outward and norm(mix(self.outward, out, min(1, dt * 8))) or out
	self.side = self.road.side1
	-- 2. what is asked for, and the bow the neck should lie in
	local plan: any = (ORDERS :: any)[self.mode](self, t, world, base, S)
	local b0, b1, b2, b3 = bow(base.p, plan.rise and norm(base.x * 0.4 + S.z) or plan.from or base.x, plan.goal, plan.dir, NECK)
	local neck = self.neck
	local aside = self.mode == "climb" and V(1, 0, 0) or V(0, self.side, 0)
	local prev, before = base.p, base.x
	pts[FIRST] = base.p
	for k = 1, CFG.Neck do
		local u = k / CFG.Neck
		local v = 1 - u
		local want = b0 * v ^ 3 + b1 * (3 * v * v * u) + b2 * (3 * v * u * u) + b3 * u ^ 3
		want += S.z * 0.10 * sin(self.t * 1.25 - k * 0.33) + S.y * 0.22 * u * wander(self.t * 0.9 - k * 0.13, self.seed + 3)
		local function off(q: vector): vector
			local l = q - S.p
			return toWorld(clear(self.road.stem, V(dot(l, S.x), dot(l, S.y), dot(l, S.z)), k <= 2 and 1.6 or (self.mode == "take" and k >= CFG.Neck - 2) and 0.9 or 2.0, aside))
		end
		want = off(want)
		local n = neck[k]
		if not n then n = { p = want, v = V(0, 0, 0) }; neck[k] = n end
		local w = CFG.Stiff[k] * (plan.snap and (plan.fast or 1.8) or 1 + 0.6 * (plan.steady or 0))
		local damp = plan.snap and 0.75 or mix(CFG.Damp, 0.95, plan.steady or 0) -- over the lamp it holds itself still
		-- weights: they come late, go past, swing back; the ship moves and they stay behind a little
		n.v += ((want - n.p) * (w * w) - (n.v - speed * 0.6) * (2 * damp * w)) * dt
		local p = n.p + n.v * dt
		p = off(p)
		local d = norm(p - prev)
		local c = dot(before, d)
		local low, high = 0.89, 0.456
		if k >= CFG.Neck - 1 then low, high = 0.99, 0.141 end -- the skull does not bend
		if c < low then -- a neck, not a rope: one joint gives a fifth of a right angle or so
			local across = d - before * c
			if len(across) > 1e-4 then d = before * low + norm(across) * high end
		end
		if n.d and not plan.snap then -- where the coil turns under it, the way round the timber can change sides at once: the flesh cannot
			local a = math.acos(clamp(dot(n.d, d), -1, 1))
			local most = CFG.Haste * dt
			if a > most then
				local ax = cross(n.d, d)
				d = around(n.d, len(ax) > 1e-4 and norm(ax) or norm(cross(n.d, S.y) + V(1e-4, 0, 0)), most)
			end
		end
		n.d = d
		p = prev + d * G
		before = d
		n.v = mix(n.v, (p - n.p) / dt, 0.5)
		n.p = p
		pts[FIRST + k] = p
		prev = p
	end
	-- 3. frames along it; the back turns slowly from the coil's to the head's
	-- a flat animal bends easily to its side; at the timber its side lies against the wood, and through the neck it turns until its back is outside the bow
	local plane = cross(base.x, plan.goal - base.p)
	if len(plane) > 3 then
		plane = norm(plane)
		self.plane = self.plane and norm(mix(self.plane, plane, min(1, dt * 2.5)) + V(1e-4, 0, 0)) or plane
	end
	local rows: { Frame } = {}
	local lastY: vector? = nil
	for i = 0, CFG.Joints - 1 do
		local x = norm(pts[i + 1] - pts[i])
		if i > 0 then x = norm(x + norm(pts[i] - pts[i - 1]) * 0.5) end
		local yy
		if i <= FIRST then
			local si = sides[i]
			yy = -norm(si - x * dot(si, x))
		else
			local q = lastY :: vector
			yy = norm(q - x * dot(q, x))
			local w = self.plane
			if w then
				w -= x * dot(w, x)
				if len(w) > 0.2 then
					local a = math.atan2(dot(cross(yy, w), x), dot(yy, w))
					yy = around(yy, x, clamp(a, -0.21, 0.21)) -- never more than 12 degrees a joint
				end
			end
		end
		lastY = yy
		local f = { p = pts[i], x = x, y = yy, z = cross(x, yy) }
		rows[i] = f
		F["S" .. i] = f
	end
	local head = rows[CFG.Joints - 1]
	local tip = pts[CFG.Joints]
	-- it feels the warmth of the flame and corrects itself while it comes on
	if self.mode == "take" and not self.held and self.home and t > 2.2 then
		local e = self.home - tip
		e -= head.x * mix(dot(e, head.x), 4.2, smooth(3.4, 4.2, t))
		local m = (self.miss or V(0, 0, 0)) + e * min(1, dt * 1.3)
		self.miss = len(m) > 5 and norm(m) * 5 or m
	elseif self.mode ~= "take" then
		self.miss = nil
	end
	do
		local st = self.road.stem
		local to = toWorld(st[max(1, #st - 5)]) - (tip + head.x * 3)
		to -= head.x * dot(to, head.x)
		self.hook = len(to) > 0.3 and norm(to) or nil
	end
	-- 4. the bell: every lobe on a spring, each a little after its neighbour
	local quick = (plan.snap or plan.fast) and 2.2 or 1
	local mean = 0
	for k = 0, CFG.Lobes - 1 do
		local l = self.bell[k]
		local ang = 2 * pi * k / CFG.Lobes
		local want = plan.open + 0.045 * sin(self.t * 1.7 + k * 0.8) + (plan.ripple or 0) * sin(self.t * (plan.fast and 19 or 7.5) - k * 1.6)
		if plan.wave then want += 0.26 * (1 - smooth(4.6 + k * 0.05, 4.8 + k * 0.05, t)) end
		if plan.part and plan.part > 0 and self.hook then
			want += 0.42 * plan.part * smooth(0.1, 0.95, dot(head.y * sin(ang) + head.z * cos(ang), self.hook)) -- the rim climbs over the timber it hangs from
		end
		-- the bell hangs: its lower lobes sag, and it opens like a skirt when it is thrown about
		l.a, l.v = spring(l.a, l.v, want, CFG.Bell * quick, CFG.BellDamp, dt)
		l.b, l.w = spring(l.b, l.w, want * 1.25 + (want - l.a) * 1.5, CFG.Bell * 0.8 * quick, CFG.BellDamp * 0.9, dt)
		local r = head.y * sin(ang) + head.z * cos(ang)
		local ra, rb = rest[`Lobe{k}a`], rest[`Lobe{k}b`]
		local axis = cross(head.x, r)
		local f: Frame = { p = at(head, ra - rest.S41), x = around(head.x, axis, l.a), y = around(head.y, axis, l.a), z = around(head.z, axis, l.a) }
		F[`Lobe{k}a`] = f
		F[`Lobe{k}b`] = { p = at(f, rb - ra), x = around(f.x, axis, l.b), y = around(f.y, axis, l.b), z = around(f.z, axis, l.b) }
		mean += l.a / CFG.Lobes
	end
	self.gape = mean
	self.tongue, self.vtongue = spring(self.tongue, self.vtongue, (plan.tongue or 0) * (1 + 0.25 * sin(self.t * 9)), 9, 0.5, dt)
	for i = 1, 2 do
		local r = rest["Tongue" .. i]
		F["Tongue" .. i] = { p = at(head, r - rest.S41 + V(self.tongue * 0.5 * i, 0, 0)), x = head.x, y = head.y, z = head.z }
	end
	-- 5. eyes: small clouded balls that turn to the light
	for _, s in { "L", "R" } do
		local r = rest["Eye" .. s]
		local p = at(head, r - rest.S41)
		local f: Frame = { p = p, x = head.x, y = head.y, z = head.z }
		if plan.look then
			local o = way(head, norm(V(0.12, s == "L" and 1 or -1, 0.16)))
			local d = norm(plan.look - p)
			local ax = cross(o, d)
			local l = len(ax)
			if l > 1e-3 then
				local q = min(0.40, math.asin(min(1, l)))
				ax /= l
				f.x, f.y, f.z = around(f.x, ax, q), around(f.y, ax, q), around(f.z, ax, q)
			end
		end
		F["Eye" .. s] = f
	end
	-- 6. the lump in its neck: where the lamp passes the sides give way
	local where: any = nil
	if self.held and self.gone then where = LONG + 3.5 - self.gone * (LONG + 3.5 - rig.holes[#rig.holes]) end
	if self.held == "neck" and self.gone > 0.98 and not self.counted then
		self.counted = true
		self.lit += 1
		self.events.lit = true
	elseif not self.held then
		self.counted = false
	end
	for k, x in rig.holes do
		local i = min(CFG.Joints - 1, x // G)
		local f = rows[i]
		local lump = where and 0.62 * math.exp(-((x - where) / 1.7) ^ 2) or 0
		local breath = 0.05 * sin(self.t * 1.25 - k * 0.45)
		-- a pair of slits lights up when a lamp has come down to it; dark, its light lies under the skin
		local shine = (self.lit > 0 or (self.held == "neck" and where and where < x + 1.2)) and 1 or 0
		self.glow[k] = (self.glow[k] or 0) + (shine - (self.glow[k] or 0)) * min(1, dt * 9)
		local sunk = -0.42 * (1 - self.glow[k])
		for _, s in { "L", "R" } do
			local name = `Gul{s}{k - 1}`
			local side = s == "L" and 1 or -1
			F[name] = { p = at(f, rest[name] - rest["S" .. i]) + f.y * (side * (lump + breath)), x = f.x, y = f.y, z = f.z }
			F[`Lit{s}{k - 1}`] = { p = F[name].p + f.y * (side * sunk), x = f.x, y = f.y, z = f.z }
		end
	end
	if where then
		local i = clamp(where // G, 0, CFG.Joints - 1)
		self.lamp = self.held == "bell" and self.home or at(rows[i], V(where - i * G, 0, 0))
	else
		self.lamp = self.home or world.lamp
	end
	-- 7. the fin: cloth that comes after the body, with a slow wave of its own
	for _, s in { "T" } do
		for k = 0, 9 do
			local name = `Fin{s}{k}`
			local r = rest[name]
			local i = min(CFG.Joints - 1, r.x // G)
			local f = rows[i]
			local l = self.fin[name]
			if not l then l = { a = 0, v = 0, p = f.p }; self.fin[name] = l end
			local move = (f.p - l.p) / dt
			l.p = f.p
			local sg = s == "T" and 1 or -1
			local drag = clamp(dot(move, f.y) * 0.075, -0.8, 0.8) * sg
			-- on the timber the side that touches it has no room
			local want = drag + 0.20 * sin(self.t * 1.6 - k * 0.9 + sg) + (i < FIRST and i > FIRST - 17 and 0.75 or 0)
			l.a, l.v = spring(l.a, l.v, want, CFG.Fin, CFG.FinDamp, dt)
			F[name] = { p = at(f, r - rest["S" .. i]), x = f.x, y = around(f.y, f.x, l.a), z = around(f.z, f.x, l.a) }
		end
	end
	F.Lamp = { p = self.lamp or tip, x = S.x, y = S.y, z = S.z }
end

-- the blow: one ball in the mouth of the bell, on its way from where it was to where it is
function Snuffer.blow(self: any): { a: vector, b: vector, r: number }?
	local t = self.t - self.since
	local B = CFG.Blow
	if self.mode ~= "strike" or t < B.From or t > B.To then
		self.mouth = nil
		return nil
	end
	local h: Frame = self.frames.S41
	local now = h.p + h.x * (CFG.Gap + 4.2)
	local was = self.mouth or now
	self.mouth = now
	return { a = was, b = now, r = B.Thick }
end
-- call once a step: does it have somebody who stands from `foot` to `head`, `r` thick
function Snuffer.touches(self: any, foot: vector, head: vector, r: number): boolean
	local ball = self:blow()
	if not ball then return false end
	for i = 0, 4 do
		local p = ball.a + (ball.b - ball.a) * (i / 4)
		local h = head - foot
		local q = foot + h * clamp(dot(p - foot, h) / dot(h, h), 0, 1)
		if len(p - q) < ball.r + r then return true end
	end
	return false
end

function Snuffer.pose(self: any, out: { number })
	Live.numbers(self.rig, self.frames, out)
end

return Snuffer
