--!strict
-- Purpose: how the FieldKeeper moves: feeding, listening, speaking through its sleeper, attacking, letting go. Maths only.
-- Dependencies: none.
-- Public: KeeperMotion.new(parts) -> state; KeeperMotion.update(state, dt, input) -> pose, sleeper; KeeperMotion.Moves, ReleaseSeconds.
--
-- parts: name -> { parent, pivot, centre, along? }, in studs from the sleeper's HumanoidRootPart, at rest (= feeding).
-- pose: name -> CFrame about the pivot, axes as at rest: exactly a Motor6D's Transform. sleeper: R15 joint -> degrees, plus drop and fade.
-- A piece that is missing is skipped, so a lighter model still moves.

export type Part = { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3? }
export type Input = {
	mode: string, -- "still" | "speaking" | "fighting" | "letting_go"
	look: Vector3?, -- the nearest player's head, from the sleeper's root in its own axes
	move: string?, -- a name in Moves, while an attack plays
	frame: number?, -- its frame, 60 a second
	torso: CFrame?, -- how the sleeper's upper body has moved from rest; the creature goes with it
}

local KeeperMotion = {}

local CFG = {
	Breath = 4.6, -- seconds a breath
	BreathLag = 1.1, -- the creature breathes this long after its sleeper
	Notice = 26, -- studs: closer than this it listens to you
	Blend = 3.2, -- how fast one state gives way to the next, per second
	Stir = 7.5, -- seconds between the small things that move while all else is still
	EyeReach = 34, -- degrees the open eye can turn
	EyeStep = 5, -- it moves in small jumps, not smoothly
	Talk = 3.2, -- seconds of speech, then...
	Listen = 3.4, -- ...it waits for the answer
	SpareLift = 11, -- degrees the idle legs stand off the sleeper's shoulders
	Seed = 11,
}

-- Seconds of letting go; the body is gone at the end (fade = 1).
KeeperMotion.ReleaseSeconds = 9

local rad, sin, pi = math.rad, math.sin, math.pi
local ARM = 7

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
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
	-- raised and curled back over itself, like something about to drop
	Coil = shape({ { 0.8, 0.7, 0.3 }, { 0.7, 0.75, -0.2 }, { 0.35, 0.6, -0.75 }, { 0, 0.05, -1 }, { -0.15, -0.65, -0.7 }, { -0.1, -0.95, 0.15 }, { 0, -0.5, 0.85 } }),
	-- out in front, straight at chest height
	Reach = shape({ { 0.55, 0, -0.85 }, { 0.15, -0.35, -0.95 }, { -0.1, -0.35, -0.95 }, { -0.18, -0.2, -1 }, { -0.12, -0.05, -1 }, { -0.05, 0, -1 }, { 0, 0.05, -1 } }),
	-- out to the side and behind, low
	Wide = shape({ { 0.9, 0.1, 0.35 }, { 0.95, -0.2, 0.3 }, { 0.9, -0.4, 0.2 }, { 0.8, -0.45, 0.45 }, { 0.65, -0.3, 0.75 }, { 0.45, -0.1, 0.9 }, { 0.3, 0, 0.95 } }),
	-- across the front, past the other shoulder
	Across = shape({ { 0.65, 0, -1 }, { 0.2, -0.35, -1 }, { -0.3, -0.4, -0.95 }, { -0.75, -0.2, -0.7 }, { -0.95, -0.05, -0.35 }, { -1, 0, 0 }, { -0.9, 0, 0.35 } }),
	-- halfway round, held well out, past the sleeper's own arm
	Round = shape({ { 0.95, 0.05, -0.3 }, { 0.95, -0.25, -0.45 }, { 0.75, -0.4, -0.75 }, { 0.55, -0.3, -0.9 }, { 0.45, -0.1, -0.95 }, { 0.5, 0, -0.85 }, { 0.6, 0, -0.7 } }),
	-- both arms high and open before they close
	Open = shape({ { 0.85, 0.65, 0 }, { 0.8, 0.7, -0.25 }, { 0.75, 0.45, -0.6 }, { 0.6, 0.1, -0.9 }, { 0.6, -0.3, -0.75 }, { 0.75, -0.45, -0.4 }, { 0.9, -0.35, 0 } }),
	-- closed round what stands in front
	Close = shape({ { 0.85, -0.05, -0.55 }, { 0.6, -0.4, -0.8 }, { 0.15, -0.35, -1 }, { -0.2, -0.2, -1 }, { -0.75, -0.1, -0.7 }, { -1, 0, -0.1 }, { -0.8, 0, 0.6 } }),
	-- the tip turns up and out, toward a voice
	Hark = shape({ { 0.72, 0.1, -0.6 }, { 0.42, -0.6, -0.72 }, { 0.25, -0.85, -0.5 }, { 0.2, -0.75, -0.7 }, { 0.1, -0.2, -1 }, { 0, 0.55, -0.85 }, { -0.1, 0.95, -0.35 } }),
	-- out of the way at both sides, so nothing brushes the sleeper as the creature leaves
	Part = shape({ { 0.95, 0.1, -0.2 }, { 0.95, -0.4, -0.25 }, { 0.5, -0.85, -0.1 }, { 0.25, -0.95, 0 }, { 0.15, -1, 0.05 }, { 0.05, -1, 0.15 }, { -0.1, -0.85, 0.4 } }),
}

