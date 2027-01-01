--!strict
-- Purpose: what keeps a boulder crab alive on top of its clips: its weight goes over from side to side, the shell sinking and rolling onto the loaded legs; it breathes, puts a claw down, feels for the ground with a foot, every footfall goes through its shell, feelers, eyes, mouth and trees follow late and never together.
-- Dependencies: none (maths only). All of it follows from the time and the way it has gone, so every player sees the same.
-- Public: new(parts, info, seed, free?) -> Living (free: 1, or less for legs that are stretched as they stand); body(living, t, gone) -> CFrame laid on its body bone (gone: studs on its way, nil while it stands); foot(living, t, out) fills in leg, high, by: the foot that is off the ground (standing);
--   claw(living, t, side, out) fills in by (studs off the clip), press (0 to 1: on the ground), key (which hold); landed(living, from, to) -> what came down between two moments: { kind, side or leg, strength };
--   dress(living, pose, t, gone, w): the small parts. t: seconds in this mode; w: 0 to 1, how much of it.
local BoulderLiving = {}

local CFG = {
	Leg = 73, -- studs, a leg stretched out, of the crab these numbers are made for; the others by their size
	Stand = { Side = 4.6, Ahead = 2.2, Down = 2.6, Roll = 0.115, Pitch = 0.034, Yaw = 0.03, Every = { 5.6, 7.9 }, Over = 3.1, Late = 0.45, Rock = 0.22 }, -- studs and radians its weight goes over; about how often (sideways, ahead); seconds it takes; seconds the sinking comes after the going over; how far it gives once more when the weight is there
	Breath = { Long = 6.2, Up = 0.5, Pitch = 0.009 },
	Foot = { Every = 9.7, From = 2.2, To = 7, Lean = 2.2, Before = 0.9, High = 6, Feel = { 2, 4.5 } }, -- now and then one foot is lifted, studs high: when within that time; studs the body goes off it, seconds before; studs off its spot it feels for the ground
	Hand = { Every = 11.3, Over = 2.4, Down = 0.58, By = { 3.5, 3, 4 }, Lean = 0.016 }, -- its claws: seconds in one place, and on the way to it; how often that is the ground; studs about in the air; radians the body leans on it
	Fall = { Down = 1.1, Tilt = 0.02, Time = 0.17 }, -- what one footfall does: studs, radians, seconds until it is deepest
	Walk = { Side = 1.8, Yaw = 0.012, Pitch = 0.008 },
	Trees = { Late = 0.75, More = 2.2, Wind = 0.018 }, -- seconds they come after the shell, and how much farther they swing
	Feel = { Sway = 0.2, Late = 0.32, More = 1.5, Flick = 0.34, Every = 4.7 },
	Eyes = { Yaw = 0.34, Nod = 0.14, Every = 2.6, Over = 0.3 },
	Mouth = { Chew = 0.13, Fast = 6.4 },
	Claws = { Turn = 0.07, Open = 0.3, Every = 3.7 },
}

type Leg = { name: string, side: number, ahead: number, at: number }
export type Living = { seed: number, size: number, info: any, legs: { Leg }, trees: { string }, free: number }

local function hash(x: number): number
	local v = math.sin(x * 127.1 + 311.7) * 43758.5453
	return v - math.floor(v)
end

