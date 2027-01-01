--!strict
-- Purpose: Shaqum alive. A worm in the ice: he never swims about, he waits under a hole, comes up out of it, is still, snaps, and is gone down it again. Moved live, no film, no instances.
-- Dependencies: LeviathanLiving (shared arithmetic), LeviathanRigShaqum (joints at rest).
-- Public: the same as LeviathanLiving: new(rig, seed, bare?) -> animal with :stage, :windup, :step, :pose(out, track?), :shown(track), :ready().
--
-- Lengths in studs, y above the still sea; shapes in lengths of 30 studs. The place the server tells is his hole.
-- His whole body lies on one line: the neck over the hole (muscle, sixteen springs and more) and the trunk under the ice (fixed for as long as he uses this hole).
-- He slides along that line, head first up and tail first down, so no ring ever leaves the way the one before it took.
-- His temper is the opposite of Lotan's: quite still, only the feelers search, then one quick move and still again. Before a blow even the feelers stop.

local Tools = (require("./LeviathanLiving") :: any).Tools
local soft, hash, wander, catmull, pull, quaternion, put, turns = Tools.soft, Tools.hash, Tools.wander, Tools.catmull, Tools.pull, Tools.quaternion, Tools.put, Tools.turns
local create, dot, cross, magnitude, normalize = vector.create, vector.dot, vector.cross, vector.magnitude, vector.normalize
local sin, cos, exp, abs, min, max, clamp, sqrt, pi = math.sin, math.cos, math.exp, math.abs, math.min, math.max, math.clamp, math.sqrt, math.pi
type V = vector

local U = 30
local N = 18 -- springs from the head (1) to the hole (N)
local CFG = {
	Step = 1 / 75,
	Foot = -4, -- height at which the neck is held by the ice, lengths
	Wait = -2, Under = -8.4, -- how far out he is while only the feelers show; and when they close over a hull
	Aside = 9.4, -- lengths: the feelers grow on his back, so he waits this far before the hull
	Hand = { come = 2.7, feel = 1.75, close = 0.55, between = 0.16, long = 0.5, ring = 128, rail = 14, high = 16, head = { -291, -95 } }, -- the feelers round a hull: seconds before the blow they come up, feel for it, and the first one closes; how far apart the next ones, how long one takes; studs from the middle where they leave the water, and where the tips end
	Trap = { first = 3.2, again = 1.5 }, -- seconds the feelers stand alone in the hole before he comes
	Rise = { slow = 3.1, fast = 1.75 }, -- seconds to come out; fast when he breaks up under a ship
	Yank = 1.25, -- and to be gone again
	Gone = 26, -- lengths down the line where nothing of him shows
	Stare = { 0.7, 2 }, Move = { 0.95, 1.7 }, -- seconds he is still, seconds a move takes
	Mind = 0.55, -- seconds a move needs from the head to the hole
	Turn = 0.75, Twist = 3.5, -- radians a second round the hole; most his neck is wound against the trunk
	Far = 62, Near = 20, -- lengths from the hole a strike can reach
	Grip = 9, -- lengths from the head to the middle of what the sickles close on
	Hold = 3.3, -- seconds he keeps hold after a strike, down at the water
	Deep = -11, -- the trunk under the ice
	Show = -8, -- lengths deep: a piece wholly below is not drawn
}
-- where round the hull each feeler stands, degrees from his back to the left, and in what order they close: the middle one reaches across and stands against the others like a thumb
local ROUND, ORDER = { 180, 42, -42, 112, -112 }, { 4, 0, 2, 1, 3 }
-- arches of the trunk that break out of the ice farther off: where along it, half their length, how high, when after he has risen
local ARCH = { { 56, 30, 11, 0.9 }, { 124, 30, 9, 2.3 }, { 192, 29, 10, 3.6 } }

-- head: ahead (share of the way to the ship), left, up; where it points (ahead, left, up); how strongly the hole and the head pull the curve straight, in shares of the way between them (the numbers that bend his rings least)
type Shape = { number }
local SHAPES: { [string]: Shape } = {
	post = { 0.02, 0, 25, 0.12, 0, 1, 0.9, 1.3 }, -- straight up out of the hole
	hook = { 0.93, 0, 28, 0.5, 0, -0.86, 2.3, 1 }, -- the pose of the approved picture: over the ship, the trap hanging open
	close = { 0.84, 0, 17, 0.72, 0, -0.7, 2.3, 0.9 }, -- comes down to feel the deck
	tower = { 0.3, 0, 47, 0.9, 0, 0.1, 0.7, 1.6 }, -- as high as he goes, listening far
	left = { 0.62, 15, 29, 0.85, -0.15, -0.5, 0.7, 2.1 },
	right = { 0.62, -15, 29, 0.85, 0.15, -0.5, 0.7, 2.1 },
	low = { 0.66, 3, 8.5, 1, -0.05, -0.1, 1.7, 1 }, -- along the water, hearing through it
	cock = { -0.1, 0, 38, 0.95, 0, 0.3, 1.2, 1.9 }, -- the one warning: the neck drawn back in an S, the open trap turned to the ship, dead still
	slump = { 0.86, 6, 3.4, 1, 0.1, -0.05, 1.6, 0.8 }, -- tired: he lies on the water
}
-- what he may choose next: shape, how often, how long he may be still (0 to 1)
local MOODS = { { "hook", 3.2, 1 }, { "close", 2.2, 0.8 }, { "tower", 1.3, 0.5 }, { "left", 1.6, 0.7 }, { "right", 1.6, 0.7 }, { "low", 1.8, 0.9 } }

local UP, AHEAD, LEFT = create(0, 1, 0), create(0, 0, -1), create(-1, 0, 0)
local function ahead(a: number): V
	return create(-sin(a), 0, -cos(a))
end
local function right(a: number): V
	return create(cos(a), 0, -sin(a))
end
local function near(a: number, to: number): number -- the turn `to`, counted on from `a`
	return a + (to - a + pi) % (2 * pi) - pi
end

local Worm = {}
Worm.__index = Worm
local STANDS = { measure = true, hunt = true, slack = true, carcass = true }