---------------------------------------------------------------------------
-- Attacks. Each opens the plates first: that is what a player reads.
-- keys: frame, shape of the striking arm (nil = rest), lag in frames from one
-- piece to the next (the tip comes last, like a whip).
---------------------------------------------------------------------------
type Key = { at: number, to: string?, lag: number }
type Move = { frames: number, hit: { number }, arms: string, keys: { Key }, flare: { number }, lean: { { number } } }

local MOVES: { [string]: Move } = {
	Lash = { -- one arm rears up, hangs there, and strikes straight out
		frames = 92, hit = { 40, 50 }, arms = "right",
		keys = { { at = 0, lag = 0.6 }, { at = 26, to = "Coil", lag = 0.6 }, { at = 36, to = "Coil", lag = 0 }, { at = 44, to = "Reach", lag = 0.7 }, { at = 54, to = "Reach", lag = 0.4 }, { at = 86, lag = 1 } },
		flare = { 4, 24, 42, 70 },
		lean = { { 0, 0, 0 }, { 28, 7, -10 }, { 36, 8, -12 }, { 46, -13, 12 }, { 58, -9, 8 }, { 90, 0, 0 } },
	},
	Sweep = { -- the other arm swings round at hip height
		frames = 100, hit = { 42, 58 }, arms = "left",
		keys = { { at = 0, lag = 0.6 }, { at = 28, to = "Wide", lag = 0.7 }, { at = 38, to = "Wide", lag = 0 }, { at = 47, to = "Round", lag = 0.6 }, { at = 55, to = "Across", lag = 0.8 }, { at = 62, to = "Across", lag = 0.6 }, { at = 94, lag = 1 } },
		flare = { 4, 26, 46, 78 },
		lean = { { 0, 0, 0 }, { 30, 3, -20 }, { 38, 3, -22 }, { 56, -8, 24 }, { 66, -6, 18 }, { 98, 0, 0 } },
	},
	Embrace = { -- both arms open wide, everything stops, then they close
		frames = 128, hit = { 66, 78 }, arms = "both",
		keys = { { at = 0, lag = 0.6 }, { at = 38, to = "Open", lag = 0.8 }, { at = 60, to = "Open", lag = 0 }, { at = 74, to = "Close", lag = 0.6 }, { at = 90, to = "Close", lag = 0 }, { at = 122, lag = 1 } },
		flare = { 4, 40, 70, 108 },
		lean = { { 0, 0, 0 }, { 40, 10, 0 }, { 60, 11, 0 }, { 74, -15, 0 }, { 92, -12, 0 }, { 126, 0, 0 } },
	},
}
KeeperMotion.Moves = MOVES

