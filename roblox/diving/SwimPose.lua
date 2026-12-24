--!strict
-- Purpose: the whole body in the water: treading, breaststroke, crawl, dolphin kick, glide, sinking, rolled by a wave, hauling out.
-- Dependencies: none. The root itself is tilted by DiveClient; these angles are the body's own (degrees, WeaponAnims order).
-- Public: new(), update(state, dt, input) -> pose { [joint] = { x, y, z } }. The table is reused every frame.

export type Input = {
	mode: string, phase: number, speed: number, -- DiveMove's state
	turn: number, -- how hard the body is turning, -1..1
	climb: number?, -- 0..1 through hauling out, else nil
	strain: number, -- 0 calm, 1 out of breath
	armed: boolean?, stone: boolean?,
	lift: number?, -- mode take: 0 both hands at the find, 1 it is held up before the face
}
export type Angles = { number }
export type State = { pose: { [string]: Angles }, want: { [string]: Angles }, time: number, seed: number, mode: string, since: number }

local SwimPose = {}
local TAU = math.pi * 2
local JOINTS = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }

function SwimPose.new(): State
	local pose, want = {}, {}
	for _, j in JOINTS do
		pose[j], want[j] = { 0, 0, 0 }, { 0, 0, 0 }
	end
	return { pose = pose, want = want, time = 0, seed = math.random() * 40, mode = "", since = 0 }
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Reads a row of keys { time, value } on a closed cycle, eased between them.
local function cycle(keys: { Angles }, u: number): number
	u %= 1
	local n = #keys
	for i = 1, n do
		local a = keys[i]
		local b = keys[i % n + 1]
		local to = if i == n then b[1] + 1 else b[1]
		local at = if i == n and u < keys[1][1] then u + 1 else u
		if at >= a[1] and at <= to then
			return a[2] + (b[2] - a[2]) * smooth((at - a[1]) / math.max(1e-4, to - a[1]))
		end
	end
	return keys[n][2]
end

local function set(w: { [string]: Angles }, j: string, x: number, y: number, z: number)
	local a = w[j]
	a[1], a[2], a[3] = x, y, z
end

-- both sides alike; the left mirrors turn and spread
local function pair(w: { [string]: Angles }, j: string, x: number, y: number, z: number)
	set(w, "R" .. j, x, y, z)
	set(w, "L" .. j, x, -y, -z)
end

-- Breaststroke. Glide long, pull wide, hands under the chin, shoot forward as the legs snap shut.
local ARM_X = { { 0, 176 }, { 0.3, 174 }, { 0.44, 150 }, { 0.58, 84 }, { 0.68, 58 }, { 0.8, 104 }, { 0.92, 168 } }
local ARM_Z = { { 0, -4 }, { 0.3, -2 }, { 0.44, 42 }, { 0.58, 58 }, { 0.68, 12 }, { 0.8, -8 }, { 0.92, -6 } }
local ELBOW = { { 0, 4 }, { 0.3, 6 }, { 0.44, 24 }, { 0.58, 74 }, { 0.68, 124 }, { 0.8, 96 }, { 0.92, 18 } }
local HIP_X = { { 0, -6 }, { 0.5, -8 }, { 0.68, 38 }, { 0.78, 50 }, { 0.88, 18 }, { 0.96, -4 } }
local HIP_Z = { { 0, 2 }, { 0.5, 4 }, { 0.68, 20 }, { 0.78, 34 }, { 0.88, 36 }, { 0.96, 6 } }
local KNEE = { { 0, -5 }, { 0.5, -8 }, { 0.68, -98 }, { 0.78, -112 }, { 0.88, -34 }, { 0.96, -4 } }
local FOOT = { { 0, -52 }, { 0.5, -44 }, { 0.7, 4 }, { 0.82, 18 }, { 0.92, -30 } }

local function breast(w: { [string]: Angles }, u: number, top: boolean, big: number)
	local lift = cycle({ { 0, 0 }, { 0.36, 0 }, { 0.6, 1 }, { 0.72, 0.8 }, { 0.9, 0 } }, u)
	set(w, "R", 0, 0, 0)
	set(w, "W", (if top then 10 else 3) + lift * (if top then 17 else 7), 0, 0)
	set(w, "N", (if top then 34 else 20) + lift * 14, 0, 0)
	pair(w, "S", cycle(ARM_X, u) * (0.9 + 0.1 * big), 0, cycle(ARM_Z, u) * big)
	pair(w, "E", cycle(ELBOW, u), 0, 0)
	pair(w, "W", 6, 0, 0)
	pair(w, "H", cycle(HIP_X, u) * big, 0, cycle(HIP_Z, u) * big)
	pair(w, "K", cycle(KNEE, u) * big, 0, 0)
	pair(w, "A", cycle(FOOT, u), 0, 0)
