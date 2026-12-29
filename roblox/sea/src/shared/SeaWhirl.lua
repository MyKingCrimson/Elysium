--!strict
--!native
-- Purpose: a great whirlpool as one pure function of place and time: its shape, its white arms and its pull.
-- Dependencies: none (its numbers come in as a table, SeaConfig.Whirls; the sea above and the sea below each pass their own).
-- Public: SeaWhirl.arm(w, x, z, t), .shape(w, x, z, t), .current(w, x, z, t). t = the sea's server time.

local SeaWhirl = {}

local sqrt, exp, log, cos, atan2, clamp, max, min = math.sqrt, math.exp, math.log, math.cos, math.atan2, math.clamp, math.max, math.min
local TAU = math.pi * 2

export type Whirl = {
	x: number, z: number, reach: number, fade: number, brim: number,
	depth: number, bowl: number, power: number, throat: number,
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

-- Rise (mostly below 0) and white water 0..1.
function SeaWhirl.shape(w: Whirl, x: number, z: number, t: number): (number, number)
	local r, arm = SeaWhirl.arm(w, x, z, t)
	if r >= w.reach then
		return 0, 0
	end
	local k = clamp(1 - (r - w.brim) / (w.bowl - w.brim), 0, 1)
	local y = -w.depth * k ^ w.power
	local fall = max(1 - r / w.brim, 0)
	y -= w.throat * fall ^ 0.7
	-- the arms are born at the rim, tower in the race and are swallowed at the brim
	local out = 1 - smooth((r - w.armFrom) / (w.armTo - w.armFrom))
	y += w.armHigh * (arm - 0.5) * out * smooth(r / w.brim - 0.6)
	local lip = (r - w.brim) / (w.brim * 0.3)
	-- the lace is only the ground of the white water, SeaStrokes paints the rest
	return y, max(0.42 * smooth((arm - 0.75 + 0.3 * out) / 0.4) * out, exp(-lip * lip), smooth(fall * 3) * (0.35 + 0.5 * arm))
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
