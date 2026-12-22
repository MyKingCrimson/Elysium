-- Elysium: Keeper installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[KeeperInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.KeeperMotion', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how the FieldKeeper moves: feeding, listening, speaking through its sleeper, attacking, letting go. Maths only.
-- Dependencies: none.
-- Public: KeeperMotion.new(parts) -> state; KeeperMotion.update(state, dt, input) -> pose, sleeper; KeeperMotion.reach(state, move, frame); KeeperMotion.Moves, ReleaseSeconds.
--
-- parts: name -> { parent, pivot, centre, along? }, in studs from the sleeper's HumanoidRootPart, at rest (= feeding).
-- pose: name -> CFrame about the pivot, axes as at rest: exactly a Motor6D's Transform. sleeper: R15 joint -> degrees, drop (studs), and for
-- the creature: dark (0 to Dark, tint toward black), fade and eyeFade (transparency), swallow (0 to 1 while a mouthful goes down, else nil).
-- A piece that is missing is skipped, so a lighter model still moves.

export type Part = { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3? }
export type Input = {
	mode: string, -- "still" | "speaking" | "fighting" | "letting_go"
	look: Vector3?, -- the nearest player's head, from the sleeper's root in its own axes
	move: string?, -- a name in Moves, while an attack plays
	frame: number?, -- its frame, 60 a second
	hurt: boolean?, -- true on the frame a blow lands on it
	torso: CFrame?, -- how the sleeper's upper body has moved from rest; the creature goes with it
}

local KeeperMotion = {}

local CFG = {
	Breath = 4.6, -- seconds a breath
	BreathLag = 1.1, -- the creature breathes this long after its sleeper
	Notice = 26, -- studs: closer than this it listens to you
	Blend = 3.2, -- how fast one state gives way to the next, per second
	Meal = 12, -- seconds from one swallow to the next; between them one small thing moves
	SwallowAt = 4, -- it starts this far into the round
	SwallowStep = 0.5, -- seconds from one row of plates to the next, head to tail
	SwallowLift = 0.16, -- studs a row of plates is pushed out as the mouthful passes; it hardly turns, so it is not taken for a warning
	SwallowTurn = 1.5, -- degrees it turns
	Dark = 0.86, -- how far its colours go toward black as it leaves: never flat black, the shell keeps its shape
	SwallowSwell = 0.4, -- studs the bare skin at the throat swells...
	SwallowSide = 0.34, -- ...and beside and behind, where it fills the gaps between the plates; far less down the trunk, where it would come through them
	Flinch = 0.45, -- seconds a blow shakes it: plates clap shut, it ducks; the sleeper does not feel it
	Cut = 0.22, -- seconds from the pose of an attack that ends or is cut short into what comes next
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
-- piece to the next (the tip comes last, like a whip).
---------------------------------------------------------------------------
type Key = { at: number, to: string?, lag: number }
type Move = { frames: number, hit: { number }, arms: string, keys: { Key }, flare: { number }, lean: { { number } }, still: { number } }

local MOVES: { [string]: Move } = { -- lean: frame, pitch, twist, turn of the head
	Lash = { -- one arm rears up over the head, hangs there, and strikes straight out
		frames = 98, hit = { 46, 56 }, arms = "right", still = { 31, 42 },
		keys = { { at = 0, lag = 0.6 }, { at = 27, to = "Coil", lag = 0.6 }, { at = 42, to = "Coil", lag = 0 }, { at = 50, to = "Reach", lag = 0.7 }, { at = 60, to = "Reach", lag = 0.4 }, { at = 92, lag = 1 } },
		flare = { 4, 28, 48, 76 },
		lean = { { 0, 0, 0, 0 }, { 30, 7, -10, 0 }, { 42, 7, -10, 0 }, { 52, -13, 12, 0 }, { 64, -9, 8, 0 }, { 96, 0, 0, 0 } },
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
type Hinge = { name: string, axis: Vector3, rank: number, front: number, out: Vector3 }
type Limb = { names: { string }, rest: { Vector3 }, lengths: { number }, side: number, right: boolean }
export type State = {
	parts: { [string]: Part }, pose: { [string]: CFrame }, sleeper: { [string]: any },
	plates: { Hinge }, folds: { Hinge }, grips: { Hinge }, tips: { Hinge }, spares: { Hinge }, limbs: { Limb },
	swells: { { name: string, out: Vector3, row: number } }, sway: number, lung: number,
	t: number, speak: number, fight: number, near: number, letGo: number?, hurt: number, move: string?, from: { [string]: CFrame }?, fade: number, eye: Vector3, eyeAt: number, talkAt: number, mode: string,
}

-- The axis a piece turns about to swing its free end outward.
local function hinge(name: string, part: Part, outward: Vector3): Hinge?
	local axis = (part.centre - part.pivot):Cross(outward)
	if axis.Magnitude < 1e-4 then return nil end
	return { name = name, axis = axis.Unit, rank = 0, front = 0, out = outward.Unit }
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function KeeperMotion.new(parts: { [string]: Part }): State
	local state: State = {
		parts = parts, pose = {}, sleeper = {}, plates = {}, folds = {}, grips = {}, tips = {}, spares = {}, limbs = {},
		swells = {}, sway = 0, lung = 0,
		t = 0, speak = 0, fight = 0, near = 0, letGo = nil, hurt = 0, move = nil, from = nil, fade = 0, eye = Vector3.new(0, 0, -1), eyeAt = 0, talkAt = 0, mode = "still",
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
				table.insert(state.swells, { name = name, out = away.Unit, row = tonumber(row) :: number })
			end
		end
	end
	for _, side in { "Right", "Left" } do
		local names, rest, lengths = {}, {}, {}
		for k = 1, ARM do
			local name = "Arm" .. side .. k
			local part = parts[name]
			if not part then break end
			local after = parts["Arm" .. side .. (k + 1)]
			names[k] = name
			lengths[k] = if after then (after.pivot - part.pivot).Magnitude else 2 * (part.centre - part.pivot).Magnitude
			rest[k] = (part.along or (if after then after.pivot else part.centre) - part.pivot).Unit
		end
		if #names > 0 then
			table.insert(state.limbs, { names = names, rest = rest, lengths = lengths, side = if parts[names[1]].pivot.X > 0 then 1 else -1, right = parts[names[1]].pivot.X > 0 })
		end
	end
	return state
end

---------------------------------------------------------------------------
-- Pieces of motion
---------------------------------------------------------------------------
local function swing(state: State, h: Hinge, degrees: number, out: number?)
	local turned = CFrame.fromAxisAngle(h.axis, rad(degrees))
	state.pose[h.name] = if out then CFrame.new(h.out * out) * turned else turned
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
	if input.move ~= state.move then -- a new attack, or one cut short: run on from the pose on screen
		state.move, state.fade, state.from = input.move, 1, table.clone(state.pose)
	end
	state.hurt = if input.hurt then 1 else math.max(0, state.hurt - dt / CFG.Flinch)
	local hurt = smooth(state.hurt)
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

	-- a round of feeding: one small thing moves, a swallow goes down, then it is completely still
	local round = math.floor(t / CFG.Meal)
	local stir = t - round * CFG.Meal
	local which = 2 + math.floor(chance(round) * 3)
	local passes = 6.6 * CFG.SwallowStep
	local down = stir - CFG.SwallowAt
	local fed = (1 - state.fight) * (1 - state.speak) * (if gone then 1 - between(go, 0, 0.3) else 1)
	local held = swell(down, passes, passes + 0.35, CFG.Meal - CFG.SwallowAt - 0.9, CFG.Meal - CFG.SwallowAt) * fed
	local poise = if move then swell(frame, move.still[1] - 3, move.still[1], move.still[2], move.still[2] + 2) else 0

	-- breath: the sleeper first, the creature a beat later; both stop while a strike hangs in the air
	state.lung += dt * (1 + 0.5 * state.fight) * (1 - poise)
	state.sway += dt * (1 - math.max(poise, held))
	local w = state.sway
	local breath = sin(state.lung * 2 * pi / CFG.Breath)
	local echo = sin((state.lung - CFG.BreathLag) * 2 * pi / CFG.Breath) * (1 - held)

	-- speech and the pause to listen
	local turnOf = (t - state.talkAt) % (CFG.Talk + CFG.Listen)
	local talking = state.speak * swell(turnOf, 0, 0.9, CFG.Talk - 0.8, CFG.Talk)
	local voice = talking * syllables(t)
	local harking = math.max(state.speak - talking, state.near * (1 - state.speak) * 0.55) * (1 - state.fight)

	local quiet = fed * (1 - talking)
	local once = swell(stir, 0.6, 1.1, 2, 2.9) * quiet
	-- the mouthful reaches row r of the plates (8 = the folds, 1 = the tail) at this moment
	local function passing(r: number): number
		local late = (8 - r) * CFG.SwallowStep
		return swell(down, late - 0.3, late + 0.2, late + 0.3, late + 0.95) * fed
	end

	-- letting go, in order: folds open, head lifts, folds close, legs, then it backs away in three pulls
	local headUp = between(go, 1.9, 4)
	local shut = between(go, 4.2, 5.4)
	local lower = between(go, 3.9, 5.9)
	local pull = math.clamp((go - 5.5) / 0.95, 0, 3)
	local pulls = math.floor(pull)
	local stroke = pull - pulls
	local away = (pulls + smooth(math.min(stroke / 0.75, 1))) / 3
	local crawl = if gone then sin(pi * stroke) else 0

	-- plates
	local flare = 0
	if move then flare = swell(frame, move.flare[1], move.flare[2], move.flare[3], move.flare[4]) end
	for i, h in state.plates do
		local lump = math.max(passing(h.rank + 0.45), passing(h.rank - 0.45)) -- before and after the skin under it, so nothing pokes through
		local ear = harking * (5 + 7 * chance(i)) * between(turnOf - CFG.Talk * state.speak, 0.15 * i, 0.15 * i + 0.5)
		local loose = talking * (3 + 2 * sin(w * 0.9 + i * 1.7)) + state.fight * (4 + 1.5 * sin(w * 1.4 + i))
		local strike = flare * (13 + 9 * chance(i + 20))
		local slack = if gone then 7 * swell(go, 0.4 + 0.1 * i, 1 + 0.1 * i, 5, 6) else 0
		swing(state, h, (2.6 * echo + CFG.SwallowTurn * lump + ear + loose + strike + slack - 6 * hurt) * (0.35 + 0.65 * math.min(h.rank / 4, 1)), CFG.SwallowLift * lump * math.clamp((h.rank - 1) / 3, 0.15, 1))
	end

	-- folds: shut tight while it feeds, the front ones part when it speaks
	for i, h in state.folds do
		-- they draw in, then swell as the mouthful goes up into the head
		local gulp = -3 * swell(down, -1, -0.55, -0.45, 0) * fed + 7 * passing(8)
		local part = math.clamp(0.35 + h.front, 0, 1)
		local open = part * (9 * talking + 30 * voice) + 2.5 * flare
		if gone then
			local from = 0.5 + 0.95 * chance(i + 40)
			open += (42 + 18 * chance(i + 60)) * between(go, from, from + 0.95) * (1 - shut)
				+ 3 * sin(go * 2.4 + i) * between(go, 2, 3) * (1 - shut)
			open -= 4 * shut * h.front
		end
		swing(state, h, open + gulp + 1.4 * echo * (0.5 + 0.5 * h.front), 0.1 * passing(8))
	end

	-- legs that hold the sleeper: one lifts and settles again; they open from the bottom up at the end
	for _, h in state.grips do
		local from = releaseAt(h) + 0.45
		local open = if gone then 38 * between(go, from, from + 0.8) * (1 - 0.5 * shut) else 0
		swing(state, h, open + 16 * crawl * (if h.rank % 2 == 0 then 1 else 0.4))
	end
	for i, h in state.tips do
		local tap = if which == 2 and i == 1 + math.floor(chance(round + 7) * #state.tips) then 13 * once else 0
		local from = releaseAt(h)
		local open = if gone then 105 * between(go, from, from + 0.8) * (1 - 0.45 * shut) else 0
		swing(state, h, open + tap + 0.9 * breath * (if gone then 1 - headUp else 1))
	end
	for i, h in state.spares do
		local idle = 2 * sin(w * 0.7 + i * 2.1) * (0.3 + state.fight)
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
	local drag = 6 * crawl * (if pulls % 2 == 0 then 1 else -1)
	turn(state, "Tail", -0.8 * pitch, 2 * sin(w * 0.5) * state.fight + drag, 0)
	turn(state, "TailEnd", -0.2 * pitch, (if which == 3 then 9 * once else 0) + 7 * sin(w * 0.9) * state.fight + 1.6 * drag, 0)
	turn(state, "Neck", 31 * headUp - 12 * away, 0, 0)
	turn(state, "Crown", 1.2 * echo * (1 - headUp) - 3 * headUp - 4 * away - 7 * hurt, 0, 0)
	local tilt = (if which == 4 then 2.5 * once else 0) + 5 * harking
	local pitchTo, twistTo, headTo = 0, 0, 0
	if move then pitchTo, twistTo, headTo = lean(move, frame) end
	turn(state, "Head", -7 * headUp, headTo, tilt)
	turnEye(state, look, 1 - math.exp(-22 * dt))
	-- it opens wide after every swallow, before a strike, and as it leaves; it closes last of all
	local wide = math.max(held, 0.5 * harking, if move then swell(frame, 4, move.still[1], move.hit[2], move.frames) else 0, headUp)
	local closing = between(go, 8.45, 8.75)
	local blink = swell(stir, 3.3, 3.42, 3.5, 3.75) * quiet
	local lid = (9 * wide - 47 * blink) * (1 - closing) - 47 * closing -- mostly open at rest; -47 is shut
	turn(state, "LidUpper", lid, 0, 0)
	turn(state, "LidLower", -0.6 * lid, 0, 0)

	-- the mouthful: the skin swells and sinks back, row after row, and less toward the tail
	local swallow: number? = nil
	for _, b in state.swells do
		local under = string.match(b.name, "Under$") ~= nil
		local size = if under then CFG.SwallowSwell * math.clamp((b.row - 1) / 3, 0.15, 1) else CFG.SwallowSide * math.clamp((b.row - 2) / 3, 0.1, 1)
		size *= passing(b.row)
		state.pose[b.name] = CFrame.new(b.out * size)
	end
	if fed > 0.5 and down > -0.6 and down < passes then swallow = math.clamp(down / passes, 0, 1) end

	-- long arms
	for index, limb in state.limbs do
		local lead = if index == 1 then 1 else 0
		local strikes = move ~= nil and (move.arms == "both" or (move.arms == "right") == limb.right)
		local before = CFrame.new()
		for k, name in limb.names do
			local aim = limb.rest[k]
			if strikes and move then
				aim = strikeDirection(limb, move, frame, k)
			else
				local hark = harking * lead * between(harking, 0.12 * k, 0.12 * k + 0.3)
				aim = mix(aim, direction(limb, "Hark", k), hark)
				local ready = state.fight * (0.32 + 0.06 * sin(w * 1.3 - k * 0.5 + index))
				aim = mix(aim, direction(limb, "Coil", k), ready)
			end
			if gone then
				aim = mix(aim, direction(limb, "Part", k), between(go, 3.6 + 0.08 * k, 4.8 + 0.08 * k))
			end
			-- never quite at rest: a slow wave toward the tip
			local size = (0.8 + 0.5 * k) * (0.6 + 0.9 * state.fight + 0.5 * talking)
			local sway = CFrame.Angles(rad(size * sin(w * 0.8 - k * 0.55 + index * 2)), rad(size * 0.7 * sin(w * 0.61 - k * 0.5 + index)), 0)
			if which == 2 and lead == 0 and k > 4 then sway *= CFrame.Angles(rad(16 * once), 0, 0) end
			-- the least turn from where the piece before it already points
			local world = align(before * limb.rest[k], sway * aim) * before
			state.pose[name] = before:Inverse() * world
			before = world
		end
	end

	if state.from and state.fade > 0 then
		state.fade = math.max(0, state.fade - dt / CFG.Cut)
		local left = smooth(state.fade)
		for name, was in state.from do
			if name ~= "Eye" then state.pose[name] = state.pose[name]:Lerp(was, left) end
		end
		if state.fade == 0 then state.from = nil end
	end

	-- the sleeper: breathes, hangs its head, and once in a while a finger moves
	local s = state.sleeper
	local slump = if gone then headUp else 0
	s.drop = 0.05 * (1 - breath) + 1.72 * lower
	s.R = { 1.5 * talking + 0.35 * pitchTo, 0.4 * twistTo, 0 }
	s.W = { 2.6 * breath + 0.65 * pitchTo - 9 * slump - 6 * lower, 0.6 * twistTo, 0 }
	s.N = { -7 - 1.4 * breath - 20 * slump - 0.65 * pitchTo * (1 - slump), -0.6 * twistTo + headTo, tilt * 0.8 }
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
	s.eyeFade = between(go, 8.75, KeeperMotion.ReleaseSeconds)
	s.swallow = swallow
	return state.pose, s
end

return KeeperMotion
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KeeperRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the pieces of the FieldKeeper: what each hangs on, its pivot and its middle, in studs from the sleeper's HumanoidRootPart, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from FieldKeeper.json (item-textures/mindflayer/keeper); do not edit.
-- Public: KeeperRig.Parts (what KeeperMotion.new takes).
return {
	Parts = {
		ArmLeft1 = { parent = "Trunk", pivot = Vector3.new(0.45, 2.95, 1.415), centre = Vector3.new(0.5631, 2.95, 1.3272), along = Vector3.new(0.2716, 0.0042, -0.2435) },
		ArmLeft2 = { parent = "ArmLeft1", pivot = Vector3.new(0.7216, 2.9542, 1.1715), centre = Vector3.new(1.2196, 2.958, 0.728), along = Vector3.new(1.0718, -0.0225, -0.9689) },
		ArmLeft3 = { parent = "ArmLeft2", pivot = Vector3.new(1.7933, 2.9317, 0.2026), centre = Vector3.new(2.0446, 2.4048, -0.1475), along = Vector3.new(0.5003, -1.0833, -0.7013) },
		ArmLeft4 = { parent = "ArmLeft3", pivot = Vector3.new(2.2936, 1.8484, -0.4986), centre = Vector3.new(2.2328, 1.154, -0.6943), along = Vector3.new(-0.1403, -1.4034, -0.3977) },
		ArmLeft5 = { parent = "ArmLeft4", pivot = Vector3.new(2.1533, 0.445, -0.8963), centre = Vector3.new(2.1535, -0.1471, -0.8581), along = Vector3.new(-0.0083, -1.198, 0.0952) },
		ArmLeft6 = { parent = "ArmLeft5", pivot = Vector3.new(2.145, -0.753, -0.8011), centre = Vector3.new(1.978, -1.1504, -0.7857), along = Vector3.new(-0.3616, -0.7969, 0.0489) },
		ArmLeft7 = { parent = "ArmLeft6", pivot = Vector3.new(1.7834, -1.5499, -0.7522), centre = Vector3.new(1.5523, -1.5967, -0.7673), along = Vector3.new(-0.4834, -0.1001, -0.0478) },
		ArmRight1 = { parent = "Trunk", pivot = Vector3.new(-0.55, 3.015, 1.38), centre = Vector3.new(-0.6681, 3.015, 1.3134), along = Vector3.new(-0.2696, 0.031, -0.214) },
		ArmRight2 = { parent = "ArmRight1", pivot = Vector3.new(-0.8196, 3.046, 1.166), centre = Vector3.new(-1.3211, 3.0864, 0.7744), along = Vector3.new(-1.071, 0.0853, -0.8664) },
		ArmRight3 = { parent = "ArmRight2", pivot = Vector3.new(-1.8906, 3.1313, 0.2996), centre = Vector3.new(-2.1147, 2.6547, -0.0973), along = Vector3.new(-0.4537, -0.9843, -0.7958) },
		ArmRight4 = { parent = "ArmRight3", pivot = Vector3.new(-2.3443, 2.147, -0.4961), centre = Vector3.new(-2.2825, 1.4556, -0.6693), along = Vector3.new(0.1424, -1.3996, -0.3515) },
		ArmRight5 = { parent = "ArmRight4", pivot = Vector3.new(-2.2019, 0.7474, -0.8476), centre = Vector3.new(-2.1579, 0.1031, -0.833), along = Vector3.new(0.1064, -1.3026, 0.0475) },
		ArmRight6 = { parent = "ArmRight5", pivot = Vector3.new(-2.0954, -0.5551, -0.8001), centre = Vector3.new(-1.9259, -0.9532, -0.7854), along = Vector3.new(0.3615, -0.8014, 0.0475) },
		ArmRight7 = { parent = "ArmRight6", pivot = Vector3.new(-1.734, -1.3565, -0.7526), centre = Vector3.new(-1.5517, -1.4477, -0.7672), along = Vector3.new(0.384, -0.1935, -0.0474) },
		Crown = { parent = "Neck", pivot = Vector3.new(-0.2288, 4.6844, 0.6437), centre = Vector3.new(-0.2526, 4.0061, 0.2313) },
		Eye = { parent = "Head", pivot = Vector3.new(-0.7687, 1.9898, -1.1983), centre = Vector3.new(-0.7687, 1.9898, -1.1983) },
		Fold1 = { parent = "Head", pivot = Vector3.new(-0.0535, 1.3935, -1.2747), centre = Vector3.new(-0.1885, 1.022, -1.0369) },
		Fold2 = { parent = "Head", pivot = Vector3.new(-0.8533, 1.5454, -1.0897), centre = Vector3.new(-0.6588, 1.2762, -0.8179) },
		Fold3 = { parent = "Head", pivot = Vector3.new(-1.0302, 2.2584, -0.4592), centre = Vector3.new(-0.8309, 1.4336, -0.304) },
		Fold4 = { parent = "Head", pivot = Vector3.new(-0.9622, 2.2613, 0.2735), centre = Vector3.new(-0.7039, 1.4308, 0.2594) },
		Fold5 = { parent = "Head", pivot = Vector3.new(-0.424, 2.2562, 0.6928), centre = Vector3.new(-0.252, 1.4183, 0.5052) },
		Fold6 = { parent = "Head", pivot = Vector3.new(0.2864, 2.2565, 0.6997), centre = Vector3.new(0.3094, 1.4232, 0.4262) },
		Fold7 = { parent = "Head", pivot = Vector3.new(0.8663, 2.2549, 0.2618), centre = Vector3.new(0.6661, 1.3964, 0.0611) },
		Fold8 = { parent = "Head", pivot = Vector3.new(0.9334, 2.256, -0.4263), centre = Vector3.new(0.7038, 1.4142, -0.5441) },
		Fold9 = { parent = "Head", pivot = Vector3.new(0.6774, 1.5099, -1.1365), centre = Vector3.new(0.3962, 1.065, -0.9019) },
		Grip1Left = { parent = "Trunk", pivot = Vector3.new(0.55, 0.45, 1), centre = Vector3.new(1.3956, 0.6879, 0.7594) },
		Grip1LeftTip = { parent = "Grip1Left", pivot = Vector3.new(2.2, 0.55, 0.35), centre = Vector3.new(1.2342, 0.2737, -0.2399) },
		Grip1Right = { parent = "Trunk", pivot = Vector3.new(-0.55, 0.45, 1), centre = Vector3.new(-1.3851, 0.6915, 0.7553) },
		Grip1RightTip = { parent = "Grip1Right", pivot = Vector3.new(-2.2, 0.55, 0.35), centre = Vector3.new(-1.227, 0.2715, -0.2244) },
		Grip2Left = { parent = "Tail", pivot = Vector3.new(0.55, -0.05, 1), centre = Vector3.new(1.3956, 0.1879, 0.7594) },
		Grip2LeftTip = { parent = "Grip2Left", pivot = Vector3.new(2.2, 0.05, 0.35), centre = Vector3.new(1.2937, -0.1621, -0.2398) },
		Grip2Right = { parent = "Tail", pivot = Vector3.new(-0.55, -0.05, 1), centre = Vector3.new(-1.3851, 0.1915, 0.7553) },
		Grip2RightTip = { parent = "Grip2Right", pivot = Vector3.new(-2.2, 0.05, 0.35), centre = Vector3.new(-1.2865, -0.1637, -0.2244) },
		Grip3Left = { parent = "Tail", pivot = Vector3.new(0.55, -0.55, 1), centre = Vector3.new(1.3956, -0.3121, 0.7594) },
		Grip3LeftTip = { parent = "Grip3Left", pivot = Vector3.new(2.2, -0.45, 0.35), centre = Vector3.new(1.2232, -0.6276, -0.2401) },
		Grip3Right = { parent = "Tail", pivot = Vector3.new(-0.55, -0.55, 1), centre = Vector3.new(-1.3851, -0.3085, 0.7553) },
		Grip3RightTip = { parent = "Grip3Right", pivot = Vector3.new(-2.2, -0.45, 0.35), centre = Vector3.new(-1.2161, -0.6285, -0.2248) },
		Grip4Left = { parent = "Tail", pivot = Vector3.new(0.5, -1.85, 1.2), centre = Vector3.new(1.2698, -1.6977, 1.0055) },
		Grip4LeftTip = { parent = "Grip4Left", pivot = Vector3.new(2, -2.05, 0.5), centre = Vector3.new(1.2945, -2.0907, -0.0828) },
		Grip4Right = { parent = "Tail", pivot = Vector3.new(-0.5, -1.85, 1.2), centre = Vector3.new(-1.2524, -1.6924, 1.0051) },
		Grip4RightTip = { parent = "Grip4Right", pivot = Vector3.new(-2, -2.05, 0.5), centre = Vector3.new(-1.2828, -2.0941, -0.0744) },
		Head = { parent = "Crown", pivot = Vector3.new(-0.0545, 2.5891, -0.4759), centre = Vector3.new(0.1457, 2.4241, -0.4532) },
		LidLower = { parent = "Head", pivot = Vector3.new(-0.7687, 1.9898, -1.1983), centre = Vector3.new(-0.7687, 1.8378, -1.2253) },
		LidUpper = { parent = "Head", pivot = Vector3.new(-0.7687, 1.9898, -1.1983), centre = Vector3.new(-0.7687, 2.1422, -1.216) },
		Neck = { parent = "Trunk", pivot = Vector3.new(-0.1532, 3.2484, 2.1928), centre = Vector3.new(-0.2622, 3.7305, 0.9983) },
		Plate1 = { parent = "Tail", pivot = Vector3.new(-0.0276, -1.2006, 1.8055), centre = Vector3.new(-0.0937, -1.0502, 1.4619) },
		Plate2 = { parent = "Trunk", pivot = Vector3.new(-0.0509, 0.0509, 1.8404), centre = Vector3.new(-0.1326, 0.6832, 1.6748) },
		Plate3Left = { parent = "Trunk", pivot = Vector3.new(0.6775, 1.6409, 2.1779), centre = Vector3.new(0.6806, 2.2703, 2.0702) },
		Plate3Mid = { parent = "Trunk", pivot = Vector3.new(-0.103, 1.4968, 2.4209), centre = Vector3.new(-0.2458, 2.2684, 2.5216) },
		Plate3Right = { parent = "Trunk", pivot = Vector3.new(-1.1389, 1.5766, 2.1262), centre = Vector3.new(-1.2254, 2.1698, 2.0379) },
		Plate4Left = { parent = "Neck", pivot = Vector3.new(0.5316, 3.388, 2.8851), centre = Vector3.new(0.4911, 3.9829, 2.1755) },
		Plate4Right = { parent = "Neck", pivot = Vector3.new(-1.2751, 3.2803, 2.8246), centre = Vector3.new(-1.4153, 3.8505, 2.2379) },
		Plate5Left = { parent = "Neck", pivot = Vector3.new(1.0451, 5.0263, 2.0549), centre = Vector3.new(1.0658, 4.9299, 1.3455) },
		Plate5Mid = { parent = "Neck", pivot = Vector3.new(-0.2792, 5.3285, 2.3891), centre = Vector3.new(-0.4409, 5.3407, 1.3755) },
		Plate5Right = { parent = "Neck", pivot = Vector3.new(-2.0373, 4.9274, 2.1177), centre = Vector3.new(-2.0661, 4.8563, 1.3792) },
		Plate6Left = { parent = "Crown", pivot = Vector3.new(0.4365, 5.5445, 0.1693), centre = Vector3.new(0.4491, 4.8651, 0.0395) },
		Plate6Right = { parent = "Crown", pivot = Vector3.new(-1.3018, 5.441, 0.1514), centre = Vector3.new(-1.3076, 4.7398, 0.0404) },
		Plate7Left = { parent = "Crown", pivot = Vector3.new(0.663, 3.9794, -0.6995), centre = Vector3.new(0.7732, 3.6815, -0.3666) },
		Plate7Mid = { parent = "Crown", pivot = Vector3.new(-0.1719, 3.9767, -1.0588), centre = Vector3.new(-0.215, 3.6549, -1.0521) },
		Plate7Right = { parent = "Crown", pivot = Vector3.new(-1.2802, 3.7812, -0.7023), centre = Vector3.new(-1.3482, 3.5816, -0.4299) },
		Spare1Left = { parent = "Trunk", pivot = Vector3.new(0.8, 1.45, 1.7), centre = Vector3.new(1.7604, 1.5541, 0.9731) },
		Spare1Right = { parent = "Trunk", pivot = Vector3.new(-0.8, 1.55, 1.7), centre = Vector3.new(-1.879, 1.6553, 0.9747) },
		Spare2Left = { parent = "Trunk", pivot = Vector3.new(0.8, 2.55, 1.7), centre = Vector3.new(1.9654, 2.6564, 0.9746) },
		Spare2Right = { parent = "Trunk", pivot = Vector3.new(-0.8, 2.65, 1.7), centre = Vector3.new(-2.0839, 2.7568, 0.9765) },
		Swell2Left = { parent = "Trunk", pivot = Vector3.new(-1.0445, 0.3824, 1.2901), centre = Vector3.new(-1.0445, 0.3824, 1.2901) },
		Swell2Right = { parent = "Trunk", pivot = Vector3.new(0.9555, 0.3824, 1.2901), centre = Vector3.new(0.9555, 0.3824, 1.2901) },
		Swell2Under = { parent = "Trunk", pivot = Vector3.new(-0.1077, 0.6429, 0.3267), centre = Vector3.new(-0.1077, 0.6429, 0.3267) },
		Swell3Left = { parent = "Trunk", pivot = Vector3.new(-1.1582, 2.7015, 1.9247), centre = Vector3.new(-1.1582, 2.7015, 1.9247) },
		Swell3Right = { parent = "Trunk", pivot = Vector3.new(0.8418, 2.7015, 1.9247), centre = Vector3.new(0.8418, 2.7015, 1.9247) },
		Swell3Under = { parent = "Trunk", pivot = Vector3.new(-0.1027, 2.834, 0.9351), centre = Vector3.new(-0.1027, 2.834, 0.9351) },
		Swell4Left = { parent = "Neck", pivot = Vector3.new(-1.1954, 3.7006, 1.7259), centre = Vector3.new(-1.1954, 3.7006, 1.7259) },
		Swell4Right = { parent = "Neck", pivot = Vector3.new(0.8046, 3.7006, 1.7259), centre = Vector3.new(0.8046, 3.7006, 1.7259) },
		Swell4Under = { parent = "Neck", pivot = Vector3.new(-0.1936, 3.2319, 0.8426), centre = Vector3.new(-0.1936, 3.2319, 0.8426) },
		Swell5Left = { parent = "Neck", pivot = Vector3.new(-1.2091, 4.4067, 1.0199), centre = Vector3.new(-1.2091, 4.4067, 1.0199) },
		Swell5Right = { parent = "Neck", pivot = Vector3.new(0.7909, 4.4067, 1.0199), centre = Vector3.new(0.7909, 4.4067, 1.0199) },
		Swell5Under = { parent = "Neck", pivot = Vector3.new(-0.2088, 3.5454, 0.5118), centre = Vector3.new(-0.2088, 3.5454, 0.5118) },
		Swell6Left = { parent = "Crown", pivot = Vector3.new(-1.1838, 4.3554, 0.6159), centre = Vector3.new(-1.1838, 4.3554, 0.6159) },
		Swell6Right = { parent = "Crown", pivot = Vector3.new(0.8162, 4.3554, 0.6159), centre = Vector3.new(0.8162, 4.3554, 0.6159) },
		Swell6Under = { parent = "Crown", pivot = Vector3.new(-0.1819, 3.7163, 1.385), centre = Vector3.new(-0.1819, 3.7163, 1.385) },
		Swell7Left = { parent = "Crown", pivot = Vector3.new(-1.1147, 3.1291, -0.0419), centre = Vector3.new(-1.1147, 3.1291, -0.0419) },
		Swell7Right = { parent = "Crown", pivot = Vector3.new(0.8853, 3.1291, -0.0419), centre = Vector3.new(0.8853, 3.1291, -0.0419) },
		Swell7Under = { parent = "Crown", pivot = Vector3.new(-0.1265, 2.6559, 0.839), centre = Vector3.new(-0.1265, 2.6559, 0.839) },
		Tail = { parent = "Trunk", pivot = Vector3.new(-0.0515, 0.089, 1.3046), centre = Vector3.new(-0.0487, -1.1808, 1.9107) },
		TailEnd = { parent = "Tail", pivot = Vector3.new(0.0938, -2.2056, 2.0031), centre = Vector3.new(0.1236, -2.4424, 2.7648) },
		Trunk = { pivot = Vector3.new(-0.0689, 1.679, 1.8036), centre = Vector3.new(-0.1988, 1.7136, 1.7768) },
	} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3? } },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KeeperAttacks', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the FieldKeeper's three attacks as CombatServer fights them: numbers, frames, and what the long arms touch.
-- Dependencies: KeeperMotion (the same motion the players see), KeeperRig (measured pieces), Kinematics, WeaponData.KeeperTendrils (numbers).
-- Public: KeeperAttacks.start(kind, last?) -> Attack; KeeperAttacks.touch(id, from, to, root, q0, q1, radius, scale?) -> frame?.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local MOTION = require(ReplicatedStorage:WaitForChild("KeeperMotion")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("KeeperRig")) :: any
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData")) :: any

local CFG = {
	FPS = 60,
	Sample = 0.5, -- frames between two looks at the arms; the tip moves under 1.5 studs in that time
	From = 3, -- the first two pieces of an arm hang beside the body and wound nobody
	Thick = 0.3, -- studs, half an arm
	FreeAfter = 14, -- frames after the last hit frame until it may turn and walk again
}

export type Attack = { id: string, kind: string, atk: any, move: any, clip: any }

local KeeperAttacks = {}
local motion = MOTION.new(RIG.Parts)
local made: { [string]: Attack } = {}
local lines: { [string]: { [number]: { { Vector3 } } } } = {}

local function build(id: string): Attack
	local n = WEAPONS.KeeperTendrils.Attacks[id]
	local m = MOTION.Moves[id]
	local from, to = m.hit[1], m.hit[2]
	return {
		id = id, kind = n.kind,
		-- the fields every attack of the game has (Movesets.attackOf)
		atk = {
			Damage = n.damage, Poise = n.poise, Cost = 0, Stun = n.stun, Knockback = n.knockback, Lift = 0,
			Windup = from / CFG.FPS, Active = (to - from) / CFG.FPS, Recovery = (m.frames - to) / CFG.FPS,
			HyperArmor = n.armor == true, Zone = "mid", Kind = n.kind, Move = id, Anim = { id }, Range = 8, Cone = 0.35,
		},
		move = { id = id, kind = n.kind, type = "blunt", armor = n.armor, zone = "mid" },
		clip = { len = m.frames, startup = from, recovery = m.frames - to,
			marks = { HitStart = from, HitEnd = to, Cancel = math.min(to + CFG.FreeAfter, m.frames) } },
	}
end

-- The attack for an input ("Light" or "Heavy"); two lights never repeat themselves.
function KeeperAttacks.start(kind: string, last: string?): Attack
	local id = if kind == "Heavy" then "Embrace" elseif last == "Lash" then "Sweep" elseif last == "Sweep" then "Lash"
		elseif math.random() < 0.5 then "Lash" else "Sweep"
	local attack = made[id] or build(id)
	made[id] = attack
	return attack
end

-- Where the arms are at a sample; the same for every Keeper, so worked out once.
local function armsAt(id: string, sample: number): { { Vector3 } }
	local of = lines[id] or {}
	lines[id] = of
	local found = of[sample]
	if not found then
		found = MOTION.reach(motion, id, sample * CFG.Sample, CFG.From)
		of[sample] = found
	end
	return found
end

-- The first frame between `from` and `to` at which an arm meets the capsule q0 q1 (world), or nil.
function KeeperAttacks.touch(id: string, from: number, to: number, root: CFrame, q0: Vector3, q1: Vector3, radius: number, scale: number?): number?
	local size = scale or 1
	local a, b = root:PointToObjectSpace(q0) / size, root:PointToObjectSpace(q1) / size
	local near = radius / size + CFG.Thick
	for sample = math.floor(from / CFG.Sample), math.floor(to / CFG.Sample) do
		for _, line in armsAt(id, sample) do
			for i = 1, #line - 1 do
				if KIN.segDist(line[i], line[i + 1], a, b) <= near then return math.clamp(sample * CFG.Sample, from, to) end
			end
		end
	end
	return nil
end

return KeeperAttacks
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.KeeperClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: moves every FieldKeeper this player can see: the creature's pieces and the sleeper under it. Looks only.
-- Dependencies: KeeperMotion (the motion), KeeperRig (the pieces), CharacterLayers (holds the sleeper), QualityService, ElysiumTheme, AnimConfig (sounds),
--   the tag KeeperBody on the creature's model inside the sleeper's rig, the rig's attribute KeeperState, CombatRemote "Swing", "SwingCancel", "Hit", "React".
-- Public: none.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local MOTION = require(ReplicatedStorage:WaitForChild("KeeperMotion")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("KeeperRig")) :: any
local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local THEME = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local SOUNDS = (require(ReplicatedStorage:WaitForChild("AnimConfig")) :: any).Sounds

local CFG = {
	Tag = "KeeperBody",
	Far = 140, -- studs from the camera; beyond it nothing moves
	Near = 60, -- closer than this it moves every frame, further away at FarHz
	FarHz = 20,
	-- per quality level: updates a second close by (the motion itself, and so every warning, stays)
	NearHz = { [0] = 30, [1] = 45, [2] = 240, [3] = 240 },
	Behind = 25, -- studs: a body out of view still moves when it is this close
	LookFrom = 80, -- its eye follows the nearest player within this range
	Walk = 3, -- studs a second from which the sleeper's legs are its own
	-- while it backs away into the dark: a light behind it that catches the edge of the shell (not on Lowest)
	Rim = { At = Vector3.new(0.6, 6.6, 5), Color = THEME.Color.Tide, Brightness = 6, Range = 9.5, From = 0.05 },
	Unseen = 0.25, -- seconds without CombatClient posing the sleeper before this script does it
}

type Swing = { id: string, t0: number, rate: number, sounded: boolean, stopFrame: number, stopUntil: number }
type Look = { inst: BasePart | SurfaceAppearance, color: Color3 }
type Body = {
	model: Model, rig: Model, root: BasePart, chest: BasePart, rest: CFrame, state: any,
	motors: { [string]: Motor6D }, bones: { [string]: { any } }, joints: { [string]: Motor6D },
	puppet: any, legs: number, waited: number, swing: Swing?, hurt: boolean, shown: { number },
	pieces: { BasePart }, eyes: { BasePart }, tints: { Look }, sound: Sound?, rim: PointLight?, links: { RBXScriptConnection },
}

local bodies: { [Model]: Body } = {}
local byRig: { [Model]: Body } = {}

---------------------------------------------------------------------------
-- Finding a body and its pieces. Pieces may stream in later, or go.
---------------------------------------------------------------------------
local function isEye(name: string): boolean
	return name == "Eye" or string.match(name, "^Lid") ~= nil
end

local function take(body: Body, inst: Instance)
	if inst:IsA("Motor6D") then
		if RIG.Parts[inst.Name] then body.motors[inst.Name] = inst end
	elseif inst:IsA("Bone") then
		if string.match(inst.Name, "^Swell%d") then
			-- KeeperMotion speaks in the sleeper's axes; a bone listens in its own
			local list = body.bones[inst.Name] or {}
			body.bones[inst.Name] = list
			table.insert(list, { bone = inst, turn = (body.root.CFrame.Rotation:Inverse() * inst.WorldCFrame.Rotation):Inverse() })
		end
	elseif inst:IsA("BasePart") then
		table.insert(if isEye(inst.Name) then body.eyes else body.pieces, inst)
		if not isEye(inst.Name) then table.insert(body.tints, { inst = inst, color = inst.Color }) end
	elseif inst:IsA("SurfaceAppearance") and inst.Parent and not isEye(inst.Parent.Name) then
		table.insert(body.tints, { inst = inst, color = inst.Color })
	end
end

local function lose(body: Body, inst: Instance)
	if inst:IsA("Motor6D") then
		if body.motors[inst.Name] == inst then body.motors[inst.Name] = nil end
	elseif inst:IsA("Bone") then
		local list = body.bones[inst.Name]
		for i = if list then #list else 0, 1, -1 do
			if list[i].bone == inst then table.remove(list, i) end
		end
	elseif inst:IsA("BasePart") or inst:IsA("SurfaceAppearance") then
		for _, list in { body.pieces, body.eyes } do
			local at = table.find(list, inst :: any)
			if at then table.remove(list, at) end
		end
		for i = #body.tints, 1, -1 do
			if body.tints[i].inst == inst then table.remove(body.tints, i) end
		end
	end
end

local function drop(model: Model)
	local body = bodies[model]
	if not body then return end
	bodies[model] = nil
	if byRig[body.rig] == body then byRig[body.rig] = nil end
	for _, link in body.links do link:Disconnect() end
	local layer = LAYERS.peek(body.rig)
	if layer and layer.puppet == body.puppet then layer.puppet = nil end
	if body.sound then body.sound:Destroy() end
	if body.rim and body.rim.Parent then body.rim.Parent:Destroy() end
end

local function add(model: Instance)
	if not model:IsA("Model") or bodies[model] then return end
	local rig = model:FindFirstAncestorOfClass("Model")
	if not rig then return end
	local root = rig:WaitForChild("HumanoidRootPart", 20) :: BasePart?
	local chest = rig:WaitForChild("UpperTorso", 20) :: BasePart?
	local hips = rig:WaitForChild("LowerTorso", 20)
	local rootJoint = hips and hips:WaitForChild("Root", 20)
	local waist = chest and chest:WaitForChild("Waist", 20)
	if not (root and chest and rootJoint and waist and rootJoint:IsA("Motor6D") and waist:IsA("Motor6D")) then return end
	if bodies[model] or not model:IsDescendantOf(workspace) then return end
	local body: Body = {
		model = model, rig = rig, root = root, chest = chest,
		rest = (rootJoint.C0 * rootJoint.C1:Inverse() * waist.C0 * waist.C1:Inverse()):Inverse(),
		state = MOTION.new(RIG.Parts), motors = {}, bones = {}, joints = {},
		puppet = { angles = {}, drop = 0, legs = 1, seen = 0 }, legs = 1, waited = 0, swing = nil, hurt = false, shown = { 0, 0, 0 },
		pieces = {}, eyes = {}, tints = {}, sound = nil, rim = nil, links = {},
	}
	for key, j in ANIM.Joints do
		local part = rig:FindFirstChild(j[1])
		local joint = part and part:FindFirstChild(j[2])
		if joint and joint:IsA("Motor6D") then body.joints[key] = joint end
	end
	for _, inst in model:GetDescendants() do take(body, inst) end
	table.insert(body.links, model.DescendantAdded:Connect(function(inst) take(body, inst) end))
	table.insert(body.links, model.DescendantRemoving:Connect(function(inst) lose(body, inst) end))
	bodies[model] = body
	byRig[rig] = body
	LAYERS.get(rig).puppet = body.puppet
end

---------------------------------------------------------------------------
-- One body, one update
---------------------------------------------------------------------------
local function nearestHead(from: Vector3): Vector3?
	local best: Vector3? = nil
	local least = CFG.LookFrom
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local dist = (head.Position - from).Magnitude
			if dist < least then best, least = head.Position, dist end
		end
	end
	return best
end

local function whoosh(body: Body)
	local def = SOUNDS.SwingHeavy
	local sound = body.sound
	if not sound then
		sound = Instance.new("Sound")
		sound.SoundId, sound.Volume, sound.PlaybackSpeed = def.id, def.volume, def.speed * 0.8
		sound.RollOffMaxDistance = 90
		sound.Parent = body.root
		body.sound = sound
	end
	sound:Play()
end

-- The light sits behind the trunk and leaves with it. It exists only while the creature is dark.
local function rim(body: Body, power: number)
	local light = body.rim
	if power < CFG.Rim.From or QualityService.GetLevel() == 0 then
		if light and light.Parent then light.Parent:Destroy() end
		body.rim = nil
		return
	end
	local joint = body.motors.Trunk
	local trunk = joint and joint.Part1
	if not trunk then return end
	if not light or not light:IsDescendantOf(trunk) then
		if light and light.Parent then light.Parent:Destroy() end
		local at = Instance.new("Attachment")
		at.Name = "KeeperRim"
		-- its place is given in the sleeper's axes at rest; the trunk's own axes may lie differently
		at.CFrame = joint.C1 * CFrame.new(CFG.Rim.At - RIG.Parts.Trunk.pivot)
		at.Parent = trunk
		light = Instance.new("PointLight")
		light.Color, light.Range, light.Shadows = CFG.Rim.Color, CFG.Rim.Range, false
		light.Parent = at
		body.rim = light
	end
	(light :: PointLight).Brightness = CFG.Rim.Brightness * power
end

-- Only while it lets go: the pieces turn dark, then go; the eye goes last.
local function show(body: Body, dark: number, fade: number, eyeFade: number)
	local was = body.shown
	if was[1] ~= dark then
		for _, look in body.tints do (look.inst :: any).Color = look.color:Lerp(Color3.new(), dark) end
	end
	if was[2] ~= fade then
		for _, part in body.pieces do part.Transparency = fade end
	end
	if was[3] ~= eyeFade then
		for _, part in body.eyes do part.Transparency = eyeFade end
	end
	if was[1] ~= dark or was[2] ~= fade then rim(body, dark * (1 - fade)) end
	was[1], was[2], was[3] = dark, fade, eyeFade
end

local function update(body: Body, dt: number, now: number)
	local rig, root = body.rig, body.root
	local mode = rig:GetAttribute("KeeperState")
	local move: string?, frame = nil, 0
	local swing = body.swing
	if swing then
		frame = if now < swing.stopUntil then swing.stopFrame else (now - swing.t0) * 60 * swing.rate
		local def = MOTION.Moves[swing.id]
		if frame >= def.frames then
			body.swing = nil
		else
			move = swing.id
			if not swing.sounded and frame >= def.hit[1] - 4 then
				swing.sounded = true
				whoosh(body)
			end
		end
	end
	local head = nearestHead(root.Position)
	local pose, s = MOTION.update(body.state, dt, {
		mode = if type(mode) == "string" then mode else "still",
		look = if head then root.CFrame:PointToObjectSpace(head) else nil,
		move = move, frame = frame, hurt = body.hurt,
		torso = root.CFrame:Inverse() * body.chest.CFrame * body.rest,
	})
	body.hurt = false
	for name, motor in body.motors do
		local cf = pose[name]
		if cf then motor.Transform = cf end
	end
	for name, list in body.bones do
		local cf = pose[name]
		if cf then
			for _, b in list do b.bone.Transform = CFrame.new(b.turn * cf.Position) end
		end
	end

	-- the sleeper: its legs are its own while it is walked about
	local v = root.AssemblyLinearVelocity
	local walking = mode == "fighting" and math.clamp(math.sqrt(v.X * v.X + v.Z * v.Z) / CFG.Walk, 0, 1) or 0
	body.legs += (1 - walking - body.legs) * (1 - math.exp(-10 * dt))
	local puppet = body.puppet
	puppet.angles, puppet.drop, puppet.legs = s, s.drop, body.legs
	if now - puppet.seen > CFG.Unseen then
		for key, joint in body.joints do joint.Transform = LAYERS.hold(puppet, key, joint, CFrame.identity) end
	end
	show(body, s.dark, s.fade, s.eyeFade)
end

local function step(dt: number)
	if next(bodies) == nil then return end
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye, now = camera.CFrame, os.clock()
	local nearHz = CFG.NearHz[QualityService.GetLevel()] or 240
	for _, body in bodies do
		body.waited += dt
		local at = body.root.Position
		local dist = (at - eye.Position).Magnitude
		if dist > CFG.Far or (dist > CFG.Behind and (at - eye.Position):Dot(eye.LookVector) < -8) then continue end
		-- a little early rather than a frame late
		if body.waited < 1 / (if dist < CFG.Near then nearHz else CFG.FarHz) - 0.004 then continue end
		local passed = body.waited
		body.waited = 0
		update(body, passed, now)
	end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
local handlers: { [string]: (...any) -> () } = {
	Swing = function(char: Model, _weapon, _kind, _index, _windup, _recovery, info)
		local body = byRig[char]
		if body and info and info.creature and MOTION.Moves[info.creature] then
			body.swing = { id = info.creature, t0 = os.clock(), rate = info.rate or 1, sounded = false, stopFrame = 0, stopUntil = 0 }
		end
	end,
	SwingCancel = function(char: Model)
		if byRig[char] then byRig[char].swing = nil end
	end,
	-- a blow lands: the struck body flinches, the striking arm stops for a few frames, as on the server
	Hit = function(char: Model, by: Model, _region, _kind, _finisher, info)
		if byRig[char] then byRig[char].hurt = true end
		local swing = by and byRig[by] and byRig[by].swing
		local stop = info and info.stop or 0
		if swing and stop > 0 then
			local now = os.clock()
			swing.stopFrame = (now - swing.t0) * 60 * swing.rate
			swing.stopUntil = now + stop / 60
			swing.t0 += stop / 60
		end
	end,
	React = function(char: Model)
		if byRig[char] then byRig[char].hurt = true end
	end,
}
local remote = ReplicatedStorage:WaitForChild("CombatRemote") :: RemoteEvent
remote.OnClientEvent:Connect(function(event: string, char: any, ...)
	local handle = handlers[event]
	if handle and char then handle(char, ...) end
end)

CollectionService:GetInstanceAddedSignal(CFG.Tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(CFG.Tag):Connect(function(model)
	drop(model :: Model)
end)
for _, model in CollectionService:GetTagged(CFG.Tag) do task.spawn(add, model) end
RunService.PreAnimation:Connect(step)
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
]=], [=[
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
]=] }, { [=[
local function stun(f, duration, tell, reaction, dir)
]=], [=[
local function stun(f, duration, tell, reaction, dir)
	if f.state == "dead" then return end -- the blow that broke the guard also ended the fight
]=] }, { [=[

-- [ElysiumSkills] attacker and attack go along for skill scaling, shields and XP.
]=], [=[

-- A fighter that yields (SpawnDummy opts.yields) is out of the fight at 0 health:
-- not downed, not executed, no death; whoever spawned it plays the ending and removes it.
local function yield(f)
	cancelSwing(f, "hit")
	f.blocking, f.parryAt, f.dash, f.buffered, f.stateUntil, f.stateNext = false, nil, nil, nil, nil, nil
	f.hum.Health = 1
	f.hum:MoveTo(f.root.Position)
	setState(f, "dead")
	setTell(f, nil)
	updateSpeed(f)
	f.char:SetAttribute("Yielded", true)
end

-- [ElysiumSkills] attacker and attack go along for skill scaling, shields and XP.
]=] }, { [=[
			elseif target.state ~= "downed" then
				down(target)
]=], [=[
			elseif target.state ~= "downed" and target.state ~= "dead" then
				if target.yields then yield(target) else down(target) end
]=] }, { [=[
		LIMBS.hit(target.char, attacker.char, atk, lk, 1, true) -- [ElysiumFight]
]=], [=[
		if not target.unhurt then LIMBS.hit(target.char, attacker.char, atk, lk, 1, true) end -- [ElysiumFight]
]=] }, { [=[
	local region = LIMBS.hit(target.char, attacker.char, atk, lk, 1, false) -- [ElysiumFight]
]=], [=[
	local region = target.unhurt and "Torso" or LIMBS.hit(target.char, attacker.char, atk, lk, 1, false) -- [ElysiumFight]
]=] }, { [=[
		elseif move and move.knockdown then
]=], [=[
		elseif move and move.knockdown and not target.noKnockdown then
]=] }, { [=[
		elseif HEAVY_KIND[kind] or kind == "sprint" then
]=], [=[
		elseif HEAVY_KIND[kind] or kind == "sprint" or (move and move.knockdown) then
]=] }, { [=[
	local s = target.scale or 1
]=], [=[
	local s = target.scale or 1
	local body = target.hitBody
	if body then -- a body larger than its rig (SpawnDummy opts.hit)
		local mid = pos - target.root.CFrame.LookVector * body.back
		return mid - Vector3.new(0, body.below, 0), mid + Vector3.new(0, body.above, 0), body.radius
	end
]=] }, { [=[
	local rewind = math.min(pingOf(f) + (f.player and ACFG.Net.InterpDelay or 0), ACFG.Net.MaxRewind)
]=], [=[
	local rewind = math.min(pingOf(f) + (f.player and ACFG.Net.InterpDelay or 0), ACFG.Net.MaxRewind)
	if a.creature then -- [ElysiumKeeper] its arms, not a blade
		for _, target in ipairs(cands) do
			local q0, q1, radius = capsuleOf(target, rewind > 0.001 and posAt(target, t - rewind) or target.root.Position)
			local fr = TENDRILS.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale)
			if fr then queueHit(f, target, a, fr) end
			if f.atk ~= a then return end -- parried
		end
		return
	end
]=] }, { [=[

function attack(f, kind)
]=], [=[

-- [ElysiumKeeper] the FieldKeeper: its own three attacks (KeeperAttacks), then the same steps as every other
local function creatureAttack(f, kind)
	local c = TENDRILS.start(kind, f.lastCreatureMove)
	f.lastCreatureMove = c.id
	f.atk = { creature = c.id, move = c.move, clip = c.clip, atk = c.atk, kind = c.kind, slot = kind, wdef = WEAPONS[f.weapon],
		t0 = now(), rate = 1, hits = {}, lastFrame = 0, dmgMul = 1, charge = 0 }
	f.lastAttackAt = f.atk.t0
	setState(f, "windup")
	setTell(f, legacyKind(c.kind), c.atk.Windup)
	updateSpeed(f)
	send("Swing", f.char, f.weapon, legacyKind(c.kind), 1, c.atk.Windup, c.atk.Recovery, { creature = c.id, rate = 1 })
	return true
end

function attack(f, kind)
]=] }, { [=[
	local wdef = styledWeapon(f)
]=], [=[
	local wdef = styledWeapon(f)
	if wdef and wdef.Creature then return creatureAttack(f, kind) end -- [ElysiumKeeper]
]=] }, { [=[
	if not WEAPONS[name] or f.state ~= "idle" or f.blocking or name == f.weapon then return end
]=], [=[
	if not WEAPONS[name] or WEAPONS[name].Creature or f.state ~= "idle" or f.blocking or name == f.weapon then return end
]=] }, { [=[
	if not f or not WEAPONS[name] then return false end
]=], [=[
	if not f or not WEAPONS[name] or WEAPONS[name].Creature then return false end
]=] }, { [=[
	f.build = opts.build
]=], [=[
	f.build = opts.build
	f.noKnockdown = opts.knockdown == false
	f.yields = opts.yields == true
	if opts.hit then
		f.unhurt = true -- blows land on the creature: the body it sits on takes no wounds
		f.hitBody = { radius = opts.hit.radius or 1.35, below = opts.hit.below or 2.7, above = opts.hit.above or 2.2, back = opts.hit.back or 0 }
	end
]=] }, { [=[
						local roll = math.random()
]=], [=[
						local roll = math.random()
						local beast = WEAPONS[f.weapon].Creature -- [ElysiumKeeper] no guard, one attack at a time
						if beast then roll *= 0.7 end
]=] }, { [=[
							local hits = math.random() < 0.5 and styledWeapon(f).Chain or math.random(1, 3)
]=], [=[
							local hits = beast and 1 or math.random() < 0.5 and styledWeapon(f).Chain or math.random(1, 3)
]=] }, { [=[
--   ServerStorage.SpawnDummy:Invoke(position, { mode = "training"|"passive"|"wanderer"|"bandit", weapon = "Sword", respawn = false }) -> model
]=], [=[
--   ServerStorage.SpawnDummy:Invoke(position, { mode = "training"|"passive"|"wanderer"|"bandit", weapon = "Sword", respawn = false,
--     knockdown = false,  -- blows that would floor it only stagger it
--     yields = true,      -- at 0 health it leaves the fight unharmed (attribute Yielded) instead of being downed
--     hit = { radius = 1.8, below = 2.7, above = 5.2, back = 0.8 },  -- its body for blades, studs from the HumanoidRootPart
--   }) -> model
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.WeaponData', hunks = { { [=[
		Damage = 4, Poise = 8, HeavyDamage = 11, HeavyPoise = 22, HeavyCost = 10, FinisherPoise = 14, Stun = 0.55, Tag = { STR = 60, DEX = 40 } },
]=], [=[
		Damage = 4, Poise = 8, HeavyDamage = 11, HeavyPoise = 22, HeavyCost = 10, FinisherPoise = 14, Stun = 0.55, Tag = { STR = 60, DEX = 40 } },

	-- [ElysiumKeeper] The long arms of the FieldKeeper. Creature: nobody can hold it, it is no item and in no list. No moveset:
	-- its motion is KeeperMotion, its hits KeeperAttacks. Numbers are a first proposal, not tuned in a fight.
	KeeperTendrils = { Name = "Long arms", Class = "creature", Carry = "none", NoModel = true, Creature = true, Id = "KeeperTendrils",
		Reach = 3.3, Butt = 0, EdgeMode = "blunt", Edge = Z, WalkSpeed = 8, ParryBonus = 0, Chain = 1, Tag = {},
		Damage = 11, Poise = 16, HeavyDamage = 20, HeavyPoise = 45, Stun = 0.65,
		Attacks = {
			Lash = { kind = "light", damage = 11, poise = 16, stun = 0.65 }, -- straight out
			Sweep = { kind = "light", damage = 9, poise = 20, stun = 0.65 }, -- round at hip height
			Embrace = { kind = "heavy", damage = 20, poise = 45, stun = 0.75, knockback = 30, armor = true }, -- both arms; light blows do not stop it
		} },
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.CharacterLayers', hunks = { { [=[
--             Kept apart from add and drop, which ConditionClient rebuilds every frame
]=], [=[
--             Kept apart from add and drop, which ConditionClient rebuilds every frame
--   puppet    [ElysiumKeeper] the whole body held by something else (KeeperClient): s.puppet = { angles = {[key] = {x, y, z}},
--             drop, legs = 0..1 (how much of the legs it holds; the rest walks) }. Wins over every other layer
]=] }, { [=[

-- Called by CombatClient for each joint after it has built  movement * combat.
]=], [=[

-- [ElysiumKeeper] A joint of a body that is held (see puppet above).
local LEGS = { RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
function L.hold(puppet, key, joint, cf)
	local held = ANIM.toJoint(joint, puppet.angles[key] or { 0, 0, 0 })
	if LEGS[key] then return cf:Lerp(held, puppet.legs) end
	if key == "R" then return ANIM.offset(joint, Vector3.new(0, -puppet.drop, 0)) * held end
	return held
end

-- Called by CombatClient for each joint after it has built  movement * combat.
]=] }, { [=[
	if not s then return cf end
]=], [=[
	if not s then return cf end
	local puppet = s.puppet
	if puppet then -- [ElysiumKeeper]
		puppet.seen = os.clock()
		return L.hold(puppet, key, joint, cf)
	end
]=] } } })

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
local backup = ServerStorage:FindFirstChild("KeeperInstallBackup") or Instance.new("Folder")
backup.Name = "KeeperInstallBackup"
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
local rv = ServerStorage:FindFirstChild("KeeperInstallReport") or Instance.new("StringValue")
rv.Name = "KeeperInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[KeeperInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