function Worm.new(rig: any, seed: number, bare: boolean?): any
	local tracks = rig.tracks
	local self = setmetatable({
		rig = rig, seed = seed % 997 * 5.31, bare = bare == true, calm = false, clock = 0, mode = "hidden", since = 0,
		joints = rig.front + rig.middle * (#tracks - 1) + 2, step_ = rig.step,
		hole = create(0, 0, 0), yaw = 0, spot = create(0, 0, 0), look = nil :: V?, wantYaw = 0, asked = nil :: string?, tired = false, dead = false, far = 37,
		node = {} :: { V }, rate = {} :: { V }, heading = {} :: { number }, turn = 0,
		goal = table.clone(SHAPES.post), from = {} :: { Shape }, aim = {} :: { Shape }, name = "post", moveAt = -100, moveLong = 1, nextMood = 0, moods = 0, stare = 1, pending = nil :: any,
		slid = 0, long = 30, grow = 0, arch = { 0, 0, 0 }, archRate = { 0, 0, 0 }, blow = nil :: any, first = true, wait = 0, fast = false, fromSlid = 0,
		path = {} :: { { number } }, p = {} :: { V }, r = {} :: { V }, u = {} :: { V }, b = {} :: { V },
		head = UP, headRate = create(0, 0, 0), tickTo = { 0, 0 }, tick_ = { 0, 0, 0, 0 }, nextTick = 0, was = nil :: V?, wasRate = create(0, 0, 0), push = create(0, 0, 0),
		sick = 100, sickRate = 0, curl = 0, still = 0, breath = 0, walk = 0, squeeze = 0, wave = 0, over = 0, overRate = 0, out = 0, hand = {} :: any, limb = {} :: any, lips = 0,
	}, Worm)
	for i = 1, N do
		self.from[i], self.aim[i] = table.clone(SHAPES.post), table.clone(SHAPES.post)
	end
	self.index = {}
	for i, name in tracks[1].names do
		self.index[name] = i
	end
	if not self.bare then
		for i = 1, 5 do
			for j = 1, 9 do
				table.insert(self.limb, { n = self.index[`Feel{i}_{j}`], i = i, j = j, a = 0, av = 0, b = 0, bv = 0 })
			end
		end
	end
	if not self.bare then
		self:reach()
	end
	return self
end

---------------------------------------------------------------------- the hand that closes round a hull

local BEND = pi / 180
-- which way feeler `f` runs at `s` studs from its root; c = how far closed, give = degrees its end leans in while it feels about
local function way(f: any, out: V, in_: V, near_: number, s: number, c: number, give: number): V
	local u = clamp((s - near_) / (f.long - near_), 0, 1)
	local k = soft(0, 1, c * 1.45 - 0.45 * u)
	local loose = 1 - k
	local a = -16 + (40 + give + 16 * sin(1.7 * f.t - 4.2 * u)) * u ^ 1.3
	a += (f.lean + (f.curl - f.lean) * u ^ 1.5 - a) * k
	local d = UP * cos(a * BEND) + in_ * sin(a * BEND)
	d = normalize(d + cross(UP, in_) * (0.34 * loose * u * sin(1.25 * f.t - 3.6 * u + 1)))
	local j = soft(near_ - 130, near_ + 90, s)
	return j < 1 and normalize(out * (1 - j) + d * j) or d
end

-- once for every animal: how far each feeler must lean and curl so that its tip ends on the rail. Right, up, back of the hull's middle.
function Worm.reach(self: any)
	local rest = self.rig.tracks[1].rest
	local G = CFG.Hand
	for i = 1, 5 do
		local f = { seg = {}, v = {}, long = 0, lean = 0, curl = 0, c = 0, cv = 0, w = 0, give = 0, gv = 0, t = 0 }
		for j = 1, 8 do
			local a, b = rest[self.index[`Feel{i}_{j}`]], rest[self.index[`Feel{i}_{j + 1}`]]
			local v = create(b[1] - a[1], b[2] - a[2], b[3] - a[3])
			f.seg[j], f.v[j] = magnitude(v), normalize(v)
			f.long += f.seg[j]
		end
		f.long += f.seg[8] * 0.6 -- the tip beyond the last joint
		local q = ROUND[i] * BEND
		f.round = create(-sin(q), 0, cos(q)) -- seen from a worm that looks along -Z
		local o = rest[self.index[`Feel{i}_1`]]
		local root = create(o[1], -o[3] + G.head[1], o[2] + G.head[2])
		local to = f.round * G.ring - root
		local near_, best = magnitude(to), 1e9
		to = normalize(to)
		for lean = -40, 30, 5 do
			for curl = 60, 320, 5 do
				f.lean, f.curl = lean, curl
				local p, s = root, 0
				for j = 1, 8 do
					local d = way(f, to, -f.round, near_, s + f.seg[j] * 0.5, 1, 0)
					local long = j == 8 and f.seg[j] * 1.6 or f.seg[j]
					p += d * long
					s += f.seg[j]
				end
				local off = (dot(p, f.round) - G.rail) ^ 2 + (p.y - G.high) ^ 2 + 0.3 * (lean + 10) ^ 2
				if off < best then
					best, f.best = off, { lean, curl }
				end
			end
		end
		f.lean, f.curl, f.miss = f.best[1], f.best[2], sqrt(best)
		self.hand[i] = f
	end
end

local function grasp(self: any, h: number)
	local t, b, G = self.clock, self.blow, CFG.Hand
	local on = b ~= nil and b.id == "feelers" and self.mode == "trap"
	local e = on and t - b.at or -99
	for i, f in self.hand do
		f.t = t + i * 2.3 + wander(self.seed + i, t * 0.4)
		f.w += ((on and 1 or 0) - f.w) * min(1, h * (on and 30 or 5))
		local first = -G.close + ORDER[i] * G.between
		f.c = on and soft(first, first + G.long, e) or f.c * (1 - min(1, h * 3))
		-- one after another they lean in, touch, and draw back
		local turn = -G.feel + ORDER[(i + 1) % 5 + 1] * 0.2
		local to = on and 46 * soft(turn, turn + 0.35, e) * (1 - soft(turn + 0.4, turn + 0.75, e)) + 9 * wander(self.seed + i * 3, t * 0.8) or 0
		f.give, f.gv = pull(f.give, f.gv, to, 9, 0.7, h, 0)
	end
end

---------------------------------------------------------------------- the hole and the way under the ice

local function dig(self: any, place: V, yaw: number)
	self.hole, self.yaw = create(place.x, 0, place.z), yaw
	self.holes = (self.holes or 0) + 1
	local k = self.seed + self.holes * 2.7
	local side = hash(k) < 0.5 and -1 or 1
	table.clear(self.path)
	local x, z = 0, 0
	local s = 0
	while s < 330 do
		-- a quarter bend out of the hole, then away from the ship in wide bends
		local q = min(1, s / 15)
		local a = yaw + side * (0.55 * soft(74, 100, s) * sin(s / 47) + 0.9 * soft(70, 130, s) * sin(s / 39 + hash(k + 1)))
		local w = { 0, 0, 0 }
		for i, c in ARCH do
			w[i] = (c[3] - CFG.Deep) * soft(1, 0, abs(s - c[1]) / c[2])
		end
		table.insert(self.path, { s, x, z, CFG.Foot + (CFG.Deep - CFG.Foot) * (1 - cos(q * pi / 2)) ^ 0.75, a, w[1], w[2], w[3] })
		local d = s < 42 and 2 or 3.5
		local flat = d * sin(q * pi / 2)
		x += sin(a) * flat
		z += cos(a) * flat
		s += d
	end
end

local function begin(self: any, mode: string)
	self.mode, self.since = mode, self.clock
end

-- he is at a hole, under it, and nothing of him shows
local function arrive(self: any, place: V, yaw: number)
	dig(self, place, yaw)
	for i = 1, N do
		self.from[i], self.aim[i] = table.clone(SHAPES.post), table.clone(SHAPES.post)
		self.heading[i] = yaw
	end
	self.goal, self.name, self.moveAt, self.turn = table.clone(SHAPES.post), "post", -100, 0
	self:reset()
	self.slid = self.long + 9
	for i in ARCH do
		self.arch[i], self.archRate[i] = 0, 0
	end
	self.head, self.headRate, self.was = UP, create(0, 0, 0), nil
	self.sick, self.sickRate = 70, 0
	begin(self, "trap")
end

function Worm.stage(self: any, stage: string, _t: number)
	self.asked = STANDS[stage] and "up" or "down"
	self.tired, self.dead = stage == "slack" or stage == "carcass", stage == "carcass"
	self.first = stage == "measure" or self.first
end

function Worm.ready(self: any): boolean
	return self.mode == "stand" and self.blow == nil and self.clock - self.since > 1
end

-- "sickles": he strikes out of this hole. "breach": he is gone, and comes up under the place. "feelers": only the feelers come up there and close.
function Worm.windup(self: any, id: string, x: number, z: number, seconds: number, t: number)
	if self.mode == "hidden" or (id == "sickles" and self.mode ~= "stand") then
		return
	end
	local d = create(x, 0, z) - self.hole
	local far = magnitude(d) / U
	self.blow = { id = id, at = t + seconds, told = t, place = create(x, 0, z), yaw = far > 1 and math.atan2(-d.x, -d.z) or self.heading[1], far = far }
	self.pending = nil
	if id == "sickles" then
		for i = 1, N do
			self.from[i] = table.clone(self.aim[i])
		end
	end
end

---------------------------------------------------------------------- will

local function change(self: any, name: string, long: number)
	for i = 1, N do
		self.from[i] = table.clone(self.aim[i])
	end
	self.name, self.goal, self.moveAt, self.moveLong = name, table.clone(SHAPES[name]), self.clock, long
end

local function mood(self: any)
	self.moods += 1
	local k = self.seed + self.moods * 3.7
	local sum = 0
	for _, m in MOODS do
		sum += m[1] ~= self.name and m[2] or 0
	end
	local at, pick = hash(k) * sum, MOODS[1]
	for _, m in MOODS do
		if m[1] ~= self.name then
			at -= m[2] :: number
			if at <= 0 then
				pick = m
				break
			end
		end
	end
	change(self, pick[1], CFG.Move[1] + (CFG.Move[2] - CFG.Move[1]) * hash(k + 1))
	local g = self.goal
	g[1] *= 0.9 + 0.2 * hash(k + 2)
	g[2] += 7 * (hash(k + 3) * 2 - 1)
	g[3] *= 0.9 + 0.22 * hash(k + 4)
	local stare = CFG.Stare[1] + (CFG.Stare[2] - CFG.Stare[1]) * pick[3] * hash(k + 5)
	if abs(stare - self.stare) < 0.3 then
		stare = stare > 1.3 and stare - 0.55 or stare + 0.5
	end
	self.stare = stare
	self.nextMood = self.clock + self.moveLong + 0.35 + stare
end

local MIX: Shape = { 0, 0, 0, 0, 0, 0, 0, 0 }
local function mix(a: Shape, b: Shape, k: number): Shape
	for q = 1, 8 do
		MIX[q] = a[q] + (b[q] - a[q]) * k
	end
	return MIX
end

-- the strike: the head, and where it points, with the sickles round the told place
local function bite(b: any, e: number): Shape
	local far = clamp(b.far, CFG.Near, CFG.Far)
	local flat, down = 0.72, -0.69
	local settle = soft(0.05, 0.9, e) -- then he lies lower over what he holds
	return { (far - flat * CFG.Grip), 0, -down * CFG.Grip + 1 - 1.6 * settle, flat, 0, down + 0.2 * settle, 2.3, 1 }
end

-- the shape joint i wants now, in the frame of the hole, and how hard it pulls. The first number is in lengths here.
local function wish(self: any, i: number): (Shape, number, number)
	local t, u = self.clock, (i - 1) / (N - 1)
	local b = self.blow
	local aim = self.aim[i]
	if b and b.id == "sickles" then
		local e = t - b.at
		local cock = SHAPES.cock
		if e < -0.46 then -- the trunk bunches first, the head is drawn back last; then nothing moves
			local k = soft(-1.95 + 0.12 * (1 - u), -1.22 + 0.06 * (1 - u), e)
			mix(self.from[i], cock, k)
			for q = 1, 8 do
				aim[q] = MIX[q]
			end
			return aim, 6.5, 0.9
		end
		local k = clamp((e + 0.46 - 0.03 * u) / 0.34, 0, 1)
		k = k ^ 1.9 / (k ^ 1.9 + 0.8 * (1 - k) ^ 1.3)
		local hit = bite(b, e)
		for q = 1, 8 do
			local c = q == 1 and cock[1] * self.far or cock[q]
			aim[q] = c + (hit[q] - c) * k
		end
		aim[1] /= self.far
		return aim, 29 - 20 * soft(0.15, 0.7, e), 0.8
	end
	local k = soft(0, 1, (t - self.moveAt - CFG.Mind * u) / self.moveLong)
	mix(self.from[i], self.goal, k)
	for q = 1, 8 do
		aim[q] = MIX[q]
	end
	return aim, self.dead and 1.2 or 5.2 - 1.2 * u, 0.78
end

---------------------------------------------------------------------- one step

local function place(self: any, i: number): (V, number, number)
	local s, w, z = wish(self, i)
	local q = 1 - (i - 1) / (N - 1) -- 0 at the hole, 1 at the head
	local x, y, h, k0, k1 = s[1] * self.far, s[2], s[3] - CFG.Foot, s[7], s[8]
	local chord = sqrt(x * x + y * y + h * h)
	k0, k1 = k0 * chord, k1 * chord
	local m = sqrt(s[4] * s[4] + s[5] * s[5] + s[6] * s[6])
	local a, b = s[4] / m * k1, s[5] / m * k1
	local c = s[6] / m * k1
	local q2, q3 = q * q, q * q * q
	local h1, h2, h3 = q3 - 2 * q2 + q, 3 * q2 - 2 * q3, q3 - q2
	-- even when quite still the weight of him hangs and is caught again
	local live = (1 - self.still) * q
	local sway = (0.9 * wander(self.seed + 5, self.clock * 0.31 - 0.8 * (1 - q)) + 0.35 * sin(self.breath * 1.3 + 3 * q)) * live
	local nod = 0.8 * wander(self.seed + 9, self.clock * 0.27 - 0.8 * (1 - q)) * live
	local f, r = ahead(self.heading[i]), right(self.heading[i])
	local p = f * ((x * h2 + a * h3 + nod) * U) - r * ((y * h2 + b * h3 + sway) * U)
	-- up out of the water too fast: too high, and in an S that runs out of him
	local bend = self.over * (1 - self.still)
	p += r * (bend * 0.55 * sin(2 * pi * q) * U) - f * (bend * 0.3 * sin(2 * pi * q + 0.8) * q * U)
	return self.hole + p + UP * ((CFG.Foot + k0 * h1 + h * h2 + c * h3 + bend * q) * U), w, z
end

function Worm.reset(self: any)
	for i = 1, N do
		self.node[i], self.rate[i] = place(self, i), create(0, 0, 0)
	end
	self:measure()
end

function Worm.measure(self: any)
	local sum = 0
	for i = 1, N - 1 do
		sum += magnitude(self.node[i + 1] - self.node[i])
	end
	self.long = sum / U * 1.008
end

local function neck(self: any, h: number)
	local b = self.blow
	local to = self.look and self.look - self.hole or ahead(self.wantYaw) * 1000
	local far = magnitude(to) / U
	self.far += (clamp(far, 24, 46) - self.far) * min(1, h * 1.5)
	local want = far > 1 and math.atan2(-to.x, -to.z) or self.heading[1]
	local striking = b and b.id == "sickles"
	if striking then
		want = b.yaw
	elseif b and b.id == "feelers" and self.mode == "trap" then
		want = self.heading[1] -- his back stays to the hull
	end
	want = near(self.heading[1], want)
	if want - self.yaw > CFG.Twist then -- wound up: he unwinds the long way round
		want -= 2 * pi
	elseif want - self.yaw < -CFG.Twist then
		want += 2 * pi
	end
	local off = want - self.heading[1]
	local most = striking and 2.6 or CFG.Turn
	-- he doesn't follow a sound smoothly: he lets it move on, then turns to it at once
	if not striking and not self.turning and abs(off) > 0.16 then
		self.turning = true
	elseif abs(off) < 0.02 then
		self.turning = false
	end
	local rate = (striking or self.turning) and self.mode ~= "yank" and not self.dead and clamp(off * (striking and 7 or 3.2), -most, most) or 0
	self.turn += (rate - self.turn) * min(1, h * (striking and 14 or 5))
	self.heading[1] += self.turn * h
	for i = 2, N do
		self.heading[i] += clamp((self.heading[i - 1] - self.heading[i]) * min(1, h * 26), -4 * h, 4 * h)
	end
	for i = 1, N - 1 do
		local p, w, z = place(self, i)
		self.rate[i] += (w * w * (p - self.node[i]) - 2 * z * w * self.rate[i]) * h
		self.node[i] += self.rate[i] * h
	end
	self.node[N] = place(self, N)
	self:measure()
end

-- how he comes and goes: `slid` lengths of the line lie in front of his head
local function slide(self: any, h: number)
	local t, b = self.clock, self.blow
	local up = 0
	if self.mode == "trap" then
		self.slid += (self.long - (b and b.id == "feelers" and CFG.Under - 0.45 * soft(0.5, 1.1, t - b.at) * (1 + 0.35 * sin(7 * t)) or CFG.Wait) - self.slid) * min(1, h * (b and b.id == "feelers" and 1.9 or 2.6))
		local wait = b and b.at - 0.17 - self.since or self.wait
		if b and b.id == "feelers" then
			if t > b.at + CFG.Hold then
				self.blow, self.fromSlid = nil, self.slid
				begin(self, "yank")
			end
		elseif t - self.since > wait and (self.asked == "up" or b) then
			self.fromSlid, self.fast = self.slid, b ~= nil
			begin(self, "rise")
		elseif self.asked == "down" then
			self.fromSlid = self.slid
			begin(self, "yank")
		end
	elseif self.mode == "rise" then
		local u = clamp((t - self.since) / (self.fast and CFG.Rise.fast or CFG.Rise.slow), 0, 1)
		-- the ice gives all at once; the last lengths come slowly
		local k = 1 - (1 - u) ^ (self.fast and 2.6 or 2.1)
		k *= soft(0, self.fast and 0.16 or 0.3, u)
		self.slid = self.fromSlid * (1 - k)
		if self.out < 0.25 and k >= 0.25 then
			self.broke = t
		end
		self.out = k
		up = 1
		if u >= 1 then
			self.slid = 0
			if b and b.id == "breach" then
				self.blow = nil
			end
			begin(self, "stand")
			change(self, self.tired and "slump" or self.fast and "low" or "hook", self.fast and 1.1 or 1.9)
			self.nextMood = t + (self.fast and 3.2 or 3)
		end
	elseif self.mode == "stand" then
		self.slid = 0
		if b and b.id == "sickles" then
			if t > b.at + CFG.Hold then
				self.blow = nil
				change(self, "post", 0.9)
				begin(self, "yank")
			end
		elseif b or self.asked == "down" or magnitude(self.spot - self.hole) > 4 * U then
			change(self, "post", 0.9)
			begin(self, "yank")
		elseif self.tired then
			if self.name ~= "slump" then
				change(self, "slump", 2.4)
			end
		elseif t > self.nextMood then
			mood(self)
		end
		self.fromSlid = 0
	elseif self.mode == "yank" then
		local u = clamp((t - self.since) / CFG.Yank, 0, 1)
		self.slid = self.fromSlid + (self.long + CFG.Gone - self.fromSlid) * (u ^ 1.7 / (u ^ 1.7 + 0.75 * (1 - u) ^ 1.25))
		if u >= 1 then
			begin(self, "under")
		end
	elseif self.mode == "under" then
		if b then
			if t > b.at - (b.id == "feelers" and CFG.Hand.come or 1.35) then
				self.wait = 0
				arrive(self, b.id == "feelers" and b.place + ahead(b.yaw) * (CFG.Aside * U) or b.place, b.yaw)
			end
		elseif self.asked == "down" then
			begin(self, "hidden")
		elseif t - self.since > 0.6 and (magnitude(self.spot - self.hole) > 4 * U or t - self.since > 5) then
			self.wait, self.first = CFG.Trap.again, false
			arrive(self, self.spot, self.wantYaw)
		end
	end
	self.over, self.overRate = pull(self.over, self.overRate, self.mode == "rise" and self.out > 0.25 and self.out < 0.9 and (self.fast and 8 or 6.5) or 0, self.mode == "rise" and 5 or 3.4, 0.5, h, 0)
	local stands = self.mode == "stand"
	for i, a in ARCH do
		local to = stands and t - self.since > a[4] and 0.76 + 0.24 * wander(self.seed + 20 + i, t * 0.34) or 0
		self.arch[i], self.archRate[i] = pull(self.arch[i], self.archRate[i], to, stands and 1.3 or 5.2, 1, h, 0)
	end
	self.hurry = (self.hurry or 0) + ((self.mode == "yank" and -1 or up) - (self.hurry or 0)) * min(1, h * 6)
end

---------------------------------------------------------------------- the line, once a picture

local WAVE = 2 * pi / 15 -- a swelling of the rings every fifteen lengths; it runs from the water to the head
local LINE: { V }, SIDE: { V }, MILES: { number } = {}, {}, {}
local function lay(self: any)
	local n = 0
	local node, heading, hole = self.node, self.heading, self.hole
	local function add(p: V, side: V)
		n += 1
		MILES[n] = n > 1 and MILES[n - 1] + magnitude(p - LINE[n - 1]) or 0
		LINE[n], SIDE[n] = p, side
	end
	local below = hole + UP * ((CFG.Foot - 4) * U)
	for i = 1, N - 1 do
		local a, d = node[i - 1] or node[i] * 2 - node[i + 1], node[i + 2] or below
		for k = 0, 2 do
			add(catmull(a, node[i], node[i + 1], d, k / 3), right(heading[i] + (heading[i + 1] - heading[i]) * k / 3))
		end
	end
	local neck_ = n
	local twist = heading[N] - self.yaw
	local g = self.arch
	for _, q in self.path do
		add(hole + create(q[2], q[4] + q[6] * g[1] + q[7] * g[2] + q[8] * g[3], q[3]) * U, right(q[5]))
	end
	local P, R, Q, B = self.p, self.r, self.u, self.b
	local at = 1
	local amount = 0.55 * (1 - 0.85 * self.still) + 0.3 * abs(self.hurry or 0)
	for i = 1, self.joints do
		local s = (i - 1) * self.step_
		-- a squeeze runs through the rings: they bunch and spread, as a worm walks
		s += self.slid * U + amount * U * soft(0, 16, i) * sin(s / U * WAVE + self.squeeze)
		while at < n - 1 and MILES[at + 1] < s do
			at += 1
		end
		while at > 1 and MILES[at] > s do
			at -= 1
		end
		local f = (s - MILES[at]) / max(MILES[at + 1] - MILES[at], 1e-6)
		local a, d = LINE[max(at - 1, 1)], LINE[min(at + 2, n)]
		P[i] = f <= 1 and catmull(a, LINE[at], LINE[at + 1], d, f) or LINE[at] + (LINE[at + 1] - LINE[at]) * f
		R[i] = at == neck_ and SIDE[at] or SIDE[at] + (SIDE[at + 1] - SIDE[at]) * clamp(f, 0, 1)
		Q[i] = create(at > neck_ and soft(90, 0, (s - MILES[neck_ + 1]) / U) * twist or 0, 0, 0)
	end
	for i = 1, self.joints do
		local d = normalize(P[max(i - 1, 1)] - P[min(i + 1, self.joints)])
		local side = normalize(R[i] - d * dot(d, R[i]))
		local a = Q[i].x
		if a ~= 0 then -- what the neck is wound against the trunk runs out along it
			side = normalize(side * cos(a) + cross(d, side) * sin(a))
		end
		R[i], Q[i], B[i] = side, cross(side, d), -d
	end
end

---------------------------------------------------------------------- the trap and the feelers

local function face(self: any, h: number)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -99
	local striking = b ~= nil and b.id == "sickles"
	local i = clamp(self.slid / max(self.long, 1) * (N - 1) + 1, 1, N - 1.01)
	local c = math.floor(i)
	local tangent = normalize(self.node[c] - self.node[c + 1])
	if self.slid > self.long then
		tangent = normalize(tangent + UP)
	end
	-- little quick turns of the head while the body is still
	if t > self.nextTick then
		local k = self.seed + t
		self.nextTick = t + 0.25 + 1.9 * hash(k) ^ 2
		self.tickTo[1], self.tickTo[2] = 23 * (hash(k + 1) * 2 - 1), 15 * (hash(k + 2) * 2 - 1)
	end
	local free = (self.mode == "stand" and not striking and 1 or 0) * (1 - self.still) * (self.tired and 0.25 or 1)
	self.tick_[1], self.tick_[3] = pull(self.tick_[1], self.tick_[3], self.tickTo[1] * free, 21, 0.68, h, 0)
	self.tick_[2], self.tick_[4] = pull(self.tick_[2], self.tick_[4], self.tickTo[2] * free, 21, 0.68, h, 0)
	local want = tangent
	if striking and e > -0.3 then -- he shuts on the place itself
		local s, f, r_ = self.aim[1], ahead(self.heading[1]), right(self.heading[1])
		want = normalize(tangent + normalize(f * s[4] - r_ * s[5] + UP * s[6]) * (3 * soft(-0.3, -0.12, e)))
	end
	if self.mode == "stand" and not self.tired and not (striking and e > -0.3) then
		local to = (striking and b.place or self.look or self.hole + ahead(self.heading[1]) * 1000) - self.node[1]
		local q = striking and 0 or 0.5
		want = normalize(tangent * (1 - q) + to * (q / max(1, magnitude(to))))
		local angle = dot(want, tangent)
		if angle < 0.84 then
			want = normalize(want + tangent * (0.84 - angle) * 2)
		end
	end
	local side = right(self.heading[1])
	local lift = cross(side, want)
	want = normalize(want + side * (self.tick_[1] * pi / 180) + lift * (self.tick_[2] * pi / 180))
	local w = (e > -0.5 and striking) and 24 + 20 * soft(-0.3, -0.1, e) or self.slid > 1 and 16 or 8
	self.headRate += (w * w * (want - self.head) - 1.7 * w * self.headRate) * h
	self.head = normalize(self.head + self.headRate * h)

	-- dead still: the last two thirds of a second before a strike, and the moment before he breaks the ice
	local hold = striking and soft(-1.35, -1.15, e) * (1 - soft(-0.42, -0.36, e)) or b and b.id == "breach" and self.mode == "trap" and soft(-0.85, -0.7, e) or 0
	self.still += (max(hold, self.dead and 1 or 0) - self.still) * min(1, h * 16)
	local quiet = 1 - self.still
	self.breath += h * 0.8 * quiet
	self.curl += h * (1.1 + 0.7 * wander(self.seed + 2, t * 0.4)) * quiet
	self.squeeze += h * (1.5 * quiet + 9 * (self.hurry or 0))
	self.walk += h * ((1.7 + 1.2 * wander(self.seed + 3, t * 0.23)) * quiet + 13 * abs(self.hurry or 0))

	-- the sickles: folded back in the hole, open in the air, wide before the strike, shut on what they hold
	local to, pace, z = -3 + 2 * sin(self.breath * 1.4) + 2 * wander(self.seed + 4, t * 0.5), 6, 0.6 -- all but shut: open means a blow
	if self.mode == "trap" then
		to = b and b.id == "feelers" and 88 or 64
	elseif self.mode == "rise" then
		to, pace = -8 + 78 * soft(0.62, 1, self.slid / max(1, self.fromSlid)), 7
	elseif self.mode == "yank" then
		to, pace = self.gripped and -46 or -30, 12
	elseif self.tired then
		to, pace = self.dead and 24 or 10 + 9 * sin(self.breath * 0.9), 2
	elseif striking then
		if e < -0.10 then
			to, pace, z = 34 * soft(-1.95, -1.25, e), 9, 0.9
		else
			to, pace, z = -50 + (e > 0.5 and 7 * abs(sin(4.6 * e)) * exp(-0.5 * e) or 0), 30, 0.75
		end
		self.gripped = e > 0
	else
		self.gripped = false
	end
	self.sick, self.sickRate = pull(self.sick, self.sickRate, to, pace, z, h, 0)
	self.lips = 4 + 4 * sin(self.breath * 1.1) + max(self.sick, 0) * 0.3
end

local function feel(self: any, h: number)
	-- what the head does throws them about
	local at = self.slid < 1 and self.node[1] or self.hole + UP * ((self.long - self.slid + CFG.Foot) * U)
	local v = self.was and (at - self.was) / h or create(0, 0, 0)
	self.was = at
	local a = (v - self.wasRate) / h
	local m = magnitude(a)
	a = m > 2600 and a * (2600 / m) or a
	self.push += (a - self.push) * min(1, h * 12)
	self.wasRate += (v - self.wasRate) * min(1, h * 22)
	local d = self.head
	local side = normalize(right(self.heading[1]) - d * dot(d, right(self.heading[1])))
	local up = cross(side, d)
	local t, b = self.clock, self.blow
	local e = b and t - b.at or -99
	local bundle = self.mode == "trap" and 1 or 0
	local spring = self.mode == "rise" and soft(0.55, 0.7, self.out) * (1 - soft(0.93, 1, self.out)) or 0 -- free of the water they fly open to all sides
	local stream = clamp(dot(v, d) / (26 * U), -1, 1) -- they lie back when he shoots forward and trail after him when he goes
	local thrown, across = dot(self.push, up), dot(self.push, side)
	local cocked = b and b.id == "sickles" and soft(-1.9, -1.25, e) * (1 - soft(-0.4, -0.2, e)) or 0
	local aside = clamp(self.turn * 14, -9, 9) -- they point the way he is about to go
	local slot = math.floor(t / 1.7 + self.seed)
	local turn = 1 + math.floor(hash(slot * 1.9) * 5) -- whose turn it is to test the air
	local into = (t / 1.7 + self.seed) % 1
	local test = self.mode == "stand" and not b and soft(0, 0.25, into) * (1 - soft(0.7, 1, into)) or 0
	for _, l in self.limb do
		local i, j = l.i, l.j
		local quiet = self.mode == "stand" and (i == turn and 1 or 0.45) or 1
		local y = ({ 0, 0.55, -0.55, 0.95, -0.95 })[i]
		local root = j <= 2 and 1 or 0
		local q = self.curl
		-- every feeler searches by itself: long slow sweeps, and now and then a tap
		local own = wander(self.seed + 30 + i * 7, t * 0.55 - j * 0.12)
		local tap = max(0, wander(self.seed + 50 + i * 3, t * 0.9) - 0.55) * 2.2 * (self.still < 0.5 and 1 or 0)
		local hang = d.y < -0.3 and 1.6 * j * 0.3 or 0
		local ta = ((1.1 + 0.55 * j) * sin(1.05 * q - 0.42 * j + 1.7 * i) + 3.2 * own + (j > 5 and 7 * tap * sin(t * 13) or 0)) * quiet + hang
		local tb = ((1 + 0.5 * j) * sin(0.83 * q - 0.37 * j + 2.3 * i) + 2.8 * wander(self.seed + 70 + i * 5, t * 0.47 - j * 0.1)) * quiet + aside * (0.3 + 0.1 * j)
		-- folded together in the hole, standing up out of it; laid back for the strike; closing over a hull
		ta += bundle * (root * 13 - (j > 2 and 1.5 or 0)) - max(0, stream) * (root * 24 + 5) * (1 - spring) + max(0, -stream) * (root * 20 + 4) - cocked * (root * 15 + 2.5)
		tb += -bundle * y * root * 12 + y * cocked * root * 10 + max(0, stream) * y * 2 * root
		ta += spring * (y == 0 and root * 20 or root * 6 + 3)
		tb += spring * y * (root * 24 + 5)
		if i == turn then
			ta += test * (j <= 3 and 9 or -4 + 5 * sin(t * 9 - j))
		end
		local w, z = 8.4 - 0.55 * j + 3 * spring, 0.5
		if self.dead then
			ta, tb = 4, y * 2
		end
		l.a, l.av = pull(l.a, l.av, ta, w, z, h, clamp(thrown, -1500, 1500) * 0.05 * (0.3 + 0.08 * j))
		l.b, l.bv = pull(l.b, l.bv, tb, w, z, h, clamp(-across, -1500, 1500) * 0.05 * (0.3 + 0.08 * j))
		l.a, l.b = clamp(l.a, -34, 34), clamp(l.b, -30, 30)
	end
end

---------------------------------------------------------------------- the clock

local function tick(self: any, h: number)
	self.clock += h
	slide(self, h)
	if self.mode == "hidden" or self.mode == "under" then
		return
	end
	neck(self, h)
	face(self, h)
	if not self.bare and not self.calm then
		feel(self, h)
		grasp(self, h)
	end
end

function Worm.step(self: any, t: number, x: number, z: number, yaw: number, _speed: number?, look: V?): any
	self.spot, self.look = create(x, 0, z), look and create(look.x, 0, look.z) or nil
	local to = self.look and self.look - self.spot or create(0, 0, 0)
	self.wantYaw = magnitude(to) > 60 and math.atan2(-to.x, -to.z) or yaw
	if self.mode == "hidden" then
		self.clock = t
		if self.asked ~= "up" then
			return { x = x, z = z, yaw = 0, lower = 0, hidden = true }
		end
		self.far = clamp(magnitude(to) / U, 24, 46)
		self.wait = self.first and CFG.Trap.first or CFG.Trap.again
		arrive(self, self.spot, self.wantYaw)
	end
	local ago = clamp(t - self.clock, 0, 0.25)
	if t - self.clock > 0.25 then
		self.clock = t - 0.25
	end
	local n = math.ceil(ago / CFG.Step - 1e-6)
	for _ = 1, n do
		tick(self, ago / n)
	end
	local away = self.mode == "hidden" or self.mode == "under"
	if not away then
		lay(self)
	end
	return { x = self.hole.x, z = self.hole.z, yaw = 0, lower = 0, hidden = away }
end

-- is anything of this piece near enough to the surface to be seen?
function Worm.shown(self: any, track: number): boolean
	local from = track == 1 and 1 or self.rig.front + (track - 2) * self.rig.middle + 1
	for i = from, min(self.joints, from + (track == 1 and self.rig.front or self.rig.middle)) do
		if self.p[i] and self.p[i].y > CFG.Show * U then
			return true
		end
	end
	return track == 1
end

-- the sea he brings up with him: where he breaks it and how hard, and the middle of the neck it runs off and how much (0 to 1)
function Worm.water(self: any): (V, number, V, number)
	local u = (self.mode == "rise" or self.mode == "stand") and self.clock - (self.broke or -100) or 100
	local near_ = self.p[5] or self.hole
	return self.hole, u < 100 and 1 - soft(0.5, 1.5, u) or 0, (near_ + self.hole) * 0.5, u < 100 and 1 - soft(1.2, 4.5, u) or 0
end

function Worm.pose(self: any, out: { number }, track: number?)
	local k = track or 1
	local rig = self.rig.tracks[k]
	local rest, P, R, Q, B = rig.rest, self.p, self.r, self.u, self.b
	local base = k == 1 and 0 or self.rig.front - 1 + (k - 2) * self.rig.middle -- this chain's first joint is body joint base + 1
	local many = k == 1 and self.rig.front + 2 or self.rig.middle + 3
	local still = self.still
	for n = many + 1, #rig.names do
		put(out, n, 0, 0, 0, 1, 0, 0, 0)
	end
	for n = 1, many do
		local i = min(base + n, self.joints)
		local h = rest[n]
		local r, u, b = R[i], Q[i], B[i]
		if n == 1 then
			local x, y, z, w = quaternion(r, u, b)
			local o = P[i] - self.hole
			put(out, 1, x, y, z, w, o.x - h[1], o.y - h[2], o.z - h[3])
		else
			local l, g = max(i - 1, 1), rest[n - 1]
			local pr, pu, pb = R[l], Q[l], B[l]
			local x, y, z, w = quaternion(create(dot(pr, r), dot(pu, r), dot(pb, r)), create(dot(pr, u), dot(pu, u), dot(pb, u)), create(dot(pr, b), dot(pu, b), dot(pb, b)))
			local o = P[i] - P[l]
			put(out, n, x, y, z, w, dot(pr, o) - h[1] + g[1], dot(pu, o) - h[2] + g[2], dot(pb, o) - h[3] + g[3])
		end
	end
	-- the feet: a stride that runs along him from ring to ring, quick when he hauls himself, spread and still before a blow
	if not self.calm then
		for n = many + 1, #rig.names do
			local parent = rig.parent[n]
			if parent <= many and parent > 1 then
				local s = rest[n][1] < 0 and 1 or -1
				local at = (base + parent) * 0.36
				local a = (7 + 15 * abs(self.hurry or 0)) * (1 - still) * sin(self.walk - at + (s > 0 and 0 or 2.6)) * (0.55 + 0.45 * wander(self.seed + 90 + s, at * 0.4 - self.walk * 0.12)) + 16 * still
				turns(out, n, UP, s * a, AHEAD, s * 5 * (1 - still) * sin(self.walk - at + 1) + s * 13 * (1 - still) * cos(((base + parent - 1) * self.step_ / U + self.slid) * WAVE + self.squeeze)) -- the bristles open where the rings swell
			end
		end
	end
	if k ~= 1 then
		return
	end
	local index = self.index
	local d = self.head
	local side = normalize(R[1] - d * dot(d, R[1]))
	local hu, hb = cross(side, d), -d
	local r, u, b = R[1], Q[1], B[1]
	local x, y, z, w = quaternion(create(dot(r, side), dot(u, side), dot(b, side)), create(dot(r, hu), dot(u, hu), dot(b, hu)), create(dot(r, hb), dot(u, hb), dot(b, hb)))
	put(out, index.Head, x, y, z, w, 0, 0, 0)
	local live = 1 - still
	for _, s in { 1, -1 } do
		local c = s > 0 and "L" or "R"
		local big, small = self.sick + 1.5 * live * sin(0.9 * self.clock + 2 * s), self.sick * 0.8 + 5 * live * sin(2.1 * self.clock + s)
		turns(out, index["SickleBig" .. c], UP, s * big * 0.8)
		turns(out, index["SickleBig" .. c .. "Tip"], UP, s * big * 0.35)
		turns(out, index["SickleSmall" .. c], UP, s * small * 0.8)
		turns(out, index["SickleSmall" .. c .. "Tip"], UP, s * small * 0.35)
	end
	turns(out, index.LipU, LEFT, -self.lips)
	turns(out, index.LipD, LEFT, self.lips)
	for _, l in self.limb do
		turns(out, l.n, LEFT, l.a, UP, l.b)
	end
	local b_ = self.blow
	for i, f in self.hand do
		if f.w > 0.01 and (b_ and b_.id == "feelers" or f.w < 0.99) then
			self:hold(out, i, f, side, hu, hb)
		end
	end
end

-- lays a feeler along its way round the hull, over whatever its springs want
function Worm.hold(self: any, out: { number }, i: number, f: any, r: V, u: V, b: V)
	local rest = self.rig.tracks[1].rest
	local o = rest[self.index[`Feel{i}_1`]]
	local root = self.p[1] + r * o[1] + u * o[2] + b * o[3]
	if self.blow and self.blow.id == "feelers" then
		local a = self.blow.yaw
		f.at, f.dir = self.blow.place, normalize(right(a) * f.round.x - ahead(a) * f.round.z)
	end
	if not f.at then
		return
	end
	local to = f.at + f.dir * CFG.Hand.ring - root
	local near_, s = magnitude(to), 0
	to /= max(near_, 1)
	for j = 1, 9 do
		local n = self.index[`Feel{i}_{j}`]
		local v = f.v[min(j, 8)]
		local d = way(f, to, -f.dir, near_, s + (f.seg[j] or 0) * 0.5, f.c, f.give)
		s += f.seg[j] or 0
		-- the shortest turn from how this piece lies at rest to where it must point, seen from the joint before
		local w = create(dot(r, d), dot(u, d), dot(b, d))
		local c = cross(v, w)
		local q = { c.x, c.y, c.z, 1 + dot(v, w) }
		local k = (n - 1) * 7
		local sign = out[k + 1] * q[1] + out[k + 2] * q[2] + out[k + 3] * q[3] + out[k + 4] * q[4] < 0 and -1 or 1
		local m = 1 / max(1e-6, sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2 + q[4] ^ 2))
		for g = 1, 4 do
			q[g] = out[k + g] * (1 - f.w) + q[g] * m * sign * f.w
		end
		m = 1 / sqrt(q[1] ^ 2 + q[2] ^ 2 + q[3] ^ 2 + q[4] ^ 2)
		local x, y, z, e = q[1] * m, q[2] * m, q[3] * m, q[4] * m
		put(out, n, x, y, z, e, 0, 0, 0)
		r, u, b = r * (1 - 2 * (y * y + z * z)) + u * (2 * (x * y + z * e)) + b * (2 * (x * z - y * e)),
			r * (2 * (x * y - z * e)) + u * (1 - 2 * (x * x + z * z)) + b * (2 * (y * z + x * e)),
			r * (2 * (x * z + y * e)) + u * (2 * (y * z - x * e)) + b * (1 - 2 * (x * x + y * y))
	end
end

return Worm
