-- Elysium: BoulderLiving installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[BoulderLivingInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.BoulderLiving', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.BoulderFeet', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: puts a boulder crab's eight feet on the ground that is really there. A foot that stands keeps its spot in the world, however the crab turns or the ground rises.
-- Dependencies: BoulderWay (handed over): every spot a foot will stand on follows from the road, so all players see the same steps, whenever they come.
-- Public: new(parts, tips, info) -> Feet; walk(feet, pose, origin, way, gone, ground) -> landed: { Vector3 }; shuffle(feet, pose, origin, way, u, ground) (on the spot, from how it lay to its first step);
--   stand(feet, pose, origin, share, ground, lifted?, high?) (one foot may be lifted, studs); drop(feet). feet.live: how its body has swayed off the clip (BoulderLiving); feet and claws stay where they are. ground(at) -> the height of the ground there, or nil.
--
-- A leg is three pieces: the last one keeps the lean the clip gives it, the upper two are bent again so that the foot arrives where it has to be.
local BoulderFeet = {}

local CFG = {
	Reach = 0.995, -- how far a leg may stretch, of its full length
	Most = 16, -- studs the ground may lie off the road; farther off is no ground to stand on
	Sink = 0.5, -- studs a standing foot is in the ground
	Lift = 5, -- studs a foot is lifted when it is set down anew on the spot
	Each = 0.4, -- the share of the shuffle one foot takes
}

type Leg = { name: string, names: { string }, arm: { Vector3 }, tip: Vector3, rest: Vector3, lies: Vector3?, turn: number?, spots: { [number]: Vector3 } }
export type Feet = { legs: { Leg }, arms: { Leg }, body: Vector3, info: any, live: CFrame? }
type Ground = (at: Vector3) -> number?

function BoulderFeet.new(parts: { [string]: { parent: string?, pivot: Vector3 } }, tips: { [string]: Vector3 }, info: any): Feet
	local legs, arms = {}, {}
	local body = parts.Body.pivot
	for leg, tip in tips do
		local names, at = { leg .. "_1", leg .. "_2", leg .. "_3" }, { body }
		for i, name in names do at[i + 1] = parts[name].pivot end
		table.insert(legs, { name = leg, names = names, arm = { at[2] - at[1], at[3] - at[2], at[4] - at[3] }, tip = tip - at[4], rest = tip, lies = nil, turn = nil, spots = {} })
	end
	for _, side in { "L", "R" } do
		local names = { "Arm" .. side, "Fore" .. side, "Claw" .. side }
		if not (parts[names[1]] and parts[names[2]] and parts[names[3]]) then continue end
		local a, b, c = parts[names[1]].pivot, parts[names[2]].pivot, parts[names[3]].pivot
		table.insert(arms, { name = names[1], names = names, arm = { a - body, b - a, c - b }, tip = Vector3.zero, rest = c, lies = nil, turn = nil, spots = {} })
	end
	table.sort(legs, function(a, b) -- neighbours never lift together
		local x, y = info.feet[a.name], info.feet[b.name]
		return if x == y then a.name < b.name else x > y
	end)
	return { legs = legs, arms = arms, body = body, info = info, live = nil }
end

-- The shortest turn from one direction to another.
local function between(a: Vector3, b: Vector3): CFrame
	local x, y = a.Unit, b.Unit
	local axis = x:Cross(y)
	local s = axis.Magnitude
	if s < 1e-6 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, x:Dot(y)))
end

