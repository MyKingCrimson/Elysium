--!strict
--!native
--!optimize 2
-- Purpose: how a four-legged animal to hunt moves: steps that hold the ground, grazing, the head that shoots up, flight, a blow, its fall. Maths only.
-- Dependencies: BoneRig, MotionMath (the creature base). One table of numbers per animal (Kinds).
-- Public: new(parts, kind, seed) -> state; update(state, dt, input) -> pose, lift (CFrame of the body's origin). input = { at: CFrame of the spot on the ground under it,
--         speed, mood: "feed" | "rise" | "listen" | nil, since (seconds in that mood), look: Vector3? (from it, in its own axes), ground: ((Vector3) -> number)?, hurt, dead (seconds),
--         angry: boolean (it fights), blow (seconds since its blow began), hit, over (when that blow lands and ends, seconds), fall (1 or -1: to which side it goes down) }.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RIG = require(ReplicatedStorage:WaitForChild("BoneRig")) :: any
local MM = require(ReplicatedStorage:WaitForChild("MotionMath")) :: any
local V3, CF, ANG, rad, sin, cos, pi = Vector3.new, CFrame.new, CFrame.Angles, math.rad, math.sin, math.cos, math.pi

local M = {}
-- gaits: at = studs a second at which it takes this stride, from = the speed at which it goes over into it, vault = how far hips and shoulders rise (walk) or sink (trot) over a leg that stands, stride, duty = share of a stride a hoof stands, when each hoof lands (share of a stride), lift, bounce, pitch in degrees, bend of the back
M.Kinds = {
	-- length: studs from hips to shoulders; swing: degrees hips turn with a step; nod; crouch before it sets off; muzzle: from the joint of the head; bite: studs over the ground
	Deer = {
		flank = { 40, 29, 14 }, -- the neck when it reaches round to its own side
		gaits = {
			{ at = 4, from = 0, vault = 0.05, stride = 3.4, duty = 0.66, off = { HL = 0, FL = 0.24, HR = 0.5, FR = 0.74 }, lift = 0.42, bounce = 0.05, pitch = 0.8, back = 1 },
			{ at = 10, from = 6.5, vault = -0.15, stride = 6, duty = 0.38, off = { HL = 0, FL = 0.5, HR = 0.5, FR = 0 }, lift = 0.7, bounce = 0.16, pitch = 1, back = 1 },
			{ at = 23, from = 14, vault = 0, stride = 11.6, duty = 0.14, off = { HL = 0, HR = 0.07, FL = 0.49, FR = 0.57 }, lift = 1.15, bounce = 0.62, pitch = 9, back = 13 },
		},
		-- degrees from rest: Neck, Neck2, Head (minus = down)
		length = 2.4, swing = 6.5, nod = 3.4, crouch = 0.9, muzzle = V3(0, -0.33, -0.92), bite = 0.14, stamps = true,
		graze = { -87, -9, 117 }, bow = 30, reach = 0.46, sink = 0.68, apart = 0.42, -- reach: how much longer the neck stretches; apart: studs between the front hooves, one before the other
		 high = { 17, 10, -23 }, walk = { -8, -4, 6 }, run = { -14, -2, 13 },
		runs = { 11, 6 }, eye = 5.2, flat = 0.62, drop = 0.9, fold = 0.32, lies = 0, long = 1, flag = -74, -- from what speed it bounds and over how much; how high it looks from; how high it lies on its side; how far its knees let it down; its tail in flight
	},
	-- drawn far larger than it lives, so these speeds are larger too. hop: from what speed both hind feet push together
	Hare = {
		gaits = {
			{ at = 5, from = 0, vault = 0, stride = 4, duty = 0.5, off = { HL = 0, HR = 0.03, FL = 0.42, FR = 0.52 }, lift = 0.5, bounce = 0.3, pitch = 6, back = 9 },
			{ at = 22, from = 12, vault = 0, stride = 9, duty = 0.3, off = { HL = 0, HR = 0.03, FL = 0.44, FR = 0.54 }, lift = 0.7, bounce = 0.5, pitch = 9, back = 15 },
			{ at = 58, from = 38, vault = 0, stride = 20, duty = 0.15, off = { HL = 0, HR = 0.05, FL = 0.48, FR = 0.6 }, lift = 1, bounce = 0.5, pitch = 9, back = 20 },
		},
		length = 2, swing = 4, nod = 1.5, crouch = 0.6, muzzle = V3(0, -0.28, -0.64), bite = 0.12,
		graze = { -52, -22, 44 }, bow = 12, reach = 0.1, sink = 0.2, apart = 0.25,
		high = { 16, 12, -12 }, walk = { -6, -4, 6 }, run = { -26, -14, 26 },
		runs = { 24, 16 }, hop = { 0.3, 2 }, eye = 3.2, flat = 0.78, rests = -0.1, knee = 0.75, drop = 0.5, float = 0.85, fold = 0.2, lies = -20, long = 0.8, flag = -30,
		ears = { 30, 44, 0.35 }, -- laid back at ease, further in flight, how far they turn
	},
	Boar = {
		gaits = {
			{ at = 2.8, from = 0, vault = 0.035, stride = 2.1, duty = 0.64, off = { HL = 0, FL = 0.24, HR = 0.5, FR = 0.74 }, lift = 0.24, bounce = 0.04, pitch = 0.8, back = 1 },
			{ at = 6.5, from = 4.5, vault = -0.09, stride = 3.5, duty = 0.38, off = { HL = 0, FL = 0.5, HR = 0.5, FR = 0 }, lift = 0.34, bounce = 0.09, pitch = 1.2, back = 1 },
			{ at = 15, from = 9.5, vault = 0, stride = 6.7, duty = 0.18, off = { HL = 0, HR = 0.1, FL = 0.46, FR = 0.57 }, lift = 0.55, bounce = 0.3, pitch = 8, back = 11 },
		},
		length = 2.2, swing = 5, nod = 2, crouch = 0.35, muzzle = V3(0, -0.72, -1.5), bite = 0.02,
		graze = { -20, -8, 12 }, bow = 10, reach = 0.14, sink = 0.22, apart = 0.3, root = 1, -- root: it shoves the earth up with its snout
		high = { 12, 9, 2 }, walk = { -6, -4, 4 }, run = { -12, -6, 6 },
		runs = { 8, 5 }, eye = 2.5, flat = 0.72, drop = 0.45, fold = 0.34, lies = -45, long = 0.65, flag = -95,
		-- angry: how it stands. warn: head low but facing you, weight rocking back, a hoof that scrapes. blow: see `blow` in update; rear and land in degrees, ahead and rise in studs
		angry = { neck = { -12, -7, 17 }, sink = 0.08, ears = 24, jaw = 4 }, bristle = { 0.2, 0.17 },
		blow = { back = 0.55, sink = 0.14, pitch = -4, neck = { -18, -12, 12 }, ahead = 1.6, rise = 0.06, rear = -5, land = 5, strike = { 10, 14, 26 }, twist = 20, roll = 22, jaw = { 6, 10 }, pull = { 0, 0, 0 }, reach = 0.5, step = 0.35, dig = 1 },
	},
	Wolf = {
		flank = { 36, -55, -16 },
		gaits = {
			{ at = 3.5, from = 0, vault = 0.035, stride = 3.2, duty = 0.64, off = { HL = 0, FL = 0.24, HR = 0.5, FR = 0.74 }, lift = 0.3, bounce = 0.04, pitch = 0.6, back = 1 },
			{ at = 8.5, from = 5.5, vault = -0.1, stride = 5.2, duty = 0.42, off = { HL = 0, FL = 0.5, HR = 0.5, FR = 0 }, lift = 0.42, bounce = 0.1, pitch = 0.8, back = 1 },
			{ at = 20, from = 12.5, vault = 0, stride = 10.8, duty = 0.17, off = { HL = 0, HR = 0.09, FL = 0.5, FR = 0.6 }, lift = 0.7, bounce = 0.34, pitch = 7, back = 20 },
		},
		length = 2.2, swing = 6.5, nod = 2.2, crouch = 0.6, muzzle = V3(0, -0.27, -1.12), bite = 0.2, meat = true,
		graze = { -62, -24, 46 }, bow = 14, reach = 0.14, sink = 0.35, apart = 0.3,
		high = { 22, 14, -26 }, walk = { -16, -8, 20 }, run = { -24, -10, 30 },
		runs = { 11, 6 }, eye = 3.4, flat = 0.58, drop = 0.6, fold = 0.34, lies = -62, long = 0.75, flag = -36,
		angry = { neck = { -30, -12, 36 }, sink = 0.26, ears = 58, jaw = 7 }, bristle = { 0.11, 0.09 },
		blow = { back = 0.5, sink = 0.24, pitch = -4, neck = { -14, 26, -10 }, ahead = 2.1, rise = 0.95, rear = 15, land = -11, strike = { -22, -8, 20 }, twist = 0, roll = 14, jaw = { 32, 5 }, pull = { 22, 20, -30 }, reach = 1, step = 0.6 },
	},
}
local LEGS = {
	FL = { "ArmL", "ForeL", "CannonL", "HoofL" }, FR = { "ArmR", "ForeR", "CannonR", "HoofR" },
	HL = { "ThighL", "ShinL", "HockL", "FootL" }, HR = { "ThighR", "ShinR", "HockR", "FootR" },
}
local ORDER = { "HL", "HR", "FL", "FR" }