end

-- Front crawl: one arm pulls under the body while the other comes over the water, the chest rolls with them.
local function crawlArm(w: { [string]: Angles }, side: string, u: number)
	u %= 1
	-- 0 the hand enters ahead, 0.55 it leaves at the hip, then over the water, elbow high
	local pull = u < 0.55
	local k = if pull then smooth(u / 0.55) else smooth((u - 0.55) / 0.45)
	local x = if pull then 176 - 196 * k else -20 - 164 * k
	local arch = math.sin(math.pi * k)
	local out = if pull then 6 + 10 * arch else 12 + 30 * arch
	local bend = if pull then 8 + 52 * arch else 14 + 84 * arch
	local s = if side == "R" then 1 else -1
	set(w, side .. "S", x, 0, out * s)
	set(w, side .. "E", bend, 0, 0)
	set(w, side .. "W", if pull then 4 else 14 * arch, 0, 0)
end

local function flutter(w: { [string]: Angles }, u: number, most: number)
	for i, side in { "R", "L" } do
		local a = u * TAU * 3 + (i - 1) * math.pi
		set(w, side .. "H", most * math.sin(a), 0, if i == 1 then 3 else -3)
		set(w, side .. "K", -8 - most * 0.9 * (1 + math.sin(a - 1.1)) * 0.5, 0, 0)
		set(w, side .. "A", -42 + 12 * math.sin(a - 1.6), 0, 0)
	end
end

-- Dolphin: a wave runs from the hands through chest and hips to the feet, each a breath later than the last.
local function dolphin(w: { [string]: Angles }, u: number, big: number)
	local a = u * TAU * 2
	set(w, "R", 9 * big * math.sin(a), 0, 0)
	set(w, "W", -13 * big * math.sin(a + 0.9), 0, 0)
	set(w, "N", 16 + 7 * big * math.sin(a + 0.6), 0, 0)
	pair(w, "S", 177 + 5 * big * math.sin(a + 1.4), 0, -5)
	pair(w, "E", 5, 0, 0)
	pair(w, "W", 6 * math.sin(a + 1), 0, 0)
	pair(w, "H", 6 + 24 * big * math.sin(a - 0.8), 0, 2)
	pair(w, "K", -20 * big - 24 * big * math.sin(a - 1.9), 0, 0)
	pair(w, "A", -48 + 14 * math.sin(a - 2.4), 0, 0)
end