local function soft(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end

-- Wanders between -1 and 1.
local function drift(t: number, seed: number): number
	local i = math.floor(t)
	local a, b = hash(i + seed * 17.3), hash(i + 1 + seed * 17.3)
	return (a + (b - a) * soft(t - i)) * 2 - 1
end

-- Goes somewhere, stays there, goes somewhere else: about `every` seconds apart, never evenly.
-- Also says when it was there, and where it came from.
local function stays(t: number, seed: number, every: number, over: number): (number, number, number)
	local i = math.floor(t / every)
	local begins = (i + 0.45 * hash(i * 3.7 + seed)) * every
	if t < begins then i -= 1 begins = (i + 0.45 * hash(i * 3.7 + seed)) * every end
	local function place(k: number): number -- mostly over to the other side
		return (if k % 2 == 0 then 1 else -1) * (0.55 + 0.45 * hash(k * 9.1 + seed)) * (if hash(k * 5.3 + seed) < 0.18 then -0.4 else 1)
	end
	local a, b = place(i - 1), place(i)
	return a + (b - a) * soft((t - begins) / over), begins + over, b - a
end

-- A short beat now and then: 0 for the most part, one sweep up and down when it comes.
local function beat(t: number, seed: number, every: number, long: number): number
	local i = math.floor(t / every)
	local u = (t - (i + hash(i * 2.9 + seed) * (1 - long / every)) * every) / long
	return if u <= 0 or u >= 1 then 0 else math.sin(math.pi * u) ^ 2
end

function BoulderLiving.new(parts: { [string]: { parent: string?, pivot: Vector3 } }, info: any, seed: number, free: number?): Living
	local legs, trees, long = {}, {}, 0
	for name, at in info.feet do
		local hip, knee, ankle = parts[name .. "_1"].pivot, parts[name .. "_2"].pivot, parts[name .. "_3"].pivot
		long += ((knee - hip).Magnitude + (ankle - knee).Magnitude) * 1.3 -- and the last piece, about
		table.insert(legs, { name = name, side = math.sign(hip.X), ahead = -hip.Z / 16, at = at })
	end
	table.sort(legs, function(a, b) return a.name < b.name end)
	for name in parts do if string.sub(name, 1, 4) == "Tree" then table.insert(trees, name) end end
	table.sort(trees)
	return { seed = seed % 89, size = long / math.max(1, #legs) / CFG.Leg, info = info, legs = legs, trees = trees, free = free or 1 }
end

-- Which foot is lifted, from when to when, and how far the body has gone off it.
local function lifted(living: Living, t: number): (Leg, number, number, number, number)
	local F = CFG.Foot
	local i = math.floor(t / F.Every)
	local from, to = F.From + hash(i + living.seed) * 0.8, F.To + hash(i * 7 + living.seed) * 1.4
	local leg = living.legs[1 + math.floor(hash(i * 13.7 + living.seed) * #living.legs)]
	local u = t - i * F.Every
	return leg, i * F.Every + from, i * F.Every + to, soft((u - from + F.Before) / 1.3) * (1 - soft((u - to + 0.3) / 1.2)), i
end

-- share of the time, share of the height, which of its two spots it is at, how far
local FEELS = { { 0, 0, 1, 0 }, { 0.2, 1, 1, 0.5 }, { 0.38, 0.07, 1, 1 }, { 0.44, 0.07, 1, 1 }, { 0.55, 0.42, 1, 0.6 }, { 0.68, 0.07, 2, 1 }, { 0.75, 0.07, 2, 1 }, { 0.87, 0.4, 2, 0.25 }, { 1, 0, 2, 0 } }

-- It lifts a foot, touches the ground here and there with the tip, and puts it down where it stood.
function BoulderLiving.foot(living: Living, t: number, out: any)
	local F, s = CFG.Foot, living.size
	local leg, from, to, _, i = lifted(living, t)
	out.leg, out.high, out.by = leg.name, 0, Vector3.zero
	local u = (t - from) / (to - from)
	if u <= 0 or u >= 1 then return end
	local function off(key: { number }): Vector3
		local way = hash(i * 3.3 + key[3] * 7.7 + living.seed) * 2 * math.pi
		return Vector3.new(math.cos(way), 0, math.sin(way)) * (F.Feel[1] + (F.Feel[2] - F.Feel[1]) * hash(i + key[3] * 2.1)) * key[4] * s
	end
	for k = 2, #FEELS do
		local a, b = FEELS[k - 1], FEELS[k]
		if u > b[1] then continue end
		local e = (u - a[1]) / (b[1] - a[1])
		e = e * e * (3 - 2 * e)
		out.high, out.by = (a[2] + (b[2] - a[2]) * e) * F.High * s, off(a):Lerp(off(b), e)
		return
	end
end

-- Where a claw is in its hold number k: on the ground, or somewhere in the air.
local function hold(living: Living, k: number, own: number): (Vector3, number)
	local B, s = CFG.Hand.By, living.size
	if hash(k * 4.3 + own) < CFG.Hand.Down then return Vector3.new(hash(k + own) * 2 - 1, 0, hash(k * 2.2 + own) * 2 - 1) * 2 * s, 1 end
	return Vector3.new((hash(k + own) * 2 - 1) * B[1], hash(k * 1.7 + own) * B[2], (hash(k * 2.2 + own) * 2 - 1) * B[3]) * s, 0
end

-- which hold it is in, since when, and from when on it is there
local function holds(living: Living, t: number, side: string): (number, number, number, number)
	local H = CFG.Hand
	local own = living.seed + (if side == "L" then 3 else 57)
	local late = t + (if side == "L" then 0 else H.Every * 0.47) -- never both at once
	local k = math.floor(late / H.Every)
	local begins = (k + 0.4 * hash(k * 6.1 + own)) * H.Every
	if late < begins then k -= 1 begins = (k + 0.4 * hash(k * 6.1 + own)) * H.Every end
	return k, late - begins, begins - late + t + H.Over, own
end

function BoulderLiving.claw(living: Living, t: number, side: string, out: any)
	local k, since, _, own = holds(living, t, side)
	local a, was = hold(living, k - 1, own)
	local b, now = hold(living, k, own)
	local u = math.clamp(since / CFG.Hand.Over, 0, 1)
	local e = soft(u)
	out.by = a:Lerp(b, e) + Vector3.new(0, math.sin(math.pi * u) ^ 2 * 2.5 * living.size, 0)
	out.press = if since > CFG.Hand.Over then now elseif now == 1 and was == 1 then 1 - soft(u * 2.6) * (1 - soft(u * 2.6 - 1.6)) elseif now == 1 then soft(u ^ 1.5) else was * (1 - soft(u * 1.8))
	out.key = if now == 1 and (was == 0 or u > 0.5) then k else k - 1
end

-- What came down after one moment and up to another; for what falls off the shell, and the dust.
function BoulderLiving.landed(living: Living, before: number, t: number): { any }
	local out = {}
	local S = CFG.Stand
	local _, there, way = stays(t, living.seed, S.Every[1], S.Over)
	local at = there - S.Over * 0.22 + S.Late -- the weight arrives
	if at > before and at <= t and math.abs(way) > 0.5 then table.insert(out, { kind = "weight", side = math.sign(way), strength = math.min(1, math.abs(way) / 1.6) }) end
	local leg, _, to = lifted(living, t)
	if to > before and to <= t then table.insert(out, { kind = "foot", leg = leg.name, side = leg.side, strength = 0.5 }) end
	for _, side in { "L", "R" } do
		local k, _, down, own = holds(living, t, side)
		local _, now = hold(living, k, own)
		if now == 1 and down > before and down <= t then table.insert(out, { kind = "claw", arm = side, side = if side == "L" then -1 else 1, strength = 0.6 }) end
	end
	return out
end

local HAND: any = {} -- used again and again

-- sideways, up, back (studs); nose up, turned, rolled (radians)
local function sways(living: Living, t: number, gone: number?): (number, number, number, number, number, number)
	local s, seed = living.size, living.seed
	if not gone then
		local S, B = CFG.Stand, CFG.Breath
		local side = stays(t, seed, S.Every[1], S.Over)
		local sunk, there, way = stays(t - S.Late, seed, S.Every[1], S.Over)
		local ahead = stays(t, seed + 31, S.Every[2], S.Over * 1.2)
		local past = math.max(t - S.Late - there + S.Over * 0.25, 0)
		sunk += way * 0.5 * S.Rock * math.sin(past * 3.4) * math.exp(-past * 1.5) -- it gives once more, and comes back
		local air = math.sin(2 * math.pi * (t / B.Long + 0.13 * math.sin(t * 0.37 + seed)))
		local leg, _, _, off = lifted(living, t)
		local lean = 0
		for _, arm in { "L", "R" } do
			local hand = HAND
			BoulderLiving.claw(living, t, arm, hand)
			lean += hand.press
		end
		local x = (side * S.Side * living.free - leg.side * off * CFG.Foot.Lean) * s
		return x, (air * B.Up - S.Down * math.abs(sunk)) * s, (-(ahead * living.free + lean * 0.4) * S.Ahead + leg.ahead * off * 0.5) * s,
			-ahead * S.Pitch + air * B.Pitch - lean * CFG.Hand.Lean, drift(t * 0.21, seed + 5) * S.Yaw, -sunk * S.Roll * living.free - leg.side * off * 0.012
	end
	local F, W, info = CFG.Fall, CFG.Walk, living.info
	local round = info.stride / info.speed -- seconds from one fall of a foot to the next of the same foot
	local time = math.min(F.Time, round * 0.09)
	local down, roll, pitch = 0, 0, 0
	for _, leg in living.legs do
		local age = ((leg.at + gone / info.stride - info.swing) % 1) * round / time
		local hit = age * math.exp(1 - age)
		down += hit
		roll -= hit * leg.side
		pitch -= hit * leg.ahead
	end
	local soften = math.min(1, round / 1.5) -- who trips along does not stamp
	return drift(t * 0.4, seed) * W.Side * s, -down * F.Down * s * soften, 0,
		pitch * F.Tilt * soften + drift(t * 0.31, seed + 9) * W.Pitch, drift(t * 0.27, seed + 5) * W.Yaw, roll * F.Tilt * soften
end

function BoulderLiving.body(living: Living, t: number, gone: number?, w: number): CFrame
	local x, y, z, pitch, yaw, roll = sways(living, t, gone)
	return CFrame.new(x * w, y * w, z * w) * CFrame.Angles(pitch * w, yaw * w, roll * w)
end

local function turn(pose: { [string]: CFrame }, name: string, x: number, y: number, z: number)
	local cf = pose[name]
	if cf then pose[name] = CFrame.Angles(x, y, z) * cf.Rotation + cf.Position end
end

function BoulderLiving.dress(living: Living, pose: { [string]: CFrame }, t: number, gone: number?, w: number)
	local seed = living.seed
	-- trees and feelers come after the shell
	local T = CFG.Trees
	local _, _, _, pitch, _, roll = sways(living, t, gone)
	local past = math.max(t - T.Late, 0)
	local _, _, _, wasPitch, _, wasRoll = sways(living, past, gone and gone - (t - past) * living.info.speed)
	local nod, lean = (wasPitch - pitch) * T.More, (wasRoll - roll) * T.More
	for i, name in living.trees do
		turn(pose, name, (nod + drift(t * 0.5, seed + i * 3) * T.Wind) * w, 0, (lean + drift(t * 0.43, seed + i * 5) * T.Wind) * w)
	end
	local F, E, M, C = CFG.Feel, CFG.Eyes, CFG.Mouth, CFG.Claws
	for i, side in { "L", "R" } do
		local own = seed + i * 41
		local way = if i == 1 then 1 else -1
		local function feeler(at: number): (number, number)
			return drift(at * 0.62, own) * F.Sway + beat(at, own, F.Every, 0.7) * F.Flick, drift(at * 0.5, own + 7) * F.Sway
		end
		local a, b = feeler(t)
		turn(pose, "FeelA" .. side, (a + nod) * w, b * w, lean * w)
		a, b = feeler(t - F.Late)
		turn(pose, "FeelB" .. side, (a + nod) * F.More * w, b * F.More * w, 0)
		turn(pose, "Eye" .. side, stays(t, own + 3, E.Every * 1.3, E.Over) * E.Nod * w, stays(t, own, E.Every, E.Over) * E.Yaw * w, 0)
		local chews = soft(drift(t * 0.24, seed + 77) * 1.6 + 0.3)
		turn(pose, "Mouth" .. side, 0, way * chews * M.Chew * (0.5 + 0.5 * math.sin(t * M.Fast + i * 2.2 + math.sin(t * 1.7))) * w, 0)
		if not gone then
			turn(pose, "Claw" .. side, 0, drift(t * 0.3, own + 13) * C.Turn * w, 0)
			turn(pose, "Fing" .. side, 0, way * (beat(t, own + 19, C.Every, 1.1) + 0.35 * beat(t, own + 23, C.Every * 0.63, 0.5)) * C.Open * w, 0)
		end
	end
end

return BoulderLiving
