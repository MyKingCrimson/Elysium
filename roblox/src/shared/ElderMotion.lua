--!strict
-- Purpose: the Elder Mind on its legs: it crawls out of its shell, walks with its whole body, thrusts four lances and stamps with its forelegs.
-- Dependencies: MotionMath, BoneRig, LegGait.
-- Public: new(parts) -> state; update(state, dt, input) -> pose (bone -> Transform); state.shine, state.beads, state.puffs; Moves; BirthSeconds.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local RIG = require(script.Parent:WaitForChild("BoneRig")) :: any
local GAIT = require(script.Parent:WaitForChild("LegGait")) :: any

export type Input = {
	mode: string?, -- "still" or "fighting"
	walk: Vector3?, -- studs a second it goes over the ground, in its own axes
	turn: number?, -- radians a second, + to its left
	look: Vector3?, -- who it watches and aims at, in its own axes
	birth: number?, -- seconds since the shell burst
	move: string?, frame: number?, -- a name in Moves and its frame, 60 a second
}
export type Move = { frames: number, hit: { number }, still: { number }, lances: { { arm: number, at: number } }?, rear: number, wide: number }

local ElderMotion = {}

local CFG = {
	Floor = -14, Hangs = 0.8, -- Hangs: at rest its foreleg claws hang this far over the ground
	-- LegGait's: studs a foot stays down for, share of a stride it is up, seconds a stride, studs a foot lifts
	Far = 5.6, Stride = 8.5, Air = 0.36, Pace = { 0.62, 1.9 }, WalkHigh = 3.2, StepHigh = 2.4, Middle = 0, Toe = 5, -- Toe: degrees a foot tips as it lifts, for each stud
	OverHigh = 6.5, -- as it climbs out of its shell
	Breath = 6.5,
	-- the body as it walks: studs and degrees; every part a little after the one before it, from the hood to the end of the tail
	Sink = 2.8, Dip = 4, Stop = 1.6, TailSink = 5, -- its weight: studs it sinks onto each foreleg that lands, degrees its front dips, studs it is held back for a moment, degrees its tail follows
	Bob = 1.1, Surge = 0.8, Roll = 3.2, Yaw = 3.5, Pitch = 2.2, Later = 0.75,
	Spine = { Tail1 = { 3, 4.5 }, Tail2 = { 5, 6.5 }, Tail3 = { 6, 7 }, TailEnd = { 7, 8 }, Waist = { 3, 2.5 }, Chest = { 3.5, 2.5 }, Neck = { 4, 3 }, Hood = { 5, 4 } }, -- degrees up and down, and to the side
	Rest = 0.6, -- how much of its up and down is left when it only breathes
	Heed = { Neck = 7, Hood = 9, Head = 8 }, -- degrees it turns to whoever it watches
	Give = 0.85, GiveMost = 32, -- a foot leans to where its hip has gone: the share of the way its leg need not stretch, and degrees at most
	Load = 0.35, -- studs it sinks on the side whose foot is up
	Crouch = 6, Out = { 0.9, 3.4 }, -- born: studs it lies lower, and between which seconds it stands up
	Tuck = { 0.3, 1.5, Tail = 31, Claw = Vector3.new(5, 0, 11), Foot = Vector3.new(5, 0, -8), Step = 2.5, Wide = 48 }, -- as the shell bursts it lies folded up inside: seconds from when to when it unfolds; degrees a part of its tail curls in; studs its foreleg claws and its last feet are pulled in, and how high those step out; degrees a lance swings out to its side on its way
	Plate = 1.5, PlateWave = 2.5, PlateWary = 4, PlateMax = 12,
	Bow = { Breath = 2.5, Wide = 13, Rim = 8 }, -- degrees the halves of the shell at its chest part: with a breath, and before a strike
	Knead = 0.22, KneadTime = 3.2,
	Mane = { Speed = 5, Damp = 0.4, Drag = 1.5, Wave = 9, Fast = 8 }, -- how the feelers on its neck stream back: spring, degrees for each stud a second, degrees they wave, seconds a wave takes... turned faster as it runs
	Beat = 1.9, Second = 0.32, -- seconds between two double beats of the light in its seams
	Weave = 9, WeaveTime = 3.4, -- degrees the lances weave, seconds
	Dust = 1.3, Ring = 30, StepDust = 0.5, -- seconds the dust of a stamp runs, how far (in the game this is the reach of the hit: the ring shows it, to the stud); seconds the dust of a step hangs
}
ElderMotion.BirthSeconds = 4