-- Bends a leg so that its foot is `by` from where the clip has it.
local function bend(leg: Leg, body: CFrame, pose: { [string]: CFrame }, a: CFrame, b: CFrame, c: CFrame, by: Vector3)
	local A, K, W = a.Position, b.Position, c.Position
	local upper, lower = (K - A).Magnitude, (W - K).Magnitude
	local to = W + by - A
	local far = math.clamp(to.Magnitude, math.abs(upper - lower) * 1.02 + 0.01, (upper + lower) * CFG.Reach)
	local u = to.Unit
	local pole = (K - A) - u * (K - A):Dot(u)
	pole = if pole.Magnitude > 0.01 then pole.Unit else body.UpVector
	local along = (upper * upper + far * far - lower * lower) / (2 * far)
	local knee = A + u * along + pole * math.sqrt(math.max(upper * upper - along * along, 0))
	local wrist = A + u * far
	local r1 = between(K - A, knee - A) * a.Rotation
	local r2 = between(W - K, wrist - knee) * b.Rotation
	local names = leg.names
	pose[names[1]] = body.Rotation:Inverse() * r1 + pose[names[1]].Position
	pose[names[2]] = r1:Inverse() * r2 + pose[names[2]].Position
	pose[names[3]] = r2:Inverse() * c.Rotation + pose[names[3]].Position
end

-- goal(leg, over) -> where the foot has to be, `over` being how high the clip holds it above its own flat ground.
local function each(feet: Feet, pose: { [string]: CFrame }, origin: CFrame, share: number, goal: (leg: Leg, tip: Vector3, over: number) -> Vector3?)
	local plain = origin * CFrame.new(feet.body) * (pose.Body or CFrame.identity)
	local body = if feet.live then plain * feet.live else plain
	local back = if feet.live then plain * body:Inverse() else CFrame.identity
	if feet.live then
		pose.Body = (pose.Body or CFrame.identity) * feet.live
		for _, arm in feet.arms do -- its claws stay where the clip has them, and so do their hitboxes
			local names = arm.names
			if not (pose[names[1]] and pose[names[2]] and pose[names[3]]) then continue end
			local a = CFrame.new(arm.arm[1]) * pose[names[1]]
			local b = a * CFrame.new(arm.arm[2]) * pose[names[2]]
			local c = b * CFrame.new(arm.arm[3]) * pose[names[3]]
			local by = plain * c.Position - body * c.Position
			if by.Magnitude > 0.02 then bend(arm, body, pose, body * a, body * b, body * c, by) end
		end
	end
	for _, leg in feet.legs do
		local names = leg.names
		local p1, p2, p3 = pose[names[1]], pose[names[2]], pose[names[3]]
		if not (p1 and p2 and p3) then continue end
		local a = body * CFrame.new(leg.arm[1]) * p1
		local b = a * CFrame.new(leg.arm[2]) * p2
		local c = b * CFrame.new(leg.arm[3]) * p3
		local tip = back * (c * leg.tip) -- where the clip has it
		local to = goal(leg, tip, origin:PointToObjectSpace(tip).Y)
		if not to then continue end
		local by = tip + (to - tip) * share - c * leg.tip
		if by.Magnitude > 0.02 then bend(leg, body, pose, a, b, c, by) end
	end
end

local function settle(at: Vector3, ground: Ground): Vector3
	local y = ground(at)
	return if y and math.abs(y - at.Y) < CFG.Most then Vector3.new(at.X, y, at.Z) else at
end

-- Where this foot stands in this turn of its legs; the ground is asked once.
local function spot(feet: Feet, leg: Leg, way: any, turn: number, ground: Ground): Vector3
	local found = leg.spots[turn]
	if not found then
		if not (leg.turn and math.abs(turn - (leg.turn :: number)) <= 1) then table.clear(leg.spots) end
		leg.spots[turn - 2] = nil
		found = settle(way:foot(feet.info, leg.name, turn), ground)
		leg.spots[turn] = found
	end
	return found
end

local function lift(at: Vector3, by: number): Vector3
	return at + Vector3.new(0, by, 0)
end

