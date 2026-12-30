--!strict
-- Purpose: how a body goes from water to ground and back: hauling out over an edge, the first steps out of the crawl, wading, the flat dive. Pure maths, no instances.
-- Dependencies: none. DiveClient moves the root by it and plants hands and feet with WeaponAnims.armTo / legTo; Locomotion reads `Wade`.
-- Public: WaterEdge.climb(from, lip, yaw, stand, pitch) -> Climb; .step(c, dt, run) -> Shape; .seconds(rise) -> number;
--   .wade(depth, cost?) -> Wade; .flat(t, down) -> (weight, pitch); .FLAT, .stand(t) -> (lying, fade); .CFG

local WaterEdge = {}

WaterEdge.CFG = {
	Low = 2.4, -- an edge no higher than this over the root's own water line is taken in one go, without hanging
	Seconds = 0.8, SecondsLow = 0.62, -- from the first hand to the first step
	Grip = 2.4, GripSeconds = 0.17, -- a higher wall: studs and time between two grips
	Run = 15, -- studs/s the body leaves the edge with when the player goes on forward
	Hands = 0.72, HandIn = 0.28, FootIn = 1.0, FootSide = 0.42, Ankle = 0.42, -- studs: hands apart and behind the edge, the foot behind the edge, beside the middle, its ankle over the ground
	StandSeconds = 0.42, -- from lying in the crawl to running on the ground
	WadeFrom = 0.7, WadeFull = 3.4, WadeSlow = 0.4, -- studs of water over the ground; share of the speed the deepest wading costs (the server applies it: DiveService sets WadeMul; ReplicatedStorage attribute WadeSlow overrides it, 0 = off)
	FlatSpeed = 13, FlatFrom = 0.34, FlatHigh = 9, -- a sprint into the water becomes a flat dive: studs/s, seconds before the water, highest fall
}
local C = WaterEdge.CFG

export type Climb = { lip: Vector3, yaw: number, stand: number, t: number, wall: number, long: number, low: boolean, fromUp: number, fromBack: number, fromSide: number, pitch: number, speed: number }
export type Shape = {
	root: CFrame, speed: number, done: boolean,
	handR: Vector3, handL: Vector3, hands: number, -- world places of the palms, and how much of the arms belongs to them
	footR: Vector3, foot: number, -- the first foot over the edge
	pose: { [string]: { number } },
}
export type Wade = { deep: number, lift: number, slow: number }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- up, back (studs from the edge to the middle of the body), lean (degrees), and the angles of the pose. The body never stands still between two of them.
type Key = { number }
local NAMES = { "up", "back", "lean", "W", "N", "RH", "RK", "LH", "LK", "RA", "LA" }
local KEYS: { Key } = {
	--  u,    up,   back, lean,  W,   N,   RH,   RK,   LH,   LK,  RA,  LA
	{ 0.00, -2.95, 1.45, 14, 6, 26, 12, -18, -6, -26, -30, -30 }, -- the last kick, both hands go up
	{ 0.18, -2.45, 1.15, 4, 10, 30, 4, -30, 10, -40, -30, -30 }, -- hanging
	{ 0.42, -0.35, 1.05, 10, -8, 16, 26, -58, -4, -22, -25, -30 }, -- pulled up to the chest
	{ 0.60, 1.20, 0.74, 34, -16, 30, 84, -104, -14, -14, 5, -35 }, -- arms straight, one knee comes over
	{ 0.78, 1.95, -0.42, 32, -14, 26, 98, -96, -26, -34, 0, -30 }, -- up on that foot
	{ 1.00, 2.70, -2.35, 25, -4, 4, -6, -22, 62, -88, 0, -10 }, -- it pushes off, the other knee swings through
}
local function track(row: number, u: number): number
	local n = #KEYS
	local i = 1
	while i < n - 1 and u > KEYS[i + 1][1] do i += 1 end
	local a, b = KEYS[i], KEYS[i + 1]
	local function slope(k: number): number
		local p, q = KEYS[math.max(1, k - 1)], KEYS[math.min(n, k + 1)]
		return (q[row] - p[row]) / (q[1] - p[1])
	end
	local h = b[1] - a[1]
	local x = math.clamp((u - a[1]) / h, 0, 1)
	local x2, x3 = x * x, x * x * x
	return (2 * x3 - 3 * x2 + 1) * a[row] + (x3 - 2 * x2 + x) * h * slope(i) + (3 * x2 - 2 * x3) * b[row] + (x3 - x2) * h * slope(i + 1)
