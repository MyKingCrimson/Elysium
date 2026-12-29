--!strict
--!native
-- Purpose: the painted strokes of white water that run with a whirlpool's stream, as plain numbers (no instances).
-- Dependencies: SeaWhirl for height and arms; its numbers and SeaConfig.Strokes come in as tables.
-- Public: SeaStrokes.new(whirl, look) -> strokes; strokes:update(t, ex, ey, ez, from, to) fills .x .y .z .alpha (Points corners a stroke).
--
-- Stream and pull both fall off as 1/r, so every drop runs a logarithmic spiral: r^2 shrinks evenly in time. A stroke is a
-- piece of such a path, a function of time alone: nothing is stored, and every client sees the same strokes.

local here = script.Parent :: any
local Whirl = require(here:WaitForChild("SeaWhirl"))

local SeaStrokes = {}
SeaStrokes.__index = SeaStrokes

local sqrt, log, cos, sin, max, min, clamp, floor = math.sqrt, math.log, math.cos, math.sin, math.max, math.min, math.clamp, math.floor
local TAU = math.pi * 2

export type Look = {
	count: number, joints: number, from: number, to: number, life: number, long: { number }, wide: { number }, lift: number, liftFar: number,
	calm: number, most: number,
}

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end
local function hash(n: number): number
	local v = sin(n * 12.9898) * 43758.5453
	return v - floor(v)
end

function SeaStrokes.new(whirl: Whirl.Whirl, look: Look)
	local n = look.count * look.joints * 2
	return setmetatable({
		whirl = whirl, look = look, points = look.joints * 2,
		x = table.create(n, 0), y = table.create(n, 0), z = table.create(n, 0), alpha = table.create(n, 0),
	}, SeaStrokes)
end

-- Works out strokes from..to for server time t and the eye at ex, ey, ez.
function SeaStrokes.update(self: any, t: number, ex: number, ey: number, ez: number, from: number, to: number)
	local w, look = self.whirl, self.look
	local X, Y, Z, A = self.x, self.y, self.z, self.alpha
	local joints, points = look.joints, self.points
	local sink = 2 * w.pull * w.brim -- how fast r^2 shrinks
	local bend = w.stream / (w.pull * w.brim) -- turn for every e-fold inward
	for i = from, to do
		local life = look.life * (0.7 + 0.6 * hash(i))
		local run = t / life + hash(i + 0.31)
		local turn = floor(run)
		local age = run - turn
		local seed = i + (turn % 997) * 0.618
		-- born denser towards the middle, where the water is whitest
		local share = hash(seed + 0.17)
		local r0 = look.from + (look.to - look.from) * share ^ 1.7
		local a0 = hash(seed + 0.53) * TAU
		local size = r0 / look.to
		local long = look.long[1] + (look.long[2] - look.long[1]) * sqrt(size) * (0.5 + hash(seed + 0.71))
		local wide = (look.wide[1] + (look.wide[2] - look.wide[1]) * size) * (0.4 + 1.2 * hash(seed + 0.93) ^ 2)
		local flow = min(sqrt(w.stream ^ 2 + (w.pull * w.brim) ^ 2) / r0, w.streamMost)
		local now = age * life
		local grown = smooth(age * 5) * smooth((1 - age) * 4)
		local base = (i - 1) * points
		for j = 1, joints do
			local k = (j - 1) / (joints - 1)
			local r = sqrt(max(r0 * r0 - sink * (now - long * k / flow), 400))
			local a = a0 + bend * log(r0 / r)
			local ca, sa = cos(a), sin(a)
			local px, pz = w.x + ca * r, w.z + sa * r
			local y = Whirl.shape(w, px, pz, t)
			local _, arm = Whirl.arm(w, px, pz, t)
			local d = sqrt((px - ex) ^ 2 + (y - ey) ^ 2 + (pz - ez) ^ 2)
			y += look.lift + d * look.liftFar
			-- a brush laid down round, dragged and lifted off thin; on the dark roads it hardly touches
			local touch = look.calm + (1 - look.calm) * smooth((arm - 0.35) / 0.5)
			local half = wide * grown * touch * min(k * 3.2, 1) ^ 0.6 * (1 - k) ^ 0.7 * 0.5
			local o = base + j * 2 - 1
			X[o], Y[o], Z[o] = px - ca * half, y, pz - sa * half
			X[o + 1], Y[o + 1], Z[o + 1] = px + ca * half, y, pz + sa * half
			A[o] = look.most * touch
			A[o + 1] = A[o]
		end
	end
end

return SeaStrokes
