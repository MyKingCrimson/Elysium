--!strict
-- Purpose: the whole body in the water: treading, breaststroke, crawl, dolphin kick, glide, sinking, rolled by a wave, hauling out.
-- Dependencies: none. The root itself is tilted by DiveClient; these angles are the body's own (degrees, WeaponAnims order).
-- Public: new(), update(state, dt, input) -> pose { [joint] = { x, y, z } }. The table is reused every frame.

export type Input = {
	mode: string, phase: number, speed: number, -- DiveMove's state
	turn: number, -- how hard the body is turning, -1..1
	given: { [string]: Angles }?, -- somebody else's pose, taken as it is and only eased in: WaterEdge's climb and flat dive
	strain: number, -- 0 calm, 1 out of breath
	blow: number?, -- fighting: seconds since this blow began to cut, negative while it winds up (without it the legs only answer the first one)
	armed: boolean?, stone: boolean?,
	lift: number?, -- mode take: 0 both hands at the find, 1 it is held up before the face
}
export type Angles = { number }
export type State = { pose: { [string]: Angles }, want: { [string]: Angles }, time: number, seed: number, mode: string, since: number, phase: number, half: number }

local SwimPose = {}
local TAU = math.pi * 2
local JOINTS = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }

function SwimPose.new(): State
	local pose, want = {}, {}
	for _, j in JOINTS do
		pose[j], want[j] = { 0, 0, 0 }, { 0, 0, 0 }
	end
	return { pose = pose, want = want, time = 0, seed = math.random() * 40, mode = "", since = 0, phase = 0, half = 0 }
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

-- No two sides of a body do quite the same: the left hand a breath behind the right, and which of them leads drifts from stroke to stroke.
local function uneven(t: number): number
	return 0.014 + 0.012 * math.sin(t * 0.61)
end

-- Breaststroke. Glide long, pull wide, hands under the chin, shoot forward as the legs snap shut.
local ARM_X = { { 0, 176 }, { 0.3, 174 }, { 0.44, 150 }, { 0.58, 84 }, { 0.68, 58 }, { 0.8, 104 }, { 0.92, 168 } }
local ARM_Z = { { 0, -4 }, { 0.3, -2 }, { 0.44, 42 }, { 0.58, 58 }, { 0.68, 12 }, { 0.8, -8 }, { 0.92, -6 } }
local ELBOW = { { 0, 4 }, { 0.3, 6 }, { 0.44, 24 }, { 0.58, 74 }, { 0.68, 124 }, { 0.8, 96 }, { 0.92, 18 } }
local HIP_X = { { 0, -6 }, { 0.5, -8 }, { 0.68, 38 }, { 0.78, 50 }, { 0.88, 18 }, { 0.96, -4 } }
local HIP_Z = { { 0, 2 }, { 0.5, 4 }, { 0.68, 20 }, { 0.78, 34 }, { 0.88, 36 }, { 0.96, 6 } }
local KNEE = { { 0, -5 }, { 0.5, -8 }, { 0.68, -98 }, { 0.78, -112 }, { 0.88, -34 }, { 0.96, -4 } }
local FOOT = { { 0, -52 }, { 0.5, -44 }, { 0.7, 4 }, { 0.82, 18 }, { 0.92, -30 } }

