--!strict
-- Purpose: how a hand on deck stands at each kind of work, and where the eleven pieces of the figure go for it.
-- Dependencies: SailorData.
-- Public: SailorPose.Pieces, .at(job, t, phase) -> pose, .mix(a, b, k) -> pose, .place(who, pose, feet: CFrame, out, n) -> n (writes one CFrame for each piece).
--
-- A pose is the people thread's own: R, L = shoulder { pitch, turned in, spread }, RE, LE = elbow, UT = trunk, HD = head { nod, , turn },
-- RL, LL = hip, RK, LK = knee, drop = how far the hips come down. Degrees; a negative pitch goes forward.

local SailorData = require(script.Parent.SailorData) :: any

export type Pose = { [string]: any }

local SailorPose = {}
SailorPose.Pieces = { "LowerTorso", "UpperTorso", "Head", "UpperArmL", "LowerArmL", "UpperArmR", "LowerArmR", "UpperLegL", "LowerLegL", "UpperLegR", "LowerLegR" }

local REST: Pose = { UT = { 0, 0, 0 }, HD = { 0, 0, 0 }, R = { 0, 0, 3 }, L = { 0, 0, 3 }, RE = -6, LE = -6, RL = { 0, 0, 2 }, LL = { 0, 0, 2 }, RK = 0, LK = 0, drop = 0 }
local sin, TAU = math.sin, math.pi * 2

local function mix(a: any, b: any, k: number): any
	if type(a) == "table" then
		return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k }
	end
	return a + (b - a) * k
end

local function ease(u: number): number
	return u * u * (3 - 2 * u)
end

local JOBS: { [string]: (number, number) -> Pose } = {}

-- Hand over hand on a halyard: one arm reaches up while the other draws down, the weight falls back with each pull.
function JOBS.haul(t, ph)
	local function draw(u: number): number
		u %= 1
		return u < 0.62 and ease(u / 0.62) or 1 - ease((u - 0.62) / 0.38)
	end
	local c = t * 0.62 + ph
	local r, l, w = draw(c), draw(c + 0.5), sin(c * 2 * TAU)
	return {
		R = mix({ -152, 6, 24 }, { -50, 40, 0 }, r), RE = mix(-14, -78, r), L = mix({ -152, 6, 24 }, { -50, 40, 0 }, l), LE = mix(-14, -78, l),
		UT = { -5 + 5 * w, 0, 4 * (r - l) }, HD = { -16, 0, 0 }, RL = { -24, 0, 6 }, RK = 26, LL = { 14, 0, 6 }, LK = 12, drop = 0.12 + 0.08 * w,
	}
end

function JOBS.look(t, ph)
	local a = sin(t * 0.42 + ph)
	return { R = { -62, 30, 0 }, RE = -104, L = { -14, 4, 10 }, LE = -22, HD = { -6, 0, 16 * a }, UT = { 4, 0, 8 * a } }
end

-- Up slowly, down at once.
function JOBS.mend(t, ph)
	local c = (t * 1.15 + ph) % 1
	local u = c < 0.62 and ease(c / 0.62) or 1 - ((c - 0.62) / 0.38) ^ 2
	return {
		R = mix({ -58, 14, 4 }, { -128, 6, 10 }, u), RE = mix(-22, -74, u), L = { -66, 14, 0 }, LE = -20, UT = { mix(10, 0, u), 0, mix(5, -6, u) },
		HD = { 8, 0, -6 }, RL = { -20, 0, 8 }, RK = 26, LL = { 12, 0, 8 }, LK = 10, drop = 0.1,
	}
end

function JOBS.lamp(t, ph)
	local a = sin(t * 0.9 + ph)
	return { R = { -142 + 4 * a, 8, 4 }, RE = -16, L = { -30, 16, 6 }, LE = -60, HD = { -22, 0, -4 }, UT = { -4, 0, -4 }, RL = { -4, 0, 3 }, LL = { 4, 0, 3 } }
end

function JOBS.rail(t, ph)
	local a = sin(t * 1.1 + ph)
	return { R = { -50, 6, 6 }, RE = -26, L = { -50, 6, 6 }, LE = -26, UT = { 9 + 2 * a, 0, 0 }, HD = { -2, 0, 10 * sin(t * 0.4 + ph) }, LL = { -10, 0, 4 }, RL = { 8, 0, 4 } }