-- rear: how far it draws itself up before the strike (1: all the way); wide: how far the shell at its chest opens
local MOVES: { [string]: Move } = {
	Lance = { frames = 110, hit = { 52, 60 }, still = { 30, 39 }, lances = { { arm = 1, at = 0 } }, rear = 0.35, wide = 0.5 },
	Volley = { frames = 180, hit = { 64, 118 }, still = { 38, 51 }, lances = { { arm = 1, at = 12 }, { arm = 4, at = 28 }, { arm = 2, at = 44 }, { arm = 3, at = 60 } }, rear = 0.7, wide = 1 },
	Stamp = { frames = 156, hit = { 82, 88 }, still = { 44, 74 }, rear = 1.4, wide = 0.8 },
}
ElderMotion.Moves = MOVES

local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local place, tilt, stand, soft, swung, bounded = RIG.place, RIG.tilt, RIG.stand, RIG.soft, RIG.swung, RIG.bounded
local LANCES = { "LanceUpperLeft", "LanceUpperRight", "LanceLowerLeft", "LanceLowerRight" }
local LINKS = { "1", "2", "3", "4", "5", "6", "Claw" }
-- a lance drawn back like a snake: degrees up from level (over 90: it goes backward) and to its own side, link by link
local DRAWN = {
	{ up = { 38, 78, 118, 100, 30, -14, -20 }, side = { 38, 52, 60, 40, 8, 0, 0 } },
	{ up = { 8, 44, 104, 118, 44, -4, -12 }, side = { 62, 78, 72, 48, 14, 2, 0 } },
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

function ElderMotion.new(parts: any): any
	local state: any = RIG.new(parts)
	state.t, state.stride, state.shine, state.out = 0, 0, 0, 0
	state.beads, state.puffs, state.legs = {}, {}, {}
	state.plates, state.folds, state.mane, state.lances = {}, {}, {}, {}
	state.gait = table.clone(CFG)
	for s, side in { "Left", "Right" } do
		local sign = if s == 1 then -1 else 1
		table.insert(state.legs, GAIT.leg({ "Foreleg" .. side, "Foreleg" .. side .. "Elbow", "Foreleg" .. side .. "Wrist", "Foreleg" .. side .. "Claw" }, sign, 2, 0.75 + 0.5 * (s - 1)))
		for n = 1, 3 do
			local leg = "Leg" .. n .. side
			table.insert(state.legs, GAIT.leg({ leg, leg .. "Knee", leg .. "Shin", leg .. "Foot" }, sign, 2 - n, 0.5 - 0.25 * (n - 1) + 0.5 * (s - 1) + 0.04)) -- a wave from the back to the front, the other side half a stride later
		end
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
		local one: any = { names = {}, ways = {}, long = {}, goes = {}, side = if k % 2 == 1 then 1 else -1, low = if k > 2 then 2 else 1, seed = k }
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
		rear = move.rear * MM.swell(f, 0, move.still[1], move.still[2], lands)
		down = move.rear * (if move.lances then 0.5 else 1) * MM.swell(f, move.still[2], lands, lands + 8, move.frames - 24)
		poise = MM.swell(f, move.still[1] - 10, move.still[1], move.still[2], move.still[2] + 6) -- even its breath stops
		wide = move.wide * MM.swell(f, 4, move.still[1], move.hit[2] + 4, move.frames - 10)
	end
	rear, down = soft(state, "rear", rear, 22, dt), soft(state, "down", down, 26, dt)
	local go = 1 - poise
	state.calm = (state.calm or 0) + dt * go
	local calm = state.calm

	-- its feet
	local over, turn = input.walk or Vector3.new(), input.turn or 0
	local gait = state.gait
	gait.WalkHigh = CFG.WalkHigh + (CFG.OverHigh - CFG.WalkHigh) * (if born then 1 else 0)
	local side = GAIT.tread(state, gait, over, turn, nil, dt)
	local walk = soft(state, "walk", math.min(1, over.Magnitude / 6 + math.abs(turn)), 4, dt)
	local fast = soft(state, "fast", over.Magnitude, 3, dt)
	local lean = swung(state, "lean", bounded(side, 1.5), 5, 0.5, dt)
	local g = state.stride * 2 * pi
	local breath = 2 * pi * calm / CFG.Breath
	local still = (1 - walk) * CFG.Rest * go

	-- its whole body: a wave runs through it from the hood to the end of its tail
	place(state, "Root", RIG.Stay)
	local landed = 2 * (state.stride - 0.11) -- whole numbers: a foreleg lands
	local x = (landed + 0.2) % 1
	local heavy = walk * MM.between(x, 0, 0.38) * (1 - MM.between(x, 0.4, 0.97)) -- onto every foreleg as it lands, up again as it pulls
	local bob = 0.4 * CFG.Bob * walk * sin(2 * g) - CFG.Sink * (heavy - 0.4 * walk) + 0.9 * still * sin(breath - 1) - CFG.Crouch * low - 0.8 * wary + 2.6 * rear - 2.4 * down
	place(state, "Trunk", CFrame.new(-CFG.Load * lean + 0.6 * walk * sin(g), bob, CFG.Surge * walk * sin(2 * g + 1) + CFG.Stop * heavy + 2.4 * rear - 3 * down)
		* CFrame.Angles(rad(CFG.Pitch * walk * sin(2 * g - 0.6) - CFG.Dip * (heavy - 0.4 * walk) + 5 * rear - 5 * down + 1.5 * still * sin(breath - 1.3) - 3 * low), rad(CFG.Yaw * walk * sin(g + 0.4) + 6 * turn), rad(CFG.Roll * walk * sin(g - 0.4) + 0.8 * lean)))
	local heed = 0
	if input.look then heed = math.clamp(math.atan2(-input.look.X, -input.look.Z - 10), -0.6, 0.6) end
	heed = soft(state, "heed", heed, 4, dt)
	for _, one in SPINE do
		local name, late = one[1] :: string, (one[2] :: number) * CFG.Later
		local up, wag = CFG.Spine[name][1], CFG.Spine[name][2]
		local tail = late > 1
		local x = up * (walk * 0.8 * sin(2 * g - late * 1.6) + still * sin(breath - late * 1.4))
		local y = wag * (walk * sin(g - late * 1.5) + 0.7 * still * sin(0.5 * breath - late))
		local ahead = if tail then 0.55 * up else up
		x += (if tail then -0.6 else 1) * ahead * (1.1 * rear - 1.1 * down) - 0.7 * up * low * (if tail then -0.3 else 1)
		if tail then x += CFG.TailSink * 0.5 * walk * cos(2 * pi * (landed - 0.2 - 0.09 * (one[2] :: number))) end
		y += (CFG.Heed[name] or 0) * heed / 0.6 + (if tail then 3 * bounded(-turn, 1) else 2 * bounded(turn, 1))
		if tail then y += CFG.Tuck.Tail * tuck end
		place(state, name, CFrame.Angles(rad(x), rad(y), rad((if tail then 0.25 else -0.2) * y)))
	end
	-- the end of its tail never goes into the ground: its last three parts bend up, just enough
	local tail = parts.TailEnd.centre * 2 - parts.TailEnd.pivot * 2
	local deep = CFG.Floor + 0.7 - (world.TailEnd * tail).Y
	if deep > -1.5 then
		deep = math.log(1 + math.exp(3 * deep)) / 3
		for _, name in { "Tail2", "Tail3", "TailEnd" } do place(state, name, CFrame.Angles(-deep / 17, 0, 0) * state.pose[name]) end
	end
	place(state, "Head", CFrame.Angles(rad(2 * still * sin(breath + 0.4) + 6 * rear - 8 * down), rad(CFG.Heed.Head * heed / 0.6), 0))

	-- legs. The forelegs too, unless they are lifted to stamp
	local stamp = if move and input.move == "Stamp" then MM.swell(f, 0, move.still[1], move.still[2], move.hit[1]) else 0
	for _, leg in state.legs do
		local fore = leg.fore == 2
		local n = if fore then 3 else 4
		local joint = parts[leg.names[n]]
		local swing = if leg.since < leg.long then cos(pi * leg.since / leg.long) else 0
		local tip = CFG.Toe * leg.up * (1 - 0.7 * swing) * (if fore then 1 else -0.6)
		local to = joint.pivot + leg.at + Vector3.new(-leg.side * 0.25 * leg.up * (if fore then 1 else 0), leg.up - (if fore then CFG.Hangs else 0), 0)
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
		RIG.hold(state, leg.names, 1, n - 1, n, to, way, 0, leg.knee, 0.95, 1)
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

	-- the halves of the shell at its chest part like the bow of a ship
	for s, name in { "BowLeft", "BowRight" } do
		local sign = if s == 1 then 1 else -1
		local open = CFG.Bow.Breath * (0.5 + 0.5 * sin(breath - 0.8)) * go + 2 * walk * sin(2 * g - 1 - s) + CFG.Bow.Wide * wide
		place(state, name, CFrame.Angles(0, rad(sign * open), 0))
		place(state, name .. "Rim", CFrame.Angles(0, rad(sign * (0.4 * open + CFG.Bow.Rim * wide)), 0))
	end

	-- the lances weave; before a strike one is drawn back like a snake, hangs dead still, and shoots out straight
	local hood = RIG.carry(state, "Hood").Rotation
	for k, l in state.lances do
		local drawn, shot, x, strike = 0, 0, 0, nil :: Move?
		if move and move.lances then
			for _, one in move.lances do
				if one.arm == k then
					x, strike = f - one.at, move
					drawn = MM.swell(f, 2, move.still[1], move.hit[1] + one.at + 22, move.hit[1] + one.at + 54)
					shot = MM.between(x, move.still[2], move.hit[1]) * (1 - MM.between(x, move.hit[1] + 10, move.hit[1] + 40))
				end
			end
		end
		local base = world[parts[l.names[1]].parent] * state.offsets[l.names[1]]
		local aim = if input.look then (input.look - base).Unit else heading(-28, 0)
		local shape = DRAWN[l.low]
		for i, name in l.names do
			local late = (i - 1) / 6
			local w = 2 * pi * calm / CFG.WeaveTime + l.seed * 1.7 - 2.6 * late
			local much = CFG.Weave * (0.35 + late) * (1 - drawn) * (1 + 0.5 * wary)
			local own = hood * CFrame.Angles(rad(much * sin(w) + 10 * walk * late), rad(much * 0.8 * cos(0.8 * w)), 0)
			local way = own * l.ways[i]
			if drawn > 0 then -- by angles, not by the shortest turn: it always swings over the top, never flips
				local drawnBy, shotBy = MM.smooth(math.clamp(drawn * 1.3 - 0.3 * late, 0, 1)), if strike then MM.between(x, strike.still[2] + 2 * late, strike.hit[1] - 2 + 2 * late) * (1 - MM.between(x, strike.hit[1] + 10 + 4 * late, strike.hit[1] + 40)) else 0
				local round, out = swing(way)
				local toRound, toOut = swing(heading(shape.up[i], shape.side[i] * l.side))
				if toRound < -90 then toRound += 360 end
				round, out = round + (toRound - round) * drawnBy, out + (toOut - out) * drawnBy
				local aimRound, aimOut = swing(aim)
				way = swingWay(round + (aimRound - round) * shotBy, out + (aimOut - out) * shotBy)
			end
			if tuck > 0 then
				local round, out = swing(way)
				local by = MM.smooth(math.clamp(tuck * 1.1 - 0.1 * (1 - late), 0, 1))
				way = swingWay(round + (TUCKED[l.low].round[i] - round) * by, out + (TUCKED[l.low].out[i] * l.side - out) * by + CFG.Tuck.Wide * l.side * 4 * by * (1 - by))
			end
			l.goes[i] = way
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

	-- the light in its seams beats twice, fast
	local beat = t % CFG.Beat
	state.shine = 0.15 + 0.85 * (MM.pulse(beat, 0.08, 0.35) + MM.pulse(beat - CFG.Second, 0.08, 0.6)) + 0.6 * poise
	return state.pose
end

return ElderMotion