local function breast(w: { [string]: Angles }, u: number, t: number)
	local lift = cycle({ { 0, 0 }, { 0.36, 0 }, { 0.6, 1 }, { 0.72, 0.8 }, { 0.9, 0 } }, u)
	local late = uneven(t)
	set(w, "R", -5 * lift + 5 * cycle({ { 0, 0.4 }, { 0.3, 0 }, { 0.8, 0 }, { 0.92, 1 } }, u), 2 * math.sin(t * 0.8), 2.5 * math.sin(t * 0.53))
	set(w, "W", 10 + lift * 19, 3 * math.sin(t * 0.53), 0)
	set(w, "N", 32 + lift * 13, 5 * math.sin(t * 0.41), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local v = u - (i - 1) * late
		set(w, side .. "S", cycle(ARM_X, v), 0, s * cycle(ARM_Z, v))
		set(w, side .. "E", cycle(ELBOW, v), 0, 0)
		set(w, side .. "W", 6 + 10 * lift, 0, 0)
		local q = v - 0.01 * i
		set(w, side .. "H", cycle(HIP_X, q), 0, s * cycle(HIP_Z, q))
		set(w, side .. "K", cycle(KNEE, q), 0, 0)
		set(w, side .. "A", cycle(FOOT, q - 0.015), 0, 0)
	end
end

-- Under water nobody has to come up for the head: both hands pull all the way down to the thighs, the body slides on with the arms at its sides,
-- then the hands creep up along the belly and shoot forward as the legs snap shut. Two pushes, two long slides (it lasts two beats of DiveMove), and a wave through the back after each.
local LONG_X = { { 0, 178 }, { 0.2, 176 }, { 0.3, 148 }, { 0.39, 96 }, { 0.47, 46 }, { 0.55, 6 }, { 0.68, 0 }, { 0.78, 34 }, { 0.86, 112 }, { 0.95, 174 } }
local LONG_Z = { { 0, -4 }, { 0.2, -2 }, { 0.3, 38 }, { 0.39, 54 }, { 0.47, 30 }, { 0.55, 8 }, { 0.68, 9 }, { 0.78, -2 }, { 0.86, -9 }, { 0.95, -5 } }
local LONG_E = { { 0, 3 }, { 0.2, 6 }, { 0.3, 26 }, { 0.39, 78 }, { 0.47, 62 }, { 0.55, 12 }, { 0.68, 8 }, { 0.78, 108 }, { 0.86, 104 }, { 0.95, 12 } }
local LONG_HIP = { { 0, -7 }, { 0.2, -2 }, { 0.42, -12 }, { 0.54, 13 }, { 0.64, -6 }, { 0.8, 62 }, { 0.87, 40 }, { 0.94, -9 } }
local LONG_OUT = { { 0, 1 }, { 0.64, 3 }, { 0.79, 36 }, { 0.87, 54 }, { 0.945, 1 } } -- the knees open, the feet are thrown wide, then both snap together
local LONG_KNEE = { { 0, -5 }, { 0.2, -10 }, { 0.4, -14 }, { 0.5, -40 }, { 0.6, -6 }, { 0.68, -24 }, { 0.8, -128 }, { 0.87, -36 }, { 0.94, -14 }, { 0.98, -3 } }
local LONG_FOOT = { { 0, -56 }, { 0.5, -34 }, { 0.6, -58 }, { 0.72, -20 }, { 0.8, 22 }, { 0.92, 16 }, { 0.985, -62 } } -- the feet push until the legs are shut, then flick out last
local HIPS = { { 0, 9 }, { 0.18, -2 }, { 0.38, -14 }, { 0.54, 11 }, { 0.68, -3 }, { 0.82, -12 }, { 0.93, 15 } }
local CHEST = { { 0.02, -7 }, { 0.2, 2 }, { 0.36, 9 }, { 0.5, 2 }, { 0.6, -5 }, { 0.72, 5 }, { 0.84, 7 }, { 0.95, -6 } }
local HEAD = { { 0.02, 9 }, { 0.2, 15 }, { 0.38, 31 }, { 0.55, 20 }, { 0.7, 24 }, { 0.86, 26 }, { 0.96, 6 } }

local function long(w: { [string]: Angles }, u: number, t: number)
	local late, sway = uneven(t), math.sin(t * 0.47)
	set(w, "R", cycle(HIPS, u), 3 * math.sin(t * 0.7), 2.5 * sway)
	set(w, "W", cycle(CHEST, u), 4 * sway, 0)
	set(w, "N", cycle(HEAD, u), 7 * math.sin(t * 0.39), 0)
	for i, side in { "R", "L" } do
		local s = if i == 1 then 1 else -1
		local v = u - (i - 1) * late
		set(w, side .. "S", cycle(LONG_X, v) + (if i == 1 then 0 else 3 * sway), 0, s * cycle(LONG_Z, v))
		set(w, side .. "E", cycle(LONG_E, v), 0, 0)
		set(w, side .. "W", 14 * cycle({ { 0.24, 0 }, { 0.4, 1 }, { 0.56, -1 }, { 0.72, 0 } }, v), 0, 0)
		local q = u - (2 - i) * late -- the legs start with the other side
		set(w, side .. "H", cycle(LONG_HIP, q), 0, s * cycle(LONG_OUT, q))
		set(w, side .. "K", cycle(LONG_KNEE, q), 0, 0)
		set(w, side .. "A", cycle(LONG_FOOT, q), 0, 0)
	end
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
		set(w, side .. "H", most * math.sin(a) - 7, 0, if i == 1 then 3 else -3) -- (a little back: the feet stay near the surface behind the lower hips)
		set(w, side .. "K", -8 - most * 0.9 * (1 + math.sin(a - 1.1)) * 0.5, 0, 0)
		set(w, side .. "A", -42 + 12 * math.sin(a - 1.6), 0, 0)
	end
end

-- Dolphin: a wave runs from the hands through chest and hips to the feet, each a breath later than the last.
local function dolphin(w: { [string]: Angles }, u: number, t: number)
	local a = u * TAU * 2
	local own = math.sin(t * 0.9)
	set(w, "R", 27 * math.sin(a), 3 * own, 0)
	set(w, "W", -38 * math.sin(a + 0.8), -3 * own, 0)
	set(w, "N", 18 + 20 * math.sin(a + 0.4), 0, 0)
	for i, side in { "R", "L" } do
		local s, late = (if i == 1 then 1 else -1), (i - 1) * 0.16
		set(w, side .. "S", 172 + 20 * math.sin(a + 1.6 - late), 0, -5 * s)
		set(w, side .. "E", 9 + 8 * math.sin(a + 0.8 - late), 0, 0)
		set(w, side .. "W", 16 * math.sin(a + 1 - late), 0, 0)
		set(w, side .. "H", 12 + 46 * math.sin(a - 0.8 - late), 0, 2.5 * s)
		set(w, side .. "K", -44 - 42 * math.sin(a - 1.9 - late), 0, 0)
		set(w, side .. "A", -42 + 26 * math.sin(a - 2.5 - late), 0, 0)
	end
end

local function tread(w: { [string]: Angles }, u: number, t: number, strain: number)
	local a = u * TAU
	local hands = 1 + strain * 0.5
	-- the hips turn with the legs, the chest against them, the head stays with what it looks at
	local twist = math.sin(a - 0.4)
	set(w, "R", -7 + 3 * math.sin(a * 2), 7 * twist, 3.5 * math.sin(t * 0.9) + 2 * math.cos(a))
	set(w, "W", 4 - 3 * math.sin(a * 2 - 0.7), -10 * twist + 5 * math.sin(t * 0.7), -2 * math.cos(a))
	set(w, "N", 9 + strain * 14, 3 * twist + 12 * math.sin(t * 0.43), 0)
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

local LEAN = 24 -- degrees the load pulls the body over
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
		pair(w, "A", -40, 0, 0)
	else -- the load hangs from the right hand and drags that side down: the body lies crooked over it, the left arm hauls at the water, the legs kick hard and get nowhere
		local a = t * 3
		local haul = math.sin(a + 0.5 * math.sin(a)) -- up slowly with a hanging hand, down quicker with a flat one
		local lag, jerk = math.sin(a - 0.9), math.sin(a - 0.5)
		set(w, "R", 10 + 7 * jerk, 12 + 8 * lag, -LEAN - 6 * jerk)
		set(w, "W", 13 - 9 * haul, -16 - 9 * lag, -13 + 9 * haul)
		set(w, "N", -20 + 7 * lag, 20 + 7 * math.sin(a * 0.5), 14 + 5 * haul)
		set(w, "RS", 14 + 6 * lag, 0, 6 + LEAN * 0.8 + 4 * jerk) -- straight down, whatever the body does
		set(w, "RE", 5 + 3 * jerk, 0, 0)
		set(w, "RW", 0, 0, 0)
		set(w, "LS", 106 + 58 * haul, 0, -46 - 22 * math.sin(a - 0.5))
		set(w, "LE", 38 - 32 * lag, 0, 0)
		set(w, "LW", -30 * lag, 0, 0)
		for i, side in { "R", "L" } do
			local s, b = (if i == 1 then 1 else -1), a + (i - 1) * math.pi
			set(w, side .. "H", 34 + 38 * math.sin(b), 0, s * (8 + 5 * math.cos(b)))
			set(w, side .. "K", -58 - 38 * math.sin(b - 0.9), 0, 0)
			set(w, side .. "A", -26 + 24 * math.sin(b - 1.5), 0, 0)
		end
	end
end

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

-- A blow under water: there is no ground to push from, so the legs give the push. They draw up while the weapon winds up, snap apart as it goes, and
-- drift back until the next. Arms and chest are the weapon's (CombatClient). blow: see Input.
local DRAW, SNAP, BACK, LEAD = 0.3, 0.16, 0.7, 0.07 -- seconds; LEAD = the legs go before the blade
local function fight(w: { [string]: Angles }, t: number, blow: number)
	local since = blow + LEAD
	local drawn = smooth((since + DRAW) / DRAW)
	local out = smooth(since / SNAP)
	local rest = smooth((since - SNAP) / BACK)
	set(w, "R", -6 * drawn + 15 * out - 9 * rest, 0, 0)
	set(w, "W", 0, 0, 0)
	set(w, "N", 0, 0, 0)
	pair(w, "S", 30, 0, 16)
	pair(w, "E", 40, 0, 0)
	pair(w, "W", 0, 0, 0)
	for i, side in { "R", "L" } do
		local s, own = (if i == 1 then 1 else -1), math.sin(t * 2.6 + i * math.pi)
		-- hip and knee: hanging, drawn up, snapped apart (the one behind goes back, the one ahead forward), drifting
		local h0, h1, h2, h3 = table.unpack(if i == 1 then { 6, 28, -30, -6 } else { 22, 74, 30, 40 })
		local k0, k1, k2, k3 = table.unpack(if i == 1 then { -30, -92, -14, -34 } else { -44, -108, -30, -60 })
		set(w, side .. "H", h0 + (h1 - h0) * drawn + (h2 - h1) * out + (h3 - h2) * rest + 7 * own * rest, 0, s * (9 + 5 * drawn))
		set(w, side .. "K", k0 + (k1 - k0) * drawn + (k2 - k1) * out + (k3 - k2) * rest - 9 * math.sin(t * 2.6 + i * math.pi - 1) * rest, 0, 0)
		set(w, side .. "A", -30 + 24 * drawn - 40 * out + 16 * rest, 0, 0)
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

-- how quickly the body goes over into each way of moving
local EASE = { tread = 7, breast = 12, crawl = 20, under = 12, strong = 14, glide = 4.5, sink = 4.5, tumble = 13, leap = 9, edge = 22, take = 7, fight = 20 }

function SwimPose.update(s: State, dt: number, input: Input): { [string]: Angles }
	s.time += dt
	local w, t, u = s.want, s.time + s.seed, input.phase
	local mode = if input.given then "edge" else input.mode
	if mode ~= s.mode then
		s.mode, s.since = mode, 0
	end
	s.since += dt
	if input.phase < s.phase - 0.5 then
		s.half = 0.5 - s.half
	end
	s.phase = input.phase
	if input.given then
		for _, j in JOINTS do
			local g = input.given[j]
			set(w, j, g[1], g[2], g[3])
		end
	elseif mode == "tread" then
		tread(w, u, t, input.strain)
	elseif mode == "breast" then
		breast(w, u, t)
	elseif mode == "crawl" then
		crawlArm(w, "R", u)
		crawlArm(w, "L", u + 0.5)
		flutter(w, u, 12)
		local roll = math.sin(u * TAU + 0.5)
		set(w, "R", 0, 24 * roll, 3 * math.cos(u * TAU + 0.5))
		set(w, "W", 7, 12 * math.sin(u * TAU + 0.9), -4 * math.cos(u * TAU + 0.5)) -- (the shoulders lead the hips)
		-- the face turns out to breathe every other stroke of the right arm
		local breath = math.max(0, math.sin(u * TAU - 2.4)) ^ 2
		set(w, "N", 22, -30 * roll - 34 * breath, 0)
	elseif mode == "under" then
		long(w, s.half + u / 2, t) -- DiveMove pushes once a beat: first the arms' push, then the legs'
	elseif mode == "strong" then
		dolphin(w, u, t)
	elseif mode == "sink" then
		sink(w, t, input.stone == true)
	elseif mode == "take" then
		take(w, t, input.lift or 0)
	elseif mode == "fight" then
		fight(w, t, input.blow or s.since - DRAW)
	elseif mode == "tumble" then
		tumble(w, t)
	else
		glide(w, t, input.speed)
	end
	if mode ~= "edge" and mode ~= "tumble" and mode ~= "fight" then
		-- the body bends into a turn, chest and hips after the head
		local bend = input.turn
		w.W[2] += bend * 20
		w.W[3] -= bend * 12
		w.N[2] += bend * 24
		if mode == "under" or mode == "strong" or mode == "glide" then -- both hands steer into it, the legs swing out behind
			w.R[2] -= bend * 7
			w.R[3] += bend * 6
			for _, side in { "R", "L" } do
				w[side .. "S"][3] -= bend * 13
				w[side .. "H"][3] += bend * 11
			end
		end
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
