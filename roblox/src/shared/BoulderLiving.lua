--!strict
-- Purpose: what keeps a boulder crab alive on top of its clips: its weight goes over from side to side, it breathes, every footfall goes through its shell, feelers, eyes, mouth and trees follow late and never together.
-- Dependencies: none (maths only). All of it follows from the time and the way it has gone, so every player sees the same.
-- Public: new(parts, info, seed) -> Living; body(living, t, gone) -> CFrame laid on its body bone (gone: studs on its way, nil while it stands); foot(living, t) -> leg, studs that foot is lifted (standing);
--   dress(living, pose, t, gone, w): the small parts. t: seconds in this mode; w: 0 to 1, how much of it.
local BoulderLiving = {}

local CFG = {
	Tall = 21, -- studs from ground to shell of the crab these numbers are made for; the others by their size
	Stand = { Side = 2.8, Ahead = 1.8, Down = 0.9, Roll = 0.034, Pitch = 0.028, Yaw = 0.02, Every = { 5.6, 7.9 }, Over = 2.8 }, -- studs and radians its weight goes over; about how often (sideways, ahead); seconds it takes
	Breath = { Long = 6.2, Up = 0.5, Pitch = 0.009 },
	Foot = { Every = 7.4, From = 2.4, To = 5.2, Lean = 2.2, Before = 0.9, High = 6 }, -- now and then one foot is lifted, studs high: when within that time; studs the body goes off it, seconds before
	Fall = { Down = 0.8, Tilt = 0.015, Time = 0.17 }, -- what one footfall does: studs, radians, seconds until it is deepest
	Walk = { Side = 1.1, Yaw = 0.012, Pitch = 0.008 },
	Trees = { Late = 0.5, More = 3.2, Wind = 0.014 }, -- seconds they come after the shell, and how much farther they swing
	Feel = { Sway = 0.2, Late = 0.32, More = 1.5, Flick = 0.34, Every = 4.7 },
	Eyes = { Yaw = 0.34, Nod = 0.14, Every = 2.6, Over = 0.3 },
	Mouth = { Chew = 0.13, Fast = 6.4 },
	Claws = { Turn = 0.045, Open = 0.2, Every = 6.1 },
}

type Leg = { name: string, side: number, ahead: number, at: number }
export type Living = { seed: number, size: number, info: any, legs: { Leg }, trees: { string } }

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
local function stays(t: number, seed: number, every: number, over: number): number
	local i = math.floor(t / every)
	local begins = (i + 0.45 * hash(i * 3.7 + seed)) * every
	if t < begins then i -= 1 begins = (i + 0.45 * hash(i * 3.7 + seed)) * every end
	local function place(k: number): number -- mostly over to the other side
		return (if k % 2 == 0 then 1 else -1) * (0.3 + 0.7 * hash(k * 9.1 + seed)) * (if hash(k * 5.3 + seed) < 0.18 then -0.4 else 1)
	end
	local a, b = place(i - 1), place(i)
	return a + (b - a) * soft((t - begins) / over)
end

-- A short beat now and then: 0 for the most part, one sweep up and down when it comes.
local function beat(t: number, seed: number, every: number, long: number): number
	local i = math.floor(t / every)
	local u = (t - (i + hash(i * 2.9 + seed) * (1 - long / every)) * every) / long
	return if u <= 0 or u >= 1 then 0 else math.sin(math.pi * u) ^ 2
end

function BoulderLiving.new(parts: { [string]: { parent: string?, pivot: Vector3 } }, info: any, seed: number): Living
	local legs, trees = {}, {}
	for name, at in info.feet do
		local hip = parts[name .. "_1"].pivot
		table.insert(legs, { name = name, side = math.sign(hip.X), ahead = -hip.Z / 16, at = at })
	end
	table.sort(legs, function(a, b) return a.name < b.name end)
	for name in parts do if string.sub(name, 1, 4) == "Tree" then table.insert(trees, name) end end
	table.sort(trees)
	return { seed = seed % 89, size = parts.Body.pivot.Y / CFG.Tall, info = info, legs = legs, trees = trees }
end

-- Which foot is lifted at this moment of its standing, how high (0 to 1), and how far the body has gone off it.
local function lifted(living: Living, t: number): (Leg, number, number)
	local F = CFG.Foot
	local i = math.floor(t / F.Every)
	local u = t - i * F.Every
	local from, to = F.From + hash(i + living.seed) * 0.8, F.To + hash(i * 7 + living.seed) * 1.2
	local leg = living.legs[1 + math.floor(hash(i * 13.7 + living.seed) * #living.legs)]
	local up = soft((u - from) / 0.9) * (1 - soft((u - to + 0.7) / 0.7))
	return leg, up, soft((u - from + F.Before) / 1.3) * (1 - soft((u - to) / 1.1))
end

function BoulderLiving.foot(living: Living, t: number): (string, number)
	local leg, up = lifted(living, t)
	return leg.name, up * CFG.Foot.High * living.size
end

-- sideways, up, back (studs); nose up, turned, rolled (radians)
local function sways(living: Living, t: number, gone: number?): (number, number, number, number, number, number)
	local s, seed = living.size, living.seed
	if not gone then
		local S, B = CFG.Stand, CFG.Breath
		local side, ahead = stays(t, seed, S.Every[1], S.Over), stays(t, seed + 31, S.Every[2], S.Over * 1.2)
		local air = math.sin(2 * math.pi * (t / B.Long + 0.13 * math.sin(t * 0.37 + seed)))
		local leg, _, off = lifted(living, t)
		local x = (side * S.Side - leg.side * off * CFG.Foot.Lean) * s
		return x, (air * B.Up - S.Down * math.abs(side)) * s, (-ahead * S.Ahead + leg.ahead * off * 0.5) * s,
			-ahead * S.Pitch + air * B.Pitch, drift(t * 0.21, seed + 5) * S.Yaw, -side * S.Roll - leg.side * off * 0.008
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
			turn(pose, "Fing" .. side, 0, way * beat(t, own + 19, C.Every, 1.1) * C.Open * w, 0)
		end
	end
end

return BoulderLiving
