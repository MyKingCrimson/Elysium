--!strict
-- Purpose: the Elder Mind on its legs: it crawls out of its shell, walks with its whole body, thrusts four lances and stamps with its forelegs.
-- Dependencies: MotionMath, BoneRig, LegGait, StrikeFlow, EyeCluster.
-- Public: new(parts) -> state; update(state, dt, input) -> pose (bone -> Transform); state.shine, state.beads, state.puffs; Moves; BirthSeconds.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local RIG = require(script.Parent:WaitForChild("BoneRig")) :: any
local GAIT = require(script.Parent:WaitForChild("LegGait")) :: any
local FLOW = require(script.Parent:WaitForChild("StrikeFlow")) :: any
local EYES = require(script.Parent:WaitForChild("EyeCluster")) :: any

export type Input = {
	mode: string?, -- "still" or "fighting"
	walk: Vector3?, -- studs a second it goes over the ground, in its own axes
	turn: number?, -- radians a second, + to its left
	look: Vector3?, -- who it watches and aims at, in its own axes
	birth: number?, -- seconds since the shell burst
	move: string?, frame: number?, -- a name in Moves and its frame, 60 a second
}
export type Move = { frames: number, hit: { number }, strike: number, lances: { { arm: number, at: number } }?, rear: number, wide: number }

local ElderMotion = {}

local CFG = {
	Floor = -14, Hangs = 0.8, -- Hangs: at rest its foreleg claws hang this far over the ground
	-- LegGait's: studs a foot stays down for, share of a stride it is up, seconds a stride, studs a foot lifts
	Far = 5, Stride = 8, Longer = 0.13, Longest = 10, Air = 0.45, RushAir = 0.13, Pace = { 0.5, 1.9 }, WalkHigh = 2.6, StepHigh = 2.4, Middle = 0, Settle = 0.4, Toe = 5, -- Longer: studs more for every stud a second, up to Longest; RushAir: how much more of a stride they are up in a burst. Settle: seconds a step takes when it stands. Toe: degrees a foot tips as it lifts, for each stud
	OverHigh = 6.5, -- as it climbs out of its shell
	Breath = 6.5,
	-- the body as it walks: studs and degrees; every part a little after the one before it, from the hood to the end of the tail
	-- It swims: the legs serve the body. Its head keeps to one smooth line, never in the rhythm of its steps
	Sway = 1.3, Roll = 2.4, Bank = 9, Yaw = 4.5, Surge = 0.5, Later = 0.75,
	Spine = { Tail1 = { 3, 7 }, Tail2 = { 5, 9 }, Tail3 = { 6, 11 }, TailEnd = { 7, 13 }, Waist = { 3, 5 }, Chest = { 3.5, 5 }, Neck = { 4, 0 }, Hood = { 5, 0 } }, -- degrees up and down, and to the side
	Bend = { Tail1 = -5, Tail2 = -7, Tail3 = -8, TailEnd = -9, Waist = 5, Chest = 7, Neck = 8, Hood = 6 }, -- degrees in a bend: its head turns first, then one part after the other
	BendLater = { 7, 1.4 }, -- how fast the head turns into a bend, and how fast the end of its tail does
	Steady = 2.2, SteadyBy = Vector3.new(0.95, 1, 0.95), -- how fast the line of its head follows; how much of everything else is taken out of it
	Rush = { 15, 27, Low = 2.4, Calm = 0.45, Rise = 1.3 }, -- a burst: from and to which speed; studs it goes lower; how much of its waves is left out, it is stretched; how slowly it comes up again
	Prowl = 1.4, -- studs it goes lower when it hunts
	-- a strike runs through it like a whip, from the end of its tail to its head: degrees each part coils to the side, frames from part to part
	Coil = { Tail1 = -9, Tail2 = -12, Tail3 = -13, TailEnd = -14, Waist = 2, Chest = 3, Neck = 2, Hood = 2 }, CoilLater = 2.4, Lunge = 2.4,
	Crest = { Tail1 = -6, Tail2 = -8, Tail3 = -8, TailEnd = -8, Waist = 3, Chest = 4, Neck = 0, Hood = 0 }, -- degrees its back lifts as that whip goes by
	Arch = { Tail1 = -4, Tail2 = -7, Tail3 = -8, TailEnd = -9, Waist = 5, Chest = 6, Neck = 0, Hood = 0 }, -- degrees more it bends like a bow as it draws itself up
	Rest = 0.6, -- how much of its up and down is left when it only breathes
	Heed = { Neck = 2, Hood = 6, Head = 18 }, -- degrees it turns to whoever it watches
	Give = 0.85, GiveMost = 32, -- a foot leans to where its hip has gone: the share of the way its leg need not stretch, and degrees at most
	Crouch = 6, Out = { 0.9, 3.4 }, -- born: studs it lies lower, and between which seconds it stands up
	Tuck = { 0.3, 1.5, Tail = 31, Claw = Vector3.new(5, 0, 11), Foot = Vector3.new(5, 0, -8), Step = 2.5, Wide = 48 }, -- as the shell bursts it lies folded up inside: seconds from when to when it unfolds; degrees a part of its tail curls in; studs its foreleg claws and its last feet are pulled in, and how high those step out; degrees a lance swings out to its side on its way
	Plate = 1.5, PlateWave = 2.5, PlateWary = 4, PlateMax = 12,
	Bow = { Breath = 2.5, Wide = 4, Rim = 0, Along = 1.2, Under = 1, Near = 1.2, Hang = 14, Apart = 5, Sink = 1.8, Deep = 45 }, -- degrees the halves of the shell at its chest part: with a breath, and before a strike
	Within = 2, Elbow = { Room = 0.5, Most = 1.2 }, -- studs a foreleg may stand further in than at rest before it steps; studs its elbow may come nearer to the middle before it swings out, and how far at most, radians
	Knead = 0.22, KneadTime = 3.2,
	Mane = { Speed = 5, Damp = 0.4, Drag = 1.5, Wave = 9, Fast = 8 }, -- how the feelers on its neck stream back: spring, degrees for each stud a second, degrees they wave, seconds a wave takes... turned faster as it runs
	Beat = 1.9, Second = 0.32, -- seconds between two double beats of the light in its seams
	Weave = 10, WeaveTime = 4.4, Fold = 2.2, -- Fold: how fast the upper two are laid back over its shoulders and the lower two curled under its chin when it sets off; Weave: degrees they weave, seconds
	Back = 1, Past = 0.06, Tight = 34, Tremble = 2.5, -- how far it draws back before its lances fly, against how far it goes along; share of its way a lance goes past; degrees its end draws in, and trembles, as the strike comes nearer
	-- a lance goes round its eyes, never over them: studs each eye reaches from the middle of its rim (the last number: all later ones), how thick a lance is link by link, how soon it begins to give way
	Rims = { 1.05, 0.9, 0.75, 0.65, 0.55, 0.45 }, Thick = { 0.95, 0.9, 0.8 }, GiveWay = 5,
	Follow = { 0.5, 0.8 }, -- how far its first links go along with a strike: the rest bends round them to whoever it aims at, so it comes over its face, not through it
	Dust = 1.3, Ring = 30, StepDust = 0.5, -- seconds the dust of a stamp runs, how far (in the game this is the reach of the hit: the ring shows it, to the stud); seconds the dust of a step hangs
}
ElderMotion.BirthSeconds = 4

