--!strict
--!native
-- Purpose: a great whirlpool as one pure function of place and time: its shape, its white arms and its pull.
-- Dependencies: none (its numbers come in as a table, SeaConfig.Whirls; the sea above and the sea below each pass their own).
-- Public: SeaWhirl.arm, .shape, .ridge, .flow, .current (w, x, z, t), .dish, .light (w, r). t = the sea's server time.

local SeaWhirl = {}

local sqrt, exp, log, cos, sin, atan2, clamp, max, min, abs, noise = math.sqrt, math.exp, math.log, math.cos, math.sin, math.atan2, math.clamp, math.max, math.min, math.abs, math.noise
local TAU = math.pi * 2

export type Whirl = {
	x: number, z: number, reach: number, fade: number, brim: number,
	depth: number, bowl: number, power: number, wall: number, wallWide: number, throat: number,
	arms: number, wind: number, period: number, armHigh: number, armPull: number, armFrom: number, armTo: number,
	front: number, foamLife: number, tailMost: number, ridge: { number }, ridgeHigh: number, with: { number }, cross: number,
	surge: number, surgeEvery: number, surgeRun: number, beat: number,
	stream: number, streamMost: number, pull: number, pullMost: number,
}

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Studs from the middle, and how far up an arm of white water this place stands: 0 in the dark road, 1 on the crest.
function SeaWhirl.arm(w: Whirl, x: number, z: number, t: number): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r = sqrt(dx * dx + dz * dz)
	local turned = t % w.period / w.period * TAU
	return r, smooth(0.5 + 0.5 * cos(w.arms * (atan2(dz, dx) - turned) + w.wind * log(max(r, 1) / w.brim)))
end

-- The dish without its arms, r studs from the middle: a long slope, a wall that steepens to the brim, and the fall behind it.
function SeaWhirl.dish(w: Whirl, r: number): number
	local k = clamp(1 - (r - w.brim) / (w.bowl - w.brim), 0, 1)
	local over = 1 - r / w.brim
	over = 0.5 * (over + sqrt(over * over + 0.02)) -- the edge is round, so the water bends over it instead of breaking
	return -w.depth * k ^ w.power - w.wall * exp(-max(r - w.brim, 0) / w.wallWide) - w.throat * over ^ 1.1
end

-- -pi..pi
local function wrapped(q: number): number
	return (q + math.pi) % TAU - math.pi
end

-- How much of a swell this long a grid may draw that shows nothing shorter than minL.
local function shown(long: number, minL: number): number
	return smooth((long - minL) / minL + 1)
end

-- The long ridges that lie along the arms: height -0.5..1 with a sharp crest, and the side of it (-1..1, 1 = the face that hangs over).
-- They drift against the arms so slowly that the water pours over them, and a ship rides one after the other.
function SeaWhirl.ridge(w: Whirl, x: number, z: number, t: number, minL: number?): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r = max(sqrt(dx * dx + dz * dz), 1)
	local k = w.ridge
	local bent = noise(x / 520 + 9, z / 520, t % 3072 / 12) -- no ridge runs quite like the next
	local q = k[1] * atan2(dz, dx) + k[2] * log(r / w.brim) - t % k[3] / k[3] * TAU + 2.6 * bent
	local top = 0.5 + 0.5 * cos(q + 0.4 * cos(q))
	return (1.5 * top * top - 0.5) * (0.8 + 0.9 * bent) * shown(TAU * r / sqrt(k[1] * k[1] + k[2] * k[2]), minL or 1), sin(q)
end