end

-- from: the middle of the body now. lip: the point of the edge straight ahead. stand: a standing root over its ground. pitch: how far the body still lies forward (radians).
function WaterEdge.climb(from: Vector3, lip: Vector3, yaw: number, stand: number, pitch: number): Climb
	local s, c = math.sin(yaw), math.cos(yaw)
	local dx, dz = from.X - lip.X, from.Z - lip.Z
	local up = from.Y - lip.Y
	local low = -up <= C.Low + 1.1
	local wall = if low then 0 else -up + KEYS[1][2] -- all the way up to hanging: a wall just too high for one go must not be jumped
	local long = (if low then C.SecondsLow else C.Seconds)
	return { lip = lip, yaw = yaw, stand = stand, t = 0, wall = wall / C.Grip * C.GripSeconds, long = long, low = low,
		fromUp = up, fromBack = dx * s + dz * c, fromSide = dx * c - dz * s, pitch = pitch, speed = 0 }
end

function WaterEdge.seconds(c: Climb): number
	return c.wall + c.long
end

-- run: 0..1, how much the player wants to go on forward. In a moving ship's own space pass everything in that space and turn the answer to the world.
function WaterEdge.step(c: Climb, dt: number, run: number): Shape
	c.t += dt
	local first = if c.low then 0.2 else 0
	local w = if c.wall > 0 then math.min(1, c.t / c.wall) else 1
	local u = first + (1 - first) * math.clamp((c.t - c.wall) / c.long, 0, 1)
	local v: { [string]: number } = {}
	for i, name in NAMES do v[name] = track(i + 1, u) end
	-- the end fits the body: its own height, and a stop instead of a stride when nobody wants to run
	local late = smooth((u - 0.6) / 0.4)
	v.up += (c.stand - 3) * late
	local still = (1 - math.clamp(run, 0, 1)) * late
	v.back += 0.95 * still
	v.lean *= 1 - 0.8 * still
	v.LH, v.LK, v.RH, v.RK = v.LH * (1 - 0.8 * still), v.LK * (1 - 0.8 * still), v.RH, v.RK
	-- out of the water: from wherever the swimmer was
	local join = smooth(c.t / (if c.wall > 0 then c.wall else 0.3 * c.long))
	local startUp = KEYS[1][2]
	if c.wall > 0 and w < 1 then
		v.up = c.fromUp + (startUp - c.fromUp) * w
	else
		v.up = v.up + ((if c.wall > 0 then startUp else c.fromUp) - v.up) * (if c.wall > 0 then 0 else 1 - join)
	end
	v.back += (c.fromBack - v.back) * (1 - join)
	local side = c.fromSide * (1 - join)
	local lean = math.rad(v.lean) + (c.pitch - math.rad(v.lean)) * (1 - smooth(c.t / 0.24))
	local s, cs = math.sin(c.yaw), math.cos(c.yaw)
	local function place(x: number, up: number, back: number): Vector3
		return c.lip + Vector3.new(x * cs + back * s, up, -x * s + back * cs)
	end
	-- the palms on the edge; on a high wall each goes ahead of the other, grip over grip
	local function palm(sg: number): Vector3
		local y, back = 0.12, -C.HandIn
		if c.wall > 0 and w < 1 then
			local k = c.t / C.GripSeconds * 0.5 + (if sg > 0 then 0 else 0.5)
			local f = k % 1
			local reach = 2.9 - (if f < 0.3 then smooth(f / 0.3) * -2.2 + 2.2 else (f - 0.3) / 0.7 * 2.2)
			y = math.min(0.12, v.up + reach + 0.6)
			if y < 0 then back = 0.12 end
		end
		return place(C.Hands * sg, y, back)
	end
	c.speed = C.Run * run * smooth((u - 0.55) / 0.45)
	local on = smooth(c.t / 0.11) * (1 - smooth((u - 0.7) / 0.16))
	local trail = smooth((u - 0.66) / 0.3) -- the arms let go one after the other and are running already
	local pose = {
		R = { 0, 0, 0 }, W = { v.W, 0, 0 }, N = { v.N, 0, 0 },
		RS = { 60 - 105 * trail, 0, 12 }, LS = { 60 - 5 * trail, 0, -12 }, RE = { 30 + 45 * trail, 0, 0 }, LE = { 30 + 50 * trail, 0, 0 }, RW = { 0, 0, 0 }, LW = { 0, 0, 0 },
		RH = { v.RH, 0, 5 }, RK = { v.RK, 0, 0 }, LH = { v.LH, 0, -5 }, LK = { v.LK, 0, 0 }, RA = { v.RA, 0, 0 }, LA = { v.LA, 0, 0 },
	}
	return {
		root = CFrame.new(place(side, v.up, v.back)) * CFrame.Angles(0, c.yaw, 0) * CFrame.Angles(-lean, 0, 0),
		speed = c.speed, done = u >= 1,
		handR = palm(1), handL = palm(-1), hands = on,
		footR = place(C.FootSide, C.Ankle, -C.FootIn), foot = smooth((u - 0.54) / 0.1) * (1 - smooth((u - 0.9) / 0.1)),
		pose = pose,
	}