-- Each builds up all the way to `strike`, first fast, then slower and tighter, and never hangs still.
-- rear: how far it draws itself up before the strike (1: all the way); wide: how far the shell at its chest opens
local MOVES: { [string]: Move } = {
	Lance = { frames = 134, hit = { 79, 87 }, strike = 62, lances = { { arm = 1, at = 0 } }, rear = 0.3, wide = 0.5 },
	Volley = { frames = 200, hit = { 92, 146 }, strike = 74, lances = { { arm = 1, at = 0 }, { arm = 4, at = 15 }, { arm = 3, at = 30 }, { arm = 2, at = 45 } }, rear = 0.3, wide = 1 },
	Stamp = { frames = 176, hit = { 100, 106 }, strike = 82, rear = 1.4, wide = 0.8 },
}
ElderMotion.Moves = MOVES

local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local place, tilt, stand, soft, swung, bounded = RIG.place, RIG.tilt, RIG.stand, RIG.soft, RIG.swung, RIG.bounded
local LANCES = { "LanceUpperLeft", "LanceUpperRight", "LanceLowerLeft", "LanceLowerRight" }
local LINKS = { "1", "2", "3", "4", "5", "6", "Claw" }
-- a lance drawn back like a bow: degrees up from level (over 90: it goes backward) and to its own side, link by link
local DRAWN = {
	{ up = { 44, 82, 110, 100, 66, 26, -14 }, side = { 38, 50, 54, 42, 24, 10, 0 } },
	{ up = { 12, 52, 88, 92, 60, 20, -16 }, side = { 62, 74, 70, 52, 30, 12, 0 } },
}
-- folded back along its body as it walks, in the same degrees as TUCKED
local FOLDED = {
	{ round = { 25, 72, 150, 184, 194, 192, 186 }, out = { 38, 48, 40, 18, 4, -4, -6 } },
	{ round = { -38, -72, -92, -74, -38, -10, 0 }, out = { 16, 18, 10, 2, -4, -8, -8 } },
}
-- folded under its body, as it lies in the shell: degrees round (below 0: down, below -90: back under itself), and out to its side
local TUCKED = {
	{ round = { -10, -60, -115, -150, -168, -176, -180 }, out = { 30, 34, 24, 10, 0, 0, 0 } },
	{ round = { -30, -90, -140, -160, -172, -178, -180 }, out = { 4, 0, 0, 0, 0, 0, 0 } },
}
-- the order of its body from the hood back: how late the wave comes to each
local SPINE = { { "Waist", 1 }, { "Chest", 0.6 }, { "Neck", 0.3 }, { "Hood", 0 }, { "Tail1", 1.6 }, { "Tail2", 2.3 }, { "Tail3", 3 }, { "TailEnd", 3.7 } }

