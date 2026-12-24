--!strict
-- Purpose: how the Cradle moves: breathing and feeding what it holds, waking, curling tighter, striking with loose feelers, letting its brood out, its end. Maths only.
-- Dependencies: MotionMath, BoneRig, StrikeFlow, EyeCluster, StooperMotion (how a sleeper is laid down).
-- Public: CradleMotion.new(parts, feelers, brood) -> state; update(state, dt, input) -> pose, sleepers; Moves, EndSeconds, BirthSeconds, GrowSeconds, Call, Arms.
--
-- parts: name -> { parent, pivot, centre, hinge? }, studs from the middle of the curl, at rest (= feeding), forward -Z.
-- pose: name -> CFrame about the pivot, axes as at rest: exactly a Bone's Transform. sleepers[k]: joint -> degrees, as StooperMotion's.
-- state.feelers[k].at[i] and .pad: where the bones of each feeler are, in the axes of the root.
-- state.beads: { place, size (studs), strength }: pearl light that runs up the feelers and drops from the hood into the unborn. state.dark: how far its light is gone.
-- state.born[k]: where a rolled up one that has left its pocket is; from `down` on it lies on the floor and is a creature of its own.
-- A feeler has one end on a brow and one under a plate of her body: the floor between them keeps still while she breathes. Four at the front let go in a fight and strike.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any
local FLOW = require(script.Parent:WaitForChild("StrikeFlow")) :: any
local EYES = require(script.Parent:WaitForChild("EyeCluster")) :: any
local RIG = require(script.Parent:WaitForChild("BoneRig")) :: any
local STOOPER = require(script.Parent:WaitForChild("StooperMotion")) :: any

export type Feeler = { root: Vector3, turn: number, bow: number, path: { Vector3 } } -- the model's: its sleeper, and where its bones lie, from the brow to the plate
export type Pocket = { name: string, out: Vector3, size: number } -- a brood ball, the way out of its pocket and its radius
export type Input = {
	mode: string?, -- "still" (feeding, nil too) | "fighting" | "ending"
	look: Vector3?, -- the nearest player's head, in the axes of the root
	guard: boolean?, -- while fighting: drawn as tight as it goes, every plate shut
	hurt: number?, -- seconds since it was struck hard
	call: number?, -- seconds since it began to call; after CFG.Call.Silent it hangs still and open: the players' chance
	birth: number?, -- seconds since it began to let a wave of its brood out
	strikes: { [number]: { move: string, frame: number, aim: number } }?, -- arm 1 to 4 -> a name in Moves, its frame (60 a second), and radians about Y from straight ahead (left is more)
}

local CradleMotion = {}

local CFG = {
	Floor = -20.5, Lie = 0.24, -- studs from the root, and how high a feeler's middle lies over the floor
	-- breath
	Breath = 7.4, SleeperBreath = 4.4, -- seconds
	Bob = 0.75, Sway = 0.4, Yaw = 1.8, Roll = 1.1, -- studs she rises, studs to the side, degrees she turns and tips, all slowly
	Later = 0.3, -- by how much of a breath the hood comes after the tail: every movement goes through her as a wave
	-- the curl drawn tight: degrees each coil turns (+ is towards the hollow)
	Tight = { Coil1 = 7, Coil2 = 6, Coil3 = 4.5, Coil5 = 3, Coil6 = 3.4, Coil7 = 3.8, Coil8 = 4 },
	-- shares of that, for the tail and for the neck; the third, how much a breath adds and takes. The plates were looked at from -8 to 3.5
	Curls = { Asleep = { -0.5, -0.45, 0.7 }, Feeding = { 0, 0.1, 0.25 }, Ready = { 0.95, 0.1, 0.35 }, Guard = { 3.3, 0.45, 0 }, Hum = { -0.4, -1.5, 0 }, Open = { -1.5, -1.1, 0 }, Limp = { -2.4, -3, 0 }, Last = 1.1 },
	Jerk = { 1.3, 0.22 }, -- struck: so much of a curl at once, and the seconds it takes from the tail to the hood
	-- feeding, in seconds of one meal
	Meal = { 9.5, 12 }, Draw = 2.8, Gulp = 6.2, Squeeze = 6.8, Drop = 7.3, Fall = 1.5, Stir = 8.7, -- the light runs along her; goes up the neck; the folds draw tight; a drop falls; the unborn moves
	Plate = 1, PlateWave = 4.2, PlateBreath = 2.6, PlateMax = 9, Wary = 3, Call = { Hum = 2.6, Silent = 2.9, Over = 6, Lift = 6 }, -- degrees the plates stand open: always, more as the light passes, breathing, in a fight; seconds and degrees of the call
	Wake = 0.9, Heed = { 9, 12 }, -- someone comes near: seconds her hood looks before she curls, and degrees each part of the neck and the head turn to who it is
	Glow = 1, -- the light under her skin
	Seat = CFrame.new(1.2, -1.2, 0.27), -- the collar sits this much deeper in the first plates than in the model, so no bend opens the joint
	Hood = 1.3, -- studs the hood rises off the clear skin with a breath
	Knead = 0.26, KneadTime = 4.4, KneadDraw = 0.3, -- studs, seconds, studs
	Lash = { 9, 0.62, 2.9 }, -- degrees the thin legs stroke, radians from one to the next, seconds a stroke
	Bow = 27, -- degrees the sleepers' heads hang
	-- the unborn
	Lag = 3.1, Damp = 0.35, Hang = 0.55, -- it hangs in its skin and comes after her: speed, how soon that dies down, how much of her own sway it leaves behind
	Curl = 14, Nod = 16, Bud = 9, -- degrees it moves in its sleep
	-- the loose feelers
	Arms = { 1, 12, 13, 27 }, -- which feelers let go in a fight: the two at each side of the gap before her
	Haste = 1.6, Let = 1.5, Take = 2.2, -- in a fight a sleeper is laid down so much faster; seconds in which a feeler then rises, or lies down again
	Aim = { -0.42, -0.08 }, -- radians a strike turns inward and outward at most: further out the sleepers lie
	HeldHz = { 20, 30 }, -- times a second a feeler that holds its sleeper is worked out, calm and in a fight: one after another, as they hardly move
	Weave = 5, -- degrees they weave
	Swing = 0.17, Crest = { 18, 0.34 }, -- a strike runs out along a feeler like a wave: seconds its end comes after its root; degrees the crest lifts it as it passes, and over which share of it
	Teeter = 9, -- degrees the end of a raised feeler sways
	Swell = { Curl = 1.1, Plates = 3.4, Ahead = 30, Wide = 15, Close = 0.55, Draw = 17 }, -- before that it runs through her, from her tail to her hood: how much of a curl, degrees the plates stand up with it, frames before the hit it sets out from the tail, frames each coil feels it; how much closer she curls while she strikes; degrees the other feelers draw back and come forward with her
	Apart = 14, -- degrees the outer two rise further to their own side, clear of the inner two
	Rear = 0.95, -- how far she draws back while a strike builds up, against how far she comes forward with it
	Dust = 1.1, -- seconds the dust of a blow hangs
	Birth = { Grow = 6, Each = 0.75, Push = 1.1, Rest = 0.35, Gravity = 55, Out = 3.6, Apart = { -0.9, 1.2, 0.2, -1.6 } }, -- seconds in which the next one grows in the pocket, seconds between two, seconds to squeeze out, to hang in the rim; studs a second squared; studs a second away from her; and to which side each goes
	End = { Shut = 0.5, Hold = 2.6, Unroll = { 0.45, 5 }, Out = { 6.5, 1.8 }, Settle = 0.7, Lift = 3.2, Hang = { 6.2, 13 }, Sink = 7.5, Arms = 5.4, Low = 3.75, Roll = 5, Go = 3.4, Each = 0.25, Gently = 0.85, Dark = 0.55 }, -- all plates shut at once; for one breath; then she opens like a fern that dies, each coil so many seconds after the one before it and for so long; her light goes out in the time it takes from tail to hood, and each part for so long; studs the unborn settles into her hollow, studs her hood lifts as she opens, and the seconds in which it sinks again, last of all, until it rests just over the unborn; she has sunk so many studs and rolled over so many degrees by then, her loose feelers lie on the floor sooner; the first sleeper is let go, and one after another, from her tail to her hood, so many seconds apart, laid down so much slower
}
CFG.Under = {} :: any -- where that light lies: on the skin of the hollow, in the axes of each coil
for k, name in { "Coil1", "Coil2", "Coil3", "Coil4", "Coil5", "Coil6", "Coil7", "Coil8" } do
	local a = math.rad(({ -165, -140, -105, -82, -55, -25, 0, 35 })[k])
	CFG.Under[name] = Vector3.new(-2.4 * math.cos(a), -2.4 * math.sin(a), -1.2)