-- Rise (mostly below 0), white water 0..1 and the arm as in SeaWhirl.arm. minL: swells shorter than this are left out (drawing only).
-- White water is born where a crest breaks and stays behind in the stream, so it lies on the side of the arm that the water runs to.
function SeaWhirl.shape(w: Whirl, x: number, z: number, t: number, minL: number?): (number, number, number)
	local dx, dz = x - w.x, z - w.z
	local r = sqrt(dx * dx + dz * dz)
	if r >= w.reach then
		return 0, 0, 0
	end
	r = max(r, 1)
	local a, lr = atan2(dz, dx), log(r / w.brim)
	local out = 1 - smooth((r - w.armFrom) / (w.armTo - w.armFrom))
	local wide = 1 - smooth((r - w.reach + 700) / 700) -- the smaller waves reach nearly to the rim
	local shore = smooth(r / w.brim - 0.6) -- nothing rolls inside the throat

	-- the arm: steep on the side it breaks to, drawn out where its foam drifts off
	local p = wrapped(w.arms * (a - t % w.period / w.period * TAU) + w.wind * lr)
	local rate = (w.arms * w.stream - w.wind * w.pull * w.brim) / (r * r) - w.arms * TAU / w.period -- how fast a drop leaves the crest
	local side = clamp(rate * 14, -1, 1)
	local arm = smooth(0.5 + 0.5 * cos(p))
	local crest = smooth(0.5 + 0.5 * cos(p + 0.5 * side * cos(p)))
	local tail = w.front + max(min(abs(rate) * w.foamLife, w.tailMost) - w.front, 0) * abs(side) * (if p * side > 0 then 1 else 0)
	local white = 0.9 * exp(-abs(p / tail) ^ (if p * side > 0 then 2 else 5)) * out

	-- ridge behind ridge along the arm: white on top, torn off down the back, dark water between them
	local least = minL or 1
	local ridge, face = SeaWhirl.ridge(w, x, z, t, least)
	local top = smooth((ridge - 0.12 - 0.12 * face) / 0.6)
	white *= 0.42 + 0.63 * top
	local tall = w.ridgeHigh * min(r / 480, 1) * (0.3 + 0.7 * smooth((arm - 0.1) / 0.5)) * wide * shore

	-- a low swell runs across them with the turn
	local gust = noise(x / 330, z / 330, t % 2048 / 8)
	local k = w.with
	local low = cos(k[2] * lr - k[1] * a + t % k[3] / k[3] * TAU + gust * 2.4) * shown(TAU * r / sqrt(k[1] * k[1] + k[2] * k[2]), least)

	-- a heavy surge runs in from the rim, curls once round the hole and falls in
	local s = wrapped((r / w.surgeRun + t % w.surgeEvery) / w.surgeEvery * TAU - a)
	local surge = exp(-(s / (if s < 0 then 0.34 else 0.8)) ^ 2) * wide * shore
	white = max(white, smooth((surge - 0.5 + 0.55 * gust) / 0.4) * (if s > 0 then exp(-s / 0.45) else 1))

	-- the brim breathes: it opens when the surge has gone over, and never quite the same all round
	local near = exp(-max(r - w.brim, 0) / 240)
	local beat = w.beat * near * (0.6 * cos(t % w.surgeEvery / w.surgeEvery * TAU - a) + 0.4 * sin(2 * a - t % 14 / 14 * TAU))
	local y = SeaWhirl.dish(w, max(r - beat, 1))
		+ w.armHigh * (crest - 0.5) * out * shore
		+ tall * ridge
		+ w.cross * low * min(r / 900, 1.25) * wide * shore
		+ w.surge * surge * (1 + 0.4 * near)
	local lip = (r - beat - w.brim * 1.12) / (w.brim * 0.2)
	white = max(white * shore, exp(-lip * lip) * (0.3 + 0.35 * arm + 0.45 * surge))
	return y, min(white, 1), arm
end

-- Where the drop that is here now belongs: seconds and turns, both unchanged for as long as it lives. A picture laid out by these two
-- runs in with the water, faster and more drawn out the nearer it comes, and never slides over it.
function SeaWhirl.flow(w: Whirl, x: number, z: number, t: number): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r2 = max(dx * dx + dz * dz, 1)
	local sink = w.pull * w.brim
	return t + r2 / (2 * sink), (atan2(dz, dx) + w.stream / sink * 0.5 * log(r2 / (w.brim * w.brim))) / TAU
end

-- How much light the water keeps: 1 on the open sea, falling to black in the throat.
function SeaWhirl.light(w: Whirl, r: number): number
	return 0.02 + 0.98 * smooth((r - w.brim * 0.55) / (w.brim * 1.9)) ^ 0.6
end

-- How the water carries a hull or a swimmer, studs/s along x and z. It turns from east to south: clockwise on the map.
function SeaWhirl.current(w: Whirl, x: number, z: number, t: number): (number, number)
	local r, arm = SeaWhirl.arm(w, x, z, t)
	if r >= w.reach then
		return 0, 0
	end
	r = max(r, 1)
	local dx, dz = (x - w.x) / r, (z - w.z) / r
	local edge = clamp((w.reach - r) / w.fade, 0, 1)
	local round = min(w.stream / r, w.streamMost) * edge * min(r / w.brim, 1)
	local inward = w.pull * min(w.brim / r, w.pullMost) * edge * (1 + w.armPull * (2 * arm - 1))
	return -dz * round - dx * inward, dx * round - dz * inward
end

return SeaWhirl