local function heading(up: number, side: number): Vector3 -- degrees; side: + is to the left (-X)
	local e, a = rad(up), rad(side)
	return Vector3.new(-sin(a) * cos(e), sin(e), -cos(a) * cos(e))
end

local function swing(way: Vector3): (number, number) -- degrees round the axis from side to side (0 ahead, 90 up, 180 back), and out to its left. Calm wherever a lance goes: only straight sideways has no angle
	return math.deg(math.atan2(way.Y, -way.Z)), math.deg(math.asin(math.clamp(-way.X, -1, 1)))
end

local function swingWay(round: number, out: number): Vector3 -- the other way round
	local a, o = rad(round), rad(out)
	return Vector3.new(-sin(o), sin(a) * cos(o), -cos(a) * cos(o))
end

-- the first links of a lance, which grows right beside its eyes, bow outward round them. outward: to which side this lance always gives way, so it never changes its mind
local function roundEyes(l: any, base: Vector3, middles: { Vector3 }, outward: Vector3)
	for _ = 1, 3 do
		local from = base
		for i, thick in CFG.Thick do
			local link = l.goes[i] * l.long[i]
			for n, eye in middles do
				local along = math.clamp((eye - from):Dot(link) / link:Dot(link), 0, 1)
				local gap = from + link * along - eye
				local clear = CFG.Rims[math.min(n, #CFG.Rims)] + thick
				local short = math.log(1 + math.exp(CFG.GiveWay * (clear - gap.Magnitude))) / CFG.GiveWay
				if short > 0.02 then link += (gap / clear + outward).Unit * (short * along) end
			end
			l.goes[i] = link.Unit
			from += l.goes[i] * l.long[i]
		end
	end
end

-- Its forelegs stand on both sides of its head and of the shell at its chest. How far an elbow swings out, in radians round the line from shoulder to wrist, so that it stays beside them.
local function elbowOut(state: any, leg: any): number
	local parts, world = state.parts, state.world
	local chest = world.Chest:Inverse()
	local hip, elbow, wrist = chest * world[leg.names[1]].Position, chest * world[leg.names[2]].Position, chest * world[leg.names[3]].Position
	local line = (wrist - hip).Unit
	local off = (elbow - hip) - line * (elbow - hip):Dot(line)
	local around = line:Cross(off)
	local short = ((parts[leg.names[2]].pivot - parts.Chest.pivot).X - elbow.X) * leg.side - CFG.Elbow.Room
	short = math.log(1 + math.exp(1.5 * short)) / 1.5 -- sets in softly
	local far = math.max(off.Magnitude, 1)
	return math.clamp(3 * around.X * leg.side / far, -1, 1) * bounded(short / far, CFG.Elbow.Most)
end

function ElderMotion.new(parts: any): any
	local state: any = RIG.new(parts)
	state.t, state.stride, state.shine, state.out = 0, 0, 0, 0
	state.beads, state.puffs, state.legs = {}, {}, {}
	state.turns, state.swum = {}, 0
	state.plates, state.folds, state.mane, state.lances = {}, {}, {}, {}
	state.gait = table.clone(CFG)
	state.eyes = EYES.groups(parts)
	for s, side in { "Left", "Right" } do
		local sign = if s == 1 then -1 else 1
		table.insert(state.legs, GAIT.leg({ "Foreleg" .. side, "Foreleg" .. side .. "Elbow", "Foreleg" .. side .. "Wrist", "Foreleg" .. side .. "Claw" }, sign, 2, 0.75 + 0.5 * (s - 1)))
		for n = 1, 3 do
			local leg = "Leg" .. n .. side
			table.insert(state.legs, GAIT.leg({ leg, leg .. "Knee", leg .. "Shin", leg .. "Foot" }, sign, 2 - n, 0.5 - 0.25 * (n - 1) + 0.5 * (s - 1) + 0.04)) -- a wave from the back to the front, the other side half a stride later
		end
	end
	for _, leg in state.legs do
		if leg.fore == 2 then leg.within = CFG.Within end
	end
	for _, leg in state.legs do -- its knee goes the way it stands out at rest, square to the line from hip to foot: long legs that are nearly straight would else flip
		local n = if leg.fore == 2 then 3 else 4
		local a, b, c = parts[leg.names[1]].pivot, parts[leg.names[n - 1]].pivot, parts[leg.names[n]].pivot
		local line = (c - a).Unit
		leg.knee = MM.align((b - a).Unit, ((b - a) - line * (b - a):Dot(line)).Unit)
	end
	for name, part in parts do
		if string.match(name, "^Plate") then table.insert(state.plates, { name = name, axis = part.hinge, z = part.pivot.Z, last = -1 })
		elseif string.match(name, "^Knead") then
			local n = tonumber(string.match(name, "%d+")) :: number
			local middle = parts.Head.pivot
			table.insert(state.folds, { name = name, ring = n, column = string.byte(name, -1) - 65, out = Vector3.new(part.pivot.X, 0, part.pivot.Z + 17).Unit, z = middle.Z })
		elseif string.match(name, "^Mane%d+$") then
			local n = tonumber(string.match(name, "%d+")) :: number
			table.insert(state.mane, { name = name, tip = name .. "Tip", n = n, side = if n % 2 == 0 then 1 else -1 })
		end
	end
	for _, list in { state.plates, state.folds, state.mane } do table.sort(list, function(a, b) return a.name < b.name end) end
	for k, lance in LANCES do
		local one: any = { names = {}, ways = {}, long = {}, goes = {}, side = if k % 2 == 1 then 1 else -1, low = if k > 2 then 2 else 1, seed = if k == 3 then 3 elseif k == 4 then 2 else k - 1 }
		for i, link in LINKS do one.names[i] = lance .. link end
		for i = 1, 6 do
			local off = parts[one.names[i + 1]].pivot - parts[one.names[i]].pivot
			one.ways[i], one.long[i] = off.Unit, off.Magnitude
		end
		one.ways[7], one.long[7] = one.ways[6], 3.6
		state.lances[k] = one
	end
	return state
end

function ElderMotion.update(state: any, dt: number, input: Input): { [string]: CFrame }
	state.t += dt
	local t, parts, world = state.t, state.parts, state.world
	local puffs = state.puffs
	table.clear(puffs)
	local wary = soft(state, "wary", if input.mode == "fighting" then 1 else 0, 3, dt)
	local born = input.birth
	local low = if born then 1 - MM.between(born, CFG.Out[1], CFG.Out[2]) else 0

	local tuck = if born then 1 - MM.between(born, CFG.Tuck[1], CFG.Tuck[2]) else 0

	-- the strike
	local move = if input.move then MOVES[input.move] else nil
	local f = input.frame or 0
	local rear, down, poise, wide = 0, 0, 0, 0
	if move then
		local lands = if move.lances then move.hit[1] + 22 else move.hit[1]
		rear = move.rear * FLOW.drawn(f, 0, move.strike, lands)
		down = move.rear * (if move.lances then 0.5 else 1) * MM.swell(f, move.strike, lands, lands + 8, move.frames - 12)
		poise = MM.swell(f, 0.3 * move.strike, move.strike, move.strike, move.strike + 6) -- it holds its breath
		wide = move.wide * MM.swell(f, 4, move.strike, move.hit[2] + 4, move.frames - 10)
	end
	rear, down = soft(state, "rear", rear, 22, dt), soft(state, "down", down, 26, dt)
	local go = 1 - poise
	state.calm = (state.calm or 0) + dt * go
	local calm = state.calm

	-- its feet
	local over, turn = input.walk or Vector3.new(), input.turn or 0
	local gait = state.gait
	gait.WalkHigh = CFG.WalkHigh + (CFG.OverHigh - CFG.WalkHigh) * (if born then 1 else 0)
	gait.Stride = math.min(CFG.Stride + CFG.Longer * over.Magnitude, CFG.Longest)
	gait.Air = CFG.Air + CFG.RushAir * (state.rush or 0)
	gait.Frozen = poise > 0.3
	GAIT.tread(state, gait, over, turn, nil, dt)
	local walk = soft(state, "walk", math.min(1, over.Magnitude / 6 + math.abs(turn)), 3, dt) * go
	local fast = soft(state, "fast", over.Magnitude, 3, dt)
	local rush = MM.between(fast, CFG.Rush[1], CFG.Rush[2])
	rush = soft(state, "rush", rush, if rush > (state.rush or 0) then 9 else CFG.Rush.Rise, dt)
	state.rush = rush
	local g = state.stride * 2 * pi
	local breath = 2 * pi * calm / CFG.Breath
	local still = (1 - walk) * CFG.Rest * go

	-- how a strike coils it: to the other side of the first lance, then from side to side with each. The end of one is the wind-up of the next
	local function coil(at: number): number
		if not move or not move.lances then return 0 end
		local sum, was, first = 0, 0, 0
		local function go(to: number, from: number, till: number) sum += (to - was) * MM.between(at, from, till) was = to end
		for i, one in move.lances do
			local side = if one.arm % 2 == 1 then 1 else -1
			if i == 1 then first = -side * FLOW.build((at - 2) / (move.strike - 2)) was = -side end
			go(side, (if i == 1 then move.strike else move.hit[1] + one.at - 13), move.hit[1] + one.at + 3)
		end
		go(0, move.hit[2] + 4, move.frames)
		return first + sum
	end
	local function crest(at: number): number
		if not move or not move.lances then return 0 end
		local most = 0
		for _, one in move.lances do local x = at - move.hit[1] - one.at most = math.max(most, MM.swell(x, -14, -3, -3, 9)) end
		return most
	end
	-- one slow push forward through all of its strikes
	local thrust = if move and move.lances then MM.swell(f, move.strike, move.hit[2] - 4, move.hit[2] + 4, move.frames) - CFG.Back * FLOW.drawn(f, 4, move.strike, move.hit[2] - 4) else 0

	-- its whole body: a wave runs through it from the hood to the end of its tail
	place(state, "Root", RIG.Stay)
	local swim = walk * (1 - CFG.Rush.Calm * rush)
	local bend = soft(state, "bend", bounded(turn / 0.4, 1.3), CFG.BendLater[1] * 0.6, dt)
	local high = 0.35 * still * sin(breath - 1) - CFG.Crouch * low - CFG.Prowl * wary - CFG.Rush.Low * rush + 2.6 * rear - 2.4 * down
	local pitch = 5 * rear - 5 * down + 1.2 * still * sin(breath - 1.3) - 3 * low
	local yaw = CFG.Yaw * swim * sin(g + 0.4) + 2 * coil(f - 2 * CFG.CoilLater)
	local trunk = CFrame.Angles(rad(pitch), rad(yaw), rad(CFG.Roll * swim * sin(g - 0.4) + CFG.Bank * bend * walk))
	local ahead = CFG.Surge * swim * sin(2 * g + 1) + 2.4 * rear - 3 * down - CFG.Lunge * thrust
	local heed = 0
	if input.look then heed = math.clamp(math.atan2(-input.look.X, -input.look.Z - 10), -0.75, 0.75) end
	heed = soft(state, "heed", heed, 5, dt)
	local turns = state.turns
	for _, one in SPINE do
		local name, order = one[1] :: string, one[2] :: number
		local late = order * CFG.Later
		local up, wag = CFG.Spine[name][1], CFG.Spine[name][2]
		local tail = late > 1
		local x = up * (0.2 * swim * sin(2 * g - late * 1.6) + still * sin(breath - late * 1.4))
		local wave = wag * swim * sin(g - late * 1.5)
		local y = wave + 0.5 * wag * still * sin(0.5 * breath - late)
		x += (if tail then -0.6 * 0.55 else 1) * up * (1.1 * rear - 1.1 * down) - 0.7 * up * low * (if tail then -0.3 else 1)
		x += CFG.Arch[name] * (rear - 0.3 * down) + CFG.Crest[name] * crest(f - (3.7 - order) * CFG.CoilLater + 6)
		y += CFG.Bend[name] * soft(state, name .. "Bend", bounded(turn / 0.4, 1.3), CFG.BendLater[1] + (CFG.BendLater[2] - CFG.BendLater[1]) * order / 3.7, dt)
		y += CFG.Coil[name] * coil(f - (3.7 - order) * CFG.CoilLater)
		if name == "Neck" or name == "Hood" then y -= 0.5 * (yaw + state.swum) + 0.5 * wag * swim * sin(g) elseif not tail then state.swum = (if name == "Waist" then 0 else state.swum) + wave end -- what swims behind it does not turn its head
		y += (CFG.Heed[name] or 0) * heed / 0.75
		if tail then y += CFG.Tuck.Tail * tuck end
		turns[name] = CFrame.Angles(rad(x), rad(y), rad((if tail then 0.25 else -0.2) * y))
	end
	-- where its head then is, against the smooth line it keeps to: the whole body gives way by that much
	local struck = soft(state, "struck", if not move then 0 elseif move.lances then 0 else 1, 5, dt)
	local shift = Vector3.new(CFG.Sway * swim * sin(g + 0.9), high, ahead)
	place(state, "Trunk", CFrame.new(shift) * trunk)
	for i = 1, 4 do place(state, SPINE[i][1], turns[SPINE[i][1]]) end
	local head = RIG.carry(state, "Hood") * parts.Head.pivot - parts.Head.pivot - Vector3.new(0, high, ahead)
	local line = Vector3.new(soft(state, "lineX", head.X, CFG.Steady, dt), soft(state, "lineY", head.Y, CFG.Steady, dt), soft(state, "lineZ", head.Z, CFG.Steady, dt))
	place(state, "Trunk", CFrame.new(shift + (line - head) * CFG.SteadyBy * (1 - struck)) * trunk)
	for _, one in SPINE do place(state, one[1], turns[one[1]]) end
	-- the end of its tail never goes into the ground: its last three parts bend up, just enough
	local tail = parts.TailEnd.centre * 2 - parts.TailEnd.pivot * 2
	local deep = CFG.Floor + 0.7 - (world.TailEnd * tail).Y
	if deep > -1.5 then
		deep = math.log(1 + math.exp(3 * deep)) / 3
		for _, name in { "Tail2", "Tail3", "TailEnd" } do place(state, name, CFrame.Angles(-deep / 17, 0, 0) * state.pose[name]) end
	end
	place(state, "Head", CFrame.Angles(rad(2 * still * sin(breath + 0.4) + 6 * rear - 8 * down), rad(CFG.Heed.Head * heed / 0.75), 0))

	-- legs. The forelegs too, unless they are lifted to stamp
	local stamp = if move and input.move == "Stamp" then FLOW.drawn(f, 0, move.strike, move.hit[1]) else 0
	for _, leg in state.legs do
		local fore = leg.fore == 2
		local n = if fore then 3 else 4
		local joint = parts[leg.names[n]]
		local swing = if leg.since < leg.long then cos(pi * leg.since / leg.long) else 0
		local tip = CFG.Toe * leg.up * (1 - 0.7 * swing) * (if fore then 1 else -0.6)
		local to = joint.pivot + leg.at + Vector3.new(leg.side * 0.4 * leg.up * (if fore then 1 else 0), leg.up - (if fore then CFG.Hangs else 0), 0)
		if fore and tuck > 0 then to += Vector3.new(-leg.side * CFG.Tuck.Claw.X, CFG.Tuck.Claw.Y, CFG.Tuck.Claw.Z) * tuck end
		if leg.fore == -1 and tuck > 0 then to += Vector3.new(-leg.side * CFG.Tuck.Foot.X, 4 * CFG.Tuck.Step * (1 - tuck), CFG.Tuck.Foot.Z) * tuck end
		local first = if born and fore then MM.swell(born - (if leg.side < 0 then 0.1 else 0.4), 0, 0.5, 0.9, 1.5) else 0
		local lift = if fore then math.max(stamp, first) else 0
		if lift > 0 then
			to += Vector3.new(leg.side * 3.5, if stamp > 0 then 20 else 15, -3) * lift
			tip += 28 * lift
		end
		local way = CFrame.Angles(rad(tip), 0, 0)
		if not fore then
			local sole = Vector3.new(0, CFG.Floor - joint.pivot.Y, 0)
			local ground = to + sole
			local hip = world[parts[leg.names[1]].parent] * state.offsets[leg.names[1]]
			local off = to - hip
			local stretch = off.Magnitude - (joint.pivot - parts[leg.names[1]].pivot).Magnitude
			local axis = Vector3.new(-off.Z, 0, off.X).Unit
			way = CFrame.fromAxisAngle(axis, rad(CFG.GiveMost) * bounded(CFG.Give * stretch / -sole.Y / rad(CFG.GiveMost), 1)) * way
			to = ground - way * sole
		end
		RIG.hold(state, leg.names, 1, n - 1, n, to, way, 0, leg.knee, 0.985, 1)
		if fore then
			RIG.hold(state, leg.names, 1, n - 1, n, to, way, soft(state, leg.names[2] .. "Out", elbowOut(state, leg), 9, dt), leg.knee, 0.985, 1)
			leg.lean = leg.side * ((joint.pivot - parts.Chest.pivot).X - (world.Chest:Inverse() * world[leg.names[3]].Position).X + leg.at.X)
		end
	end
	if move and input.move == "Stamp" and f > move.hit[1] then
		local ago = (f - move.hit[1]) / 60
		if ago < CFG.Dust then
			local s = ago / CFG.Dust
			for k = 1, 22 do -- a ring that runs out over the ground
				local a = k * 2 * pi / 22
				local far = 6 + CFG.Ring * (1 - (1 - s) ^ 2)
				table.insert(puffs, { Vector3.new(far * cos(a), CFG.Floor + 0.7 + 2 * s, -26 + far * sin(a)), 2 + 4 * math.sqrt(s), 0.8 * (1 - s) * math.min(1, ago * 20) })
			end
			for _, name in { "ForelegLeftClaw", "ForelegRightClaw" } do
				local at = world[name].Position
				for k = 1, 5 do
					local a = k * 2 * pi / 5
					table.insert(puffs, { Vector3.new(at.X + (1 + 8 * math.sqrt(s)) * cos(a), CFG.Floor + 0.6 + 2 * s, at.Z + (1 + 8 * math.sqrt(s)) * sin(a)), 1 + 3 * math.sqrt(s), 0.5 * (1 - s) * math.min(1, ago * 20) })
				end
			end
		end
	end

	if walk > 0.2 then
		for _, leg in state.legs do
			if leg.fore == 2 then
				leg.stood = if leg.since >= leg.long then (leg.stood or 0) + dt else 0
				local s = leg.stood / CFG.StepDust
				if s > 0 and s < 1 then
					local at = world[leg.names[4]].Position
					for k = 1, 5 do
						local a = k * 2 * pi / 5 + leg.side
						local far = 1 + 3.5 * math.sqrt(s)
						table.insert(puffs, { Vector3.new(at.X + far * cos(a), CFG.Floor + 0.5 + s, at.Z + far * sin(a)), 1.3 + 2.4 * math.sqrt(s), 0.7 * (1 - s) * walk })
					end
				end
			end
		end
	end

	-- the halves of the shell at its chest are the collar its head turns in: they go along to the side its head goes to. And they part like the bow of a ship
	local chest = world.Chest:Inverse()
	local aside = (RIG.carry(state, "Chest"):Inverse() * RIG.carry(state, "Head") * parts.Head.centre - parts.Head.centre).X
	for s, name in { "BowLeft", "BowRight" } do
		local sign = if s == 1 then 1 else -1
		local open = CFG.Bow.Breath * (0.5 + 0.5 * sin(breath - 0.8)) * go + 2 * walk * sin(2 * g - 1 - s) + CFG.Bow.Wide * wide
		local along = CFG.Bow.Along * math.atan2(-aside, parts[name].pivot.Z - parts.Head.centre.Z)
		-- where a foreleg comes down before it, as it rears or reaches far ahead, that half sinks away under it
		local elbow = parts[if s == 1 then "ForelegLeftElbow" else "ForelegRightElbow"].pivot - parts.Chest.pivot
		local now = chest * world[if s == 1 then "ForelegLeftElbow" else "ForelegRightElbow"].Position
		local sunk = math.log(1 + math.exp(elbow.Y - now.Y + CFG.Bow.Near * math.max(0, (now.X - elbow.X) * sign) - CFG.Bow.Under)) / math.max(-now.Z, 10)
		place(state, name, CFrame.Angles(-bounded(CFG.Bow.Sink * soft(state, name .. "Sunk", sunk, 9, dt), rad(CFG.Bow.Deep)), rad(sign * open) + along, 0))
		place(state, name .. "Rim", CFrame.Angles(-rad(CFG.Bow.Hang), rad(sign * (CFG.Bow.Apart + 0.4 * open + CFG.Bow.Rim * wide)), 0))
	end

	-- the lances weave; before a strike one is drawn back like a snake, tighter and tighter, and shoots out from its root to its tip, a little past, and settles
	local hood = RIG.carry(state, "Hood").Rotation
	local middles: { Vector3 } = {}
	for _, group in state.eyes do
		local head = RIG.carry(state, group.on)
		for _, eye in group.eyes do middles[eye.n] = head * eye.pivot end
	end
	local fold = soft(state, "fold", math.max(math.min(1, over.Magnitude / 4), wary), CFG.Fold, dt) * (1 - tuck)
	for k, l in state.lances do
		local drawn, fan, shot, x, strike = 0, 0, 0, 0, nil :: Move?
		if move and move.lances then
			for _, one in move.lances do
				if one.arm == k then
					x, strike = f - one.at, move
					fan = math.clamp((f - 0.3 * one.at) / (move.strike - 0.3 * one.at), 0, 1) -- one after the other they open like a fan, further and further
					drawn = FLOW.build(fan) * (1 - MM.between(f, move.hit[1] + one.at + 12, move.hit[1] + one.at + 50))
					shot = MM.between(x, move.strike, move.hit[1]) * (1 - MM.between(x, move.hit[1] + 5, move.hit[1] + 42))
				end
			end
		end
		local base = world[parts[l.names[1]].parent] * state.offsets[l.names[1]]
		local from = base
		local shape = DRAWN[l.low]
		for i, name in l.names do
			local late = (i - 1) / 6
			local w = 2 * pi * calm / CFG.WeaveTime + l.seed * pi / 2 - 2.6 * late -- a quarter apart, round and round: four that move like one
			local much = CFG.Weave * (0.35 + late) * (1 - drawn) * (1 + 0.5 * wary)
			local own = hood * CFrame.Angles(rad(much * sin(w)), rad(much * 0.9 * cos(w)), 0)
			local round, out = swing(own * l.ways[i])
			if l.low == 1 and round < -90 then round += 360 end -- the upper two always go over the top
			if fold > 0.001 then
				local drift = 0.5 * much
				round += (FOLDED[l.low].round[i] + drift * sin(w) - round) * fold
				out += ((FOLDED[l.low].out[i] + drift * cos(w)) * l.side - out) * fold
			end
			if drawn > 0 then -- by angles, not by the shortest turn: it always swings over the top, never flips
				local drawnBy, shotBy = math.min(FLOW.build(fan * 1.3 - 0.3 * late), if drawn < 1 and fan >= 1 then MM.smooth(math.clamp(drawn * 1.3 - 0.3 * late, 0, 1)) else 1), if strike then MM.between(x, strike.strike + 5 * late, strike.hit[1] - 5 + 5 * late) * (1 - MM.between(x, strike.hit[1] + 5 + 5 * late, strike.hit[1] + 42)) + CFG.Past * MM.swell(x, strike.hit[1] - 5 + 5 * late, strike.hit[1] + 1 + 5 * late, strike.hit[1] + 1 + 5 * late, strike.hit[1] + 14 + 5 * late) else 0
				local tight = FLOW.drawn(x, 0, move.strike, move.hit[1])
				local shakes = CFG.Tremble * late * late * tight * tight
				local toRound, toOut = swing(heading(shape.up[i] + CFG.Tight * late * tight + shakes * sin(2.9 * f - 4 * late), shape.side[i] * l.side + shakes * cos(2.3 * f - 4 * late)))
				if toRound < -90 then toRound += 360 end
				round, out = round + (toRound - round) * drawnBy, out + (toOut - out) * drawnBy
				local aimRound, aimOut = swing(if input.look then (input.look - from).Unit else heading(-28, 0))
				shotBy *= CFG.Follow[i] or 1
				round, out = round + (aimRound - round) * shotBy, out + (aimOut - out) * shotBy
			end
			if tuck > 0 then
				if round > 90 then round -= 360 end -- and under itself
				local by = MM.smooth(math.clamp(tuck * 1.1 - 0.1 * (1 - late), 0, 1))
				round += (TUCKED[l.low].round[i] - round) * by
				out += (TUCKED[l.low].out[i] * l.side - out) * by + CFG.Tuck.Wide * l.side * 4 * by * (1 - by)
			end
			l.goes[i] = swingWay(round, out)
			from += l.goes[i] * l.long[i]
		end
		-- its claw stays over the ground: all of it lifts, the end more
		for _ = 1, 2 do
			local tip = base.Y
			for i = 1, 7 do tip += l.long[i] * l.goes[i].Y end
			local under = (CFG.Floor + 1.4 - tip) * (1 - shot)
			if under > -2 then
				under = math.log(1 + math.exp(2 * under)) / 2
				for i = 1, 7 do l.goes[i] = (l.goes[i] + Vector3.new(0, math.min(1.6 * under / 31, 0.7) * (i - 1) / 3, 0)).Unit end
			end
		end
		roundEyes(l, base, middles, hood * Vector3.new(-l.side, if l.low == 1 then 0.3 else -0.3, 0.3).Unit)
		local turned = hood
		for i, name in l.names do -- each the shortest turn from the one before it, so nothing twists or flips
			turned = MM.align(turned * l.ways[i], l.goes[i]) * turned
			stand(state, name, turned)
		end
	end

	-- plates, folds and mane
	for _, p in state.plates do
		local open = math.clamp(CFG.Plate + CFG.PlateWave * (0.5 + 0.5 * sin(breath - 0.12 * p.z)) * go + CFG.PlateWary * math.max(0.5 * wary, wide), 0, CFG.PlateMax)
		if math.abs(open - p.last) > 0.02 then
			p.last = open
			tilt(state, p.name, CFrame.fromAxisAngle(p.axis, rad(open)))
		end
	end
	for _, k in state.folds do
		local w = sin(2 * pi * calm / CFG.KneadTime - 1.1 * k.ring - 0.5 * k.column)
		tilt(state, k.name, CFrame.new(k.out * (CFG.Knead * (w - 0.4) * go + 0.25 * wide) + Vector3.new(0, 0.12 * w, 0)))
	end
	local M = CFG.Mane
	local blown = swung(state, "blown", math.min(M.Drag * fast, 22) - 14 * down + 10 * rear, M.Speed, M.Damp, dt)
	for _, m in state.mane do
		local w = calm * (M.Fast * 0.25 + 0.35 * fast * 0.4) - 0.55 * m.n
		local wave = M.Wave * (0.6 + 0.4 * walk)
		place(state, m.name, CFrame.Angles(rad(0.5 * blown + 0.6 * wave * sin(w)), 0, rad(m.side * 4 + 0.6 * wave * cos(0.7 * w))))
		tilt(state, m.tip, CFrame.Angles(rad(0.6 * blown + 1.4 * wave * sin(w - 1.1)), 0, rad(wave * cos(0.7 * w - 1.1))))
	end

	-- its eyes find whoever is there one after another, and light up in that order as a strike builds; as it breaks out they are still dark
	local wind = if move then FLOW.drawn(f, 0, move.strike, move.hit[1]) else 0
	for _, on in state.eyes do
		EYES.update(on, dt, state.pose, if input.look then RIG.carry(state, on.on):PointToObjectSpace(input.look) else nil, wind, 1 - low)
	end

	-- the light in its seams beats twice, fast
	local beat = t % CFG.Beat
	state.shine = 0.15 + 0.85 * (MM.pulse(beat, 0.08, 0.35) + MM.pulse(beat - CFG.Second, 0.08, 0.6)) + 0.6 * poise
	return state.pose
end

return ElderMotion