end
CradleMotion.EndSeconds = 17.5
local BIRTH, END = CFG.Birth, CFG.End
CradleMotion.BirthSeconds, CradleMotion.GrowSeconds = 5, BIRTH.Grow
CradleMotion.Call, CradleMotion.Arms = CFG.Call, CFG.Arms

local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local place, tilt, soft, swung, bounded, carry = RIG.place, RIG.tilt, RIG.soft, RIG.swung, RIG.bounded, RIG.carry
local GO = STOOPER.LayTimes -- a sleeper goes down on its knees and over, the pad on its brow all the way; then the pad opens
local COILS = { "Coil4", "Coil3", "Coil2", "Coil1", "Coil5", "Coil6", "Coil7", "Coil8" } -- parents first
local ALONG = { Coil1 = 0.05, Coil2 = 0.17, Coil3 = 0.29, Coil4 = 0.41, Coil5 = 0.55, Coil6 = 0.69, Coil7 = 0.83, Coil8 = 0.95 } -- from the end of the tail to the neck
local KEY_CURL, KEY_WIDE = {}, {}
for name in ALONG do KEY_CURL[name], KEY_WIDE[name] = name .. "Curl", name .. "Wide" end
local LINKS = 16 -- pieces of a feeler
local LONG = 26 / LINKS -- studs each

type Strand = {
	seat: CFrame, path: { Vector3 }, rest: { CFrame }, home: CFrame, padRest: CFrame, coil: string,
	grip: { number }, -- how much each point goes along with her body: 0 on the floor and on the brow, 1 under her plate
	floor: number, -- the piece that lies on the floor nearest the brow
	at: { CFrame }, pad: CFrame, points: { Vector3 }, held: { Vector3 }, ways: { Vector3 }, goes: { Vector3 }, long: { number }, limp: { Vector3 },
	turn: number, -- how many let go before it at her end
	way: string, -- how its sleeper goes down
	free: number, -- seconds since it let go of its sleeper
	takes: boolean?, -- it takes its sleeper up again
	arm: number?, side: number, loose: number, seed: number,
	waited: number, -- seconds since it was last worked out while it holds on
	fresh: boolean?, -- worked out since whoever draws it last looked, who then clears this
}

---------------------------------------------------------------------------
-- Attacks of the loose feelers, 60 frames a second. A shape is how a feeler runs from her body to its end, at five places along it:
-- degrees up from level, and degrees to its own side of straight ahead.
---------------------------------------------------------------------------
type Shape = { up: { number }, side: { number } }
local SHAPES: { [string]: Shape } = {
	-- risen like a snake before her, the pad looking down
	Ready = { up = { -22, -4, 72, 58, -48 }, side = { 26, 34, 24, 14, 6 } },
	-- risen in an S like a cobra, the neck bent back and the pad looking at whoever it is; then to its full height
	Gather = { up = { -28, -2, 64, 40, -66 }, side = { 22, 30, 24, 10, 0 } },
	SlamWarn = { up = { -26, 22, 116, 116, -8 }, side = { 10, 14, 10, -6, -14 } },
	SlamHigh = { up = { -8, 64, 100, 84, -22 }, side = { 8, 12, 10, 0, -10 } },
	SlamFall = { up = { -26, -8, 28, 22, 6 }, side = { 4, 0, -4, -5, -5 } },
	Slam = { up = { -36, -28, -14, -8, -4 }, side = { 0, -3, -5, -5, -5 } },
	Lie = { up = { -36, -29, -15, -8, -3 }, side = { 0, -2, -4, -3, 1 } },
	-- far out to its own side and high, bent back like a hook
	SweepWarn = { up = { -20, 16, 54, 50, 8 }, side = { 30, 44, 64, 100, 156 } },
	SweepHigh = { up = { -14, 34, 66, 58, 14 }, side = { 38, 58, 84, 122, 176 } },
	SweepIn = { up = { -14, -8, 2, 4, -8 }, side = { 0, 6, 28, 70, 124 } },
	Sweep = { up = { -14, -12, -6, 0, 2 }, side = { -10, -20, -16, 16, 74 } },
	SweepOut = { up = { -12, -6, 6, 16, 18 }, side = { -12, -26, -42, -48, -40 } },
	-- out of the way of another that swings low: straight up, close to her
	Aside = { up = { -14, 26, 84, 74, -6 }, side = { 24, 30, 22, 8, -8 } },
	-- after the call: all of it hangs
	-- at her end: on the floor before her, curled up
	Fallen = { up = { -38, -26, -6, 0, 0 }, side = { -20, -16, 100, 220, 290 } },
	FallenOut = { up = { -38, -26, -6, 0, 0 }, side = { -30, -20, 130, 260, 400 } },
	Droop = { up = { -20, 6, 60, -40, -80 }, side = { 26, 30, 20, 10, 0 } },
}
type Key = { at: number, to: string }
-- Each builds up all the way to `strike`, first fast, then slower and tighter; then it runs out along the feeler, and settles.
export type Move = { frames: number, hit: { number }, strike: number, next: number, keys: { Key } }
local MOVES: { [string]: Move } = {
	Slam = { frames = 180, hit = { 84, 94 }, strike = 63, next = 100, keys = { { at = 0, to = "Ready" }, { at = 16, to = "Gather" }, { at = 38, to = "SlamWarn" }, { at = 63, to = "SlamHigh" }, { at = 73, to = "SlamFall" }, { at = 82, to = "Slam" }, { at = 98, to = "Lie" }, { at = 166, to = "Ready" } } },
	Sweep = { frames = 198, hit = { 86, 104 }, strike = 66, next = 112, keys = { { at = 0, to = "Ready" }, { at = 36, to = "SweepWarn" }, { at = 66, to = "SweepHigh" }, { at = 78, to = "SweepIn" }, { at = 88, to = "Sweep" }, { at = 101, to = "SweepOut" }, { at = 184, to = "Ready" } } },
}
CradleMotion.Moves = MOVES

