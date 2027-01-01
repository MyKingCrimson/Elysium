--!strict
-- Purpose: how a four-legged animal to hunt moves: steps that hold the ground, grazing, the head that shoots up, flight, a blow, its fall. Maths only.
-- Dependencies: BoneRig, MotionMath (the creature base). One table of numbers per animal (Kinds).
-- Public: new(parts, kind, seed) -> state; update(state, dt, input) -> pose, lift (CFrame of the body's origin). input = { at: CFrame of the spot on the ground under it,
--         speed, mood: "feed" | "rise" | "listen" | nil, since (seconds in that mood), look: Vector3? (from it, in its own axes), ground: ((Vector3) -> number)?, hurt, dead (seconds),
--         angry: boolean (it fights), blow (seconds since its blow began), hit, over (when that blow lands and ends, seconds) }.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RIG = require(ReplicatedStorage:WaitForChild("BoneRig")) :: any
local MM = require(ReplicatedStorage:WaitForChild("MotionMath")) :: any
local V3, CF, ANG, rad, sin, cos, pi = Vector3.new, CFrame.new, CFrame.Angles, math.rad, math.sin, math.cos, math.pi

local M = {}
-- gaits: at = studs a second, stride, duty = share of a stride a hoof stands, when each hoof lands (share of a stride), lift, bounce, pitch in degrees, bend of the back
M.Kinds = {
	Deer = {
		gaits = {
			{ at = 0, stride = 3.3, duty = 0.66, off = { HL = 0, FL = 0.24, HR = 0.5, FR = 0.74 }, lift = 0.42, bounce = 0.05, pitch = 0.8, back = 1 },
			{ at = 9, stride = 6.2, duty = 0.46, off = { HL = 0, FL = 0.5, HR = 0.5, FR = 0 }, lift = 0.7, bounce = 0.16, pitch = 1, back = 1 },
			{ at = 17, stride = 12.5, duty = 0.22, off = { HL = 0, HR = 0.07, FL = 0.47, FR = 0.56 }, lift = 1.15, bounce = 0.62, pitch = 9, back = 13 },
		},
		-- degrees from rest: Neck, Neck2, Head (minus = down)
		graze = { -87, -9, 117 }, bow = 30, reach = 0.46, sink = 0.68, apart = 0.42, -- reach: how much longer the neck stretches; apart: studs between the front hooves, one before the other
		 high = { 17, 10, -23 }, walk = { -8, -4, 6 }, run = { -14, -2, 13 },
		runs = { 11, 6 }, eye = 5.2, flat = 0.62, drop = 0.9, fold = 0.32, lies = 0, long = 1, flag = -74, -- from what speed it bounds and over how much; how high it looks from; how high it lies on its side; how far its knees let it down; its tail in flight
	},
	-- drawn far larger than it lives, so these speeds are larger too. hop: from what speed both hind feet push together
	Hare = {
		gaits = {
			{ at = 0, stride = 4, duty = 0.5, off = { HL = 0, HR = 0.03, FL = 0.42, FR = 0.52 }, lift = 0.5, bounce = 0.3, pitch = 6, back = 9 },
			{ at = 20, stride = 9, duty = 0.3, off = { HL = 0, HR = 0.03, FL = 0.44, FR = 0.54 }, lift = 0.7, bounce = 0.5, pitch = 9, back = 15 },
			{ at = 58, stride = 20, duty = 0.15, off = { HL = 0, HR = 0.05, FL = 0.48, FR = 0.6 }, lift = 1, bounce = 0.5, pitch = 9, back = 20 },
		},
		graze = { -52, -22, 44 }, bow = 12, reach = 0.1, sink = 0.2, apart = 0.25,
		high = { 16, 12, -12 }, walk = { -6, -4, 6 }, run = { -26, -14, 26 },
		runs = { 24, 16 }, hop = { 0.3, 2 }, eye = 3.2, flat = 0.78, rests = -0.1, knee = 0.75, drop = 0.5, float = 0.85, fold = 0.2, lies = -20, long = 0.8, flag = -30,
		ears = { 30, 44, 0.35 }, -- laid back at ease, further in flight, how far they turn
	},
	Boar = {
		gaits = {
			{ at = 0, stride = 2.1, duty = 0.64, off = { HL = 0, FL = 0.24, HR = 0.5, FR = 0.74 }, lift = 0.24, bounce = 0.04, pitch = 0.8, back = 1 },
			{ at = 5.5, stride = 3.3, duty = 0.44, off = { HL = 0, FL = 0.5, HR = 0.5, FR = 0 }, lift = 0.34, bounce = 0.09, pitch = 1.2, back = 1 },
			{ at = 13, stride = 6.6, duty = 0.24, off = { HL = 0, HR = 0.1, FL = 0.46, FR = 0.57 }, lift = 0.55, bounce = 0.3, pitch = 8, back = 11 },
		},
		graze = { -20, -8, 12 }, bow = 10, reach = 0.14, sink = 0.22, apart = 0.3, root = 1, -- root: it shoves the earth up with its snout
		high = { 12, 9, 2 }, walk = { -6, -4, 4 }, run = { -12, -6, 6 },
		runs = { 8, 5 }, eye = 2.5, flat = 0.72, drop = 0.45, fold = 0.34, lies = -45, long = 0.65, flag = -95,
		-- angry: how it stands. warn: head low but facing you, weight rocking back, a hoof that scrapes. blow: see `blow` in update; rear and land in degrees, ahead and rise in studs
		angry = { neck = { -12, -7, 17 }, sink = 0.08, ears = 24, jaw = 4 }, bristle = { 0.2, 0.17 },
		blow = { back = 0.55, sink = 0.14, pitch = -4, neck = { -18, -12, 12 }, ahead = 1.6, rise = 0.06, rear = -5, land = 11, strike = { 8, 12, 26 }, twist = 20, roll = 22, jaw = { 6, 10 }, pull = { 0, 0, 0 }, reach = 0.5, step = 0.35, dig = 1 },
	},
	Wolf = {
		gaits = {
			{ at = 0, stride = 3.2, duty = 0.64, off = { HL = 0, FL = 0.24, HR = 0.5, FR = 0.74 }, lift = 0.3, bounce = 0.04, pitch = 0.6, back = 1 },
			{ at = 7, stride = 5, duty = 0.42, off = { HL = 0, FL = 0.5, HR = 0.5, FR = 0 }, lift = 0.42, bounce = 0.1, pitch = 0.8, back = 1 },
			{ at = 17, stride = 10.5, duty = 0.2, off = { HL = 0, HR = 0.09, FL = 0.5, FR = 0.6 }, lift = 0.7, bounce = 0.34, pitch = 7, back = 20 },
		},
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
local ELBOW, KNEE = ANG(rad(-72), 0, 0), ANG(rad(72), 0, 0) -- an elbow always bends back, a knee ahead

export type State = any
function M.new(parts: any, kind: string, seed: number): State
	local st: any = { rig = RIG.new(parts), kind = M.Kinds[kind], seed = seed, t = seed * 7.3 % 20, phase = seed * 0.37 % 1, pace = 0, feet = {}, off = {}, alert = 0, beat = 0, turn = 0, hand = 1 }
	for name, chain in LEGS do
		local foot, hock = parts[chain[4]].pivot, parts[chain[3]].pivot
		st.feet[name] = { chain = chain, home = V3(foot.X, 0, foot.Z), up = foot.Y, shank = hock - foot, air = false, front = name:sub(1, 1) == "F",
			spread = if name == "FL" then V3(-0.1, 0, -1) elseif name == "FR" then V3(0.1, 0, 0.6) else V3() }
	end
	for i, n in { "Neck2", "Head" } do st["along" .. i] = parts[n].pivot - parts[parts[n].parent].pivot end
	return st
end

local function mix(a: number, b: number, u: number): number return a + (b - a) * u end
-- the gait for this speed, one flowing into the next
local function gaitOf(kind: any, v: number): (any, any, number)
	local g = kind.gaits
	for i = #g, 2, -1 do
		if v >= g[i].at then return g[i], g[i], 0 end
		if v >= g[i - 1].at then return g[i - 1], g[i], MM.smooth((v - g[i - 1].at) / (g[i].at - g[i - 1].at)) end
	end
	return g[1], g[1], 0
end
-- a small thing that happens now and then: 0, and for `long` seconds a swell. Never at the same beat twice
local function now_(st: any, every: number, long: number, n: number): number
	local i = math.floor(st.t / every)
	local from = i * every + MM.chance(i * 3.1 + n + st.seed) * (every - long)
	return if st.t > from and st.t < from + long then sin((st.t - from) / long * pi) else 0
end

-- where each hoof is, in the world: it stays where it stands until it is lifted
local function steps(st: any, dt: number, input: any, g1: any, g2: any, u: number, v: number)
	local at, duty, stride = input.at :: CFrame, mix(g1.duty, g2.duty, u), mix(g1.stride, g2.stride, u)
	local worst = 0
	local function home(f: any): Vector3 return if st.wide then f.home + f.spread * st.kind.apart else f.home end
	for _, name in ORDER do
		local f = st.feet[name]
		if f.stand and not f.air then worst = math.max(worst, ((at:PointToObjectSpace(f.stand) - home(f)) * V3(1, 0, 1)).Magnitude) end
	end
	local moving = v > 0.6
	st.beat = if moving then v / stride elseif worst > 0.34 then 1.1 elseif st.beat > 0 and worst > 0.2 then 0.9 else 0
	st.phase = (st.phase + st.beat * dt) % 1
	for _, name in ORDER do
		local f = st.feet[name]
		local a, b = g1.off[name], g2.off[name]
		local want = a + (((b - a) + 0.5) % 1 - 0.5) * u
		st.off[name] = st.off[name] or want
		st.off[name] += (((want - st.off[name]) + 0.5) % 1 - 0.5) * (1 - math.exp(-5 * dt))
		local p = (st.phase - st.off[name]) % 1
		-- where it would land: ahead of its place by half of what the body travels while it stands
		local lead = if moving then duty * stride / 2 else 0
		local way = st.way or V3(0, 0, -1)
		local land = at:PointToWorldSpace(home(f) + way * lead)
		local function grounded(w: Vector3): Vector3 return V3(w.X, if input.ground then input.ground(w) else at.Y, w.Z) end
		if not f.stand then f.stand = grounded(at:PointToWorldSpace(home(f))) f.pos = f.stand end
		-- left too far behind (it has just set off): this hoof comes up before its turn
		if moving and f.stand and not f.air and p < duty and (at:PointToObjectSpace(f.stand) - home(f)):Dot(way) < -duty * stride * 0.56 then f.p0 = p end
		if f.p0 and p < f.p0 - 0.01 then f.p0 = nil end
		if (p < duty and not f.p0) or st.beat == 0 then
			if f.air then f.stand, f.air = grounded(f.aim or land), false end
			f.pos, f.fold, f.early = f.stand, 0, 0
		else
			local p0 = f.p0 or duty
			local s = math.clamp((p - p0) / (1 - p0), 0, 1)
			if not f.air then f.air, f.from = true, f.stand end
			-- the landing place is guessed anew until just before it comes down, then it holds
			if s < 0.8 or not f.aim then f.aim = grounded(land + at:VectorToWorldSpace(way) * (if moving then (1 - s) * (1 - p0) * stride else 0)) end
			local go = MM.smooth(s)
			f.pos = f.from:Lerp(f.aim, go) + V3(0, mix(g1.lift, g2.lift, u) * (if moving then 1 else 0.6) * sin(pi * s ^ 0.8), 0)
			f.fold, f.early = sin(pi * s) ^ 2, sin(pi * s ^ 0.6) ^ 2
		end
	end
end

function M.update(st: State, dt: number, input: any): ({ [string]: CFrame }, CFrame)
	local rig, K = st.rig, st.kind
	local S = RIG.soft
	st.t += dt
	local dead = input.dead or 0
	local v = S(rig, "v", if dead > 0 then 0 else input.speed, 9, dt)
	if v < 0.05 then v = 0 end
	local g1, g2, u = gaitOf(K, v)
	local at: CFrame = input.at
	-- the way it goes in its own axes (it may still be turning), and how fast it turns
	if input.way then st.way = input.way end
	local yaw = math.atan2(-at.LookVector.X, -at.LookVector.Z)
	local spun = ((yaw - (st.yaw or yaw) + pi) % (2 * pi) - pi) / math.max(dt, 1e-3)
	st.yaw = yaw
	local turn = S(rig, "turn", math.clamp(spun, -4, 4), 6, dt)
	-- to feed it sets one front hoof before the other; whatever it hears, it stays standing so
	if v > 0.6 then st.wide = false elseif input.mood == "feed" then st.wide = true elseif input.mood == nil and dead == 0 then st.wide = (st.t / 9 + st.seed) % 1 < 0.6 end
	if input.blow and input.blow < (st.blew or 0) or input.blow and not st.blew then st.hand = if MM.chance(math.floor(st.t * 3) + st.seed) > 0.5 then 1 else -1 end -- to which side it strikes
	st.blew = input.blow
	steps(st, dt, input, g1, g2, u, v)

	local mood, since = input.mood, input.since or 0
	local going = math.clamp(v / 3, 0, 1)
	local run = MM.smooth((v - K.runs[1] - 1) / K.runs[2])
	-- feeding: head down; now and then a look up, without fear. Alarm: the ears first, then the head, past its place and back; then nothing moves
	local alarm = mood == "rise" or mood == "listen"
	local gaze = if mood == nil and v < 1 then (if (st.t / 9 + st.seed) % 1 < 0.6 then 1 else 0) elseif mood == "feed" then 1 else 0
	if mood == "feed" and since > 0.35 and since < 0.75 and st.was then gaze = 0.35 end -- a feint: half down, a last look, then it eats
	if mood == "listen" then st.was = true elseif mood == nil then st.was = false end
	local down = S(rig, "down", if dead > 0 or alarm then 0 else gaze * (1 - going * 0.5) * (1 - run), if alarm then 17 else 3.6, dt)
	local high = RIG.swung(rig, "high", if alarm and since > 0.07 then 1 else 0, if alarm then 15 else 4, if alarm then 0.62 else 1, dt)
	local ears = S(rig, "ears", if alarm then 1 else 0, if alarm then 30 else 5, dt)
	local still = S(rig, "still", if mood == "listen" then 1 else 0, 8, dt) -- holds its breath
	local calm = 1 - math.max(still, run)

	-- it fights: low, ears back. Its blow, in this order: drawn back (wind), the hind legs push it off and the body flies (fly), the front feet land (fore),
	-- it strikes at `hit`, the hind feet follow (after), the head pulls back (tug), and it steps back to its place (late: 1 to 0)
	st.scraped = false
	local warn = S(rig, "warn", if K.angry and input.warn and dead == 0 then 1 else 0, 10, dt)
	local wrath = math.max(S(rig, "wrath", if K.angry and input.angry and dead == 0 then 1 else 0, 7, dt) * (1 - run * 0.6), warn)
	local wind, fly, fore, after, tug, late, air, land = 0, 0, 0, 0, 0, 0, 0, 0
	local blow = K.blow
	if blow and input.blow and dead == 0 then
		local b, hit, over = input.blow, input.hit or 0.5, input.over or 1
		local let = hit - math.min(0.2, hit * 0.42) -- the spring itself is short, whatever the wind-up
		wind = MM.smooth(b / (let * 0.72)) * (1 - MM.between(b, let, hit - 0.03))
		fly, fore, after = MM.between(b, let, hit + 0.04), MM.between(b, let + 0.02, hit + 0.09), MM.between(b, hit - 0.01, hit + 0.24)
		tug = MM.swell(b, hit + 0.05, hit + 0.15, hit + 0.24, hit + 0.42)
		late = 1 - MM.between(b, hit + 0.27, over + 0.3)
		air, land = sin(pi * MM.between(b, let, hit + 0.1)), MM.swell(b, hit - 0.03, hit + 0.05, hit + 0.14, hit + 0.36)
		down, calm = down * (1 - wind), 0
	end
	local thrust = fly * late
	wrath = math.max(wrath, wind, thrust)
	local A: any = K.angry

	-- the body: breath, weight, bounce
	local phase = st.phase * 2 * pi
	local bounce, pitch, back = mix(g1.bounce, g2.bounce, u), mix(g1.pitch, g2.pitch, u), mix(g1.back, g2.back, u)
	local bound = MM.smooth((v - (K.hop or K.runs)[1]) / (K.hop or K.runs)[2])
	local breath = sin(st.t * (1.7 + 5 * run)) * (1 - 0.75 * still)
	local lean = S(rig, "lean", if v < 1 and not alarm then (MM.chance(math.floor(st.t / 5) + st.seed) - 0.5) * 2 else 0, 1.4, dt) * (1 - going)
	local high2 = if bound > 0 then (sin(phase - 1.5) + (K.float or 0.35)) * bounce * bound else 0
	local low = -bounce * cos(phase * 2) * going * (1 - bound) + high2 - K.sink * down * (1 - going)
	if A then low -= A.sink * wrath * (1 - thrust) + blow.sink * wind - blow.rise * air + 0.1 * land end
	local tilt = (sin(phase - 0.35) * pitch * bound - sin(phase * 2) * pitch * (1 - bound) * 0.6) * going
	local flex = sin(phase + 2.35) * back * bound * going
	if A then tilt += blow.pitch * wind + blow.rear * air + blow.land * land end
	local coil = if alarm then 0.1 * high else 0
	if input.hurt and input.hurt < 0.6 then
		local q = MM.pulse(input.hurt, 0.07, 0.5)
		low -= 0.35 * q
		lean += 1.6 * q
	end
	local front, hind = (st.feet.FL.pos.Y + st.feet.FR.pos.Y) / 2 - at.Y, (st.feet.HL.pos.Y + st.feet.HR.pos.Y) / 2 - at.Y
	if run > 0 then front, hind = front * (1 - run), hind * (1 - run) end
	local slope = S(rig, "slope", math.atan2(front - hind, 2.4) * (if going > 0 then 0.6 else 1), 5, dt)
	local sink = S(rig, "sink", math.clamp((front + hind) / 2, -0.8, 0.8) * (if going > 0 then 0.5 else 1), 5, dt)

	-- its death: the knees give first, then it goes over to its side and lies heavy
	local fall, roll, rest = 0, 0, 0
	if dead > 0 then
		fall = MM.between(dead, 0, 0.42)
		local r = MM.between(dead, 0.2, 0.95)
		roll = r - 0.05 * MM.swell(dead, 0.9, 1.02, 1.02, 1.25)
		rest = MM.between(dead, 0.55, 1.5)
	end
	local lift = CF(0, sink * (1 - roll) + coil, 0) * ANG(0, 0, rad(turn * v * 0.16) * (1 - roll))
	local flat = K.flat
	local reach = if A then blow.back * wind - blow.ahead * thrust + warn * (0.2 + 0.13 * sin(st.t * 6)) else 0
	local body = CF(0, low - fall * K.drop * (1 - roll), reach) * ANG(slope + rad(tilt) - rad(7) * fall * (1 - roll), 0, 0)
	if roll > 0 then body = CF(0, mix(0, flat, roll), 0) * ANG(0, 0, rad(88) * roll) * CF(0, -rig.parts.Chest.pivot.Y * roll * 0.94, 0) * body end

	RIG.place(rig, "Hips", CF()) -- seats its pivot; then it is carried by the body
	local hips = body * CF(lean * 0.05, 0, 0) * CF(rig.parts.Hips.pivot) * ANG(rad(-flex * 0.55), rad(-turn * 1.2), rad(lean * 2.2 + sin(phase) * 2 * going * (1 - bound)))
	rig.world.Hips, rig.pose.Hips = hips, CF(rig.parts.Hips.pivot):Inverse() * hips
	RIG.place(rig, "Spine", ANG(rad(flex + breath * 0.25), rad(turn * 1.5), rad(-sin(phase) * 1.3 * going * (1 - bound) - lean)))
	RIG.place(rig, "Chest", ANG(rad(flex * 0.5 - breath * 0.5 - K.bow * down * (1 - going)), rad(turn * 2), rad(-sin(phase) * 1.3 * going * (1 - bound) - lean)))

	-- neck and head
	local side, rise = 0, 0
	if input.look and (alarm or (input.angry and v < 15)) then
		local l = input.look :: Vector3
		side = math.clamp(math.deg(math.atan2(-l.X, -l.Z)), -105, 105)
		rise = math.clamp(math.deg(math.atan2(l.Y - K.eye, math.max(V3(l.X, 0, l.Z).Magnitude, 4))), -18, 12)
	elseif gaze == 0 and v < 1 and dead == 0 then side = (MM.chance(math.floor(st.t / 2.3) * 1.7 + st.seed) - 0.5) * 90
	end
	local face = S(rig, "face", side, if alarm then 13 else 3, dt)
	local nose = S(rig, "nose", rise * high, 10, dt)
	-- it eats: short pulls at the grass, in bursts, and the head wanders from tuft to tuft
	local eats = down * (1 - going) * (1 - ears)
	local burst = if MM.chance(math.floor(st.t / 1.6) + st.seed * 3) > 0.25 then 1 else 0
	local pull = S(rig, "pull", burst, 6, dt) * sin(st.t * 15) * eats
	local sway = S(rig, "sway", (MM.chance(math.floor(st.t / 1.1) * 2.3 + st.seed) - 0.5) * 34, 3.5, dt) * eats
	local gw, gr = going * (1 - run), run
	local function neck(i: number): number
		local a = K.graze[i] * down + K.high[i] * high + (K.walk[i] * gw + K.run[i] * gr) * (1 - down) * (1 - math.min(high, 1))
		if A then a = a * (1 - wrath) + A.neck[i] * wrath * (1 - math.max(wind, thrust)) + blow.neck[i] * wind + blow.strike[i] * thrust + blow.pull[i] * tug end
		return a * (1 - rest) + (if i == 3 then -12 else -16) * rest
	end
	-- the boar shoves: snout into the earth, ahead and up; the wolf, once it has bitten, tears its head from side to side
	local shove = if K.root then K.root * math.max(0, sin(st.t * 4.3)) ^ 2 * eats * burst else 0
	local hook = if blow then blow.roll * thrust * st.hand else 0
	local wring = if blow then blow.twist * land * st.hand else 0 -- the boar's head rips up and aside out of the shoulder
	local nod = (sin(phase * 2 + 0.9) * 2.6 * (1 - bound) + sin(phase + 0.5) * 6 * bound) * going
	RIG.place(rig, "Neck", ANG(rad(neck(1) + nod - tilt * 0.45 * going + pull * 1.1 - shove * 5), rad(face * 0.3 + sway * 0.35 - turn * 3 + wring * 0.5), rad(-7 * rest + hook * 0.3)))
	local longer = K.reach * down * (1 - going)
	RIG.place(rig, "Neck2", CF(st.along1 * longer) * ANG(rad(neck(2) - nod * 0.4 + pull * 0.8 + shove * 8), rad(face * 0.34 + sway * 0.3 + wring * 0.5), rad(hook * 0.3)))
	RIG.place(rig, "Head", CF(st.along2 * longer) * ANG(rad(neck(3) - nod * 0.6 - tilt * 0.45 * going + nose + pull * 1.5 + shove * 17), rad(face * 0.36 + sway * 0.3 + wring * 0.4), rad(face * 0.05 - 5 * rest + hook * 0.6)))
	local chew = math.max(0, sin(st.t * 11)) * (if gaze == 0 and not alarm and v < 1 then 0.8 else 0)
	RIG.place(rig, "Jaw", ANG(rad(-(chew * 7 + math.abs(pull) * 9 + run * 5 + 6 * rest + (if A then A.jaw * wrath * (1 - thrust) + blow.jaw[1] * math.max(wind * 0.7, air * (1 - MM.between(fly, 0.72, 0.95))) + blow.jaw[2] * thrust else 0))), 0, 0))
	for n, s in { L = 1, R = -1 } do
		-- at ease each ear listens where it likes; in alarm both point at what it heard; running they lie back
		local own = (MM.chance(math.floor(st.t / 0.9 + s) * 1.3 + s * 5 + st.seed) - 0.5) * 50 * (1 - ears) * (1 - run)
		local flick = now_(st, 2.6, 0.16, s) * 42 * calm
		local a = S(rig, "ear" .. n, own, 12, dt)
		RIG.place(rig, "Ear" .. n, ANG(rad((if K.ears then K.ears[1] * (1 - ears) * (1 - run) + K.ears[2] * run + 62 * rest else 38 * run + 16 * ears) + (if A then A.ears * wrath else 0)), rad(s * (-34 * ears + a + flick + 46 * run) * (if K.ears then K.ears[3] else 1)), rad(s * (-14 * ears + 22 * run + (if K.ears then -4 else 20) * rest + 9 * eats))))
	end
	local flag = S(rig, "flag", if run > 0.3 or (alarm and since > 0.3) then 1 else 0, 9, dt)
	local wag = now_(st, 2.1, 0.5, 9) * sin(st.t * 24) * 26 * calm * (1 - going)
	local trail = S(rig, "trail", K.flag * flag * (1 - rest) + tilt * 1.5, 9, dt)
	RIG.place(rig, "Tail", ANG(rad(if not rig.parts.Tail2 then K.flag * flag * (1 - rest) + tilt * 1.5 + K.lies * rest else trail - 14 * wrath + K.lies * rest), rad(wag + sin(phase) * 7 * going), 0))
	if rig.parts.Tail2 then -- the end comes after
		local way = RIG.swung(rig, "tip", wag + sin(phase) * 9 * going - turn * 9, 8, 0.5, dt)
		RIG.place(rig, "Tail2", ANG(rad(trail * 0.35 + flex * 0.8 - 12 * rest), rad(way), 0))
	end

	if K.bristle then -- only the tips of these locks hang on their own bones: pulled ahead and up, the hair stands
		local up = S(rig, "bristle", if dead > 0 then 0 else math.max(wrath, wind, thrust, high * 0.55), 9, dt)
		for _, n in { "BristleS", "BristleC", "BristleN" } do if rig.parts[n] then RIG.place(rig, n, CF(0, K.bristle[2] * up, -K.bristle[1] * up)) end end
	end

	-- legs: each hoof at its place, the joints between as they must
	local inv = (at * lift):Inverse()
	for _, name in ORDER do
		local f = st.feet[name]
		local top, mid, can, hoof = f.chain[1], f.chain[2], f.chain[3], f.chain[4]
		local foot = inv * (f.pos + V3(0, f.up, 0))
		if warn > 0.01 and name == "FR" then -- scrapes the ground: forward in the air, back through the earth
			local q = (st.t * 2.6) % 1
			st.scraped = q >= 0.45 and (st.q or 0) < 0.45 -- now the earth flies
			st.q = q
			foot += V3(0, 0.3 * math.max(0, sin(q / 0.45 * pi)) * (if q < 0.45 then 1 else 0), if q < 0.45 then mix(0.42, -0.5, MM.smooth(q / 0.45)) else mix(-0.5, 0.42, (q - 0.45) / 0.55)) * warn
		end
		if thrust > 0 or after > 0 then
			local u = if f.front then fore else after
			local home = sin(pi * math.clamp((if f.front then 1 - late else 1 - late - 0.25) * 1.5, 0, 1)) * (if u >= 1 then 1 else 0) -- the steps back
			foot += V3(0, blow.step * sin(pi * u) + 0.16 * home, -blow.ahead * u * late - blow.reach * sin(pi * u) * (if f.front then 1 else 0.35))
		end
		local seat = f.seat or rig.offsets[top]
		f.seat = seat
		local held = rig.world[rig.parts[top].parent]
		local root = held * seat
		local lag = math.atan2((foot - root).Z, root.Y - foot.Y) -- how far the leg leans back
		-- the lower leg trails as the hoof comes up: in front it folds under the knee, behind it swings through late
		local a = if f.front then -lag * 0.9 - rad(80) * f.fold * (0.6 + 0.4 * run) else -lag * 0.8 - rad(30) * f.early
		if K.hop and not f.front then a = math.min(a, math.max(0, f.pos.Y - at.Y) / f.shank.Magnitude * 0.9) end -- a long hind foot: its heel stays above the ground
		local way = ANG(a, 0, 0)
		if dead > 0 then -- the legs let go of the ground and lie with the body
			local k = MM.between(dead, 0.16, 0.8)
			local up = if name:sub(2, 2) == "L" then 1 else -1
			local lying = body * (f.home + (V3(-up * 0.12, 0.35 + 0.2 * up, (if f.front then 0.75 else K.rests or -0.45) + 0.35 * up) * K.long + V3(if up < 0 then -f.home.X * 1.25 else 0, f.up, 0)))
			foot = foot:Lerp(lying, k)
			way = way:Lerp(body.Rotation * ANG(rad(if f.front then 34 else -4), 0, 0), k)
		end
		if dead > 0 then foot = V3(foot.X, math.max(foot.Y, f.up), foot.Z) end
		local hock = foot + way * f.shank
		if dead > 0 then hock = V3(hock.X, math.max(hock.Y, 0.16), hock.Z) end
		-- a leg never stretches past itself: then the hoof comes up off the ground with it
		local limb = (rig.parts[mid].pivot - rig.parts[top].pivot).Magnitude + (rig.parts[can].pivot - rig.parts[mid].pivot).Magnitude
		local away = hock - root
		local far, near = limb * 0.985, limb * K.fold -- and it folds only so far, softly
		local len = away.Magnitude
		if len < near * 1.5 then len = near + near * 0.5 * math.exp((len - near * 1.5) / (near * 0.5)) end
		-- the shoulder blade glides under the skin (behind, the hip gives a little): that is where a long step comes from
		local unit, more = away.Unit, math.max(0, len - far * 0.96)
		local glide = held:VectorToObjectSpace(unit * (more / (1 + more / (if f.front then 0.5 else 0.3))))
		rig.offsets[top], rig.seated[top] = seat + glide, CF(seat + glide)
		root = held * (seat + glide)
		hock = root + unit * math.min(len - glide.Magnitude, far)
		RIG.hold(rig, { top, mid, can }, 1, 2, 3, hock, way, if dead > 0 and name == "HL" then (K.knee or 0) * MM.between(dead, 0.16, 0.8) else 0, if f.front then ELBOW else KNEE)
		rig.pose[top] = CF(glide) * rig.pose[top]
		RIG.stand(rig, hoof, if dead > 0 then way * ANG(rad(-26) * rest, 0, 0) else ANG(a * f.fold - rad(38) * f.early, 0, 0))
	end
	return rig.pose, lift
end

return M