function BoulderFeet.walk(feet: Feet, pose: { [string]: CFrame }, origin: CFrame, way: any, gone: number, ground: Ground): { Vector3 }
	local info, landed = feet.info, {}
	local swing, stride = info.swing, info.stride
	local half = info.way * (stride * (1 - swing) / 2)
	each(feet, pose, origin, 1, function(leg, tip, over)
		local at = info.feet[leg.name] + gone / stride
		local turn = math.floor(at)
		local phase = at - turn
		if phase >= swing then
			local to = spot(feet, leg, way, turn, ground)
			if leg.turn ~= turn then
				if leg.turn == turn - 1 then table.insert(landed, to) end
				leg.turn = turn
			end
			return lift(to, math.clamp(over, -CFG.Sink, 0.3 - CFG.Sink))
		end
		-- in the air: from what the last spot was off the clip's own to what the next one will be
		local mid = Vector3.new(info.mid[leg.name].X, 0, info.mid[leg.name].Z)
		local left = way:at(gone - phase * stride) * (mid - half)
		local down = way:at(gone + (swing - phase) * stride) * (mid + half)
		local u = phase / swing
		local e = u * u * (3 - 2 * u)
		local from, to = spot(feet, leg, way, turn - 1, ground) - left, spot(feet, leg, way, turn, ground) - down
		leg.turn = turn - 1
		return tip + from:Lerp(to, e)
	end)
	return landed
end

local function lies(leg: Leg, origin: CFrame, ground: Ground): Vector3
	local at = leg.lies
	if not at then
		at = settle(origin * Vector3.new(leg.rest.X, 0, leg.rest.Z), ground)
		leg.lies = at
	end
	return at :: Vector3
end

-- Before it sets out every foot is lifted once and put where its first step wants it. u: 0 to 1.
function BoulderFeet.shuffle(feet: Feet, pose: { [string]: CFrame }, origin: CFrame, way: any, u: number, ground: Ground, lifted: string?, high: number?)
	local info, n = feet.info, #feet.legs
	local place: { [string]: number } = {}
	for i, leg in feet.legs do place[leg.name] = (i - 1) / (n - 1) * (1 - CFG.Each) end
	each(feet, pose, origin, 1, function(leg, tip, over)
		local v = math.clamp((u - place[leg.name]) / CFG.Each, 0, 1)
		local at = info.feet[leg.name]
		local from = lift(lies(leg, origin, ground), (if leg.name == lifted then high or 0 else 0) - CFG.Sink)
		local turn = math.floor(at)
		local to: Vector3
		if at - turn >= info.swing then to = lift(spot(feet, leg, way, turn, ground), -CFG.Sink)
		else -- its first step has begun already: it waits in the air
			local mid, half = info.mid[leg.name], info.way * (info.stride * (1 - info.swing) / 2)
			local left = way:at(-(at - turn) * info.stride) * (Vector3.new(mid.X, 0, mid.Z) - half)
			local down = way:at((info.swing - at + turn) * info.stride) * (Vector3.new(mid.X, 0, mid.Z) + half)
			local w = (at - turn) / info.swing
			to = tip + (spot(feet, leg, way, turn - 1, ground) - left):Lerp(spot(feet, leg, way, turn, ground) - down, w * w * (3 - 2 * w))
		end
		leg.turn = if at - turn >= info.swing then turn else turn - 1
		local e = v * v * (3 - 2 * v)
		return from:Lerp(to, e) + Vector3.new(0, CFG.Lift * math.sin(math.pi * e), 0)
	end)
end

-- It stands as it lay. share: 0 leaves the clip as it is, 1 holds every foot to the ground.
function BoulderFeet.stand(feet: Feet, pose: { [string]: CFrame }, origin: CFrame, share: number, ground: Ground, lifted: string?, high: number?)
	each(feet, pose, origin, share, function(leg) return lift(lies(leg, origin, ground), (if leg.name == lifted then high or 0 else 0) - CFG.Sink) end)
end

function BoulderFeet.drop(feet: Feet)
	for _, leg in feet.legs do
		leg.lies, leg.turn = nil, nil
		table.clear(leg.spots)
	end