---------------------------------------------------------------------------
-- Setting up
---------------------------------------------------------------------------
type Hinge = { name: string, axis: Vector3, rank: number, front: number }
type Limb = { names: { string }, rest: { Vector3 }, side: number, right: boolean }
export type State = {
	parts: { [string]: Part }, pose: { [string]: CFrame }, sleeper: { [string]: any },
	plates: { Hinge }, folds: { Hinge }, grips: { Hinge }, tips: { Hinge }, spares: { Hinge }, limbs: { Limb },
	t: number, speak: number, fight: number, near: number, letGo: number?, eye: Vector3, eyeAt: number, talkAt: number, mode: string,
}

-- The axis a piece turns about to swing its free end outward.
local function hinge(name: string, part: Part, outward: Vector3): Hinge?
	local axis = (part.centre - part.pivot):Cross(outward)
	if axis.Magnitude < 1e-4 then return nil end
	return { name = name, axis = axis.Unit, rank = 0, front = 0 }
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function KeeperMotion.new(parts: { [string]: Part }): State
	local state: State = {
		parts = parts, pose = {}, sleeper = {}, plates = {}, folds = {}, grips = {}, tips = {}, spares = {}, limbs = {},
		t = 0, speak = 0, fight = 0, near = 0, letGo = nil, eye = Vector3.new(0, 0, -1), eyeAt = 0, talkAt = 0, mode = "still",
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
		local outward = Vector3.new()
		if string.match(name, "^Plate") then
			list = state.plates
			local parent = part.parent and parts[part.parent]
			outward = part.centre - (if parent then parent.centre else Vector3.new())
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
				made.rank = tonumber(string.match(name, "%d+")) or 0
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
	for _, side in { "Right", "Left" } do
		local names, rest = {}, {}
		for k = 1, ARM do
			local name = "Arm" .. side .. k
			local part = parts[name]
			if not part then break end
			local after = parts["Arm" .. side .. (k + 1)]
			names[k] = name
			rest[k] = (part.along or (if after then after.pivot else part.centre) - part.pivot).Unit
		end
		if #names > 0 then
			table.insert(state.limbs, { names = names, rest = rest, side = if parts[names[1]].pivot.X > 0 then 1 else -1, right = parts[names[1]].pivot.X > 0 })
		end
	end
	return state
end

---------------------------------------------------------------------------
-- Pieces of motion
---------------------------------------------------------------------------
local function swing(state: State, h: Hinge, degrees: number)
	state.pose[h.name] = CFrame.fromAxisAngle(h.axis, rad(degrees))
end

local function turn(state: State, name: string, x: number, y: number, z: number)
	if state.parts[name] then state.pose[name] = CFrame.Angles(rad(x), rad(y), rad(z)) end
end

-- The direction of piece k of an arm in a shape (nil: at rest).
local function direction(limb: Limb, name: string?, k: number): Vector3
	if not name then return limb.rest[k] end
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

local function strikeDirection(limb: Limb, move: Move, frame: number, k: number): Vector3
	local keys = move.keys
	for i = #keys, 1, -1 do
		local key = keys[i]
		local late = key.lag * (k - 1)
		if frame >= key.at + late or i == 1 then
			local after = keys[i + 1]
			if not after then return direction(limb, key.to, k) end
			local from, to = key.at + late, after.at + after.lag * (k - 1)
			-- a strike speeds up all the way into the hit; everything else eases
			local u = math.clamp((frame - from) / math.max(to - from, 1), 0, 1)
			local ease = smooth(u)
			if key.at < move.hit[1] and after.at > move.hit[1] then
				ease = u ^ 2.2
			elseif key.at >= move.hit[1] and key.at < move.hit[2] and after.at <= move.hit[2] then
				ease = 1 - (1 - u) ^ 1.6 -- and swings on without stopping
			end
			return mix(direction(limb, key.to, k), direction(limb, after.to, k), ease)
		end
	end
	return limb.rest[k]
end

-- Leans of an attack: frame -> pitch, twist (degrees), eased between keys.
local function lean(move: Move, frame: number): (number, number)
	local keys = move.lean
	for i = #keys, 1, -1 do
		local key = keys[i]
		if frame >= key[1] then
			local after = keys[i + 1]
			if not after then return key[2], key[3] end
			local u = smooth((frame - key[1]) / (after[1] - key[1]))
			return key[2] + (after[2] - key[2]) * u, key[3] + (after[3] - key[3]) * u
		end
	end
	return 0, 0
end

-- The voice: uneven syllables with gaps, 0 to 1.
local function syllables(t: number): number
	local word = math.clamp(sin(t * 2.3) + sin(t * 1.13 + 1) + 0.9, 0, 1)
	return word * (0.5 + 0.5 * sin(t * 13 + 2.2 * sin(t * 3.1)))
end

local EYE_REST = Vector3.new(0, 0, -1)

local function turnEye(state: State, look: Vector3?, calm: number)
	local eye = state.parts.Eye
	if not eye then return end
	local goal = EYE_REST
	if look then
		local to = look - eye.pivot
		if to.Magnitude > 0.1 then goal = to.Unit end
	end
	local off = math.deg(math.acos(math.clamp(goal:Dot(EYE_REST), -1, 1)))
	if off > CFG.EyeReach then goal = mix(EYE_REST, goal, CFG.EyeReach / off) end
	-- it holds, then jumps to where you are now
	local gap = math.deg(math.acos(math.clamp(goal:Dot(state.eye), -1, 1)))
	if gap > CFG.EyeStep or (state.t - state.eyeAt > 1.3 and gap > 0.5) then
		state.eye, state.eyeAt = goal, state.t
	end
	state.pose.Eye = state.pose.Eye:Lerp(align(EYE_REST, state.eye), calm)
end

-- When a leg lets go: the lowest pair first.
local function releaseAt(h: Hinge): number
	return 2.7 + 0.35 * (4 - h.rank)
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
	local step = 1 - math.exp(-CFG.Blend * dt)
	local look = input.look
	local close = look ~= nil and look.Magnitude < CFG.Notice
	state.speak += ((if input.mode == "speaking" then 1 else 0) - state.speak) * step
	state.fight += ((if input.mode == "fighting" then 1 else 0) - state.fight) * step
	state.near += ((if close and input.mode ~= "letting_go" then 1 else 0) - state.near) * step
	local gone = state.letGo
	if gone then
		gone += dt
		state.letGo = gone
	end
	local go: number = gone or 0
	local move = input.move and MOVES[input.move] or nil
	local frame = input.frame or 0

	-- breath: the sleeper first, the creature after it
	local slow = 1 + 0.5 * state.fight
	local breath = sin(t * slow * 2 * pi / CFG.Breath)
	local echo = sin((t * slow - CFG.BreathLag) * 2 * pi / CFG.Breath)

	-- speech and the pause to listen
	local turnOf = (t - state.talkAt) % (CFG.Talk + CFG.Listen)
	local talking = state.speak * swell(turnOf, 0, 0.9, CFG.Talk - 0.8, CFG.Talk)
	local voice = talking * syllables(t)
	local harking = math.max(state.speak - talking, state.near * (1 - state.speak) * 0.55) * (1 - state.fight)

	-- now and then one small thing moves while all else is still
	local round = math.floor(t / CFG.Stir)
	local stir = t - round * CFG.Stir
	local which = math.floor(chance(round) * 5)
	local quiet = (1 - state.fight) * (1 - talking) * (if gone then 0 else 1)
	local once = swell(stir, 1, 1.5, 2.3, 3.2) * quiet
	local swallow = if which <= 1 then quiet else 0 -- a slow bulge from the head down to the tail

	-- letting go, in order: folds, head, legs, away
	local headUp = between(go, 1.9, 4)
	local away = between(go, 6, 9)
	local shut = between(go, 6.8, 8.4)
	local lower = between(go, 3.9, 6.3)

	-- plates
	local flare = 0
	if move then flare = swell(frame, move.flare[1], move.flare[2], move.flare[3], move.flare[4]) end
	for i, h in state.plates do
		local wave = swell(stir - (8 - h.rank) * 0.28, 1.6, 2, 2.1, 2.7) * swallow * 5
		local ear = harking * (5 + 7 * chance(i)) * between(turnOf - CFG.Talk * state.speak, 0.15 * i, 0.15 * i + 0.5)
		local loose = talking * (3 + 2 * sin(t * 0.9 + i * 1.7)) + state.fight * (4 + 1.5 * sin(t * 1.4 + i))
		local strike = flare * (13 + 9 * chance(i + 20))
		local slack = if gone then 7 * swell(go, 0.4 + 0.1 * i, 1 + 0.1 * i, 5, 6) else 0
		swing(state, h, (0.9 * echo + wave + ear + loose + strike + slack) * (0.35 + 0.65 * math.min(h.rank / 4, 1)))
	end

	-- folds: shut tight while it feeds, the front ones part when it speaks
	for i, h in state.folds do
		local pull = -2.5 * swell(stir, 0.8, 1.2, 1.4, 2) * swallow
		local part = math.clamp(0.35 + h.front, 0, 1)
		local open = part * (9 * talking + 30 * voice) + 2.5 * flare
		if gone then
			local from = 0.5 + 0.95 * chance(i + 40)
			open += (42 + 18 * chance(i + 60)) * between(go, from, from + 0.95) * (1 - 0.85 * shut)
				+ 3 * sin(go * 2.4 + i) * between(go, 2, 3) * (1 - shut)
		end
		swing(state, h, open + pull + 0.6 * echo * (0.5 + 0.5 * h.front))
	end

	-- legs that hold the sleeper: one lifts and settles again; they open from the bottom up at the end
	for _, h in state.grips do
		local from = releaseAt(h) + 0.45
		local open = if gone then 38 * between(go, from, from + 0.8) * (1 - 0.5 * shut) else 0
		swing(state, h, open)
	end
	for i, h in state.tips do
		local tap = if which == 2 and i == 1 + math.floor(chance(round + 7) * #state.tips) then 13 * once else 0
		local from = releaseAt(h)
		local open = if gone then 105 * between(go, from, from + 0.8) * (1 - 0.45 * shut) else 0
		swing(state, h, open + tap + 0.9 * breath * (if gone then 1 - headUp else 1))
	end
	for i, h in state.spares do
		local idle = 2 * sin(t * 0.7 + i * 2.1) * (0.3 + state.fight)
		swing(state, h, CFG.SpareLift + idle + 12 * flare + 6 * harking * chance(i + 80) - 14 * shut)
	end

	-- body: it goes with the sleeper's chest until it lets go
	local trunk = state.parts.Trunk
	local hub = CFrame.new(if trunk then trunk.pivot else Vector3.new())
	local ride = (hub:Inverse() * (input.torso or CFrame.new()) * hub):Lerp(CFrame.new(), if gone then between(go, 3.4, 4.2) else 0)
	local back = CFrame.new(0, -0.9 * away, 6.5 * away) * CFrame.Angles(rad(3 * headUp - 8 * away), 0, 0)
	if trunk then state.pose.Trunk = back * ride * CFrame.Angles(rad(0.4 * echo), 0, 0) end
	local bent = back * ride
	local up = bent.UpVector
	local pitch = math.deg(math.atan2(up.Z, up.Y))
	local drag = 5 * sin(go * 2.6) * swell(go, 6, 6.8, 8.4, 9)
	turn(state, "Tail", -0.8 * pitch, 2 * sin(t * 0.5) * state.fight + drag, 0)
	turn(state, "TailEnd", -0.2 * pitch, (if which == 3 then 9 * once else 0) + 7 * sin(t * 0.9) * state.fight + 1.6 * drag, 0)
	turn(state, "Neck", 31 * headUp - 18 * shut, 0, 0)
	turn(state, "Crown", 0.5 * echo * (1 - headUp) + -3 * headUp - 6 * shut, 0, 0)
	local tilt = (if which == 4 then 2.5 * once else 0) + 5 * harking
	turn(state, "Head", -7 * headUp, 0, tilt)
	turnEye(state, look, 1 - math.exp(-22 * dt))

	-- long arms
	for index, limb in state.limbs do
		local lead = if index == 1 then 1 else 0
		local strikes = move ~= nil and (move.arms == "both" or (move.arms == "right") == limb.right)
		local before = CFrame.new()
		for k, name in limb.names do
			local along = limb.rest[k]
			if strikes and move then
				along = strikeDirection(limb, move, frame, k)
			else
				local hark = harking * lead * between(harking, 0.12 * k, 0.12 * k + 0.3)
				along = mix(along, direction(limb, "Hark", k), hark)
				local ready = state.fight * (0.32 + 0.06 * sin(t * 1.3 - k * 0.5 + index))
				along = mix(along, direction(limb, "Coil", k), ready)
			end
			if gone then
				along = mix(along, direction(limb, "Part", k), between(go, 3.6 + 0.08 * k, 4.8 + 0.08 * k))
			end
			-- never quite at rest: a slow wave toward the tip
			local size = (0.8 + 0.5 * k) * (0.6 + 0.9 * state.fight + 0.5 * talking)
			local sway = CFrame.Angles(rad(size * sin(t * 0.8 - k * 0.55 + index * 2)), rad(size * 0.7 * sin(t * 0.61 - k * 0.5 + index)), 0)
			if which == 2 and lead == 0 and k > 4 then sway *= CFrame.Angles(rad(16 * once), 0, 0) end
			-- the least turn from where the piece before it already points
			local world = align(before * limb.rest[k], sway * along) * before
			state.pose[name] = before:Inverse() * world
			before = world
		end
	end

	-- the sleeper: breathes, hangs its head, and once in a while a finger moves
	local s = state.sleeper
	local pitchTo, twistTo = 0, 0
	if move then pitchTo, twistTo = lean(move, frame) end
	local slump = if gone then headUp else 0
	s.drop = 0.03 * (1 - breath) + 1.72 * lower
	s.R = { 1.5 * talking + 0.35 * pitchTo, 0.4 * twistTo, 0 }
	s.W = { 1.2 * breath + 0.65 * pitchTo - 9 * slump - 6 * lower, 0.6 * twistTo, 0 }
	s.N = { -7 + 0.8 * breath - 20 * slump - 0.65 * pitchTo * (1 - slump), -0.6 * twistTo, tilt * 0.8 }
	local limp = 0.15 * pitchTo
	s.RS = { 3 - limp + 6 * lower, 0, 3 + 0.8 * breath + 0.1 * twistTo }
	s.LS = { 3 - limp + 6 * lower, 0, -3 - 0.8 * breath + 0.1 * twistTo }
	s.RE, s.LE = { 7 + 12 * lower, 0, 0 }, { 7 + 12 * lower, 0, 0 }
	local finger = if which == 3 then once * (0.5 + 0.5 * sin(stir * 21)) else 0
	s.RW, s.LW = { 14 * finger + 5 * voice, 0, 0 }, { 4 * voice, 0, 0 }
	local knee = 104 * lower
	s.RH, s.LH = { 14 * lower - 0.35 * pitchTo, 0, 2 + 4 * lower }, { 14 * lower - 0.35 * pitchTo, 0, -2 - 4 * lower }
	s.RK, s.LK = { -knee, 0, 0 }, { -knee, 0, 0 }
	s.RA, s.LA = { -45 * lower, 0, 0 }, { -45 * lower, 0, 0 }
	s.fade = between(go, KeeperMotion.ReleaseSeconds - 1.2, KeeperMotion.ReleaseSeconds)
	return state.pose, s
end

return KeeperMotion