local function tread(w: { [string]: Angles }, u: number, t: number, strain: number)
	local a = u * TAU
	local hands = 1 + strain * 0.5
	set(w, "R", -7 + 2 * math.sin(a), 0, 2.5 * math.sin(t * 0.9))
	set(w, "W", 4, 5 * math.sin(t * 0.7), 0)
	set(w, "N", 9 + strain * 14, 10 * math.sin(t * 0.43), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		-- the hands draw flat eights just under the surface, a little out of step with each other
		set(w, side .. "S", 46 + 10 * math.sin(a * 2 + i), 0, s * (46 + 24 * hands * math.sin(a + i * 0.35)))
		set(w, side .. "E", 48 - 20 * math.sin(a + i * 0.35 + 0.5), 0, 0)
		set(w, side .. "W", 0, 0, s * 22 * math.cos(a + i * 0.35))
		-- eggbeater: one leg round while the other opens
		local b = a + (i - 1) * math.pi
		set(w, side .. "H", 42 + 20 * math.sin(b), 0, s * (20 + 13 * math.cos(b)))
		set(w, side .. "K", -72 - 32 * math.sin(b - 0.9), 0, 0)
		set(w, side .. "A", -18 + 22 * math.sin(b - 1.4), 0, 0)
	end
end

-- Hanging in the water, or sliding on after a stroke.
local function glide(w: { [string]: Angles }, t: number, speed: number)
	local k = math.clamp(speed / 10, 0, 1) -- fast: stretched out; slow: loose
	local breathe = math.sin(t * 1.1)
	local wave = math.sin(t * 1.9)
	set(w, "R", -4 * (1 - k), 0, 1.5 * wave * (1 - k))
	set(w, "W", 5 + 2 * breathe, 0, 0)
	set(w, "N", 8 + 14 * k + 2 * breathe, 8 * math.sin(t * 0.37) * (1 - k), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local own = math.sin(t * 1.3 + i * 1.7)
		set(w, side .. "S", 40 + (158 - 40) * k + 7 * own * (1 - k), 0, s * (44 - 36 * k + 6 * own * (1 - k)))
		set(w, side .. "E", 34 - 24 * k + 8 * own * (1 - k), 0, 0)
		set(w, side .. "W", -8 * own * (1 - k), 0, 0)
		set(w, side .. "H", (16 + 8 * i) * (1 - k) - 5 * k + 5 * own, 0, s * 7)
		set(w, side .. "K", -(38 + 8 * own) * (1 - k) - 9 - 6 * own * k, 0, 0)
		set(w, side .. "A", -34 - 10 * k, 0, 0)
	end
end

local function sink(w: { [string]: Angles }, t: number, stone: boolean)
	local own = math.sin(t * 1.4)
	set(w, "R", 0, 0, 2 * own)
	set(w, "W", if stone then -4 else 4, 0, 0)
	set(w, "N", if stone then 24 else -10, 0, 0)
	if stone then -- arms round the stone, legs trailing above
		pair(w, "S", 112, 0, -8)
		pair(w, "E", 62, 0, 0)
		pair(w, "W", 0, 0, 0)
		pair(w, "H", -6 + 5 * own, 0, 3)
		pair(w, "K", -12 - 6 * own, 0, 0)
	else -- pulled down by the weight, arms lifted by the water
		pair(w, "S", 96 + 8 * own, 0, 48)
		pair(w, "E", 30 - 6 * own, 0, 0)
		pair(w, "W", -14, 0, 0)
		pair(w, "H", 12 + 5 * own, 0, 8)
		pair(w, "K", -26 - 6 * own, 0, 0)
	end
	pair(w, "A", -40, 0, 0)
end

-- Both hands at a find: the left holds on to the rim, the right goes in, closes, and brings it up before the eyes. The legs tread slowly behind.
local function take(w: { [string]: Angles }, t: number, lift: number)
	local k = smooth(lift)
	local feel = math.sin(t * 2.3) * (1 - k)
	set(w, "R", 0, 0, 0)
	set(w, "W", -6, 16 - 10 * k, 0)
	set(w, "N", 10 - 8 * k, -10 + 10 * k, 0)
	set(w, "RS", 104 - 14 * k + 4 * feel, 0, -10)
	set(w, "RE", 4 + 34 * k - 4 * feel, 0, 0)
	set(w, "RW", 8, 0, 8 * feel)
	set(w, "LS", 88 - 40 * k, 0, -8 - 14 * k)
	set(w, "LE", 20, 0, 0)
	set(w, "LW", -16, 0, 0)
	for i, side in { "R", "L" } do
		local own = math.sin(t * 1.7 + i * 2.6)
		set(w, side .. "H", 4 + 11 * own, 0, if i == 1 then 9 else -9)
		set(w, side .. "K", -30 - 14 * math.sin(t * 1.7 + i * 2.6 - 1), 0, 0)
		set(w, side .. "A", -40, 0, 0)
	end
end

-- A blow under water: the legs hold the body against it, one drawn up, one stretched back; arms and chest are the weapon's (CombatClient).
local function fight(w: { [string]: Angles }, t: number)
	set(w, "R", 0, 0, 0)
	set(w, "W", 0, 0, 0)
	set(w, "N", 0, 0, 0)
	pair(w, "S", 30, 0, 16)
	pair(w, "E", 40, 0, 0)
	pair(w, "W", 0, 0, 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local own = math.sin(t * 4.2 + i * math.pi)
		set(w, side .. "H", (if i == 1 then -8 else 46) + 13 * own, 0, s * 13)
		set(w, side .. "K", (if i == 1 then -34 else -66) - 15 * math.sin(t * 4.2 + i * math.pi - 1), 0, 0)
		set(w, side .. "A", -30 + 8 * own, 0, 0)
	end
end

local function tumble(w: { [string]: Angles }, t: number)
	set(w, "R", 0, 0, 0)
	set(w, "W", -26, 14 * math.sin(t * 7), 0)
	set(w, "N", -18, 0, 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local f = math.sin(t * 9 + i * 2.1)
		set(w, side .. "S", 74 + 46 * f, 0, s * (38 + 26 * f))
		set(w, side .. "E", 66 - 28 * f, 0, 0)
		set(w, side .. "W", 0, 0, 0)
		set(w, side .. "H", 58 + 26 * math.sin(t * 8 + i * 2.6), 0, s * 10)
		set(w, side .. "K", -84 + 24 * f, 0, 0)
		set(w, side .. "A", -20, 0, 0)
	end
end

-- Hands on the edge, the chest over it, one knee up, stand.
local CLIMB = {
	S = { { 0, 158 }, { 0.3, 118 }, { 0.6, 34 }, { 0.85, 14 }, { 1, 0 } }, E = { { 0, 12 }, { 0.3, 74 }, { 0.6, 30 }, { 1, 8 } },
	W = { { 0, 8 }, { 0.35, -14 }, { 0.65, -36 }, { 1, 0 } }, N = { { 0, 34 }, { 0.5, 22 }, { 1, 0 } },
	RH = { { 0, 0 }, { 0.35, 24 }, { 0.6, 96 }, { 0.82, 60 }, { 1, 0 } }, RK = { { 0, -14 }, { 0.35, -46 }, { 0.6, -108 }, { 0.82, -64 }, { 1, 0 } },
	LH = { { 0, -4 }, { 0.5, 6 }, { 0.75, 34 }, { 1, 0 } }, LK = { { 0, -18 }, { 0.5, -30 }, { 0.75, -62 }, { 1, 0 } },
}
local function track(keys: { Angles }, u: number): number
	for i = 1, #keys - 1 do
		if u <= keys[i + 1][1] then
			return keys[i][2] + (keys[i + 1][2] - keys[i][2]) * smooth((u - keys[i][1]) / (keys[i + 1][1] - keys[i][1]))
		end
	end
	return keys[#keys][2]
end
local function climb(w: { [string]: Angles }, u: number)
	set(w, "R", 0, 0, 0)
	set(w, "W", track(CLIMB.W, u), 0, 0)
	set(w, "N", track(CLIMB.N, u), 0, 0)
	pair(w, "S", track(CLIMB.S, u), 0, 10)
	pair(w, "E", track(CLIMB.E, u), 0, 0)
	pair(w, "W", 0, 0, 0)
	set(w, "RH", track(CLIMB.RH, u), 0, 6)
	set(w, "RK", track(CLIMB.RK, u), 0, 0)
	set(w, "LH", track(CLIMB.LH, u), 0, -5)
	set(w, "LK", track(CLIMB.LK, u), 0, 0)
	pair(w, "A", -10, 0, 0)
end

-- how quickly the body goes over into each way of moving
local EASE = { tread = 7, breast = 12, crawl = 20, under = 12, strong = 14, glide = 4.5, sink = 4.5, tumble = 13, leap = 9, climb = 22, take = 7, fight = 13 }

function SwimPose.update(s: State, dt: number, input: Input): { [string]: Angles }
	s.time += dt
	local w, t, u = s.want, s.time + s.seed, input.phase
	local mode = if input.climb then "climb" else input.mode
	if mode ~= s.mode then
		s.mode, s.since = mode, 0
	end
	s.since += dt
	if mode == "climb" then
		climb(w, input.climb :: number)
	elseif mode == "tread" then
		tread(w, u, t, input.strain)
	elseif mode == "breast" then
		breast(w, u, true, 1)
	elseif mode == "crawl" then
		crawlArm(w, "R", u)
		crawlArm(w, "L", u + 0.5)
		flutter(w, u, 19)
		local roll = math.sin(u * TAU + 0.5)
		set(w, "R", 0, 20 * roll, 0)
		set(w, "W", 7, 9 * roll, 0)
		-- the face turns out to breathe every other stroke of the right arm
		local breath = math.max(0, math.sin(u * TAU - 2.4)) ^ 2
		set(w, "N", 22, -20 * roll - 34 * breath, 0)
	elseif mode == "under" then
		breast(w, u, false, 1)
	elseif mode == "strong" then
		dolphin(w, u, 1)
	elseif mode == "sink" then
		sink(w, t, input.stone == true)
	elseif mode == "take" then
		take(w, t, input.lift or 0)
	elseif mode == "fight" then
		fight(w, t)
	elseif mode == "tumble" then
		tumble(w, t)
	else
		glide(w, t, input.speed)
	end
	if mode ~= "climb" and mode ~= "tumble" and mode ~= "fight" then
		-- the body bends into a turn, chest and hips after the head
		w.W[2] += input.turn * 16
		w.W[3] -= input.turn * 9
		w.N[2] += input.turn * 20
		if input.strain > 0 then -- no air left: shoulders up, jerks through the chest
			local jerk = math.max(0, math.sin(t * 7.3)) ^ 6 * input.strain
			w.W[1] -= 12 * jerk
			w.N[1] -= 10 * jerk
			w.RE[1] += 14 * jerk
			w.LE[1] += 14 * jerk
		end
	end
	-- the crawl's arm goes round past the shoulder: take the short way, or it would swing back through the body
	local k = 1 - math.exp(-(EASE :: { [string]: number })[mode] * dt * math.min(1, 0.35 + s.since * 1.6))
	for _, j in JOINTS do
		local p, a = s.pose[j], w[j]
		for i = 1, 3 do
			local d = (a[i] - p[i] + 180) % 360 - 180
			p[i] = p[i] + d * k
		end
	end
	return s.pose
end

return SwimPose
