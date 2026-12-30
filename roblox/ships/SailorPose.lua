--!strict
-- Purpose: how a hand on deck moves at each kind of work, and where the eleven pieces of the figure go for it.
-- Dependencies: SailorData.
-- Public: SailorPose.Pieces, .joints(pose, h, w, side?, fore?) -> the joints of any figure (ShipHands moves players with them), .at(job, t, phase, grip?) -> pose (grip = { left, right }: where the hands of a rower or of whoever steers by a tiller are, figure space), .mix(a, b, k) -> pose, .place(who, pose, feet: CFrame, out, n, side?, fore?) -> n (writes one CFrame for each piece; side, fore = how far
--   the deck leans under the figure, radians), .rope(who) -> x, z of the rope a hauler pulls on, .run(t, phase) -> how much of it has come down, .fist(who, side) -> the fist in the forearm's own space.
--
-- Hands and feet are given as places and stay there; hips, trunk and head move above them, and elbows and knees follow (that is what keeps a figure from looking like a puppet).
-- Lengths are in body heights of the model (x in widths): hips at 3, shoulders at 4.35, reach 2. Front is -Z.
-- hip = { x, drop, z, turn }, UT = trunk { bow, lean, turn }, HD = head { nod, tilt, turn } in degrees (turn + = to the left), FL, FR = foot { x, lift, z },
-- L, R = hand { x, y, z, free }: free 0 = held to that place on the ship, 1 = carried along by the trunk. EL, ER = elbow, 0 down to 1 out.

local SailorData = require(script.Parent:WaitForChild("SailorData")) :: any

export type Pose = { [string]: any }

local SailorPose = {}
SailorPose.Pieces = { "LowerTorso", "UpperTorso", "Head", "UpperArmL", "LowerArmL", "UpperArmR", "LowerArmR", "UpperLegL", "LowerLegL", "UpperLegR", "LowerLegR" }

local REST: Pose = {
	hip = { 0, 0.03, 0, 0 }, UT = { 2, 0, 0 }, HD = { 0, 0, 0 }, FL = { -0.62, 0, 0 }, FR = { 0.62, 0, 0 },
	L = { -1.62, 2.42, -0.12, 1 }, R = { 1.62, 2.42, -0.12, 1 }, EL = 0.35, ER = 0.35,
}
local ROPE = { 0.62, -1.25 } -- the rope a hauler pulls on, x and z: beside the face, not in front of it
local UPPER, LOWER, THIGH, SHIN = 0.85, 1.15, 1.1, 1.5
local sin, cos, floor, clamp = math.sin, math.cos, math.floor, math.clamp

---------------------------------------------------------------------- time

