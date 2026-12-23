--!strict
-- Purpose: how the FieldKeeper moves: feeding, listening, speaking through its sleeper, attacking, letting go. Maths only.
-- Dependencies: none.
-- Public: KeeperMotion.new(parts) -> state; KeeperMotion.update(state, dt, input) -> pose, sleeper; KeeperMotion.reach(state, move, frame); KeeperMotion.Moves, ReleaseSeconds.
--
-- parts: name -> { parent, pivot, centre, along?, hinge? }, in studs from the sleeper's HumanoidRootPart, at rest (= feeding).
-- pose: name -> CFrame about the pivot, axes as at rest: exactly a Bone's or a Motor6D's Transform. sleeper: R15 joint -> degrees, drop (studs), and for
-- the creature: dark (0 to Dark, tint toward black), fade and eyeFade (transparency), swallow (0 to 1 while a mouthful goes down, else nil).
-- A piece that is missing is skipped, so a lighter model still moves.

export type Part = { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3? }
export type Input = {
	mode: string, -- "still" | "speaking" | "fighting" | "letting_go"
	look: Vector3?, -- the nearest player's head, from the sleeper's root in its own axes
	move: string?, -- a name in Moves, while an attack plays
	flare: number?, -- 0 to 1: how far the plates and the eye open for an attack somebody else plays (KeeperCrawl)
	frame: number?, -- its frame, 60 a second
	hurt: boolean?, -- true on the frame a blow lands on it
	lit: boolean?, -- by day: its eye goes with the body, a lone eye only hangs in the dark
	torso: CFrame?, -- how the sleeper's upper body has moved from rest; the creature goes with it
}

local KeeperMotion = {}

local CFG = {
	Breath = 4.6, -- seconds a breath
	BreathLag = 1.1, -- the creature breathes this long after its sleeper
	Notice = 26, -- studs: closer than this it listens to you
	Blend = 5, -- how fast one state gives way to the next
	Meal = 12, -- seconds from one swallow to the next; between them one small thing moves
	SwallowAt = 4, -- it starts this far into the round
	SwallowStep = 0.5, -- seconds from one row of plates to the next, head to tail
	SwallowWide = 0.95, -- seconds before and after its middle that a row feels the mouthful: neighbours move together
	SwallowOpen = 2, -- degrees a row of plates opens as the skin under it swells; little, so it is not taken for a warning
	-- how far plates may open, as roblox/models/creatures/test_plates.py proves that none cuts another: never quite flat, ...
	Shut = 1, Open = 3.5, -- ...and never so far that you see under it (degrees; tools/keeper/gaps.py)
	OpenMiddle = 1.5, -- ...and the middle one of three, which lies on top of its two neighbours, hardly at all
	Wave = 24, -- how fast a piece of the listening arm follows the piece before it
	Down = 26, Side = 22, -- how fast a row of plates follows the row before it, and a side plate the middle of its row
	Dark = 0.86, -- how far its colours go toward black as it leaves: never flat black, the shell keeps its shape
	SwallowSwell = 0.9, -- studs the bones under the bare skin at the throat push out (the skin comes about half as far)...
	SwallowSide = 0.8, -- ...and beside and behind, with the plates riding on it; far less down the trunk
	Flinch = 0.45, -- seconds a blow shakes it: plates clap shut, it ducks; the sleeper does not feel it
	Cut = 13, -- how fast the pose left behind by an attack that begins, ends or is cut short dies away
	EyeReach = 34, -- degrees the open eye can turn
	EyeStep = 5, -- degrees you move before it turns after you
	EyeSpeed = 15,
	Talk = 3.2, -- seconds of speech, then...
	Listen = 3.4, -- ...it waits for the answer
	SpareLift = 11, -- degrees the idle legs stand off the sleeper's shoulders
	LegsBelow = 4, -- pairs of legs above this one hold the sleeper's arms, the rest its legs
	Clear = { 0.4, 0.22, -0.1, -0.06 }, -- how much further out the first pieces of a resting arm point than the model has them: clear of the crown
	Round = 6.5, -- degrees the folds at the back stand off, round the back of the sleeper's head
	Seed = 11,
	Neck = Vector3.new(0, 0.97, 0), Nod = -8.4, -- where the sleeper's neck turns, from its root, and how far its head hangs while the creature feeds
}

-- Seconds of letting go; the body is gone at the end (fade = 1).
KeeperMotion.ReleaseSeconds = 9

local rad, sin, pi = math.rad, math.sin, math.pi
local ARM = 7
local ROWS = 7 -- of plates: 7 at the head, 1 at the tail

-- 0 to 1 without a jerk: speed and acceleration are nothing at both ends.
local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (6 * u - 15) + 10)
end

-- A value that follows another softly: it never starts, stops or turns round at once.
type Spring = { x: number, v: number }
local function follow(s: Spring, goal: number, speed: number, dt: number): number
	local off, fade = s.x - goal, math.exp(-speed * dt)
	local push = (s.v + speed * off) * dt
	s.v = (s.v - speed * push) * fade
	s.x = goal + (off + push) * fade
	return s.x
end

local function between(t: number, from: number, to: number): number
	return smooth((t - from) / (to - from))
end

-- Up and down again: 0 at the ends, 1 in the middle part.
local function swell(t: number, from: number, hold: number, release: number, to: number): number
	return between(t, from, hold) * (1 - between(t, release, to))
end

local function chance(n: number): number
	return (sin(n * 127.1 + CFG.Seed * 311.7) * 43758.5453) % 1
end