export type State = any
type Out = { [string]: any }
function M.new(parts: any, kind: string, seed: number): State
	local st: any = { rig = RIG.new(parts), kind = M.Kinds[kind], who = kind, seed = seed, throws = 0, t = seed * 7.3 % 20, phase = seed * 0.37 % 1, feet = {}, off = {}, beat = 0, hand = 1, gait = 1,
		pace = 0.9 + 0.2 * MM.chance(seed * 1.9), breath = MM.chance(seed), deep = 1, effort = 0, blinkAt = 1, blinked = -9, swayAt = 0, sway = 0, lazy = 0, glanceAt = 0, glance = 0, glanceUp = 0, actAt = 2 + 4 * MM.chance(seed * 3.1),
		ears = { L = { at = 0, to = 0 }, R = { at = 0.4, to = 0 } }, wagAt = 1, wag = 0, give = MM.chance(seed * 5.3) }
	for name, chain in LEGS do
		local foot, hock = parts[chain[4]].pivot, parts[chain[3]].pivot
		st.feet[name] = { chain = chain, home = V3(foot.X, 0, foot.Z), up = foot.Y, shank = hock - foot, air = false, front = name:sub(1, 1) == "F",
			spread = if name == "FL" then V3(-0.1, 0, -1) elseif name == "FR" then V3(0.1, 0, 0.6) elseif name == "HL" then V3(-0.06, 0, 0.55) else V3(0.06, 0, -0.45) }
	end
	for i, n in { "Neck2", "Head" } do st["along" .. i] = parts[n].pivot - parts[parts[n].parent].pivot end
	return st
end

local function mix(a: number, b: number, u: number): number return a + (b - a) * u end
-- a new number, 0 to 1, each time it is asked: no two animals alike, nothing twice in the same beat
local function dice(st: any): number
	st.throws += 1
	return MM.chance(st.seed * 0.731 + st.throws * 1.618)
end
local function between(st: any, a: number, b: number): number return a + (b - a) * dice(st) end

