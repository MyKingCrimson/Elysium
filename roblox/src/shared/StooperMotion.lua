--!strict
-- Purpose: how the Stooper moves while it feeds on its three sleepers: kneading, swallowing, breathing, a careful step. Maths only.
-- Dependencies: MotionMath.
-- Public: StooperMotion.new(parts) -> state; StooperMotion.update(state, dt, input) -> pose, sleepers.
--
-- parts: name -> { parent, pivot, centre, hinge? }, in studs from the middle sleeper's HumanoidRootPart, at rest (= feeding).
-- pose: name -> CFrame about the pivot, axes as at rest: exactly a Bone's Transform. sleepers: Middle, Right, Left -> R15 joint -> degrees, drop (studs).
-- What stays where it is, whatever the body does: its feet on the floor, its head on the middle sleeper's head, a pad on the brow of each other one.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any

export type Part = { parent: string?, pivot: Vector3, centre: Vector3, hinge: Vector3? }
export type Input = { look: Vector3? } -- the nearest player's head, in the axes of the root

local StooperMotion = {}

local CFG = {
	Breath = 6.4, -- seconds a breath; slower than the Keeper, it is twice as tall
	SleeperBreath = 4.6,
	Meal = { 3.4, 5 }, -- seconds from one swallow to the next, never even
	Twice = 0.45, -- how often the sleeper jolts a second time
	Again = 0.24, -- seconds between the two
	JoltRise = 0.07, JoltFall = 0.27, -- together under half a second
	Draw = 0.75, -- seconds before the jolt that the folds begin to tighten
	RowStep = 0.27, -- seconds the mouthful takes from one row of the neck to the next
	RowWide = 0.52, -- and how long before and after its middle a row feels it
	SwellNeck = 0.46, SwellBody = 0.28, -- studs the skin comes out (0.3 is tested on the body)
	Knead = 0.11, -- studs the folds go in and out, one ring after the other
	KneadTime = 2.1, -- seconds a wave
	Squeeze = 0.09, -- studs further in as it draws
	Plate = 1.2, PlateSwallow = 4, PlateFull = 1.6, -- degrees the plates stand open: always, as a mouthful goes under them, and just after
	PlateMax = 7, PlateMiddle = 0.2, -- never more; the middle one of three lies on its neighbours and opens this share
	Keel = 1.6, -- degrees the plates on its head ride on the kneading
	Lean = 1.4, -- degrees the hump breathes
	Haul = 2.6, -- degrees the hump goes back with a swallow, a beat behind the neck
	Notice = 30, -- studs: closer than this and it stops for a moment
	Freeze = 2.6, -- seconds it stops
	StepEvery = 3, -- meals between two steps
	StepTime = 1.5, StepHigh = 0.55, StepFar = 0.5, -- seconds, studs up, studs aside
	Bow = { Right = 24, Left = 28 }, -- degrees the heads of the outer two hang (the model's `seats`)
	Finger = 4, -- meals between the moments all three sleepers move one hand
}

local rad, sin, pi = math.rad, math.sin, math.pi
local ROWS = 8 -- rows of swelling skin: 5 in the neck, 3 in the body
local NECK_ROWS = 5
local SIDES = { "Left", "Right" }

type Swelling = { name: string, out: Vector3, row: number }
type Fold = { name: string, inward: Vector3, ring: number, column: number }
type Plate = { name: string, axis: Vector3, row: number, share: number, keel: boolean }
type Leg = { names: { string }, at: Vector3, from: Vector3, to: Vector3, since: number, home: boolean }
type Palp = { base: string, tip: string, side: number, row: number, seed: number }
export type State = {
	parts: { [string]: Part }, pose: { [string]: CFrame }, world: { [string]: CFrame }, sleepers: { [string]: any },
	swells: { Swelling }, folds: { Fold }, plates: { Plate }, legs: { Leg }, palps: { Palp }, springs: { [string]: any },
	t: number, lung: number, wave: number, meal: number, mealAt: number, mealLong: number, stopped: number, near: boolean,
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function StooperMotion.new(parts: { [string]: Part }): State
	local state: State = {
		parts = parts, pose = {}, world = {}, sleepers = { Middle = {}, Right = {}, Left = {} },
		swells = {}, folds = {}, plates = {}, legs = {}, palps = {}, springs = {},
		t = 0, lung = 0, wave = 0, meal = 0, mealAt = 1.2, mealLong = CFG.Meal[1], stopped = 0, near = false,
	}
	local middle: { [string]: Vector3 }, count: { [string]: number } = {}, {}
	local function gather(key: string, at: Vector3)
		middle[key] = (middle[key] or Vector3.new()) + at
		count[key] = (count[key] or 0) + 1
	end
	for name, part in parts do
		state.pose[name] = CFrame.new()
		local row = string.match(name, "^Swell(%d)[LR]")
		if row then gather("Swell" .. row, part.pivot) end
		local ring = string.match(name, "^Knead(%d)")
		if ring then gather("Knead" .. ring, part.pivot) end
	end
	for name, part in parts do
		local row, ring = string.match(name, "^Swell(%d)"), string.match(name, "^Knead(%d)")
		if row then
			local out = part.pivot - middle["Swell" .. row] / count["Swell" .. row]
			if out.Magnitude > 0.05 then table.insert(state.swells, { name = name, out = out.Unit, row = tonumber(row) :: number }) end
		elseif ring then
			local inward = flat(middle["Knead" .. ring] / count["Knead" .. ring] - part.pivot)
			table.insert(state.folds, { name = name, inward = inward.Unit, ring = tonumber(ring) :: number, column = string.byte(name, -1) - 65 })
		elseif part.hinge and (string.match(name, "^Plate") or string.match(name, "^Keel")) then
			table.insert(state.plates, {
				name = name, axis = part.hinge.Unit, row = tonumber(string.match(name, "%d+")) :: number,
				share = if string.match(name, "Mid$") then CFG.PlateMiddle else 1, keel = string.match(name, "^Keel") ~= nil,
			})
		end
	end
	for n = 1, 3 do
		for s, side in SIDES do
			local leg = "Leg" .. n .. side
			if parts[leg .. "Foot"] then
				table.insert(state.legs, { names = { leg, leg .. "Knee", leg .. "Shin", leg .. "Foot" }, at = Vector3.new(), from = Vector3.new(), to = Vector3.new(), since = 1e3, home = true })
			end
			local palp = "Palp" .. n .. side
			if parts[palp] then table.insert(state.palps, { base = palp, tip = palp .. "Tip", side = if s == 1 then -1 else 1, row = 6 - n, seed = n * 2 + s }) end
		end
	end
	table.sort(state.folds, function(a, b) return a.name < b.name end)
	table.sort(state.plates, function(a, b) return a.name < b.name end)
	table.sort(state.swells, function(a, b) return a.name < b.name end)
	return state
end

local function soft(state: State, name: string, goal: number, speed: number, dt: number): number
	local s = state.springs[name]
	if not s then
		s = { x = goal, v = 0 }
		state.springs[name] = s
	end
	return MM.follow(s, goal, speed, dt)
end

-- Puts a bone where its parent carries it, turned by `turn` (its own Transform), and keeps where that is.
local function place(state: State, name: string, turn: CFrame)
	local part = state.parts[name]
	if not part then return end
	local base = CFrame.new(part.pivot)
	local up = part.parent
	if up then base = state.world[up] * CFrame.new(part.pivot - state.parts[up].pivot) end
	state.pose[name] = turn
	state.world[name] = base * turn
end

-- The same, but `turn` is how it must stand in the axes of the root.
local function stand(state: State, name: string, turn: CFrame)
	local up = (state.parts[name] :: Part).parent :: string
	place(state, name, state.world[up].Rotation:Inverse() * turn.Rotation)
end

-- A chain whose end stays put: `first` starts at its joint, `second` halfway, and `last` is at `to`, turned as `way`.
local function hold(state: State, names: { string }, first: number, second: number, last: number, to: Vector3, way: CFrame, roll: number)
	local parts = state.parts
	local up = parts[names[first]].parent :: string
	local held = state.world[up]
	local from = held * (parts[names[first]].pivot - parts[up].pivot)
	local one, two = MM.reach(parts[names[first]].pivot, parts[names[second]].pivot, parts[names[last]].pivot, from, to, held, roll)
	for k, name in names do
		if k >= last then stand(state, name, way) elseif k >= second then stand(state, name, two) else stand(state, name, one) end
	end
end

local ARMS = { Left = {}, Right = {} } :: { [string]: { string } }
for side, names in ARMS do
	for k = 1, 7 do names[k] = "Arm" .. side .. k end
	names[8] = "Pad" .. side
end
local NECK = { "Neck1", "Neck2", "Neck3", "Neck4", "Neck5", "Neck6", "Head" }

---------------------------------------------------------------------------
-- One frame
---------------------------------------------------------------------------
function StooperMotion.update(state: State, dt: number, input: Input): ({ [string]: CFrame }, { [string]: any })
	state.t += dt
	local t, parts = state.t, state.parts
	-- someone comes near: everything stops for a moment, then it goes on eating
	local near = input.look ~= nil and flat(input.look - Vector3.new(0, 0, 8)).Magnitude < CFG.Notice
	if near and not state.near then state.stopped = CFG.Freeze end
	state.near = near
	state.stopped = math.max(0, state.stopped - dt)
	local since = t - state.mealAt
	local busy = since > -CFG.Draw and since < ROWS * CFG.RowStep -- a mouthful on its way is finished first
	local go = soft(state, "go", if state.stopped > 0 and not busy then 0 else 1, 7, dt)
	state.mealAt += dt * (1 - go)
	since = t - state.mealAt
	if since > state.mealLong then
		state.meal += 1
		state.mealAt += state.mealLong
		since -= state.mealLong
		state.mealLong = CFG.Meal[1] + (CFG.Meal[2] - CFG.Meal[1]) * MM.chance(state.meal)
		if state.meal % CFG.StepEvery == 1 then -- one leg feels for another place; its next step takes it home
			local leg = state.legs[1 + math.floor(MM.chance(state.meal + 50) * #state.legs)]
			if leg then
				local a = MM.chance(state.meal + 90) * 2 * pi
				leg.from, leg.since = leg.at, -1.7
				leg.to = if leg.home then Vector3.new(math.cos(a), 0, sin(a)) * CFG.StepFar else Vector3.new()
				leg.home = not leg.home
			end
		end
	end
	local coming = since - state.mealLong -- up to the next swallow (0)

	-- what the folds, the neck and the hump feel of a mouthful
	local draw = math.max(MM.swell(since, -CFG.Draw, -0.05, 0.05, 0.6), MM.swell(coming, -CFG.Draw, -0.05, 0.05, 0.6))
	local jolt = MM.pulse(since, CFG.JoltRise, CFG.JoltFall)
	local second = if MM.chance(state.meal + 20) < CFG.Twice then 0.7 * MM.pulse(since - CFG.Again, CFG.JoltRise, CFG.JoltFall) else 0
	local function passing(row: number): number -- 1 (at the head) to 8 (in the hump)
		local middle = 0.25 + (row - 1) * CFG.RowStep
		return MM.smooth(1 - math.min(math.abs(since - middle), math.abs(coming - middle)) / CFG.RowWide)
	end
	local full = soft(state, "full", MM.swell(since, 1.9, 2.6, 2.7, 3.4), 2.2, dt) -- it sinks into the hump and is gone slowly

	-- breath: the sleepers first, the creature a beat later and slower
	state.lung += dt * go
	state.wave += dt * go * (1 - 0.8 * draw)
	local breath = sin(state.lung * 2 * pi / CFG.SleeperBreath)
	local echo = sin((state.lung - 1.3) * 2 * pi / CFG.Breath)
	local later = sin((state.lung - 1.9) * 2 * pi / CFG.Breath)
	local haul = soft(state, "haul", CFG.Haul * MM.swell(since, 0.1, 0.8, 1.2, 2.6), 9, dt)
	local shift = soft(state, "shift", 0.5 * sin(state.lung * 0.37) + 0.3 * sin(state.lung * 0.23 + 1), 4, dt)

	-- body
	place(state, "Root", CFrame.new())
	place(state, "Hump", CFrame.new(0.22 * shift, 0.09 * echo - 0.05 * haul, 0.06 * haul) * CFrame.Angles(rad(CFG.Lean * 0.5 * echo + haul), 0, rad(0.7 * shift)))
	place(state, "Chest", CFrame.Angles(rad(CFG.Lean * later - 0.55 * haul), 0, rad(-0.5 * shift)))
	place(state, "Trunk", CFrame.Angles(rad(-0.6 * echo - 0.7 * haul), 0, rad(-0.5 * shift)))
	for k, name in { "Tail1", "Tail2", "Tail3" } do
		place(state, name, CFrame.Angles(rad(-0.12 * haul), rad(0.9 * sin(state.lung * 0.5 - k * 0.8)), 0))
	end
	local flick = MM.swell(since, 2.6, 2.9, 3, 3.5) * (if state.meal % 5 == 2 then 1 else 0)
	place(state, "TailEnd", CFrame.Angles(rad(4 * flick), rad(7 * flick), 0))

	-- feet stay where they stand; one that steps lifts, feels its way and settles
	for _, leg in state.legs do
		leg.since += dt * go
		local u = MM.between(leg.since, 0.15, CFG.StepTime - 0.2)
		local up = CFG.StepHigh * MM.swell(leg.since, 0, CFG.StepTime * 0.45, CFG.StepTime * 0.5, CFG.StepTime)
		leg.at = leg.from:Lerp(leg.to, u)
		local shin = parts[leg.names[3]]
		local bend = CFrame.Angles(rad(9 * up), 0, 0)
		hold(state, leg.names, 1, 2, 3, shin.pivot + leg.at + Vector3.new(0, up, 0), bend, 0)
	end

	-- neck and head: the head sits on the middle sleeper's head, the neck gives between it and the chest
	local tug = 0.05 * (jolt + second) + 0.03 * draw
	local mouth = parts.Neck5
	hold(state, NECK, 1, 3, 5, mouth.pivot + Vector3.new(0, tug, 0), CFrame.new(), rad(5 * sin(state.lung * 0.8) + 3 * haul))
	-- a pad on the brow of each of the other two; the arm sways between shoulder and pad
	for index, side in SIDES do
		local names = ARMS[side]
		hold(state, names, 1, 3, 5, parts[names[5]].pivot, CFrame.new(), rad(3.5 * sin(state.lung * 0.62 + index * 2)))
	end

	-- the folds knead: the ring at the sleeper's neck first, then up; all of them draw tight before a swallow
	for _, f in state.folds do
		local w = sin(state.wave * 2 * pi / CFG.KneadTime - (3 - f.ring) * 1.15 - f.column * 0.42)
		local open = MM.swell(since, 0.04, 0.2, 0.3, 0.75) * (if f.ring == 1 then 1 else 0.35) -- the mouthful goes up through them
		local inward = CFG.Knead * (w - 0.35) * (0.55 + 0.45 * go) + CFG.Squeeze * draw - 0.2 * open
		place(state, f.name, CFrame.new(f.inward * inward + Vector3.new(0, 0.4 * CFG.Knead * w + 0.06 * draw, 0)))
	end
	for _, b in state.swells do
		place(state, b.name, CFrame.new(b.out * ((if b.row <= NECK_ROWS then CFG.SwellNeck else CFG.SwellBody) * passing(b.row))))
	end
	for _, p in state.plates do
		local open: number
		if p.keel then
			open = CFG.Keel * (1 + sin(state.wave * 2 * pi / CFG.KneadTime - 2.6 - p.row * 0.7)) + 2 * draw
		else
			-- rows 15 to 13 lie over the end of the neck and the front of the hump, the rest further back
			local row = 6 + (15 - p.row) * 0.55
			open = CFG.Plate * (1 + 0.5 * echo) + CFG.PlateSwallow * passing(row) + CFG.PlateFull * full * math.clamp((p.row - 7) / 4, 0, 1)
		end
		place(state, p.name, CFrame.fromAxisAngle(p.axis, rad(math.clamp(open, 0, CFG.PlateMax) * p.share)))
	end
	-- the thin feelers on the neck: spread as the mouthful goes by, else one of them taps now and then
	for _, p in state.palps do
		local part = parts[p.base]
		local by = passing(p.row)
		local beat = state.lung * 0.45 + MM.chance(p.seed) * 7
		local turn = math.floor(beat)
		local tap = if MM.chance(turn * 7 + p.seed) < 0.3 then MM.swell(beat - turn, 0.1, 0.25, 0.3, 0.55) else 0
		place(state, p.base, CFrame.Angles(0, 0, rad(p.side * (13 * by + 5 * tap))) * CFrame.Angles(rad(2 * sin(state.lung * 0.7 + p.seed)), 0, 0))
		if part and parts[p.tip] then place(state, p.tip, CFrame.Angles(rad(-10 * by - 22 * tap), 0, rad(p.side * 6 * by))) end
	end

	-- the sleepers. The outer two only breathe; now and then all three move one hand at the same moment
	local finger = if state.meal % CFG.Finger == 2 then MM.swell(since, 2.2, 2.35, 2.4, 2.9) else 0
	local jerk = jolt + second
	for name, s in state.sleepers do
		local mid = if name == "Middle" then 1 else 0
		s.drop = 0.03 * (1 - breath)
		s.R = { 0, 0, 0 }
		s.W = { (if mid == 1 then 2.2 else 1.3) * breath + 5 * jerk * mid, 0, 0 }
		-- the heads stay under the folds and under the pads, whatever the chest does
		local bow = -s.W[1] - (CFG.Bow[name] or 0)
		s.N = { bow, 0, 0 }
		s.RS = { 2 + 10 * jerk * mid, 0, 3 + 1.8 * breath + 44 * jerk * mid }
		s.LS = { 2 + 16 * jerk * mid, 0, -3 - 1.8 * breath - 37 * jerk * mid }
		s.RE, s.LE = { 7 + 38 * jerk * mid, 0, 0 }, { 7 + 46 * jerk * mid, 0, 0 }
		s.RW, s.LW = { 15 * finger - 24 * jerk * mid, 0, 0 }, { -24 * jerk * mid, 0, 0 }
		s.RH, s.LH = { 0, 0, 2 }, { 0, 0, -2 }
		s.RK, s.LK = { 0, 0, 0 }, { 0, 0, 0 }
		s.RA, s.LA = { 0, 0, -2 }, { 0, 0, 2 }
	end
	return state.pose, state.sleepers
end

return StooperMotion