-- The shortest turn that brings direction a onto direction b.
local function align(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local size = axis.Magnitude
	if size < 1e-5 then return CFrame.new() end
	return CFrame.fromAxisAngle(axis / size, math.atan2(size, a:Dot(b)))
end

---------------------------------------------------------------------------
-- Shapes of a long arm: the direction of each of its seven pieces, for the arm
-- on the sleeper's right (+X). The other arm mirrors it. -Z is forward.
---------------------------------------------------------------------------
type Shape = { Vector3 }

local function shape(list: { { number } }): Shape
	local out = {}
	for i, v in list do out[i] = Vector3.new(v[1], v[2], v[3]).Unit end
	return out
end

local SHAPES: { [string]: Shape } = {
	-- drawn back like a whip: one even round curve, out from the shoulder, up, and over above the crown; the tip trails behind
	Coil = shape({ { 0.98, 0.17, -0.12 }, { 0.87, 0.47, 0 }, { 0.6, 0.78, 0.18 }, { 0.22, 0.93, 0.3 }, { -0.2, 0.9, 0.38 }, { -0.5, 0.78, 0.4 }, { -0.7, 0.6, 0.4 } }),
	-- on its way up there: swung out to the side, bent a little downward
	Lift = shape({ { 0.96, 0.05, -0.28 }, { 0.98, 0.1, -0.2 }, { 0.98, 0, -0.18 }, { 0.95, -0.2, -0.15 }, { 0.93, -0.33, -0.12 }, { 0.92, -0.4, -0.05 }, { 0.95, -0.3, 0 } }),
	-- raised a little, while it waits for its turn
	Ready = shape({ { 1, 0.3, -0.1 }, { 1, 0.5, 0.05 }, { 0.55, 0.75, -0.4 }, { 0, 0.4, -1 }, { -0.15, -0.5, -0.85 }, { -0.1, -0.95, -0.05 }, { 0, -0.5, 0.85 } }),
	-- past the side of the head and then straight out in front at chest height
	Reach = shape({ { 0.95, 0, -0.3 }, { 0.72, -0.15, -0.72 }, { 0, -0.35, -0.95 }, { -0.33, -0.3, -0.95 }, { -0.35, -0.1, -0.95 }, { -0.2, 0, -1 }, { 0, 0.05, -1 } }),
	-- far out to the side, low, all of it in sight from the front
	Wide = shape({ { 0.87, -0.22, -0.44 }, { 0.91, -0.36, -0.2 }, { 0.68, -0.68, -0.25 }, { 0.73, -0.66, -0.17 }, { 0.94, -0.34, -0.04 }, { 0.99, 0, 0.12 }, { 0.94, 0.24, 0.24 } }),
	-- round at hip height, an arm's length in front of the sleeper
	Across = shape({ { 0.8, -0.1, -0.6 }, { 0.84, -0.15, -0.51 }, { 0.5, -0.61, -0.61 }, { -0.07, -0.77, -0.64 }, { -0.49, -0.62, -0.62 }, { -0.82, -0.38, -0.44 }, { -0.95, -0.1, -0.29 } }),
	-- halfway round: out to the front at hip height, clear of the sleeper's own arm
	Round = shape({ { 0.8, -0.1, -0.6 }, { 0.86, -0.19, -0.48 }, { 0.55, -0.59, -0.59 }, { 0.17, -0.75, -0.64 }, { -0.07, -0.67, -0.74 }, { -0.12, -0.35, -0.93 }, { 0, -0.11, -0.99 } }),
	-- both arms spread as wide as they go
	Spread = shape({ { 0.95, 0.45, 0.05 }, { 1, 0.4, -0.05 }, { 1, 0.2, -0.15 }, { 1, 0, -0.2 }, { 0.95, -0.1, -0.3 }, { 0.9, 0.05, -0.45 }, { 0.85, 0.3, -0.5 } }),
	-- both thrown forward, each on its own side, the tips a little inward so nobody is safe right in front; they never meet
	-- and never cross the sleeper
	Fork = shape({ { 0.95, 0.05, -0.4 }, { 0.85, -0.25, -0.65 }, { 0.5, -0.35, -0.9 }, { 0.12, -0.25, -1 }, { -0.4, -0.1, -1 }, { -0.85, 0, -1 }, { -0.8, 0.05, -1 } }),
	-- the tip turns up and out, toward a voice
	Hark = shape({ { 0.72, 0.1, -0.6 }, { 0.42, -0.6, -0.72 }, { 0.25, -0.85, -0.5 }, { 0.2, -0.75, -0.7 }, { 0.1, -0.2, -1 }, { 0, 0.55, -0.85 }, { -0.1, 0.95, -0.35 } }),
	-- out of the way at both sides, so nothing brushes the sleeper as the creature leaves
	Part = shape({ { 0.95, 0.1, -0.2 }, { 0.95, -0.4, -0.25 }, { 0.5, -0.85, -0.1 }, { 0.25, -0.95, 0 }, { 0.15, -1, 0.05 }, { 0.05, -1, 0.15 }, { -0.1, -0.85, 0.4 } }),
}

---------------------------------------------------------------------------
-- Attacks. Each opens the plates first, and holds its last warning pose
-- perfectly still (still = from, to) before it strikes: that is what a player reads.
-- keys: frame, shape of the striking arm (nil = rest), lag in frames from one
-- piece to the next (the tip comes last, like a whip), via = a shape it swings past on the way there.
---------------------------------------------------------------------------
-- An arm is grown with a bend; where a shape bends the other way it has to roll about itself as it goes, or it looks like
-- bent wire. Degrees each piece has rolled, by shape.
local ROLLED = { 20, 70, 125, 165, 180, 180, 180 }
local ROLL: { [string]: { number } } = { Coil = ROLLED, Reach = ROLLED } -- it only rolls back on the way home

type Key = { at: number, to: string?, via: string?, lag: number }
type Move = { frames: number, hit: { number }, arms: string, keys: { Key }, flare: { number }, lean: { { number } }, still: { number } }

local MOVES: { [string]: Move } = { -- lean: frame, pitch, twist, turn of the head
	Lash = { -- one arm rears up over the head, hangs there, and strikes straight out
		frames = 98, hit = { 46, 56 }, arms = "right", still = { 31, 42 },
		keys = { { at = 0, lag = 0.6 }, { at = 27, to = "Coil", via = "Lift", lag = 0.6 }, { at = 42, to = "Coil", lag = 0 }, { at = 50, to = "Reach", lag = 0.7 }, { at = 60, to = "Reach", lag = 0.4 }, { at = 92, lag = 1 } },
		flare = { 4, 28, 48, 76 },
		lean = { { 0, 0, 0, 0 }, { 30, 7, -10, 0 }, { 42, 7, -10, 0 }, { 56, -13, 12, 0 }, { 67, -9, 8, 0 }, { 96, 0, 0, 0 } },
	},
	Sweep = { -- the other arm goes far out to the side, low, the head follows it; then it swings round at hip height and goes back the way it came
		frames = 108, hit = { 50, 66 }, arms = "left", still = { 34, 46 },
		keys = { { at = 0, lag = 0.6 }, { at = 29, to = "Wide", lag = 0.7 }, { at = 46, to = "Wide", lag = 0 }, { at = 55, to = "Round", lag = 0.6 }, { at = 63, to = "Across", lag = 0.8 }, { at = 69, to = "Across", lag = 0 }, { at = 84, to = "Round", lag = 0.8 }, { at = 104, lag = 0.6 } },
		flare = { 4, 30, 54, 86 },
		lean = { { 0, 0, 0, 0 }, { 32, 2, 16, 24 }, { 46, 2, 16, 24 }, { 64, -8, -20, -16 }, { 74, -6, -15, -12 }, { 106, 0, 0, 0 } },
	},
	Embrace = { -- both arms spread wide, everything stops, then both are thrown forward
		frames = 132, hit = { 70, 82 }, arms = "both", still = { 45, 66 },
		keys = { { at = 0, lag = 0.6 }, { at = 38, to = "Spread", lag = 0.8 }, { at = 66, to = "Spread", lag = 0 }, { at = 77, to = "Fork", lag = 0.6 }, { at = 92, to = "Fork", lag = 0 }, { at = 126, lag = 1 } },
		flare = { 4, 42, 76, 110 },
		lean = { { 0, 0, 0, 0 }, { 43, 10, 0, 0 }, { 66, 10, 0, 0 }, { 80, -15, 0, 0 }, { 96, -12, 0, 0 }, { 130, 0, 0, 0 } },
	},
}
KeeperMotion.Moves = MOVES

---------------------------------------------------------------------------
-- Setting up
---------------------------------------------------------------------------
type Hinge = { name: string, axis: Vector3, rank: number, front: number, side: boolean, share: number, holds: boolean }
type Limb = { names: { string }, rest: { Vector3 }, idle: { Vector3 }, lengths: { number }, side: number, right: boolean }
type Carry = { x: Vector3, v: Vector3 } -- what is left of the pose an attack broke off, as a turn
export type State = {
	parts: { [string]: Part }, pose: { [string]: CFrame }, sleeper: { [string]: any },
	plates: { Hinge }, folds: { Hinge }, grips: { Hinge }, tips: { Hinge }, spares: { Hinge }, limbs: { Limb },
	swells: { { name: string, out: Vector3, row: number, size: number } }, sway: number, lung: number,
	springs: { [string]: Spring }, rows: { Spring }, hark: { Spring }, carried: { string }, off: { [string]: Carry }, was: { [string]: CFrame }, before: { [string]: CFrame },
	lean: { [string]: number }, t: number, letGo: number?, hurt: number, move: string?, eye: Vector3, eyeAt: number, talkAt: number, mode: string,
}

-- The axis a piece turns about to swing its free end outward.
local function hinge(name: string, part: Part, outward: Vector3): Hinge?
	local axis = part.hinge or (part.centre - part.pivot):Cross(outward)
	if axis.Magnitude < 1e-4 then return nil end
	return { name = name, axis = axis.Unit, rank = 0, front = 0, side = string.match(name, "Left$") ~= nil or string.match(name, "Right$") ~= nil, share = 1, holds = false }
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function KeeperMotion.new(parts: { [string]: Part }): State
	local state: State = {
		parts = parts, pose = {}, sleeper = {}, plates = {}, folds = {}, grips = {}, tips = {}, spares = {}, limbs = {},
		swells = {}, sway = 0, lung = 0,
		springs = {}, rows = {}, hark = {}, carried = {}, off = {}, was = {}, before = {}, lean = { pitch = 0, twist = 0, head = 0 },
		t = 0, letGo = nil, hurt = 0, move = nil, eye = Vector3.new(0, 0, -1), eyeAt = 0, talkAt = 0, mode = "still",
	}
	local rim, count = Vector3.new(), 0
	for name, part in parts do
		if string.match(name, "^Fold%d") then
			rim += part.pivot
			count += 1
		end
	end
	if count > 0 then rim /= count end
	for name, part in parts do
		local list: { Hinge }? = nil
		local outward, middleOne = Vector3.new(), false
		if string.match(name, "^Plate") then
			list = state.plates
			local parent = part.parent and parts[part.parent]
			outward = part.centre - (if parent then parent.centre else Vector3.new())
			middleOne = string.match(name, "Mid$") ~= nil
		elseif string.match(name, "^Fold%d") then
			list, outward = state.folds, flat(part.pivot - rim)
		elseif string.match(name, "^Grip") then
			-- the far half opens forward, clear of the arm, and only then the near half swings out
			local side = if part.pivot.X > 0 then 1 else -1
			if string.match(name, "Tip$") then
				list, outward = state.tips, Vector3.new(0.25 * side, 0, -1)
			else
				list, outward = state.grips, Vector3.new(side, 0.1, 0.6)
			end
		elseif string.match(name, "^Spare") then
			list, outward = state.spares, Vector3.new(if part.pivot.X > 0 then 1 else -1, 0.3, 0)
		end
		if list then
			local made = hinge(name, part, outward)
			if made then
				if middleOne then made.share = CFG.OpenMiddle / CFG.Open end
				made.rank = tonumber(string.match(name, "%d+")) or 0
				made.holds = part.parent == "Tail" and made.rank < CFG.LegsBelow
				made.front = -outward.Z / math.max(outward.Magnitude, 1e-4)
				table.insert(list, made)
			end
		end
		state.pose[name] = CFrame.new()
	end
	for _, list in { state.plates, state.folds, state.grips, state.tips, state.spares } do
		table.sort(list, function(a, b)
			return a.name < b.name
		end)
	end
	-- the bones that swell the skin: Swell<row><side>, row 7 at the head to 2 at the tail; each pushes away from the
	-- middle of its row
	local middle: { [string]: Vector3 } = {}
	for name, part in parts do
		local row = string.match(name, "^Swell(%d)")
		local right, left = row and parts["Swell" .. row .. "Right"], row and parts["Swell" .. row .. "Left"]
		if row and right and left then
			middle[row] = middle[row] or (right.pivot + left.pivot) / 2
			local away = part.pivot - middle[row]
			if away.Magnitude > 1e-3 then
				local r = tonumber(row) :: number
				local size = if string.match(name, "Under$") then CFG.SwallowSwell * math.clamp((r - 1) / 3, 0.15, 1) else CFG.SwallowSide * math.clamp((r - 2) / 3, 0.1, 1)
				table.insert(state.swells, { name = name, out = away.Unit, row = r, size = size })
			end
		end
	end
	for _, side in { "Right", "Left" } do
		local names, rest, idle, lengths = {}, {}, {}, {}
		for k = 1, ARM do
			local name = "Arm" .. side .. k
			local part = parts[name]
			if not part then break end
			local after = parts["Arm" .. side .. (k + 1)]
			names[k] = name
			lengths[k] = if after then (after.pivot - part.pivot).Magnitude else 2 * (part.centre - part.pivot).Magnitude
			rest[k] = (part.along or (if after then after.pivot else part.centre) - part.pivot).Unit
			idle[k] = (rest[k] + Vector3.new(if part.pivot.X > 0 then CFG.Clear[k] or 0 else -(CFG.Clear[k] or 0), 0, 0)).Unit
		end
		if #names > 0 then
			table.insert(state.limbs, { names = names, rest = rest, idle = idle, lengths = lengths, side = if parts[names[1]].pivot.X > 0 then 1 else -1, right = parts[names[1]].pivot.X > 0 })
		end
	end
	for row = 1, ROWS do state.rows[row] = { x = CFG.Shut, v = 0 } end
	for k = 1, ARM do state.hark[k] = { x = 0, v = 0 } end
	for name in parts do
		if not (string.match(name, "^Plate") or string.match(name, "^Swell") or name == "Eye" or name == "Head") then table.insert(state.carried, name) end
	end
	return state
end

---------------------------------------------------------------------------
-- Pieces of motion
---------------------------------------------------------------------------
-- One named value of the state, following its goal softly.
local function soft(state: State, name: string, goal: number, speed: number, dt: number): number
	local s = state.springs[name]
	if not s then
		s = { x = 0, v = 0 }
		state.springs[name] = s
	end
	return follow(s, goal, speed, dt)
end

local function toTurn(cf: CFrame): Vector3
	local axis, angle = cf:ToAxisAngle()
	return if math.abs(angle) < 1e-6 then Vector3.new() else axis * angle
end

-- An attack begins, ends or is cut short: the new motion runs at once, and the difference with the pose and the
-- speed on screen dies away, so nothing jumps. Plates, skin and eye follow softly by themselves.
local function carry(state: State, changed: boolean, dt: number)
	local fade = math.exp(-CFG.Cut * dt)
	for _, name in state.carried do
		local now = state.pose[name]
		local was, before, off = state.was[name], state.before[name], state.off[name]
		if changed and was and before and dt > 0 then
			off = { x = toTurn(was.Rotation * now.Rotation:Inverse()), v = toTurn(was.Rotation * before.Rotation:Inverse()) / dt }
			state.off[name] = off
		end
		if off then
			local push = (off.v + off.x * CFG.Cut) * dt
			off.v = (off.v - push * CFG.Cut) * fade
			off.x = (off.x + push) * fade
			local size = off.x.Magnitude
			if size > 1e-4 then
				state.pose[name] = CFrame.new(now.Position) * CFrame.fromAxisAngle(off.x / size, size) * now.Rotation
			elseif off.v.Magnitude < 1e-3 then
				state.off[name] = nil
			end
		end
		state.before[name], state.was[name] = was, state.pose[name]
	end
end

-- The same for one number: what an attack that begins, ends or is cut short leaves over dies away.
local function evenOut(state: State, name: string, now: number, changed: boolean, dt: number): number
	local s = state.springs[name]
	if not s then
		s = { x = 0, v = 0 }
		state.springs[name] = s
	end
	if changed then s.x += state.lean[name] - now end
	state.lean[name] = now
	return now + follow(s, 0, CFG.Cut, dt)
end

local function swing(state: State, h: Hinge, degrees: number)
	state.pose[h.name] = CFrame.fromAxisAngle(h.axis, rad(degrees))
end

local function turn(state: State, name: string, x: number, y: number, z: number)
	if state.parts[name] then state.pose[name] = CFrame.Angles(rad(x), rad(y), rad(z)) end
end

-- The direction of piece k of an arm in a shape (nil: at rest).
local function direction(limb: Limb, name: string?, k: number): Vector3
	if not name then return limb.idle[k] end
	local v = SHAPES[name][k]
	return Vector3.new(v.X * limb.side, v.Y, v.Z)
end

-- Part of the way from direction a to direction b, at an even pace.
local function mix(a: Vector3, b: Vector3, u: number): Vector3
	if u <= 0 then return a end
	if u >= 1 then return b end
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-3 then
		if a:Dot(b) > 0 then return b end
		axis = Vector3.xAxis -- opposite: go round in the upright plane
	end
	return CFrame.fromAxisAngle(axis.Unit, u * math.acos(math.clamp(a:Dot(b), -1, 1))) * a
end

local function apart(a: Vector3, b: Vector3): number
	return math.acos(math.clamp(a:Dot(b), -1, 1))
end

-- Where piece k is in the keys of an attack: from this key to the next, and how far.
local function keyAt(move: Move, frame: number, k: number): (Key, Key?, number)
	local keys = move.keys
	for i = #keys, 1, -1 do
		local key = keys[i]
		local late = key.lag * (k - 1)
		if frame >= key.at + late or i == 1 then
			local after = keys[i + 1]
			if not after then return key, nil, 0 end
			local from, to = key.at + late, after.at + after.lag * (k - 1)
			-- a strike speeds up all the way into the hit; everything else eases
			local u = math.clamp((frame - from) / math.max(to - from, 1), 0, 1)
			local ease = smooth(u)
			if key.at < move.hit[1] and after.at > move.hit[1] then
				ease = u ^ 2.2
			elseif key.at >= move.hit[1] and key.at < move.hit[2] and after.at <= move.hit[2] then
				ease = 1 - (1 - u) ^ 1.6 -- and swings on without stopping
			elseif after.via then
				ease = u * u * (3 - 2 * u) -- a long way round: gentler in the middle
			end
			return key, after, ease
		end
	end
	return keys[1], nil, 0
end

local function strikeAt(limb: Limb, move: Move, frame: number, k: number): (Vector3, number)
	local key, after, ease = keyAt(move, frame, k)
	local from = direction(limb, key.to, k)
	local rolled = key.to and ROLL[key.to] and ROLL[key.to][k] or 0
	if not after then return from, rolled end
	local to = direction(limb, after.to, k)
	local rollTo = after.to and ROLL[after.to] and ROLL[after.to][k] or 0
	local roll = rolled + (rollTo - rolled) * ease
	if after.via then
		local past = direction(limb, after.via, k)
		local first, second = apart(from, past), apart(past, to)
		local gone = ease * (first + second) -- along both parts of the way, one after the other
		if gone < first then return mix(from, past, gone / first), roll end
		return mix(past, to, (gone - first) / math.max(second, 1e-3)), roll
	end
	return mix(from, to, ease), roll
end

-- The same, evened out over a few frames: an arm that lands or swings on does so without a jolt. The server counts with it too.
local EVEN = { { -4, 1 }, { -2, 2 }, { 0, 3 }, { 2, 2 }, { 4, 1 } }
local function strikeDirection(limb: Limb, move: Move, frame: number, k: number): (Vector3, number)
	local sum, roll = Vector3.new(), 0
	for _, e in EVEN do
		local way, r = strikeAt(limb, move, frame + e[1], k)
		sum += way * e[2]
		roll += r * e[2] / 9
	end
	return sum.Unit, roll
end

-- Leans of an attack: frame -> pitch, twist, turn of the head (degrees), eased between keys.
local function lean(move: Move, frame: number): (number, number, number)
	local keys = move.lean
	for i = #keys, 1, -1 do
		local key = keys[i]
		if frame >= key[1] then
			local after = keys[i + 1]
			if not after then return key[2], key[3], key[4] end
			local u = smooth((frame - key[1]) / (after[1] - key[1]))
			return key[2] + (after[2] - key[2]) * u, key[3] + (after[3] - key[3]) * u, key[4] + (after[4] - key[4]) * u
		end
	end
	return 0, 0, 0
end

-- The voice: uneven syllables with gaps, 0 to 1.
local function syllables(t: number): number
	local word = math.clamp(sin(t * 2.3) + sin(t * 1.13 + 1) + 0.9, 0, 1)
	return word * (0.5 + 0.5 * sin(t * 13 + 2.2 * sin(t * 3.1)))
end

local EYE_REST = Vector3.new(0, 0, -1)

local function turnEye(state: State, look: Vector3?, dt: number)
	local eye = state.parts.Eye
	if not eye then return end
	local goal = EYE_REST
	if look then
		local to = look - eye.pivot
		if to.Magnitude > 0.1 then goal = to.Unit end
	end
	local off = math.deg(math.acos(math.clamp(goal:Dot(EYE_REST), -1, 1)))
	if off > CFG.EyeReach then goal = mix(EYE_REST, goal, CFG.EyeReach / off) end
	-- it holds, then turns to where you are now
	local gap = math.deg(math.acos(math.clamp(goal:Dot(state.eye), -1, 1)))
	if gap > CFG.EyeStep or (state.t - state.eyeAt > 1.3 and gap > 0.5) then
		state.eye, state.eyeAt = goal, state.t
	end
	local to = Vector3.new(soft(state, "eyeX", state.eye.X, CFG.EyeSpeed, dt), soft(state, "eyeY", state.eye.Y, CFG.EyeSpeed, dt), -1)
	state.pose.Eye = align(EYE_REST, Vector3.new(to.X, to.Y, -math.sqrt(math.max(1 - to.X * to.X - to.Y * to.Y, 0.1))).Unit)
end

-- When a leg lets go: the lowest pair first.
local function releaseAt(h: Hinge): number
	return 2.7 + 0.35 * (4 - h.rank)
end

-- The striking arms of an attack without sway or breath, for the server: one line of points per arm, in the
-- sleeper's root axes. Pieces before `from` stay close to the body and hit nothing.
function KeeperMotion.reach(state: State, name: string, frame: number, from: number?): { { Vector3 } }
	local move = MOVES[name]
	local out: { { Vector3 } } = {}
	if not move then return out end
	local pitch, twist = lean(move, frame)
	local turned = CFrame.Angles(rad(pitch), rad(twist), 0)
	for _, limb in state.limbs do
		if move.arms == "both" or (move.arms == "right") == limb.right then
			local at = turned * state.parts[limb.names[1]].pivot
			local line = {}
			for k = 1, #limb.names do
				if k >= (from or 1) then table.insert(line, at) end
				at += turned * (strikeDirection(limb, move, frame, k) * limb.lengths[k])
			end
			table.insert(line, at)
			table.insert(out, line)
		end
	end
	return out
end

---------------------------------------------------------------------------
-- One frame
---------------------------------------------------------------------------
function KeeperMotion.update(state: State, dt: number, input: Input): ({ [string]: CFrame }, { [string]: any })
	state.t += dt
	local t = state.t
	if input.mode ~= state.mode then
		if input.mode == "letting_go" then state.letGo = 0 end
		if input.mode == "speaking" then state.talkAt = t end
		state.mode = input.mode
	end
	if input.mode ~= "letting_go" then state.letGo = nil end
	local changed = input.move ~= state.move
	state.move = input.move
	state.hurt = if input.hurt then 1 else math.max(0, state.hurt - dt / CFG.Flinch)
	local hurt = soft(state, "hurt", state.hurt, 28, dt)
	local look = input.look
	local close = look ~= nil and look.Magnitude < CFG.Notice
	local speak = soft(state, "speak", if input.mode == "speaking" then 1 else 0, CFG.Blend, dt)
	local fight = soft(state, "fight", if input.mode == "fighting" then 1 else 0, CFG.Blend, dt)
	local near = soft(state, "near", if close and input.mode ~= "letting_go" then 1 else 0, CFG.Blend, dt)
	local gone = state.letGo
	if gone then
		gone += dt
		state.letGo = gone
	end
	local go: number = gone or 0
	local move = input.move and MOVES[input.move] or nil
	local frame = input.frame or 0

	-- a round of feeding: one small thing moves, a swallow goes down, then it is completely still
	local round = math.floor(t / CFG.Meal)
	local stir = t - round * CFG.Meal
	local which = 2 + math.floor(chance(round) * 3)
	local passes = 6.6 * CFG.SwallowStep
	local down = stir - CFG.SwallowAt
	local fed = (1 - fight) * (1 - speak) * (if gone then 1 - between(go, 0, 0.9) else 1)
	local held = swell(down, passes, passes + 0.35, CFG.Meal - CFG.SwallowAt - 0.9, CFG.Meal - CFG.SwallowAt) * fed
	local poise = if move then swell(frame, move.still[1] - 14, move.still[1], move.still[2], move.still[2] + 10) else 0

	-- breath: the sleeper first, the creature a beat later; both stop while a strike hangs in the air
	state.lung += dt * (1 + 0.5 * fight) * (1 - poise)
	state.sway += dt * (1 - math.max(poise, held))
	local w = state.sway
	local breath = sin(state.lung * 2 * pi / CFG.Breath)
	local echo = sin((state.lung - CFG.BreathLag) * 2 * pi / CFG.Breath) * (1 - held)

	-- speech and the pause to listen
	local turnOf = (t - state.talkAt) % (CFG.Talk + CFG.Listen)
	local talking = soft(state, "talking", speak * swell(turnOf, 0, 0.9, CFG.Talk - 0.8, CFG.Talk), 14, dt)
	local voice = soft(state, "voice", talking * syllables(t), 20, dt)
	local harking = soft(state, "harking", math.max(speak - talking, near * (1 - speak) * 0.55, 0) * (1 - fight), 8, dt)

	local quiet = fed * (1 - talking)
	local once = swell(stir, 0.6, 1.1, 2, 2.9) * quiet
	-- the mouthful as one wave down the back: how much of it row r (8 = the folds, 1 = the tail) feels at this moment
	local function passing(r: number): number
		return smooth(1 - math.abs(down - (8 - r) * CFG.SwallowStep) / CFG.SwallowWide) * fed
	end

	-- letting go, in order: folds open, head lifts, folds close, legs, then it backs away in three pulls
	local headUp = between(go, 1.9, 4)
	local shut = between(go, 4.2, 5.4)
	local lower = between(go, 3.9, 5.9)
	-- three pulls that run into one another: it slows between them and never stops
	local gait = 6 * pi * between(go, 5, 8.9)
	local away = (gait - 0.75 * sin(gait)) / (6 * pi)
	local crawl = (0.5 - 0.5 * math.cos(gait)) * swell(go, 5, 5.8, 8, 8.9)

	-- plates: what opens them starts at the head and runs down the back, each row after the one before it
	local flare = 0
	if move then flare = swell(frame, move.flare[1], move.flare[2], move.flare[3], move.flare[4]) elseif input.flare then flare = input.flare end
	local slack = if gone then swell(go, 0.4, 1.6, 4.6, 6.2) else 0
	local wanted = 1.2 + 1.2 * echo + 6 * harking + talking * (3 + 1.5 * sin(w * 0.9)) + fight * (3 + 1.2 * sin(w * 1.4)) + 6 * slack
	local lead = math.clamp(wanted + (CFG.Open - wanted) * flare, CFG.Shut, CFG.Open) * (1 - math.min(hurt, 1))
	for row = ROWS, 1, -1 do lead = follow(state.rows[row], lead, CFG.Down, dt) end
	for _, h in state.plates do
		local row = state.rows[h.rank]
		local open = (if row then row.x else 0) * (0.5 + 0.5 * math.min(h.rank / 4, 1)) + CFG.SwallowOpen * passing(h.rank)
		if h.side then open = soft(state, h.name, open, CFG.Side, dt) end -- the sides after the middle
		swing(state, h, math.clamp(open, CFG.Shut, CFG.Open) * h.share)
	end

	-- folds: shut tight while it feeds, the front ones part when it speaks
	for _, h in state.folds do
		-- they draw in, then swell as the mouthful goes up into the head
		local gulp = -1 * swell(down, -1.9, -1.2, -1.2, -0.5) * fed + 7 * passing(8)
		local part = math.clamp(0.35 + h.front, 0, 1)
		local open = part * (9 * talking + 30 * voice) + 2.5 * flare
		if gone then
			local from = 0.9 - 0.4 * h.front -- the front ones first, then round to the back
			open += (52 + 5 * h.front) * between(go, from, from + 1.3) * (1 - shut)
				+ 3 * sin(go * 2.4 + 1.2 * h.front) * between(go, 2, 3) * (1 - shut)
			open -= 4 * shut * h.front
		end
		-- the ones at the back lie round the corners of the sleeper's head, which must not show between them
		swing(state, h, open + gulp + 0.7 * (1 + echo) + CFG.Round * math.clamp(1 - 2 * h.front, 0, 1) * (1 - headUp))
	end

	-- legs that hold the sleeper: one lifts and settles again; they open from the bottom up at the end
	for _, h in state.grips do
		local from = releaseAt(h) + 0.45
		local open = if gone then 38 * between(go, from, from + 1.1) * (1 - 0.5 * shut) else 0
		swing(state, h, open + 16 * crawl * (if h.rank % 2 == 0 then 1 else 0.4))
	end
	for i, h in state.tips do
		local tap = if which == 2 and i == 1 + math.floor(chance(round + 7) * #state.tips) then 13 * once else 0
		local from = releaseAt(h)
		local open = if gone then 105 * between(go, from, from + 1.1) * (1 - 0.45 * shut) else 0
		swing(state, h, open + tap + 0.9 * breath * (if gone then 1 - headUp else 1))
	end
	for i, h in state.spares do
		local idle = 2 * sin(w * 0.7 + i * 2.1) * (0.3 + fight)
		swing(state, h, CFG.SpareLift + idle + 12 * flare + 6 * harking * chance(i + 80) - 14 * shut + 20 * crawl * (if i % 2 == 0 then 1 else 0.3))
	end

	-- body: it goes with the sleeper's chest until it lets go
	local trunk = state.parts.Trunk
	local hub = CFrame.new(if trunk then trunk.pivot else Vector3.new())
	local ride = (hub:Inverse() * (input.torso or CFrame.new()) * hub):Lerp(CFrame.new(), if gone then between(go, 3.4, 4.2) else 0)
	local back = CFrame.new(0, -0.8 * away - 0.25 * crawl, 9 * away) * CFrame.Angles(rad(3 * headUp - 6 * away - 3 * crawl), 0, 0)
	if trunk then state.pose.Trunk = back * ride * CFrame.new(0, 0.05 * echo, 0) * CFrame.Angles(rad(1.1 * echo), 0, 0) end
	local bent = back * ride
	local up = bent.UpVector
	local pitch = math.deg(math.atan2(up.Z, up.Y))
	-- the spine is one wave: what the chest does reaches neck, crown and tail a beat later each, and so does the breath
	local pitchTo, twistTo, headTo = 0, 0, 0
	if move then pitchTo, twistTo, headTo = lean(move, frame) end
	pitchTo, twistTo, headTo = evenOut(state, "pitch", pitchTo, changed, dt), evenOut(state, "twist", twistTo, changed, dt), evenOut(state, "head", headTo, changed, dt)
	local neckLate = soft(state, "neckLate", pitchTo, 16, dt)
	local crownLate = soft(state, "crownLate", neckLate, 16, dt)
	local tailLate = soft(state, "tailLate", twistTo, 9, dt)
	local tipLate = soft(state, "tipLate", tailLate, 9, dt)
	local phase = (state.lung - CFG.BreathLag) * 2 * pi / CFG.Breath
	local calm = (1 - held) * (1 - headUp)
	local drag = 5 * sin(gait / 2) * swell(go, 5, 6, 8, 8.9)
	local dragLate = soft(state, "dragLate", drag, 7, dt)
	turn(state, "Tail", -0.8 * pitch, 2 * sin(w * 0.5) * fight + drag + 0.4 * (tailLate - twistTo), 0)
	-- the legs round the sleeper's arms sit on the tail but keep the trunk's way: they hold on while the tail swings
	local tailTurn = state.pose.Tail
	for _, h in state.grips do
		if h.holds and tailTurn then state.pose[h.name] = tailTurn:Inverse() * state.pose[h.name] end
	end
	turn(state, "TailEnd", -0.2 * pitch, (if which == 3 then 9 * once else 0) + 7 * sin(w * 0.9 - 0.8) * fight + 1.6 * dragLate + 0.5 * (tipLate - tailLate), 0)
	turn(state, "Neck", 31 * headUp - 12 * away + 0.6 * sin(phase - 0.5) * calm + 0.35 * (neckLate - pitchTo), 0, 0)
	turn(state, "Crown", 1.2 * sin(phase - 1) * calm - 3 * headUp - 4 * away - 5 * hurt + 0.35 * (crownLate - neckLate), 0, 0)
	local tilt = (if which == 4 then 2.5 * once else 0) + 5 * harking
	turn(state, "Head", -7 * headUp, headTo, tilt)
	turnEye(state, look, dt)
	-- it opens wide after every swallow, before a strike, and as it leaves; it closes last of all
	local wide = soft(state, "wide", math.max(held, 0.5 * harking, if move then swell(frame, 4, move.still[1], move.hit[2], move.frames) else input.flare or 0, headUp), 16, dt)
	local closing = between(go, 8.35, 8.75)
	local blink = swell(stir, 3.2, 3.4, 3.46, 3.8) * quiet
	local lid = (9 * wide - 47 * blink) * (1 - closing) - 47 * closing -- mostly open at rest; -47 is shut
	turn(state, "LidUpper", lid, 0, 0)
	turn(state, "LidLower", -0.6 * lid, 0, 0)

	-- the mouthful: the skin swells and sinks back, row after row, and less toward the tail
	local swallow: number? = nil
	for _, b in state.swells do
		state.pose[b.name] = CFrame.new(b.out * (b.size * passing(b.row)))
	end
	if fed > 0.5 and down > -0.6 and down < passes then swallow = math.clamp(down / passes, 0, 1) end

	-- long arms; one that strikes hardly sways, so it lands where the server counts it
	local strikeCalm = if move then swell(frame, move.still[1] - 14, move.still[1], move.hit[2], move.hit[2] + 14) else 0
	for index, limb in state.limbs do
		local lead = if index == 1 then 1 else 0
		local strikes = move ~= nil and (move.arms == "both" or (move.arms == "right") == limb.right)
		local before, rolled = CFrame.new(), 0
		local heard = harking
		local calmer = if strikes then 1 - 0.75 * strikeCalm else 1
		for k, name in limb.names do
			local aim, roll = limb.idle[k], 0
			if strikes and move then
				aim, roll = strikeDirection(limb, move, frame, k)
			else
				if lead > 0 then
					heard = follow(state.hark[k], heard, CFG.Wave, dt) -- from the shoulder to the tip, one piece after the other
					aim = mix(aim, direction(limb, "Hark", k), heard)
				end
				local ready = fight * (0.32 + 0.06 * sin(w * 1.3 - k * 0.5 + index))
				aim = mix(aim, direction(limb, "Ready", k), ready)
			end
			if gone then
				aim = mix(aim, direction(limb, "Part", k), between(go, 0.6 + 0.08 * k, 2.6 + 0.1 * k))
			end
			-- never quite at rest: a slow wave toward the tip
			local size = (0.8 + 0.5 * k) * (0.6 + 0.9 * fight + 0.5 * talking) * calmer
			local sway = CFrame.Angles(rad(size * sin(w * 0.8 - k * 0.55 + index * 2)), rad(size * 0.7 * sin(w * 0.61 - k * 0.5 + index)), 0)
			if which == 2 and lead == 0 and k > 4 then sway *= CFrame.Angles(rad(16 * once), 0, 0) end
			-- the least turn from where the piece before it already points
			local way = sway * aim
			local world = align(before * limb.rest[k], way) * before
			if roll ~= rolled then world = CFrame.fromAxisAngle(way, rad((roll - rolled) * limb.side)) * world end
			rolled = roll
			state.pose[name] = before:Inverse() * world
			before = world
		end
	end

	carry(state, changed, dt)

	-- the sleeper: breathes, hangs its head, and once in a while a finger moves
	local s = state.sleeper
	local slump = if gone then headUp else 0
	s.drop = 0.05 * (1 - breath) + 1.72 * lower
	s.R = { 1.5 * talking + 0.35 * pitchTo, 0.4 * twistTo, 0 }
	s.W = { 2.6 * breath + 0.65 * pitchTo - 9 * slump - 6 * lower, 0.6 * twistTo, 0 }
	s.N = { -7 - 1.4 * breath - 20 * slump - 0.65 * pitchTo * (1 - slump), -0.6 * twistTo + headTo, tilt * 0.8 }
	-- its folds close round the sleeper's head, so its own head stays on that head, whatever neck and crown do, until it lifts
	local mouth, crown, neck = state.parts.Head, state.parts.Crown, state.parts.Neck
	if mouth and crown and neck and trunk and headUp < 1 then
		local nod = CFrame.Angles(rad(s.N[1]), rad(s.N[2]), rad(s.N[3])) * CFrame.Angles(rad(-CFG.Nod), 0, 0)
		local sits = (input.torso or CFrame.new()) * CFrame.new(CFG.Neck) * nod * CFrame.new(mouth.pivot - CFG.Neck)
		local up = CFrame.new(trunk.pivot) * state.pose.Trunk
			* CFrame.new(neck.pivot - trunk.pivot) * state.pose.Neck
			* CFrame.new(crown.pivot - neck.pivot) * state.pose.Crown
			* CFrame.new(mouth.pivot - crown.pivot)
		state.pose.Head = (up:Inverse() * sits):Lerp(state.pose.Head, headUp)
	end
	local limp = 0.15 * pitchTo
	s.RS = { 3 - limp + 6 * lower, 0, 3 + 2.2 * breath + 0.1 * twistTo }
	s.LS = { 3 - limp + 6 * lower, 0, -3 - 2.2 * breath + 0.1 * twistTo }
	s.RE, s.LE = { 7 + 12 * lower, 0, 0 }, { 7 + 12 * lower, 0, 0 }
	local finger = if which == 3 then once * (0.5 + 0.5 * sin(stir * 21)) else 0
	s.RW, s.LW = { 14 * finger + 5 * voice, 0, 0 }, { 4 * voice, 0, 0 }
	local knee = 104 * lower
	s.RH, s.LH = { 14 * lower - 0.35 * pitchTo, 0, 2 + 4 * lower }, { 14 * lower - 0.35 * pitchTo, 0, -2 - 4 * lower }
	s.RK, s.LK = { -knee, 0, 0 }, { -knee, 0, 0 }
	s.RA, s.LA = { -45 * lower, 0, 0 }, { -45 * lower, 0, 0 }
	-- it goes dark as it backs away, not see-through; the eye is the last of it
	s.dark = CFG.Dark * between(go, 5.7, 7.7)
	s.fade = between(go, 7.9, 8.35)
	s.eyeFade = if input.lit then s.fade else between(go, 8.75, KeeperMotion.ReleaseSeconds)
	s.swallow = swallow
	return state.pose, s
end

return KeeperMotion