end

return BoulderFeet
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.BoulderPoses', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a boulder crab looks at a moment on this client: a boulder, the crab breaking out of it, standing, on its way to the sea with every foot on the ground that is there.
-- Dependencies: BoulderData, BoulderRig, BoulderClips, BoulderFeet, BoulderLiving, BoulderWay, BoulderDust, CreatureClips, CreatureData, QualityService. CreaturePoses.Boulder<Name> are made here.
-- Public: of(kind) -> { Parts, new, wait, update } as CreaturePoses describes them; wait(body, dist, ahead) -> seconds between two pictures now, or nil: none (CreatureClient asks, boulder/patches.py).
--
-- The model carries Mode (roam or asleep, waking, idle, walking), At, and Site, if it lies at one of BoulderSites. All else follows from the time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("BoulderData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("BoulderRig")) :: any
local BOOKS = require(ReplicatedStorage:WaitForChild("BoulderClips")) :: any
local FEET = require(ReplicatedStorage:WaitForChild("BoulderFeet")) :: any
local LIVING = require(ReplicatedStorage:WaitForChild("BoulderLiving")) :: any
local WAY = require(ReplicatedStorage:WaitForChild("BoulderWay")) :: any
local DUST = require(ReplicatedStorage:WaitForChild("BoulderDust")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local VIEW = (require(ReplicatedStorage:WaitForChild("CreatureData")) :: any).View
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local LOOK, LIFE = DATA.Look, DATA.Life
-- what shows close by, asleep and awake, and far off, where all of it is one mesh
local ASLEEP = { Main = true, Top = true, Trees = true, Glow = true }
local AWAKE = { Main = true, Top = true, Trees = true, Glow = true, Limbs = true }
local WHOLE = { Main = true }

local BoulderPoses = {}

local function ground(at: Vector3): number?
	return (DUST.ground(at))
end

function BoulderPoses.of(kind: string): any
	local who = DATA.Who[kind]
	local rig, info = RIG[who], BOOKS.Info[who]
	local frames = info.frames
	local Looks = { Parts = rig.Body }

	function Looks.new(seed: number): any
		return { pose = {}, mix = CLIPS.mix(), feet = FEET.new(rig.Body, rig.Feet, info), living = LIVING.new(rig.Body, info, #kind * 7 + string.byte(kind, 8)), mode = "", idle = 0, seed = seed }
	end

	function Looks.wait(body: any, dist: number, ahead: number): number?
		local own, mode = body.own, body.model:GetAttribute("Mode")
		own.dist = dist
		if dist > LOOK.Far then return nil end
		if mode == "roam" or mode == "asleep" then return 1 / LOOK.SleepHz end
		if ahead < -body.wide then return 1 / LOOK.SleepHz end -- behind the camera
		return 1 / (if dist < LOOK.Close then VIEW.NearHz[QualityService.GetLevel()] or 240 elseif dist < LOOK.Way then LOOK.WayHz else LOOK.FarHz)
	end

	local function raise(body: any, at: Vector3, strength: number)
		if (body.own.dist or 0) > LOOK.Dust then return end
		local y, colour = DUST.ground(at)
		DUST.puff(Vector3.new(at.X, y or at.Y, at.Z), strength, colour)
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any, number?, number?)
		local own, state, model = body.own, body.state, body.model
		local pose, feet = state.pose, state.feet
		local mode = model:GetAttribute("Mode")
		local site = model:GetAttribute("Site")
		if not own.lay or mode == "roam" or mode == "asleep" then own.lay = body.root.CFrame * CFrame.new(0, -body.lift, 0) end
		if not own.way or own.site ~= site then own.site, own.way = site, (site and WAY.of(site)) or WAY.ahead(who, own.lay) end
		local way, origin, fade = own.way, own.lay, nil
		if site and mode ~= "roam" then origin = way:lies() end -- not where the network last moved it
		if mode == "roam" then mode = "asleep" end

		if mode ~= state.mode then
			if mode == "asleep" or mode == "waking" then FEET.drop(feet) end
			CLIPS.start(state.mix, math.max(LOOK.Mix[mode] or 0, 0.001))
			-- whoever comes late does not see what has long passed
			state.dust, state.mode = since, mode
		end

		local near = (own.dist or 0) < LOOK.Way -- farther off nobody sees it breathe
		feet.live = nil
		if mode == "asleep" then
			if not own.still then
				own.still = {}
				BOOKS.of(who).body:sample("Asleep", 0, own.still)
			end
			for name, cf in own.still do pose[name] = cf end
			CLIPS.apply(state.mix, pose, 1)
		elseif mode == "waking" then
			BOOKS.of(who).body:sample("Wake", math.min(since * 60, frames.Wake), pose)
			CLIPS.apply(state.mix, pose, 1)
			for _, event in info.dust do
				if event[1] > state.dust and event[1] <= since then raise(body, origin * event[2], event[3]) end
			end
			state.dust = since
		elseif mode == "idle" then
			BOOKS.of(who).body:sample("Idle", (since * 60) % frames.Idle, pose)
			CLIPS.apply(state.mix, pose, dt)
			local u = math.clamp(since / LOOK.Upright, 0, 1)
			u = u * u * (3 - 2 * u)
			origin = origin:Lerp(way:at(0), u)
			local foot, high
			if near then
				feet.live = LIVING.body(state.living, since, nil, u)
				foot, high = LIVING.foot(state.living, since)
				state.stood = since
				LIVING.dress(state.living, pose, since, nil, u)
			end
			FEET.stand(feet, pose, origin, u, ground, foot, high)
		else
			local gone = way:gone(since - LIFE.Set)
			origin = way:at(gone) * CFrame.new(0, -(LOOK.Low[who] or 0) * math.clamp(since / LIFE.Set, 0, 1), 0)
			BOOKS.of(who).body:sample("Walk", gone / (info.stride * info.turns) % 1 * frames.Walk, pose)
			CLIPS.apply(state.mix, pose, dt)
			local on = since - LIFE.Set
			if near then -- it comes out of its standing, into its stride
				local w = math.clamp(since / LIFE.Set, 0, 1)
				w = w * w * (3 - 2 * w)
				feet.live = LIVING.body(state.living, since, math.max(gone, 0), w)
				if state.stood and w < 1 then
					feet.live = LIVING.body(state.living, state.stood + since, nil, 1 - w) * feet.live
					LIVING.dress(state.living, pose, state.stood + since, nil, 1 - w)
				end
				LIVING.dress(state.living, pose, since, math.max(gone, 0), w)
			end
			if on < 0 then
				local foot, high
				if near and state.stood then foot, high = LIVING.foot(state.living, state.stood + since) end
				FEET.shuffle(feet, pose, origin, way, since / LIFE.Set, ground, foot, high)
			else
				for _, at in FEET.walk(feet, pose, origin, way, gone, ground) do
					if gone < way.sea then raise(body, at, if who == "Young" then 0.5 else 1.1) end
				end
			end
			local left = way:seconds() + LIFE.Set - since
			fade = math.clamp(1 - left / LOOK.Under, 0, 1)
		end
		own.origin, own.mode, own.since = origin, mode, since

		local main = body.meshes.shapes.Main
		local shapes = if main and main.detail ~= "Near" then WHOLE elseif mode == "asleep" then ASLEEP else AWAKE
		return pose, origin, shapes, nil, if body.hum.Health > 0 then fade else nil
	end

	return Looks
end

return BoulderPoses
]=] })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("BoulderLivingInstallBackup") or Instance.new("Folder")
backup.Name = "BoulderLivingInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("BoulderLivingInstallReport") or Instance.new("StringValue")
rv.Name = "BoulderLivingInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[BoulderLivingInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