local function mix(a: any, b: any, k: number): any
	if type(a) == "table" then
		local out = table.create(#a)
		for i, v in a do
			out[i] = v + (b[i] - v) * k
		end
		return out
	end
	return a + (b - a) * k
end

local function ease(u: number): number
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function chance(n: number): number
	return sin(n * 127.1 + 3.7) * 43758.5453 % 1
end

-- A slow drift between -1 and 1 that never repeats itself in step with anything else.
local function drift(t: number, seed: number): number
	local i = floor(t)
	local a, b = chance(i + seed * 57), chance(i + 1 + seed * 57)
	return (a + (b - a) * ease(t - i)) * 2 - 1
end

-- Eyes jump and rest: a new place every `every` seconds or so, reached in a quarter of a second.
local function glance(t: number, seed: number, every: number): number
	local u = t / every
	local i = floor(u)
	local start = 0.55 * chance(i + seed * 31 + 0.5)
	local a, b = chance(i - 1 + seed * 91), chance(i + seed * 91)
	return (a + (b - a) * ease(((u - i) - start) * every / 0.28)) * 2 - 1
end

-- keys: { time, value, time, value ... }, eased from one to the next; the last meets the first of the next round.
local function keys(t: number, list: { any }): any
	for i = 1, #list - 3, 2 do
		if t < list[i + 2] then
			return mix(list[i + 1], list[i + 3], ease((t - list[i]) / (list[i + 2] - list[i])))
		end
	end
	return list[#list]
end

---------------------------------------------------------------------- the work

export type Grip = { { number } }
local JOBS: { [string]: (number, number, Grip?) -> Pose } = {}

-- One halyard, one beat: they reach up one hand after the other, then all throw their weight on it together.
function JOBS.haul(t, ph)
	local round = 2.3
	local c = (t + ph * 0.32) / round
	local i = floor(c)
	local u = (c - i) * round
	local deep = 0.8 + 0.4 * chance(i + ph * 7) -- no two pulls alike
	local x, z = ROPE[1], ROPE[2]
	local up, low = 5.75, 3.3
	local pull = keys(u, { 0, 0, 0.12, -0.12, 0.62, 1, 0.95, 1.04, 1.15, 0.9, 1.75, 0.1, 2.3, 0 }) :: number
	local right = keys(u, { 0, up, 0.1, up + 0.03, 0.62, low + 0.35, 1.0, low + 0.3, 1.45, up + 0.02, 2.3, up }) :: number
	local left = keys(u, { 0, up - 0.42, 0.1, up - 0.4, 0.62, low - 0.07, 1.4, low - 0.02, 1.9, up - 0.42, 2.3, up - 0.42 }) :: number
	-- the hand that lets go swings out round the rope
	local offR, offL = sin(math.pi * clamp((u - 1.0) / 0.45, 0, 1)), sin(math.pi * clamp((u - 1.4) / 0.5, 0, 1))
	return {
		R = { x + 0.12 + 0.35 * offR, right, z + 0.3 * offR, 0 }, L = { x - 0.12 - 0.35 * offL, left, z + 0.3 * offL, 0 }, ER = 0.7 - 0.3 * pull, EL = 0.7 - 0.3 * pull,
		hip = { 0.1 * (offL - offR), 0.05 + 0.4 * pull * deep, 0.02 + 0.42 * pull * deep, 8 * (offR - offL) },
		UT = { 6 + 10 * pull - 12 * sin(math.pi * clamp(u / 0.75, 0, 1)), 0, -20 + 14 * (offR - offL) }, HD = { -20 + 32 * pull, 4 * (offR - offL), 6 - 6 * (offR - offL) },
		FL = { -0.62, 0, -0.62 }, FR = { 0.72, 0, 0.5 },
	}
end

-- Three or four blows, then a look at the work, a new nail from the pouch, and on.
function JOBS.mend(t, ph)
	local round = 6.4
	local c = t / round + ph
	local i = floor(c)
	local u = (c - i) * round
	local blows, beat = 4 + floor(chance(i + ph) * 1.99), 0.66
	local hit, swing = blows * beat, 0
	local jolt = 0
	if u < hit then
		local b = u % beat / beat
		swing = b < 0.6 and ease(b / 0.6) or 1 - ((b - 0.6) / 0.22) ^ 2
		swing = b > 0.82 and 0.1 * (b - 0.82) / 0.18 or swing
		jolt = b > 0.82 and math.exp(-(b - 0.82) * 16) or 0
	end
	local rest = ease((u - hit) / 0.45) * (1 - ease((u - round + 0.55) / 0.55)) -- 1 while they look and fetch the nail
	local fetch = sin(math.pi * clamp((u - hit - 0.75) / 1.5, 0, 1)) ^ 0.7
	local first = u < 0.5 and 1 - ease(u / 0.5) or 0
	swing = math.max(swing - first * 0.4, 0)
	local R = mix({ 1.2, 3.1, -1.12, 0 }, { 1.62, 5.2, -0.25, 0 }, swing) -- the hammer stands square to the forearm
	local L = { -0.72, 3.8, -1.62, 0 }
	return {
		R = mix(R, { 1.5, 2.75, -0.75, 0 }, rest), ER = 0.75, EL = 0.4,
		L = mix(L, { -1.05, 2.75, -0.35, 0 }, fetch),
		hip = { 0.12 - 0.2 * swing + 0.1 * rest, 0.12 + 0.05 * jolt, -0.14 + 0.16 * swing + 0.24 * rest, -10 * swing },
		UT = { 15 - 11 * swing + 5 * jolt - 9 * rest + 4 * fetch, 3 * swing, 12 - 32 * swing + 10 * fetch },
		HD = { 6 + 5 * swing - 3 * jolt + 12 * fetch, 9 * rest * (1 - fetch) - 3, -8 + 24 * swing - 8 * fetch }, -- the eyes stay on the nail
		FL = { -0.6, 0, -0.45 }, FR = { 0.72, 0, 0.42 },
	}
end

-- No hammer of their own: both hands flat on the board, face turned away from the blows.
function JOBS.hold(t, ph)
	local push = drift(t * 0.8, ph + 1)
	return {
		R = { 1.05, 4.0, -1.62, 0 }, L = { -1.05, 3.35, -1.62, 0 }, ER = 0.6, EL = 0.3,
		hip = { 0.1 * push, 0.16 + 0.04 * push, 0.12, 0 }, UT = { 15 + 2 * push, 0, 5 * push }, HD = { 4, 5, 24 + 16 * glance(t, ph + 2, 2.4) },
		FL = { -0.6, 0, -0.35 }, FR = { 0.75, 0, 0.75 },
	}
end

-- One foot up, a hand over the eyes; now and then an arm goes out to what they have seen, and they call it over the shoulder.
function JOBS.look(t, ph)
	local round = 11
	local u = (t + ph * 9) % round
	local seen = ease((u - 6.2) / 0.35) * (1 - ease((u - 9.4) / 0.6))
	local call = ease((u - 7.3) / 0.3) * (1 - ease((u - 8.9) / 0.4))
	local scan = 26 * drift(t * 0.35, ph + 1) + 8 * glance(t, ph + 3, 1.9)
	local breath = sin(t * 1.5 + ph)
	return {
		R = mix({ 0.55, 5.3, -0.95, 1 }, { 1.15, 4.75, -2.1, 1 }, seen), ER = 0.9 - 0.5 * seen,
		L = mix({ -0.6, 2.95, -1.05, 0 }, { -0.5, 4.95, -0.95, 1 }, call), EL = 0.5,
		hip = { 0.16 + 0.06 * drift(t * 0.5, ph), 0.1, -0.12 - 0.1 * seen, 6 }, UT = { 9 + 1.2 * breath + 4 * seen, 0, scan * 0.35 * (1 - seen) + 30 * call }, HD = { -3 - 3 * call, 0, scan * 0.65 * (1 - seen) + 50 * call },
		FL = { -0.62, 0.62, -0.85 }, FR = { 0.62, 0, 0.3 },
	}
end

-- The lantern goes up, is looked at, wiped, and comes down again.
function JOBS.lamp(t, ph)
	local round = 8
	local u = (t + ph * 8) % round
	local up = ease(u / 0.9) * (1 - ease((u - 5.6) / 0.9))
	local wipe = ease((u - 1.4) / 0.4) * (1 - ease((u - 4.8) / 0.4))
	local a, sway = t * 6.2, drift(t * 0.7, ph)
	return {
		R = mix({ 1.55, 3.1, -0.75, 1 }, { 1.35, 5.75, -1.0, 1 }, up), ER = 0.5, EL = 0.55,
		L = mix({ -1.5, 2.6, -0.4, 1 }, { 0.55 + 0.14 * cos(a), 4.3 + 0.16 * sin(a), -1.45, 1 }, wipe),
		hip = { 0.12 * sway + 0.08 * up, 0.05, 0, -5 * up }, UT = { 3 - 6 * up, 3 * sway, -8 * up }, HD = { 8 - 24 * up, 6 * wipe, -8 * up + 12 * glance(t, ph + 4, 3) * (1 - up) },
		FL = { -0.6, 0, -0.2 }, FR = { 0.66, 0, 0.3 },
	}
end

-- Hands on the rail; the weight goes from one leg to the other, they lean out to look down the side and push themselves back.
function JOBS.rail(t, ph)
	local side = drift(t * 0.33, ph + 2)
	local lean = ease((drift(t * 0.24, ph + 5) - 0.1) * 2.2)
	local look = glance(t, ph + 1, 2.6)
	return {
		R = { 1.15, 3.12, -1.5, 0 }, L = { -1.15, 3.12, -1.5, 0 }, ER = 0.5 + 0.2 * side, EL = 0.5 - 0.2 * side,
		hip = { 0.24 * side, 0.05 + 0.05 * math.abs(side) + 0.08 * lean, 0.16 - 0.3 * lean, 6 * side }, UT = { 9 + 20 * lean, -4 * side, -6 * side + 6 * look },
		HD = { -4 + 18 * lean, 3 * side, 32 * look }, FL = { -0.66, 0.1 * math.max(side, 0), 0.1 + 0.22 * math.max(side, 0) }, FR = { 0.66, 0.1 * math.max(-side, 0), 0.1 + 0.22 * math.max(-side, 0) },
	}
end

-- Walks two paces and back beside the wheel, stops, sends an arm out over the deck.
function JOBS.officer(t, ph)
	local round = 13
	local u = (t + ph * 5) % round
	local point = ease((u - 0.5) / 0.35) * (1 - ease((u - 2.7) / 0.5))
	local beat = point * sin(t * 7) * 0.06
	local along = keys(u, { 0, 0, 3.6, 0, 6.0, 1, 9.4, 1, 11.8, 0, 13, 0 }) :: number
	local away = (u > 3.6 and u < 6.0 or u > 9.4 and u < 11.8) and sin(math.pi * (u < 6.1 and (u - 3.6) or (u - 9.4)) / 2.4) or 0
	local x = 1.5 * along
	local step = away * 0.34 * sin((u - 3.6) * 2 * math.pi / 0.8)
	local look = glance(t, ph + 6, 2.2)
	return {
		R = mix({ 1.62, 2.45, -0.1 - 0.5 * step, 1 }, { 1.35, 4.65 + beat, -2.0, 1 }, point), ER = 0.35, L = { -1.0, 2.95, -0.45, 1 }, EL = 0.95,
		hip = { x, 0.03 + 0.05 * away * math.abs(cos((u - 3.6) * 2 * math.pi / 0.8)), 0, 0 }, UT = { 1 + 4 * point, 0, -10 * point + 5 * drift(t * 0.4, ph) }, HD = { 2 - 5 * point, 0, (1 - point) * 34 * look },
		FL = { x - 0.62 + step, math.max(step, 0) * 0.5, 0.12 }, FR = { x + 0.62 - step, math.max(-step, 0) * 0.5, -0.12 },
	}
end

-- Both hands on the spokes; the wheel is worked in small pushes from the hips.
function JOBS.helm(t, ph)
	local turn = 0.3 * drift(t * 0.55, ph + 1) + 0.12 * drift(t * 1.3, ph + 2)
	local function rim(a: number): { number }
		return { 1.12 * cos(a), 3.55 + 1.0 * sin(a), -1.5, 0 }
	end
	return {
		R = rim(0.35 + turn), L = rim(math.pi - 0.35 + turn), ER = 0.6, EL = 0.6, hip = { -0.5 * turn, 0.08 + 0.1 * math.abs(turn), 0.04, 16 * turn },
		UT = { 7, -10 * turn, 18 * turn }, HD = { -4, 0, -10 * turn + 13 * glance(t, ph + 3, 3.1) }, FL = { -0.78, 0, -0.25 }, FR = { 0.78, 0, 0.3 },
	}
end

-- On the thwart with the face to the stern: legs braced, the back swings with the oars, the arms only finish the stroke.
function JOBS.row(t, ph, grip)
	local l, r = grip and grip[1] or { -0.6, 2.5, -1.4 }, grip and grip[2] or { 0.6, 2.5, -1.4 }
	local reach = clamp((-(l[3] + r[3]) / 2 - 0.35) / 2.7, 0, 1) -- 1 at the catch, 0 at the finish
	local breath = sin(t * 1.5 + ph)
	return {
		L = { l[1], l[2], l[3], 0 }, R = { r[1], r[2], r[3], 0 }, EL = 0.3, ER = 0.3,
		hip = { 0, 1.55, 0.05, 0 }, UT = { -20 + 58 * reach + breath, 0, 0 }, HD = { 10 - 26 * reach, 0, 24 * glance(t, ph + 2, 4.2) },
		FL = { -0.55, 0.12, -2.15 }, FR = { 0.55, 0.12, -2.15 },
	}
end

-- One hand behind the back on the tiller, the other on the hip or the rail, eyes ahead.
function JOBS.tiller(t, ph, grip)
	local h = grip and grip[2] or { 0.75, 2.9, 0.5 }
	local side, look = drift(t * 0.3, ph + 1), glance(t, ph + 3, 2.9)
	return {
		R = { h[1], h[2], h[3], 0 }, L = { -1.5, 2.95, -0.25, 1 }, ER = 0.55, EL = 0.95,
		hip = { 0.12 * side + 0.12 * (h[1] - 0.75), 0.06, 0, -10 }, UT = { 3 + side, -2 * side, -10 }, HD = { -2, 0, 18 + 20 * look }, FL = { -0.72, 0, -0.35 }, FR = { 0.72, 0, 0.35 },
	}
end

-- Behind a mounted bow: cheek to the stock, the front hand under it, the weight ready for the throw of it.
function JOBS.aim(t, ph)
	local a, b = drift(t * 0.5, ph + 1), sin(t * 1.5 + ph)
	return {
		R = { 0.5, 3.75 + 0.03 * b, -1.15, 0 }, L = { 0.1, 3.95 + 0.03 * b, -2.0, 0 }, ER = 0.95, EL = 0.35,
		hip = { 0.06 * a, 0.16, -0.05, -14 }, UT = { 12 + b, -3, -10 + 3 * a }, HD = { 2, 8, 20 }, FL = { -0.55, 0, -0.75 }, FR = { 0.75, 0, 0.6 },
	}
end

-- What the stock does to them when it looses.
function JOBS.kick(_t, _ph)
	return {
		R = { 0.6, 4.05, -0.75, 0 }, L = { 0.1, 4.45, -1.6, 0 }, ER = 1, EL = 0.4,
		hip = { 0.05, 0.12, 0.3, -20 }, UT = { -12, 0, -22 }, HD = { -6, 4, 20 }, FL = { -0.55, 0, -0.75 }, FR = { 0.75, 0, 0.6 },
	}
end

-- At the stern with one hand on the cask beside the rail, eyes on what follows.
function JOBS.cask(t, ph)
	local side, look = drift(t * 0.3, ph + 2), glance(t, ph + 1, 2.8)
	return {
		R = { 1.35, 2.75, -1.25, 0 }, L = { -1.15, 3.12, -1.45, 0 }, ER = 0.55, EL = 0.5,
		hip = { 0.18 + 0.1 * side, 0.2, 0.05, -6 }, UT = { 20 + 3 * side, 4, -8 }, HD = { -14, 0, 8 + 26 * look }, FL = { -0.66, 0, -0.3 }, FR = { 0.7, 0, 0.35 },
	}
end

-- Nothing to do: they breathe, shift their feet, look about, roll a stiff shoulder.
function JOBS.stand(t, ph)
	local side, breath = drift(t * 0.28, ph + 1), sin(t * 1.4 + ph * 6)
	local roll = sin(math.pi * clamp(((t + ph * 11) % 9 - 6) / 1.2, 0, 1))
	return {
		R = { 1.62 + 0.05 * side, 2.44 + 0.12 * roll, -0.12 + 0.2 * roll, 1 }, L = { -1.62, 2.44 + 0.02 * breath, -0.14, 1 }, ER = 0.35 + 0.4 * roll, EL = 0.35, hip = { 0.22 * side, 0.05, 0, 5 * side },
		UT = { 2 + 1.3 * breath, -4 * side - 4 * roll, -4 * side }, HD = { -1 + 5 * roll, 5 * roll, 28 * glance(t, ph + 7, 2.7) }, FL = { -0.6, 0, -0.1 }, FR = { 0.66, 0, 0.16 },
	}
end

-- "Brace": down on one knee, both hands on the planks, head in.
function JOBS.brace(t, ph)
	local shake = 0.02 * sin(t * 19 + ph * 9) + 0.015 * sin(t * 31 + ph)
	return {
		R = { 1.0, 0.85, -1.3, 0 }, L = { -0.7, 2.0, -1.05, 0 }, ER = 0.6, EL = 0.8, hip = { 0, 1.32 + shake, 0.25, 0 }, UT = { 44 + 40 * shake, 0, 8 }, HD = { 14, 0, 0 },
		FL = { -0.66, 0, -0.75 }, FR = { 0.66, 0.1, 1.05 },
	}
end

-- In the race of a great whirlpool: low, legs wide, one fist closed on shroud or rail, the other arm out for balance; the eyes go back and back to the hole.
-- grip = { { where the hole lies, radians to the left of the way they face } }
function JOBS.cling(t, ph, grip)
	local hole = grip and grip[1][1] or 0
	hole = math.deg((hole + math.pi) % (2 * math.pi) - math.pi)
	local s = hole < 0 and 1 or -1 -- the free arm is on the side of the hole
	local round = 4.6
	local c = t / round + ph
	local u = (c - floor(c)) * round
	local seek = ease(u / 0.35) * (1 - ease((u - 2.9) / 0.5)) -- they stare, then look to the hand that holds them
	local slip = sin(math.pi * clamp((u - 3.3) / 0.7, 0, 1)) -- a foot goes from under them, and they haul themselves up again
	local sway, shake = drift(t * 0.9, ph + 1), 0.03 * sin(t * 17 + ph * 9)
	local low = 0.42 + 0.1 * sway + 0.5 * slip
	local free = { s * (1.9 + 0.3 * slip), 3.3 + 0.5 * sway + 0.7 * slip, -0.7 + 0.35 * sway, 0 }
	local hold = { -s * 1.25, 3.75 + shake, -1.25, 0 }
	return {
		R = s > 0 and free or hold, L = s > 0 and hold or free, ER = 0.6, EL = 0.6,
		hip = { -s * (0.28 + 0.12 * sway), low, 0.1, clamp(hole, -60, 60) * 0.3 * seek }, UT = { 17 + 6 * sway + 10 * slip, -s * (6 + 5 * sway), clamp(hole, -90, 90) * 0.22 * seek },
		HD = { -10 * seek + 8 * (1 - seek), 0, clamp(hole, -115, 115) * 0.5 * seek - (1 - seek) * s * -25 },
		FL = { -0.95 - (s < 0 and 0.25 * slip or 0), 0, -0.35 }, FR = { 0.95 + (s > 0 and 0.25 * slip or 0), 0, 0.4 },
	}
end

function SailorPose.at(job: string, t: number, phase: number, grip: Grip?): Pose
	return (JOBS[job] or JOBS.stand)(t, phase, grip)
end

function SailorPose.mix(a: Pose, b: Pose, k: number): Pose
	local out: Pose = {}
	for key, rest in REST do
		out[key] = mix(a[key] or rest, b[key] or rest, k)
	end
	return out
end

---------------------------------------------------------------------- the pieces

local rad = math.rad

-- A limb of two pieces from `from` towards `to`: the frames of both joints, -Y along the piece. bow = the way the middle joint gives; back = a knee, not an elbow.
local function reach(from: Vector3, to: Vector3, a: number, b: number, bow: Vector3, back: boolean): (CFrame, CFrame)
	local way = to - from
	local far = clamp(way.Magnitude, math.abs(a - b) + 0.05, (a + b) * 0.995)
	local d = way.Unit
	local axis = (back and d:Cross(bow) or bow:Cross(d)).Unit
	local out = back and axis:Cross(d) or d:Cross(axis) -- square to d, on the side of bow
	local along = (a * a - b * b + far * far) / (2 * far)
	local mid = from + d * along + out * math.sqrt(math.max(a * a - along * along, 0))
	local u, l = (from - mid).Unit, (mid - (from + d * far)).Unit
	return CFrame.fromMatrix(from, axis, u, axis:Cross(u)), CFrame.fromMatrix(mid, axis, l, axis:Cross(l))
end

-- How much rope a hauler has brought down so far, in body heights; it runs only while both fists pull.
function SailorPose.run(t: number, phase: number): number
	local c = (t + phase * 0.32) / 2.3
	local i = floor(c)
	return (i + ease(((c - i) * 2.3 - 0.1) / 0.52)) * 2.1
end

function SailorPose.rope(who: string): (number, number)
	local d = SailorData[who]
	return ROPE[1] * d.w, ROPE[2] * d.h
end

-- side: -1 left, 1 right. Seen from the middle of the forearm's mesh.
function SailorPose.fist(who: string, side: number): Vector3
	local d = SailorData[who]
	local m = d.parts[side < 0 and "LowerArmL" or "LowerArmR"]
	return Vector3.new(side * 1.5 * d.w - m[1], (3.5 - LOWER) * d.h - m[2], -m[3])
end

-- The frame of every joint above the soles, -Y down the limb; the body unscaled is 3 to the hips. Fits any figure of that build, a player's too.
function SailorPose.joints(pose: Pose, h: number, w: number, side: number?, fore: number?): { [string]: CFrame }
	local function get(key: string): any
		return pose[key] or REST[key]
	end
	local out: { [string]: CFrame } = {}
	-- the feet stay flat on the leaning deck, the body above them stays upright: hips first, then trunk, then head
	local sx, sz = side or 0, fore or 0
	local p, UT, HD = get("hip"), get("UT"), get("HD")
	local hip = CFrame.new(p[1] * w + sx * 1.5 * h, (3 - p[2]) * h - (math.abs(sx) + math.abs(sz)) * 0.35 * h, p[3] * h + sz * 1.2 * h) * CFrame.Angles(0, rad(p[4]), 0)
	local back = hip * CFrame.Angles(-rad(UT[1]) + sz * 0.5, 0, -rad(UT[2]) - sx * 0.5) * CFrame.Angles(0, rad(UT[3]), 0)
	out.hip, out.back = hip, back
	-- the head keeps level: half of what the trunk does is taken back
	out.head = back * CFrame.new(0, 1.75 * h, 0) * CFrame.Angles(rad(UT[1]) * 0.5 - rad(HD[1]) + sz * 0.3, rad(HD[3]), rad(UT[2]) * 0.5 - rad(HD[2]) - sx * 0.3)
	local worn = back * CFrame.new(0, -3 * h, 0) -- figure space as the trunk carries it
	for _, k in { "L", "R" } do
		local s = k == "L" and -1 or 1
		local hand, elbow = get(k), get("E" .. k)
		local spot = Vector3.new(hand[1] * w, hand[2] * h, hand[3] * h)
		local shoulder = back * Vector3.new(s * 1.45 * w, 1.35 * h, 0)
		out["UpperArm" .. k], out["LowerArm" .. k] = reach(shoulder, spot:Lerp(worn * spot, hand[4]), UPPER * h, LOWER * h, back:VectorToWorldSpace(Vector3.new(s * (0.15 + elbow), -0.8 + 0.5 * elbow, 0.75)), false)
	end
	for _, k in { "L", "R" } do
		local s = k == "L" and -1 or 1
		local foot = get("F" .. k)
		out["UpperLeg" .. k], out["LowerLeg" .. k] = reach(hip * Vector3.new(s * 0.5 * w, -0.4 * h, 0), Vector3.new(foot[1] * w, foot[2] * h, foot[3] * h), THIGH * h, SHIN * h, hip:VectorToWorldSpace(Vector3.new(s * 0.18, 0.1, -1)), true)
	end
	return out
end

-- where each piece's joint sits on the figure at rest, x in widths, y in heights
local HANGS: { [string]: { any } } = {
	LowerTorso = { "hip", 0, 3 }, UpperTorso = { "back", 0, 3 }, Head = { "head", 0, 4.75 },
	UpperArmL = { "UpperArmL", -1.45, 4.35 }, LowerArmL = { "LowerArmL", -1.5, 3.5 }, UpperArmR = { "UpperArmR", 1.45, 4.35 }, LowerArmR = { "LowerArmR", 1.5, 3.5 },
	UpperLegL = { "UpperLegL", -0.5, 2.6 }, LowerLegL = { "LowerLegL", -0.5, 1.5 }, UpperLegR = { "UpperLegR", 0.5, 2.6 }, LowerLegR = { "LowerLegR", 0.5, 1.5 },
}

function SailorPose.place(who: string, pose: Pose, feet: CFrame, out: { CFrame }, n: number, side: number?, fore: number?): number
	local d = SailorData[who]
	local joints = SailorPose.joints(pose, d.h, d.w, side, fore)
	for i, piece in SailorPose.Pieces do
		-- a piece rides its joint: joint now * (middle of the mesh - joint at rest)
		local hang, m = HANGS[piece], d.parts[piece]
		out[n + i] = feet * joints[hang[1]] * CFrame.new(m[1] - hang[2] * d.w, m[2] - hang[3] * d.h, m[3])
	end
	return n + #SailorPose.Pieces
end

return SailorPose