end

-- Feet find the ground under a crawl: how much of the lying is left, and how much of the swimmer's pose still shows, t seconds later.
function WaterEdge.stand(t: number): (number, number)
	return 1 - smooth(t / C.StandSeconds), 1 - smooth((t - 0.06) / (C.StandSeconds * 0.9))
end

-- Walking and running in water this deep (over the ground): `deep` 0..1, `lift` 0..1 how far the knees come out of it (only while that is possible), `slow` the share of the speed that is left (cost: what the deepest takes).
function WaterEdge.wade(depth: number, cost: number?): Wade
	local deep = math.clamp((depth - C.WadeFrom) / (C.WadeFull - C.WadeFrom), 0, 1)
	local lift = smooth(depth / 0.9) * (1 - smooth((depth - 1.6) / 1.2))
	return { deep = deep, lift = lift, slow = 1 - (cost or C.WadeSlow) * smooth(deep) }
end

-- A sprint into deep water: arms ahead, body in one line. t: seconds until the water (negative: in it), down: studs/s it falls, over: studs/s it goes forward.
WaterEdge.FLAT = {
	R = { 0, 0, 0 }, W = { 8, 0, 0 }, N = { -30, 0, 0 }, RS = { 184, 0, -13 }, LS = { 184, 0, 13 }, RE = { 4, 0, 0 }, LE = { 4, 0, 0 }, RW = { 0, 0, 0 }, LW = { 0, 0, 0 },
	RH = { -8, 0, 1 }, LH = { -8, 0, -1 }, RK = { -5, 0, 0 }, LK = { -9, 0, 0 }, RA = { -45, 0, 0 }, LA = { -45, 0, 0 },
}
function WaterEdge.flat(t: number, down: number, over: number): (number, number)
	local w = smooth(1 - t / C.FlatFrom)
	return w, (math.pi / 2 + math.atan2(math.max(down, 0), math.max(over, 1)) * 0.75) * w
end

return WaterEdge
