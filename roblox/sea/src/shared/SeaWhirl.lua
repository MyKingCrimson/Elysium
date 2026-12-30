--!strict
--!native
-- Purpose: a great whirlpool as one pure function of place and time: its shape, its white arms and its pull.
-- Dependencies: none (its numbers come in as a table, SeaConfig.Whirls; the sea above and the sea below each pass their own).
-- Public: SeaWhirl.arm, .shape, .current (w, x, z, t), .dish, .light (w, r). t = the sea's server time.

local SeaWhirl = {}

local sqrt, exp, log, cos, atan2, clamp, max, min = math.sqrt, math.exp, math.log, math.cos, math.atan2, math.clamp, math.max, math.min
local TAU = math.pi * 2

export type Whirl = {
	x: number, z: number, reach: number, fade: number, brim: number,
	depth: number, bowl: number, power: number, wall: number, wallWide: number, throat: number,
	arms: number, wind: number, period: number, armHigh: number, armPull: number, armFrom: number, armTo: number,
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
	return -w.depth * k ^ w.power - w.wall * exp(-max(r - w.brim, 0) / w.wallWide) - w.throat * max(1 - r / w.brim, 0) ^ 0.7
end

-- Rise (mostly below 0) and white water 0..1.
function SeaWhirl.shape(w: Whirl, x: number, z: number, t: number): (number, number)
	local r, arm = SeaWhirl.arm(w, x, z, t)
	if r >= w.reach then
		return 0, 0
	end
	-- the arms are born at the rim, tower in the race and are swallowed at the brim
	local out = 1 - smooth((r - w.armFrom) / (w.armTo - w.armFrom))
	local y = SeaWhirl.dish(w, r) + w.armHigh * (arm - 0.5) * out * smooth(r / w.brim - 0.6)
	-- the lace is only the ground of the white water, SeaStrokes paints the rest; nothing is white in the black of the throat
	local lace = 0.42 * smooth((arm - 0.55) / 0.3) * out * smooth(r / w.brim - 0.7)
	local lip = (r - w.brim * 1.12) / (w.brim * 0.16)
	return y, max(lace, 0.8 * exp(-lip * lip) * (0.45 + 0.55 * arm))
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