end

function JOBS.officer(t, ph)
	local a = sin(t * 0.8 + ph)
	return { R = { -6 + 2 * a, -4, 8 }, RE = -12, L = { -6, 30, 12 }, LE = -62, HD = { 2, 0, 18 * sin(t * 0.3 + ph) }, UT = { 0, 0, 4 * a }, RL = { -4, 0, 4 }, LL = { 4, 0, 4 } }
end

function JOBS.stand(t, ph)
	local a = sin(t * 1.2 + ph)
	return { R = { -4 + 2 * a, 0, 5 }, RE = -10, L = { -4 - 2 * a, 0, 5 }, LE = -10, HD = { 0, 0, 14 * sin(t * 0.37 + ph) }, UT = { 1.5 * a, 0, 0 } }
end

-- "Brace": down on one knee, both arms on the rail, head between them.
function JOBS.brace(t, ph)
	return {
		R = { -96, 10, 0 }, RE = -34, L = { -96, 10, 0 }, LE = -34, UT = { 38, 0, 0 }, HD = { 24, 0, 0 },
		RL = { -88, 0, 6 }, RK = 96, LL = { -4, 0, 6 }, LK = 84, drop = 1.05 + 0.02 * sin(t * 9 + ph),
	}
end

function SailorPose.at(job: string, t: number, phase: number): Pose
	return (JOBS[job] or JOBS.stand)(t, phase)
end

function SailorPose.mix(a: Pose, b: Pose, k: number): Pose
	local out: Pose = {}
	for key, rest in REST do
		out[key] = mix(a[key] or rest, b[key] or rest, k)
	end
	return out
end

local rad = math.rad
local function trunk(v: { number }): CFrame
	return CFrame.Angles(-rad(v[1]), 0, 0) * CFrame.Angles(0, rad(v[3]), 0)
end
local function limb(v: { number }, side: number): CFrame
	return CFrame.Angles(0, side * rad(v[2]), 0) * CFrame.Angles(0, 0, side * rad(v[3])) * CFrame.Angles(-rad(v[1]), 0, 0)
end
local function bend(angle: number): CFrame
	return CFrame.Angles(-rad(angle), 0, 0)
end

function SailorPose.place(who: string, pose: Pose, feet: CFrame, out: { CFrame }, n: number): number
	local d = SailorData[who]
	local h, w, at = d.h, d.w, d.parts
	local function get(key: string): any
		return pose[key] or REST[key]
	end
	-- a piece rides its joint: joint now * (middle of the mesh - joint at rest)
	local function put(joint: CFrame, piece: string, x: number, y: number)
		local m = at[piece]
		n += 1
		out[n] = joint * CFrame.new(m[1] - x, m[2] - y, m[3])
	end
	local hip = feet * CFrame.new(0, 3 * h - get("drop"), 0)
	local back = hip * trunk(get("UT"))
	put(hip, "LowerTorso", 0, 3 * h)
	put(back, "UpperTorso", 0, 3 * h)
	put(back * CFrame.new(0, 1.75 * h, 0) * trunk(get("HD")), "Head", 0, 4.75 * h)
	for _, k in { "L", "R" } do
		local s = k == "L" and -1 or 1
		local shoulder = back * CFrame.new(s * 1.45 * w, 1.35 * h, 0) * limb(get(k), s)
		put(shoulder, "UpperArm" .. k, s * 1.45 * w, 4.35 * h)
		put(shoulder * CFrame.new(s * 0.05 * w, -0.85 * h, 0) * bend(get(k .. "E")), "LowerArm" .. k, s * 1.5 * w, 3.5 * h)
	end
	for _, k in { "L", "R" } do
		local s = k == "L" and -1 or 1
		local thigh = hip * CFrame.new(s * 0.5 * w, -0.4 * h, 0) * limb(get(k .. "L"), s)
		put(thigh, "UpperLeg" .. k, s * 0.5 * w, 2.6 * h)
		put(thigh * CFrame.new(0, -1.1 * h, 0) * bend(get(k .. "K")), "LowerLeg" .. k, s * 0.5 * w, 1.5 * h)
	end
	return n
end

return SailorPose