-- its gait: it goes over into the next one at a certain speed and keeps it until it is well below, so it never wavers between two
local function gaitOf(st: any, K: any, v: number, dt: number): (any, any, number)
	local g = K.gaits
	local to = st.gaitTo or 1
	while to < #g and v > g[to + 1].from do to += 1 end
	while to > 1 and v < g[to].from * 0.78 do to -= 1 end
	st.gaitTo = to
	st.gait = RIG.soft(st.rig, "gait", to, 7, dt)
	local i = math.clamp(math.floor(st.gait), 1, #g - 1)
	return g[i], g[i + 1], math.clamp(st.gait - i, 0, 1)
end

-- where each hoof is, in the world: it stays where it stands until it is lifted
local function steps(st: any, dt: number, input: any, at: CFrame, g1: any, g2: any, u: number, v: number)
	local duty, stride = mix(g1.duty, g2.duty, u), mix(g1.stride * (v / g1.at) ^ 0.45, g2.stride * (v / g2.at) ^ 0.45, u)
	stride = math.max(stride, 0.6 * g1.stride)
	local worst = 0
	local function home(f: any): Vector3 return if st.wide then f.home + f.spread * st.kind.apart else f.home end
	for _, name in ORDER do
		local f = st.feet[name]
		if f.stand and not f.air then worst = math.max(worst, ((at:PointToObjectSpace(f.stand) - home(f)) * V3(1, 0, 1)).Magnitude) end
	end
	local moving = v > 0.6
	local beat = if moving then v / stride elseif worst > 0.3 then 1.15 + worst elseif st.beat > 0 and worst > 0.16 then 0.9 else 0
	st.beat = if beat > 0 and st.beat > 0 then st.beat + (beat - st.beat) * (1 - math.exp(-14 * dt)) else beat
	if beat == 0 then for _, f in st.feet do if f.air then st.beat = 1.5 end end end -- a hoof in the air comes down first
	st.phase = (st.phase + st.beat * dt) % 1
	st.duty = duty
	for _, name in ORDER do
		local f = st.feet[name]
		local a, b = g1.off[name], g2.off[name]
		local want = a + (((b - a) + 0.5) % 1 - 0.5) * u
		st.off[name] = st.off[name] or want
		st.off[name] += (((want - st.off[name]) + 0.5) % 1 - 0.5) * (1 - math.exp(-7 * dt))
		local p = (st.phase - st.off[name]) % 1
		-- where it would land: ahead of its place by half of what the body travels while it stands
		local lead = if moving then duty * stride / 2 else 0
		local way = st.way or V3(0, 0, -1)
		local land = at:PointToWorldSpace(home(f) + way * lead)
		local function grounded(w: Vector3): Vector3 return V3(w.X, if input.ground then input.ground(w) else at.Y, w.Z) end
		if not f.stand then f.stand = grounded(at:PointToWorldSpace(home(f))) f.pos = f.stand end
		-- left too far behind (it has just set off): this hoof comes up before its turn
		if moving and f.stand and not f.air and p < duty and (at:PointToObjectSpace(f.stand) - home(f)):Dot(way) < -duty * stride * 0.56 then f.p0 = p end
		if f.p0 and f.p and p < f.p - 0.5 then f.p0 = nil end -- a new round
		f.p = p
		if p >= duty and not f.air and not f.p0 then -- up now; if its time in the air is nearly over it waits for the next step
			if p > 0.8 then f.waits = true elseif not f.waits then f.p0 = p end
		elseif p < duty then f.waits = false end
		if (p < duty and not f.p0) or f.waits or st.beat == 0 then
			if f.air then f.stand, f.air = grounded(f.aim or land), false end
			f.pos, f.fold, f.early = f.stand, 0, 0
		else
			local p0 = f.p0 or duty
			local s = math.clamp((p - p0) / (1 - p0), 0, 1)
			if not f.air then f.air, f.from, f.aim = true, f.stand, nil end
			-- the landing place is guessed anew until just before it comes down, then it holds
			if s < 0.8 or not f.aim then
				local aim = grounded(land + at:VectorToWorldSpace(way) * (if moving then (1 - s) * (1 - p0) * stride else 0))
				f.aim = if f.aim and s > 0.05 then f.aim:Lerp(aim, 1 - math.exp(-22 * dt)) else aim
			end
			local rise = s * s * (1 - s) ^ 1.5 * 5.38 -- it leaves and meets the ground without a knock; 1 at its highest, a little past the middle
			f.pos = f.from:Lerp(f.aim, MM.smooth(s)) + V3(0, mix(g1.lift, g2.lift, u) * (if moving then 1 else 0.6) * rise, 0)
			f.fold, f.early = sin(pi * s) ^ 2, sin(pi * s ^ 0.8) ^ 2
		end
		-- how far ahead it is (1 ahead, -1 behind), and how much it carries: what hips and shoulders go by
		local q = if p < duty then p / duty * 0.5 else 0.5 + (p - duty) / (1 - duty) * 0.5
		f.ahead, f.load, f.twice = cos(2 * pi * q), cos(2 * pi * (p - duty / 2)), cos(4 * pi * (p - duty / 2))
	end
end

---------------------------------------------------------------------------
-- Small things it does when nothing is wrong. u runs 0 to 1; each starts and ends in the pose it stands in.
-- n1, n2, n3: neck, upper neck and head up or down; yaw, roll: of the head; low, pitch, turn: the body; wave: how hard it shakes itself; jaw, tail, ears; feet by name.
---------------------------------------------------------------------------
local function bell(u: number, a: number, b: number): number return MM.smooth(u / a) * (1 - MM.smooth((u - b) / (1 - b))) end
local ACTS: { [string]: { long: { number }, run: (Out, number, any) -> () } } = {
	shake = { long = { 1, 1.4 }, run = function(o, u) o.wave += bell(u, 0.25, 0.55) end }, -- from the head to the tail, and it dies away
	flank = { long = { 2.8, 4 }, run = function(o, u, st) -- it turns round and nibbles at its own side
		local w = bell(u, 0.28, 0.72)
		local q = st.kind.flank
		o.n1 += q[1] * w o.n2 += q[2] * w o.n3 += q[3] * w o.yaw += st.hand * 172 * w o.bend += st.hand * 15 * w
		local nib = w * w * math.max(0, sin(st.t * 21 * st.pace))
		o.n3 += 4 * nib o.jaw += 8 * nib
	end },
	stamp = { long = { 0.95, 1.2 }, run = function(o, u) -- a forefoot up, held, and down hard
		local lift = MM.smooth(u / 0.3) * (1 - MM.smooth((u - 0.62) / 0.13))
		o.FR += V3(0, 0.75 * lift, 0.12 * lift) o.low -= 0.05 * MM.swell(u, 0.7, 0.78, 0.8, 1) o.n1 += 3 * lift - 4 * MM.swell(u, 0.7, 0.78, 0.8, 1)
	end },
	scent = { long = { 2.2, 3.4 }, run = function(o, u, st) -- the nose up into the wind, in small draughts
		local w = bell(u, 0.25, 0.7)
		o.n1 += 13 * w o.n2 += 8 * w o.n3 += (10 + 3.5 * sin(st.t * 13)) * w o.yaw += 26 * sin(u * 5 + st.seed) * w
	end },
	stretch = { long = { 2.6, 3.4 }, run = function(o, u) -- chest down between long forelegs, rump high, and a yawn
		local w = bell(u, 0.34, 0.62)
		o.pitch -= 17 * w o.low -= 0.2 * w o.back += 0.42 * w o.FL += V3(0, 0, -0.62 * w) o.FR += V3(0, 0, -0.42 * w) o.n1 += 22 * w o.n3 += 8 * w o.jaw += 26 * MM.swell(u, 0.3, 0.48, 0.55, 0.75) o.tail += 34 * w o.ears += 40 * w
	end },
	rub = { long = { 1.6, 2.2 }, run = function(o, u, st) -- a hind hoof comes up and it shifts
		local w = bell(u, 0.3, 0.6)
		o[if st.hand > 0 then "HL" else "HR"] += V3(0, (0.34 + 0.06 * sin(st.t * 24)) * w, -0.5 * w) o.low -= 0.04 * w
	end },
	shove = { long = { 1.5, 2.3 }, run = function(o, u, st) -- it drives its snout through the earth with all its weight, and throws it up
		local w, toss = MM.smooth(u / 0.25) * (1 - MM.smooth((u - 0.62) / 0.3)), MM.swell(u, 0.5, 0.66, 0.68, 0.95)
		o.back -= 0.5 * w - 0.2 * toss o.pitch -= 4 * w o.low -= 0.07 * w o.n1 -= 4 * w o.n3 += 34 * toss o.n2 += 13 * toss o.yaw += st.hand * (13 * toss - 6 * w) o.roll += st.hand * 9 * toss
		o.n3 += 3 * w * sin(st.t * 17)
	end },
}
local HABITS: { [string]: { free: { string }, feed: { string }?, every: { number } } } = {
	Deer = { free = { "flank", "shake", "scent", "rub", "flank" }, every = { 5, 13 } },
	Hare = { free = { "shake", "scent" }, every = { 4, 10 } },
	Boar = { free = { "shake", "scent", "rub" }, feed = { "shove", "shove", "shove", "shake" }, every = { 2.2, 7 } },
	Wolf = { free = { "shake", "scent", "stretch", "flank", "scent" }, every = { 5, 12 } },
}
local function acts(st: any, dt: number, mood: string?, free: boolean, o: Out)
	local habit = HABITS[st.who]
	if st.act then
		local act = ACTS[st.act]
		-- something is wrong: whatever it was doing ends, quickly but not at once
		st.acted += dt * (if free or st.act == "stamp" then 1 else 3.5)
		local u = st.acted / st.actLong
		if u >= 1 then st.act, st.actAt = nil, st.t + between(st, habit.every[1], habit.every[2]) else act.run(o, u, st) end
	elseif free and st.t > st.actAt then
		local list = if mood == "feed" or mood == nil and st.grazes then habit.feed else habit.free
		if list then
			st.act, st.acted, st.hand = list[1 + math.floor(dice(st) * #list) % #list], 0, if dice(st) > 0.5 then 1 else -1
			st.actLong = between(st, ACTS[st.act].long[1], ACTS[st.act].long[2])
		else st.actAt = st.t + 2 end
	end
end

-- breath, lids, ears, weight: each in its own time
local function small(st: any, dt: number, K: any, run: number, still: number, calm: number)
	local goal = run
	st.effort += (goal - st.effort) * (1 - math.exp(-dt / (if goal > st.effort then 1.5 else 7))) -- out of breath, and long after
	st.breath += dt * (1 - 0.85 * still) * mix(0.34, 2.1, st.effort) * st.pace / st.deep
	if st.breath >= 1 then st.breath, st.deep = st.breath % 1, between(st, 0.8, 1.25) end
	local b = st.breath
	local full = if b < 0.38 then MM.smooth(b / 0.38) else 1 - MM.smooth((b - 0.38) / 0.5)
	if st.t > st.blinkAt then st.blinked, st.blinkAt = st.t, st.t + (if dice(st) < 0.2 then 0.32 else between(st, 1.2, 6)) end
	for _, n in { "L", "R" } do
		local e = st.ears[n]
		if st.t > e.at then e.at, e.to = st.t + between(st, 0.5, 3.2), (dice(st) - 0.45) * 66 end
		if calm > 0.5 and not e.flick and dice(st) < dt * 0.3 then e.flick = st.t end
		if e.flick and st.t > e.flick + 0.3 then e.flick = nil end
	end
	if st.t > st.swayAt then -- its weight goes over to the other side, and a hind leg rests
		st.swayAt = st.t + between(st, 2.5, 8)
		st.sway = (if st.sway > 0 then -1 else 1) * between(st, 0.45, 1)
		st.lazy = if dice(st) < 0.6 then 1 else 0
	end
	return (full - 0.35) * st.deep * (1 + 0.6 * st.effort)
end

function M.update(st: State, dt: number, input: any): ({ [string]: CFrame }, CFrame)
	local rig, K = st.rig, st.kind
	local S = RIG.soft
	st.t += dt
	local dead = input.dead or 0
	if dead > 0 and not st.died then -- how it falls: to which side, what gives first, and how fast it was going
		st.died = { v = st.v or 0, side = input.fall or (if st.give > 0.5 then 1 else -1), front = math.clamp((st.v or 0) / K.runs[1], 0, 1) > 0.5 or st.give * 7 % 1 > 0.5 }
	end
	local v = S(rig, "v", if dead > 0 then 0 else input.speed, if input.speed > 1 then 9 else 7, dt)
	if v < 0.05 then v = 0 end
	local push = math.clamp((v - (st.v or v)) / math.max(dt, 1e-3), -70, 70)
	local pull = S(rig, "pull", push, 12, dt) -- how hard it speeds up or brakes
	local heave = RIG.swung(rig, "heave", push, 9.5, 0.36, dt) -- the same in the trunk: it rocks past, and back, before it stands
	st.v = v
	local g1, g2, u = gaitOf(st, K, v, dt)
	-- it comes round with weight: the body follows the way the game turned it, the feet follow the body
	local yaw = math.atan2(-input.at.LookVector.X, -input.at.LookVector.Z)
	st.round = (st.round or yaw) + ((yaw - (st.yaw or yaw) + pi) % (2 * pi) - pi)
	st.yaw = yaw
	local facing = if dead > 0 and st.faced then st.faced else S(rig, "round", st.round, if v > 2 then 11 else 7, dt)
	local spun = if st.faced then (facing - st.faced) / math.max(dt, 1e-3) else 0
	st.faced = facing
	local home = CF(input.at.Position) * ANG(0, yaw, 0)
	local at: CFrame = CF(input.at.Position) * ANG(0, facing, 0)
	local turn = S(rig, "turn", math.clamp(spun, -4, 4), 8, dt)
	if input.way then st.way = at:VectorToObjectSpace(input.at:VectorToWorldSpace(input.way)) end
	local ahead = math.clamp(st.round - facing, -1, 1) -- where it is turning to: the head is there first
	-- to feed it sets one front hoof before the other; whatever it hears, it stays standing so
	local mood, since = input.mood, input.since or 0
	if st.t > (st.grazeAt or 0) then -- alone it eats, looks up with its mouth full, and eats on
		st.grazes = not st.grazes
		st.grazeAt = st.t + (if st.grazes then between(st, 4, 9) else between(st, 2.6, 6))
		if not st.grazes then st.chews = st.t + between(st, 1.8, 4) end
	end
	if v > 0.6 then st.wide = false elseif mood == "feed" then st.wide = true elseif mood == nil and dead == 0 then st.wide = st.grazes end
	if input.blow and input.blow < (st.blew or 0) or input.blow and not st.blew then st.hand = if MM.chance(math.floor(st.t * 3) + st.seed) > 0.5 then 1 else -1 end -- to which side it strikes
	st.blew = input.blow
	if dead == 0 then st.struck = input.blow end
	local struck = if dead > 0 then (if st.struck then st.struck + dead else nil) else input.blow -- killed in the middle of a blow, the blow runs out of it while it falls
	local alive = 1 - MM.between(dead, 0, 0.34)
	steps(st, dt, input, at, g1, g2, u, v)

	local going = S(rig, "going", math.clamp(v / 3, 0, 1), 13, dt)
	local run = MM.smooth((v - K.runs[1] - 1) / K.runs[2])
	-- feeding: head down; now and then a look up, without fear. Alarm: the ears first, then the head, past its place and back; then nothing moves
	local alarm = mood == "rise" or mood == "listen"
	local gaze = if input.angry or input.warn then 0 elseif mood == nil and v < 1 then (if st.grazes then 1 else 0) elseif mood == "feed" then 1 else 0
	if mood == "feed" and since > 0.35 and since < 0.75 and st.was then gaze = 0.35 end -- a feint: half down, a last look, then it eats
	if mood == "listen" then st.was = true elseif mood == nil then st.was = false end
	local down = S(rig, "down", if alarm and since < 0.07 then (st.lowered or 0) elseif dead > 0 or alarm then 0 else gaze * (1 - going * 0.5) * (1 - run), if alarm then 11 else 3.6, dt)
	if not alarm then st.lowered = down end -- the head goes first, the root of the neck a moment later
	local nods = S(rig, "nods", if dead > 0 or alarm then 0 else gaze * (1 - going * 0.5) * (1 - run), if alarm then 15 else 3.3, dt) -- the same in the head: it is up first, and down last
	local high = RIG.swung(rig, "high", if alarm and since > 0.07 then 1 else 0, if alarm then 12 else 4, if alarm then 0.6 else 1, dt)
	local stretch = S(rig, "stretch", high, 9, dt) -- the root of the neck comes after
	local ears = S(rig, "ears", if alarm then 1 else 0, if alarm then 30 else 5, dt)
	local still = S(rig, "still", if mood == "listen" then 1 else 0, 8, dt) -- holds its breath
	local calm = 1 - math.max(still, run)

	-- it fights: low, ears back. Its blow, in this order: drawn back (wind), the hind legs push it off and the body flies (fly), the front feet land (fore),
	-- it strikes at `hit`, the hind feet follow (after), the head pulls back (tug), and it steps back to its place (late: 1 to 0)
	st.scraped = false
	local warn = S(rig, "warn", if K.angry and input.warn and dead == 0 then 1 else 0, 7.5, dt)
	local wrath = math.max(S(rig, "wrath", if K.angry and input.angry and dead == 0 then 1 else 0, 7, dt) * (1 - run * 0.6), warn)
	local wind, fly, fore, after, tug, late, air, land = 0, 0, 0, 0, 0, 0, 0, 0
	local blow = K.blow
	if blow and struck and alive > 0 then
		local b, hit, over = struck, input.hit or 0.5, input.over or 1
		local let = hit - math.min(0.2, hit * 0.42) -- the spring itself is short, whatever the wind-up
		wind = MM.smooth(b / (let * 0.72)) * (1 - MM.between(b, let, hit - 0.03))
		fly, fore, after = MM.between(b, let, hit + 0.04), MM.between(b, let + 0.02, hit + 0.09), MM.between(b, hit - 0.01, hit + 0.24)
		tug = MM.swell(b, hit + 0.05, hit + 0.15, hit + 0.24, hit + 0.42)
		late = 1 - MM.between(b, hit + 0.27, over + 0.3)
		air, land = sin(pi * MM.between(b, let, hit + 0.1)), MM.swell(b, hit - 0.03, hit + 0.05, hit + 0.14, hit + 0.36)
		wind, fly, fore, after, tug, air, land = wind * alive, fly * alive, fore * alive, after * alive, tug * alive, air * alive, land * alive
		down, calm = down * (1 - wind), 0
	end
	local thrust = fly * late
	local raw = wrath
	wrath = math.max(wrath, wind, thrust)
	local A: any = K.angry

	local free = v < 0.6 and not alarm and raw < 0.1 and wind == 0 and thrust == 0 and dead == 0 and not input.warn
	local o: Out = { n1 = 0, n2 = 0, n3 = 0, yaw = 0, roll = 0, low = 0, pitch = 0, back = 0, bend = 0, wave = 0, jaw = 0, tail = 0, ears = 0, FL = V3(), FR = V3(), HL = V3(), HR = V3() }
	if mood == "listen" and K.stamps and since > 0.7 and not st.stamped and not st.act then st.act, st.acted, st.actLong, st.stamped = "stamp", 0, between(st, 0.95, 1.2), true end
	if not alarm then st.stamped = false end
	acts(st, dt, mood, free, o)
	local full = small(st, dt, K, run, still, calm)
	if dead > 0 then full *= 1 - MM.between(dead, 0.4, 1.6) end
	if A and raw > 0 then -- angry it is never still: it weaves, slowly, with its weight on its toes
		local w = raw * (1 - wind) * (1 - thrust)
		o.back += (0.045 * sin(st.t * 1.9) + 0.03 * sin(st.t * 3.1 + st.seed)) * w
		o.yaw += 3.5 * sin(st.t * 1.3 + st.seed) * w o.n1 += 1.6 * sin(st.t * 2.3) * w
	end
	local function shake(late_: number): number return if o.wave > 0 then sin((st.t - late_) * 34) * o.wave else 0 end

	-- it sets off: down into the hind legs, and out of them
	if v > 1.5 and pull > K.runs[1] * 1.5 and not st.launched then st.launched = 0 elseif v < 1 then st.launched = nil end
	if st.launched then st.launched += dt end
	local leap = if st.launched then MM.swell(st.launched, 0, 0.13, 0.16, 0.5) else 0

	-- hips and shoulders, each from its own two feet: how high, which side carries, which side is ahead
	local F, L = st.feet, K.length
	local phase = st.phase * 2 * pi
	local bounce, vault, back = mix(g1.bounce, g2.bounce, u), mix(g1.vault, g2.vault, u), mix(g1.back, g2.back, u)
	local bound = S(rig, "bound", if st.gaitTo == #K.gaits or K.hop then going else 0, 6, dt)
	local step = if v > 0 then going else math.min(st.beat, 1) * 0.6
	step = S(rig, "step", step, 9, dt)
	local function girdle(l: any, r: any): (number, number, number, number)
		return (-(l.load + r.load) * 0.5 * bounce * 0.48 * bound + (l.twice + r.twice) * 0.5 * vault) * step, -- up
			(l.load - r.load) * 0.5 * step, (r.ahead - l.ahead) * 0.5 * step, (l.ahead + r.ahead) * 0.5 * step -- carries left, right side ahead, both ahead
	end
	local upH, leftH, twistH, reachH = girdle(F.HL, F.HR)
	local upF, leftF, twistF, reachF = girdle(F.FL, F.FR)
	local flex = S(rig, "flex", (reachF - reachH) * 0.5 * back * bound, 30, dt) -- long when the forelegs reach out and the hind legs push, round when they gather
	local hover = (sin(phase - 1.5) + (K.float or 0.35)) * bounce * 0.48 * bound * going
	local lean = S(rig, "lean", if free then st.sway else 0, 2.6, dt)
	local lazy = S(rig, "lazy", if free and not st.act then st.lazy * math.abs(st.sway) else 0, 3, dt) -- the hind leg that rests
	local low = (upH + upF) * 0.5 + hover - K.sink * down * (1 - going) + o.low - 0.07 * math.abs(lean) - K.crouch * leap * 0.4 + 0.02 * full
	local tilt = math.deg((upF - upH) / L) + RIG.bounded(heave * 0.2, 11) * (1 - 0.5 * bound) + 11 * leap + o.pitch
	tilt += sin(phase - 0.35) * mix(g1.pitch, g2.pitch, u) * bound * going
	if A then
		low -= A.sink * wrath * (1 - thrust) + blow.sink * wind - blow.rise * air + 0.1 * land
		tilt += blow.pitch * wind + blow.rear * air + blow.land * land
	end
	local coil = if alarm then 0.1 * high else 0
	local hurt = if input.hurt and input.hurt < 0.9 then alive else 0
	local function flinch(late_: number): number return if hurt > 0 then MM.pulse(input.hurt - late_, 0.19, 0.5) * hurt else 0 end -- it goes through the body, the head comes last
	low -= 0.35 * flinch(0)
	local front, hind = (F.FL.pos.Y + F.FR.pos.Y) / 2 - at.Y, (F.HL.pos.Y + F.HR.pos.Y) / 2 - at.Y
	if run > 0 then front, hind = front * (1 - run), hind * (1 - run) end
	local slope = S(rig, "slope", math.atan2(front - hind, 2.4) * (if going > 0 then 0.6 else 1), 5, dt)
	local sink = S(rig, "sink", math.clamp((front + hind) / 2, -0.8, 0.8) * (if going > 0 then 0.5 else 1), 5, dt)

	-- its death: what gives first goes down first, then it goes over to one side and lies heavy; running, its chest ploughs on and the rest comes after
	local fall, roll, rest, side, dive, slide, over = 0, 0, 0, 1, 0, 0, 0
	if dead > 0 then
		local d = st.died
		local fast = math.clamp(d.v / (K.runs[1] * 1.6), 0, 1)
		side = d.side
		fall = MM.between(dead, 0, 0.42)
		local from = 0.2 + 0.14 * fast
		local r = MM.between(dead, from, from + 0.72)
		roll = r - 0.06 * MM.swell(dead, from + 0.68, from + 0.8, from + 0.82, from + 1.1)
		rest = MM.between(dead, 0.55, 1.5)
		dive = (if d.front then -1 else 0.7) * MM.swell(dead, 0, 0.3, 0.4, 0.95) * (1 + 1.1 * fast)
		slide = math.min(d.v * 0.11, 1.7) * (1 - math.exp(-dead * 5)) ^ 2
		over = 26 * fast * MM.between(dead, 0.1, 0.9) * side
	end
	local bank = S(rig, "bank", math.clamp(turn * v * 0.55, -17, 17), 7, dt)
	local lift = home:ToObjectSpace(at) * CF(0, sink * (1 - roll) + coil, -slide) * ANG(0, rad(over), rad(bank) * (1 - roll))
	local reach = if A then blow.back * wind - blow.ahead * thrust + warn * (0.2 + 0.13 * sin(st.t * 6)) else 0
	reach += RIG.bounded(heave * 0.012, 0.42) + o.back + 0.16 * leap
	local body = CF(0, low - fall * K.drop * (1 - roll), reach) * ANG(slope + rad(tilt) + rad(9) * dive * (1 - roll), 0, 0)
	if roll > 0 then body = CF(0, mix(0, K.flat, roll), 0) * ANG(0, 0, rad(88) * roll * side) * CF(0, -rig.parts.Chest.pivot.Y * roll * 0.94, 0) * body end

	-- the back: hips and shoulders are turned by their own feet, what lies between passes it on
	local twist, sag = S(rig, "twistH", twistH * K.swing, 26, dt), S(rig, "sagH", leftH * K.swing * 0.55, 26, dt)
	local twist2, sag2 = S(rig, "twistF", twistF * K.swing * 0.7, 22, dt), S(rig, "sagF", leftF * K.swing * 0.5, 22, dt)
	local curl = S(rig, "curl", turn * 7 + math.deg(ahead) * 0.1 + o.bend, 8, dt) -- + : its head end to its left
	RIG.place(rig, "Hips", CF()) -- seats its pivot; then it is carried by the body
	local hips = body * CF(lean * 0.11 * K.length / 2.4, 0, 0) * CF(rig.parts.Hips.pivot) * ANG(rad(-flex * 0.55), rad(-curl * 0.5 + twist), rad(lean * 2.5 + lazy * lean * 3.5 - sag + shake(0.16) * 4))
	rig.world.Hips, rig.pose.Hips = hips, CF(rig.parts.Hips.pivot):Inverse() * hips
	local bow = -K.bow * down * (1 - going)
	local dYaw, dRoll = twist2 - twist, sag - sag2
	local function vertebra(name: string, share: number, wave: number, bend: number)
		RIG.place(rig, name, ANG(rad(flex * 1.05 * share * 1.5 + bow * bend - full * 0.5 * share), rad(curl * share * 1.5 + dYaw * share), rad(dRoll * share - lean * 2.5 * share - lazy * lean * 3 * share + shake(wave) * 3.5)))
	end
	if rig.parts.Loin then
		vertebra("Loin", 0.3, 0.13, 0.15) vertebra("Spine", 0.35, 0.1, 0.35) vertebra("Chest", 0.35, 0.07, 0.5)
	else vertebra("Spine", 0.5, 0.11, 0.4) vertebra("Chest", 0.5, 0.07, 0.6) end
	for n, s in { L = -1, R = 1 } do -- the flanks swell, and sink in
		RIG.place(rig, "Flank" .. n, CF(s * 0.075 * full * K.length / 2.4, -0.02 * full, 0))
	end

	-- neck and head. What it looks at is in the head first, then goes down the neck
	local wide, rise = 0, 0
	if input.look and (alarm or (input.angry and v < 15)) then
		local l = at:PointToObjectSpace(input.at * input.look)
		wide = math.clamp(math.deg(math.atan2(-l.X, -l.Z)), -105, 105)
		rise = math.clamp(math.deg(math.atan2(l.Y - K.eye, math.max(V3(l.X, 0, l.Z).Magnitude, 4))), -18, 12)
	elseif dead == 0 then
		if st.t > st.glanceAt then
			st.glanceAt = st.t + between(st, 0.9, 3.8)
			st.glance, st.glanceUp = (dice(st) - 0.5) * (if st.grazes then 40 else 110), (dice(st) - 0.4) * 14
		end
		wide, rise = st.glance * (1 - going * 0.65) * (1 - run) * (1 - down * 0.6), st.glanceUp * (1 - down)
	end
	wide = math.clamp(wide + math.deg(ahead) * 0.8 + turn * 9 * going, -115, 115) + o.yaw
	local quick = if alarm then 15 else 6.5
	local f3 = S(rig, "face3", wide * 0.37, quick, dt)
	local f2 = S(rig, "face2", wide * 0.27, quick * 0.72, dt)
	local f1 = S(rig, "face1", wide * 0.2, quick * 0.56, dt)
	local f0 = S(rig, "face0", wide * 0.16, quick * 0.46, dt)
	local nose = S(rig, "nose", rise * (if alarm then 1 else 1 - wrath), if alarm then 10 else 5, dt)
	-- it eats: short pulls at the grass, in bursts, and the head wanders from tuft to tuft
	local eats = down * (1 - going) * (1 - ears) * (if K.meat then 0.25 else 1)
	if st.t > (st.tuftAt or 0) then st.tuftAt, st.tuft, st.tuftZ, st.bites = st.t + between(st, 0.7, 2.1), (dice(st) - 0.5) * 40, dice(st) * 2 - 1, if dice(st) > 0.25 then 1 else 0 end
	local tears = S(rig, "tears", st.bites, 6, dt) * sin(st.t * 14 * st.pace) * eats
	local sway = S(rig, "tuft", st.tuft * eats, 3.2, dt)
	local gw, gr = going * (1 - run), run
	local function neck(i: number): number
		local a = K.graze[i] * (if i == 3 then nods else down) + K.high[i] * (if i == 1 then stretch else high) + (K.walk[i] * gw + K.run[i] * gr) * (1 - down) * (1 - math.min(high, 1))
		if A then a = a * (1 - wrath) + A.neck[i] * wrath * (1 - math.max(wind, thrust)) + blow.neck[i] * wind + blow.strike[i] * thrust + blow.pull[i] * tug end
		return a * (1 - rest) + (if i == 3 then -12 else -16) * rest
	end
	local hook = if blow then blow.roll * thrust * st.hand else 0
	local wring = if blow then blow.twist * land * st.hand else 0 -- the boar's head rips up and aside out of the shoulder
	-- the head rides steady over the steps: the neck gives what the shoulders do back, a moment late
	local sway1 = S(rig, "steady", tilt + flex * 0.5, 24, dt) * (1 - rest)
	local dip = S(rig, "dip", upF, 20, dt)
	local nod = (F.FL.twice + F.FR.twice) * 0.5 * K.nod * step * (1 - bound) + reachF * 5 * bound * step
	local flop = if dead > 0 then RIG.swung(rig, "flop", -30 * MM.swell(dead, 0.1, 0.35, 0.4, 0.8), 9, 0.35, dt) else 0 -- the head comes down last
	local n1 = neck(1) + o.n1
	local nape = rig.parts.Nape and 0.42 or 0
	local world = rig.world
	RIG.place(rig, "Neck", ANG(rad(n1 * (1 - nape) + nod - sway1 * 0.42 - dip * 18 + tears * 1.2 - 6 * leap + flop * 0.5 - 10 * flinch(0.05)), rad(f0 + sway * 0.3 + wring * 0.5 - twist2 * 0.5), rad(-7 * rest * side + hook * 0.3 + sag2 * 0.5 + shake(0.05) * 5)))
	if nape > 0 then RIG.place(rig, "Nape", ANG(rad(n1 * nape - sway1 * 0.2 + tears * 0.6 + flop * 0.3), rad(f1 * (if nape > 0 then 1 else 0) + sway * 0.25 + wring * 0.2 - twist2 * 0.3), rad(hook * 0.2 + shake(0.035) * 6))) end
	local longer = K.reach * down * (1 - going)
	RIG.place(rig, "Neck2", CF(st.along1 * longer) * ANG(rad(neck(2) + o.n2 - nod * 0.5 - sway1 * 0.15 + tears * 0.8 + flop * 0.3), rad((if nape > 0 then f2 else f1 + f2) + sway * 0.2 + wring * 0.3), rad(hook * 0.2 + shake(0.02) * 8)))
	RIG.place(rig, "Head", CF(st.along2 * longer) * ANG(rad(neck(3) + o.n3 - nod * 0.5 - sway1 * 0.2 + nose + tears * 1.6 + 14 * flinch(0.11)), rad(f3 + sway * 0.25 + wring * 0.4), rad(f3 * 0.16 + o.roll - 5 * rest * side + hook * 0.6 + shake(0) * 15)))
	if down > 0.02 and K.muzzle and alive > 0 then -- what it eats is on the ground: the neck gives until the mouth is there
		local mouth = world.Head * K.muzzle
		local want = (input.ground and dt < 0.05 and input.ground((at * lift * mouth)) - at.Y or 0) + K.bite + (if K.root and st.act == "shove" then -0.06 else 0) - o.n3 * 0.004
		local root = world.Neck.Position
		local arm = math.max((mouth - root).Magnitude * 0.8, 0.8)
		local lower = S(rig, "mouth", math.clamp(math.deg((want - (lift * mouth).Y) / arm), -30, 30), 12, dt) * MM.smooth(down * 1.6 - 0.6) * alive
		for _, name in { "Neck", "Nape", "Neck2", "Head" } do if rig.parts[name] then RIG.place(rig, name, rig.pose[name] * (if name == "Neck" then ANG(rad(lower), 0, 0) elseif name == "Head" then ANG(rad(-lower * 0.6), 0, 0) else CF())) end end
	end
	for n, s in { L = -1, R = 1 } do
		local lid = (st.t - st.blinked) / 0.17
		local shut = if dead > 0 then MM.between(dead, 0.9, 2.2) * 0.6 elseif lid < 1 then sin(pi * lid) ^ 0.6 else 0
		RIG.place(rig, "Lid" .. n, CF(s * 0.12 * shut, 0, 0))
	end
	local chewing = if st.chews and st.t < st.chews and v < 1 and not alarm and not K.meat then 1 else 0
	local chew = S(rig, "chew", chewing, 5, dt) * (1 - down)
	local pant = if K.meat then math.max(0, st.effort - 0.15) * (1 - run) * (0.6 + 0.4 * full) else 0
	RIG.place(rig, "Jaw", ANG(rad(-(chew * (3.5 + 3.5 * sin(st.t * 10.5 * st.pace)) + math.abs(tears) * 9 + run * 5 + 6 * rest + o.jaw + 16 * pant + (if A then A.jaw * wrath * (1 - thrust) + blow.jaw[1] * math.max(wind * 0.7, air * (1 - MM.between(fly, 0.72, 0.95))) + blow.jaw[2] * thrust else 0))), rad(chew * 4 * cos(st.t * 10.5 * st.pace)), 0))
	for n, s in { L = 1, R = -1 } do
		-- at ease each ear listens where it likes; in alarm both point at what it heard; running they lie back; they hang a little behind the head
		local e = st.ears[n]
		local a = S(rig, "ear" .. n, e.to * (1 - ears) * (1 - run), 13, dt)
		local flick = if e.flick then sin(math.clamp((st.t - e.flick) / 0.3, 0, 1) * 2 * pi) * sin(math.clamp((st.t - e.flick) / 0.3, 0, 1) * pi) * 34 * calm else 0
		local flap = RIG.swung(rig, "flap" .. n, -nod * 1.4 - flex * 0.5 + shake(-0.03) * 26 * s, 24, 0.4, dt)
		RIG.place(rig, "Ear" .. n, ANG(rad((if K.ears then K.ears[1] * (1 - ears) * (1 - run) + K.ears[2] * run + 62 * rest else 38 * run + 16 * ears) + (if A then A.ears * wrath else 0) + flap + o.ears), rad(s * (-34 * ears + a + flick + 46 * run) * (if K.ears then K.ears[3] else 1)), rad(s * (-14 * ears + 22 * run + (if K.ears then -4 else 20) * rest + 9 * eats))))
	end
	-- the tail comes after the hips
	local flag = S(rig, "flag", if run > 0.3 or (alarm and since > 0.3) then 1 else 0, 9, dt)
	if st.t > st.wagAt then st.wagAt, st.wagged = st.t + between(st, 0.8, 4.5), st.t end
	local wagging = if st.wagged and st.t < st.wagged + 0.6 then sin((st.t - st.wagged) / 0.6 * pi) * sin((st.t - st.wagged) * 23) * 30 * calm * (1 - going) else 0
	local trail = RIG.swung(rig, "trail", K.flag * flag * (1 - rest) - tilt * 1.2 + flex * 0.9 + o.tail * -1 - leap * 14, 10, 0.55, dt)
	local swing = RIG.swung(rig, "swing", -twist * 2.2 - turn * 7 - lean * 3 + shake(0.2) * 18, 9, 0.45, dt)
	if not rig.parts.Tail2 then RIG.place(rig, "Tail", ANG(rad(trail + K.lies * rest), rad(wagging + swing), 0))
	else
		RIG.place(rig, "Tail", ANG(rad(trail - 14 * wrath + K.lies * rest), rad(wagging * 0.5 + swing), 0))
		local tip = RIG.swung(rig, "tip", swing * 1.3 + wagging * 0.4, 7, 0.42, dt) -- the end comes after
		RIG.place(rig, "Tail2", ANG(rad(RIG.swung(rig, "tipUp", trail * 0.35 + flex * 0.8, 8, 0.45, dt) - 12 * rest), rad(tip), 0))
	end

	if K.bristle then -- only the tips of these locks hang on their own bones: pulled ahead and up, the hair stands
		local up = S(rig, "bristle", if dead > 0 then 0 else math.max(wrath, wind, thrust, high * 0.55), 9, dt)
		for _, n in { "BristleS", "BristleC", "BristleN" } do if rig.parts[n] then RIG.place(rig, n, CF(0, K.bristle[2] * up, -K.bristle[1] * up)) end end
	end

	-- legs: each hoof at its place, the joints between as they must
	local inv = (home * lift):Inverse()
	local idle = if lean > 0 then "HR" else "HL" -- the side it does not stand on
	for _, name in ORDER do
		local f = st.feet[name]
		local top, mid, can, hoof = f.chain[1], f.chain[2], f.chain[3], f.chain[4]
		local foot = inv * (f.pos + V3(0, f.up, 0))
		foot += o[name]
		local loose = if name == idle then lazy * math.min(1, math.abs(lean) * 2) else 0
		if loose > 0 then foot += V3(0, 0.07 + 0.5 * loose * math.max(0, 0.9 - loose), -0.3)  * loose * (K.length / 2.4) end
		if warn > 0.01 and name == "FR" then -- scrapes the ground: forward in the air, back through the earth
			local q = (st.t * 2.6) % 1
			st.scraped = q >= 0.45 and (st.q or 0) < 0.45 -- now the earth flies
			st.q = q
			foot += V3(0, 0.3 * math.max(0, sin(q / 0.45 * pi)) * (if q < 0.45 then 1 else 0), if q < 0.45 then mix(0.42, -0.5, MM.smooth(q / 0.45)) else mix(-0.5, 0.42, (q - 0.45) / 0.55)) * warn
		end
		if thrust > 0 or after > 0 then
			local u = if f.front then fore else after
			local again = sin(pi * math.clamp((if f.front then 1 - late else 1 - late - 0.25) * 1.5, 0, 1)) * (if u >= 1 then 1 else 0) -- the steps back
			foot += V3(0, blow.step * sin(pi * u) + 0.16 * again, -blow.ahead * u * late - blow.reach * sin(pi * u) * (if f.front then 1 else 0.35))
		end
		local seat = f.seat or rig.offsets[top]
		f.seat = seat
		local held = rig.world[rig.parts[top].parent]
		local root = held * seat
		local limb = (rig.parts[mid].pivot - rig.parts[top].pivot).Magnitude + (rig.parts[can].pivot - rig.parts[mid].pivot).Magnitude
		local lag = math.atan2((foot - root).Z, math.max(root.Y - foot.Y, limb * 0.55)) -- how far the leg leans back
		-- the lower leg trails as the hoof comes up: in front it folds under the knee, behind it swings through late
		local a = if f.front then -lag * 0.9 - rad(80) * f.fold * (0.6 + 0.4 * run) else -lag * 0.8 - rad(30) * f.early
		if K.hop and not f.front then a = math.min(a, math.max(0, f.pos.Y - at.Y) / f.shank.Magnitude * 0.9) end -- a long hind foot: its heel stays above the ground
		local way = ANG(a, 0, 0)
		if dead > 0 then -- the legs let go of the ground and lie with the body
			local k = MM.between(dead, 0.16, 0.8)
			local up = if name:sub(2, 2) == "L" then side else -side
			local lying = body * (f.home + (V3(-up * side * 0.12, 0.35 + 0.2 * up, (if f.front then 0.75 else K.rests or -0.45) + 0.35 * up) * K.long + V3(if up < 0 then -f.home.X * 1.25 else 0, f.up, 0)))
			foot = foot:Lerp(lying, k)
			way = way:Lerp(body.Rotation * ANG(rad(if f.front then 34 else -4), 0, 0), k)
		end
		if dead > 0 then foot = V3(foot.X, math.max(foot.Y, f.up), foot.Z) end
		local hock = foot + way * f.shank
		if dead > 0 then hock = V3(hock.X, math.max(hock.Y, 0.16), hock.Z) end
		-- a leg never stretches past itself: then the hoof comes up off the ground with it
		local away = hock - root
		local far, near = limb * 0.95, limb * K.fold -- and it folds only so far, softly
		local len = away.Magnitude
		if len < near * 1.5 then len = near + near * 0.5 * math.exp((len - near * 1.5) / (near * 0.5)) end
		-- the shoulder blade glides under the skin (behind, the hip gives a little): that is where a long step comes from
		local unit, more = away.Unit, math.max(0, len - far * 0.96)
		local glide = held:VectorToObjectSpace(unit * (more / (1 + more / (if f.front then 0.5 else 0.3))))
		rig.offsets[top], rig.seated[top] = seat + glide, CF(seat + glide)
		root = held * (seat + glide)
		local out, easy = len - glide.Magnitude, limb * 0.93 -- nearly straight it gives way more and more slowly: a knee never snaps
		if out > easy then out = easy + limb * 0.065 * (1 - math.exp((easy - out) / (limb * 0.065))) end
		hock = root + unit * out
		-- it bends in the plane of the leg, whichever way the leg points: an elbow back, a knee ahead, both a little outward
		local upper = (rig.parts[mid].pivot - rig.parts[top].pivot).Unit
		local aside = held.RightVector
		local to = (hock - root).Unit
		local pole = aside:Cross(to) * (if f.front then 1 else -1) + aside * (upper.X * 0.9)
		if dead > 0 and K.knee and not f.front and name == (if side > 0 then "HL" else "HR") then pole += V3(0, K.knee * 2 * MM.between(dead, 0.16, 0.8), 0) end
		RIG.hold(rig, { top, mid, can }, 1, 2, 3, hock, way, 0, held.Rotation:Inverse() * MM.align(upper, pole.Unit))
		rig.pose[top] = CF(glide) * rig.pose[top]
		local toe = ANG(a * f.fold - rad(38) * f.early - rad(30) * loose, 0, 0)
		RIG.stand(rig, hoof, if dead > 0 then toe:Lerp(way * ANG(rad(-26) * rest, 0, 0), 1 - alive) else toe)
	end
	return rig.pose, lift
end

return M