local function across(list: { number }, s: number): number -- s: 0 at her body to 1 at its end
	local x = math.clamp(s, 0, 1) * 4
	local i = math.min(math.floor(x), 3)
	local a, b, c, d = list[math.max(i, 1)], list[i + 1], list[i + 2], list[math.min(i + 3, 5)]
	local u, p, q = x - i, (c - a) / 2, (d - b) / 2
	return b + u * (p + u * (3 * (c - b) - 2 * p - q + u * (2 * (b - c) + p + q)))
end

-- Two angles at once, one flow through all keys.
local function shaped(move: Move, frame: number, s: number): (number, number)
	local keys = move.keys
	local i = #keys - 1
	while i > 1 and frame < keys[i].at do i -= 1 end
	local ka, kb, kc, kd = keys[math.max(i - 1, 1)], keys[i], keys[i + 1], keys[math.min(i + 2, #keys)]
	local a, b, c, d = SHAPES[ka.to], SHAPES[kb.to], SHAPES[kc.to], SHAPES[kd.to]
	local h0, h1, h2 = kb.at - ka.at, kc.at - kb.at, kd.at - kc.at
	local u = math.clamp((frame - kb.at) / h1, 0, 1)
	return FLOW.between(across(a.up, s), across(b.up, s), across(c.up, s), across(d.up, s), h0, h1, h2, u),
		FLOW.between(across(a.side, s), across(b.side, s), across(c.side, s), across(d.side, s), h0, h1, h2, u)
end

local function heading(up: number, side: number): Vector3 -- degrees; side: + is to the left (-X)
	local e, a = rad(up), rad(side)
	return Vector3.new(-sin(a) * cos(e), sin(e), -cos(a) * cos(e))
end

---------------------------------------------------------------------------
local CROWN = Vector3.new(0, cos(rad(20)), -sin(rad(20))) -- the way a feeler stands on a brow, in the axes of the sleeper
local PAD = CFrame.new(0, 5.1848, -0.3927) -- the pad on it: the model's
local MIDDLE = CFrame.new(0, 3, 0) -- the middle of a standing sleeper's root part, over its seat
local STOOD = (MIDDLE * STOOPER.headOf({ hips = CFrame.new(), W = { 0, 0, 0 }, N = { -CFG.Bow, 0, 0 } })):Inverse()

-- One round curve from a, leaving it along `out`, to b, coming in along `into`; its place and its way.
local function curved(a: Vector3, out: Vector3, b: Vector3, into: Vector3, u: number): (Vector3, Vector3)
	local far = (b - a).Magnitude
	local p, q = out * far, into * far
	local c, d = 3 * (b - a) - 2 * p - q, 2 * (a - b) + p + q
	return a + u * (p + u * (c + u * d)), p + u * (2 * c + 3 * u * d)
end

function CradleMotion.new(parts: any, feelers: { Feeler }, brood: { Pocket }): any
	local state: any = RIG.new(parts)
	state.t, state.meal, state.mealAt, state.calm = 0, 0, 0, 0
	state.woke, state.waves, state.heaves = 0, {}, 0
	state.eyes = EYES.groups(parts)
	state.beads, state.puffs, state.born, state.dark, state.ending = {}, {}, {}, 0, 0
	state.sleepers, state.feelers, state.brood = {}, {}, brood
	state.plates, state.lashes, state.balls, state.folds, state.bands, state.buds, state.scales, state.spring = {}, {}, {}, {}, {}, {}, {}, {}
	local mouth, count = Vector3.new(), 0
	for name, part in parts do
		if string.match(name, "^Knead") then mouth += part.pivot count += 1 end
	end
	mouth /= math.max(count, 1)
	state.mouth = mouth
	for name, part in parts do
		local n = tonumber(string.match(name, "%d+"))
		if string.match(name, "^Plate") then table.insert(state.plates, { name = name, axis = part.hinge, along = (n - 1) / 23, last = 0, coil = part.parent, side = string.byte(name, -1) % 5 })
		elseif string.match(name, "^Keel") then table.insert(state.plates, { name = name, axis = part.hinge, along = 1.02 + 0.05 * (4 - n), last = 0, keel = true, side = 0 })
		elseif string.match(name, "^Scale") then table.insert(state.scales, { name = name, axis = part.hinge, row = n, last = 0 })
		elseif string.match(name, "^Lash") then table.insert(state.lashes, { name = name, n = n, last = 99 })
		elseif string.match(name, "^Knead") then
			local inward = mouth - part.pivot
			table.insert(state.folds, { name = name, ring = n, column = string.byte(name, -1) - 65, inward = Vector3.new(inward.X, 0, inward.Z).Unit })
		elseif string.match(name, "^Band%dA$") then
			local names = {} for i, letter in { "A", "B", "C", "D" } do names[i] = "Band" .. n .. letter end
			local at, ways, off = {}, {}, {}
			for i, one in names do at[i] = parts[one].pivot end
			for i = 1, 4 do ways[i] = (at[math.min(i + 1, 4)] - at[math.max(i - 1, 1)]).Unit end
			for i = 1, 4 do off[i] = at[i] - curved(at[1], ways[1], at[4], ways[4], (i - 1) / 3) end
			table.insert(state.bands, { names = names, coil = part.parent, ways = ways, off = off })
		elseif string.match(name, "^Bud%d$") then table.insert(state.buds, { name = name, tip = name .. "Tip", n = n, axis = (part.pivot - parts.Crown.pivot).Unit:Cross(Vector3.new(0, 1, 0)).Unit })
		elseif string.match(name, "^Ball") then table.insert(state.balls, { name = name, n = n }) end
	end
	for _, list in { state.plates, state.lashes, state.folds, state.bands, state.buds, state.balls, state.scales } do table.sort(list, function(a, b) return (a.name or a.names[1]) < (b.name or b.names[1]) end) end
	for _, one in brood do state.born[one.name] = { at = parts[one.name].pivot, down = false, out = 0 } end
	for k, f in feelers do
		local path = table.clone(f.path)
		for _ = 1, 4 do -- no corners
			local before = path[1]
			for i = 2, LINKS do
				local here = path[i]
				path[i] = (before + here * 2 + path[i + 1]) / 4
				before = here
			end
		end
		f = { root = f.root, turn = f.turn, path = path }
		local seat = CFrame.new(f.root.X, CFG.Floor, f.root.Z) * -- on the floor under it: that is where the feeler's own model is measured from
			 CFrame.Angles(0, rad(f.turn), 0)
		local base, near, coil = f.path[LINKS + 1], math.huge, "Coil4"
		for _, plate in state.plates do -- it comes out from under the plate nearest to its end
			local far = (parts[plate.name].centre - base).Magnitude
			if plate.coil and far < near then near, coil = far, plate.coil end
		end
		local s: Strand = {
			seat = seat, path = f.path, rest = {}, home = CFrame.new(), padRest = CFrame.new(), coil = coil, grip = {}, floor = 7,
			at = {}, pad = CFrame.new(), points = table.clone(f.path), held = {}, ways = {}, goes = {}, long = {}, limp = {}, free = 0, turn = 0, way = "Middle", side = if f.root.X < 0 then 1 else -1, loose = 0, seed = k, waited = 1,
		}
		s.arm = table.find(CFG.Arms, k)
		local lies = 1
		for i, p in f.path do if p.Y < CFG.Floor + 0.9 then lies = math.max(lies, i) end end
		for i = 1, LINKS + 1 do s.grip[i] = MM.between(i, lies, LINKS) end
		for i, p in f.path do if p.Y < CFG.Floor + 0.6 then s.floor = i break end end
		for i = 1, LINKS do -- from her to the brow
			local way = f.path[i] - f.path[i + 1]
			s.ways[i], s.long[i] = way.Unit, way.Magnitude
		end
		-- let go, its end lies curled on the floor
		local turn = if k % 2 == 0 then 1 else -1
		for i = 1, LINKS do
			s.limp[i] = s.ways[i]
			if i < s.floor then
				local flatway = s.ways[s.floor]
				s.limp[i] = CFrame.Angles(0, turn * rad(27 * (s.floor - i) + 14 * sin(k * 2.3)), 0) * Vector3.new(flatway.X, 0, flatway.Z).Unit
			end
		end
		-- how its pieces are turned as it lies: each the shortest turn from the one before it, from the brow on
		local before, way = seat.Rotation, seat.Rotation * CROWN
		for i = 1, LINKS do
			local to = -s.ways[i]
			before = MM.align(way, to) * before
			way = to
			s.rest[i] = before
		end
		s.padRest = (s.rest[1] + f.path[1]):Inverse() * (seat * PAD)
		s.home = s.rest[LINKS]
		for i = 1, LINKS do s.at[i] = s.rest[i] + f.path[i] end
		s.pad = seat * PAD
		state.feelers[k] = s
		state.sleepers[k] = {}
	end
	local order = table.clone(state.feelers)
	table.sort(order, function(a, b) return a.seat.X < b.seat.X end) -- her tail is at -X
	for i, s in order do s.turn = i - 1 end
	return state
end

---------------------------------------------------------------------------
-- The sleepers: they stand bowed and breathe; let go, they are laid down on the floor, asleep.
---------------------------------------------------------------------------
local function dress(state: any, k: number)
	local s, f = state.sleepers[k], state.feelers[k]
	local breath = 0.5 + 0.5 * sin(2 * pi * (state.t / CFG.SleeperBreath + 0.37 * k))
	local lazy = 1 - MM.between(f.free, 0.4, 2.9)
	local lean = 1.6 * breath * lazy
	s.shrugR, s.shrugL = 0, 0
	s.hips = CFrame.new(0, -0.03 * (1 - breath) * lazy, 0)
	s.W, s.N = { lean, 0, 0 }, { -lean - CFG.Bow, 0, 0 }
	s.RS, s.LS = { 3 + (k * 5) % 4, 0, 3 + 1.5 * breath * lazy }, { 3 + (k * 7) % 5, 0, -3 - 1.5 * breath * lazy }
	s.RE, s.LE = { 7 + (k * 3) % 5, 0, 0 }, { 7 + (k * 11) % 6, 0, 0 }
	-- now and then one of them moves a hand
	local turn = state.t / 6.5 + MM.chance(k) * 9
	local hand = if MM.chance(math.floor(turn) * 3 + k) < 0.2 then MM.swell(turn % 1, 0.4, 0.43, 0.45, 0.55) else 0
	s.RW, s.LW = { 14 * hand * lazy, 0, 0 }, { 0, 0, 0 }
	s.RH, s.LH, s.RK, s.LK, s.RA, s.LA = { 0, 0, 2 }, { 0, 0, -2 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, -2 }, { 0, 0, 2 }
	s.chest = Vector3.new()
	STOOPER.lay(s, f.way, f.free, breath)
end

---------------------------------------------------------------------------
-- The feelers
---------------------------------------------------------------------------
-- Turns the pieces so they run through the points, from her body to the end: each the shortest turn from the one before it, so nothing twists.
local function dressStrand(s: any, first: CFrame)
	local before, way = first, first * CROWN
	for i = LINKS, 1, -1 do
		local to = (s.points[i + 1] - s.points[i]).Unit -- a piece grows from its end towards her
		before = MM.align(way, to) * before
		way = to
		s.at[i] = before + s.points[i]
	end
end

local function lieDown(p: Vector3): Vector3 -- never below the floor, and without a corner where it comes to it
	local over = p.Y - (CFG.Floor + CFG.Lie)
	return Vector3.new(p.X, CFG.Floor + CFG.Lie + (if over > 1 then over else math.log(1 + math.exp(6 * over)) / 6), p.Z)
end

local function strand(state: any, s: any, dt: number, input: Input, hum: number, held: boolean, ripple: number, droop: number, fighting: boolean, ending: boolean, fallen: number)
	local moved = carry(state, s.coil)
	local first = moved.Rotation * s.home
	local lies = MM.between(s.free, GO.Open[1], GO.Lift[2]) * (if s.arm and (not ending or s.loose > 0) then MM.smooth(1.5 * s.loose) else 1) -- how far it has forgotten where it held on
	-- taking one up again it goes down to the head where that lies, holds on, and lifts it all the way
	local onto = if s.takes then MM.between(s.free, 2.4, 3.4) else 0
	local gone = if onto > 0 then s.seat * MIDDLE * STOOPER.headOf(state.sleepers[s.seed]) * STOOD * s.seat:Inverse() else s.seat
	if lies < 1 then -- a brow at one end, her plate at the other
		for i = 1, LINKS + 1 do
			local g, p = s.grip[i], s.path[i]
			if g > 0 then p = p:Lerp(moved * p, g) end
			if ripple > 0 and i >= s.floor then -- the light lifts it a little as it passes under the skin
				p += Vector3.new(0, 0.12 * MM.smooth(1 - math.abs(i - ((LINKS + 6) * ripple - 2)) / 2.5), 0)
			end
			if s.free > 0 and i < s.floor then -- the pad goes down with the head
				local down = s.seat.Rotation * STOOPER.headGone(s.way, s.free)
				if onto > 0 then down = down:Lerp(gone * p - p, onto) end
				p += down * ((s.floor - i) / (s.floor - 1))
				p = Vector3.new(p.X, math.max(p.Y, CFG.Floor + CFG.Lie), p.Z)
			end
			s.held[i] = p
		end
	end
	if held and s.free == 0 then
		for i = 1, LINKS + 1 do s.points[i] = s.held[i] end
		dressStrand(s, first)
		return
	end
	s.points[LINKS + 1] = moved * s.path[LINKS + 1]
	local strike = s.arm and input.strikes and input.strikes[s.arm]
	local own = s.strike
	if strike then
		if not own or own.move ~= strike.move or strike.frame < own.frame then own = { move = strike.move, aim = math.clamp(strike.aim * s.side, CFG.Aim[1], CFG.Aim[2]) } s.strike = own end
		own.frame = strike.frame
		if own.frame < MOVES[own.move].strike - 4 then own.aim = math.clamp(strike.aim * s.side, CFG.Aim[1], CFG.Aim[2]) end -- until it comes forward it may still follow whom it is meant for
	end
	local act = soft(state, "act" .. s.seed, if strike then 1 else 0, 14, dt)
	local aside = 0
	if s.arm then
		local other = false
		for arm, one in input.strikes or {} do if arm ~= s.arm and one.move == "Sweep" and one.frame < MOVES.Sweep.hit[2] + 20 then other = true end end
		aside = soft(state, "aside" .. s.seed, if other then 1 else 0, 6, dt) * (1 - act)
	end
	for i = LINKS, 1, -1 do
		local along = (LINKS - i + 0.5) / LINKS
		local way = s.ways[i]:Lerp(s.limp[i], if s.arm and not ending then 0 else 1).Unit
		if s.arm then
			local up, side = across(SHAPES.Ready.up, along), across(SHAPES.Ready.side, along)
			if s.arm > 2 then up, side = up - 10 * along, side + 10 else side *= 0.6 end -- the outer two stand lower and wider
			-- it weaves, the wave runs outward
			local t = state.t * 1.5 + s.seed * 1.9
			up += CFG.Weave * along * sin(t - 4 * along) * (1 - act)
			side += 1.6 * CFG.Weave * along * sin(0.62 * t - 3.2 * along + 1) * (1 - act)
			up -= CFG.Swell.Draw * along * state.heaves * (1 - act)
			if hum > 0 then up += 5 * hum * along * sin(state.t * 2 * pi * 6 - 5 * along) end -- all of them tremble with the call
			if aside > 0 then
				local u, v = across(SHAPES.Aside.up, along), across(SHAPES.Aside.side, along)
				if s.arm > 2 then u, v = u - 16 * along, v + 37 end
				up, side = up + (u - up) * aside, side + (v - side) * aside
			end
			if droop > 0 then
				local u, v = across(SHAPES.Droop.up, along), across(SHAPES.Droop.side, along)
				up, side = up + (u - up) * droop, side + (v - side) * droop
			end
			if fallen > 0 then
				local shape = if s.arm > 2 then SHAPES.FallenOut else SHAPES.Fallen
				local u, v = across(shape.up, along), across(shape.side, along)
				up, side = up + (u - up) * fallen, side + (v - side) * fallen
			end
			if own and act > 0 then
				local move = MOVES[own.move]
				local u, v = shaped(move, own.frame - 60 * CFG.Swing * along, along)
				local crest = (own.frame - move.strike) / (move.hit[2] + 6 - move.strike)
				if crest > 0 and crest < 1.6 then u += CFG.Crest[1] * MM.smooth(1 - math.abs(along - 1.2 * crest) / CFG.Crest[2]) end
				v += math.deg(own.aim) * MM.between(own.frame, move.strike - 4, move.hit[1]) * math.min(1, along * 3)
				local swaying = along * MM.swell(own.frame, 4, 18, 24, move.strike) -- its end sways, less and less as it aims
				u += CFG.Teeter * swaying * sin(0.24 * own.frame - 3 * along)
				v += 1.6 * CFG.Teeter * swaying * cos(0.24 * own.frame - 3 * along)
				if s.arm > 2 then v += CFG.Apart * along * FLOW.drawn(own.frame, 0, move.strike, move.hit[1]) end
				up, side = up + (u - up) * act, side + (v - side) * act
			end
			local risen = s.loose
			if risen > 0 then
				local to = heading(up, side * s.side)
				local axis, angle = MM.align(way, to):ToAxisAngle()
				way = CFrame.fromAxisAngle(axis, angle * MM.smooth(math.clamp(risen * 1.35 - 0.35 * (if s.sinks then 1 - along else along), 0, 1))) * way
			end
		end
		s.goes[i] = way
	end
	for i = LINKS, 1, -1 do -- each piece goes half the way of its neighbours: no corners
		local way = (2 * s.goes[i] + s.goes[math.min(i + 1, LINKS)] + s.goes[math.max(i - 1, 1)]).Unit
		s.points[i] = lieDown(s.points[i + 1] + way * (s.long[i] + (LONG - s.long[i]) * s.loose))
	end
	if lies < 1 then -- from there its end comes off the brow, up first
		for i = 1, LINKS + 1 do s.points[i] = s.held[i]:Lerp(s.points[i], lies) end
	end
	local off = if s.takes then 0 else 1.1 * MM.swell(s.free, GO.Open[1], GO.Open[2], GO.Open[2] + 0.1, GO.Lift[2])
	if off > 0 then for i = 1, s.floor do s.points[i] += Vector3.new(0, off * (1 - (i - 1) / s.floor), 0) end end
	dressStrand(s, first)
end

---------------------------------------------------------------------------
-- One frame
---------------------------------------------------------------------------
function CradleMotion.update(state: any, dt: number, input: Input): ({ [string]: CFrame }, { any })
	state.t += dt
	local t, parts = state.t, state.parts
	local mode = input.mode or "still"
	local look = input.look
	local fighting, ending = mode == "fighting", mode == "ending"
	state.ending = if ending then state.ending + dt else 0
	local gone = state.ending
	local call = if fighting and input.call and input.call < CFG.Call.Over then input.call else nil
	local hum = if call then MM.swell(call, 0, 0.5, CFG.Call.Hum - 0.3, CFG.Call.Hum) else 0
	local silent = soft(state, "silent", if call and call > CFG.Call.Hum then 1 else 0, 7, dt)
	local shut = soft(state, "shut", if input.guard or (gone > 0 and gone < END.Hold) then 1 else 0, 13, dt)
	local still = math.max(silent, MM.swell(gone, 0.2, 0.6, END.Hold - 0.4, END.Hold)) -- even her breath stops
	local spent = MM.between(gone, END.Hold, END.Sink)
	local hurt = if input.hurt then MM.pulse(input.hurt, 0.09, 0.7) else 0
	local wary = soft(state, "wary", if fighting then 1 else 0, 2.5, dt)
	state.calm += dt * (1 - still) * (1 - 0.6 * spent)
	local calm = state.calm

	-- the meal
	local since = calm - state.mealAt
	if not state.mealLong then state.mealLong = CFG.Meal[1] end
	if since > state.mealLong then
		state.meal += 1
		state.mealAt += state.mealLong
		since -= state.mealLong
		state.mealLong = CFG.Meal[1] + (CFG.Meal[2] - CFG.Meal[1]) * MM.chance(state.meal)
	end
	local fed = (1 - wary) * (1 - math.min(1, gone))
	local runs = (since - CFG.Draw) / (CFG.Gulp - CFG.Draw) -- 0 at the end of her tail to 1 in the neck
	local function passing(along: number, wide: number): number return fed * MM.smooth(1 - math.abs(runs * 1.25 - 0.12 - along) / wide) end
	local gulp = fed * MM.swell(since, CFG.Gulp - 0.5, CFG.Gulp + 0.1, CFG.Gulp + 0.3, CFG.Squeeze + 0.2)
	local squeeze = fed * MM.swell(since, CFG.Squeeze - 0.35, CFG.Squeeze + 0.25, CFG.Squeeze + 0.35, CFG.Drop + 0.5)

	-- her body: it hangs just over the floor, and every coil breathes a little after the one before it
	local breath = 2 * pi * calm / CFG.Breath
	local sink = END.Low * spent
	local alive = 1 - spent
	local rise = CFG.Bob * alive * (1 - 0.6 * wary) * sin(breath - 0.9) + 0.35 * wary * alive - 0.9 * hurt + 0.8 * hum - 1.3 * silent - 0.5 * shut * alive
	local sway = CFG.Sway * alive * sin(breath * 0.43)
	-- she draws back before a strike and gives herself into it; the coils follow
	local heave, swingTo, jar = 0, 0, 0
	local W = CFG.Swell
	local waves = state.waves -- when a swell set out from the end of her tail, frames ago
	table.clear(waves)
	local puffs = state.puffs
	table.clear(puffs)
	local wind = 0 -- how near the next strike is
	for arm, one in input.strikes or {} do
		local move = MOVES[one.move]
		local f = one.frame
		wind = math.max(wind, FLOW.drawn(f, 0, move.strike, move.hit[1]))
		local go = MM.swell(f, move.strike, move.hit[1] + 3, move.hit[1] + 6, move.frames - 40) - CFG.Rear * MM.swell(f, 4, move.strike, move.strike, move.hit[1])
		heave += go
		table.insert(waves, f - move.hit[1] + W.Ahead)
		if one.move == "Slam" and f > move.hit[1] then -- it lands: the floor jars her, and dust goes up along it
			local ago = (f - move.hit[1]) / 60
			jar += MM.pulse(ago, 0.03, 0.5) * sin(ago * 2 * pi * 11)
			local s = state.feelers[CFG.Arms[arm]]
			if ago < CFG.Dust then for i = 1, 9, 2 do table.insert(puffs, { s.points[i], 0.8 + 2.6 * math.sqrt(ago / CFG.Dust), 0.5 * (1 - ago / CFG.Dust) * math.min(1, ago * 20) }) end end
		end
		swingTo += go * (if one.move == "Sweep" then -1.6 else 0.7) * state.feelers[CFG.Arms[arm]].side
	end
	heave = soft(state, "heave", math.clamp(heave, -1, 1), 13, dt)
	state.heaves = heave
	local close = soft(state, "close", if #waves > 0 then W.Close else 0, 2.5, dt)
	local function swelling(along: number): number -- how much of the swells before her strikes is here now
		local most = 0
		for _, f in waves do most = math.max(most, MM.smooth(1 - math.abs(f - W.Ahead * 0.85 * along) / W.Wide)) end
		return most
	end
	swingTo = soft(state, "swingTo", math.clamp(swingTo, -2, 2), 13, dt)
	local lean = Vector3.new(sway + 0.12 * jar, rise - sink + 0.3 * jar, 0.7 * CFG.Sway * alive * sin(breath * 0.31 + 1) + 1.6 * hurt) + Vector3.new(0, -0.35, -0.8) * heave
	place(state, "Root", CFrame.new(lean) * CFrame.Angles(rad(0.5 * alive * sin(breath * 0.31 + 0.4) + 4 * hurt - 2.4 * heave), rad(CFG.Yaw * alive * sin(breath * 0.37) + 1.6 * swingTo), rad(CFG.Roll * alive * sin(breath - 1.6) - 2.5 * hurt - END.Roll * spent)))
	local C = CFG.Curls
	state.woke = if fighting then state.woke + dt else 0
	local goal = if shut > 0.5 then C.Guard elseif hum > 0.5 then C.Hum elseif silent > 0.5 then C.Open elseif state.woke > CFG.Wake then C.Ready else C.Asleep
	local drip = fed * MM.swell(since, CFG.Gulp - 1.4, CFG.Gulp, CFG.Drop + CFG.Fall, CFG.Drop + CFG.Fall + 2) -- she bends over it to feed it
	local quick = if shut > 0.5 or call then 5 else 2.2
	for _, name in COILS do
		local far = CFG.Tight[name]
		if not far then place(state, name, RIG.Stay) continue end
		local along = ALONG[name]
		local tail = along < 0.41
		local k = if tail then 1 else 2
		local base, depth = goal[k], goal[3]
		base += (C.Feeding[k] - base) * drip
		depth += (C.Feeding[3] - depth) * drip
		-- the ends lead and the middle follows
		local at = soft(state, KEY_CURL[name], base, quick * (0.75 + 0.6 * math.abs(along - 0.41)), dt)
		local wide = soft(state, KEY_WIDE[name], depth, 2, dt)
		if gone > END.Hold then
			local start = END.Hold + END.Unroll[1] * (if tail then (0.41 - along) else (along - 0.41)) * 9
			at += (C.Limp[k] - at) * MM.between(gone, start, start + END.Unroll[2])
			if not tail then at += (C.Last - at) * MM.between(gone, END.Hang[1], END.Hang[2]) end -- last of all her neck sinks forward over it
		end
		at += wide * alive * (1 - still) * sin(breath - CFG.Later * 2 * pi * along)
		if input.hurt then at += CFG.Jerk[1] * MM.pulse(input.hurt - CFG.Jerk[2] * along, 0.09, 0.55) end
		local bend = far * (at + 0.3 * passing(along, 0.25) + 0.3 * heave + close + W.Curl * swelling(along))
		place(state, name, CFrame.Angles(0, 0, rad(if tail then -bend else bend)))
	end
	-- the unborn hangs in its skin and comes after her
	local lagX = swung(state, "lagX", lean.X, CFG.Lag, CFG.Damp, dt) - lean.X
	local lagY = swung(state, "lagY", lean.Y, CFG.Lag * 1.4, CFG.Damp, dt) - lean.Y
	local lagZ = swung(state, "lagZ", lean.Z, CFG.Lag, CFG.Damp, dt) - lean.Z
	local lag = Vector3.new(bounded(lagX, 0.3), bounded(lagY, 0.25), bounded(lagZ, 0.3)) * CFG.Hang * 2
	place(state, "Veil", CFrame.new(lag * 0.6 + Vector3.new(0, 0.45 * alive * (1 - wary) * sin(breath - 1.7) - END.Settle * spent, 0)) * CFrame.Angles(0, 0, rad(-5 * lagX)))
	local veil = carry(state, "Veil")
	local pulse = 0.5 + 0.5 * sin(breath * 1.6)
	local small = -0.1 * shut
	local struck = since - CFG.Drop - 0.55 * CFG.Fall -- where the drop goes through it the skin rings
	local ring = if struck > 0 and struck < 3 then 0.32 * fed * math.exp(-1.7 * struck) * sin(struck * 9) else 0
	tilt(state, "VeilTop", CFrame.new(0, -0.1 * squeeze + small - ring, 0))
	tilt(state, "VeilUnder", CFrame.new(0, -0.05 * pulse + 0.05 * squeeze - small, 0))
	tilt(state, "VeilLeft", CFrame.new(-0.07 * pulse - small - 0.6 * ring, 0, 0))
	tilt(state, "VeilRight", CFrame.new(0.07 * pulse + small + 0.6 * ring, 0, 0))
	tilt(state, "VeilFront", CFrame.new(0, 0, -0.09 * pulse - 0.06 * squeeze - small - 0.6 * ring))
	tilt(state, "VeilBack", CFrame.new(0, 0, 0.06 * pulse + small))
	-- it stirs once after a drop, and shrinks into itself when she is struck
	local stir = fed * (MM.swell(since, CFG.Stir - 0.2, CFG.Stir + 0.35, CFG.Stir + 0.6, CFG.Stir + 2) - 0.45 * MM.swell(since, CFG.Stir + 0.5, CFG.Stir + 1.1, CFG.Stir + 1.2, CFG.Stir + 2.6))
	local cower = soft(state, "cower", math.max(0.45 * wary, shut) * (1 - spent), 4, dt) + 0.5 * hurt
	local curled = stir + 0.8 * cower
	place(state, "Larva", CFrame.new(state.world.Root:VectorToObjectSpace(state.world.Veil.Position - state.world.Root * parts.Veil.pivot) + lag * 0.7 + Vector3.new(0, 0.2 * alive * sin(breath - 2) - 0.5 * spent, 0)) * CFrame.Angles(0, rad(2 * sin(breath * 0.5)), rad(1.5 * sin(breath * 0.7) + 7 * stir)))
	place(state, "Crown", CFrame.Angles(rad(CFG.Nod * 0.5 * stir), rad(CFG.Nod * stir), rad(-CFG.Nod * 0.4 * cower + sin(breath * 0.7 + 1))))
	for k = 4, 1, -1 do
		place(state, "Curl" .. k, CFrame.Angles(0, 0, rad((CFG.Curl * 0.5) * (5 - k) / 4 * (curled - 0.3 * MM.swell(since, CFG.Stir + 0.12 * k, CFG.Stir + 0.4 + 0.12 * k, CFG.Stir + 0.6, CFG.Stir + 1.6) * fed) + 0.8 * sin(breath * 0.9 - k))))
	end
	for _, b in state.buds do
		local reach = CFG.Bud * (stir * MM.chance(b.n * 3 + state.meal) - 0.6 * cower) + 2 * sin(calm * 0.8 + b.n * 1.7)
		place(state, b.name, CFrame.fromAxisAngle(b.axis, rad(reach)))
		tilt(state, b.tip, CFrame.fromAxisAngle(b.axis, rad(1.4 * reach + 3 * sin(calm * 1.1 + b.n * 2.4))))
	end
	for _, p in state.scales do
		local open = 1.2 + 1.2 * sin(breath * 0.9 - 0.4 * p.row) + 3 * math.max(0, stir) - 2 * cower
		tilt(state, p.name, CFrame.fromAxisAngle(p.axis, rad(math.clamp(open, 0, 5))))
	end
	-- neck and hood: the swallow goes through, she nods over the unborn. However the coils move, the folds stay just over the clear skin
	local turn = 0
	if look and fighting then -- her hood points to -X, and turns to who came near
		local h = state.world.Coil8 and state.world.Coil8.Position or Vector3.new()
		turn = math.clamp(math.atan2(-(look.Z - h.Z), h.X - look.X + 14), -1, 1)
	end
	turn = soft(state, "turn", turn * (1 - silent) * (1 - 0.6 * shut), 3.4, dt)
	local over = CFG.Hood * alive * (0.5 + 0.5 * sin(breath - 2.3)) * (1 - squeeze) * (1 - 0.7 * wary) + 0.15 + 0.6 * wary * (1 - shut) + 0.8 * hurt + 7 * hum + 0.5 * silent - 0.08 * squeeze + END.Lift * MM.swell(gone, END.Hold, END.Hang[1], END.Hang[1], END.Hang[2]) - 0.15 * MM.between(gone, END.Hang[1], END.Hang[2])
	local back = 0
	for pass = 1, 2 do
		for k = 1, 3 do
			local swell = fed * MM.smooth(1 - math.abs(since - CFG.Gulp - 0.16 * k) / 0.45)
			place(state, "Neck" .. k, (if k == 1 then CFG.Seat else RIG.Stay) * CFrame.Angles(0, rad(-CFG.Heed[1] * turn), 0) * CFrame.Angles(0, 0, rad(-1.6 * swell * (if k == 2 then -1 else 1)) - back / 3))
		end
		place(state, "Head", CFrame.Angles(0, rad(-CFG.Heed[2] * turn), 0) * CFrame.Angles(0, 0, -0.25 * back + rad(1.2 * silent)))
		if pass == 1 then
			local now, want = carry(state, "Head") * state.mouth, veil * state.mouth + Vector3.new(0, over, 0)
			back = (want.Y - now.Y) / math.max(state.world.Neck2.Position.X - now.X, 4) * 0.87 -- the head turns further than the neck that carries it
		end
	end

	-- the bands that hold the skin: one end grows out of her, the cup stays flat on the skin
	for _, b in state.bands do
		local body = carry(state, b.coil)
		local first, last = body * parts[b.names[1]].pivot, veil * parts[b.names[4]].pivot
		local out, into = body:VectorToWorldSpace(b.ways[1]), veil:VectorToWorldSpace(b.ways[4])
		for k, name in b.names do
			local turn = body:Lerp(veil, (k - 1) / 3).Rotation
			local spot, way = curved(first, out, last, into, (k - 1) / 3)
			local at = MM.align(turn * b.ways[k], way.Unit) * turn + spot + turn * b.off[k]
			local up = state.world[parts[name].parent]
			state.world[name] = at
			state.pose[name] = (up * state.seated[name]):ToObjectSpace(at)
		end
	end

	-- the folds of the hood knead; before a drop they draw tight, the ring at the top first
	for _, f in state.folds do
		local w = sin(2 * pi * calm / CFG.KneadTime + (3 - f.ring) * -1.1 - f.column * 0.5)
		local tight = fed * MM.swell(since, CFG.Squeeze - 0.45 + 0.14 * f.ring, CFG.Squeeze + 0.05 + 0.14 * f.ring, CFG.Squeeze + 0.12 + 0.14 * f.ring, CFG.Drop + 0.35)
		tilt(state, f.name, CFrame.new(f.inward * (CFG.Knead * alive * (w - 0.35) + CFG.KneadDraw * tight + 0.2 * shut - 0.2 * silent) + Vector3.new(0, 0.1 * w * alive + 0.12 * tight, 0)))
	end
	-- plates: open behind the light, stand up as she calls, all shut when she guards
	for _, p in state.plates do
		local open = CFG.Plate + CFG.PlateBreath * alive * (1 - 0.6 * wary) * (1 + sin(breath - 0.6 - CFG.Later * 2 * pi * p.along)) + CFG.PlateWave * passing(p.along, 0.16) + W.Plates * swelling(p.along) + CFG.Wary * wary
		if call then open += CFG.Call.Lift * hum * (0.5 + 0.5 * sin(11 * (call :: number) - 16 * math.abs(p.along - 0.4) + 0.7 * p.side)) end
		open += 2 * silent
		open = math.clamp(open * (1 - shut) * (1 - 0.8 * spent) - 4 * hurt, 0, CFG.PlateMax)
		if math.abs(open - p.last) > 0.02 then
			p.last = open
			tilt(state, p.name, CFrame.fromAxisAngle(p.axis, rad(open)))
		end
	end
	-- the thin legs stroke the hollow in one long wave
	local stroke = CFG.Lash
	for _, l in state.lashes do
		local phase = 2 * pi * calm / stroke[3] - l.n * stroke[2]
		local far = stroke[1] * alive * (1 - 0.55 * wary)
		tilt(state, l.name, CFrame.Angles(rad(0.45 * far * cos(phase) - 6 * shut), 0, rad(far * (sin(phase) + 0.25 * sin(2 * phase)))))
	end

	-- the brood turns over in its pockets, one here and one there; a wave of them is let out
	for _, b in state.balls do
		local out = state.born[b.name]
		if not (out and (out.out > 0 or out.grown)) then
			local turn = calm / 5 + MM.chance(b.n) * 7
			local much = MM.chance(math.floor(turn) + b.n * 5)
			local go = if much < 0.45 then MM.swell(turn % 1, 0.2, 0.34, 0.42, 0.7) else 0
			local up = Vector3.new(0, 0.05 * sin(breath + b.n), 0)
			place(state, b.name, CFrame.new(up) * CFrame.fromAxisAngle(Vector3.new(sin(b.n), cos(b.n * 2), cos(b.n)).Unit, rad(26 * go + 10 * fed * passing(b.n % 15 / 15, 0.1))))
		end
	end
	for k, one in state.brood do
		local out = state.born[one.name]
		local at = if input.birth then input.birth - (k - 1) * BIRTH.Each else -1
		if at <= 0 then
			if out.down then out.grown = 0 end
			out.out, out.down = 0, false
			if out.grown then -- the next one comes up from deep in the pocket
				out.grown += dt / BIRTH.Grow
				place(state, one.name, CFrame.new(one.out * (-2.6 * one.size * (1 - MM.smooth(math.min(1, out.grown))))))
				if out.grown >= 1 then out.grown = nil end
			end
			continue
		end
		out.out = at
		local part = parts[one.name]
		local body = carry(state, part.parent)
		local way = body:VectorToWorldSpace(one.out)
		local pushed = MM.between(at, 0, BIRTH.Push)
		local rim = body * part.pivot + way * (1.75 * one.size * pushed) -- it squeezes up into the rim and hangs there
		local fall = at - BIRTH.Push - BIRTH.Rest
		if fall <= 0 then
			out.at = rim
			out.speed = Vector3.new(way.X * 0.6 + BIRTH.Apart[(k - 1) % #BIRTH.Apart + 1], 1.5, -1).Unit * BIRTH.Out
			out.spin = 5 * pushed
		elseif not out.down then
			out.speed += Vector3.new(0, -BIRTH.Gravity * dt, 0)
			out.at += out.speed * dt
			out.spin += 7 * dt
			local low = CFG.Floor + one.size
			if out.at.Y < low then out.at = Vector3.new(out.at.X, low, out.at.Z) out.down = true end
		end
		if out.down then -- the ball on the floor is a creature of its own now: the one in the model hides deep in her body until she grows the next
			place(state, one.name, CFrame.new(one.out * (-2.6 * one.size)))
		else
			place(state, one.name, CFrame.new(body:Inverse() * out.at - part.pivot) * CFrame.Angles(-out.spin, 0, 0))
		end
	end

	-- the eyes in her hood find whoever is near one after another, and light up in that order as a strike builds; the unborn's only wander.
	-- At her end the lights go out one by one
	for _, on in state.eyes do
		local hers = on.on == "Head"
		EYES.update(on, dt, state.pose, if look and hers then RIG.carry(state, on.on):PointToObjectSpace(look) else nil, if hers then wind else 0, 1 - MM.between(gone, END.Hold, END.Sink))
	end

	-- the feelers
	local beads = state.beads
	table.clear(beads)
	for k, s in state.feelers do
		local let = false
		if s.arm and fighting then let = true end
		if ending and gone > END.Go + END.Each * s.turn then let = true end
		if let then s.free = math.min(s.free + dt * (if fighting then CFG.Haste else END.Gently), 60)
		elseif s.loose == 0 then s.free = math.max(0, math.min(s.free, GO.End) - dt * CFG.Haste) end -- first it lies down again, then it takes its sleeper up
		-- a loose one rises once its sleeper lies
		s.loose = math.clamp(s.loose + (if s.arm and fighting and s.free > GO.Open[1] then dt / CFG.Let elseif ending then 0 else -dt / CFG.Take), 0, 1)
		if s.loose == 0 or s.loose == 1 then s.sinks = s.loose == 1 end -- up: from her body on, the end trailing; down again: its end lies down last
		if s.free == 0 or let then s.takes = false elseif s.arm and s.free > GO.Open[1] then s.takes = true end
		local start = 2.4 * MM.chance(k + state.meal * 3)
		local light = (since - start) / 2.6
		s.waited += dt
		if let or s.free > 0 or hurt > 0 or s.waited >= 1 / CFG.HeldHz[if fighting then 2 else 1] then
			-- the first time all of them, from then on each at its own moment
			s.waited = if s.free > 0 then 1 elseif s.waited >= 1 then MM.chance(k) / CFG.HeldHz[2] else s.waited % (1 / CFG.HeldHz[2])
			dress(state, k)
			strand(state, s, dt, input, hum, not let, if fed > 0.3 and light > 0 and light < 1 then light else 0, silent, fighting, ending, MM.between(gone, END.Hold, END.Arms))
			s.pad = s.at[1] * s.padRest
			s.fresh = true
		end
		if fed > 0.05 and light > 0 and light < 1 then
			local x = 1 + light * LINKS
			local i = math.min(math.floor(x), LINKS)
			table.insert(beads, { s.points[i]:Lerp(s.points[i + 1], x - i) + Vector3.new(0, 0.1, 0), 0.34 * MM.swell(light, 0, 0.1, 0.92, 1), fed, 1.2 })
		end
	end
	-- a pale light under her own skin, breathing from the tail to the hood; at her end it goes out the same way
	for _, name in COILS do
		local along = ALONG[name]
		local lit = CFG.Glow * (0.55 + 0.45 * sin(breath - CFG.Later * 2 * pi * along)) + 0.6 * passing(along, 0.12)
		lit *= 1 - MM.between(gone, END.Hold + END.Out[1] * along, END.Hold + END.Out[1] * along + END.Out[2])
		if lit > 0.02 then table.insert(beads, { state.world[name] * CFG.Under[name], 2.2, lit }) end
	end
	-- in the neck, then a drop from the hood into the unborn
	local head = carry(state, "Head")
	local from = head * (state.mouth - Vector3.new(0, 1.6, 0))
	local crown = state.world.Crown * Vector3.new(0.2, 1.7, -0.6)
	for k = 0, 1 do
		local at = since - CFG.Drop - 0.55 * k
		if fed > 0.05 and at > -0.6 and at < CFG.Fall + 0.5 then
			local u = math.clamp(at / CFG.Fall, 0, 1)
			local size = (0.55 - 0.18 * k) * MM.between(at, -0.7, 0.1) * (1 - MM.between(at, CFG.Fall - 0.1, CFG.Fall + 0.4))
			table.insert(beads, { from:Lerp(crown + Vector3.new(0.5 * k, 0, 0), u ^ 2.2) - Vector3.new(0, 0.35 * MM.between(at, -0.7, 0), 0), size, fed, 1 + 1.1 * MM.swell(at, -0.5, 0.15, 0.5, CFG.Fall) })
		end
	end
	state.glow = fed * MM.swell(since, CFG.Drop + CFG.Fall - 0.3, CFG.Stir + 0.3, CFG.Stir + 0.5, CFG.Stir + 1.9) * alive -- the unborn, from within
	state.glowAt = state.world.Crown * Vector3.new(0, -0.5, -0.5)
	state.dark = END.Dark * MM.between(gone, END.Sink - 1.5, END.Sink + 3)
	return state.pose, state.sleepers
end

return CradleMotion
